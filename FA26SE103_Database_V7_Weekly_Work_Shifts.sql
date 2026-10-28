/*
  FA26SE103 Database V7 - Weekly Work Shifts

  Prerequisite: the V6 cleanup schema is already applied.
  Purpose:
    - Scope each Work Shift to one Monday-Sunday week.
    - Preserve existing assignments by cloning a Shift row for every week in
      which the old global Shift is used, then repointing assignments.
    - Allow the same Work Shift name in different weeks, but not twice in one
      supermarket/week.

  This migration is transactional and deliberately has no destructive rollback
  section. Review and run it against FA26SE103_Dev before deploying matching
  backend code.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;

IF OBJECT_ID(N'dbo.Shift', N'U') IS NULL
    THROW 51000, 'V7 requires dbo.Shift.', 1;

IF OBJECT_ID(N'dbo.ShiftAssignment', N'U') IS NULL
    THROW 51000, 'V7 requires dbo.ShiftAssignment.', 1;

-- SQL Server compiles a batch before executing it. Add the column in its own
-- batch so the transactional data-migration batch below can reference it.
IF COL_LENGTH(N'dbo.Shift', N'week_start') IS NULL
    EXEC(N'ALTER TABLE dbo.Shift ADD week_start date NULL;');
GO

BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.Shift') AND name = N'UQ_Shift_Supermarket_Week_Name')
        THROW 51000, 'V7 weekly Work Shifts are already applied.', 1;

    DECLARE @today date = CONVERT(date, SYSDATETIMEOFFSET() AT TIME ZONE 'SE Asia Standard Time');
    DECLARE @current_week_start date = DATEADD(day, -(DATEDIFF(day, CONVERT(date, '19000101'), @today) % 7), @today);

    CREATE TABLE #ShiftWeekMap
    (
        original_shift_id uniqueidentifier NOT NULL,
        week_start date NOT NULL,
        weekly_shift_id uniqueidentifier NOT NULL,
        keep_original bit NOT NULL,
        CONSTRAINT PK_ShiftWeekMap PRIMARY KEY (original_shift_id, week_start)
    );

    ;WITH UsedWeeks AS
    (
        SELECT DISTINCT
            s.shift_id AS original_shift_id,
            DATEADD(day, -(DATEDIFF(day, CONVERT(date, '19000101'), a.work_date) % 7), a.work_date) AS week_start
        FROM dbo.Shift s
        INNER JOIN dbo.ShiftAssignment a ON a.shift_id = s.shift_id
    ),
    RequiredWeeks AS
    (
        SELECT original_shift_id, week_start FROM UsedWeeks
        UNION ALL
        SELECT s.shift_id, @current_week_start
        FROM dbo.Shift s
        WHERE NOT EXISTS (SELECT 1 FROM UsedWeeks u WHERE u.original_shift_id = s.shift_id)
    ),
    Ranked AS
    (
        SELECT original_shift_id, week_start,
               ROW_NUMBER() OVER (PARTITION BY original_shift_id ORDER BY week_start) AS row_number
        FROM RequiredWeeks
    )
    INSERT #ShiftWeekMap (original_shift_id, week_start, weekly_shift_id, keep_original)
    SELECT original_shift_id,
           week_start,
           CASE WHEN row_number = 1 THEN original_shift_id ELSE NEWID() END,
           CASE WHEN row_number = 1 THEN 1 ELSE 0 END
    FROM Ranked;

    INSERT dbo.Shift
    (
        shift_id, supermarket_id, name, start_time, end_time, status,
        created_at, updated_at, week_start
    )
    SELECT m.weekly_shift_id,
           s.supermarket_id,
           s.name,
           s.start_time,
           s.end_time,
           s.status,
           s.created_at,
           SYSUTCDATETIME(),
           m.week_start
    FROM #ShiftWeekMap m
    INNER JOIN dbo.Shift s ON s.shift_id = m.original_shift_id
    WHERE m.keep_original = 0;

    UPDATE s
       SET s.week_start = m.week_start,
           s.updated_at = SYSUTCDATETIME()
    FROM dbo.Shift s
    INNER JOIN #ShiftWeekMap m
        ON m.original_shift_id = s.shift_id
       AND m.keep_original = 1;

    UPDATE a
       SET a.shift_id = m.weekly_shift_id,
           a.updated_at = SYSUTCDATETIME()
    FROM dbo.ShiftAssignment a
    INNER JOIN #ShiftWeekMap m
        ON m.original_shift_id = a.shift_id
       AND m.week_start = DATEADD(day, -(DATEDIFF(day, CONVERT(date, '19000101'), a.work_date) % 7), a.work_date);

    IF EXISTS (SELECT 1 FROM dbo.Shift WHERE week_start IS NULL)
        THROW 51000, 'V7 could not assign a week to every Work Shift.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM dbo.ShiftAssignment a
        INNER JOIN dbo.Shift s ON s.shift_id = a.shift_id
        WHERE s.week_start <> DATEADD(day, -(DATEDIFF(day, CONVERT(date, '19000101'), a.work_date) % 7), a.work_date)
    )
        THROW 51000, 'V7 found an assignment outside its Work Shift week.', 1;

    ALTER TABLE dbo.Shift ALTER COLUMN week_start date NOT NULL;

    ALTER TABLE dbo.Shift ADD CONSTRAINT CK_Shift_WeekStart_Monday
        CHECK (DATEDIFF(day, CONVERT(date, '19000101'), week_start) % 7 = 0);

    CREATE UNIQUE INDEX UQ_Shift_Supermarket_Week_Name
        ON dbo.Shift(supermarket_id, week_start, name);

    COMMIT TRANSACTION;

    SELECT
        COUNT(*) AS weekly_work_shifts,
        COUNT(DISTINCT week_start) AS represented_weeks
    FROM dbo.Shift;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
