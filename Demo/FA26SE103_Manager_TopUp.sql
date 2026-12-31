-- Manager demo top-up. The Initial Schema demo already contains this script (keep both copies equal).
-- Run this file alone only to fill later days without a reset.
-- Adds rows only; the one update fills check-in/out on past seeded shifts that have none.
-- 1. Repeats the latest seeded week for every missing day up to yesterday (Vietnam time).
-- 2. Adds finished Tasks with SLA times for the seeded events and incidents.
-- Rerunnable: days and records already filled are skipped. All rows are synthetic demo data.
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRY
BEGIN TRANSACTION;

DECLARE @cam uniqueidentifier = (SELECT camera_id FROM dbo.Camera WHERE code = 'DEMO-HISTORY');
DECLARE @reporter uniqueidentifier = (SELECT user_id FROM dbo.UserAccount WHERE code = 'D1-CLEANER-A');
DECLARE @operator uniqueidentifier = (SELECT user_id FROM dbo.UserAccount WHERE code = 'D1-OPERATOR-A');
IF @cam IS NULL OR @reporter IS NULL OR @operator IS NULL
    THROW 51400, 'Manager demo data not found. Run the Initial Schema demo first.', 1;

DECLARE @today date = CONVERT(date, DATEADD(hour, 7, SYSUTCDATETIME()));
DECLARE @last date = (SELECT MAX(CONVERT(date, DATEADD(hour, 7, bucket_utc))) FROM dbo.TrafficMetricBucket WHERE camera_id = @cam);
IF @last IS NULL THROW 51401, 'Seeded traffic not found.', 1;

-- Each missing day repeats the same weekday. A completed staffing trial day is replaced by the week before it.
DECLARE @days table (day date PRIMARY KEY, shift_days int NOT NULL);
INSERT @days
SELECT d.day, DATEDIFF(day, s.source_day, d.day)
FROM (SELECT TOP (366) DATEADD(day, ROW_NUMBER() OVER (ORDER BY (SELECT NULL)), @last) AS day FROM sys.all_objects) d
CROSS APPLY (VALUES (DATEADD(day, -7 * ((DATEDIFF(day, @last, d.day) + 6) / 7), d.day))) w(week_day)
CROSS APPLY (VALUES (CASE WHEN EXISTS (SELECT 1 FROM dbo.StaffingRequirement r WHERE r.work_date = w.week_day AND r.status = 'APPROVED')
                          THEN DATEADD(day, -7, w.week_day) ELSE w.week_day END)) s(source_day)
WHERE d.day < @today;

INSERT dbo.OperationalEvent (camera_id, zone_id, metric_value, detected_at, metadata_json, status, created_at,
    event_type_id, priority, last_observed_at, cleared_at, updated_at)
SELECT e.camera_id, e.zone_id, e.metric_value, DATEADD(day, d.shift_days, e.detected_at), e.metadata_json, e.status,
    DATEADD(day, d.shift_days, e.created_at), e.event_type_id, e.priority, DATEADD(day, d.shift_days, e.last_observed_at),
    DATEADD(day, d.shift_days, e.cleared_at), DATEADD(day, d.shift_days, e.updated_at)
FROM @days d JOIN dbo.OperationalEvent e
    ON CONVERT(date, DATEADD(hour, 7, e.detected_at)) = DATEADD(day, -d.shift_days, d.day)
WHERE e.camera_id = @cam AND e.status = 'CLEARED';
DECLARE @events int = @@ROWCOUNT;

-- Rows seeded before V33 have no wait yet. Same synthetic formula as the Initial Schema demo.
UPDATE dbo.TrafficMetricBucket SET max_wait_seconds = queue_seconds * 65 / observed_seconds + DATEPART(minute, bucket_utc) / 5 % 4 * 5
WHERE camera_id = @cam AND queue_seconds IS NOT NULL AND max_wait_seconds IS NULL;

