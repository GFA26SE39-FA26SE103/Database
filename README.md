# Supermarket Ops — Database

SQL Server schema initialization, reference data, versioned migrations and isolated demo/practice datasets for Supermarket Ops.

Part of **Supermarket Ops**, the AI-Powered Smart Supermarket Operations Monitoring System (FA26SE103 / GFA26SE39).

[Backend](https://github.com/GFA26SE39-FA26SE103/Back-End) · [Web](https://github.com/GFA26SE39-FA26SE103/Front-End) · [Mobile](https://github.com/GFA26SE39-FA26SE103/Mobile) · [AI Service](https://github.com/GFA26SE39-FA26SE103/AI-Service) · [Database](https://github.com/GFA26SE39-FA26SE103/Database)

For existing stores apply [V28](FA26SE103_Database_V28_StaffingRequirement.sql) before deploying staffing approvals. It adds one table without resetting data. New setup and full demo scripts include V28.

## Choose the correct workflow

| Goal | Entry point | Data impact |
| --- | --- | --- |
| Initialize a new, empty database | [Fresh setup](Setup/FA26SE103_Create_Schema.sql) | Creates schema and bootstrap reference catalogs/policies; no demo users, layout or runtime history |
| Upgrade an existing database | Review the applicable versioned SQL files in the repository root | Script-specific; inspect dependencies, guards and target state first |
| Rebuild the council demo dataset | [Main demo reset](Demo/FA26SE103_Database_Initial_Schema.sql) | **Deletes all user tables and their data in the selected database** |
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
