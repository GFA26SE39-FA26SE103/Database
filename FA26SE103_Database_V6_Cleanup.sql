/* ============================================================================
   FA26SE103 Database V6 - final ERD v6 cleanup (Microsoft SQL Server)

   DESTRUCTIVE CUTOVER. Run only after the V6-aware backend has been deployed
   and all older backend/AI writers have been stopped.

   Before running:
   1. Apply FA26SE103_Database_V5.sql.
   2. Back up FA26SE103_Dev.
   3. Confirm no deployed code reads/writes the legacy columns below.
   4. Review every preflight THROW result. This script never silently deletes
      legacy configuration rows that cannot be mapped without a team decision.

   No test/demo rows are inserted by this migration.
   ============================================================================ */

USE [FA26SE103_Dev];
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET QUOTED_IDENTIFIER ON;
SET NUMERIC_ROUNDABORT OFF;
GO

IF OBJECT_ID(N'dbo.ServiceHealthEvent', N'U') IS NULL
   OR OBJECT_ID(N'dbo.SystemSetting', N'U') IS NULL
   OR COL_LENGTH(N'dbo.MonitoringRule', N'outcome_type') IS NULL
    THROW 51401, 'Apply FA26SE103 Database V5 before the V6 cleanup.', 1;

IF OBJECT_ID(N'dbo.NotificationConfig', N'U') IS NULL
   AND OBJECT_ID(N'dbo.ZoneShiftRequirement', N'U') IS NULL
   AND COL_LENGTH(N'dbo.OperationalEvent', N'incident_id') IS NULL
    THROW 51402, 'Database V6 cleanup already appears to be applied.', 1;

IF EXISTS (SELECT 1 FROM dbo.MonitoringRule WHERE outcome_type NOT IN (N'OPERATIONAL_EVENT', N'INCIDENT'))
    THROW 51403, 'MonitoringRule contains an unsupported outcome_type.', 1;
IF EXISTS (SELECT 1 FROM dbo.MonitoringRule WHERE outcome_type=N'OPERATIONAL_EVENT' AND event_type_id IS NULL)
    THROW 51404, 'An operational-event rule has no event_type_id.', 1;
IF EXISTS (SELECT 1 FROM dbo.MonitoringRule WHERE outcome_type=N'INCIDENT' AND incident_type_id IS NULL)
    THROW 51405, 'An Incident rule has no incident_type_id.', 1;

IF OBJECT_ID(N'dbo.NotificationConfig', N'U') IS NOT NULL
   AND EXISTS (SELECT 1 FROM dbo.NotificationConfig)
    THROW 51406, 'NotificationConfig contains rows. Migrate approved values to SystemSetting before cleanup.', 1;
IF OBJECT_ID(N'dbo.ZoneShiftRequirement', N'U') IS NOT NULL
   AND EXISTS (SELECT 1 FROM dbo.ZoneShiftRequirement)
    THROW 51407, 'ZoneShiftRequirement contains shift-specific rows that cannot be collapsed automatically to Zone.min_staff.', 1;
IF COL_LENGTH(N'dbo.Recommendation', N'incident_id') IS NOT NULL
   AND EXISTS (SELECT 1 FROM dbo.Recommendation WHERE incident_id IS NOT NULL)
    THROW 51408, 'Recommendation contains Incident links with no approved V6 mapping.', 1;
IF COL_LENGTH(N'dbo.ResponsePolicy', N'incident_type_id') IS NOT NULL
   AND EXISTS (SELECT 1 FROM dbo.ResponsePolicy WHERE incident_type_id IS NOT NULL OR incident_severity IS NOT NULL)
    THROW 51409, 'ResponsePolicy contains legacy Incident qualification data.', 1;
IF COL_LENGTH(N'dbo.ResponsePolicyAction', N'target_incident_type_id') IS NOT NULL
   AND EXISTS (SELECT 1 FROM dbo.ResponsePolicyAction WHERE target_incident_type_id IS NOT NULL OR proposed_incident_severity IS NOT NULL)
    THROW 51410, 'ResponsePolicyAction contains legacy Incident qualification data.', 1;

