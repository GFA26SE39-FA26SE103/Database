/*
  FA26SE103 Database V8 - Global Notification Settings

  Prerequisite: Database V7 Weekly Work Shifts is already applied.
  Purpose:
    - Seed the four non-secret global FCM policy keys used by the backend.
    - Preserve any valid value already configured by an Administrator.

  This migration changes data only. It does not add or alter schema, store FCM
  credentials, or change the existing task_offer.* business-retry settings.
  It is safe to run again: only missing notification settings are inserted.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;

IF OBJECT_ID(N'dbo.SystemSetting', N'U') IS NULL
    THROW 51500, 'V8 requires dbo.SystemSetting from Database V5/V6.', 1;

IF COL_LENGTH(N'dbo.Shift', N'week_start') IS NULL
   OR NOT EXISTS
   (
       SELECT 1
       FROM sys.indexes
       WHERE object_id = OBJECT_ID(N'dbo.Shift')
         AND name = N'UQ_Shift_Supermarket_Week_Name'
   )
    THROW 51500, 'Apply Database V7 Weekly Work Shifts before V8.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @now datetime2(3) = SYSUTCDATETIME();
    DECLARE @Settings TABLE
    (
        setting_key nvarchar(200) NOT NULL PRIMARY KEY,
        setting_value nvarchar(10) NOT NULL
    );

    INSERT @Settings (setting_key, setting_value)
    VALUES
        (N'notification.push_enabled', N'false'),
        (N'notification.task_offer_push_enabled', N'true'),
        (N'notification.task_update_push_enabled', N'true'),
        (N'notification.shift_swap_push_enabled', N'true');

    IF EXISTS
    (
        SELECT 1
        FROM dbo.SystemSetting existing
        INNER JOIN @Settings expected ON expected.setting_key = existing.setting_key
        WHERE UPPER(existing.value_type) <> N'BOOLEAN'
           OR LOWER(LTRIM(RTRIM(existing.setting_value))) NOT IN (N'true', N'false')
    )
        THROW 51501, 'An existing notification setting is not a valid BOOLEAN. Correct it before applying V8.', 1;

    INSERT dbo.SystemSetting
    (
        setting_key,
        setting_value,
        value_type,
        updated_by_user_id,
        updated_at
    )
    SELECT expected.setting_key,
           expected.setting_value,
           N'BOOLEAN',
           NULL,
           @now
    FROM @Settings expected
    WHERE NOT EXISTS
    (
        SELECT 1
        FROM dbo.SystemSetting existing
        WHERE existing.setting_key = expected.setting_key
    );

    IF (SELECT COUNT(*) FROM dbo.SystemSetting WHERE setting_key IN
        (
            N'notification.push_enabled',
            N'notification.task_offer_push_enabled',
            N'notification.task_update_push_enabled',
            N'notification.shift_swap_push_enabled'
        )) <> 4
        THROW 51502, 'V8 could not establish all required notification settings.', 1;

    COMMIT TRANSACTION;

    SELECT setting_key,
           setting_value,
           value_type,
           updated_by_user_id,
           updated_at
    FROM dbo.SystemSetting
    WHERE setting_key LIKE N'notification.%'
    ORDER BY setting_key;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
