"""Offline structural contracts only: never opens a SQL connection."""
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCHEMAS = [ROOT / "Setup/FA26SE103_Create_Schema.sql",
           *sorted((ROOT / "Demo").glob("*_Database_*.sql")),
           ROOT / "Demo/Practice/FA26SE103_Practice_FULL_RESET_2026-12-13_0600.sql"]

MIGRATION = re.sub(r"--[^\n]*", "", (ROOT / "FA26SE103_Database_V35_Checkout_Metrics_And_Task_Type_Links.sql").read_text(encoding="utf-8"))


def seed(sql, table):
    start = sql.index(f"INSERT dbo.[{table}] (")
    parts = re.findall(r"N'((?:[^']|'')*)'", sql[start:sql.index("\n    WITH (", start)])
    return json.loads("".join(parts).replace("''", "'"))


class TaskTypeLinkTests(unittest.TestCase):
    def test_schemas_store_the_task_type_once(self):
        for path in SCHEMAS:
            with self.subTest(script=path.name):
                sql = path.read_text(encoding="utf-8-sig")
                self.assertEqual(1, sql.count("ADD  CONSTRAINT [FK_SLAPolicyAction_TaskType] FOREIGN KEY([task_type_id])"))
                self.assertNotIn("taskTypeCode", sql)
                types = {row["task_type_id"] for row in seed(sql, "TaskType")}
                for action in seed(sql, "SLAPolicyAction"):
                    creates_task = action["action_type"] == "CREATE_OPERATIONAL_TASK"
                    self.assertEqual(creates_task, action.get("task_type_id") in types)

    def test_schemas_include_the_staff_report_link(self):
        def table(sql):
            start = sql.index("CREATE TABLE dbo.StaffReportTaskType")
            return re.sub(r"\s+", " ", sql[start:sql.index(");", start)])

        expected = table(MIGRATION)
        for path in SCHEMAS:
            with self.subTest(script=path.name):
                self.assertEqual(expected, table(path.read_text(encoding="utf-8-sig")))

    def test_unknown_codes_stop_the_script_before_any_change(self):
        check = MIGRATION.index("THROW 53401")
        for change in ("CREATE TABLE", "ALTER TABLE", "UPDATE a SET", "UPDATE dbo.", "INSERT dbo."):
            self.assertLess(check, MIGRATION.index(change), change)
        self.assertNotRegex(MIGRATION, r"(?i)\b(DELETE|TRUNCATE|MERGE)\b|DROP\s")

    def test_the_json_code_is_removed_only_after_the_backend_is_live(self):
        self.assertIn("DECLARE @NewBackendIsLive bit = 0;", MIGRATION)
        self.assertLess(MIGRATION.index("IF @NewBackendIsLive = 1"), MIGRATION.index("JSON_MODIFY"))
        self.assertNotRegex(MIGRATION, r"SET\s+original_input_json")


if __name__ == "__main__":
    unittest.main()
