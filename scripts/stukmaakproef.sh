#!/usr/bin/env bash
# Bewijst dat de controles en de poort echt blokkeren.
# Werkt in een tijdelijke kopie; het project zelf blijft ongemoeid.
#
#   bash scripts/stukmaakproef.sh
#
# Per proef wordt één ding expres stukgemaakt. De proef slaagt alleen als de
# controle dan met een fout eindigt én de verwachte melding geeft, zodat een
# fout om een andere reden niet als bewijs telt.
set -u -o pipefail
unset CDPATH

bron="$(cd -- "$(dirname -- "$0")/.." && pwd)" || exit 2
werk="$(mktemp -d "${TMPDIR:-/tmp}/stukmaakproef.XXXXXX")" || exit 2
trap 'rm -rf "$werk"' EXIT

geslaagd=0
gefaald=0

verse_kopie() {
  rm -rf "$werk/p"
  mkdir -p "$werk/p"
  (cd "$bron" && tar -cf - --exclude __pycache__ --exclude .git --exclude .claude \
    --exclude data --exclude exports .) | (cd "$werk/p" && tar -xf -)
}

# proef <omschrijving> <verwacht: 0 of fout> <verwachte melding, of ""> <commando...>
proef() {
  local omschrijving="$1" verwacht="$2" melding="$3" code goed=1
  shift 3
  (cd "$werk/p" && "$@") >"$werk/uitvoer.txt" 2>&1
  code=$?
  if [ "$verwacht" = "0" ] && [ "$code" -ne 0 ]; then goed=0; fi
  if [ "$verwacht" = "fout" ] && [ "$code" -eq 0 ]; then goed=0; fi
  if [ -n "$melding" ] && ! grep -Fq -- "$melding" "$werk/uitvoer.txt"; then goed=0; fi
  if [ "$goed" -eq 1 ]; then
    echo "PROEF GESLAAGD  exit=$code  $omschrijving"
    geslaagd=$((geslaagd + 1))
  else
    echo "PROEF GEFAALD   exit=$code (verwacht: $verwacht, melding: '$melding')  $omschrijving"
    sed 's/^/    | /' "$werk/uitvoer.txt" | tail -15
    gefaald=$((gefaald + 1))
  fi
}

zonder_netwerk() {
  HTTPS_PROXY=http://127.0.0.1:1 HTTP_PROXY=http://127.0.0.1:1 ALL_PROXY=http://127.0.0.1:1 \
    https_proxy=http://127.0.0.1:1 http_proxy=http://127.0.0.1:1 all_proxy=http://127.0.0.1:1 "$@"
}

echo "-- Uitgangssituatie"
verse_kopie
proef "ongewijzigd project: alles geslaagd" 0 "UITKOMST: alle 5 controles geslaagd" bash scripts/controleer.sh

echo "-- Tests"
verse_kopie
printf 'import unittest\n\n\nclass Stuk(unittest.TestCase):\n    def test_stuk(self):\n        self.fail("expres")\n' >"$werk/p/tests/test_stuk.py"
proef "een falende test" fout "FAILED (failures=1)" bash scripts/controleer.sh tests
verse_kopie
rm "$werk/p"/tests/test_*.py
proef "geen enkele test gevonden" fout "NO TESTS RAN" bash scripts/controleer.sh tests

echo "-- Typecheck"
verse_kopie
printf '\nconst stuk: number = "tekst";\n' >>"$werk/p/web/app.ts"
proef "een typefout in app.ts" fout "error TS2322" bash scripts/controleer.sh typecheck
verse_kopie
printf '\n// met de hand aangepast\n' >>"$werk/p/web/app.js"
proef "app.js hoort niet meer bij app.ts" fout "hoort niet meer bij" bash scripts/controleer.sh typecheck

echo "-- Geheimen"
verse_kopie
# Het nep-geheim wordt hier pas samengesteld, zodat dit script zelf schoon blijft.
nep="gh""p_$(python3 -c 'import random, string; r = random.Random(7); print("".join(r.choices(string.ascii_letters + string.digits, k=36)))')"
printf 'TOKEN = "%s"\n' "$nep" >"$werk/p/api/instelling.py"
proef "een (verzonnen) geheim in de code" fout "leaks found: 1" bash scripts/controleer.sh geheimen
# Eerst de uitvoer opvangen, dan pas zoeken: in één pijplijn zou de foutcode van
# controleer.sh (die hier hoort te falen) de uitkomst van grep overschrijven.
geheim_niet_in_log() {
  local log
  log="$(bash scripts/controleer.sh geheimen 2>&1)" || true
  [ -n "$log" ] && ! grep -Fq -- "$nep" <<<"$log"
}
proef "het gevonden geheim staat niet leesbaar in het log" 0 "" geheim_niet_in_log

