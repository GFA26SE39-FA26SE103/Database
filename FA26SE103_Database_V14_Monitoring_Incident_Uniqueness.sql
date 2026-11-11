-- Preserve one open Incident per monitoring rule and Zone after V13 allows distinct Staff-reported Incidents.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRANSACTION;
    IF DB_NAME() <> N'FA26SE103_Dev'
        THROW 51030, 'V14 is guarded for the approved development database; review target before running elsewhere.', 1;
    IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.Incident') AND name=N'UX_Incident_Open_MonitoringRule_Zone_Type')
        THROW 51031, 'Monitoring Incident uniqueness index already exists.', 1;
    IF EXISTS (
        SELECT 1 FROM dbo.Incident
        WHERE closed_at IS NULL AND monitoring_rule_id IS NOT NULL
        GROUP BY monitoring_rule_id, zone_id, incident_type_id HAVING COUNT(*) > 1
    )
        THROW 51032, 'Duplicate open monitoring-rule Incidents require review before adding the index.', 1;
    CREATE UNIQUE INDEX UX_Incident_Open_MonitoringRule_Zone_Type
        ON dbo.Incident(monitoring_rule_id, zone_id, incident_type_id)
        WHERE closed_at IS NULL AND monitoring_rule_id IS NOT NULL;
    COMMIT TRANSACTION;
    SELECT DB_NAME() AS database_name, N'Rule-scoped open Incident uniqueness installed' AS result;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
