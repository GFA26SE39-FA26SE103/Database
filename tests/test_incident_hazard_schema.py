"""Offline structural contracts only: never opens a SQL connection."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCHEMAS = [ROOT / "Setup/FA26SE103_Create_Schema.sql",
           *sorted((ROOT / "Demo").glob("*_Database_*.sql")),
           ROOT / "Demo/Practice/FA26SE103_Practice_FULL_RESET_2026-12-13_0600.sql"]
MIGRATION = ROOT / "FA26SE103_Database_V30_Hazard_Incident_Rules.sql"


def check(sql, name):
    return next(line for line in sql.splitlines() if f"CONSTRAINT [{name}] CHECK" in line)


class HazardSchemaTests(unittest.TestCase):
    def test_sql_lexical_structure(self):
        # Not a SQL Server parser: catch basic quote/comment/parenthesis damage offline.
        for path in [*SCHEMAS, MIGRATION]:
            with self.subTest(script=path.name):
                sql = path.read_text(encoding="utf-8-sig")
                tokens = re.compile(r"'(?:[^']|'')*'|\[(?:[^\]]|\]\])*\]|--[^\n]*|/\*.*?\*/", re.S)
                code = tokens.sub("", sql)
                self.assertNotIn("'", code, "Unterminated SQL string")
                self.assertNotIn("/*", code, "Unterminated SQL comment")
                depth = 0
                for char in code:
                    if char == "(":
                        depth += 1
                    elif char == ")":
                        depth -= 1
                    self.assertGreaterEqual(depth, 0, "Unexpected closing parenthesis")
                self.assertEqual(0, depth, "Unclosed SQL parenthesis")

    def test_detection_shape_and_fallen_methods_preserved(self):
        for path in SCHEMAS:
            with self.subTest(script=path.name):
                sql = path.read_text(encoding="utf-8-sig")
                self.assertTrue("detector_code" not in sql, "Detector column remains")
                self.assertEqual(1, sql.count("CREATE TABLE [dbo].[IncidentDetection]"))
                self.assertIn("CONSTRAINT [PK_IncidentDetection] PRIMARY KEY CLUSTERED ([incident_id])", sql)
                self.assertIn("[track_id] [int] NULL", sql)
                self.assertIn("[detection_method] [nvarchar](30) NOT NULL", sql)
                self.assertIn("[track_id] IS NULL OR [track_id]>(0)", check(sql, "CK_IncidentDetection_Track"))
                self.assertEqual({"POSE", "BOX", "SPILL", "OBSTRUCTION"},
                                 set(re.findall(r"N'([^']+)'", check(sql, "CK_IncidentDetection_Method"))))
                for name in ("UX_IncidentDetection_Episode", "IX_IncidentDetection_Camera_Zone_Open",
                             "CK_IncidentDetection_Confidence", "CK_IncidentDetection_Metadata",
                             "CK_IncidentDetection_Times"):
                    self.assertIn(name, sql)
                self.assertIn("AI_DETECTION", check(sql, "CK_Incident_Source"))

    def test_rule_outcomes_and_strict_event_thresholds(self):
        for path in SCHEMAS:
            with self.subTest(script=path.name):
                sql = path.read_text(encoding="utf-8-sig")
                rule = sql.split("CREATE TABLE [dbo].[MonitoringRule]", 1)[1].split("TEXTIMAGE_ON", 1)[0]
                for column in ("warning_threshold", "critical_threshold", "threshold_unit"):
                    self.assertRegex(rule, rf"\[{column}\].*? NULL,")
                    self.assertNotRegex(rule, rf"\[{column}\].*?NOT NULL")
                self.assertIn("[incident_type_id] [uniqueidentifier] NULL", rule)
                self.assertIn("FK_MonitoringRule_IncidentType", sql)
                outcome = check(sql, "CK_MonitoringRule_ExactlyOneOutcome")
                for fragment in ("[event_type_id] IS NOT NULL AND [incident_type_id] IS NULL",
                                 "[event_type_id] IS NULL AND [incident_type_id] IS NOT NULL"):
                    self.assertIn(fragment, outcome)
                for column in ("warning_threshold", "critical_threshold"):
                    self.assertIn(f"[{column}] IS NOT NULL", check(sql, "CK_MonitoringRule_Thresholds"))
                self.assertIn("[critical_threshold]>[warning_threshold]", check(sql, "CK_MonitoringRule_Thresholds"))
                self.assertIn("[threshold_unit] IS NOT NULL", check(sql, "CK_MonitoringRule_Unit"))
                for name in ("Sustain", "ClearDuration", "Cooldown", "ParametersJson"):
                    self.assertIn(f"CK_MonitoringRule_{name}", sql)
                # No automatic opt-in: maintained runtime seeds only create event rules.
                for insert in re.findall(r"INSERT\s+dbo\.MonitoringRule\b.*?;", sql, re.I | re.S):
                    self.assertNotIn("'INCIDENT'", insert)

    def test_existing_hazard_task_mapping_is_unambiguous(self):
        for path in SCHEMAS:
            with self.subTest(script=path.name):
                sql = path.read_text(encoding="utf-8-sig")
                mappings = re.findall(r"\('(SPILL_BROKEN_EQUIPMENT|PATHWAY_OBSTRUCTION)', '(TT-\d+)'\)", sql)
                self.assertEqual({("SPILL_BROKEN_EQUIPMENT", "TT-06"),
                                  ("PATHWAY_OBSTRUCTION", "TT-10")}, set(mappings))

    def test_incident_thresholds_and_unit_must_be_null(self):
        for path in [*SCHEMAS, MIGRATION]:
            with self.subTest(script=path.name):
                sql = path.read_text(encoding="utf-8-sig").replace("''", "'")
                self.assertIn("([outcome_type]=N'INCIDENT' AND [warning_threshold] IS NULL AND [critical_threshold] IS NULL)",
                              check(sql, "CK_MonitoringRule_Thresholds"))
                self.assertIn("([outcome_type]=N'INCIDENT' AND [threshold_unit] IS NULL)",
                              check(sql, "CK_MonitoringRule_Unit"))
                for name in ("Thresholds", "Unit"):
                    self.assertIn("OR ([outcome_type]=N'OPERATIONAL_EVENT' AND ",
                                  check(sql, f"CK_MonitoringRule_{name}"))

    def test_incident_rule_uniqueness_is_filtered_and_migration_guarded(self):
        index = "UX_MonitoringRule_Config_IncidentType"
        pattern = (rf"CREATE UNIQUE NONCLUSTERED INDEX \[{index}\] ON \[dbo\]\.\[MonitoringRule\]"
                   r"\s*\(\s*\[config_id\]\s*,\s*\[incident_type_id\]\s*\)"
                   r"\s*WHERE \[outcome_type\]=N'INCIDENT' AND \[incident_type_id\] IS NOT NULL;")
        for path in [*SCHEMAS, MIGRATION]:
            with self.subTest(script=path.name):
                sql = path.read_text(encoding="utf-8-sig").replace("''", "'")
                self.assertTrue(re.search(pattern, sql), "Missing exact filtered unique incident index")
                self.assertEqual(1, sql.count(f"CREATE UNIQUE NONCLUSTERED INDEX [{index}]"))
                if path in SCHEMAS:
                    event_index = sql.split("CREATE UNIQUE NONCLUSTERED INDEX [UX_MonitoringRule_Config_EventType]", 1)[1].split("WITH (", 1)[0]
                    self.assertIn("WHERE ([outcome_type]=N'OPERATIONAL_EVENT' AND [event_type_id] IS NOT NULL)", event_index)
        migration = MIGRATION.read_text(encoding="utf-8-sig")
        self.assertRegex(migration, rf"IF NOT EXISTS\s*\(SELECT 1 FROM sys\.indexes\s+"
                         rf"WHERE object_id = OBJECT_ID\(N'dbo\.MonitoringRule'\)\s+AND name = N'{index}'\)")

    def test_forward_migration_is_transactional_schema_only(self):
        sql = MIGRATION.read_text(encoding="utf-8-sig")
        code = re.sub(r"--[^\n]*", "", sql)
        self.assertNotRegex(code, r"(?i)\b(DELETE|TRUNCATE|INSERT|UPDATE|MERGE)\b|DROP\s+TABLE|CREATE\s+TABLE")
        for fragment in ("SET XACT_ABORT ON", "BEGIN TRANSACTION", "COMMIT TRANSACTION",
                         "ROLLBACK TRANSACTION", "COL_LENGTH", "sys.check_constraints",
                         "sys.default_constraints", "DROP COLUMN [detector_code]",
                         "ALTER COLUMN [track_id] int NULL", "ALTER COLUMN [detection_method] nvarchar(30) NOT NULL",
                         "FK_MonitoringRule_IncidentType", "WITH CHECK ADD CONSTRAINT"):
            self.assertIn(fragment, sql)
        self.assertNotRegex(sql, r"(?im)^\s*GO\s*$")

    def test_migration_and_embedded_checks_match(self):
        migration = MIGRATION.read_text(encoding="utf-8-sig").replace("''", "'")
        names = ("CK_MonitoringRule_ExactlyOneOutcome", "CK_MonitoringRule_OutcomeType",
                 "CK_MonitoringRule_Thresholds", "CK_MonitoringRule_Unit",
                 "CK_IncidentDetection_Method", "CK_IncidentDetection_Track", "CK_Incident_Source")
        for path in SCHEMAS:
            sql = path.read_text(encoding="utf-8-sig")
            for name in names:
                with self.subTest(script=path.name, constraint=name):
                    # Dynamic statements can end in a closing quote after the semicolon.
                    marker = f"CONSTRAINT [{name}] CHECK "
                    expected = check(migration, name).split(marker, 1)[1].split(";", 1)[0]
                    actual = check(sql, name).split(marker, 1)[1].rstrip(";")
                    self.assertEqual(expected, actual)


if __name__ == "__main__":
    unittest.main()
