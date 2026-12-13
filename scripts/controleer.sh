#!/usr/bin/env bash
# Draait de verplichte controles van dit project. Lokaal en in CI hetzelfde script.
#
#   bash scripts/controleer.sh            alle controles
#   bash scripts/controleer.sh tests      één controle bij naam (zie ALLE hieronder)
#
# Uitgangspunt: bij twijfel mislukt. Een ontbrekend hulpmiddel, een netwerkfout
# of een onverwachte exitcode telt nooit als "geen bevindingen".
#
# Een controle toevoegen: naam in ALLE, een functie controle_<naam>, en een job
# met dezelfde naam in .github/workflows/controles.yml (tests/test_ci_opzet.py
# bewaakt dat die lijsten gelijk blijven).
set -u -o pipefail
unset CDPATH

cd -- "$(dirname -- "$0")/.." || exit 2

ALLE=(tests typecheck geheimen semgrep pakketten)

werkmap="$(mktemp -d "${TMPDIR:-/tmp}/controleer.XXXXXX")" || exit 2
trap 'rm -rf "$werkmap"' EXIT

nodig() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "MISLUKT: hulpmiddel '$1' ontbreekt; de controle is niet uitgevoerd."
    return 1
  fi
}

controle_tests() {
  nodig python3 || return 1
  # Vanaf Python 3.12 geeft unittest exitcode 5 als er geen enkele test is gevonden.
  if ! python3 -c 'import sys; sys.exit(sys.version_info < (3, 12))'; then
    echo "MISLUKT: Python 3.12 of nieuwer is nodig (anders telt 'geen tests gevonden' als geslaagd)."
    return 1
  fi
  PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tests -t .
}

controle_typecheck() {
  nodig tsc || return 1
  local uit="$werkmap/tsc"
  mkdir -p "$uit" || return 1
  tsc --strict --noUncheckedIndexedAccess --target es2022 --lib es2022,dom,dom.iterable \
    --outDir "$uit" web/app.ts || return 1
  if ! diff -q "$uit/app.js" web/app.js >/dev/null; then
    echo "MISLUKT: web/app.js hoort niet meer bij web/app.ts. Bouw opnieuw."
    return 1
  fi
}

controle_geheimen() {
  nodig gitleaks || return 1
  # --redact: een gevonden geheim komt nooit leesbaar in het log.
  gitleaks dir . --no-banner --redact
}

controle_semgrep() {
  nodig semgrep || return 1
  local uit="$werkmap/semgrep.txt" code
  # --strict: een bestand dat semgrep niet kan lezen telt als fout, niet als "niets gevonden".
  # Drie regelsets: de server (Python), de voorkant (TypeScript) en de workflowbestanden.
  semgrep scan --config p/python --config p/typescript --config p/github-actions \
    --metrics=off --error --strict . 2>&1 | tee "$uit"
  code=${PIPESTATUS[0]}
  if [ "$code" -ne 0 ]; then return 1; fi
  # Geslaagd telt alleen als semgrep aantoonbaar regels heeft gedraaid op bestanden.
  if ! grep -Eq 'Ran [1-9][0-9]* rules? on [1-9][0-9]* files?' "$uit"; then
    echo "MISLUKT: semgrep heeft geen regels op bestanden gedraaid."
    return 1
  fi
}

# Zet alle pakketbestanden in $werkmap/pakketbestanden.txt. Een fout bij het zoeken is een fout.
zoek_pakketbestanden() {
  find . \( -name node_modules -o -name .git -o -name .venv \) -prune -o -type f \( \
    -name 'requirements*.txt' -o -name pyproject.toml -o -name poetry.lock -o -name Pipfile \
    -o -name Pipfile.lock -o -name uv.lock -o -name pdm.lock -o -name setup.py -o -name setup.cfg \
    -o -name package.json -o -name package-lock.json -o -name yarn.lock -o -name pnpm-lock.yaml \
    -o -name bun.lock -o -name go.mod -o -name Cargo.lock -o -name Gemfile.lock \
    -o -name composer.lock -o -name pom.xml -o -name '*.gradle' -o -name '*.gradle.kts' \
    \) -print >"$werkmap/pakketbestanden.txt"
}

