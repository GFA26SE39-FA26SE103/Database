-- V33, after V32: keep the longest checkout wait of each interval in TrafficMetricBucket.
-- Rerunnable; no row is changed. Existing rows stay NULL, which means not measured, never zero.
-- Apply BEFORE deploying the matching Backend. The older Backend keeps working meanwhile.
-- Review/back up the intended database, then run as one batch without an open transaction.
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() IN (N'master', N'model', N'msdb', N'tempdb')
    THROW 53300, 'Select the intended user database before applying V33.', 1;
IF @@TRANCOUNT <> 0
    THROW 53300, 'Run V33 without an existing transaction.', 1;
IF COL_LENGTH(N'dbo.TrafficMetricBucket', N'source_type') IS NULL
    THROW 53300, 'V33 requires TrafficMetricBucket.source_type. Apply V32 first.', 1;

BEGIN TRY
    BEGIN TRANSACTION;
    IF COL_LENGTH(N'dbo.TrafficMetricBucket', N'max_wait_seconds') IS NULL
        ALTER TABLE dbo.TrafficMetricBucket ADD max_wait_seconds int NULL
            CONSTRAINT CK_TrafficMetricBucket_Wait CHECK (max_wait_seconds >= 0);
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