echo "-- Semgrep"
verse_kopie
printf 'import subprocess\nimport sys\n\nsubprocess.call(sys.argv[1], shell=True)\nexec(sys.argv[2])\n' >"$werk/p/api/onveilig.py"
proef "onveilige code (opdracht uit invoer uitvoeren)" fout "api/onveilig.py" bash scripts/controleer.sh semgrep
verse_kopie
printf 'const invoer = new URLSearchParams(location.search).get("q") ?? "";\neval(invoer);\n' >"$werk/p/web/onveilig.ts"
proef "onveilige code in de voorkant (TypeScript)" fout "web/onveilig.ts" bash scripts/controleer.sh semgrep
verse_kopie
printf 'name: x\non:\n  pull_request:\njobs:\n  a:\n    runs-on: ubuntu-24.04\n    steps:\n      - run: echo "${{ github.event.pull_request.title }}"\n' >"$werk/p/.github/workflows/onveilig.yml"
proef "onveilige regel in een workflowbestand" fout ".github/workflows/onveilig.yml" bash scripts/controleer.sh semgrep
verse_kopie
printf 'api/\n' >"$werk/p/.semgrepignore"
proef "een uitsluitlijst die de eigen code overslaat (.semgrepignore)" fout "niet bekeken: api/__init__.py, api/boeking.py" bash scripts/controleer.sh semgrep
verse_kopie
printf 'web/app.js\n' >"$werk/p/.semgrepignore"
proef "een uitsluitlijst die het gebouwde JavaScript overslaat" fout "niet bekeken: web/app.js" bash scripts/controleer.sh semgrep
verse_kopie
mkdir -p "$werk/p/api/test"
printf 'def draai(invoer):\n    return eval(invoer)\n' >"$werk/p/api/test/hulp.py"
proef "code verstopt in een map die test heet" fout "niet bekeken: api/test/hulp.py" bash scripts/controleer.sh semgrep
verse_kopie
proef "semgrep zonder netwerk (regels niet op te halen)" fout "== semgrep: MISLUKT" zonder_netwerk bash scripts/controleer.sh semgrep

echo "-- Pakketten"
verse_kopie
printf 'django==1.11.0\n' >"$werk/p/requirements.txt"
proef "een pakket met bekende kwetsbaarheden" fout "exitcode 1 terwijl er pakketbestanden zijn" bash scripts/controleer.sh pakketten
verse_kopie
printf 'six==1.17.0\n' >"$werk/p/requirements.txt"
proef "pakketbestand aanwezig maar geen netwerk (valse nul)" fout "de uitkomst is niet betrouwbaar" zonder_netwerk bash scripts/controleer.sh pakketten
verse_kopie
printf '{"name":"x","version":"1.0.0","dependencies":{"lodash":"4.17.0"}}\n' >"$werk/p/web/package.json"
proef "pakketbestand zonder lockbestand (wordt anders stil overgeslagen)" fout "heeft geen lockbestand" bash scripts/controleer.sh pakketten

verse_kopie
printf '[[source]]\nurl = "https://pypi.org/simple"\n\n[packages]\ndjango = "==1.11.0"\n' >"$werk/p/Pipfile"
printf 'six==1.17.0\n' >"$werk/p/requirements.txt"
proef "Pipfile zonder lockbestand naast een schoon pakketbestand" fout "Pipfile heeft geen lockbestand" bash scripts/controleer.sh pakketten
verse_kopie
printf '[tool.ruff]\nline-length = 100\n# no dependencies here\n' >"$werk/p/pyproject.toml"
proef "pyproject.toml zonder pakketten blokkeert niet onterecht" 0 "== pakketten: GESLAAGD" bash scripts/controleer.sh pakketten

echo "-- Typecheck dekt alle bestanden"
verse_kopie
printf 'export const x: number = 1;\n' >"$werk/p/web/extra.ts"
proef "een tweede .ts-bestand dat niet wordt gecontroleerd" fout "web/extra.ts wordt niet gecontroleerd" bash scripts/controleer.sh typecheck

echo "-- Hulpmiddel ontbreekt of controle onbekend"
verse_kopie
# Een zoekpad met alleen basisgereedschap: geen python3, tsc, gitleaks, semgrep of osv-scanner.
mkdir -p "$werk/kaal"
for basis in dirname basename mktemp mkdir rm grep tee find diff; do
  ln -s "$(command -v "$basis")" "$werk/kaal/$basis"
done
kaal() { env PATH="$werk/kaal" /bin/bash scripts/controleer.sh "$@"; }
for naam in tests typecheck geheimen semgrep pakketten; do
  proef "hulpmiddel voor '$naam' ontbreekt" fout "ontbreekt; de controle is niet uitgevoerd" kaal "$naam"
done
proef "onbekende controlenaam" fout "onbekende controle 'bestaat-niet'" bash scripts/controleer.sh bestaat-niet

echo "-- Poort"
# uitkomsten [naam=uitkomst | -naam] ...   bouwt geldige invoer; "-naam" laat een controle weg.
uitkomsten() {
  python3 -I -c '
import json, sys
u = {n: {"result": "success"} for n in ["tests", "typecheck", "geheimen", "semgrep", "pakketten"]}
for a in sys.argv[1:]:
    if a.startswith("-"):
        del u[a[1:]]
    else:
        naam, uitkomst = a.split("=")
        u[naam] = {"result": uitkomst}
print(json.dumps(u))' "$@"
}
poort() { UITKOMSTEN="$(uitkomsten "$@")" python3 -I scripts/poort.py tests typecheck geheimen semgrep pakketten; }
poort_ruw() { UITKOMSTEN="$1" python3 -I scripts/poort.py tests typecheck geheimen semgrep pakketten; }
proef "poort: alles geslaagd" 0 "POORT OPEN" poort
proef "poort: één controle mislukt" fout "tests: 'failure'" poort tests=failure
proef "poort: één controle overgeslagen" fout "semgrep: 'skipped'" poort semgrep=skipped
proef "poort: één controle afgebroken" fout "geheimen: 'cancelled'" poort geheimen=cancelled
proef "poort: één controle ontbreekt" fout "pakketten: niet uitgevoerd" poort -pakketten
proef "poort: extra controle die mislukt telt ook mee" fout "lint: 'failure'" poort lint=failure
proef "poort: geen uitkomsten" fout "niet leesbaar" poort_ruw ""

echo
echo "Proeven geslaagd: $geslaagd, gefaald: $gefaald"
[ "$gefaald" -eq 0 ]
