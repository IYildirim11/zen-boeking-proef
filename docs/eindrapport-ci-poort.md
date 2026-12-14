# Eindrapport stap 1: CI-opzet met één poort

Datum: 13 december 2026. Niveau: N4 (CI is infrastructuur). Alleen verzonnen testgegevens.

## Uitkomst in het kort

Elke wijziging doorloopt vijf verplichte controles. Eén afsluitende controle, de **poort**,
slaagt alleen als alle vijf echt gedraaid en geslaagd zijn. GitHub laat mergen naar `main`
alleen toe als de poort geslaagd is. Dat is op GitHub bewezen met vier proefwijzigingen.

## Wat er is gebouwd

| Bestand | Wat het doet |
|---|---|
| `scripts/controleer.sh` | Draait de controles: `tests`, `typecheck`, `geheimen`, `semgrep`, `pakketten`. Lokaal en in CI hetzelfde script. Bij twijfel mislukt het. |
| `scripts/poort.py` | Laat alleen door als elke controle "geslaagd" is. Mislukt, overgeslagen, afgebroken of ontbrekend blokkeert. |
| `.github/workflows/controles.yml` | Eén taak per controle plus de poort. Vaste versies, alleen leesrechten. |
| `.github/workflows/ci.yml` | Startbestand: draait bij elk wijzigingsverzoek en bij elke wijziging op `main`. |
| `scripts/stukmaakproef.sh` | Lokaal bewijs: maakt in een tijdelijke kopie per proef één ding stuk en eist de juiste foutmelding. |
| `scripts/github-proef.sh` | Bewijs op GitHub: zet vier proefwijzigingen klaar en probeert ze te mergen. |
| `tests/test_poort.py`, `tests/test_ci_opzet.py` | Tests voor de poort, en een test die bewaakt dat de lijst met controles overal gelijk is. |

Alles dagelijks draaien: `bash scripts/controleer.sh`.

## Bewijs lokaal

| Commando | Uitkomst |
|---|---|
| `bash scripts/controleer.sh` | `Ran 37 tests … OK`, `UITKOMST: alle 5 controles geslaagd`, exit 0 |
| `bash scripts/stukmaakproef.sh` | `Proeven geslaagd: 33, gefaald: 0`, exit 0 |
| `gitleaks git . --redact` | `1 commits scanned`, `no leaks found`, exit 0 |
| semgrep, brede regelset, op het nieuwe werk | `Ran 327 rules on 6 files: 0 findings`, exit 0 |
| osv-scanner | Niets te scannen: er zijn geen pakketbestanden. Dat is geen "0 kwetsbaarheden". |

De 33 lokale proeven dekken onder meer: een falende test, geen tests gevonden, een typefout,
een verouderde `app.js`, een verzonnen geheim (dat niet leesbaar in het log komt), onveilige code,
een kwetsbaar pakket, geen netwerk, een pakketbestand zonder lockbestand, een ontbrekend
hulpmiddel, en de poort bij mislukt, overgeslagen, afgebroken en ontbrekend.

## Bewijs op GitHub

Proef-repo (openbaar): https://github.com/IYildirim11/zen-boeking-proef

Instelling op `main`, uitgelezen bij GitHub: beschermd, verplichte controle `controles / poort`
met als bron GitHub Actions, geldt voor iedereen, ook beheerders.

Eerste run op `main` (vastlegging `6e7d26c`): alle vijf controles en de poort geslaagd.

| Verzoek | Proef | Controles | Poort | Merge-status | Mergepoging | Na afloop |
|---|---|---|---|---|---|---|
| #1 | A: goede wijziging | alle vijf geslaagd | geslaagd | `CLEAN` | toegelaten | gemerged |
| #2 | B: falende test | `tests` mislukt | mislukt | `BLOCKED` | geweigerd | open, niet gemerged |
| #3 | C: `semgrep` overgeslagen | de rest geslaagd | mislukt | `BLOCKED` | geweigerd | open, niet gemerged |
| #4 | D: workflow weggehaald | geen enkele gemeld | meldt zich niet | `BLOCKED` | geweigerd | open, niet gemerged |

