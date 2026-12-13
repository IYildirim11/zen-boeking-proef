import json
import unittest

from scripts.poort import beoordeel

VERPLICHT = ["tests", "typecheck", "geheimen", "semgrep", "pakketten"]


def uitkomsten(**afwijkend):
    basis = {naam: {"result": "success"} for naam in VERPLICHT}
    for naam, uitkomst in afwijkend.items():
        basis[naam] = {"result": uitkomst}
    return json.dumps(basis)


class TestPoort(unittest.TestCase):
    def test_alles_geslaagd_laat_door(self):
        self.assertEqual(beoordeel(uitkomsten(), VERPLICHT), [])

    def test_mislukte_controle_blokkeert(self):
        problemen = beoordeel(uitkomsten(tests="failure"), VERPLICHT)
        self.assertEqual(len(problemen), 1)
        self.assertIn("tests", problemen[0])

    def test_overgeslagen_controle_blokkeert(self):
        self.assertTrue(beoordeel(uitkomsten(semgrep="skipped"), VERPLICHT))

    def test_afgebroken_controle_blokkeert(self):
        self.assertTrue(beoordeel(uitkomsten(geheimen="cancelled"), VERPLICHT))

    def test_ontbrekende_controle_blokkeert(self):
        alles = json.loads(uitkomsten())
        del alles["pakketten"]
        problemen = beoordeel(json.dumps(alles), VERPLICHT)
        self.assertEqual(len(problemen), 1)
        self.assertIn("pakketten", problemen[0])

    def test_onleesbare_uitkomsten_blokkeren(self):
        for kapot in ["", "geen json", "[]", "null", '{"tests": "success"}']:
            with self.subTest(kapot=kapot):
                self.assertTrue(beoordeel(kapot, VERPLICHT))

    def test_lege_lijst_verplichte_controles_blokkeert(self):
        self.assertTrue(beoordeel(uitkomsten(), []))

    def test_hoofdletters_of_spaties_tellen_niet_als_geslaagd(self):
        self.assertTrue(beoordeel(uitkomsten(tests="Success "), VERPLICHT))

    def test_extra_controle_die_mislukt_blokkeert_ook(self):
        # Een controle die wel is meegestuurd maar niet in de lijst staat, telt toch mee.
        problemen = beoordeel(uitkomsten(lint="failure"), VERPLICHT)
        self.assertEqual(len(problemen), 1)
        self.assertIn("lint", problemen[0])

    def test_extra_controle_die_slaagt_laat_door(self):
        self.assertEqual(beoordeel(uitkomsten(lint="success"), VERPLICHT), [])
