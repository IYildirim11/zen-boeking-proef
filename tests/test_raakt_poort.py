"""De waarschuwing 'deze wijziging raakt de poort' moet de juiste bestanden herkennen."""
import pathlib
import subprocess
import unittest

WORTEL = pathlib.Path(__file__).resolve().parent.parent


def geraakt(*paden: str) -> list[str]:
    uit = subprocess.run(
        ["bash", str(WORTEL / "scripts" / "raakt-poort.sh")],
        input="".join(p + "\n" for p in paden), capture_output=True, text=True, check=True,
    )
    return uit.stdout.splitlines()


class TestRaaktPoort(unittest.TestCase):
    def test_gewone_wijziging_geeft_niets(self):
        self.assertEqual(geraakt("api/boeking.py", "web/app.ts", "docs/x.md", "tests/test_boeking.py"), [])

    def test_workflows_scripts_en_bewakende_tests_worden_genoemd(self):
        poort = [".github/workflows/ci.yml", "scripts/controleer.sh", "scripts/poort.py",
                 "tests/test_ci_opzet.py", "tests/test_poort.py", ".semgrepignore"]
        self.assertEqual(geraakt("api/boeking.py", *poort), poort)

    def test_lege_invoer_geeft_niets(self):
        self.assertEqual(geraakt(), [])

    def test_hulpscript_gebruikt_de_waarschuwing(self):
        tekst = (WORTEL / "scripts" / "wijzigingsverzoek.sh").read_text()
        self.assertIn("scripts/raakt-poort.sh", tekst)
        self.assertIn("LET OP: deze wijziging raakt de poort zelf", tekst)


if __name__ == "__main__":
    unittest.main()
