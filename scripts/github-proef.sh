#!/usr/bin/env bash
# Bewijs op GitHub dat de poort een merge blokkeert. Alleen voor de proef-repo.
#
#   bash scripts/github-proef.sh klaarzetten   maakt vier takken met elk een wijzigingsverzoek
#   bash scripts/github-proef.sh mergen        probeert ze te mergen en toont wat GitHub zegt
#   bash scripts/github-proef.sh opruimen      sluit de geweigerde verzoeken en haalt de proeftakken weg
#
# Proef A: goede wijziging                -> mergen mag
# Proef B: een falende test               -> geweigerd (poort rood)
# Proef C: een controle wordt overgeslagen -> geweigerd (poort rood)
# Proef D: de workflow is weggehaald       -> geweigerd (poort meldt zich nooit)
set -euo pipefail
unset CDPATH
cd -- "$(dirname -- "$0")/.."

A=proef-a-goed
B=proef-b-falende-test
C=proef-c-overgeslagen
D=proef-d-workflow-weg

vastleggen() {
  git -c user.name="Eigenaar" -c user.email="eigenaar@example.invalid" commit --quiet -m "$1"
}

# verzoek <tak> <titel> <verwachting>
verzoek() {
  git push --quiet -u origin "$1"
  gh pr create --base main --head "$1" --title "$2" --body "Proefwijziging. Verwacht: $3"
  git switch --quiet main
}

klaarzetten() {
  if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
    echo "Er staan nog niet-vastgelegde wijzigingen. Eerst vastleggen of terugzetten."
    exit 1
  fi
  git switch --quiet main

  git switch --quiet -c "$A"
  printf '# Zen Boeking (proef)\n\nVerzonnen testproject.\n' >PROEF.md
  git add PROEF.md
  vastleggen "Proef A: goede wijziging"
  verzoek "$A" "Proef A: goede wijziging" "poort groen, mergen mag"

  git switch --quiet -c "$B"
  printf 'import unittest\n\n\nclass Stuk(unittest.TestCase):\n    def test_stuk(self):\n        self.fail("expres, voor de proef")\n' >tests/test_stuk.py
  git add tests/test_stuk.py
  vastleggen "Proef B: een falende test"
  verzoek "$B" "Proef B: een falende test" "poort rood, mergen geweigerd"

  git switch --quiet -c "$C"
  python3 -I - <<'EOF'
import pathlib
p = pathlib.Path(".github/workflows/controles.yml")
s = p.read_text()
oud = "  semgrep:\n    runs-on:"
assert s.count(oud) == 1
p.write_text(s.replace(oud, "  semgrep:\n    if: ${{ false }}\n    runs-on:"))
EOF
  git add .github/workflows/controles.yml
  vastleggen "Proef C: semgrep wordt overgeslagen"
  verzoek "$C" "Proef C: een controle wordt overgeslagen" "semgrep overgeslagen, poort rood, mergen geweigerd"

  git switch --quiet -c "$D"
  git rm --quiet .github/workflows/ci.yml
  vastleggen "Proef D: de workflow is weggehaald"
  verzoek "$D" "Proef D: de workflow is weggehaald" "geen enkele controle draait, poort blijft wachten, mergen geweigerd"

  echo
  echo "Klaar: vier wijzigingsverzoeken staan open. De controles draaien nu op GitHub."
}

# poging <tak> <verwacht: geweigerd of gelukt>
poging() {
  echo "== $1 (verwacht: $2)"
  if gh pr merge "$1" --merge 2>&1; then
    echo "-> GitHub liet de merge TOE"
  else
    echo "-> GitHub WEIGERDE de merge"
  fi
  echo
}

mergen() {
  # Eerst de drie die geweigerd moeten worden; de goede als laatste.
  poging "$B" geweigerd
  poging "$C" geweigerd
  poging "$D" geweigerd
  poging "$A" gelukt
}

opruimen() {
  git switch --quiet main
  # Haalt de gemergde proef A binnen; lukt alleen als dat zonder samenvoegen kan.
  git pull --quiet --ff-only
  for tak in "$B" "$C" "$D"; do
    echo "== $tak: verzoek sluiten en tak weghalen"
    gh pr close "$tak" --delete-branch
  done
  echo "== $A: tak weghalen (het verzoek is al gemerged)"
  git push --quiet origin --delete "$A"
  git branch --quiet -d "$A"
  echo
  echo "Opgeruimd. Wat er nu nog staat:"
  gh pr list --state open
  git branch --all
}

case "${1:-}" in
  klaarzetten) klaarzetten ;;
  mergen) mergen ;;
  opruimen) opruimen ;;
  *) echo "Gebruik: bash scripts/github-proef.sh klaarzetten | mergen | opruimen"; exit 2 ;;
esac
