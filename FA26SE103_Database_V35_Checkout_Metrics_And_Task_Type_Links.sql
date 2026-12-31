-- V35, after V33: three changes in one all-or-nothing script. Rerunnable.
--   1. CheckoutMetricBucket: five-minute totals per checkout counter (finished waits, served, left, lost).
--      One row per camera, counter, interval and source. Readers use the camera with more observed seconds, never the sum.
--      staffed_seconds and busy_seconds are reserved for counter utilization and stay NULL until it is built.
--   2. SLAPolicyAction.task_type_id: a real foreign key to TaskType instead of taskTypeCode hidden in the JSON.
--   3. StaffReportTaskType: the confirmed task types of a Staff Report. original_input_json stays as the record of what was sent.
-- A task type code that is not in TaskType is listed and stops the script before anything is changed.
--
-- Run it twice:
--   a) BEFORE deploying the matching Backend, with @NewBackendIsLive = 0. The older Backend keeps working meanwhile.
--   b) AFTER that Backend is live, with @NewBackendIsLive = 1. This picks up anything saved in between and removes
--      taskTypeCode from SLAPolicyAction.action_parameters_json, so it is stored once.
-- Never use 1 while the older Backend is live: it reads the code from the JSON and would stop creating Tasks.
-- condition_json (alert_level / sla_milestone), title and instructions are not changed.
-- Review/back up the intended database, then run as one batch without an open transaction.
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @NewBackendIsLive bit = 0;

IF DB_NAME() IN (N'master', N'model', N'msdb', N'tempdb')
    THROW 53400, 'Select the intended user database before applying V35.', 1;
IF @@TRANCOUNT <> 0
    THROW 53400, 'Run V35 without an existing transaction.', 1;
IF COL_LENGTH(N'dbo.TrafficMetricBucket', N'max_wait_seconds') IS NULL
    THROW 53400, 'V35 requires TrafficMetricBucket.max_wait_seconds. Apply V33 first.', 1;
IF OBJECT_ID(N'dbo.SLAPolicyAction', N'U') IS NULL OR OBJECT_ID(N'dbo.StaffReport', N'U') IS NULL OR OBJECT_ID(N'dbo.TaskType', N'U') IS NULL
    THROW 53400, 'V35 requires SLAPolicyAction, StaffReport and TaskType.', 1;

