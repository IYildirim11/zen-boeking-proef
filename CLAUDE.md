# Zen Boeking (verzonnen testproject)

Boekingspagina voor een verzonnen yogastudio. Alleen testgegevens.

## Stack
- Voorkant: statische HTML/CSS + TypeScript (`web/app.ts` → `web/app.js`), geen framework, geen bundler.
- Achterkant: Python 3.14, standaardbibliotheek (`api/boeking.py`); nog geen HTTP-endpoint.

## Commando's
- Tests: `python3 -m unittest discover -s tests -t .`
- Typecheck en bouwen: `tsc --strict --noUncheckedIndexedAccess --target es2022 --lib es2022,dom,dom.iterable web/app.ts`
- Lokaal bekijken: `python3 -m http.server 8780 --bind 127.0.0.1 --directory web`
- Alle controles in één keer (tests, typecheck, scans): `bash scripts/controleer.sh`. Dit script is leidend; CI draait hetzelfde.
- Scans los: `semgrep scan --config p/python --config p/typescript --config p/github-actions --metrics=off --error --strict .`, `gitleaks dir . --redact`, `osv-scanner scan source -r .`

## Git en GitHub
- Proef-repo (openbaar, alleen verzonnen gegevens): https://github.com/IYildirim11/zen-boeking-proef
- `main` is beschermd: mergen kan alleen als de controle `controles / poort` geslaagd is, ook voor beheerders.
  Rechtstreeks naar `main` pushen kan niet; elke wijziging gaat via een wijzigingsverzoek.
- Claude mag in dit project niet in de git-map schrijven en `gh` niet gebruiken. Elke git- of GitHub-stap
  draait de eigenaar zelf, als één regel met een uitroepteken ervoor in het Claude-venster in Terminal.
  Geef dus steeds één korte regel; lange regels breken af bij het plakken.
- Wijziging vastleggen en verzoek openen: `bash scripts/wijzigingsverzoek.sh <taknaam> "<titel>"`
  (draait eerst alle controles, mergt niet).
- Mergen, na een groene poort: `cd ~/cc-inrichting/eindtest && gh pr merge <nummer> --merge --delete-branch && git pull --ff-only`
- Uitkomsten van controles kan Claude zelf uitlezen via de openbare GitHub-API (alleen lezen, zonder inlog).
- Vastleggingen gebruiken een verzonnen naam en adres (zit in het script); nooit een echt e-mailadres.
- Werk met één Claude-sessie tegelijk in deze map; twee sessies lopen door elkaar.

## CI
- `scripts/controleer.sh` is leidend; `.github/workflows/controles.yml` draait per controle hetzelfde script.
- `scripts/poort.py` laat alleen door als elke controle "geslaagd" is (overgeslagen of ontbrekend blokkeert).
- Controle toevoegen: naam in `ALLE` en functie `controle_<naam>` in het script, plus een job met dezelfde naam,
  in `needs` en in de argumenten van de poort. `tests/test_ci_opzet.py` bewaakt dat dit gelijk blijft.
- `scripts/stukmaakproef.sh` bewijst dat de controles nog blokkeren; draait ook op GitHub (`proeven.yml`, niet verplicht).
- Raakt een wijziging de poort zelf (workflows, scripts, bewakende tests), dan meldt het hulpscript dat met "LET OP",
  ook bovenaan het verzoek op GitHub (`scripts/raakt-poort.sh`). Het houdt niets tegen; noem het altijd vóór het mergen.
- Achtergrond, bewijs en open punten: `docs/eindrapport-ci-poort.md`.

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
