-- ADD-ON ONLY. Run after FA26SE103_Database_Initial_Schema.sql in the same demo database.
-- Sunday 13 Dec 2026, 02:00-06:00 Vietnam time. No reset, no changes to existing shifts.
-- The 10:00-14:00 council assignments must already exist. Safe to rerun; never reopens a checkout.
SET NOCOUNT ON;
SET XACT_ABORT ON;

IF @@TRANCOUNT <> 0 THROW 51300, 'Run this script outside any existing transaction.', 1;

DECLARE @day date = '20261213', @start time(0) = '02:00', @finish time(0) = '06:00',
        @name nvarchar(200) = N'Practice 02:00-06:00', @utcOffsetMinutes int = 420;
DECLARE @week date = DATEADD(day, -6, @day), @store uniqueidentifier, @shift uniqueidentifier;
DECLARE @checkIn datetime2(3) = DATEADD(minute, DATEDIFF(minute, '00:00', @start) - @utcOffsetMinutes,
                                        CAST(@day AS datetime2(3)));
DECLARE @staff table (user_id uniqueidentifier PRIMARY KEY, zone_id uniqueidentifier UNIQUE,
                      supermarket_id uniqueidentifier, assignment_id uniqueidentifier DEFAULT NEWID());

BEGIN TRY
    BEGIN TRANSACTION;

    -- Resolve the store and zones from the council roster, not from duplicate zone names.
    INSERT @staff (user_id, zone_id, supermarket_id)
    SELECT u.user_id, z.zone_id, s.supermarket_id
    FROM (VALUES ('D1-CASHIER-A','D1-CHECKOUT-4'), ('D1-FLOOR-A','GENERAL-MERCHANDISE'),
                 ('D1-CLEANER-A','D1-STORAGE')) demo(staff_code, zone_code)
    JOIN dbo.UserAccount u ON u.code = demo.staff_code AND u.status = 'ACTIVE'
    JOIN dbo.ShiftAssignment a ON a.user_id = u.user_id AND a.work_date = @day AND a.status = 'SCHEDULED'
    JOIN dbo.Shift s ON s.shift_id = a.shift_id AND s.week_start = @week AND s.status = 'ACTIVE'
                    AND s.start_time = '10:00' AND s.end_time = '14:00'
    JOIN dbo.StaffZoneAssignment za ON za.shift_assignment_id = a.shift_assignment_id
                                   AND za.status = 'ACTIVE' AND za.unassigned_at IS NULL
    JOIN dbo.Zone z ON z.zone_id = za.zone_id AND z.code = demo.zone_code AND z.status = 'ACTIVE';
    IF @@ROWCOUNT <> 3 OR (SELECT COUNT(DISTINCT supermarket_id) FROM @staff) <> 1
        THROW 51301, 'Expected all three council assignments in the same store. Check the main demo roster.', 1;
    SELECT TOP (1) @store = supermarket_id FROM @staff;

    SELECT @shift = shift_id FROM dbo.Shift WITH (UPDLOCK, HOLDLOCK)
    WHERE supermarket_id = @store AND week_start = @week AND name = @name;

    IF @shift IS NULL
    BEGIN
        -- Include overnight templates that extend into the practice window.
        IF EXISTS (SELECT 1 FROM dbo.Shift WHERE supermarket_id = @store AND week_start = @week
                   AND status = 'ACTIVE' AND ((start_time < @finish AND end_time > @start)
                     OR (end_time < start_time AND (start_time < @finish OR end_time > @start))))
            THROW 51302, 'Another shift overlaps the practice window.', 1;

        -- The main seed uses four-hour shifts. Reject unexpected durations instead of undercounting.
        IF EXISTS (SELECT 1 FROM @staff r JOIN dbo.ShiftAssignment a WITH (UPDLOCK, HOLDLOCK) ON a.user_id = r.user_id
                   JOIN dbo.Shift s ON s.shift_id = a.shift_id
                   WHERE a.work_date BETWEEN @week AND @day AND a.status <> 'CANCELLED'
                   GROUP BY r.user_id HAVING COUNT(*) >= 12
                       OR SUM(CASE WHEN a.work_date = @day THEN 1 ELSE 0 END) >= 2
                       OR MAX(CASE WHEN DATEDIFF(second, s.start_time, s.end_time) <> 14400 THEN 1 ELSE 0 END) = 1)
            THROW 51303, 'Check the 8-hour daily limit, 48-hour weekly limit and four-hour shift lengths.', 1;

        IF EXISTS (SELECT 1 FROM dbo.StaffUnavailability v JOIN @staff r ON r.user_id = v.user_id
                   WHERE v.start_at < DATEADD(hour, 4, @checkIn) AND v.end_at > @checkIn)
            THROW 51304, 'A demo staff member is unavailable during practice.', 1;

        SET @shift = NEWID();
        INSERT dbo.Shift (shift_id, supermarket_id, name, start_time, end_time, status, week_start)
        VALUES (@shift, @store, @name, @start, @finish, 'ACTIVE', @week);

        INSERT dbo.ShiftAssignment (shift_assignment_id, user_id, shift_id, work_date, status, check_in_at)
        SELECT assignment_id, user_id, @shift, @day, 'SCHEDULED', @checkIn FROM @staff;

        INSERT dbo.StaffZoneAssignment (shift_assignment_id, zone_id, status)
        SELECT assignment_id, zone_id, 'ACTIVE' FROM @staff;
    END;

    IF (SELECT COUNT(DISTINCT a.user_id) FROM dbo.ShiftAssignment a
        JOIN dbo.Shift s ON s.shift_id = a.shift_id
        JOIN dbo.StaffZoneAssignment za ON za.shift_assignment_id = a.shift_assignment_id
        JOIN @staff r ON r.user_id = a.user_id AND r.zone_id = za.zone_id
        WHERE s.shift_id = @shift AND s.status = 'ACTIVE' AND s.start_time = @start AND s.end_time = @finish
          AND a.work_date = @day AND a.status = 'SCHEDULED' AND a.check_in_at = @checkIn
          AND a.check_out_at IS NULL AND za.status = 'ACTIVE' AND za.unassigned_at IS NULL) <> 3
        THROW 51305, 'Practice shift already changed or incomplete. No existing records were overwritten.', 1;

    -- Older demo seeds labeled count-based Congestion as density. Never reinterpret density thresholds.
    UPDATE t
    SET measurement_type = 'PEOPLE_COUNT'
    FROM dbo.OperationalEventType AS t
    WHERE t.code = 'CONGESTION' AND t.measurement_type = 'CROWD_DENSITY'
      AND NOT EXISTS (
          SELECT 1 FROM dbo.MonitoringRule AS r
          WHERE r.event_type_id = t.event_type_id AND r.threshold_unit <> 'PEOPLE'
      );

    COMMIT TRANSACTION;

    SELECT u.full_name, z.name AS zone, a.work_date, s.start_time, s.end_time,
           DATEADD(minute, @utcOffsetMinutes, a.check_in_at) AS check_in_vietnam
    FROM dbo.ShiftAssignment a JOIN @staff r ON r.user_id = a.user_id
    JOIN dbo.Shift s ON s.shift_id = a.shift_id
    JOIN dbo.UserAccount u ON u.user_id = a.user_id
    JOIN dbo.StaffZoneAssignment za ON za.shift_assignment_id = a.shift_assignment_id AND za.status = 'ACTIVE'
    JOIN dbo.Zone z ON z.zone_id = za.zone_id
    WHERE a.work_date = @day AND (a.shift_id = @shift OR s.start_time = '10:00')
    ORDER BY s.start_time, u.full_name;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
