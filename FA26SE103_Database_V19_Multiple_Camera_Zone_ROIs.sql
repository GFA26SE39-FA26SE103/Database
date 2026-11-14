-- Allow multiple independent camera-frame ROIs for one Camera/Zone pair.
-- Existing CameraZoneMapping rows and IDs are preserved.
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRANSACTION;
    IF OBJECT_ID(N'dbo.CameraZoneMapping', N'U') IS NULL
        THROW 51019, 'CameraZoneMapping is missing.', 1;
    IF EXISTS (SELECT 1 FROM sys.key_constraints
               WHERE parent_object_id = OBJECT_ID(N'dbo.CameraZoneMapping')
                 AND name = N'UQ_CameraZoneMapping' AND type = N'UQ')
        ALTER TABLE dbo.CameraZoneMapping DROP CONSTRAINT UQ_CameraZoneMapping;
    IF EXISTS (SELECT 1 FROM sys.indexes
               WHERE object_id = OBJECT_ID(N'dbo.CameraZoneMapping')
                 AND is_unique = 1 AND name = N'UQ_CameraZoneMapping')
        THROW 51020, 'Camera/Zone uniqueness still exists; inspect the actual index before continuing.', 1;
    IF NOT EXISTS (SELECT 1 FROM sys.indexes
                   WHERE object_id = OBJECT_ID(N'dbo.CameraZoneMapping')
                     AND name = N'IX_CameraZoneMapping_Camera_Zone')
        CREATE INDEX IX_CameraZoneMapping_Camera_Zone
            ON dbo.CameraZoneMapping(camera_id, zone_id);
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
