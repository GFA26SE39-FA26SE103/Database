> **Historical snapshot — not current setup instructions.** Preserved from the root README before its 2026-12-17 restructuring. Commands, paths, status claims and test counts below may be obsolete. Use the [current README](../../README.md) first. Relative documentation links have been rebased to preserve navigation.

# Database migrations

## V25 remove unused ZoneMetric (Main applied 11/12/2026)

`FA26SE103_Database_V25_Remove_Unused_ZoneMetric.sql` removes only an empty,
externally unreferenced `dbo.ZoneMetric`. It refuses nonempty tables, incoming
FKs, SQL/module/synonym dependencies, unreadable SQL modules, triggers, explicit
table permissions and tracked/replicated/temporal tables. Its defaults, index,
checks and two outgoing FKs are owned by ZoneMetric; removing them does not delete
Camera or Zone rows. An absent table is a no-op.

The default is a rollback-only preflight. Inspect the target, preserve its schema,
and review external consumers/jobs before setting this flag in the same session:

```sql
EXEC sys.sp_set_session_context @key=N'AllowZoneMetricDrop', @value=1;
-- Then run FA26SE103_Database_V25_Remove_Unused_ZoneMetric.sql.
```

Main `FA26SE103` was explicitly authorized and updated on 11/12/2026 after
confirming zero metric rows, no incoming FK or SQL/module/synonym/trigger use, and
valid metadata access. SQL Agent jobs were not readable by the connection; the
user explicitly confirmed there were no jobs/external consumers using this table.
The captured empty-table recovery DDL was restored in LocalDB and its columns,
defaults, checks, indexes and outgoing FKs matched Main before removal. The other
tables' column definitions and partition row counts matched immediately before
and after the drop. No shared reset, seed execution or other table write was run.

Both current demo seeds and `Setup/FA26SE103_Create_Schema.sql` no longer create
ZoneMetric or its dependent DDL. Historical migration/backup files are unchanged.
The Backend EF model, scaffold table list and monitoring SQL proof tool match this
removal. OperationalEvent measurements and Analytics sources are unchanged.

Validation: seven Python contract/migration tests passed, including blocked data,
FK, view, dynamic-SQL and synonym cases, dry run and repeated application. Both
demo scripts and the initializer also executed successfully in three disposable
LocalDB databases. Use the test command below; no extra test workbook is required.

## V24 remove unused Incident cancellation

`FA26SE103_Database_V24_Remove_Incident_Cancelled.sql` removes `CANCELLED` from
the three Incident status/closure/reason checks. `CLOSED` and `DISMISSED` remain
the terminal Incident states. Task, ShiftAssignment, TaskOffer and ShiftSwapRequest
cancellation are unchanged. Both demo seeds and the fresh initializer include
these checks; historical migrations/backups retain their original definitions.

For an existing database, select the intended target and take a restorable backup
before applying V24 with the matching Backend/Frontend release. V24 is atomic and
rerunnable; it aborts if cancelled Incidents or unknown status checks need review.
It never deletes, converts or updates Incident rows. The shared Main database was
read-only audited on 11/12/2026: no cancelled Incidents, but the old checks remain.
V24 has not been applied to Main by this cleanup.

Tests: `python -m unittest discover -s tests -p 'test_incident*.py'`.
Set `INCIDENT_TEST_SQL_SERVER` to a local SQL LocalDB instance to opt into the
SQL migration/constraint proof. It creates and removes only its uniquely named
disposable fixture database, rejects non-LocalDB servers, and never resets Main.

## V23 account activation (applied to Main on 10/12/2026)

`FA26SE103_Database_V23_UserAccount_Activation.sql` adds no table. It extends
`UserAccount.status` with `PENDING_ACTIVATION` and adds nullable temporary-password
issuance/expiry timestamps plus invitation email status. Existing account values
remain unchanged. Apply only after confirming the target database and a restorable
backup; release the matching Backend/Frontend/Android flow in coordination.
The script has been tested twice per disposable LocalDB fixture, not on shared data.

V23 was subsequently applied to explicitly authorized Main `FA26SE103` on
10/12/2026. The user explicitly waived backup for this application; no reset was
run. A surrounding SQL transaction compared every original `UserAccount` column
before/after and confirmed all 36 accounts unchanged. The three activation columns
have the expected nullable types and all three constraints are enabled/trusted.
Dev was not changed. Backend activation still requires its matching deployed
release and the private server feature flag; schema application alone does not
prove invitation delivery or web/Android acceptance.

`Demo/FA26SE103_Database_Initial_Schema.sql` and
`Setup/FA26SE103_Create_Schema.sql` include the same V23 columns/status/checks.
After a full demo reset, V23 does not need to be reapplied separately. The reset
still deletes all runtime data and restores the original demo dataset. Its seeded
accounts remain `ACTIVE`, keep the existing fixed demo passwords and have null
activation metadata: no invitation email or first-password change is required
after each practice reset. Accounts subsequently created through Admin use the
24-hour invitation flow. Resetting again removes those newly created accounts
with the rest of the runtime data. Use V23 alone when upgrading an existing
database whose data must be preserved.

