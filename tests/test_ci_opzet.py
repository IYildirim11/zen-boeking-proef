"""De lijst met verplichte controles staat op meerdere plekken; die moeten gelijk blijven."""
import pathlib
import re
import unittest

WORTEL = pathlib.Path(__file__).resolve().parent.parent
SCRIPT = (WORTEL / "scripts" / "controleer.sh").read_text()
WORKFLOW = (WORTEL / ".github" / "workflows" / "controles.yml").read_text()


def namen_in_script():
    return re.search(r"^ALLE=\(([^)]*)\)", SCRIPT, re.M).group(1).split()


class TestCiOpzet(unittest.TestCase):
    def test_script_heeft_controles(self):
        self.assertTrue(namen_in_script())

    def test_elke_controle_heeft_een_functie(self):
        for naam in namen_in_script():
            self.assertRegex(SCRIPT, rf"(?m)^controle_{naam}\(\) \{{")

    def test_jobs_zijn_de_controles_plus_poort(self):
        onder_jobs = WORKFLOW.split("\njobs:\n", 1)[1]
        jobs = re.findall(r"(?m)^  ([A-Za-z0-9_-]+):\s*$", onder_jobs)
        self.assertEqual(sorted(jobs), sorted(namen_in_script() + ["poort"]))

    def test_elke_job_draait_zijn_eigen_controle(self):
        for naam in namen_in_script():
            self.assertIn(f"run: bash scripts/controleer.sh {naam}\n", WORKFLOW)

    def test_poort_wacht_op_alle_controles(self):
        needs = re.search(r"needs: \[([^\]]*)\]", WORKFLOW).group(1).replace(",", " ").split()
        self.assertEqual(sorted(needs), sorted(namen_in_script()))

    def test_poort_krijgt_alle_namen_mee(self):
        argumenten = re.search(r"scripts/poort\.py (.+)\n", WORKFLOW).group(1).split()
        self.assertEqual(sorted(argumenten), sorted(namen_in_script()))

    def test_poort_draait_altijd(self):
        self.assertIn("if: ${{ always() }}", WORKFLOW)


class TestProevenWorkflow(unittest.TestCase):
    """De proeven-workflow installeert dezelfde hulpmiddelen; versies mogen niet uiteenlopen."""

    def setUp(self):
        self.proeven = (WORTEL / ".github" / "workflows" / "proeven.yml").read_text()

    def test_zelfde_versies_en_controlesommen(self):
        for naam in ["SEMGREP_VERSIE", "GITLEAKS_VERSIE", "GITLEAKS_SHA256", "OSV_VERSIE", "OSV_SHA256"]:
            patroon = rf'(?m)^  {naam}: "([^"]+)"$'
            self.assertEqual(re.findall(patroon, self.proeven), re.findall(patroon, WORKFLOW), naam)
            self.assertEqual(len(re.findall(patroon, WORKFLOW)), 1, naam)

    def test_zelfde_typescript_python_en_node(self):
        def standaard(naam):
            return re.search(rf'(?m)^      {naam}:\n        type: string\n        default: "([^"]+)"$', WORKFLOW).group(1)
        self.assertIn(f'  TYPESCRIPT_VERSIE: "{standaard("typescript-versie")}"\n', self.proeven)
        self.assertIn(f'python-version: "{standaard("python-versie")}"\n', self.proeven)
        self.assertIn(f'node-version: "{standaard("node-versie")}"\n', self.proeven)

    def test_zelfde_vastgezette_acties(self):
        acties = lambda tekst: set(re.findall(r"uses: (actions/[^\s]+)", tekst))
        self.assertTrue(acties(self.proeven))
        self.assertLessEqual(acties(self.proeven), acties(WORKFLOW))

    def test_draait_de_stukmaakproef_met_alleen_leesrechten(self):
        self.assertIn("run: bash scripts/stukmaakproef.sh\n", self.proeven)
        self.assertIn("permissions:\n  contents: read\n", self.proeven)
