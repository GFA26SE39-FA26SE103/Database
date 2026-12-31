-- V34, after V33: starting values for the live crowd heatmap on the Operator floor map.
-- No table is created: the values are rows of the existing SystemSetting table and Admin edits them in Global settings.
-- Rerunnable; a value that is already saved is left unchanged.
-- Review/back up the intended database, then run as one batch without an open transaction.
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() IN (N'master', N'model', N'msdb', N'tempdb')
    THROW 53400, 'Select the intended user database before applying V34.', 1;
IF @@TRANCOUNT <> 0
    THROW 53400, 'Run V34 without an existing transaction.', 1;
IF OBJECT_ID(N'dbo.SystemSetting', N'U') IS NULL
    THROW 53400, 'V34 requires the SystemSetting table.', 1;

-- Averaging time in seconds; densities in people per square metre, same steps as the Manager density heatmap.
INSERT dbo.SystemSetting (setting_id, setting_key, setting_value, value_type, updated_by_user_id, updated_at)
SELECT NEWID(), v.setting_key, v.setting_value, v.value_type, NULL, SYSUTCDATETIME()
FROM (VALUES
    (N'crowd_heatmap.window_seconds', N'60', N'INTEGER'),
    (N'crowd_heatmap.medium_density', N'0.25', N'DECIMAL'),
    (N'crowd_heatmap.high_density', N'0.5', N'DECIMAL'),
    (N'crowd_heatmap.very_high_density', N'1', N'DECIMAL')
) AS v(setting_key, setting_value, value_type)
WHERE NOT EXISTS (SELECT 1 FROM dbo.SystemSetting AS s WITH (UPDLOCK, HOLDLOCK) WHERE s.setting_key = v.setting_key);

PRINT N'V34 complete.';
