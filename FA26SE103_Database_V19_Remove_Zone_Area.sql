SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF COL_LENGTH(N'dbo.Zone', N'area_m2') IS NOT NULL
        ALTER TABLE dbo.Zone DROP COLUMN area_m2;

    IF OBJECT_ID(N'dbo.OperationalEventType', N'U') IS NOT NULL
       AND COL_LENGTH(N'dbo.OperationalEventType', N'measurement_type') IS NOT NULL
    BEGIN
        UPDATE dbo.OperationalEventType
        SET measurement_type = N'PEOPLE_COUNT',
            updated_at = SYSUTCDATETIME()
        WHERE code = N'CONGESTION'
          AND measurement_type <> N'PEOPLE_COUNT';
    END

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
