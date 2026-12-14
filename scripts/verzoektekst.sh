#!/usr/bin/env bash
# Maakt de tekst voor een wijzigingsverzoek. Leest op de invoer de gewijzigde bestanden
# (één per regel) en zet er "LET OP" boven als daar poortbestanden bij zitten.
#
#   git diff --no-renames --name-only main HEAD | bash scripts/verzoektekst.sh
set -euo pipefail
unset CDPATH
hier="$(cd -- "$(dirname -- "$0")" && pwd)"
geraakt="$(bash "$hier/raakt-poort.sh")"
if [ -n "$geraakt" ]; then
  echo "LET OP: deze wijziging raakt de poort zelf. Een groene poort zegt hier minder, want de gewijzigde controles beoordelen zichzelf. Kijk deze bestanden na voordat je merget:"
  echo
  echo "$geraakt" | sed 's/^/- /'
  echo
fi
echo "Alle controles zijn lokaal geslaagd voordat dit is vastgelegd. Mergen kan zodra de poort op GitHub groen is."
