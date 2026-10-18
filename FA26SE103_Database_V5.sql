/* ============================================================================
   FA26SE103 Database V5 - ERD v6 compatibility upgrade (Microsoft SQL Server)

   Adds the ERD v6 structures that can be introduced without breaking the
   current backend:
   - ServiceHealthEvent and SystemSetting
   - MonitoringRule.outcome_type
   - Zone.min_staff
   - ShiftSwapRequest expiry/cancellation fields
   - Incident.monitoring_rule_id
   - Task.rejection_count
   - NotificationRecipient delivery-attempt summary fields
   - AuditLog.result_status and ZoneMetric.config_version

   Before running:
   1. Database V2, V3 and V4 must already be applied.
   2. Stop backend/AI writers.
   3. Keep a current database backup available.
   4. Run this entire file in SSMS against FA26SE103_Dev.

   Compatibility boundary:
   - This migration does not insert test/demo data.
   - Legacy V5 columns and the legacy NotificationConfig and
     ZoneShiftRequirement tables are retained until backend code no longer
     depends on them. Remove them only in a separately verified cleanup.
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

IF OBJECT_ID(N'dbo.StaffReportMedia', N'U') IS NULL
   OR OBJECT_ID(N'dbo.ShiftSwapRequest', N'U') IS NULL
   OR COL_LENGTH(N'dbo.Task', N'planned_start_at') IS NULL
    THROW 51301, 'Apply FA26SE103 Database V2, V3 and V4 before V5.', 1;

IF OBJECT_ID(N'dbo.MonitoringRule', N'U') IS NULL
   OR OBJECT_ID(N'dbo.Incident', N'U') IS NULL
   OR OBJECT_ID(N'dbo.NotificationRecipient', N'U') IS NULL
   OR OBJECT_ID(N'dbo.AuditLog', N'U') IS NULL
   OR OBJECT_ID(N'dbo.ZoneMetric', N'U') IS NULL
    THROW 51302, 'Database V5 prerequisites are missing.', 1;

IF OBJECT_ID(N'dbo.ServiceHealthEvent', N'U') IS NOT NULL
   OR OBJECT_ID(N'dbo.SystemSetting', N'U') IS NOT NULL
   OR COL_LENGTH(N'dbo.MonitoringRule', N'outcome_type') IS NOT NULL
   OR COL_LENGTH(N'dbo.Zone', N'min_staff') IS NOT NULL
   OR COL_LENGTH(N'dbo.Incident', N'monitoring_rule_id') IS NOT NULL
   OR COL_LENGTH(N'dbo.Task', N'rejection_count') IS NOT NULL
    THROW 51303, 'Database V5 already appears to be applied or partially applied.', 1;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    /* ------------------------------------------------------------------
       Rule outcome and Incident provenance
       ------------------------------------------------------------------ */

    ALTER TABLE dbo.MonitoringRule ADD
        outcome_type nvarchar(40) NOT NULL
            CONSTRAINT DF_MonitoringRule_OutcomeType DEFAULT N'OPERATIONAL_EVENT';

    EXEC sys.sp_executesql N'
        ALTER TABLE dbo.MonitoringRule
            ADD CONSTRAINT CK_MonitoringRule_OutcomeType
            CHECK (outcome_type IN (N''OPERATIONAL_EVENT'', N''INCIDENT''));';

    ALTER TABLE dbo.Incident ADD monitoring_rule_id uniqueidentifier NULL;

    /* Preserve rule provenance for legacy Incidents when all linked Events
       agree on one rule. Ambiguous legacy Incidents remain NULL. */
    EXEC sys.sp_executesql N'
        UPDATE incident_row
        SET monitoring_rule_id = event_row.rule_id
        FROM dbo.Incident AS incident_row
        JOIN dbo.OperationalEvent AS event_row
          ON event_row.incident_id = incident_row.incident_id
         AND event_row.rule_id IS NOT NULL
        WHERE incident_row.monitoring_rule_id IS NULL
          AND NOT EXISTS
          (
              SELECT 1
              FROM dbo.OperationalEvent AS other_event
              WHERE other_event.incident_id = incident_row.incident_id
                AND other_event.rule_id IS NOT NULL
                AND other_event.rule_id <> event_row.rule_id
          );';

    EXEC sys.sp_executesql N'
        ALTER TABLE dbo.Incident WITH CHECK
            ADD CONSTRAINT FK_Incident_MonitoringRule
            FOREIGN KEY (monitoring_rule_id) REFERENCES dbo.MonitoringRule(rule_id);';

    EXEC sys.sp_executesql N'
        CREATE INDEX IX_Incident_MonitoringRuleId
            ON dbo.Incident(monitoring_rule_id)
            WHERE monitoring_rule_id IS NOT NULL;';

    /* ------------------------------------------------------------------
       Staffing and shift-request lifecycle
       ------------------------------------------------------------------ */

    ALTER TABLE dbo.Zone ADD
        min_staff int NOT NULL CONSTRAINT DF_Zone_MinStaff DEFAULT 0;

    EXEC sys.sp_executesql N'
        ALTER TABLE dbo.Zone
            ADD CONSTRAINT CK_Zone_MinStaff CHECK (min_staff >= 0);';

    ALTER TABLE dbo.ShiftSwapRequest ADD
        expires_at datetime2(3) NULL,
        cancelled_by_user_id uniqueidentifier NULL,
        cancelled_at datetime2(3) NULL,
        cancellation_reason nvarchar(1000) NULL;

    EXEC sys.sp_executesql N'
        ALTER TABLE dbo.ShiftSwapRequest WITH CHECK
            ADD CONSTRAINT FK_ShiftSwapRequest_CancelledBy
            FOREIGN KEY (cancelled_by_user_id) REFERENCES dbo.UserAccount(user_id);';

    EXEC sys.sp_executesql N'
        ALTER TABLE dbo.ShiftSwapRequest
            ADD CONSTRAINT CK_ShiftSwapRequest_Expiry
            CHECK (expires_at IS NULL OR expires_at >= created_at);';

    EXEC sys.sp_executesql N'
        ALTER TABLE dbo.ShiftSwapRequest
            ADD CONSTRAINT CK_ShiftSwapRequest_Cancellation
            CHECK
            (
                (cancelled_at IS NULL AND cancelled_by_user_id IS NULL
                    AND cancellation_reason IS NULL)
             OR (cancelled_at IS NOT NULL AND cancelled_by_user_id IS NOT NULL
                    AND cancelled_at >= created_at)
            );';

    EXEC sys.sp_executesql N'
        CREATE INDEX IX_ShiftSwapRequest_ExpiresAt
            ON dbo.ShiftSwapRequest(expires_at)
            WHERE expires_at IS NOT NULL;';

    /* ------------------------------------------------------------------
       Task, notification, audit and metric additions
       ------------------------------------------------------------------ */

    ALTER TABLE dbo.Task ADD
        rejection_count int NOT NULL CONSTRAINT DF_Task_RejectionCount DEFAULT 0;

    EXEC sys.sp_executesql N'
        ALTER TABLE dbo.Task
            ADD CONSTRAINT CK_Task_RejectionCount CHECK (rejection_count >= 0);';

    ALTER TABLE dbo.NotificationRecipient ADD
        attempt_count int NOT NULL
            CONSTRAINT DF_NotificationRecipient_AttemptCount DEFAULT 0,
        last_attempt_at datetime2(3) NULL,
        provider_status nvarchar(200) NULL;

    EXEC sys.sp_executesql N'
        ALTER TABLE dbo.NotificationRecipient
            ADD CONSTRAINT CK_NotificationRecipient_AttemptCount
            CHECK (attempt_count >= 0);';

    EXEC sys.sp_executesql N'
        ALTER TABLE dbo.NotificationRecipient
            ADD CONSTRAINT CK_NotificationRecipient_AttemptState
            CHECK
            (
                (attempt_count = 0 AND last_attempt_at IS NULL)
             OR (attempt_count > 0 AND last_attempt_at IS NOT NULL)
            );';

    ALTER TABLE dbo.AuditLog ADD result_status nvarchar(40) NULL;

    EXEC sys.sp_executesql N'
        ALTER TABLE dbo.AuditLog
            ADD CONSTRAINT CK_AuditLog_ResultStatus
            CHECK (result_status IS NULL OR LEN(LTRIM(RTRIM(result_status))) > 0);';

    ALTER TABLE dbo.ZoneMetric ADD config_version int NULL;

    EXEC sys.sp_executesql N'
        ALTER TABLE dbo.ZoneMetric
            ADD CONSTRAINT CK_ZoneMetric_ConfigVersion
            CHECK (config_version IS NULL OR config_version > 0);';

    /* ------------------------------------------------------------------
       Service-level health history
       ------------------------------------------------------------------ */

    CREATE TABLE dbo.ServiceHealthEvent
    (
        health_event_id uniqueidentifier NOT NULL
            CONSTRAINT PK_ServiceHealthEvent PRIMARY KEY
            CONSTRAINT DF_ServiceHealthEvent_Id DEFAULT NEWSEQUENTIALID(),
        service_name nvarchar(200) NOT NULL,
        status nvarchar(40) NOT NULL,
        error_summary nvarchar(2000) NULL,
        detected_at datetime2(3) NOT NULL
            CONSTRAINT DF_ServiceHealthEvent_DetectedAt DEFAULT SYSUTCDATETIME(),
        resolved_at datetime2(3) NULL,
        CONSTRAINT CK_ServiceHealthEvent_ServiceName
            CHECK (LEN(LTRIM(RTRIM(service_name))) > 0),
        CONSTRAINT CK_ServiceHealthEvent_Status
            CHECK (LEN(LTRIM(RTRIM(status))) > 0),
        CONSTRAINT CK_ServiceHealthEvent_Times
            CHECK (resolved_at IS NULL OR resolved_at >= detected_at)
    );

    CREATE INDEX IX_ServiceHealthEvent_Service_DetectedAt
        ON dbo.ServiceHealthEvent(service_name, detected_at DESC);

    CREATE INDEX IX_ServiceHealthEvent_Unresolved
        ON dbo.ServiceHealthEvent(service_name, status, detected_at DESC)
        WHERE resolved_at IS NULL;

    /* ------------------------------------------------------------------
       Non-secret global settings
       ------------------------------------------------------------------ */

    CREATE TABLE dbo.SystemSetting
    (
        setting_id uniqueidentifier NOT NULL
            CONSTRAINT PK_SystemSetting PRIMARY KEY
            CONSTRAINT DF_SystemSetting_Id DEFAULT NEWSEQUENTIALID(),
        setting_key nvarchar(200) NOT NULL,
        setting_value nvarchar(max) NOT NULL,
        value_type nvarchar(40) NOT NULL,
        updated_by_user_id uniqueidentifier NULL,
        updated_at datetime2(3) NOT NULL
            CONSTRAINT DF_SystemSetting_UpdatedAt DEFAULT SYSUTCDATETIME(),
        CONSTRAINT UQ_SystemSetting_Key UNIQUE (setting_key),
        CONSTRAINT FK_SystemSetting_UpdatedBy
            FOREIGN KEY (updated_by_user_id) REFERENCES dbo.UserAccount(user_id),
        CONSTRAINT CK_SystemSetting_Key
            CHECK (LEN(LTRIM(RTRIM(setting_key))) > 0),
        CONSTRAINT CK_SystemSetting_ValueType
            CHECK (LEN(LTRIM(RTRIM(value_type))) > 0)
    );

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

SELECT
    OBJECT_ID(N'dbo.ServiceHealthEvent', N'U') AS service_health_event_object_id,
    OBJECT_ID(N'dbo.SystemSetting', N'U') AS system_setting_object_id,
    COL_LENGTH(N'dbo.MonitoringRule', N'outcome_type') AS monitoring_rule_outcome_type_column,
    COL_LENGTH(N'dbo.Zone', N'min_staff') AS zone_min_staff_column,
    COL_LENGTH(N'dbo.Incident', N'monitoring_rule_id') AS incident_monitoring_rule_column,
    COL_LENGTH(N'dbo.Task', N'rejection_count') AS task_rejection_count_column,
    COL_LENGTH(N'dbo.NotificationRecipient', N'attempt_count') AS notification_attempt_count_column,
    COL_LENGTH(N'dbo.AuditLog', N'result_status') AS audit_result_status_column,
    COL_LENGTH(N'dbo.ZoneMetric', N'config_version') AS zone_metric_config_version_column,
    N'ERD v6 compatibility migration completed.' AS result;
GO
