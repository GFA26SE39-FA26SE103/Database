-- Keep the measured zone area for Crowd Density.
-- Environments that still have this column retain all existing values.
SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF OBJECT_ID(N'dbo.Zone', N'U') IS NULL
        THROW 51021, 'Zone is missing.', 1;

    IF COL_LENGTH(N'dbo.Zone', N'area_m2') IS NULL
        ALTER TABLE dbo.Zone ADD area_m2 decimal(12, 2) NULL;

    IF NOT EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID(N'dbo.Zone')
          AND name = N'area_m2'
          AND system_type_id = TYPE_ID(N'decimal')
          AND precision = 12 AND scale = 2 AND is_nullable = 1
    )
        THROW 51022, 'Zone.area_m2 must be nullable decimal(12,2). Inspect the existing column.', 1;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