INSERT dbo.TrafficMetricBucket (zone_id, bucket_utc, camera_id, configuration_key, observed_seconds, people_seconds, queue_seconds, max_wait_seconds, source_type)
SELECT b.zone_id, DATEADD(day, d.shift_days, b.bucket_utc), b.camera_id, b.configuration_key, b.observed_seconds,
    b.people_seconds, b.queue_seconds, b.max_wait_seconds, b.source_type
FROM @days d JOIN dbo.TrafficMetricBucket b
    ON CONVERT(date, DATEADD(hour, 7, b.bucket_utc)) = DATEADD(day, -d.shift_days, d.day)
WHERE b.camera_id = @cam;
DECLARE @buckets int = @@ROWCOUNT;

-- Incidents handled by the application always have an SLA snapshot; seeded ones do not.
DECLARE @reports table (new_id uniqueidentifier PRIMARY KEY, old_id uniqueidentifier NOT NULL, shift_days int NOT NULL);
INSERT @reports
SELECT NEWID(), i.staff_report_id, d.shift_days
FROM @days d JOIN dbo.Incident i ON CONVERT(date, DATEADD(hour, 7, i.created_at)) = DATEADD(day, -d.shift_days, d.day)
WHERE i.reported_by_user_id = @reporter AND i.source_type = 'STAFF_REPORT' AND i.sla_snapshot_json IS NULL
    AND i.status IN ('CLOSED', 'DISMISSED');
INSERT dbo.StaffReport (report_id, reported_by_user_id, zone_id, title, status, confirmed_at, classified_at,
    created_at, updated_at, location_description, incident_type_id, report_category)
SELECT n.new_id, r.reported_by_user_id, r.zone_id, r.title, r.status, DATEADD(day, n.shift_days, r.confirmed_at),
    DATEADD(day, n.shift_days, r.classified_at), DATEADD(day, n.shift_days, r.created_at),
    DATEADD(day, n.shift_days, r.updated_at), r.location_description, r.incident_type_id, r.report_category
FROM @reports n JOIN dbo.StaffReport r ON r.report_id = n.old_id;
INSERT dbo.Incident (incident_id, incident_type_id, zone_id, reported_by_user_id, source_type, title, status, status_reason,
    closed_at, created_at, updated_at, staff_report_id)
SELECT NEWID(), i.incident_type_id, i.zone_id, i.reported_by_user_id, i.source_type, i.title, i.status, i.status_reason,
    DATEADD(day, n.shift_days, i.closed_at), DATEADD(day, n.shift_days, i.created_at), DATEADD(day, n.shift_days, i.updated_at), n.new_id
FROM @reports n JOIN dbo.Incident i ON i.staff_report_id = n.old_id;
DECLARE @incidents int = @@ROWCOUNT;

UPDATE a SET check_in_at = t.starts, check_out_at = t.ends, updated_at = t.ends
FROM dbo.ShiftAssignment a JOIN dbo.[Shift] s ON s.shift_id = a.shift_id JOIN @days d ON d.day = a.work_date
CROSS APPLY (VALUES (DATEADD(minute, DATEDIFF(minute, '00:00', s.start_time) - 420, CAST(a.work_date AS datetime2(3))),
                     DATEADD(minute, DATEDIFF(minute, '00:00', s.end_time) - 420, CAST(a.work_date AS datetime2(3))))) t(starts, ends)
WHERE a.status = 'SCHEDULED' AND a.check_in_at IS NULL AND a.check_out_at IS NULL;
DECLARE @checkins int = @@ROWCOUNT;

-- One Task per live event or incident, handled by a checked-in person with the required specialty.
-- About one response in six is late. An event that ends before anyone accepts leaves a cancelled Task.
DECLARE @tasks table (task_id uniqueidentifier PRIMARY KEY DEFAULT NEWID(), event_id uniqueidentifier, incident_id uniqueidentifier,
    zone_id uniqueidentifier, type_id uniqueidentifier, policy_id uniqueidentifier, title nvarchar(200), staff_id uniqueidentifier,
    created datetime2(3), accepted datetime2(3), submitted datetime2(3), verified datetime2(3), cancelled datetime2(3), roll int);
