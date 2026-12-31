"""Offline structural contracts only: never opens a SQL connection."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCHEMAS = [ROOT / "Setup/FA26SE103_Create_Schema.sql",
           *sorted((ROOT / "Demo").glob("*_Database_*.sql")),
           ROOT / "Demo/Practice/FA26SE103_Practice_FULL_RESET_2026-12-13_0600.sql"]


class TrafficObstructionSchemaTests(unittest.TestCase):
    def test_full_schemas_include_both_tables(self):
        for path in SCHEMAS:
            with self.subTest(script=path.name):
                sql = path.read_text(encoding="utf-8-sig")
                self.assertEqual(1, sql.count("CREATE TABLE dbo.ObstructionObject"))
                self.assertEqual(1, sql.count("CREATE TABLE dbo.TrafficMetricBucket"))
                self.assertIn("PRIMARY KEY(zone_id,bucket_utc,camera_id,source_type)", sql)
                self.assertEqual(1, sql.count("max_wait_seconds int NULL"))
                self.assertEqual(1, sql.count("CREATE TABLE dbo.CheckoutMetricBucket"))

    def test_checkout_metrics_match_the_migration(self):
        def table(path):
            sql = path.read_text(encoding="utf-8-sig")
            start = sql.index("CREATE TABLE dbo.CheckoutMetricBucket")
            return re.sub(r"\s+", " ", sql[start:sql.index("CREATE INDEX IX_CheckoutMetricBucket_Period", start)]).strip()

        expected = table(ROOT / "FA26SE103_Database_V35_Checkout_Metrics_And_Task_Type_Links.sql")
        for path in SCHEMAS:
            with self.subTest(script=path.name):
                self.assertEqual(expected, table(path))

    def test_migrations_only_add(self):
        for name in ("V31_Obstruction_Objects", "V32_Traffic_Source", "V33_Traffic_Wait"):
            sql = (ROOT / f"FA26SE103_Database_{name}.sql").read_text(encoding="utf-8")
            code = re.sub(r"--[^\n]*", "", sql)
            self.assertNotRegex(code, r"(?i)\b(DELETE|TRUNCATE|UPDATE|MERGE)\b|DROP\s+(TABLE|COLUMN)")


if __name__ == "__main__":
    unittest.main()
