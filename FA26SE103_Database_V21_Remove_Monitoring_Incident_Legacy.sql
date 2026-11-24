-- Forward-only cutover: camera monitoring produces OperationalEvent, never Incident.
-- Run against the intended database only after reviewing the preflight counts below.
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRANSACTION;

    IF OBJECT_ID(N'dbo.MonitoringRule', N'U') IS NULL OR OBJECT_ID(N'dbo.Incident', N'U') IS NULL
        THROW 51260, 'MonitoringRule and Incident tables are required.', 1;
    IF EXISTS (SELECT 1 FROM dbo.MonitoringRule WHERE outcome_type <> N'OPERATIONAL_EVENT' OR event_type_id IS NULL)
        THROW 51261, 'Legacy monitoring rules must be reviewed before cutover.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Incident WHERE source_type <> N'STAFF_REPORT' OR staff_report_id IS NULL)
        THROW 51262, 'Non-StaffReport Incidents require manual review before cutover.', 1;

    -- Catalog entries that mirrored camera EventTypes are not StaffReport classifications.
    IF EXISTS (
        SELECT 1 FROM dbo.IncidentType t
        WHERE t.code IN (N'LONG_QUEUE', N'EXCESSIVE_WAITING_TIME', N'OVERCROWDING_CONGESTION', N'CHECKOUT_CAPACITY_ISSUE')
          AND (EXISTS (SELECT 1 FROM dbo.StaffReport r WHERE r.incident_type_id = t.incident_type_id)
            OR EXISTS (SELECT 1 FROM dbo.Incident i WHERE i.incident_type_id = t.incident_type_id)
            OR EXISTS (SELECT 1 FROM dbo.SLAPolicy p WHERE p.incident_type_id = t.incident_type_id))
    ) THROW 51263, 'Legacy IncidentType is referenced; classify dependent data before deletion.', 1;

    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_Incident_MonitoringRule')
        ALTER TABLE dbo.Incident DROP CONSTRAINT FK_Incident_MonitoringRule;
    IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.Incident') AND name = N'IX_Incident_MonitoringRuleId')
        DROP INDEX IX_Incident_MonitoringRuleId ON dbo.Incident;
    IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.Incident') AND name = N'UX_Incident_Open_MonitoringRule_Zone_Type')
        DROP INDEX UX_Incident_Open_MonitoringRule_Zone_Type ON dbo.Incident;
    IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id = OBJECT_ID(N'dbo.Incident') AND name = N'CK_Incident_Source')
        ALTER TABLE dbo.Incident DROP CONSTRAINT CK_Incident_Source;
    IF COL_LENGTH(N'dbo.Incident', N'monitoring_rule_id') IS NOT NULL
        ALTER TABLE dbo.Incident DROP COLUMN monitoring_rule_id;
    ALTER TABLE dbo.Incident WITH CHECK ADD CONSTRAINT CK_Incident_Source
        CHECK (source_type = N'STAFF_REPORT' AND staff_report_id IS NOT NULL);

    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_MonitoringRule_IncidentType')
        ALTER TABLE dbo.MonitoringRule DROP CONSTRAINT FK_MonitoringRule_IncidentType;
    IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.MonitoringRule') AND name = N'IX_MonitoringRule_IncidentTypeId')
        DROP INDEX IX_MonitoringRule_IncidentTypeId ON dbo.MonitoringRule;
    IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.MonitoringRule') AND name = N'UX_MonitoringRule_Config_IncidentType')
        DROP INDEX UX_MonitoringRule_Config_IncidentType ON dbo.MonitoringRule;
    IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id = OBJECT_ID(N'dbo.MonitoringRule') AND name = N'CK_MonitoringRule_ExactlyOneOutcome')
        ALTER TABLE dbo.MonitoringRule DROP CONSTRAINT CK_MonitoringRule_ExactlyOneOutcome;
    IF COL_LENGTH(N'dbo.MonitoringRule', N'incident_type_id') IS NOT NULL
        ALTER TABLE dbo.MonitoringRule DROP COLUMN incident_type_id;
    ALTER TABLE dbo.MonitoringRule WITH CHECK ADD CONSTRAINT CK_MonitoringRule_ExactlyOneOutcome
        CHECK (outcome_type = N'OPERATIONAL_EVENT' AND event_type_id IS NOT NULL);

    DELETE FROM dbo.IncidentType
    WHERE code IN (N'LONG_QUEUE', N'EXCESSIVE_WAITING_TIME', N'OVERCROWDING_CONGESTION', N'CHECKOUT_CAPACITY_ISSUE');

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
