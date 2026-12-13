"""Poort: laat alleen door als elke verplichte controle echt is geslaagd.

Elke andere uitkomst (mislukt, overgeslagen, afgebroken, ontbrekend,
onleesbaar) blokkeert. Bij twijfel is het antwoord altijd: niet doorlaten.

Gebruik in CI: geef de uitkomsten door via `env:` (nooit rechtstreeks in een
`run:`-regel plakken) en start met `python3 -I`, zodat een toevallig bestand
naast dit script niet in plaats van de standaardbibliotheek wordt geladen:

    env:
      UITKOMSTEN: ${{ toJSON(needs) }}
    run: python3 -I scripts/poort.py tests typecheck ...
"""
import json
import os
import sys


def beoordeel(uitkomsten_json, verplicht):
    """Geeft een lijst met problemen terug; een lege lijst betekent doorlaten."""
    if not verplicht:
        return ["Er zijn geen verplichte controles opgegeven."]
    try:
        uitkomsten = json.loads(uitkomsten_json)
    except (TypeError, ValueError):
        return ["De uitkomsten van de controles zijn niet leesbaar."]
    if not isinstance(uitkomsten, dict):
        return ["De uitkomsten van de controles hebben een onverwachte vorm."]
    problemen = []
    # Verplichte namen moeten er zijn; alles wat verder is meegestuurd telt ook mee.
    for naam in list(verplicht) + sorted(set(uitkomsten) - set(verplicht)):
        controle = uitkomsten.get(naam)
        if naam not in uitkomsten:
            problemen.append(f"{naam}: niet uitgevoerd (ontbreekt)")
        elif not isinstance(controle, dict):
            problemen.append(f"{naam}: uitkomst heeft een onverwachte vorm")
        elif controle.get("result") != "success":
            problemen.append(f"{naam}: {controle.get('result')!r} in plaats van 'success'")
    return problemen


def main(argv):
    problemen = beoordeel(os.environ.get("UITKOMSTEN", ""), argv[1:])
    if problemen:
        print("POORT DICHT: mergen is niet toegestaan.")
        for probleem in problemen:
            print(f"  - {probleem}")
        return 1
    print(f"POORT OPEN: alle {len(argv) - 1} verplichte controles zijn geslaagd.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
