"""Contract checks for the maintained schema/seed entry points (stdlib only)."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = [ROOT / "Setup/FA26SE103_Create_Schema.sql", *sorted((ROOT / "Demo").glob("*_Database_*.sql"))]
STATUSES = {"DETECTED", "DISPATCHED", "IN_HANDLING", "PENDING_VERIFICATION", "CLOSED", "DISMISSED"}


def constraint(sql, name):
    return next(line for line in sql.splitlines() if f"CONSTRAINT [{name}] CHECK" in line)


class IncidentStatusTests(unittest.TestCase):
    def test_unused_zone_metric_is_absent_but_operational_measurements_remain(self):
        for path in SCRIPTS:
            with self.subTest(script=path.name):
                sql = path.read_text(encoding="utf-8-sig")
                self.assertFalse("ZoneMetric" in sql, f"Unused ZoneMetric DDL remains in {path.name}")
                for name in ("Zone", "Camera", "OperationalEvent"):
                    self.assertTrue(f"CREATE TABLE [dbo].[{name}]" in sql, f"Missing {name} in {path.name}")
                self.assertTrue("[metric_value] [decimal](18, 4)" in sql, f"Missing operational measurement in {path.name}")

    def test_incident_status_catalog_excludes_cancelled(self):
        for path in SCRIPTS:
            with self.subTest(script=path.name):
                sql = path.read_text(encoding="utf-8-sig")
                allowed = set(re.findall(r"\[status\]=N'([^']+)'", constraint(sql, "CK_Incident_Status")))
                self.assertEqual(STATUSES, allowed)

    def test_only_closed_and_dismissed_are_terminal(self):
        for path in SCRIPTS:
            with self.subTest(script=path.name):
                sql = path.read_text(encoding="utf-8-sig")
                terminal = set(re.findall(r"\[status\]=N'([^']+)'", constraint(sql, "CK_Incident_Closure")))
                self.assertEqual({"CLOSED", "DISMISSED"}, terminal)
                self.assertNotIn("CANCELLED", constraint(sql, "CK_Incident_Reason"))
                self.assertIn("DISMISSED", constraint(sql, "CK_Incident_Reason"))

    def test_task_offer_cancellation_is_preserved(self):
        for path in SCRIPTS:
            with self.subTest(script=path.name):
                sql = path.read_text(encoding="utf-8-sig")
                self.assertIn("CANCELLED", constraint(sql, "CK_TaskOffer_Status"))

    def test_current_incident_seed_does_not_cancel_incidents(self):
        for path in SCRIPTS:
            with self.subTest(script=path.name):
                sql = path.read_text(encoding="utf-8-sig")
                inserts = re.findall(r"INSERT\s+dbo\.\[?Incident\]?\s*\(.*?;", sql, re.I | re.S)
                for statement in inserts:
                    self.assertNotIn("'CANCELLED'", statement)


if __name__ == "__main__":
    unittest.main()
