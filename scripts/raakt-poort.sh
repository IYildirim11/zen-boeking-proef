#!/usr/bin/env bash
# Leest bestandsnamen (één per regel) en geeft terug welke daarvan bij de poort horen:
# de workflows, de scripts en de tests die de opzet bewaken. Een wijziging daarin kan de
# controles afzwakken en wordt door haar eigen, gewijzigde versie beoordeeld. Dit script
# houdt niets tegen; het maakt alleen zichtbaar dat er extra goed gekeken moet worden.
#
#   git diff --name-only main HEAD | bash scripts/raakt-poort.sh
set -euo pipefail
while IFS= read -r pad; do
  case "$pad" in
    .github/*|scripts/*|tests/test_ci_opzet.py|tests/test_poort.py|tests/test_raakt_poort.py|.semgrepignore|.gitleaksignore|.gitleaks.toml)
      echo "$pad" ;;
  esac
done
