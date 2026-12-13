
## CI-poort in de eindtest (13-12-2026) — ~/cc-inrichting/eindtest

| Onderdeel | Uitkomst |
|---|---|
| Controles | `bash scripts/controleer.sh`: tests, typecheck, geheimen (gitleaks), semgrep (Python, TypeScript, workflows), pakketten (osv-scanner). Lokaal en in CI hetzelfde script |
| Poort | `scripts/poort.py`: alleen "geslaagd" voor elke controle laat door; overgeslagen, afgebroken of ontbrekend blokkeert |
| GitHub | openbare proef-repo IYildirim11/zen-boeking-proef; `main` beschermd, verplichte controle `controles / poort` (bron GitHub Actions), ook voor beheerders |
| Bewijs blokkade | 4 proefverzoeken: goede wijziging toegelaten; falende test, overgeslagen controle en weggehaalde workflow geweigerd |
| Stuk-maak-proeven | `scripts/stukmaakproef.sh` (30 proeven), draait ook op GitHub (`proeven.yml`, wekelijks en bij wijziging van scripts; niet verplicht) |
| /code-review | 9 bevindingen (3 belangrijk); 8 opgelost, 1 bewust open (semgrep-bewijs accepteert een scan van één bestand) |
| /security-review | op de openstaande wijzigingen: geen bevindingen |
| Hermes | niet gedaan (uitgeschakeld voor echte projectcode) |
| Rapport | `docs/eindrapport-ci-poort.md` in het project |

Lessen:
- osv-scanner slaat een pakketbestand zonder lockbestand stil over en eindigt met 0; het script eist nu een lockbestand.
- GitHub telt een overgeslagen verplichte job als geslaagd; daarom één poort-job met `if: always()` als enige verplichte controle.
- Een proef die alleen op "eindigt met een fout" let, kan om de verkeerde reden slagen; elke proef eist nu de verwachte melding.
- Sandbox: ook in een bestaande repository kon Claude in deze sessie niet in `.git` schrijven en `gh` niet gebruiken. Elke git- en
  GitHub-stap draait de eigenaar met `!`. Dit wijkt af van de eerdere notitie "bestaande repositories werken normaal".
- Zonder inlog leest Claude uitkomsten via de openbare GitHub-API; de merge-status komt dan als `unstable` terug in plaats van `BLOCKED`.

Open: een wijziging kan haar eigen poort aanpassen (vraagt review door een tweede persoon); geen gedeelde sjabloon-repo;
proef-repo is openbaar; wijzigingsverzoeken vanaf een fork en een storing bij GitHub niet getest (merge-wachtrij: niet nagegaan).
