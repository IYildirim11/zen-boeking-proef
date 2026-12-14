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

huidig="$(git branch --show-current)"
if [ "$huidig" != "main" ] && [ "$huidig" != "$tak" ]; then
  echo "Je staat op de tak '$huidig'. Ga eerst terug naar main."
  exit 1
fi

# Ging het een vorige keer halverwege mis, dan sta je nog op de nieuwe tak.
# Draai dan precies hetzelfde commando opnieuw: elke stap hieronder slaat over wat al gedaan is.
trap 'echo; echo "Het ging mis. Er is niets weg. Draai hetzelfde commando opnieuw, of stuur deze melding naar Claude."' ERR

if [ "$huidig" = "main" ]; then
  if [ -z "$(git status --porcelain)" ]; then
    echo "Er zijn geen wijzigingen om vast te leggen."
    exit 1
  fi
  bash scripts/controleer.sh
  git switch --quiet -c "$tak"
fi

git add -A
if [ -n "$(git status --porcelain)" ]; then
  echo "Dit wordt vastgelegd:"
  git status --short
  git -c user.name="Eigenaar" -c user.email="eigenaar@example.invalid" commit --quiet \
    -m "$titel" -m "Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
fi

# Raakt deze wijziging de poort zelf (workflows, scripts, bewakende tests)? Dan beoordeelt de
# gewijzigde versie zichzelf. Dat houden we niet tegen, maar het moet wel opvallen:
# hier op het scherm en bovenaan het wijzigingsverzoek op GitHub.
geraakt="$(git diff --name-only main HEAD | bash scripts/raakt-poort.sh)"
tekst="Alle controles zijn lokaal geslaagd voordat dit is vastgelegd. Mergen kan zodra de poort op GitHub groen is."
if [ -n "$geraakt" ]; then
  echo
  echo "LET OP: deze wijziging raakt de poort zelf. Kijk extra goed voordat je merget:"
  echo "$geraakt" | sed 's/^/  /'
  tekst="LET OP: deze wijziging raakt de poort zelf. Een groene poort zegt hier minder, want de gewijzigde controles beoordelen zichzelf. Kijk deze bestanden na voordat je merget:

$(echo "$geraakt" | sed 's/^/- /')

$tekst"
fi

git push --quiet -u origin "$tak"
if ! gh pr view "$tak" --json number >/dev/null 2>&1; then
  gh pr create --base main --head "$tak" --title "$titel" --body "$tekst"
fi
git switch --quiet main

echo
echo "Klaar: het wijzigingsverzoek staat open. De controles draaien nu op GitHub."
