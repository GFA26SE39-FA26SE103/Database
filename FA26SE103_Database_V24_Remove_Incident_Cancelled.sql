-- V24: remove the unused Incident CANCELLED state; Task/Shift/Swap cancellation is unchanged.
-- Select and back up the intended user database before applying. No USE/reset/backfill.
-- Legacy CANCELLED Incidents require a business decision; this script never rewrites them.
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() IN (N'master', N'model', N'msdb', N'tempdb')
    THROW 51000, 'Select the intended user database before applying V24.', 1;
IF @@TRANCOUNT <> 0
    THROW 51000, 'Run V24 without an existing transaction.', 1;
IF OBJECT_ID(N'dbo.Incident', N'U') IS NULL
    THROW 51000, 'Incident is missing; select the intended database.', 1;

BEGIN TRY
    BEGIN TRANSACTION;
    -- Hold the preflight result until the new constraints are installed.
    IF EXISTS (SELECT 1 FROM dbo.Incident WITH (TABLOCKX, HOLDLOCK) WHERE status = N'CANCELLED')
        THROW 51000, 'CANCELLED Incidents exist; review them manually before applying V24.', 1;
    IF EXISTS (SELECT 1 FROM sys.check_constraints
        WHERE parent_object_id = OBJECT_ID(N'dbo.Incident') AND definition LIKE N'%status%'
        AND name NOT IN (N'CK_Incident_Status', N'CK_Incident_Closure', N'CK_Incident_Reason'))
        THROW 51000, 'Unknown Incident status constraint; review it before applying V24.', 1;

    IF OBJECT_ID(N'dbo.CK_Incident_Status', N'C') IS NOT NULL
        ALTER TABLE dbo.Incident DROP CONSTRAINT CK_Incident_Status;
    IF OBJECT_ID(N'dbo.CK_Incident_Closure', N'C') IS NOT NULL
        ALTER TABLE dbo.Incident DROP CONSTRAINT CK_Incident_Closure;
    IF OBJECT_ID(N'dbo.CK_Incident_Reason', N'C') IS NOT NULL
        ALTER TABLE dbo.Incident DROP CONSTRAINT CK_Incident_Reason;

    ALTER TABLE dbo.Incident WITH CHECK ADD CONSTRAINT CK_Incident_Status
        CHECK (status IN (N'DETECTED', N'DISPATCHED', N'IN_HANDLING', N'PENDING_VERIFICATION', N'CLOSED', N'DISMISSED'));
    ALTER TABLE dbo.Incident WITH CHECK ADD CONSTRAINT CK_Incident_Closure
        CHECK ((status IN (N'CLOSED', N'DISMISSED') AND closed_at IS NOT NULL)
            OR (status NOT IN (N'CLOSED', N'DISMISSED') AND closed_at IS NULL));
    ALTER TABLE dbo.Incident WITH CHECK ADD CONSTRAINT CK_Incident_Reason
        CHECK (status <> N'DISMISSED' OR (status_reason IS NOT NULL AND LEN(LTRIM(RTRIM(status_reason))) > 0));
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
-- Rollback: restore the three previous CHECK definitions from the reviewed backup/version.
-- No data repair is needed: V24 never updates or deletes Incident rows.
