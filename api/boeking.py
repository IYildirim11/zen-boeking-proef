"""Validatie van boekingen voor de (verzonnen) yogastudio Zen Boeking."""
import re
import unicodedata

LESSEN = {"ochtend", "middag", "avond"}
EMAIL = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
MAX_EMAIL = 254


def _tekst(waarde):
    """Alleen echte tekst telt; None, getallen of lijsten worden leeg."""
    return waarde if isinstance(waarde, str) else ""


def _heeft_stuurtekens(tekst):
    return any(unicodedata.category(t) in ("Cc", "Cf") for t in tekst)


def valideer_boeking(data):
    if not isinstance(data, dict):
        return {"invoer": "Ongeldige invoer."}, None
    fouten = {}
    naam = _tekst(data.get("naam")).strip()
    email = _tekst(data.get("email")).strip()
    les = _tekst(data.get("les"))
    if not naam or len(naam) > 80 or _heeft_stuurtekens(naam):
        fouten["naam"] = "Vul je naam in (maximaal 80 tekens)."
    if len(email) > MAX_EMAIL or not EMAIL.match(email):
        fouten["email"] = "Vul een geldig e-mailadres in."
    if les not in LESSEN:
        fouten["les"] = "Kies een bestaande les."
    ruw = _tekst(data.get("aantal")).strip()
    aantal = int(ruw) if re.fullmatch(r"[1-8]", ruw) else None
    if aantal is None:
        fouten["aantal"] = "Kies 1 tot 8 personen."
    return fouten, {"naam": naam, "email": email, "les": les, "aantal": aantal}