INSERT @tasks (event_id, incident_id, zone_id, type_id, policy_id, title, staff_id, created, accepted, submitted, verified, cancelled, roll)
SELECT x.event_id, x.incident_id, x.zone_id, tt.task_type_id, p.policy_id, LEFT(x.title, 200), who.user_id, x.at_utc,
    IIF(c.is_cancelled = 1, NULL, DATEADD(second, a.sec, x.at_utc)),
    IIF(c.is_cancelled = 1, NULL, DATEADD(second, v.sec - 60, x.at_utc)),
    IIF(c.is_cancelled = 1, NULL, DATEADD(second, v.sec, x.at_utc)),
    IIF(c.is_cancelled = 1, x.end_utc, NULL), h.roll
FROM (
    SELECT e.event_id, CAST(NULL AS uniqueidentifier) AS incident_id, e.zone_id, e.detected_at AS at_utc, e.cleared_at AS end_utc,
        CONCAT(et.name, NCHAR(32), NCHAR(8212), NCHAR(32), z.name) AS title, 0 AS dismissed, e.event_type_id, CAST(NULL AS uniqueidentifier) AS incident_type_id
    FROM dbo.OperationalEvent e JOIN dbo.OperationalEventType et ON et.event_type_id = e.event_type_id JOIN dbo.Zone z ON z.zone_id = e.zone_id
    WHERE e.camera_id = @cam AND e.status = 'CLEARED' AND JSON_VALUE(e.metadata_json, '$.videoSourceType') = 'LIVE'
        AND NOT EXISTS (SELECT 1 FROM dbo.Task t WHERE t.event_id = e.event_id)
    UNION ALL
    SELECT NULL, i.incident_id, i.zone_id, i.created_at, i.closed_at, i.title, IIF(i.status = 'DISMISSED', 1, 0), NULL, i.incident_type_id
    FROM dbo.Incident i
    WHERE i.reported_by_user_id = @reporter AND i.source_type = 'STAFF_REPORT' AND i.sla_snapshot_json IS NULL
        AND i.status IN ('CLOSED', 'DISMISSED') AND NOT EXISTS (SELECT 1 FROM dbo.Task t WHERE t.incident_id = i.incident_id)
) x
JOIN dbo.SLAPolicy p ON p.is_enabled = 1 AND ((p.problem_domain = 'OPERATIONAL_EVENT' AND p.event_type_id = x.event_type_id)
    OR (p.problem_domain = 'INCIDENT' AND p.incident_type_id = x.incident_type_id))
CROSS APPLY (SELECT TOP (1) t.task_type_id, t.required_specialty_id FROM dbo.TaskType t
    WHERE t.task_type_id IN (SELECT task_type_id FROM dbo.OperationalEventTypeTaskType WHERE event_type_id = x.event_type_id
        UNION ALL SELECT task_type_id FROM dbo.IncidentTypeTaskType WHERE incident_type_id = x.incident_type_id) ORDER BY t.code) tt
CROSS APPLY (VALUES (CONVERT(int, ABS(CONVERT(bigint, CHECKSUM(x.zone_id, x.at_utc, x.title))) % 100))) h(roll)
CROSS APPLY (VALUES (CONVERT(int, p.response_target_sec * IIF(h.roll < 84, 0.25 + h.roll * 0.007, 1.05 + (h.roll - 84) * 0.02)))) a(sec)
CROSS APPLY (VALUES (CASE WHEN x.incident_id IS NOT NULL THEN IIF(a.sec + 240 > 660 + h.roll * 4, a.sec + 240, 660 + h.roll * 4)
    ELSE CONVERT(int, a.sec + 180 + (p.resolution_target_sec - a.sec) * IIF(h.roll % 11 = 0, 0.95, 0.15 + (h.roll % 7) * 0.07)) END)) v(sec)
