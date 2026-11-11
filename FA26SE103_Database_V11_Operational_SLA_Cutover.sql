/*
  V11 - Operational SLA policy/action cutover (SQL Server; V9 + V10 required).
  Run this complete file as ONE batch in the intended database, not inside an
  existing transaction. No USE statement, connection string or catalog rename.

  DEFAULT: exercise seeds, uniqueness and validation, then ROLLBACK.
  ApplyChanges=1 commits only after ExpectedDatabase, BackupVerified and
  WritersStopped are explicitly supplied. DropLegacyTables is a SEPARATE opt-in
  requiring SlaBackendVerified. Never infer these confirmations from this script.
  ApplyChanges=0 never drops legacy tables, even if DropLegacyTables=1.
  Repeating a successful run preserves IDs and versions for unchanged rows.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET QUOTED_IDENTIFIER ON;
SET NUMERIC_ROUNDABORT OFF;

DECLARE @ApplyChanges bit = 0;
DECLARE @DropLegacyTables bit = 0;
DECLARE @ExpectedDatabase sysname = NULL;
DECLARE @BackupVerified bit = 0;
DECLARE @WritersStopped bit = 0;
DECLARE @SlaBackendVerified bit = 0;

IF @@TRANCOUNT <> 0
    THROW 51800, 'V11 must own its transaction; do not run inside an existing transaction.', 1;
IF @ExpectedDatabase IS NOT NULL AND @ExpectedDatabase <> DB_NAME()
    THROW 51801, 'V11 database context does not match ExpectedDatabase.', 1;
IF @ApplyChanges = 1 AND
   (@ExpectedDatabase IS NULL OR LEN(LTRIM(RTRIM(@ExpectedDatabase))) = 0
    OR @BackupVerified <> 1 OR @WritersStopped <> 1)
    THROW 51802, 'Commit requires an explicit database name, verified backup and stopped writers.', 1;
IF @ApplyChanges = 1 AND @DropLegacyTables = 1 AND @SlaBackendVerified <> 1
    THROW 51803, 'Legacy drop requires confirmation of the verified SLA-only backend.', 1;

IF OBJECT_ID(N'dbo.SLAPolicy', N'U') IS NULL
   OR OBJECT_ID(N'dbo.SLAPolicyAction', N'U') IS NULL
   OR OBJECT_ID(N'dbo.OperationalEventType', N'U') IS NULL
   OR OBJECT_ID(N'dbo.TaskType', N'U') IS NULL
   OR OBJECT_ID(N'dbo.Role', N'U') IS NULL
   OR OBJECT_ID(N'dbo.OperationalEvent', N'U') IS NULL
   OR OBJECT_ID(N'dbo.Incident', N'U') IS NULL
   OR OBJECT_ID(N'dbo.TaskAssignmentHistory', N'U') IS NULL
    THROW 51804, 'V11 requires the canonical V9 schema and V10 reference seeds.', 1;

DECLARE @LegacyPolicyId int = OBJECT_ID(N'dbo.ResponsePolicy', N'U');
DECLARE @LegacyActionId int = OBJECT_ID(N'dbo.ResponsePolicyAction', N'U');
IF (@LegacyPolicyId IS NULL AND @LegacyActionId IS NOT NULL)
   OR (@LegacyPolicyId IS NOT NULL AND @LegacyActionId IS NULL)
    THROW 51805, 'Only one legacy table exists; investigate partial cutover before V11.', 1;
IF @LegacyPolicyId IS NULL AND NOT EXISTS
   (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.SLAPolicy')
    AND name = N'UX_SLAPolicy_Enabled_OperationalEventType')
    THROW 51806, 'Legacy tables are absent without the V11 index; investigate before proceeding.', 1;

/* Use a literal: the engine rejects a variable in SET LOCK_TIMEOUT. Run in a
   dedicated session; this setting (like the SET options above) stays in effect
   until the connection closes or the caller changes it. Dynamic SET would be
   scoped to its nested batch and would not govern the following statements. */
