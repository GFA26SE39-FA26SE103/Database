-- Allows multiple enabled cameras to observe one checkout counter.
-- Existing mappings remain; incomplete Service ROIs must be drawn before monitoring activation.
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRANSACTION;
    IF OBJECT_ID(N'dbo.CameraCheckoutMapping', N'U') IS NULL
        THROW 51270, 'CameraCheckoutMapping table is required.', 1;
    IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.CameraCheckoutMapping')
        AND name = N'UX_CameraCheckoutMapping_EnabledQueueSource')
        DROP INDEX UX_CameraCheckoutMapping_EnabledQueueSource ON dbo.CameraCheckoutMapping;
    -- Every mapping is now eligible to provide queue measurements; readiness still requires all three ROIs.
    UPDATE dbo.CameraCheckoutMapping SET is_queue_source = 1 WHERE is_queue_source = 0;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
