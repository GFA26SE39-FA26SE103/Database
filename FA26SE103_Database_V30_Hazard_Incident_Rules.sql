-- V30, after V29: reuse MonitoringRule/CameraZoneMapping/IncidentDetection for hazards.
-- Review/back up the intended database; stop AI workers and coordinate the BE release.
-- Run as one batch without an open transaction. Rerunnable; no row repair/reset/seeding.
-- Fallen Person POSE/BOX records, episode identities, SLA and task mappings are retained.
-- Only detector_code and its CHECK/default constraints are intentionally removed.
-- Unexpected dependencies fail atomically; review them rather than forcing a drop.
-- Schema locks and WITH CHECK validation scale with existing rule/detection row counts;
-- schedule a maintenance window. No per-row loop or cross-store data operation.
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() IN (N'master', N'model', N'msdb', N'tempdb')
    THROW 53000, 'Select the intended user database before applying V30.', 1;
IF @@TRANCOUNT <> 0
    THROW 53000, 'Run V30 without an existing transaction.', 1;
IF OBJECT_ID(N'dbo.MonitoringRule', N'U') IS NULL
    OR OBJECT_ID(N'dbo.IncidentDetection', N'U') IS NULL
    OR OBJECT_ID(N'dbo.IncidentType', N'U') IS NULL
    OR OBJECT_ID(N'dbo.Incident', N'U') IS NULL
    THROW 53000, 'V30 requires the existing monitoring and Fallen Person detection schema.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    -- Catalog-bounded DDL aggregation: only CHECK/default constraints on one column.
    -- QUOTENAME handles system-generated names; no externally supplied identifiers.
    DECLARE @drop nvarchar(max) = N'';
    IF COL_LENGTH(N'dbo.IncidentDetection', N'detector_code') IS NOT NULL
    BEGIN
        SELECT @drop = STRING_AGG(CONVERT(nvarchar(max),
            N'ALTER TABLE dbo.IncidentDetection DROP CONSTRAINT ' + QUOTENAME(dependency.name) + N';'), N'')
        FROM (
            SELECT c.name FROM sys.check_constraints c
            WHERE c.parent_object_id = OBJECT_ID(N'dbo.IncidentDetection')
              AND (c.parent_column_id = COLUMNPROPERTY(c.parent_object_id, N'detector_code', 'ColumnId')
                   OR c.definition LIKE N'%detector[_]code%')
            UNION ALL
            SELECT d.name FROM sys.default_constraints d
            WHERE d.parent_object_id = OBJECT_ID(N'dbo.IncidentDetection')
              AND d.parent_column_id = COLUMNPROPERTY(d.parent_object_id, N'detector_code', 'ColumnId')
        ) dependency;
        IF LEN(@drop) > 0 EXEC sys.sp_executesql @drop;
        EXEC sys.sp_executesql N'ALTER TABLE dbo.IncidentDetection DROP COLUMN [detector_code];';
    END;

    IF OBJECT_ID(N'dbo.CK_IncidentDetection_Method', N'C') IS NOT NULL
        ALTER TABLE dbo.IncidentDetection DROP CONSTRAINT CK_IncidentDetection_Method;
    IF OBJECT_ID(N'dbo.CK_IncidentDetection_Track', N'C') IS NOT NULL
        ALTER TABLE dbo.IncidentDetection DROP CONSTRAINT CK_IncidentDetection_Track;
    ALTER TABLE dbo.IncidentDetection ALTER COLUMN [track_id] int NULL;
    ALTER TABLE dbo.IncidentDetection ALTER COLUMN [detection_method] nvarchar(30) NOT NULL;
    ALTER TABLE dbo.IncidentDetection WITH CHECK ADD CONSTRAINT [CK_IncidentDetection_Method] CHECK ([detection_method] IN (N'POSE', N'BOX', N'OBSTRUCTION', N'SPILL'));
    ALTER TABLE dbo.IncidentDetection WITH CHECK ADD CONSTRAINT [CK_IncidentDetection_Track] CHECK ([track_id] IS NULL OR [track_id]>(0));

    IF COL_LENGTH(N'dbo.MonitoringRule', N'incident_type_id') IS NULL
        EXEC sys.sp_executesql N'ALTER TABLE dbo.MonitoringRule ADD [incident_type_id] uniqueidentifier NULL;';
    IF OBJECT_ID(N'dbo.CK_MonitoringRule_ExactlyOneOutcome', N'C') IS NOT NULL
        ALTER TABLE dbo.MonitoringRule DROP CONSTRAINT CK_MonitoringRule_ExactlyOneOutcome;
    IF OBJECT_ID(N'dbo.CK_MonitoringRule_OutcomeType', N'C') IS NOT NULL
        ALTER TABLE dbo.MonitoringRule DROP CONSTRAINT CK_MonitoringRule_OutcomeType;
    IF OBJECT_ID(N'dbo.CK_MonitoringRule_Thresholds', N'C') IS NOT NULL
        ALTER TABLE dbo.MonitoringRule DROP CONSTRAINT CK_MonitoringRule_Thresholds;
    IF OBJECT_ID(N'dbo.CK_MonitoringRule_Unit', N'C') IS NOT NULL
        ALTER TABLE dbo.MonitoringRule DROP CONSTRAINT CK_MonitoringRule_Unit;
    ALTER TABLE dbo.MonitoringRule ALTER COLUMN [warning_threshold] decimal(18,4) NULL;
    ALTER TABLE dbo.MonitoringRule ALTER COLUMN [critical_threshold] decimal(18,4) NULL;
    ALTER TABLE dbo.MonitoringRule ALTER COLUMN [threshold_unit] nvarchar(30) NULL;

    -- Compile references to the newly added column only after ADD has completed.
    EXEC sys.sp_executesql N'
    ALTER TABLE dbo.MonitoringRule WITH CHECK ADD CONSTRAINT [CK_MonitoringRule_ExactlyOneOutcome] CHECK (([outcome_type]=N''OPERATIONAL_EVENT'' AND [event_type_id] IS NOT NULL AND [incident_type_id] IS NULL) OR ([outcome_type]=N''INCIDENT'' AND [event_type_id] IS NULL AND [incident_type_id] IS NOT NULL));
    ALTER TABLE dbo.MonitoringRule WITH CHECK ADD CONSTRAINT [CK_MonitoringRule_OutcomeType] CHECK ([outcome_type] IN (N''OPERATIONAL_EVENT'', N''INCIDENT''));
    ALTER TABLE dbo.MonitoringRule WITH CHECK ADD CONSTRAINT [CK_MonitoringRule_Thresholds] CHECK (([outcome_type]=N''INCIDENT'' AND [warning_threshold] IS NULL AND [critical_threshold] IS NULL) OR ([outcome_type]=N''OPERATIONAL_EVENT'' AND [warning_threshold] IS NOT NULL AND [critical_threshold] IS NOT NULL AND [warning_threshold]>=(0) AND [critical_threshold]>[warning_threshold]));
    ALTER TABLE dbo.MonitoringRule WITH CHECK ADD CONSTRAINT [CK_MonitoringRule_Unit] CHECK (([outcome_type]=N''INCIDENT'' AND [threshold_unit] IS NULL) OR ([outcome_type]=N''OPERATIONAL_EVENT'' AND [threshold_unit] IS NOT NULL AND len(ltrim(rtrim([threshold_unit])))>(0)));';
    IF OBJECT_ID(N'dbo.FK_MonitoringRule_IncidentType', N'F') IS NULL
        EXEC sys.sp_executesql N'ALTER TABLE dbo.MonitoringRule WITH CHECK ADD CONSTRAINT [FK_MonitoringRule_IncidentType] FOREIGN KEY ([incident_type_id]) REFERENCES dbo.IncidentType ([incident_type_id]);';
    ALTER TABLE dbo.MonitoringRule WITH CHECK CHECK CONSTRAINT FK_MonitoringRule_IncidentType;

    -- Duplicate incident rules fail the unique build and roll back; never deduplicate rows.
    IF NOT EXISTS (SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID(N'dbo.MonitoringRule')
          AND name = N'UX_MonitoringRule_Config_IncidentType')
        EXEC sys.sp_executesql N'CREATE UNIQUE NONCLUSTERED INDEX [UX_MonitoringRule_Config_IncidentType] ON [dbo].[MonitoringRule] ([config_id], [incident_type_id]) WHERE [outcome_type]=N''INCIDENT'' AND [incident_type_id] IS NOT NULL;';

    -- Keep staff-report attribution strict while permitting existing AI-only incidents.
    IF OBJECT_ID(N'dbo.CK_Incident_Source', N'C') IS NOT NULL
        ALTER TABLE dbo.Incident DROP CONSTRAINT CK_Incident_Source;
    ALTER TABLE dbo.Incident WITH CHECK ADD CONSTRAINT [CK_Incident_Source] CHECK ([source_type]=N'STAFF_REPORT' AND [staff_report_id] IS NOT NULL OR [source_type]=N'AI_DETECTION' AND [staff_report_id] IS NULL AND [reported_by_user_id] IS NULL);

    COMMIT TRANSACTION;
    PRINT N'V30 complete. No rules enabled and no incident, task, SLA or mapping rows changed.';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
-- Recovery: disable incident rules/workers first. Before COMMIT failures roll back all DDL.
-- After COMMIT, restoring detector_code requires a reviewed backup: its values are removed.
-- Do not narrow methods/thresholds again once hazard rows exist. Prefer a forward correction.