SET LOCK_TIMEOUT 10000;
BEGIN TRY
    BEGIN TRANSACTION;

    /* Configuration-only table locks serialize upserts and keep catalog/policy
       preflight stable. No locks, scans or writes on event/audit history. */
    DECLARE @ConfigurationRows bigint;
    SELECT @ConfigurationRows = COUNT_BIG(*) FROM dbo.OperationalEventType WITH (TABLOCKX, HOLDLOCK);
    SELECT @ConfigurationRows = COUNT_BIG(*) FROM dbo.TaskType WITH (TABLOCKX, HOLDLOCK);
    SELECT @ConfigurationRows = COUNT_BIG(*) FROM dbo.Role WITH (TABLOCKX, HOLDLOCK);
    SELECT @ConfigurationRows = COUNT_BIG(*) FROM dbo.SLAPolicy WITH (TABLOCKX, HOLDLOCK);
    SELECT @ConfigurationRows = COUNT_BIG(*) FROM dbo.SLAPolicyAction WITH (TABLOCKX, HOLDLOCK);

    /* Never silently remove an unexpected FK, including a reference to the
       legacy action table. Validate the one known edge down to its columns. */
    IF EXISTS
    (
        SELECT 1 FROM sys.foreign_keys fk
        WHERE fk.referenced_object_id IN (@LegacyPolicyId, @LegacyActionId)
          AND NOT
          (
              fk.referenced_object_id = @LegacyPolicyId
              AND fk.parent_object_id = @LegacyActionId
              AND fk.name = N'FK_ResponsePolicyAction_Policy'
              AND (SELECT COUNT(*) FROM sys.foreign_key_columns c
                   WHERE c.constraint_object_id = fk.object_id) = 1
              AND EXISTS
              (
                  SELECT 1 FROM sys.foreign_key_columns c
                  WHERE c.constraint_object_id = fk.object_id
                    AND COL_NAME(c.parent_object_id, c.parent_column_id) = N'policy_id'
                    AND COL_NAME(c.referenced_object_id, c.referenced_column_id) = N'policy_id'
              )
          )
    )
        THROW 51807, 'Unexpected FK references a legacy policy table; nothing will be dropped.', 1;
    IF @LegacyPolicyId IS NOT NULL AND NOT EXISTS
       (SELECT 1 FROM sys.foreign_keys WHERE parent_object_id = @LegacyActionId
        AND referenced_object_id = @LegacyPolicyId AND name = N'FK_ResponsePolicyAction_Policy')
        THROW 51808, 'The canonical legacy action-to-policy FK is missing.', 1;
    IF EXISTS
       (SELECT 1 FROM sys.triggers WHERE parent_id IN
        (OBJECT_ID(N'dbo.SLAPolicy'), OBJECT_ID(N'dbo.SLAPolicyAction')) AND is_disabled = 0)
        THROW 51809, 'Unexpected enabled SLA DML trigger; review its effects before cutover.', 1;

    DECLARE @Policies TABLE
    (
        conceptual_code nvarchar(100) NOT NULL PRIMARY KEY,
        persisted_alias nvarchar(100) NOT NULL,
        priority_code nvarchar(40) NOT NULL,
        response_target_sec int NOT NULL,
        resolution_target_sec int NOT NULL,
        offer_timeout_sec int NOT NULL,
        task_type_code nvarchar(100) NOT NULL,
        event_type_id uniqueidentifier NULL,
        policy_id uniqueidentifier NULL,
        is_new bit NOT NULL DEFAULT 0
    );
    INSERT @Policies
        (conceptual_code, persisted_alias, priority_code, response_target_sec,
         resolution_target_sec, offer_timeout_sec, task_type_code)
    VALUES
        (N'LONG_QUEUE', N'LONG_QUEUE', N'HIGH', 180, 1800, 45, N'TT-01'),
        (N'EXCESSIVE_WAITING_TIME', N'EXCESSIVE_WAIT', N'MEDIUM', 300, 3600, 60, N'TT-02'),
        (N'OVERCROWDING_CONGESTION', N'CONGESTION', N'CRITICAL', 60, 900, 20, N'TT-03'),
        (N'CHECKOUT_CAPACITY_ISSUE', N'CHECKOUT_CAPACITY', N'MEDIUM', 300, 3600, 60, N'TT-05');

    /* Accept either exact approved name or verified persisted alias, NEVER
       both. Do not rename the catalog or infer task types by source category. */
    IF EXISTS
    (
        SELECT 1 FROM @Policies s
        WHERE (SELECT COUNT(*) FROM dbo.OperationalEventType t
               WHERE t.code IN (s.conceptual_code, s.persisted_alias)) <> 1
    )
        THROW 51810, 'Missing or ambiguous event code: exactly one conceptual code or accepted alias is required.', 1;
    UPDATE s SET event_type_id = t.event_type_id
    FROM @Policies s JOIN dbo.OperationalEventType t
      ON t.code IN (s.conceptual_code, s.persisted_alias);
    IF EXISTS
       (SELECT 1 FROM @Policies s JOIN dbo.OperationalEventType t ON t.event_type_id = s.event_type_id
        WHERE t.status <> N'ACTIVE')
        THROW 51811, 'An approved operational event type is not ACTIVE.', 1;
    IF EXISTS
       (SELECT 1 FROM @Policies s WHERE
        (SELECT COUNT(*) FROM dbo.TaskType t WHERE t.code = s.task_type_code) <> 1)
        THROW 51812, 'A required explicit TaskType code is missing or ambiguous; apply V10 first.', 1;
    IF (SELECT COUNT(*) FROM dbo.Role WHERE name = N'OPERATOR') <> 1
        THROW 51813, 'Exactly one OPERATOR role is required.', 1;
    DECLARE @OperatorRoleId uniqueidentifier = (SELECT role_id FROM dbo.Role WHERE name = N'OPERATOR');

    IF EXISTS
       (SELECT 1 FROM dbo.SLAPolicy WHERE is_enabled = 1 AND problem_domain = N'OPERATIONAL_EVENT'
        GROUP BY event_type_id HAVING COUNT(*) > 1)
        THROW 51814, 'Multiple enabled operational policies match an event type; resolve explicitly.', 1;
    IF EXISTS
       (SELECT 1 FROM dbo.SLAPolicy p WHERE p.is_enabled = 1 AND p.problem_domain = N'OPERATIONAL_EVENT'
        AND NOT EXISTS (SELECT 1 FROM @Policies s WHERE s.event_type_id = p.event_type_id))
        THROW 51815, 'An enabled operational policy has an unapproved or NULL event type.', 1;
    IF EXISTS
    (
        SELECT 1 FROM @Policies s JOIN dbo.SLAPolicy p ON p.event_type_id = s.event_type_id
        AND p.problem_domain = N'OPERATIONAL_EVENT'
        GROUP BY s.event_type_id
        HAVING SUM(CASE WHEN p.is_enabled = 1 THEN 1 ELSE 0 END) = 0 AND COUNT(*) > 1
    )
        THROW 51816, 'Multiple disabled policy candidates exist without an enabled match.', 1;
    UPDATE s SET policy_id = p.policy_id
    FROM @Policies s JOIN dbo.SLAPolicy p ON p.event_type_id = s.event_type_id
      AND p.problem_domain = N'OPERATIONAL_EVENT'
    WHERE p.is_enabled = 1 OR NOT EXISTS
       (SELECT 1 FROM dbo.SLAPolicy active WHERE active.event_type_id = s.event_type_id
        AND active.problem_domain = N'OPERATIONAL_EVENT' AND active.is_enabled = 1);
    UPDATE @Policies SET policy_id = NEWID(), is_new = 1 WHERE policy_id IS NULL;

    /* Replace only operational uniqueness. Incident indexes are untouched. */
    IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.SLAPolicy')
               AND name = N'UX_SLAPolicy_Enabled_EventScope_Priority')
        DROP INDEX UX_SLAPolicy_Enabled_EventScope_Priority ON dbo.SLAPolicy;
    IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.SLAPolicy')
               AND name = N'UX_SLAPolicy_Enabled_OperationalEventType')
        DROP INDEX UX_SLAPolicy_Enabled_OperationalEventType ON dbo.SLAPolicy;
    CREATE UNIQUE INDEX UX_SLAPolicy_Enabled_OperationalEventType
        ON dbo.SLAPolicy(event_type_id)
        WHERE is_enabled = 1 AND problem_domain = N'OPERATIONAL_EVENT';

    DECLARE @ChangedPolicies TABLE (policy_id uniqueidentifier NOT NULL);
    DECLARE @Now datetime2(3) = SYSUTCDATETIME();
    UPDATE p SET is_enabled = 1, priority_code = s.priority_code,
        response_target_sec = s.response_target_sec, resolution_target_sec = s.resolution_target_sec,
        offer_timeout_sec = s.offer_timeout_sec
    OUTPUT inserted.policy_id INTO @ChangedPolicies
    FROM dbo.SLAPolicy p JOIN @Policies s ON s.policy_id = p.policy_id
    WHERE p.is_enabled <> 1 OR p.priority_code <> s.priority_code
       OR p.response_target_sec <> s.response_target_sec OR p.resolution_target_sec <> s.resolution_target_sec
       OR p.offer_timeout_sec <> s.offer_timeout_sec;
    INSERT dbo.SLAPolicy
        (policy_id, is_enabled, version, created_at, updated_at, problem_domain,
         event_type_id, incident_type_id, priority_code, response_target_sec,
         resolution_target_sec, offer_timeout_sec, warning_percent)
    SELECT policy_id, 1, 1, @Now, @Now, N'OPERATIONAL_EVENT', event_type_id, NULL,
        priority_code, response_target_sec, resolution_target_sec, offer_timeout_sec, 80
    FROM @Policies WHERE is_new = 1;

    DECLARE @Actions TABLE
    (
        policy_id uniqueidentifier NOT NULL,
        alert_level nvarchar(40) NOT NULL,
        action_type nvarchar(120) NOT NULL,
        target_role_id uniqueidentifier NULL,
        condition_json nvarchar(max) NOT NULL,
        action_parameters_json nvarchar(max) NOT NULL,
        action_id uniqueidentifier NULL,
        is_new bit NOT NULL DEFAULT 0,
        PRIMARY KEY (policy_id, alert_level)
    );
    INSERT @Actions (policy_id, alert_level, action_type, target_role_id, condition_json, action_parameters_json)
    SELECT s.policy_id, level.alert_level,
        CASE WHEN level.alert_level = N'WARNING' THEN N'NOTIFY_OPERATOR' ELSE N'CREATE_OPERATIONAL_TASK' END,
        CASE WHEN level.alert_level = N'WARNING' THEN @OperatorRoleId ELSE NULL END,
        N'{"alert_level":"' + level.alert_level + N'"}',
        CASE WHEN level.alert_level = N'WARNING' THEN N'{}'
             ELSE N'{"taskTypeCode":"' + s.task_type_code + N'"}' END
    FROM @Policies s CROSS JOIN (VALUES (N'WARNING'), (N'CRITICAL')) level(alert_level);

    /* Only single-field object conditions are executable in V1. CASE protects
       JSON functions from malformed existing text regardless of query order. */
    DECLARE @Candidates TABLE
    (
        action_id uniqueidentifier NOT NULL PRIMARY KEY,
        policy_id uniqueidentifier NOT NULL,
        alert_level nvarchar(40) NULL,
        is_enabled bit NOT NULL,
        valid_condition bit NOT NULL
    );
    INSERT @Candidates
    SELECT a.action_id, a.policy_id, JSON_VALUE(j.safe_json, '$.alert_level'), a.is_enabled,
        CASE WHEN LEFT(LTRIM(j.safe_json), 1) = N'{'
          AND (SELECT COUNT(*) FROM OPENJSON(j.safe_json)) = 1
          AND EXISTS (SELECT 1 FROM OPENJSON(j.safe_json) v
                      WHERE v.[key] COLLATE Latin1_General_100_BIN2 = N'alert_level'
                        AND v.[type] = 1
                        AND v.[value] COLLATE Latin1_General_100_BIN2 IN (N'WARNING', N'CRITICAL'))
          THEN 1 ELSE 0 END
    FROM dbo.SLAPolicyAction a JOIN @Policies s ON s.policy_id = a.policy_id
    CROSS APPLY (VALUES (CASE WHEN ISJSON(a.condition_json) = 1 THEN a.condition_json ELSE N'{}' END)) j(safe_json);
    IF EXISTS (SELECT 1 FROM @Candidates WHERE is_enabled = 1 AND valid_condition = 0)
        THROW 51817, 'An enabled action has an unsupported or malformed V1 condition.', 1;
    IF EXISTS
    (
        SELECT 1 FROM @Candidates WHERE valid_condition = 1
        GROUP BY policy_id, alert_level
        HAVING SUM(CASE WHEN is_enabled = 1 THEN 1 ELSE 0 END) > 1
            OR (SUM(CASE WHEN is_enabled = 1 THEN 1 ELSE 0 END) = 0 AND COUNT(*) > 1)
    )
        THROW 51818, 'Ambiguous action candidates for a policy and alert level.', 1;
    UPDATE s SET action_id = c.action_id
    FROM @Actions s JOIN @Candidates c ON c.policy_id = s.policy_id AND c.alert_level = s.alert_level
    WHERE c.valid_condition = 1 AND (c.is_enabled = 1 OR NOT EXISTS
       (SELECT 1 FROM @Candidates active WHERE active.policy_id = c.policy_id
        AND active.alert_level = c.alert_level AND active.is_enabled = 1));
    UPDATE @Actions SET action_id = NEWID(), is_new = 1 WHERE action_id IS NULL;

    UPDATE a SET action_type = s.action_type, target_role_id = s.target_role_id,
        execution_mode = N'AUTOMATIC', condition_json = s.condition_json,
        action_parameters_json = s.action_parameters_json, is_enabled = 1, updated_at = @Now
    OUTPUT inserted.policy_id INTO @ChangedPolicies
    FROM dbo.SLAPolicyAction a JOIN @Actions s ON s.action_id = a.action_id
    WHERE a.action_type <> s.action_type OR a.execution_mode <> N'AUTOMATIC' OR a.is_enabled <> 1
       OR a.condition_json <> s.condition_json
       OR a.action_parameters_json IS NULL OR a.action_parameters_json <> s.action_parameters_json
       OR a.target_role_id <> s.target_role_id
       OR (a.target_role_id IS NULL AND s.target_role_id IS NOT NULL)
       OR (a.target_role_id IS NOT NULL AND s.target_role_id IS NULL);
    INSERT dbo.SLAPolicyAction
        (action_id, policy_id, action_type, target_role_id, execution_mode,
         condition_json, action_parameters_json, is_enabled, created_at, updated_at)
    OUTPUT inserted.policy_id INTO @ChangedPolicies
    SELECT action_id, policy_id, action_type, target_role_id, N'AUTOMATIC',
        condition_json, action_parameters_json, 1, @Now, @Now
    FROM @Actions WHERE is_new = 1;
    UPDATE p SET version = version + 1, updated_at = @Now
    FROM dbo.SLAPolicy p JOIN @Policies s ON s.policy_id = p.policy_id
    WHERE s.is_new = 0 AND EXISTS (SELECT 1 FROM @ChangedPolicies c WHERE c.policy_id = p.policy_id);

    IF (SELECT COUNT(*) FROM dbo.SLAPolicy WHERE problem_domain = N'OPERATIONAL_EVENT' AND is_enabled = 1) <> 4
       OR (SELECT COUNT(*) FROM dbo.SLAPolicyAction a JOIN @Policies s ON s.policy_id = a.policy_id
           WHERE a.is_enabled = 1) <> 8
        THROW 51819, 'V11 must establish exactly four enabled operational policies and eight enabled actions.', 1;
    IF EXISTS
    (
        SELECT 1 FROM @Actions s LEFT JOIN dbo.SLAPolicyAction a ON a.action_id = s.action_id
        WHERE a.action_id IS NULL OR a.is_enabled <> 1 OR a.policy_id <> s.policy_id
           OR a.action_type <> s.action_type OR a.execution_mode <> N'AUTOMATIC'
           OR a.condition_json IS NULL OR a.condition_json <> s.condition_json
           OR a.action_parameters_json IS NULL OR a.action_parameters_json <> s.action_parameters_json
           OR a.target_role_id <> s.target_role_id
           OR (a.target_role_id IS NULL AND s.target_role_id IS NOT NULL)
           OR (a.target_role_id IS NOT NULL AND s.target_role_id IS NULL)
    )
        THROW 51820, 'V11 action contract validation failed.', 1;

    /* Preview rows describe the transaction BEFORE rollback/commit. */
    SELECT N'PROPOSED_IN_TRANSACTION' AS validation_stage, s.conceptual_code,
        t.code AS persisted_event_code, p.policy_id, p.priority_code,
        p.response_target_sec, p.resolution_target_sec, p.offer_timeout_sec, p.warning_percent, p.version
    FROM @Policies s JOIN dbo.SLAPolicy p ON p.policy_id = s.policy_id
    JOIN dbo.OperationalEventType t ON t.event_type_id = s.event_type_id ORDER BY s.conceptual_code;
    SELECT N'PROPOSED_IN_TRANSACTION' AS validation_stage, s.conceptual_code,
        a.action_id, a.action_type, a.execution_mode, a.target_role_id, a.condition_json, a.action_parameters_json
    FROM dbo.SLAPolicyAction a JOIN @Policies s ON s.policy_id = a.policy_id
    WHERE a.is_enabled = 1 ORDER BY s.conceptual_code, a.action_type;

    /* ALL legacy table queries and drops are late-bound: after cutover these
       objects do not exist and must not be compiled as static references. */
    IF @LegacyPolicyId IS NOT NULL
        EXEC sys.sp_executesql N'SELECT COUNT_BIG(*) AS legacy_response_policy_rows FROM dbo.ResponsePolicy;
            SELECT COUNT_BIG(*) AS legacy_response_policy_action_rows FROM dbo.ResponsePolicyAction;';
    IF @ApplyChanges = 1 AND @DropLegacyTables = 1 AND @LegacyPolicyId IS NOT NULL
        EXEC sys.sp_executesql N'DROP TABLE dbo.ResponsePolicyAction; DROP TABLE dbo.ResponsePolicy;';

    IF @ApplyChanges = 1
    BEGIN
        COMMIT TRANSACTION;
        PRINT N'V11 COMMITTED. Legacy drop occurred only if explicitly requested.';
    END
    ELSE
    BEGIN
        ROLLBACK TRANSACTION;
        PRINT N'V11 DRY RUN: ROLLED BACK all seed/index changes; no legacy tables dropped.';
    END;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT CASE WHEN @ApplyChanges = 1 THEN N'COMMITTED' ELSE N'ROLLED_BACK' END AS final_state,
    DB_NAME() AS database_name,
    OBJECT_ID(N'dbo.ResponsePolicy', N'U') AS legacy_policy_object_id,
    OBJECT_ID(N'dbo.ResponsePolicyAction', N'U') AS legacy_action_object_id,
    OBJECT_ID(N'dbo.OperationalEvent', N'U') AS preserved_event_object_id,
    OBJECT_ID(N'dbo.Incident', N'U') AS preserved_incident_object_id,
    OBJECT_ID(N'dbo.TaskAssignmentHistory', N'U') AS preserved_audit_object_id;
SELECT COUNT_BIG(*) AS persisted_enabled_operational_policies
FROM dbo.SLAPolicy WHERE problem_domain = N'OPERATIONAL_EVENT' AND is_enabled = 1;
SELECT COUNT_BIG(*) AS persisted_enabled_operational_actions
FROM dbo.SLAPolicyAction a JOIN dbo.SLAPolicy p ON p.policy_id = a.policy_id
WHERE p.problem_domain = N'OPERATIONAL_EVENT' AND p.is_enabled = 1 AND a.is_enabled = 1;
