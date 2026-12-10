r"""Opt-in SQL proof using a disposable LocalDB database, never the shared database.

PowerShell: $env:INCIDENT_TEST_SQL_SERVER='(localdb)\MSSQLLocalDB'
python -m unittest discover -s tests -p 'test_incident*.py'
"""
import os
from pathlib import Path
import subprocess
import unittest
import uuid

from test_incident_status import SCRIPTS, constraint

ROOT = Path(__file__).resolve().parents[1]
SERVER = os.environ.get("INCIDENT_TEST_SQL_SERVER", "")
NAMES = ("CK_Incident_Status", "CK_Incident_Closure", "CK_Incident_Reason")


@unittest.skipUnless(SERVER, "Set INCIDENT_TEST_SQL_SERVER to opt into disposable LocalDB tests")
class IncidentMigrationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        if not SERVER.lower().startswith("(localdb)\\"):
            raise ValueError("These tests only accept a local disposable LocalDB instance")
        cls.database = "IncidentStatusTest_" + uuid.uuid4().hex
        cls.sql(f"CREATE DATABASE [{cls.database}];", database="master")
        cls.addClassCleanup(lambda: cls.sql(
            f"ALTER DATABASE [{cls.database}] SET SINGLE_USER WITH ROLLBACK IMMEDIATE; "
            f"DROP DATABASE [{cls.database}];", database="master"))

    @classmethod
    def sql(cls, query, *, database=None, succeeds=True):
        result = subprocess.run(
            ["sqlcmd", "-S", SERVER, "-E", "-b", "-l", "15", "-t", "30", "-y", "0",
             "-w", "65535", "-d", database or cls.database],
            input="SET NOCOUNT ON;\n" + query, text=True, capture_output=True, timeout=45)
        if succeeds and result.returncode:
            raise AssertionError(result.stdout + result.stderr)
        if not succeeds and not result.returncode:
            raise AssertionError("Expected SQL to reject the operation")
        return result.stdout + result.stderr

    def assert_status_contract(self):
        self.sql("DELETE FROM dbo.Incident;")
        for status in ("DETECTED", "DISPATCHED", "IN_HANDLING", "PENDING_VERIFICATION", "CLOSED", "DISMISSED"):
            closed = "SYSUTCDATETIME()" if status in ("CLOSED", "DISMISSED") else "NULL"
            self.sql(f"INSERT dbo.Incident VALUES (NEWID(), N'{status}', {closed}, N'Inspected');")
        for values in (
            "N'CANCELLED', SYSUTCDATETIME(), N'Legacy'",
            "N'UNKNOWN', NULL, NULL",
            "N'CLOSED', NULL, NULL",
            "N'DISMISSED', NULL, N'Invalid'",
            "N'DISMISSED', SYSUTCDATETIME(), NULL",
            "N'DISMISSED', SYSUTCDATETIME(), N'   '",
            "N'IN_HANDLING', SYSUTCDATETIME(), NULL",
        ):
            error = self.sql(f"INSERT dbo.Incident VALUES (NEWID(), {values});", succeeds=False)
            self.assertIn("CHECK constraint", error)
        trusted = self.sql("SELECT COUNT(*) FROM sys.check_constraints WHERE "
                           "parent_object_id=OBJECT_ID(N'dbo.Incident') AND is_disabled=0 AND is_not_trusted=0;")
        self.assertEqual("3", trusted.strip())

    def test_upgrade_guard_idempotency_and_fresh_schema_constraints(self):
        self.sql("""
CREATE TABLE dbo.Incident (incident_id uniqueidentifier NOT NULL PRIMARY KEY,
    status nvarchar(30) NOT NULL, closed_at datetime2 NULL, status_reason nvarchar(2000) NULL);
ALTER TABLE dbo.Incident ADD CONSTRAINT CK_Incident_Status CHECK
    (status IN ('DETECTED','DISPATCHED','IN_HANDLING','PENDING_VERIFICATION','CLOSED','DISMISSED','CANCELLED'));
ALTER TABLE dbo.Incident ADD CONSTRAINT CK_Incident_Closure CHECK
    ((status IN ('CLOSED','DISMISSED','CANCELLED') AND closed_at IS NOT NULL)
    OR (status NOT IN ('CLOSED','DISMISSED','CANCELLED') AND closed_at IS NULL));
ALTER TABLE dbo.Incident ADD CONSTRAINT CK_Incident_Reason CHECK
    (status NOT IN ('DISMISSED','CANCELLED') OR LEN(LTRIM(RTRIM(status_reason)))>0 AND status_reason IS NOT NULL);
INSERT dbo.Incident VALUES (NEWID(), 'CLOSED', '2026-12-01', NULL),
    (NEWID(), 'DISMISSED', '2026-12-02', N'False alarm');
""")
        migration = (ROOT / "FA26SE103_Database_V24_Remove_Incident_Cancelled.sql").read_text(encoding="utf-8-sig")
        before = self.sql("SELECT * FROM dbo.Incident ORDER BY incident_id FOR JSON PATH;")
        checks_before = self.sql("SELECT name,definition FROM sys.check_constraints ORDER BY name FOR JSON PATH;")
        self.sql("INSERT dbo.Incident VALUES (NEWID(), 'CANCELLED', '2026-12-03', N'Legacy');")
        self.assertIn("CANCELLED Incidents exist", self.sql(migration, succeeds=False))
        self.assertEqual(checks_before, self.sql("SELECT name,definition FROM sys.check_constraints ORDER BY name FOR JSON PATH;"))
        self.assertEqual("1", self.sql("SELECT COUNT(*) FROM dbo.Incident WHERE status='CANCELLED';").strip())
        # Only disposable fixture data is deleted; the migration itself never repairs legacy rows.
        self.sql("DELETE FROM dbo.Incident WHERE status='CANCELLED';")
        self.sql("ALTER TABLE dbo.Incident ADD CONSTRAINT CK_Unknown_Status CHECK (status <> N'UNKNOWN');")
        self.assertIn("Unknown Incident status constraint", self.sql(migration, succeeds=False))
        self.sql("ALTER TABLE dbo.Incident DROP CONSTRAINT CK_Unknown_Status;")
        self.assertEqual(checks_before, self.sql("SELECT name,definition FROM sys.check_constraints ORDER BY name FOR JSON PATH;"))
        for _ in range(2):
            self.sql(migration)
            self.assertEqual(before, self.sql("SELECT * FROM dbo.Incident ORDER BY incident_id FOR JSON PATH;"))
        self.assert_status_contract()
        for path in SCRIPTS:
            with self.subTest(script=path.name):
                self.sql("DELETE FROM dbo.Incident;" + "\n".join(
                    f"ALTER TABLE dbo.Incident DROP CONSTRAINT {name};" for name in NAMES))
                self.sql("\n".join(constraint(path.read_text(encoding="utf-8-sig"), name) for name in NAMES))
                self.assert_status_contract()


if __name__ == "__main__":
    unittest.main()
