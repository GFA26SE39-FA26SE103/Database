/*
  FA26SE103 Database V9 - ERD V7 schema migration (Microsoft SQL Server)

  Prerequisites:
    - Database V6 cleanup, V7 weekly Work Shifts and V8 notification settings.
    - Stop backend/worker writers and keep a current backup.

  Scope:
    - Add StaffSpecialty, TaskType, TaskOffer, SLAPolicy and SLAPolicyAction.
    - Add the approved V7 fields to existing tables.
    - Store a configurable 60-second clear duration per existing/new rule.
    - Enforce one active OperationalEvent per MonitoringRule + Zone.
    - Remove obsolete Incident severity and is_test_data columns.

  Compatibility:
    - ResponsePolicy, ResponsePolicyAction and TaskAssignmentHistory are retained.
    - Historical assignment rows are not fabricated into TaskOffer rows.
    - This file changes schema only. Run V10 afterward for reference seeds.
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

IF OBJECT_ID(N'dbo.UserAccount', N'U') IS NULL
   OR OBJECT_ID(N'dbo.Task', N'U') IS NULL
   OR OBJECT_ID(N'dbo.Incident', N'U') IS NULL
   OR OBJECT_ID(N'dbo.IncidentType', N'U') IS NULL
   OR OBJECT_ID(N'dbo.MonitoringRule', N'U') IS NULL
   OR OBJECT_ID(N'dbo.OperationalEvent', N'U') IS NULL
   OR OBJECT_ID(N'dbo.StaffReport', N'U') IS NULL
   OR OBJECT_ID(N'dbo.Role', N'U') IS NULL
   OR OBJECT_ID(N'dbo.OperationalEventType', N'U') IS NULL
   OR OBJECT_ID(N'dbo.ResponsePolicy', N'U') IS NULL
   OR OBJECT_ID(N'dbo.ResponsePolicyAction', N'U') IS NULL
    THROW 51600, 'V9 requires the V6 canonical schema and legacy policy tables.', 1;

IF COL_LENGTH(N'dbo.Shift', N'week_start') IS NULL
   OR OBJECT_ID(N'dbo.SystemSetting', N'U') IS NULL
    THROW 51601, 'Apply Database V7 and V8 before V9.', 1;

IF OBJECT_ID(N'dbo.StaffSpecialty', N'U') IS NOT NULL
   OR OBJECT_ID(N'dbo.TaskType', N'U') IS NOT NULL
   OR OBJECT_ID(N'dbo.TaskOffer', N'U') IS NOT NULL
   OR OBJECT_ID(N'dbo.SLAPolicy', N'U') IS NOT NULL
   OR OBJECT_ID(N'dbo.SLAPolicyAction', N'U') IS NOT NULL
    THROW 51602, 'V9 target tables already exist; inspect for an applied or partial migration.', 1;

IF EXISTS
(
    SELECT 1
    FROM dbo.OperationalEvent
    WHERE cleared_at IS NULL AND rule_id IS NOT NULL
    GROUP BY rule_id, zone_id
    HAVING COUNT(*) > 1
)
    THROW 51603, 'Resolve duplicate active OperationalEvents for the same rule and zone before V9.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    CREATE TABLE dbo.StaffSpecialty
    (
        specialty_id uniqueidentifier NOT NULL
            CONSTRAINT PK_StaffSpecialty PRIMARY KEY
            CONSTRAINT DF_StaffSpecialty_Id DEFAULT NEWSEQUENTIALID(),
        code nvarchar(100) NOT NULL,
        name nvarchar(200) NOT NULL,
        description nvarchar(1000) NULL,
        CONSTRAINT UQ_StaffSpecialty_Code UNIQUE (code),
        CONSTRAINT CK_StaffSpecialty_Code CHECK (LEN(LTRIM(RTRIM(code))) > 0),
        CONSTRAINT CK_StaffSpecialty_Name CHECK (LEN(LTRIM(RTRIM(name))) > 0)
    );

    CREATE TABLE dbo.TaskType
    (
        task_type_id uniqueidentifier NOT NULL
            CONSTRAINT PK_TaskType PRIMARY KEY
            CONSTRAINT DF_TaskType_Id DEFAULT NEWSEQUENTIALID(),
        code nvarchar(100) NOT NULL,
        name nvarchar(200) NOT NULL,
        description nvarchar(1000) NULL,
        required_specialty_id uniqueidentifier NOT NULL,
        source_category nvarchar(200) NOT NULL,
        CONSTRAINT UQ_TaskType_Code UNIQUE (code),
        CONSTRAINT FK_TaskType_RequiredSpecialty
            FOREIGN KEY (required_specialty_id) REFERENCES dbo.StaffSpecialty(specialty_id),
        CONSTRAINT CK_TaskType_Code CHECK (LEN(LTRIM(RTRIM(code))) > 0),
        CONSTRAINT CK_TaskType_Name CHECK (LEN(LTRIM(RTRIM(name))) > 0),
        CONSTRAINT CK_TaskType_SourceCategory CHECK (LEN(LTRIM(RTRIM(source_category))) > 0)
    );

    CREATE INDEX IX_TaskType_RequiredSpecialtyId
        ON dbo.TaskType(required_specialty_id);

    CREATE TABLE dbo.SLAPolicy
    (
        policy_id uniqueidentifier NOT NULL
            CONSTRAINT PK_SLAPolicy PRIMARY KEY
            CONSTRAINT DF_SLAPolicy_Id DEFAULT NEWSEQUENTIALID(),
        is_enabled bit NOT NULL
            CONSTRAINT DF_SLAPolicy_Enabled DEFAULT 1,
        version int NOT NULL
            CONSTRAINT DF_SLAPolicy_Version DEFAULT 1,
        created_at datetime2(3) NOT NULL
            CONSTRAINT DF_SLAPolicy_CreatedAt DEFAULT SYSUTCDATETIME(),
        updated_at datetime2(3) NOT NULL
            CONSTRAINT DF_SLAPolicy_UpdatedAt DEFAULT SYSUTCDATETIME(),
        problem_domain nvarchar(40) NOT NULL,
        event_type_id uniqueidentifier NULL,
        incident_type_id uniqueidentifier NULL,
        priority_code nvarchar(40) NOT NULL,
        response_target_sec int NOT NULL,
        resolution_target_sec int NOT NULL,
        offer_timeout_sec int NOT NULL,
        warning_percent int NOT NULL
            CONSTRAINT DF_SLAPolicy_WarningPercent DEFAULT 80,
        CONSTRAINT FK_SLAPolicy_EventType
            FOREIGN KEY (event_type_id) REFERENCES dbo.OperationalEventType(event_type_id),
        CONSTRAINT FK_SLAPolicy_IncidentType
            FOREIGN KEY (incident_type_id) REFERENCES dbo.IncidentType(incident_type_id),
        CONSTRAINT CK_SLAPolicy_Domain
            CHECK (problem_domain IN (N'OPERATIONAL_EVENT', N'INCIDENT')),
        CONSTRAINT CK_SLAPolicy_Scope
            CHECK
            (
                (problem_domain = N'OPERATIONAL_EVENT' AND incident_type_id IS NULL)
             OR (problem_domain = N'INCIDENT' AND event_type_id IS NULL)
            ),
        CONSTRAINT CK_SLAPolicy_Priority
            CHECK (priority_code IN (N'LOW', N'MEDIUM', N'HIGH', N'CRITICAL')),
        CONSTRAINT CK_SLAPolicy_Version CHECK (version > 0),
        CONSTRAINT CK_SLAPolicy_Targets
            CHECK (response_target_sec > 0 AND resolution_target_sec > 0 AND offer_timeout_sec > 0),
        CONSTRAINT CK_SLAPolicy_WarningPercent
            CHECK (warning_percent > 0 AND warning_percent < 100)
    );

    /* Only one enabled Incident policy may auto-match a given IncidentType.
       A NULL IncidentType is the optional explicit global fallback scope. */
    CREATE UNIQUE INDEX UX_SLAPolicy_Enabled_IncidentScope
        ON dbo.SLAPolicy(incident_type_id)
        WHERE is_enabled = 1 AND problem_domain = N'INCIDENT';

    /* OperationalEvent alert-level matching remains unseeded until its exact
       approved source-to-SLA mapping is available. */
    CREATE UNIQUE INDEX UX_SLAPolicy_Enabled_EventScope_Priority
        ON dbo.SLAPolicy(event_type_id, priority_code)
        WHERE is_enabled = 1 AND problem_domain = N'OPERATIONAL_EVENT';

    CREATE INDEX IX_SLAPolicy_EventTypeId
        ON dbo.SLAPolicy(event_type_id)
        WHERE event_type_id IS NOT NULL;

    CREATE INDEX IX_SLAPolicy_IncidentTypeId
        ON dbo.SLAPolicy(incident_type_id)
        WHERE incident_type_id IS NOT NULL;

    CREATE UNIQUE INDEX UX_SLAPolicy_Enabled_IncidentType
        ON dbo.SLAPolicy(incident_type_id)
        WHERE is_enabled = 1
          AND problem_domain = N'INCIDENT'
          AND incident_type_id IS NOT NULL;

    CREATE UNIQUE INDEX UX_SLAPolicy_Enabled_IncidentFallback
        ON dbo.SLAPolicy(problem_domain)
        WHERE is_enabled = 1
          AND problem_domain = N'INCIDENT'
          AND incident_type_id IS NULL;

    CREATE TABLE dbo.SLAPolicyAction
    (
        action_id uniqueidentifier NOT NULL
            CONSTRAINT PK_SLAPolicyAction PRIMARY KEY
            CONSTRAINT DF_SLAPolicyAction_Id DEFAULT NEWSEQUENTIALID(),
        policy_id uniqueidentifier NOT NULL,
        action_type nvarchar(120) NOT NULL,
        target_role_id uniqueidentifier NULL,
        execution_mode nvarchar(80) NOT NULL,
        condition_json nvarchar(max) NULL,
        action_parameters_json nvarchar(max) NULL,
        is_enabled bit NOT NULL
            CONSTRAINT DF_SLAPolicyAction_Enabled DEFAULT 1,
        created_at datetime2(3) NOT NULL
            CONSTRAINT DF_SLAPolicyAction_CreatedAt DEFAULT SYSUTCDATETIME(),
        updated_at datetime2(3) NOT NULL
            CONSTRAINT DF_SLAPolicyAction_UpdatedAt DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_SLAPolicyAction_Policy
            FOREIGN KEY (policy_id) REFERENCES dbo.SLAPolicy(policy_id),
        CONSTRAINT FK_SLAPolicyAction_TargetRole
            FOREIGN KEY (target_role_id) REFERENCES dbo.Role(role_id),
        CONSTRAINT CK_SLAPolicyAction_ActionType
            CHECK (LEN(LTRIM(RTRIM(action_type))) > 0),
        CONSTRAINT CK_SLAPolicyAction_ExecutionMode
            CHECK (LEN(LTRIM(RTRIM(execution_mode))) > 0),
        CONSTRAINT CK_SLAPolicyAction_ConditionJson
            CHECK (condition_json IS NULL OR ISJSON(condition_json) = 1),
        CONSTRAINT CK_SLAPolicyAction_ParametersJson
            CHECK (action_parameters_json IS NULL OR ISJSON(action_parameters_json) = 1)
    );

    CREATE INDEX IX_SLAPolicyAction_PolicyId
        ON dbo.SLAPolicyAction(policy_id);

    CREATE INDEX IX_SLAPolicyAction_TargetRoleId
        ON dbo.SLAPolicyAction(target_role_id)
        WHERE target_role_id IS NOT NULL;

    CREATE TABLE dbo.TaskOffer
    (
        offer_id uniqueidentifier NOT NULL
            CONSTRAINT PK_TaskOffer PRIMARY KEY
            CONSTRAINT DF_TaskOffer_Id DEFAULT NEWSEQUENTIALID(),
        task_id uniqueidentifier NOT NULL,
        staff_user_id uniqueidentifier NOT NULL,
        dispatch_cycle_id uniqueidentifier NOT NULL,
        wave_number int NOT NULL,
        dispatch_scope nvarchar(80) NOT NULL,
        status nvarchar(40) NOT NULL
            CONSTRAINT DF_TaskOffer_Status DEFAULT N'PENDING',
        decline_reason_code nvarchar(200) NULL,
        offered_at datetime2(3) NOT NULL
            CONSTRAINT DF_TaskOffer_OfferedAt DEFAULT SYSUTCDATETIME(),
        expires_at datetime2(3) NOT NULL,
        responded_at datetime2(3) NULL,
        CONSTRAINT FK_TaskOffer_Task
            FOREIGN KEY (task_id) REFERENCES dbo.Task(task_id),
        CONSTRAINT FK_TaskOffer_StaffUser
            FOREIGN KEY (staff_user_id) REFERENCES dbo.UserAccount(user_id),
        CONSTRAINT UQ_TaskOffer_Task_Cycle_Staff
            UNIQUE (task_id, dispatch_cycle_id, staff_user_id),
        CONSTRAINT CK_TaskOffer_Wave CHECK (wave_number > 0),
        CONSTRAINT CK_TaskOffer_Scope CHECK (LEN(LTRIM(RTRIM(dispatch_scope))) > 0),
        CONSTRAINT CK_TaskOffer_Status
            CHECK (status IN (N'PENDING', N'ACCEPTED', N'DECLINED', N'EXPIRED', N'CANCELLED')),
        CONSTRAINT CK_TaskOffer_Expiry CHECK (expires_at > offered_at),
        CONSTRAINT CK_TaskOffer_ResponseTime
            CHECK (responded_at IS NULL OR responded_at >= offered_at)
    );

    CREATE UNIQUE INDEX UX_TaskOffer_Accepted_Task
        ON dbo.TaskOffer(task_id)
        WHERE status = N'ACCEPTED';

    CREATE INDEX IX_TaskOffer_Staff_Status_Expiry
        ON dbo.TaskOffer(staff_user_id, status, expires_at);

    CREATE INDEX IX_TaskOffer_Task_Status
        ON dbo.TaskOffer(task_id, status);

    /* Add V7 fields dynamically so SQL Server does not bind later statements
       before the new columns exist. Historical rows intentionally stay NULL. */
    EXEC(N'ALTER TABLE dbo.UserAccount ADD specialty_id uniqueidentifier NULL;');
    EXEC(N'ALTER TABLE dbo.UserAccount WITH CHECK ADD CONSTRAINT FK_UserAccount_Specialty FOREIGN KEY (specialty_id) REFERENCES dbo.StaffSpecialty(specialty_id);');
    EXEC(N'CREATE INDEX IX_UserAccount_SpecialtyId ON dbo.UserAccount(specialty_id) WHERE specialty_id IS NOT NULL;');

    EXEC(N'ALTER TABLE dbo.Task ADD
        task_type_id uniqueidentifier NULL,
        sla_policy_id uniqueidentifier NULL,
        sla_snapshot_json nvarchar(max) NULL,
        response_deadline_at datetime2(3) NULL,
        resolution_deadline_at datetime2(3) NULL,
        verification_mode nvarchar(40) NULL,
        verification_method nvarchar(80) NULL,
        is_mandatory bit NOT NULL CONSTRAINT DF_Task_IsMandatory DEFAULT 0;');
    EXEC(N'ALTER TABLE dbo.Task WITH CHECK ADD CONSTRAINT FK_Task_TaskType FOREIGN KEY (task_type_id) REFERENCES dbo.TaskType(task_type_id);');
    EXEC(N'ALTER TABLE dbo.Task WITH CHECK ADD CONSTRAINT FK_Task_SLAPolicy FOREIGN KEY (sla_policy_id) REFERENCES dbo.SLAPolicy(policy_id);');
    EXEC(N'ALTER TABLE dbo.Task ADD CONSTRAINT CK_Task_SlaSnapshotJson CHECK (sla_snapshot_json IS NULL OR ISJSON(sla_snapshot_json) = 1);');
    EXEC(N'ALTER TABLE dbo.Task ADD CONSTRAINT CK_Task_Deadlines CHECK (response_deadline_at IS NULL OR resolution_deadline_at IS NULL OR response_deadline_at <= resolution_deadline_at);');
    EXEC(N'CREATE INDEX IX_Task_TaskTypeId ON dbo.Task(task_type_id) WHERE task_type_id IS NOT NULL;');
    EXEC(N'CREATE INDEX IX_Task_SLAPolicyId ON dbo.Task(sla_policy_id) WHERE sla_policy_id IS NOT NULL;');
    EXEC(N'CREATE INDEX IX_Task_ResponseDeadline_Open ON dbo.Task(response_deadline_at) WHERE response_deadline_at IS NOT NULL AND accepted_at IS NULL;');
    EXEC(N'CREATE INDEX IX_Task_ResolutionDeadline_Open ON dbo.Task(resolution_deadline_at) WHERE resolution_deadline_at IS NOT NULL AND verified_at IS NULL;');

    EXEC(N'ALTER TABLE dbo.Incident ADD
        sla_policy_id uniqueidentifier NULL,
        sla_snapshot_json nvarchar(max) NULL,
        resolution_deadline_at datetime2(3) NULL,
        mitigated_at datetime2(3) NULL;');
    EXEC(N'ALTER TABLE dbo.Incident WITH CHECK ADD CONSTRAINT FK_Incident_SLAPolicy FOREIGN KEY (sla_policy_id) REFERENCES dbo.SLAPolicy(policy_id);');
    EXEC(N'ALTER TABLE dbo.Incident ADD CONSTRAINT CK_Incident_SlaSnapshotJson CHECK (sla_snapshot_json IS NULL OR ISJSON(sla_snapshot_json) = 1);');
    EXEC(N'ALTER TABLE dbo.Incident ADD CONSTRAINT CK_Incident_MitigatedAt CHECK (mitigated_at IS NULL OR mitigated_at >= created_at);');
    EXEC(N'CREATE INDEX IX_Incident_SLAPolicyId ON dbo.Incident(sla_policy_id) WHERE sla_policy_id IS NOT NULL;');
    EXEC(N'CREATE INDEX IX_Incident_ResolutionDeadline_Open ON dbo.Incident(resolution_deadline_at) WHERE resolution_deadline_at IS NOT NULL AND closed_at IS NULL;');

    EXEC(N'ALTER TABLE dbo.MonitoringRule ADD clear_duration_sec int NOT NULL CONSTRAINT DF_MonitoringRule_ClearDuration DEFAULT 60;');
    EXEC(N'ALTER TABLE dbo.MonitoringRule ADD CONSTRAINT CK_MonitoringRule_ClearDuration CHECK (clear_duration_sec > 0);');

    EXEC(N'ALTER TABLE dbo.StaffReport ADD location_description nvarchar(1000) NULL;');

    /* Replace the old camera/type uniqueness with the approved rule/zone
       episode identity. Historical rows and timestamps are untouched. */
    IF EXISTS
    (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID(N'dbo.OperationalEvent')
          AND name = N'UX_OperationalEvent_Active_Camera_Zone_EventType'
    )
        DROP INDEX UX_OperationalEvent_Active_Camera_Zone_EventType ON dbo.OperationalEvent;

    CREATE UNIQUE INDEX UX_OperationalEvent_Active_Rule_Zone
        ON dbo.OperationalEvent(rule_id, zone_id)
        WHERE cleared_at IS NULL AND rule_id IS NOT NULL;

    /* Remove Incident severity without replacing it. OperationalEvent.priority
       remains the independent WARNING/CRITICAL alert level. */
    IF OBJECT_ID(N'dbo.CK_Incident_Severity', N'C') IS NOT NULL
        ALTER TABLE dbo.Incident DROP CONSTRAINT CK_Incident_Severity;
    IF OBJECT_ID(N'dbo.DF_Incident_Severity', N'D') IS NOT NULL
        ALTER TABLE dbo.Incident DROP CONSTRAINT DF_Incident_Severity;
    IF COL_LENGTH(N'dbo.Incident', N'severity') IS NOT NULL
        ALTER TABLE dbo.Incident DROP COLUMN severity;

    IF OBJECT_ID(N'dbo.CK_IncidentType_Severity', N'C') IS NOT NULL
        ALTER TABLE dbo.IncidentType DROP CONSTRAINT CK_IncidentType_Severity;
    IF OBJECT_ID(N'dbo.DF_IncidentType_Severity', N'D') IS NOT NULL
        ALTER TABLE dbo.IncidentType DROP CONSTRAINT DF_IncidentType_Severity;
    IF COL_LENGTH(N'dbo.IncidentType', N'default_severity') IS NOT NULL
        ALTER TABLE dbo.IncidentType DROP COLUMN default_severity;

    /* Current canonical V6 has no is_test_data columns. These guarded drops
       also reconcile older V6 variants without deleting their business rows. */
    DECLARE @obsolete TABLE (table_name sysname NOT NULL, column_name sysname NOT NULL);
    INSERT @obsolete (table_name, column_name)
    VALUES
        (N'OperationalEvent', N'is_test_data'),
        (N'Incident', N'is_test_data'),
        (N'Task', N'is_test_data'),
        (N'ZoneMetric', N'is_test_data');

    DECLARE @table_name sysname, @column_name sysname, @object_id int, @column_id int, @sql nvarchar(max);
    DECLARE obsolete_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT table_name, column_name FROM @obsolete;

    OPEN obsolete_cursor;
    FETCH NEXT FROM obsolete_cursor INTO @table_name, @column_name;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @object_id = OBJECT_ID(N'dbo.' + @table_name, N'U');
        SET @column_id = CASE WHEN @object_id IS NULL THEN NULL ELSE COLUMNPROPERTY(@object_id, @column_name, 'ColumnId') END;

        IF @column_id IS NOT NULL
        BEGIN
            SET @sql = N'';
            SELECT @sql = @sql + N'ALTER TABLE dbo.' + QUOTENAME(@table_name)
                + N' DROP CONSTRAINT ' + QUOTENAME(dc.name) + N';'
            FROM sys.default_constraints dc
            WHERE dc.parent_object_id = @object_id AND dc.parent_column_id = @column_id;

            SELECT @sql = @sql + N'ALTER TABLE dbo.' + QUOTENAME(@table_name)
                + N' DROP CONSTRAINT ' + QUOTENAME(cc.name) + N';'
            FROM sys.check_constraints cc
            JOIN sys.sql_expression_dependencies dep ON dep.referencing_id = cc.object_id
            WHERE cc.parent_object_id = @object_id
              AND dep.referenced_id = @object_id
              AND dep.referenced_minor_id = @column_id;

            SELECT @sql = @sql +
                CASE WHEN i.is_unique_constraint = 1
                     THEN N'ALTER TABLE dbo.' + QUOTENAME(@table_name) + N' DROP CONSTRAINT ' + QUOTENAME(i.name) + N';'
                     ELSE N'DROP INDEX ' + QUOTENAME(i.name) + N' ON dbo.' + QUOTENAME(@table_name) + N';'
                END
            FROM sys.indexes i
            WHERE i.object_id = @object_id
              AND EXISTS
              (
                  SELECT 1 FROM sys.index_columns ic
                  WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id AND ic.column_id = @column_id
              );

            IF LEN(@sql) > 0 EXEC sys.sp_executesql @sql;
            SET @sql = N'ALTER TABLE dbo.' + QUOTENAME(@table_name) + N' DROP COLUMN ' + QUOTENAME(@column_name) + N';';
            EXEC sys.sp_executesql @sql;
        END;

        FETCH NEXT FROM obsolete_cursor INTO @table_name, @column_name;
    END;
    CLOSE obsolete_cursor;
    DEALLOCATE obsolete_cursor;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF CURSOR_STATUS('local', 'obsolete_cursor') >= 0
        CLOSE obsolete_cursor;
    IF CURSOR_STATUS('local', 'obsolete_cursor') > -3
        DEALLOCATE obsolete_cursor;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT
    OBJECT_ID(N'dbo.StaffSpecialty', N'U') AS staff_specialty_object_id,
    OBJECT_ID(N'dbo.TaskType', N'U') AS task_type_object_id,
    OBJECT_ID(N'dbo.TaskOffer', N'U') AS task_offer_object_id,
    OBJECT_ID(N'dbo.SLAPolicy', N'U') AS sla_policy_object_id,
    OBJECT_ID(N'dbo.SLAPolicyAction', N'U') AS sla_policy_action_object_id,
    COL_LENGTH(N'dbo.MonitoringRule', N'clear_duration_sec') AS clear_duration_column,
    COL_LENGTH(N'dbo.Incident', N'severity') AS removed_incident_severity_column,
    COL_LENGTH(N'dbo.IncidentType', N'default_severity') AS removed_incident_type_severity_column,
    N'ERD V7 schema migration completed. Run Database V10 seeds next.' AS result;
