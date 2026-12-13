# Zen Boeking (verzonnen testproject)

Boekingspagina voor een verzonnen yogastudio. Alleen testgegevens.

## Stack
- Voorkant: statische HTML/CSS + TypeScript (`web/app.ts` → `web/app.js`), geen framework, geen bundler.
- Achterkant: Python 3.14, standaardbibliotheek (`api/boeking.py`); nog geen HTTP-endpoint.

## Commando's
- Tests: `python3 -m unittest discover -s tests -t .`
- Typecheck en bouwen: `tsc --strict --noUncheckedIndexedAccess --target es2022 --lib es2022,dom,dom.iterable web/app.ts`
- Lokaal bekijken: `python3 -m http.server 8780 --bind 127.0.0.1 --directory web`
- Scans: `semgrep scan --config p/python --metrics=off .`, `gitleaks dir .`, `osv-scanner scan source -r .`

## Architectuurregels
- De server (`api/boeking.py`) is leidend voor validatie; `web/app.ts` spiegelt dezelfde regels alleen voor gebruiksgemak.
  Wijzig een regel altijd op beide plekken en voeg een test toe.
- Nooit `eval`/`exec` op invoer.

## Designsysteem
- Organic Biophilic (ui-ux-pro-max): tokens in `web/styles.css` onder `:root`. Leidend; tokens alleen wijzigen als aparte beslissing.

## Niveau N4-onderdelen
- E-mailadressen zijn persoonsgegevens: opslag of verzending van boekingen valt onder N4.

## Hermes-uitsluitingen
Zie `.hermes-uitsluiten`. Nooit in een reviewpakket: `data/`, `exports/`.