Wat dit aantoont:

- Een mislukte verplichte controle blokkeert de merge (B).
- Een overgeslagen controle blokkeert ook, terwijl alle andere groen waren (C).
  GitHub telt "overgeslagen" zelf als goed; de poort vangt dat af.
- Een controle die helemaal niet draait blokkeert ook (D).
- De blokkade gold ook voor de beheerder.
- Een goede wijziging komt er gewoon door (A).

Hoe elk gegeven is verkregen:

- Kolommen "Controles", "Poort" en "Na afloop": rechtstreeks uitgelezen bij GitHub.
- Kolom "Merge-status" en de weigermelding (`not mergeable: the base branch policy prohibits the merge`):
  uit de uitvoer van commando's die de eigenaar zelf draaide. Deze zijn gezien als samenvatting,
  niet als ruwe uitvoer.

## Bevindingen onderweg, verwerkt

Twee onafhankelijke controles (opbouw en beveiliging) hebben het werk nagelopen. Verwerkt:

- De poort keek alleen naar opgegeven namen. Nu telt alles mee wat hij binnenkrijgt.
- osv-scanner slaat een pakketbestand zonder lockbestand stil over (met een proef bevestigd).
  Het script keurt dat nu af.
- osv-scanner meldde zonder netwerk "0 vulnerabilities". Het script keurt een uitkomst met
  een foutmelding af.
- Een gevonden geheim kwam leesbaar in het log. Nu afgeschermd.
- In CI wordt ook de geschiedenis op geheimen doorzocht.
- Vier poort-proeven slaagden eerst om de verkeerde reden (de proef stuurde ongeldige invoer).
  Elke proef eist nu de juiste melding.

## Open punten

1. **Een wijziging kan haar eigen poort aanpassen** (script, poort of workflow). Alleen te sluiten
   met verplichte review op `.github/` en `scripts/`. Met één eigenaar zonder tweede persoon is
   dat niet af te dwingen.
2. Opgelost na het rapport: semgrep kijkt nu ook naar de voorkant (TypeScript) en de workflowbestanden,
   met twee proeven erbij.
3. "Herbruikbaar" is nu "kopieerbaar": een volgend project neemt de bestanden over. Er is nog geen
   gedeelde sjabloon-repo.
4. Opgelost na het rapport: de stuk-maak-proeven draaien automatisch op GitHub (`proeven.yml`):
   wekelijks en bij elke wijziging aan `scripts/`, `tests/` of `.github/`. Niet verplicht voor mergen.
5. Semgrep en TypeScript hebben in CI een vaste versie, maar geen controlesom.
6. De proef-repo is openbaar en de merge-beveiliging staat er nog aan. Na afloop kan de repo
   privé worden gezet of worden verwijderd; dat is een keuze van de eigenaar.

Opgeruimd na de proef (nagekeken bij GitHub): verzoeken #2, #3 en #4 zijn gesloten, alle
proeftakken zijn weg, op GitHub staat alleen nog `main`, en de lokale map loopt gelijk.
Dit rapport en `scripts/github-proef.sh` zijn via een wijzigingsverzoek vastgelegd, dat zelf
door de poort moest.

## Niet nagekeken of niet gedaan

- Hermes-review: uitgeschakeld voor echte projectcode. Niet gedaan.
- Wijzigingsverzoeken vanaf een kopie van iemand anders (fork): niet getest; daarvoor is een tweede GitHub-account nodig.
  Verwachting, niet gemeten: zolang zo'n verzoek geen uitslag van de poort heeft, blijft het geblokkeerd (zelfde werking als proef D).