/* V6 Incidents must come directly from an INCIDENT rule or a StaffReport. */
IF EXISTS
(
    SELECT 1
    FROM dbo.Incident AS incident_row
    LEFT JOIN dbo.MonitoringRule AS rule_row
        ON rule_row.rule_id=incident_row.monitoring_rule_id
    WHERE
        (incident_row.source_type IN (N'AI_DETECTED', N'MONITORING_RULE')
         AND (incident_row.monitoring_rule_id IS NULL
              OR incident_row.staff_report_id IS NOT NULL
              OR rule_row.rule_id IS NULL
              OR rule_row.outcome_type<>N'INCIDENT'))
        OR
        (incident_row.source_type IN (N'STAFF_REPORTED', N'STAFF_REPORT')
         AND (incident_row.staff_report_id IS NULL
              OR incident_row.monitoring_rule_id IS NOT NULL))
        OR incident_row.source_type NOT IN
           (N'AI_DETECTED', N'MONITORING_RULE', N'STAFF_REPORTED', N'STAFF_REPORT')
)
    THROW 51411, 'Incident source provenance cannot be represented truthfully in V6.', 1;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    /* MonitoringRule becomes a true discriminated Event/Incident target. */
    IF EXISTS (SELECT 1 FROM sys.key_constraints WHERE parent_object_id=OBJECT_ID(N'dbo.MonitoringRule') AND name=N'UQ_MonitoringRule_Config_EventType')
        ALTER TABLE dbo.MonitoringRule DROP CONSTRAINT UQ_MonitoringRule_Config_EventType;
    ELSE
        DROP INDEX IF EXISTS UQ_MonitoringRule_Config_EventType ON dbo.MonitoringRule;
    IF EXISTS (SELECT 1 FROM sys.key_constraints WHERE parent_object_id=OBJECT_ID(N'dbo.MonitoringRule') AND name=N'UQ_MonitoringRule_Config_IncidentType')
        ALTER TABLE dbo.MonitoringRule DROP CONSTRAINT UQ_MonitoringRule_Config_IncidentType;
    ELSE
        DROP INDEX IF EXISTS UQ_MonitoringRule_Config_IncidentType ON dbo.MonitoringRule;

    ALTER TABLE dbo.MonitoringRule ALTER COLUMN event_type_id uniqueidentifier NULL;
    ALTER TABLE dbo.MonitoringRule ALTER COLUMN incident_type_id uniqueidentifier NULL;

    UPDATE dbo.MonitoringRule
    SET incident_type_id=NULL
    WHERE outcome_type=N'OPERATIONAL_EVENT';

    UPDATE dbo.MonitoringRule
    SET event_type_id=NULL
    WHERE outcome_type=N'INCIDENT';

    ALTER TABLE dbo.MonitoringRule ADD CONSTRAINT CK_MonitoringRule_ExactlyOneOutcome
        CHECK
        (
            (outcome_type=N'OPERATIONAL_EVENT' AND event_type_id IS NOT NULL AND incident_type_id IS NULL)
         OR (outcome_type=N'INCIDENT' AND incident_type_id IS NOT NULL AND event_type_id IS NULL)
        );

    CREATE UNIQUE INDEX UX_MonitoringRule_Config_EventType
        ON dbo.MonitoringRule(config_id,event_type_id)
        WHERE outcome_type=N'OPERATIONAL_EVENT' AND event_type_id IS NOT NULL;
    CREATE UNIQUE INDEX UX_MonitoringRule_Config_IncidentType
        ON dbo.MonitoringRule(config_id,incident_type_id)
        WHERE outcome_type=N'INCIDENT' AND incident_type_id IS NOT NULL;

    /* Event and Incident are parallel V6 branches. */
    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name=N'FK_OperationalEvent_Incident')
        ALTER TABLE dbo.OperationalEvent DROP CONSTRAINT FK_OperationalEvent_Incident;
    DROP INDEX IF EXISTS IX_OperationalEvent_Incident_Time ON dbo.OperationalEvent;
    IF COL_LENGTH(N'dbo.OperationalEvent', N'incident_id') IS NOT NULL
        ALTER TABLE dbo.OperationalEvent DROP COLUMN incident_id;
    IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id=OBJECT_ID(N'dbo.OperationalEvent') AND name=N'CK_OperationalEvent_Type')
        ALTER TABLE dbo.OperationalEvent DROP CONSTRAINT CK_OperationalEvent_Type;
    IF COL_LENGTH(N'dbo.OperationalEvent', N'event_type') IS NOT NULL
        ALTER TABLE dbo.OperationalEvent DROP COLUMN event_type;

    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name=N'FK_Incident_Camera')
        ALTER TABLE dbo.Incident DROP CONSTRAINT FK_Incident_Camera;
    IF COL_LENGTH(N'dbo.Incident', N'trigger_camera_id') IS NOT NULL
        ALTER TABLE dbo.Incident DROP COLUMN trigger_camera_id;

    IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id=OBJECT_ID(N'dbo.Incident') AND name=N'CK_Incident_Source')
        ALTER TABLE dbo.Incident DROP CONSTRAINT CK_Incident_Source;
    UPDATE dbo.Incident SET source_type=N'MONITORING_RULE' WHERE source_type=N'AI_DETECTED';
    UPDATE dbo.Incident SET source_type=N'STAFF_REPORT' WHERE source_type=N'STAFF_REPORTED';
    ALTER TABLE dbo.Incident ADD CONSTRAINT CK_Incident_Source
        CHECK
        (
            (source_type=N'MONITORING_RULE' AND monitoring_rule_id IS NOT NULL AND staff_report_id IS NULL)
         OR (source_type=N'STAFF_REPORT' AND staff_report_id IS NOT NULL AND monitoring_rule_id IS NULL)
        );

    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name=N'FK_Recommendation_Incident')
        ALTER TABLE dbo.Recommendation DROP CONSTRAINT FK_Recommendation_Incident;
    IF COL_LENGTH(N'dbo.Recommendation', N'incident_id') IS NOT NULL
        ALTER TABLE dbo.Recommendation DROP COLUMN incident_id;

    /* Incident measurement metadata belongs to OperationalEventType in V6. */
    IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name=N'CK_IncidentType_Source')
        ALTER TABLE dbo.IncidentType DROP CONSTRAINT CK_IncidentType_Source;
    IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name=N'CK_IncidentType_Measurement')
        ALTER TABLE dbo.IncidentType DROP CONSTRAINT CK_IncidentType_Measurement;
    IF COL_LENGTH(N'dbo.IncidentType', N'source_type') IS NOT NULL
        ALTER TABLE dbo.IncidentType DROP COLUMN source_type;
    IF COL_LENGTH(N'dbo.IncidentType', N'measurement_type') IS NOT NULL
        ALTER TABLE dbo.IncidentType DROP COLUMN measurement_type;

    /* Response policy is operational-Event routing in V6. */
    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name=N'FK_ResponsePolicy_IncidentType')
        ALTER TABLE dbo.ResponsePolicy DROP CONSTRAINT FK_ResponsePolicy_IncidentType;
    IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name=N'CK_ResponsePolicy_IncidentSeverity')
        ALTER TABLE dbo.ResponsePolicy DROP CONSTRAINT CK_ResponsePolicy_IncidentSeverity;
    IF COL_LENGTH(N'dbo.ResponsePolicy', N'incident_type_id') IS NOT NULL
        ALTER TABLE dbo.ResponsePolicy DROP COLUMN incident_type_id;
    IF COL_LENGTH(N'dbo.ResponsePolicy', N'incident_severity') IS NOT NULL
        ALTER TABLE dbo.ResponsePolicy DROP COLUMN incident_severity;

    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name=N'FK_ResponsePolicyAction_TargetIncidentType')
        ALTER TABLE dbo.ResponsePolicyAction DROP CONSTRAINT FK_ResponsePolicyAction_TargetIncidentType;
    IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name=N'CK_ResponsePolicyAction_IncidentQualification')
        ALTER TABLE dbo.ResponsePolicyAction DROP CONSTRAINT CK_ResponsePolicyAction_IncidentQualification;
    IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name=N'CK_ResponsePolicyAction_Type')
        ALTER TABLE dbo.ResponsePolicyAction DROP CONSTRAINT CK_ResponsePolicyAction_Type;
    IF COL_LENGTH(N'dbo.ResponsePolicyAction', N'target_incident_type_id') IS NOT NULL
        ALTER TABLE dbo.ResponsePolicyAction DROP COLUMN target_incident_type_id;
    IF COL_LENGTH(N'dbo.ResponsePolicyAction', N'proposed_incident_severity') IS NOT NULL
        ALTER TABLE dbo.ResponsePolicyAction DROP COLUMN proposed_incident_severity;
    ALTER TABLE dbo.ResponsePolicyAction ADD CONSTRAINT CK_ResponsePolicyAction_Type
        CHECK (action_type IN (N'NOTIFY',N'GENERATE_RECOMMENDATION',N'CREATE_OPERATIONAL_TASK'));

    IF OBJECT_ID(N'dbo.NotificationConfig', N'U') IS NOT NULL
        DROP TABLE dbo.NotificationConfig;
    IF OBJECT_ID(N'dbo.ZoneShiftRequirement', N'U') IS NOT NULL
        DROP TABLE dbo.ZoneShiftRequirement;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

SELECT
    (SELECT COUNT_BIG(*) FROM sys.tables WHERE schema_id=SCHEMA_ID(N'dbo')) AS dbo_table_count,
    COL_LENGTH(N'dbo.OperationalEvent', N'incident_id') AS operational_event_incident_column,
    COL_LENGTH(N'dbo.OperationalEvent', N'event_type') AS operational_event_legacy_type_column,
    COL_LENGTH(N'dbo.Incident', N'trigger_camera_id') AS incident_trigger_camera_column,
    COL_LENGTH(N'dbo.IncidentType', N'source_type') AS incident_type_source_column,
    COL_LENGTH(N'dbo.IncidentType', N'measurement_type') AS incident_type_measurement_column,
    OBJECT_ID(N'dbo.NotificationConfig', N'U') AS notification_config_object_id,
    OBJECT_ID(N'dbo.ZoneShiftRequirement', N'U') AS zone_shift_requirement_object_id,
    N'ERD v6 final cleanup completed.' AS result;
GO