heeft_een_van() {
  local map="$1" naam
  shift
  for naam in "$@"; do
    if compgen -G "$map/$naam" >/dev/null; then return 0; fi
  done
  return 1
}

# osv-scanner slaat een pakketbestand zonder lockbestand stil over. Dat mag niet ongemerkt gebeuren.
lockbestanden_compleet() {
  local bestand map goed=0
  while IFS= read -r bestand; do
    map="$(dirname -- "$bestand")"
    case "$(basename -- "$bestand")" in
      package.json)
        if ! heeft_een_van "$map" package-lock.json yarn.lock pnpm-lock.yaml bun.lock; then
          echo "MISLUKT: $bestand heeft geen lockbestand; de pakketten daarin worden niet gescand."
          goed=1
        fi ;;
      pyproject.toml)
        if grep -q 'dependencies' "$bestand" &&
          ! heeft_een_van "$map" poetry.lock uv.lock pdm.lock 'requirements*.txt'; then
          echo "MISLUKT: $bestand heeft geen lockbestand; de pakketten daarin worden niet gescand."
          goed=1
        fi ;;
    esac
  done <"$werkmap/pakketbestanden.txt"
  return "$goed"
}

controle_pakketten() {
  nodig osv-scanner || return 1
  local uit="$werkmap/osv.txt" code
  if ! zoek_pakketbestanden; then
    echo "MISLUKT: het zoeken naar pakketbestanden ging fout."
    return 1
  fi
  lockbestanden_compleet || return 1
  osv-scanner scan source -r . 2>&1 | tee "$uit"
  code=${PIPESTATUS[0]}
  # osv-scanner kan bij een netwerk- of certificaatfout toch "geen kwetsbaarheden" melden.
  # Liever een keer te veel afkeuren dan een valse nul doorlaten.
  if grep -Eiq 'error|failed|certificate|x509|timeout|timed out|deadline exceeded|no such host|unable to|could not|connection refused' "$uit"; then
    echo "MISLUKT: osv-scanner meldt een fout; de uitkomst is niet betrouwbaar."
    return 1
  fi
  if [ -s "$werkmap/pakketbestanden.txt" ]; then
    if [ "$code" -ne 0 ]; then
      echo "MISLUKT: osv-scanner eindigde met exitcode $code terwijl er pakketbestanden zijn."
      return 1
    fi
    return 0
  fi
  # Geen pakketbestanden: alleen dan is "niets te scannen" (exitcode 128) goed.
  if [ "$code" -eq 128 ] && grep -q 'No package sources found' "$uit"; then
    echo "GOED: er zijn geen pakketbestanden, dus er valt niets te scannen."
    return 0
  fi
  if [ "$code" -eq 0 ]; then return 0; fi
  echo "MISLUKT: osv-scanner eindigde met onverwachte exitcode $code."
  return 1
}

if [ "$#" -eq 0 ]; then set -- "${ALLE[@]}"; fi

mislukt=()
for naam in "$@"; do
  if [[ ! " ${ALLE[*]} " == *" $naam "* ]] || ! declare -F "controle_$naam" >/dev/null; then
    echo "MISLUKT: onbekende controle '$naam'."
    mislukt+=("$naam")
    continue
  fi
  echo "== $naam"
  if "controle_$naam"; then
    echo "== $naam: GESLAAGD"
  else
    echo "== $naam: MISLUKT"
    mislukt+=("$naam")
  fi
done

echo
if [ "${#mislukt[@]}" -gt 0 ]; then
  echo "UITKOMST: MISLUKT (${mislukt[*]})"
  exit 1
fi
echo "UITKOMST: alle $# controles geslaagd ($*)"
