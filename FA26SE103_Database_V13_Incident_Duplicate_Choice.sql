-- Approved StaffReport duplicate-choice alignment: two distinct open Incidents may share Zone and IncidentType.
-- The existing IX_Incident_Zone_Type_Closed remains for duplicate-warning lookups.
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRANSACTION;
    IF DB_NAME() <> N'FA26SE103_Dev'
        THROW 51020, 'V13 is guarded for the approved development database; review target before running elsewhere.', 1;
    IF OBJECT_ID(N'dbo.Incident', N'U') IS NULL
        THROW 51021, 'Incident table is missing.', 1;
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.Incident')
                   AND name = N'IX_Incident_Zone_Type_Closed')
        THROW 51022, 'The non-unique duplicate lookup index must exist before removing the unique index.', 1;
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.Incident')
                   AND name = N'UX_Incident_Open_Zone_Type' AND is_unique = 1)
        THROW 51023, 'Expected unique open Incident index is missing; inspect migration state.', 1;
    DROP INDEX UX_Incident_Open_Zone_Type ON dbo.Incident;
    COMMIT TRANSACTION;
    SELECT DB_NAME() AS database_name, N'IX_Incident_Zone_Type_Closed retained; unique open index removed' AS result;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
