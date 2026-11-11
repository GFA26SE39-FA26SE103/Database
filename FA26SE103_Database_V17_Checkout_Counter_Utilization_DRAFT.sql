/*
    DRAFT ONLY — Checkout Counter Utilization proposal.
    NOT APPROVED. Do not set @ApplyChanges=1 until the schema/design review is accepted.
    This file has not been executed against any database.

    Proposed schema:
      dbo.CheckoutCounter: one physical checkout counter owned by exactly one Zone.
      dbo.CameraCheckoutCounterROI: a camera-frame ROI associating a Camera to a Counter.

    Proposed V1 source rule: at most one ACTIVE camera ROI per Counter. Other camera
    mappings may be saved INACTIVE for manual source change; no automatic fallback or
    multi-camera aggregation is defined by this migration.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @ApplyChanges bit = 0; -- KEEP 0 for review/preview. No DDL runs by default.
DECLARE @ExpectedDatabase sysname = NULL; -- Required exact target DB name if approved.
DECLARE @BackupVerified bit = 0; -- Set only after a current restorable backup is checked.

IF @ApplyChanges = 0
BEGIN
    SELECT N'DRAFT_PREVIEW_ONLY' AS result,
           N'No schema changes were made. Review the proposed tables and constraints first.' AS detail,
           N'dbo.CheckoutCounter' AS proposed_table_1,
           N'dbo.CameraCheckoutCounterROI' AS proposed_table_2;
    RETURN;
END;

IF @ExpectedDatabase IS NULL OR DB_NAME() <> @ExpectedDatabase
    THROW 51170, 'Approved apply requires an exact matching @ExpectedDatabase.', 1;
IF @BackupVerified <> 1
    THROW 51171, 'Approved apply requires an operator-verified restorable backup.', 1;
IF OBJECT_ID(N'dbo.Zone', N'U') IS NULL OR OBJECT_ID(N'dbo.Camera', N'U') IS NULL
    THROW 51172, 'V0.1 Zone and Camera tables are required.', 1;
IF COL_LENGTH(N'dbo.Zone', N'zone_id') IS NULL OR COL_LENGTH(N'dbo.Zone', N'floor_id') IS NULL
   OR COL_LENGTH(N'dbo.Zone', N'map_polygon') IS NULL
   OR COL_LENGTH(N'dbo.Camera', N'camera_id') IS NULL OR COL_LENGTH(N'dbo.Camera', N'floor_id') IS NULL
    THROW 51173, 'Zone/Camera schema differs from the reviewed baseline; inspect before applying.', 1;
IF OBJECT_ID(N'dbo.CheckoutCounter', N'U') IS NOT NULL
   OR OBJECT_ID(N'dbo.CameraCheckoutCounterROI', N'U') IS NOT NULL
    THROW 51174, 'One or both proposed tables already exist; inspect partial/prior state. No automatic repair is attempted.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    CREATE TABLE dbo.CheckoutCounter
    (
        checkout_counter_id UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT PK_CheckoutCounter PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        zone_id UNIQUEIDENTIFIER NOT NULL,
        code NVARCHAR(50) NOT NULL,
        name NVARCHAR(100) NOT NULL,
        map_polygon NVARCHAR(MAX) NULL,
        status NVARCHAR(20) NOT NULL
            CONSTRAINT DF_CheckoutCounter_Status DEFAULT N'INACTIVE',
        created_at DATETIME2(3) NOT NULL
            CONSTRAINT DF_CheckoutCounter_CreatedAt DEFAULT SYSUTCDATETIME(),
        updated_at DATETIME2(3) NOT NULL
            CONSTRAINT DF_CheckoutCounter_UpdatedAt DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_CheckoutCounter_Zone
            FOREIGN KEY (zone_id) REFERENCES dbo.Zone(zone_id),
        CONSTRAINT UQ_CheckoutCounter_Zone_Code UNIQUE (zone_id, code),
        CONSTRAINT CK_CheckoutCounter_MapPolygon_JSON
            CHECK (map_polygon IS NULL OR ISJSON(map_polygon) = 1),
        CONSTRAINT CK_CheckoutCounter_Status
            CHECK (status IN (N'ACTIVE', N'INACTIVE'))
    );

    CREATE INDEX IX_CheckoutCounter_ZoneId
        ON dbo.CheckoutCounter(zone_id);

    CREATE TABLE dbo.CameraCheckoutCounterROI
    (
        camera_counter_roi_id UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT PK_CameraCheckoutCounterROI PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        camera_id UNIQUEIDENTIFIER NOT NULL,
        checkout_counter_id UNIQUEIDENTIFIER NOT NULL,
        roi_polygon NVARCHAR(MAX) NOT NULL,
        status NVARCHAR(20) NOT NULL
            CONSTRAINT DF_CameraCheckoutCounterROI_Status DEFAULT N'INACTIVE',
        created_at DATETIME2(3) NOT NULL
            CONSTRAINT DF_CameraCheckoutCounterROI_CreatedAt DEFAULT SYSUTCDATETIME(),
        updated_at DATETIME2(3) NOT NULL
            CONSTRAINT DF_CameraCheckoutCounterROI_UpdatedAt DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_CameraCheckoutCounterROI_Camera
            FOREIGN KEY (camera_id) REFERENCES dbo.Camera(camera_id),
        CONSTRAINT FK_CameraCheckoutCounterROI_Counter
            FOREIGN KEY (checkout_counter_id) REFERENCES dbo.CheckoutCounter(checkout_counter_id),
        CONSTRAINT UQ_CameraCheckoutCounterROI_Camera_Counter UNIQUE (camera_id, checkout_counter_id),
        CONSTRAINT CK_CameraCheckoutCounterROI_ROI_JSON
            CHECK (ISJSON(roi_polygon) = 1),
        CONSTRAINT CK_CameraCheckoutCounterROI_Status
            CHECK (status IN (N'ACTIVE', N'INACTIVE'))
    );

    CREATE INDEX IX_CameraCheckoutCounterROI_CounterId
        ON dbo.CameraCheckoutCounterROI(checkout_counter_id);
    CREATE INDEX IX_CameraCheckoutCounterROI_CameraId
        ON dbo.CameraCheckoutCounterROI(camera_id);

    -- V1 fail-closed: a Counter can have only one active measurement ROI at a time.
    -- A secondary camera may be configured but kept INACTIVE until a deliberate
    -- operator/admin source change. This does not implement health-based fallback.
    CREATE UNIQUE INDEX UX_CameraCheckoutCounterROI_ActiveCounter
        ON dbo.CameraCheckoutCounterROI(checkout_counter_id)
        WHERE status = N'ACTIVE';

    COMMIT TRANSACTION;
    SELECT DB_NAME() AS database_name,
           N'APPLIED' AS result,
           OBJECT_ID(N'dbo.CheckoutCounter', N'U') AS checkout_counter_object_id,
           OBJECT_ID(N'dbo.CameraCheckoutCounterROI', N'U') AS camera_counter_roi_object_id;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