## V22 multiple camera checkout coverage

`FA26SE103_Database_V22_Checkout_Multi_Camera_ROI.sql` removes the old unique
queue-source index and makes existing mappings eligible to report queue readings.
Each mapping must have Lane, Staff and Service ROIs before monitoring can activate.
Apply to existing databases before deploying the matching Backend; the fresh demo
schema already omits the index. This script has not been run against a live database.

## V21 camera-to-operational-event cutover

`FA26SE103_Database_V21_Remove_Monitoring_Incident_Legacy.sql` removes the
unused MonitoringRule→Incident FK/columns and the four camera-only IncidentType
seed entries. It aborts if legacy rules, non-StaffReport incidents, or referenced
catalog entries need manual review. Run it against an existing database **before**
deploying the matching Backend/Frontend. Do not run it during the demo. A fresh
database instead uses `Demo/FA26SE103_Database_Initial_Schema.sql`.

## V20 measured Zone area for Crowd Density

The Backend requires `dbo.Zone.area_m2 decimal(12,2) NULL`. Dev already has this
column. For an environment where it was dropped, apply
`FA26SE103_Database_V20_Ensure_Zone_Area.sql` before deploying the matching Backend.
The script leaves existing area values and event/rule catalog rows intact.
Re-enter surveyed areas if the column had previously been dropped.

`FA26SE103_Database_V19_Remove_Zone_Area.sql` is superseded. Skip that historical
script when preparing a database for this release. The separate V19
`Multiple_Camera_Zone_ROIs` migration remains applicable. The congestion rule's
unit selects the measurement: `PEOPLE` counts people and `PEOPLE_PER_M2`
uses the measured area. Both supported catalog measurement names remain compatible.

Apply the reviewed historical chain through V9, then V10 reference/Incident SLA
seeds. V11 is the coordinated operational SLA cutover, not a schema bootstrap.
Do not rerun V9 against an already migrated database. V10's legacy diagnostic is
guarded for use after V11; its seed behavior is unchanged.

## V11 operational SLA cutover

File: `FA26SE103_Database_V11_Operational_SLA_Cutover.sql`.
Runtime source after matching Backend deployment: `SLAPolicy`/`SLAPolicyAction`.
Operational policy matching uses enabled `OPERATIONAL_EVENT` + `event_type_id`,
**not** SLA priority. The filtered unique index enforces that key. Incident
policy rows and all Incident indexes remain unchanged.

| Conceptual event | Accepted persisted alias | SLA priority | Response/resolution/offer (seconds) | Critical task type |
| --- | --- | --- | --- | --- |
| LONG_QUEUE | LONG_QUEUE | HIGH | 180 / 1800 / 45 | TT-01 |
| EXCESSIVE_WAITING_TIME | EXCESSIVE_WAIT | MEDIUM | 300 / 3600 / 60 | TT-02 |
| OVERCROWDING_CONGESTION | CONGESTION | CRITICAL | 60 / 900 / 20 | TT-03 |
| CHECKOUT_CAPACITY_ISSUE | CHECKOUT_CAPACITY | MEDIUM | 300 / 3600 / 60 | TT-05 |

Either conceptual code or alias is accepted, but **both present is an error**.
The catalog is never renamed; persisted IDs are used. All four event types must
be ACTIVE, task codes must exist, and exactly one OPERATOR role must exist.
TT-03 is explicitly confirmed for congestion; TT-04 is not inferred/selected.

Each policy has two enabled AUTOMATIC actions:

- `{"alert_level":"WARNING"}` → `NOTIFY_OPERATOR`, OPERATOR target role,
  parameters `{}`.
- `{"alert_level":"CRITICAL"}` → `CREATE_OPERATIONAL_TASK`, no forced target
  role (Backend specialty eligibility applies), parameters such as
  `{"taskTypeCode":"TT-03"}`. The camel-case key follows Backend
  `TaskParameters` serialization with `JsonSerializerDefaults.Web`; optional
  `title` and `instructions` are omitted to use runtime defaults.

### Exact execution switches

Run the complete file as one batch in a dedicated connection to the intended database with a principal
that can inspect metadata and perform the migration. There is no connection
configuration or hardcoded database name. Do not wrap it in another transaction.

| Variable | Default | Meaning |
| --- | --- | --- |
| `@ApplyChanges` | `0` | Seed, replace operational index, validate, report proposed rows, then **ROLLBACK**. No legacy DROP is executed in preview. `1` enables COMMIT. |
| `@DropLegacyTables` | `0` | Only `1` together with apply enables child-first legacy DROP. |
| `@ExpectedDatabase` | `NULL` | Optional context guard in preview; required exact intended database name to commit. |
| `@BackupVerified` | `0` | Set to `1` only after verifying a current restorable backup. Required to commit. |
| `@WritersStopped` | `0` | Set to `1` only after stopping old Backend/workers and policy-admin writers. Required to commit. |
| `@SlaBackendVerified` | `0` | Set to `1` only after verifying the deployed replacement has no legacy runtime/readiness dependency. Required for apply+drop. |

