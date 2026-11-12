-- Additive checkout waiting-time configuration. Run after V17.
-- Existing mappings remain saved; the application blocks queue-source activation
-- until an Admin draws a valid Service ROI.
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRANSACTION;
    IF OBJECT_ID(N'dbo.CameraCheckoutMapping', N'U') IS NULL
        THROW 51018, 'Apply checkout mapping schema V17 before V18.', 1;
    IF COL_LENGTH(N'dbo.CameraCheckoutMapping', N'service_roi') IS NULL
        ALTER TABLE dbo.CameraCheckoutMapping ADD service_roi NVARCHAR(MAX) NULL;
    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_CameraCheckoutMapping_ServiceROI_JSON'
                   AND parent_object_id = OBJECT_ID(N'dbo.CameraCheckoutMapping'))
        -- Compile after ALTER TABLE adds the column in this same batch.
        EXEC(N'ALTER TABLE dbo.CameraCheckoutMapping ADD CONSTRAINT CK_CameraCheckoutMapping_ServiceROI_JSON
            CHECK (service_roi IS NULL OR (ISJSON(service_roi) = 1 AND LEN(LTRIM(RTRIM(service_roi))) > 2))');
    COMMIT TRANSACTION;
    SELECT DB_NAME() AS database_name, COL_LENGTH(N'dbo.CameraCheckoutMapping', N'service_roi') AS service_roi_column_bytes;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
