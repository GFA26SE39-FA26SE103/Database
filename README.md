# Supermarket Ops — Database

SQL Server schema initialization, reference data, versioned migrations and isolated demo/practice datasets for Supermarket Ops.

Part of **Supermarket Ops**, the AI-Powered Smart Supermarket Operations Monitoring System (FA26SE103 / GFA26SE39).

[Backend](https://github.com/GFA26SE39-FA26SE103/Back-End) · [Web](https://github.com/GFA26SE39-FA26SE103/Front-End) · [Mobile](https://github.com/GFA26SE39-FA26SE103/Mobile) · [AI Service](https://github.com/GFA26SE39-FA26SE103/AI-Service) · [Database](https://github.com/GFA26SE39-FA26SE103/Database)

For existing stores apply [V28](FA26SE103_Database_V28_StaffingRequirement.sql) before deploying staffing approvals. It adds one table without resetting data. New setup and full demo scripts include V28.

### Spill and obstruction schema (V30)

After V29, review [V30](FA26SE103_Database_V30_Hazard_Incident_Rules.sql) with the matching Backend release. It reuses `MonitoringConfiguration`, `MonitoringRule`, `CameraZoneMapping` ROI and `IncidentDetection`; no new hazard table or detector selector. Stop AI workers during the schema change. The migration is transactional and rerunnable, performs no row updates/deletes or catalog/SLA changes, and enables no rules. Back up first: removing `detector_code` intentionally discards that column's values, not the detection rows. Unexpected dependencies fail and roll back rather than being forcibly removed.

- Rules select exactly one outcome: `OPERATIONAL_EVENT` + `event_type_id`, or `INCIDENT` + `incident_type_id`. Event thresholds remain required, nonnegative and strictly increasing, with a nonblank unit; incident warning/critical thresholds and unit must all be null. Filtered unique indexes allow at most one rule per configuration and incident type (independently of the existing event-type uniqueness).
- Backend owns validation/interpretation of `parameters_json` (`minConfidence`, `minBlockRatio`, `diffThreshold`, `referenceVersion`) and automatic Incident + Task creation. Existing per-rule `sustain_sec`, `clear_duration_sec`, `cooldown_sec`, `enabled` and JSON validity checks remain in place. Explicitly provision hazard rules with `enabled = 0`; enable only after ROI/reference calibration and Backend readiness.
- Detection methods are `POSE`, `BOX`, `OBSTRUCTION`, `SPILL` in `nvarchar(30)`; `track_id` may be null, otherwise must be positive. Existing Fallen Person rows and episode uniqueness remain intact.
- Existing internal codes stay `SPILL_BROKEN_EQUIPMENT` → `TT-06` and `PATHWAY_OBSTRUCTION` → `TT-10`. V30 does not rewrite deployed mappings or SLA policies. Fresh setup's legacy extra spill repair mappings are removed to match the maintained demo's spill-only mapping; other mappings/policies are unchanged.
- Setup, Initial Schema, Mock and Practice FULL_RESET embed their own schema (no includes). Additive Practice inherits the schema from Initial Schema and needs no schema copy; upgrade an older existing practice database with V30 separately.

Offline checks: `python -m unittest discover -s tests -p "test_incident*.py"` with `INCIDENT_TEST_SQL_SERVER` unset. These checks do not establish SQL Server execution, migration application or runtime idempotency proof.

### Obstruction objects (V31), traffic source (V32), longest wait (V33), checkout totals and task type links (V35)

- [V31](FA26SE103_Database_V31_Obstruction_Objects.sql) adds the `ObstructionObject` list that current Backends require for camera monitoring, with seven default objects. Admin maintains it in Web.
- [V32](FA26SE103_Database_V32_Traffic_Source.sql) adds `source_type` (`LIVE` / `RECORDED`) to `TrafficMetricBucket` and its primary key. Apply it after V29 and **before** deploying the Backend with Customers & queues; existing rows stay `LIVE`.
- [V33](FA26SE103_Database_V33_Traffic_Wait.sql) adds `max_wait_seconds` (longest checkout wait in the interval) to `TrafficMetricBucket`. Apply it after V32 and **before** deploying the Backend with Longest wait; existing rows stay `NULL` (not measured).
- [V35](FA26SE103_Database_V35_Checkout_Metrics_And_Task_Type_Links.sql) makes three changes in one transaction:
  - `CheckoutMetricBucket`: five-minute totals per checkout counter, camera and source (finished waits, total wait, served, left, lost). The Zone comes from the counter, so a counter with history can be disabled but not deleted. `staffed_seconds` and `busy_seconds` stay `NULL` until counter utilization is built.
  - `SLAPolicyAction.task_type_id`: a foreign key to `TaskType`, filled from the JSON `taskTypeCode`. `condition_json` keeps the alert level or SLA milestone; `action_parameters_json` keeps title and instructions.
  - `StaffReportTaskType`: the confirmed task types of each Staff Report, filled from `original_input_json`, which stays unchanged as the record of what was sent.

V35 lists any code that is not in `TaskType` and stops without changes. Run it twice: **before** deploying the matching Backend as it is, and again **after** that Backend is live with `@NewBackendIsLive = 1`, which picks up anything saved in between and removes `taskTypeCode` from the JSON. Do not use `1` while the older Backend is live.

All are rerunnable and remove no rows. `FA26SE103` (Main) has V31 to V35 since 2026-12-31. Setup and the full reset scripts already include them.

## Choose the correct workflow

| Goal | Entry point | Data impact |
| --- | --- | --- |
| Initialize a new, empty database | [Fresh setup](Setup/FA26SE103_Create_Schema.sql) | Creates schema and bootstrap reference catalogs/policies; no demo users, layout or runtime history |
| Upgrade an existing database | Review the applicable versioned SQL files in the repository root | Script-specific; inspect dependencies, guards and target state first |
| Rebuild the council demo dataset | [Main demo reset](Demo/FA26SE103_Database_Initial_Schema.sql) | **Deletes all user tables and their data in the selected database** |
| Fill later Manager demo days without a reset | [Manager top-up](Demo/FA26SE103_Manager_TopUp.sql); the main demo reset already includes it | Adds synthetic events, incidents, traffic and finished Tasks with SLA; fills missing check-ins on past seeded shifts. Rerunnable, deletes nothing |
| Rebuild the dated mock dataset | [Mock reset](Demo/FA26SE103_Database_Mock_2026-12-12_1700.sql) | Destructive demo workflow; inspect the script before running |
| Prepare a practice session | [Practice scripts](Demo/Practice) | Inspect each file: the folder includes both an additive script and a full-reset script |

> [!WARNING]
> Demo resets are not installation or migration scripts. Never run them against shared Main/Dev data without explicit authorization and an appropriate recovery plan.

## Prerequisites

- SQL Server and a SQL client capable of executing the selected script as documented.
- An explicitly selected target user database and appropriate permissions.
- A verified recovery plan for existing data, plus the matching Backend release.

The Backend is database-first. Its normal application startup does not create or migrate the database.

## Initialize a new database

1. Create/select the intended **empty** user database in your SQL client.
2. Confirm the target before proceeding:
   ```sql
   SELECT DB_NAME() AS TargetDatabase;
   ```
3. Review and execute [Setup/FA26SE103_Create_Schema.sql](Setup/FA26SE103_Create_Schema.sql) as one batch in a dedicated session without an open transaction, following its header instructions.
4. Verify successful completion and required catalog/policy rows, then configure the matching Backend connection.
5. Provision the first Administrator separately using the [Backend startup instructions](https://github.com/GFA26SE39-FA26SE103/Back-End#quick-start).

Fresh setup includes approved reference defaults, but does not create demo accounts, supermarket layout or operational history. Do not run demo reset afterward as an account-provisioning shortcut.

## Upgrade an existing database

- Inspect the target schema and determine which changes are actually missing.
- Read each selected migration, including its preflight, apply switches, preservation checks and rollback requirements.
- Coordinate writes/workers and the matching Backend/clients when the migration requires it.
- Validate the resulting schema and data before resuming normal use; re-scaffold Backend EF models when appropriate.

**Do not execute every root SQL file in filename order.** Some files are drafts, historical backups or superseded changes. Migration numbers, ERD versions and deployed schema state are different things. Historical application notes do not prove another environment has received the same change.

Current catalog-related migrations include [TaskType catalog](FA26SE103_Database_V26_TaskType_Catalog.sql) and [TaskType mappings](FA26SE103_Database_V27_TaskType_Mappings.sql). Review target prerequisites instead of assuming a fresh setup needs every incremental migration reapplied.

## Demo and practice datasets

Demo SQL is deliberately date-bound. Check shift dates/hours, check-in state, staff eligibility and monitoring setup against the session you intend to run. A file's name is not proof that it is suitable for today's demo.

The fresh initializer and demo resets serve different audiences. Keep application credentials printed by demo scripts private and do not reuse demo passwords for a real deployment. Cameras, uploads and device registrations can require application-side setup after seeding.

The dated practice files are available in [Demo/Practice](Demo/Practice); a `FULL_RESET` file is destructive even when described as practice.

## Repository layout

```text
Setup/          Initial schema and reference defaults for an empty database
Demo/           Dated, destructive demo rebuild scripts
Demo/Practice/  Dated practice additions and full-reset variants
*.sql           Versioned migrations and historical schema/backup files
tests/          Python migration/constraint tests
```

## Validation

The repository contains Python tests for Incident constraints and migrations:

```sh
python -m unittest discover -s tests -p "test_incident*.py"
```

SQL-backed proof is separately opt-in through `INCIDENT_TEST_SQL_SERVER` and uses disposable LocalDB fixtures. Read the tests before enabling it. Never point test fixtures or demo reset scripts at a shared database. Passing static tests does not establish that a migration was applied to Main.

## Documentation and coordination

- [Previous README and historical migration notes](docs/archive/README-before-2026-12-17.md).
- [Backend repository](https://github.com/GFA26SE39-FA26SE103/Back-End) for EF scaffolding and API contracts.
- Script headers and guards for authoritative execution prerequisites.

For changes, identify the target environment, document data impact and recovery, update the fresh initializer and relevant maintained demo scripts where applicable, and coordinate the Backend model/contracts. Never infer permission to modify live data from a documentation change.