The script uses literal `SET LOCK_TIMEOUT 10000` (10 seconds per lock wait).
Like the other session SET options, it remains in effect on success/failure;
close the dedicated connection afterward. Change this literal deliberately if
the maintenance window needs a different ceiling. Dynamic SET in a separate
batch would not govern the migration statements in the outer batch.
See Microsoft's [SET option scope](https://learn.microsoft.com/en-us/sql/t-sql/statements/set-statements-transact-sql)
and [LOCK_TIMEOUT](https://learn.microsoft.com/en-us/sql/t-sql/statements/set-lock-timeout-transact-sql) documentation.

**No backup or stopped-writer confirmation has been established by this change.**
Leave apply/drop at zero for review. Preview results tagged
`PROPOSED_IN_TRANSACTION` are not persisted; final `ROLLED_BACK` counts describe
the original state, so zero persisted operational seeds can be expected.

A staged seed/index-only commit is possible with apply=1, drop=0, explicit
database, backup=1 and writers-stopped=1. It retains both legacy tables and does
not switch an old Backend's runtime source. Do not resume incompatible writers
or treat this stage as final cutover. Full cutover additionally requires
drop=1 and SLA-backend-verified=1. Switches are operator assertions, not automated
proof of backup, deployment or stopped processes.

### Fail-closed behavior, reruns and preservation

- Reject partial legacy-table presence, unexpected inbound FKs to either legacy
  table, missing canonical legacy FK, and enabled SLA DML triggers. Do not remove
  dependencies automatically. A permission/DDL error rolls back the transaction.
- Reject duplicate enabled operational policies, unapproved/NULL enabled event
  scopes, ambiguous disabled candidates, duplicate enabled alert actions and
  malformed/unsupported enabled conditions. Resolve these deliberately first.
- Reuse the one enabled policy/action, otherwise the single disabled candidate,
  otherwise insert. Disabled historical alternatives are retained. Existing
  approved-scope priority/timings and matched action configuration are normalized
  to the approved seed contract; do not use reruns to preserve later admin edits.
- Preserve policy/action IDs and creation times. Existing policy versions advance
  once only when policy or action configuration changes. New policies start at 1.
  Existing `warning_percent` is retained; new policies use the V9 default 80.
- Four enabled operational policies/eight enabled actions must validate before
  any drop. No legacy action data is blindly copied. Both legacy tables may be
  absent on a rerun only when the V11 operational index already exists; all
  legacy counts/drops are dynamic SQL to avoid binding dropped objects.
- The transaction drops **only** `ResponsePolicyAction`, then `ResponsePolicy`,
  and only with the explicit apply/drop gates. `OperationalEvent`, `Incident`,
  `TaskAssignmentHistory`, Tasks, notifications and all other history are neither
  updated nor deleted. Existing SLA snapshots/deadlines are not backfilled.
- Configuration tables take exclusive transaction locks, including in preview.
  Cost grows with configuration rows/index size, not event/audit volume. Schedule
  a maintenance window; lock timeout is not a total execution-time limit. Event
  and audit row counts are intentionally not scanned by V11; the operator may
  compare read-only pre/post counts separately with writers stopped.

### Validation and rollback checklist

1. Review V9/V10 prerequisites, alias resolution, dependencies, backup and Backend
   compatibility. Keep credentials and legacy action diagnostics out of source.
2. Run the default rollback preview with a client configured to stop/report SQL
   errors. Expect four proposed policies, eight actions, final `ROLLED_BACK`, both
   legacy tables still present, and original persisted counts/index definition.
   Static SQL parsing alone does not prove engine compilation; the target-engine
   rollback preview is a separate validation step owned by the database operator.
3. Repeat preview to check no persisted changes. Before approved apply, verify a
   restorable backup, stopped writers and the SLA-only Backend/compatibility API.
4. After approved apply/drop, verify four/eight persisted operational rows, no
   duplicate enabled scope, only `event_type_id` in the new unique key, all
   Incident indexes intact, and both legacy object IDs NULL. Repeat V11 preview
   after drop to confirm dropped-object-safe reruns.
5. Backend owner verifies one WARNING notification, one CRITICAL task and immutable
   timing snapshot, no duplicate action/task, and task offer timeout behavior.

Errors and default preview roll back seed/index changes. A committed legacy drop
requires restoring the verified backup plus coordinated Backend rollback; do not
recreate empty legacy tables or discard event/audit rows. This Database-only
delivery does not execute SQL or prove live deployment/runtime behavior.
