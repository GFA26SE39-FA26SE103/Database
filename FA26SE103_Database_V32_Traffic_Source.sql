-- V32, after V29: keep live camera and recorded video measurements apart in TrafficMetricBucket.
-- Rerunnable; no row is removed. Existing rows are LIVE because older Backends saved LIVE only.
-- Apply BEFORE deploying the matching Backend. The default keeps the older Backend working meanwhile.
-- Review/back up the intended database, then run as one batch without an open transaction.
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() IN (N'master', N'model', N'msdb', N'tempdb')
    THROW 53200, 'Select the intended user database before applying V32.', 1;
IF @@TRANCOUNT <> 0
    THROW 53200, 'Run V32 without an existing transaction.', 1;
IF OBJECT_ID(N'dbo.TrafficMetricBucket', N'U') IS NULL
    THROW 53200, 'V32 requires TrafficMetricBucket. Apply V29 first.', 1;

BEGIN TRY
    BEGIN TRANSACTION;
    IF COL_LENGTH(N'dbo.TrafficMetricBucket', N'source_type') IS NULL
    BEGIN
        ALTER TABLE dbo.TrafficMetricBucket ADD source_type nvarchar(20) NOT NULL
            CONSTRAINT DF_TrafficMetricBucket_Source DEFAULT (N'LIVE')
            CONSTRAINT CK_TrafficMetricBucket_Source CHECK (source_type IN (N'LIVE', N'RECORDED'));
        ALTER TABLE dbo.TrafficMetricBucket DROP CONSTRAINT PK_TrafficMetricBucket;
        ALTER TABLE dbo.TrafficMetricBucket ADD CONSTRAINT PK_TrafficMetricBucket
            PRIMARY KEY (zone_id, bucket_utc, camera_id, source_type);
    END;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