CROSS APPLY (VALUES (IIF(x.dismissed = 1 OR (x.event_id IS NOT NULL AND DATEADD(second, a.sec, x.at_utc) >= x.end_utc), 1, 0))) c(is_cancelled)
CROSS APPLY (SELECT TOP (1) u.user_id FROM dbo.ShiftAssignment sa JOIN dbo.UserAccount u ON u.user_id = sa.user_id
    LEFT JOIN dbo.StaffZoneAssignment za ON za.shift_assignment_id = sa.shift_assignment_id AND za.zone_id = x.zone_id AND za.unassigned_at IS NULL
    WHERE sa.status = 'SCHEDULED' AND u.specialty_id = tt.required_specialty_id AND sa.check_in_at <= x.at_utc AND sa.check_out_at > x.at_utc
    ORDER BY IIF(za.zone_id IS NULL, 1, 0), CHECKSUM(u.user_id, x.at_utc)) who;

INSERT dbo.Task (task_id, incident_id, event_id, zone_id, title, priority, status, current_assignee_user_id, assigned_at, accepted_at,
    started_at, submitted_at, verified_by_user_id, verified_at, created_at, updated_at, origin_type, rejection_count, task_type_id,
    sla_policy_id, sla_snapshot_json, response_deadline_at, resolution_deadline_at, verification_mode, is_mandatory)
SELECT t.task_id, t.incident_id, t.event_id, t.zone_id, t.title, p.priority_code, IIF(t.verified IS NULL, 'CANCELLED', 'VERIFIED'),
    IIF(t.verified IS NULL, NULL, t.staff_id), t.accepted, t.accepted, t.accepted, t.submitted,
    IIF(t.verified IS NULL, NULL, @operator), t.verified, t.created, COALESCE(t.verified, t.cancelled),
    IIF(t.event_id IS NULL, 'INCIDENT', 'OPERATIONAL_EVENT'), 0, t.type_id, p.policy_id,
    (SELECT p.policy_id AS policyId, p.version AS policyVersion, p.event_type_id AS eventTypeId, p.incident_type_id AS incidentTypeId,
        p.priority_code AS priorityCode, p.response_target_sec AS responseTargetSec, p.resolution_target_sec AS resolutionTargetSec,
        p.offer_timeout_sec AS offerTimeoutSec, p.warning_percent AS warningPercent, CONCAT(CONVERT(varchar(23), t.created, 126), 'Z') AS appliedAt,
        CONCAT(CONVERT(varchar(23), DATEADD(second, p.response_target_sec, t.created), 126), 'Z') AS responseDeadlineAt,
        CONCAT(CONVERT(varchar(23), DATEADD(second, p.resolution_target_sec, t.created), 126), 'Z') AS resolutionDeadlineAt
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
    DATEADD(second, p.response_target_sec, t.created), DATEADD(second, p.resolution_target_sec, t.created), 'MANUAL', 1
FROM @tasks t JOIN dbo.SLAPolicy p ON p.policy_id = t.policy_id;
DECLARE @taskCount int = @@ROWCOUNT;

INSERT dbo.TaskAssignmentHistory (task_assignment_id, task_id, staff_user_id, assignment_type, status, assigned_at, responded_at)
SELECT NEWID(), task_id, staff_id, 'OFFER', 'ACCEPTED', created, accepted FROM @tasks WHERE accepted IS NOT NULL;

COMMIT TRANSACTION;
SELECT DB_NAME() AS [database], (SELECT COUNT(*) FROM @days) AS days_added, @events AS events_added, @buckets AS traffic_added,
    @incidents AS incidents_added, @checkins AS shifts_checked_in, @taskCount AS tasks_added;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
