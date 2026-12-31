"""Offline contracts only: never opens a SQL connection."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SEED = (ROOT / "Demo/FA26SE103_Database_Initial_Schema.sql").read_text(encoding="utf-8")


class DemoSeedTests(unittest.TestCase):
    def test_seed_contains_the_same_manager_top_up(self):
        top_up = (ROOT / "Demo/FA26SE103_Manager_TopUp.sql").read_text(encoding="utf-8")
        embedded = SEED.split("-- BEGIN MANAGER TOP-UP\n")[1].split("-- END MANAGER TOP-UP\n")[0]
        self.assertEqual(top_up.strip(), embedded.strip())

    def test_seed_contains_the_v34_values(self):
        row = re.compile(r"\(N'crowd_heatmap\.[^)]*\)")
        v34 = (ROOT / "FA26SE103_Database_V34_Crowd_Heatmap_Settings.sql").read_text(encoding="utf-8")
        self.assertEqual(4, len(row.findall(v34)))
        self.assertEqual(row.findall(v34), row.findall(SEED))


if __name__ == "__main__":
    unittest.main()
