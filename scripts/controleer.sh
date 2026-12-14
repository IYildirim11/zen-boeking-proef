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
  local uit="$werkmap/tsc" ander
  # Alleen web/app.ts wordt gebouwd en vergeleken; een ander .ts-bestand zou ongezien blijven.
  ander="$(find web -name '*.ts' ! -path web/app.ts -print)" || return 1
  if [ -n "$ander" ]; then
    echo "MISLUKT: $(head -n 1 <<<"$ander") wordt niet gecontroleerd. Breid de typecheck in dit script uit."
    return 1
  fi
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

# Zet in $werkmap/semgrep-verwacht.txt de eigen bestanden die semgrep moet bekijken: Python,
# TypeScript, JavaScript en workflowbestanden. Alleen de eigen testmap `tests/` telt niet mee: die
# slaat semgrep standaard over. Code in een andere map die "test" heet telt wel mee, en laat de
# controle dus falen zolang semgrep die overslaat.
# In een git-map gelden de uitsluitingen van .gitignore; daarbuiten alleen de bekende mappen.
lijst_te_scannen() {
  local alles="$werkmap/semgrep-alles.txt" pad
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    # quotepath uit: anders komt een naam met een bijzonder teken (é) verminkt terug en valt hij weg.
    git -c core.quotepath=off ls-files -co --exclude-standard >"$alles" || return 1
  else
    find . \( -name node_modules -o -name .git -o -name .venv \) -prune -o -type f -print \
      | sed 's|^\./||' >"$alles" || return 1
  fi
  : >"$werkmap/semgrep-verwacht.txt"
  while IFS= read -r pad; do
    [ -f "$pad" ] || continue
    case "$pad" in tests/*) continue ;; esac
    case "$pad" in
      *.py|*.ts|*.tsx|*.js|*.jsx|*.mjs|*.cjs|.github/workflows/*.yml|.github/workflows/*.yaml) echo "$pad" >>"$werkmap/semgrep-verwacht.txt" ;;
    esac
  done <"$alles"
}

controle_semgrep() {
  nodig semgrep || return 1
  nodig python3 || return 1
  local uit="$werkmap/semgrep.txt" json="$werkmap/semgrep.json" code
  lijst_te_scannen || { echo "MISLUKT: de eigen bestanden konden niet worden opgesomd."; return 1; }
  # --strict: een bestand dat semgrep niet kan lezen telt als fout, niet als "niets gevonden".
  # Drie regelsets: de server (Python), de voorkant (TypeScript) en de workflowbestanden.
  semgrep scan --config p/python --config p/typescript --config p/github-actions \
    --metrics=off --error --strict --json-output="$json" . 2>&1 | tee "$uit"
  code=${PIPESTATUS[0]}
  if [ "$code" -ne 0 ]; then return 1; fi
  # Geslaagd telt alleen als semgrep aantoonbaar regels heeft gedraaid op bestanden.
  if ! grep -Eq 'Ran [1-9][0-9]* rules? on [1-9][0-9]* files?' "$uit"; then
    echo "MISLUKT: semgrep heeft geen regels op bestanden gedraaid."
    return 1
  fi
  # En het moeten al onze bestanden zijn: een uitsluitlijst (.semgrepignore) die de eigen code
  # overslaat, geeft anders "0 bevindingen" op een handvol bestanden. Semgrep schrijft zelf op
  # welke bestanden het bekeek; elk eigen bestand moet daarin staan.
  if ! python3 -I - "$json" "$werkmap/semgrep-verwacht.txt" <<'PY'
import json, sys
try:
    bekeken = {p.removeprefix("./") for p in json.load(open(sys.argv[1]))["paths"]["scanned"]}
except Exception as fout:
    print(f"MISLUKT: de lijst van bekeken bestanden is onleesbaar ({fout})."); sys.exit(1)
verwacht = sorted(r.strip() for r in open(sys.argv[2]) if r.strip())
gemist = [p for p in verwacht if p not in bekeken]
if not verwacht:
    print("MISLUKT: er zijn geen eigen bestanden gevonden om te controleren."); sys.exit(1)
if gemist:
    print("MISLUKT: semgrep heeft deze eigen bestanden niet bekeken: " + ", ".join(gemist)); sys.exit(1)
print(f"GOED: semgrep bekeek alle {len(verwacht)} eigen bestanden.")
PY
  then
    if [ -e .semgrepignore ]; then echo "Er staat een .semgrepignore in de map; die sluit bestanden uit van de controle."; fi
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
    -o -name composer.lock -o -name composer.json -o -name Gemfile -o -name gradle.lockfile -o -name pom.xml -o -name '*.gradle' -o -name '*.gradle.kts' \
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

# Heeft dit pyproject.toml zelf pakketten? (exit 0 = ja, 1 = nee, anders = niet te lezen)
pyproject_heeft_pakketten() {
  python3 -I - "$1" <<'PY'
import sys, tomllib
with open(sys.argv[1], "rb") as f:
    d = tomllib.load(f)
project = d.get("project", {})
poetry = d.get("tool", {}).get("poetry", {})
heeft = bool(
    project.get("dependencies")
    or project.get("optional-dependencies")
    or d.get("dependency-groups")
    or [n for n in poetry.get("dependencies", {}) if n != "python"]
    or poetry.get("group")
)
sys.exit(0 if heeft else 1)
PY
}

# osv-scanner slaat een pakketbestand zonder lockbestand stil over. Dat mag niet ongemerkt gebeuren.
lockbestanden_compleet() {
  local bestand map naam code goed=0
  : >"$werkmap/te-scannen.txt"
  while IFS= read -r bestand; do
    map="$(dirname -- "$bestand")"
    naam="$(basename -- "$bestand")"
    if [ "$naam" != pyproject.toml ]; then echo "$bestand" >>"$werkmap/te-scannen.txt"; fi
    case "$naam" in
      package.json) heeft_een_van "$map" package-lock.json yarn.lock pnpm-lock.yaml bun.lock && continue ;;
      Pipfile) heeft_een_van "$map" Pipfile.lock && continue ;;
      Gemfile) heeft_een_van "$map" Gemfile.lock && continue ;;
      composer.json) heeft_een_van "$map" composer.lock && continue ;;
      build.gradle | build.gradle.kts) heeft_een_van "$map" gradle.lockfile && continue ;;
      setup.py | setup.cfg) heeft_een_van "$map" 'requirements*.txt' && continue ;;
      pyproject.toml)
        nodig python3 || return 1
        pyproject_heeft_pakketten "$bestand"
        code=$?
        # Zonder eigen pakketten (alleen instellingen) is er niets te scannen.
        if [ "$code" -eq 1 ]; then continue; fi
        echo "$bestand" >>"$werkmap/te-scannen.txt"
        if [ "$code" -ne 0 ]; then
          echo "MISLUKT: $bestand is niet te lezen."
          goed=1
          continue
        fi
        heeft_een_van "$map" poetry.lock uv.lock pdm.lock && continue ;;
      *) continue ;;
    esac
    echo "MISLUKT: $bestand heeft geen lockbestand; de pakketten daarin worden niet gescand."
    goed=1
  done <"$werkmap/pakketbestanden.txt"
  return "$goed"
}

controle_pakketten() {
  nodig osv-scanner || return 1
  local uit="$werkmap/osv.txt" fouten="$werkmap/osv-fouten.txt" code
  if ! zoek_pakketbestanden; then
    echo "MISLUKT: het zoeken naar pakketbestanden ging fout."
    return 1
  fi
  lockbestanden_compleet || return 1
  osv-scanner scan source -r . 2>"$fouten" | tee "$uit"
  code=${PIPESTATUS[0]}
  cat "$fouten"
  # osv-scanner kan bij een netwerk- of certificaatfout toch "geen kwetsbaarheden" melden.
  # Alleen het foutkanaal wordt doorzocht, zodat een map of pakket met "error" in de naam niet meetelt.
  if grep -Eiq 'error|failed|certificate|x509|timeout|timed out|deadline exceeded|no such host|unable to|could not|connection refused' "$fouten"; then
    echo "MISLUKT: osv-scanner meldt een fout; de uitkomst is niet betrouwbaar."
    return 1
  fi
  if [ -s "$werkmap/te-scannen.txt" ]; then
    if [ "$code" -ne 0 ]; then
      echo "MISLUKT: osv-scanner eindigde met exitcode $code terwijl er pakketbestanden zijn."
      return 1
    fi
    return 0
  fi
  # Geen pakketbestanden: alleen dan is "niets te scannen" (exitcode 128) goed.
  if [ "$code" -eq 128 ] && grep -q 'No package sources found' "$fouten"; then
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