BEGIN TRY
    BEGIN TRANSACTION;
    -- Check every stored code first.
    DECLARE @Unknown TABLE (source_table nvarchar(30) NOT NULL, record_id uniqueidentifier NOT NULL, task_type_code nvarchar(max) NULL);
    INSERT @Unknown (source_table, record_id, task_type_code)
    SELECT N'SLAPolicyAction', a.action_id, j.[value]
    FROM dbo.SLAPolicyAction a WITH (UPDLOCK, HOLDLOCK)
    CROSS APPLY OPENJSON(a.action_parameters_json) j
    WHERE LOWER(j.[key]) = N'tasktypecode' AND j.[type] <> 0 AND LTRIM(RTRIM(j.[value])) <> N''
        AND NOT EXISTS (SELECT 1 FROM dbo.TaskType t WHERE t.code COLLATE DATABASE_DEFAULT = UPPER(LTRIM(RTRIM(j.[value]))) COLLATE DATABASE_DEFAULT)
    UNION ALL
    SELECT N'StaffReport', r.report_id, j.[value]
    FROM dbo.StaffReport r WITH (UPDLOCK, HOLDLOCK)
    CROSS APPLY OPENJSON(r.original_input_json, '$.confirmedTaskTypeCodes') j
    WHERE NOT EXISTS (SELECT 1 FROM dbo.TaskType t WHERE t.code COLLATE DATABASE_DEFAULT = UPPER(LTRIM(RTRIM(j.[value]))) COLLATE DATABASE_DEFAULT);
    IF EXISTS (SELECT 1 FROM @Unknown)
    BEGIN
        SELECT source_table, record_id, task_type_code AS unknown_task_type_code FROM @Unknown ORDER BY source_table, record_id;
        THROW 53401, 'Some task type codes are not in TaskType (see the result list). Nothing was changed.', 1;
    END;

    -- 1. Checkout totals.
    IF OBJECT_ID(N'dbo.CheckoutMetricBucket', N'U') IS NULL
    BEGIN
        CREATE TABLE dbo.CheckoutMetricBucket (
            -- The Zone comes from the counter. A counter with history can be disabled, not deleted.
            checkout_counter_id uniqueidentifier NOT NULL REFERENCES dbo.CheckoutCounter(checkout_counter_id),
            bucket_utc datetime2(0) NOT NULL,
            camera_id uniqueidentifier NOT NULL REFERENCES dbo.Camera(camera_id),
            source_type nvarchar(20) NOT NULL CONSTRAINT CK_CheckoutMetricBucket_Source CHECK (source_type IN (N'LIVE', N'RECORDED')),
            observed_seconds int NOT NULL,
            -- NULL means not measured, never zero.
            staffed_seconds int NULL,
            busy_seconds int NULL,
            finished_waits int NOT NULL,
            total_wait_seconds int NOT NULL,
            served_count int NOT NULL,
            left_count int NOT NULL,
            lost_count int NOT NULL,
            CONSTRAINT PK_CheckoutMetricBucket PRIMARY KEY(checkout_counter_id,bucket_utc,camera_id,source_type),
            CONSTRAINT CK_CheckoutMetricBucket_Interval CHECK (observed_seconds BETWEEN 1 AND 300
                AND DATEPART(second,bucket_utc)=0 AND DATEPART(minute,bucket_utc)%5=0),
            CONSTRAINT CK_CheckoutMetricBucket_Use CHECK (staffed_seconds BETWEEN 0 AND observed_seconds AND busy_seconds BETWEEN 0 AND staffed_seconds),
            CONSTRAINT CK_CheckoutMetricBucket_Counts CHECK (finished_waits >= 0 AND total_wait_seconds >= 0 AND served_count >= finished_waits
                AND left_count >= 0 AND lost_count >= 0)
        );
        CREATE INDEX IX_CheckoutMetricBucket_Period ON dbo.CheckoutMetricBucket(source_type,bucket_utc);
    END;

    -- 2. SLA policy action to TaskType.
    IF COL_LENGTH(N'dbo.SLAPolicyAction', N'task_type_id') IS NULL
        ALTER TABLE dbo.SLAPolicyAction ADD task_type_id uniqueidentifier NULL
            CONSTRAINT FK_SLAPolicyAction_TaskType FOREIGN KEY REFERENCES dbo.TaskType(task_type_id);
    IF INDEXPROPERTY(OBJECT_ID(N'dbo.SLAPolicyAction'), N'IX_SLAPolicyAction_TaskTypeId', 'IndexID') IS NULL
        EXEC sys.sp_executesql N'CREATE INDEX IX_SLAPolicyAction_TaskTypeId ON dbo.SLAPolicyAction(task_type_id) WHERE task_type_id IS NOT NULL;';
    -- A code still in the JSON was saved by the older Backend, so it wins over the column.
    EXEC sys.sp_executesql N'
        UPDATE a SET task_type_id = t.task_type_id
        FROM dbo.SLAPolicyAction a
        CROSS APPLY OPENJSON(a.action_parameters_json) j
        JOIN dbo.TaskType t ON t.code COLLATE DATABASE_DEFAULT = UPPER(LTRIM(RTRIM(j.[value]))) COLLATE DATABASE_DEFAULT
        WHERE LOWER(j.[key]) = N''tasktypecode'' AND (a.task_type_id IS NULL OR a.task_type_id <> t.task_type_id);';
    IF @NewBackendIsLive = 1
    BEGIN
        UPDATE dbo.SLAPolicyAction
        SET action_parameters_json = JSON_MODIFY(action_parameters_json, '$.taskTypeCode', NULL)
        WHERE EXISTS (SELECT 1 FROM OPENJSON(action_parameters_json) j WHERE j.[key] = N'taskTypeCode');
        IF EXISTS (SELECT 1 FROM dbo.SLAPolicyAction a CROSS APPLY OPENJSON(a.action_parameters_json) j WHERE LOWER(j.[key]) = N'tasktypecode')
            THROW 53402, 'A task type code is still in action_parameters_json under another spelling. Nothing was changed.', 1;
    END;

    -- 3. Staff Report to TaskType.
    IF OBJECT_ID(N'dbo.StaffReportTaskType', N'U') IS NULL
    BEGIN
        CREATE TABLE dbo.StaffReportTaskType (
            report_id uniqueidentifier NOT NULL REFERENCES dbo.StaffReport(report_id),
            task_type_id uniqueidentifier NOT NULL REFERENCES dbo.TaskType(task_type_id),
            CONSTRAINT PK_StaffReportTaskType PRIMARY KEY (report_id, task_type_id)
        );
        CREATE INDEX IX_StaffReportTaskType_Task ON dbo.StaffReportTaskType(task_type_id);
    END;
    INSERT dbo.StaffReportTaskType (report_id, task_type_id)
    SELECT DISTINCT r.report_id, t.task_type_id
    FROM dbo.StaffReport r
    CROSS APPLY OPENJSON(r.original_input_json, '$.confirmedTaskTypeCodes') j
    JOIN dbo.TaskType t ON t.code COLLATE DATABASE_DEFAULT = UPPER(LTRIM(RTRIM(j.[value]))) COLLATE DATABASE_DEFAULT
    WHERE NOT EXISTS (SELECT 1 FROM dbo.StaffReportTaskType x WHERE x.report_id = r.report_id AND x.task_type_id = t.task_type_id);
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