- Een storing bij GitHub zelf: niet na te bootsen. Verwachting: geen uitslag betekent geblokkeerd (proef D).
- De merge-wachtrij: niet nagegaan of die op deze repo beschikbaar is; de workflow reageert er wel op (`merge_group`).
- Toetsenbord, schermlezer en de echte telefoon: niet van toepassing, er is geen schermwerk gewijzigd.

## Reviews achteraf (toen er git was)

- `/code-review` op scripts, workflows en tests: 9 bevindingen, 3 belangrijk. Opgelost (8):
  een proef die nooit kon falen, lockbestand-controle voor meer soorten pakketbestanden, het hulpscript voor
  wijzigingsverzoeken is na een fout opnieuw te draaien, de foutzoeker van osv-scanner leest alleen het foutkanaal,
  `pyproject.toml` wordt echt uitgelezen, de typecheck weigert een onbekend `.ts`-bestand, en twee tests zijn strenger.
  De negende is daarna ook opgelost: het bewijs dat semgrep echt scande was "minstens één bestand".
  Aangetoond: met een `.semgrepignore` die alle eigen code uitsloot meldde de controle "geslaagd" op 3 bestanden.
  Nu somt het script zelf de eigen Python-, TypeScript- en workflowbestanden op en eist het dat elk daarvan in
  de lijst staat die semgrep zelf bijhoudt van bekeken bestanden. Er is een proef voor toegevoegd.
  Een eerste versie vergeleek alleen aantallen; die klopten toevallig (9 en 9) en die versie is vervangen.
  Let op: testmappen slaat semgrep standaard over; die vallen dus buiten deze controle.
- `/security-review` op die wijzigingen: geen bevindingen.
- Tegenproef gedaan: met gitleaks expres in uitgebreide stand zonder afscherming faalt de proef "geheim niet in het log" nu wel.

## Waarschuwing bij een wijziging aan de poort zelf

Een wijziging die de workflows, de scripts of de bewakende tests aanpast, wordt beoordeeld door haar eigen,
gewijzigde versie. Echt dichtzetten kan alleen met een tweede persoon die verplicht meekijkt (GitHub: een
auteur kan het eigen verzoek niet goedkeuren) of met regels die alleen voor privé-repo's of organisaties bestaan.
Wat er nu is: `scripts/raakt-poort.sh` herkent zulke bestanden, en het hulpscript voor wijzigingsverzoeken zet
dan "LET OP" op het scherm en bovenaan het verzoek op GitHub, met de lijst van bestanden. Dit houdt niets
tegen; het maakt het zichtbaar op het moment dat de eigenaar merget. Wie het hulpscript omzeilt, krijgt geen waarschuwing.

## Tweede code-review (verzoek 10, 11 en 12)

Zeven bevindingen, drie belangrijk; alle zeven opgelost. Eerst aangetoond: een verplaatst poortbestand gaf geen
waarschuwing, en onveilige code in `api/test/` werd niet bekeken terwijl de controle "geslaagd" meldde.
- De waarschuwing kijkt nu zonder hernoem-herkenning, zodat de oude plek van een verplaatst bestand meetelt.
- Bestaat het verzoek al, dan wordt de tekst op GitHub bijgewerkt.
- Alleen de eigen map `tests/` valt buiten de semgrep-dekking; code in een andere map die "test" heet laat de controle falen.
- De dekking kent nu ook JavaScript, en bestandsnamen met bijzondere tekens vallen niet meer weg.
- De tekst van het verzoek komt uit `scripts/verzoektekst.sh` en wordt met echte invoer getest.
Niet aangetoond met een proef: de bijzondere tekens en het bijwerken van een bestaand verzoek.

## Voorstellen (niet doorgevoerd)

- `CLAUDE.md` van dit project: bij "Commando's" verwijzen naar `bash scripts/controleer.sh`,
  zodat er één waarheid is. De losse semgrep-regel mist daar nu `--error`.
- De algemene Claude-map (register, Project Onboard) is niet aangeraakt.
