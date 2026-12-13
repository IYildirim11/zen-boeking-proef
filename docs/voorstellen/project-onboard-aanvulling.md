
## Aanvulling — CI met één poort (13-12-2026)
Geldt voor projecten met een GitHub-repository. Neem dit mee in stap 1, 2 en 4:
- Stap 1: stel vast of er CI is, welke controles verplicht zijn voor mergen, en of de hoofdtak beschermd is.
- Stap 2: voeg aan de tabel toe: "CI met één poort (alle controles verplicht, overgeslagen telt als mislukt) | bij een GitHub-repository".
- Stap 4: ontbreekt het, stel dan het sjabloon uit `~/cc-inrichting/eindtest` voor: `scripts/controleer.sh` (aangepast aan het
  project), `scripts/poort.py`, `.github/workflows/controles.yml` en `ci.yml`, plus `scripts/stukmaakproef.sh` als bewijs.
  Achtergrond en bewijs: `docs/eindrapport-ci-poort.md` in dat project.
- Het aanzetten van de merge-beveiliging is een beveiligingsinstelling: de eigenaar doet dat zelf, na apart akkoord.
- Meld eerlijk: een wijziging kan haar eigen poort aanpassen zolang er geen tweede persoon is die verplicht meekijkt.
