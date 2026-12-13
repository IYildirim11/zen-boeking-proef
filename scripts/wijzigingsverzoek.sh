#!/usr/bin/env bash
# Legt alle huidige wijzigingen vast op een nieuwe tak en opent een wijzigingsverzoek.
# Nodig omdat `main` beschermd is: rechtstreeks naar `main` kan niet.
#
#   bash scripts/wijzigingsverzoek.sh <taknaam> "<titel>"
#
# Draait eerst alle controles; mislukt er één, dan wordt er niets vastgelegd.
# Mergen gebeurt hier niet: dat doe je daarna zelf, als de poort op GitHub groen is.
set -euo pipefail
unset CDPATH
cd -- "$(dirname -- "$0")/.."

if [ "$#" -ne 2 ] || [ -z "$1" ] || [ -z "$2" ]; then
  echo 'Gebruik: bash scripts/wijzigingsverzoek.sh <taknaam> "<titel>"'
  exit 2
fi
tak="$1"
titel="$2"

if [ "$(git branch --show-current)" != "main" ]; then
  echo "Je staat niet op main. Ga eerst terug naar main."
  exit 1
fi
if [ -z "$(git status --porcelain)" ]; then
  echo "Er zijn geen wijzigingen om vast te leggen."
  exit 1
fi

bash scripts/controleer.sh

git switch --quiet -c "$tak"
git add -A
echo "Dit wordt vastgelegd:"
git status --short
git -c user.name="Eigenaar" -c user.email="eigenaar@example.invalid" commit --quiet \
  -m "$titel" -m "Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
git push --quiet -u origin "$tak"
gh pr create --base main --head "$tak" --title "$titel" \
  --body "Alle controles zijn lokaal geslaagd voordat dit is vastgelegd. Mergen kan zodra de poort op GitHub groen is."
git switch --quiet main

echo
echo "Klaar: het wijzigingsverzoek staat open. De controles draaien nu op GitHub."
