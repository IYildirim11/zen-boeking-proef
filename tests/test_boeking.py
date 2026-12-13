import unittest

from api.boeking import valideer_boeking


class TestValideerBoeking(unittest.TestCase):
    def geldig(self, **wijziging):
        data = {"naam": "Test Persoon", "email": "test@voorbeeld.invalid", "les": "ochtend", "aantal": "2"}
        data.update(wijziging)
        return data

    def test_geldige_boeking(self):
        fouten, boeking = valideer_boeking(self.geldig())
        self.assertEqual(fouten, {})
        self.assertIsNotNone(boeking)
        assert boeking is not None
        self.assertEqual(boeking["aantal"], 2)

    def test_lege_naam(self):
        fouten, _ = valideer_boeking(self.geldig(naam="  "))
        self.assertIn("naam", fouten)

    def test_ongeldig_email(self):
        fouten, _ = valideer_boeking(self.geldig(email="geen-email"))
        self.assertIn("email", fouten)

    def test_onbekende_les(self):
        fouten, _ = valideer_boeking(self.geldig(les="nacht"))
        self.assertIn("les", fouten)

    def test_aantal_buiten_bereik(self):
        for waarde in ["0", "9", "-1", "twee", "1e3", "__import__('os')"]:
            fouten, _ = valideer_boeking(self.geldig(aantal=waarde))
            self.assertIn("aantal", fouten, waarde)

    def test_geen_tekst_wordt_geweigerd(self):
        fouten, _ = valideer_boeking(self.geldig(naam=None))
        self.assertIn("naam", fouten)

    def test_invoer_moet_velden_zijn(self):
        fouten, boeking = valideer_boeking(["geen", "dict"])
        self.assertIn("invoer", fouten)
        self.assertIsNone(boeking)

    def test_te_lang_email(self):
        fouten, _ = valideer_boeking(self.geldig(email="a" * 250 + "@v.nl"))
        self.assertIn("email", fouten)

    def test_stuurtekens_in_naam(self):
        fouten, _ = valideer_boeking(self.geldig(naam="Test\u0000Persoon"))
        self.assertIn("naam", fouten)

    def test_geen_code_uitvoering_via_aantal(self):
        # Een geldig ogende uitkomst (2) mag niet via een expressie bereikt worden.
        fouten, _ = valideer_boeking(self.geldig(aantal="len('ab')"))
        self.assertIn("aantal", fouten)


if __name__ == "__main__":
    unittest.main()
