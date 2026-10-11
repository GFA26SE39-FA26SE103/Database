/* ============================================================================
   FA26SE103 Database V2 - ERD v4 additive upgrade (Microsoft SQL Server)

   Before running:
   1. Stop backend/AI writers.
   2. Keep Backup10102026.sql available.
   3. Run this entire file in SSMS against FA26SE103_Dev.

   This script keeps legacy compatibility columns. It does not delete existing
   rows and it does not enable adjacent-Zone dispatch behavior.
   ============================================================================ */

USE [FA26SE103_Dev];
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'dbo.OperationalEventType', N'U') IS NOT NULL
    THROW 51001, 'ERD v4 migration already appears to be applied.', 1;
GO

/* ----------------------------------------------------------------------
   Existing catalog/setup additions
   ---------------------------------------------------------------------- */

ALTER TABLE dbo.UserAccount ADD
    phone nvarchar(30) NULL,
    code nvarchar(50) NULL;
GO

UPDATE dbo.UserAccount
SET code = N'USR-' + LEFT(REPLACE(CONVERT(nvarchar(36), user_id), N'-', N''), 16)
WHERE code IS NULL;

ALTER TABLE dbo.UserAccount ALTER COLUMN code nvarchar(50) NOT NULL;
ALTER TABLE dbo.UserAccount
    ADD CONSTRAINT UQ_UserAccount_Code UNIQUE (code);

ALTER TABLE dbo.Camera ADD
    last_maintenance_at datetime2(3) NULL,
    last_maintenance_note nvarchar(1000) NULL;

/* ----------------------------------------------------------------------
   Operational event catalog and legacy AI-type mapping
   ---------------------------------------------------------------------- */

CREATE TABLE dbo.OperationalEventType
(
    event_type_id uniqueidentifier NOT NULL
        CONSTRAINT PK_OperationalEventType PRIMARY KEY
        CONSTRAINT DF_OperationalEventType_Id DEFAULT NEWSEQUENTIALID(),
    code nvarchar(100) NOT NULL,
    name nvarchar(200) NOT NULL,
    description nvarchar(1000) NULL,
    measurement_type nvarchar(100) NOT NULL,
    status nvarchar(40) NOT NULL,
    created_at datetime2(3) NOT NULL
        CONSTRAINT DF_OperationalEventType_CreatedAt DEFAULT SYSUTCDATETIME(),
    updated_at datetime2(3) NOT NULL
        CONSTRAINT DF_OperationalEventType_UpdatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT UQ_OperationalEventType_Code UNIQUE (code),
    CONSTRAINT CK_OperationalEventType_Code CHECK (LEN(LTRIM(RTRIM(code))) > 0),
    CONSTRAINT CK_OperationalEventType_Measurement CHECK (LEN(LTRIM(RTRIM(measurement_type))) > 0),
    CONSTRAINT CK_OperationalEventType_Status CHECK (status IN (N'ACTIVE', N'INACTIVE'))
);

INSERT dbo.OperationalEventType
    (event_type_id, code, name, description, measurement_type, status, created_at, updated_at)
SELECT
    NEWID(),
    mapping.target_code,
    source_type.name,
    source_type.description,
    source_type.measurement_type,
    source_type.status,
    source_type.created_at,
    source_type.updated_at
FROM dbo.IncidentType AS source_type
JOIN
(
    VALUES
        (N'LONG_QUEUE', N'LONG_QUEUE'),
        (N'EXCESSIVE_WAITING_TIME', N'EXCESSIVE_WAIT'),
        (N'OVERCROWDING_CONGESTION', N'CONGESTION'),
        (N'CHECKOUT_CAPACITY_ISSUE', N'CHECKOUT_CAPACITY')
) AS mapping(source_code, target_code)
    ON mapping.source_code = source_type.code
WHERE source_type.source_type = N'AI_DETECTED';

IF (SELECT COUNT_BIG(*) FROM dbo.OperationalEventType) <> 4
    THROW 51005, 'Expected four AI OperationalEventType mappings.', 1;

ALTER TABLE dbo.MonitoringRule ADD event_type_id uniqueidentifier NULL;
GO

UPDATE rule_row
SET event_type_id = event_type.event_type_id
FROM dbo.MonitoringRule AS rule_row
JOIN dbo.IncidentType AS incident_type
    ON incident_type.incident_type_id = rule_row.incident_type_id
JOIN
(
    VALUES
        (N'LONG_QUEUE', N'LONG_QUEUE'),
        (N'EXCESSIVE_WAITING_TIME', N'EXCESSIVE_WAIT'),
        (N'OVERCROWDING_CONGESTION', N'CONGESTION'),
        (N'CHECKOUT_CAPACITY_ISSUE', N'CHECKOUT_CAPACITY')
) AS mapping(source_code, target_code)
    ON mapping.source_code = incident_type.code
JOIN dbo.OperationalEventType AS event_type
    ON event_type.code = mapping.target_code;

IF EXISTS (SELECT 1 FROM dbo.MonitoringRule WHERE event_type_id IS NULL)
    THROW 51006, 'At least one MonitoringRule could not be mapped to OperationalEventType.', 1;

ALTER TABLE dbo.MonitoringRule ALTER COLUMN event_type_id uniqueidentifier NOT NULL;
ALTER TABLE dbo.MonitoringRule WITH CHECK
    ADD CONSTRAINT FK_MonitoringRule_OperationalEventType
        FOREIGN KEY (event_type_id) REFERENCES dbo.OperationalEventType(event_type_id);
CREATE UNIQUE INDEX UQ_MonitoringRule_Config_EventType
    ON dbo.MonitoringRule(config_id, event_type_id);
CREATE INDEX IX_MonitoringRule_EventTypeId
    ON dbo.MonitoringRule(event_type_id);

/* Existing observations become closed imported episodes. No row is deleted. */
ALTER TABLE dbo.OperationalEvent ADD
    event_type_id uniqueidentifier NULL,
    priority nvarchar(40) NULL,
    last_observed_at datetime2(3) NULL,
    cleared_at datetime2(3) NULL,
    updated_at datetime2(3) NULL;
GO

UPDATE event_row
SET event_type_id = COALESCE(rule_row.event_type_id, fallback_type.event_type_id),
    priority = COALESCE(incident.severity,
        CASE
            WHEN rule_row.rule_id IS NOT NULL AND event_row.metric_value >= rule_row.critical_threshold THEN N'CRITICAL'
            WHEN rule_row.rule_id IS NOT NULL AND event_row.metric_value >= rule_row.warning_threshold THEN N'WARNING'
            ELSE N'INFO'
        END),
    last_observed_at = event_row.detected_at,
    cleared_at = event_row.detected_at,
    updated_at = event_row.created_at
FROM dbo.OperationalEvent AS event_row
LEFT JOIN dbo.MonitoringRule AS rule_row ON rule_row.rule_id = event_row.rule_id
LEFT JOIN dbo.Incident AS incident ON incident.incident_id = event_row.incident_id
LEFT JOIN dbo.OperationalEventType AS fallback_type
    ON fallback_type.code = CASE event_row.event_type
        WHEN N'LONG_QUEUE' THEN N'LONG_QUEUE'
        WHEN N'EXCESSIVE_WAIT' THEN N'EXCESSIVE_WAIT'
        WHEN N'EXCESSIVE_WAITING_TIME' THEN N'EXCESSIVE_WAIT'
        WHEN N'CONGESTION' THEN N'CONGESTION'
        WHEN N'OVERCROWDING_CONGESTION' THEN N'CONGESTION'
        WHEN N'PEOPLE_COUNT' THEN N'CONGESTION'
        WHEN N'CHECKOUT_CAPACITY' THEN N'CHECKOUT_CAPACITY'
        WHEN N'CHECKOUT_CAPACITY_ISSUE' THEN N'CHECKOUT_CAPACITY'
    END;

IF EXISTS (SELECT 1 FROM dbo.OperationalEvent WHERE event_type_id IS NULL)
    THROW 51007, 'At least one OperationalEvent could not be mapped to OperationalEventType.', 1;

ALTER TABLE dbo.OperationalEvent ALTER COLUMN event_type_id uniqueidentifier NOT NULL;
ALTER TABLE dbo.OperationalEvent ALTER COLUMN priority nvarchar(40) NOT NULL;
ALTER TABLE dbo.OperationalEvent ALTER COLUMN last_observed_at datetime2(3) NOT NULL;
ALTER TABLE dbo.OperationalEvent ALTER COLUMN updated_at datetime2(3) NOT NULL;
ALTER TABLE dbo.OperationalEvent DROP CONSTRAINT CK_OperationalEvent_Status;
ALTER TABLE dbo.OperationalEvent
    ADD CONSTRAINT CK_OperationalEvent_Status_V4
        CHECK (LEN(LTRIM(RTRIM(status))) > 0);
ALTER TABLE dbo.OperationalEvent WITH CHECK
    ADD CONSTRAINT FK_OperationalEvent_OperationalEventType
        FOREIGN KEY (event_type_id) REFERENCES dbo.OperationalEventType(event_type_id);
ALTER TABLE dbo.OperationalEvent
    ADD CONSTRAINT CK_OperationalEvent_Priority
        CHECK (priority IN (N'INFO', N'WARNING', N'CRITICAL'));
CREATE INDEX IX_OperationalEvent_EventType_Time
    ON dbo.OperationalEvent(event_type_id, detected_at DESC);
CREATE UNIQUE INDEX UX_OperationalEvent_Active_Camera_Zone_EventType
    ON dbo.OperationalEvent(camera_id, zone_id, event_type_id)
    WHERE cleared_at IS NULL;

/* ----------------------------------------------------------------------
   Shift, coverage and availability
   ---------------------------------------------------------------------- */

CREATE TABLE dbo.Shift
(
    shift_id uniqueidentifier NOT NULL CONSTRAINT PK_Shift PRIMARY KEY
        CONSTRAINT DF_Shift_Id DEFAULT NEWSEQUENTIALID(),
    supermarket_id uniqueidentifier NOT NULL,
    name nvarchar(200) NOT NULL,
    start_time time(0) NOT NULL,
    end_time time(0) NOT NULL,
    status nvarchar(40) NOT NULL,
    created_at datetime2(3) NOT NULL CONSTRAINT DF_Shift_CreatedAt DEFAULT SYSUTCDATETIME(),
    updated_at datetime2(3) NOT NULL CONSTRAINT DF_Shift_UpdatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_Shift_Supermarket FOREIGN KEY (supermarket_id) REFERENCES dbo.Supermarket(supermarket_id),
    CONSTRAINT CK_Shift_Time CHECK (start_time <> end_time),
    CONSTRAINT CK_Shift_Status CHECK (LEN(LTRIM(RTRIM(status))) > 0)
);

CREATE TABLE dbo.ShiftAssignment
(
    shift_assignment_id uniqueidentifier NOT NULL CONSTRAINT PK_ShiftAssignment PRIMARY KEY
        CONSTRAINT DF_ShiftAssignment_Id DEFAULT NEWSEQUENTIALID(),
    user_id uniqueidentifier NOT NULL,
    shift_id uniqueidentifier NOT NULL,
    work_date date NOT NULL,
    check_in_at datetime2(3) NULL,
    check_out_at datetime2(3) NULL,
    status nvarchar(40) NOT NULL,
    created_at datetime2(3) NOT NULL CONSTRAINT DF_ShiftAssignment_CreatedAt DEFAULT SYSUTCDATETIME(),
    updated_at datetime2(3) NOT NULL CONSTRAINT DF_ShiftAssignment_UpdatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_ShiftAssignment_User FOREIGN KEY (user_id) REFERENCES dbo.UserAccount(user_id),
    CONSTRAINT FK_ShiftAssignment_Shift FOREIGN KEY (shift_id) REFERENCES dbo.Shift(shift_id),
    CONSTRAINT UQ_ShiftAssignment_User_Shift_Date UNIQUE (user_id, shift_id, work_date),
    CONSTRAINT CK_ShiftAssignment_CheckTimes CHECK
        (check_out_at IS NULL OR (check_in_at IS NOT NULL AND check_out_at >= check_in_at))
);

CREATE TABLE dbo.StaffZoneAssignment
(
    staff_zone_assignment_id uniqueidentifier NOT NULL CONSTRAINT PK_StaffZoneAssignment PRIMARY KEY
        CONSTRAINT DF_StaffZoneAssignment_Id DEFAULT NEWSEQUENTIALID(),
    shift_assignment_id uniqueidentifier NOT NULL,
    zone_id uniqueidentifier NOT NULL,
    status nvarchar(40) NOT NULL,
    assigned_at datetime2(3) NOT NULL CONSTRAINT DF_StaffZoneAssignment_AssignedAt DEFAULT SYSUTCDATETIME(),
    unassigned_at datetime2(3) NULL,
    CONSTRAINT FK_StaffZoneAssignment_ShiftAssignment FOREIGN KEY (shift_assignment_id)
        REFERENCES dbo.ShiftAssignment(shift_assignment_id),
    CONSTRAINT FK_StaffZoneAssignment_Zone FOREIGN KEY (zone_id) REFERENCES dbo.Zone(zone_id),
    CONSTRAINT CK_StaffZoneAssignment_Times CHECK
        (unassigned_at IS NULL OR unassigned_at >= assigned_at)
);
CREATE UNIQUE INDEX UX_StaffZoneAssignment_Active
    ON dbo.StaffZoneAssignment(shift_assignment_id, zone_id)
    WHERE unassigned_at IS NULL;

CREATE TABLE dbo.ZoneShiftRequirement
(
    requirement_id uniqueidentifier NOT NULL CONSTRAINT PK_ZoneShiftRequirement PRIMARY KEY
        CONSTRAINT DF_ZoneShiftRequirement_Id DEFAULT NEWSEQUENTIALID(),
    zone_id uniqueidentifier NOT NULL,
    shift_id uniqueidentifier NOT NULL,
    min_staff int NOT NULL,
    created_at datetime2(3) NOT NULL CONSTRAINT DF_ZoneShiftRequirement_CreatedAt DEFAULT SYSUTCDATETIME(),
    updated_at datetime2(3) NOT NULL CONSTRAINT DF_ZoneShiftRequirement_UpdatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_ZoneShiftRequirement_Zone FOREIGN KEY (zone_id) REFERENCES dbo.Zone(zone_id),
    CONSTRAINT FK_ZoneShiftRequirement_Shift FOREIGN KEY (shift_id) REFERENCES dbo.Shift(shift_id),
    CONSTRAINT UQ_ZoneShiftRequirement_Zone_Shift UNIQUE (zone_id, shift_id),
    CONSTRAINT CK_ZoneShiftRequirement_MinStaff CHECK (min_staff >= 0)
);

CREATE TABLE dbo.ZoneAdjacency
(
    zone_adjacency_id uniqueidentifier NOT NULL CONSTRAINT PK_ZoneAdjacency PRIMARY KEY
        CONSTRAINT DF_ZoneAdjacency_Id DEFAULT NEWSEQUENTIALID(),
    zone_id uniqueidentifier NOT NULL,
    adjacent_zone_id uniqueidentifier NOT NULL,
    created_at datetime2(3) NOT NULL CONSTRAINT DF_ZoneAdjacency_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_ZoneAdjacency_Zone FOREIGN KEY (zone_id) REFERENCES dbo.Zone(zone_id),
    CONSTRAINT FK_ZoneAdjacency_AdjacentZone FOREIGN KEY (adjacent_zone_id) REFERENCES dbo.Zone(zone_id),
    CONSTRAINT UQ_ZoneAdjacency_Pair UNIQUE (zone_id, adjacent_zone_id),
    CONSTRAINT CK_ZoneAdjacency_DifferentZones CHECK (zone_id <> adjacent_zone_id)
);

CREATE TABLE dbo.StaffUnavailability
(
    unavailability_id uniqueidentifier NOT NULL CONSTRAINT PK_StaffUnavailability PRIMARY KEY
        CONSTRAINT DF_StaffUnavailability_Id DEFAULT NEWSEQUENTIALID(),
    user_id uniqueidentifier NOT NULL,
    start_at datetime2(3) NOT NULL,
    end_at datetime2(3) NOT NULL,
    note nvarchar(1000) NULL,
    created_at datetime2(3) NOT NULL CONSTRAINT DF_StaffUnavailability_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_StaffUnavailability_User FOREIGN KEY (user_id) REFERENCES dbo.UserAccount(user_id),
    CONSTRAINT CK_StaffUnavailability_Times CHECK (end_at > start_at)
);

/* ----------------------------------------------------------------------
   Staff report and qualified Incident linkage
   ---------------------------------------------------------------------- */

CREATE TABLE dbo.StaffReport
(
    report_id uniqueidentifier NOT NULL CONSTRAINT PK_StaffReport PRIMARY KEY
        CONSTRAINT DF_StaffReport_Id DEFAULT NEWSEQUENTIALID(),
    reported_by_user_id uniqueidentifier NOT NULL,
    zone_id uniqueidentifier NOT NULL,
    report_category nvarchar(100) NOT NULL,
    title nvarchar(200) NOT NULL,
    description nvarchar(4000) NULL,
    original_input_json nvarchar(max) NULL,
    ai_extracted_json nvarchar(max) NULL,
    classification nvarchar(100) NULL,
    status nvarchar(40) NOT NULL,
    confirmed_at datetime2(3) NULL,
    classified_at datetime2(3) NULL,
    created_at datetime2(3) NOT NULL CONSTRAINT DF_StaffReport_CreatedAt DEFAULT SYSUTCDATETIME(),
    updated_at datetime2(3) NOT NULL CONSTRAINT DF_StaffReport_UpdatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_StaffReport_Reporter FOREIGN KEY (reported_by_user_id) REFERENCES dbo.UserAccount(user_id),
    CONSTRAINT FK_StaffReport_Zone FOREIGN KEY (zone_id) REFERENCES dbo.Zone(zone_id),
    CONSTRAINT CK_StaffReport_OriginalJson CHECK (original_input_json IS NULL OR ISJSON(original_input_json) = 1),
    CONSTRAINT CK_StaffReport_ExtractedJson CHECK (ai_extracted_json IS NULL OR ISJSON(ai_extracted_json) = 1)
);

ALTER TABLE dbo.Incident ADD staff_report_id uniqueidentifier NULL;
GO

ALTER TABLE dbo.Incident WITH CHECK
    ADD CONSTRAINT FK_Incident_StaffReport FOREIGN KEY (staff_report_id) REFERENCES dbo.StaffReport(report_id);
CREATE UNIQUE INDEX UX_Incident_StaffReport
    ON dbo.Incident(staff_report_id)
    WHERE staff_report_id IS NOT NULL;

CREATE TABLE dbo.IncidentMedia
(
    incident_media_id uniqueidentifier NOT NULL CONSTRAINT PK_IncidentMedia PRIMARY KEY
        CONSTRAINT DF_IncidentMedia_Id DEFAULT NEWSEQUENTIALID(),
    incident_id uniqueidentifier NOT NULL,
    media_type nvarchar(50) NOT NULL,
    file_url nvarchar(2000) NOT NULL,
    uploaded_at datetime2(3) NOT NULL CONSTRAINT DF_IncidentMedia_UploadedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_IncidentMedia_Incident FOREIGN KEY (incident_id) REFERENCES dbo.Incident(incident_id)
);

/* ----------------------------------------------------------------------
   Response policy
   ---------------------------------------------------------------------- */

CREATE TABLE dbo.ResponsePolicy
(
    policy_id uniqueidentifier NOT NULL CONSTRAINT PK_ResponsePolicy PRIMARY KEY
        CONSTRAINT DF_ResponsePolicy_Id DEFAULT NEWSEQUENTIALID(),
    rule_id uniqueidentifier NOT NULL,
    event_priority nvarchar(40) NOT NULL,
    is_enabled bit NOT NULL CONSTRAINT DF_ResponsePolicy_Enabled DEFAULT 1,
    version int NOT NULL CONSTRAINT DF_ResponsePolicy_Version DEFAULT 1,
    created_at datetime2(3) NOT NULL CONSTRAINT DF_ResponsePolicy_CreatedAt DEFAULT SYSUTCDATETIME(),
    updated_at datetime2(3) NOT NULL CONSTRAINT DF_ResponsePolicy_UpdatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_ResponsePolicy_Rule FOREIGN KEY (rule_id) REFERENCES dbo.MonitoringRule(rule_id),
    CONSTRAINT UQ_ResponsePolicy_Rule_Priority UNIQUE (rule_id, event_priority),
    CONSTRAINT CK_ResponsePolicy_Priority CHECK (event_priority IN (N'INFO', N'WARNING', N'CRITICAL')),
    CONSTRAINT CK_ResponsePolicy_Version CHECK (version > 0)
);

CREATE TABLE dbo.ResponsePolicyAction
(
    action_id uniqueidentifier NOT NULL CONSTRAINT PK_ResponsePolicyAction PRIMARY KEY
        CONSTRAINT DF_ResponsePolicyAction_Id DEFAULT NEWSEQUENTIALID(),
    policy_id uniqueidentifier NOT NULL,
    action_type nvarchar(60) NOT NULL,
    target_role_id uniqueidentifier NULL,
    execution_mode nvarchar(40) NOT NULL,
    condition_json nvarchar(max) NULL,
    action_parameters_json nvarchar(max) NULL,
    target_incident_type_id uniqueidentifier NULL,
    proposed_incident_severity nvarchar(40) NULL,
    is_enabled bit NOT NULL CONSTRAINT DF_ResponsePolicyAction_Enabled DEFAULT 1,
    created_at datetime2(3) NOT NULL CONSTRAINT DF_ResponsePolicyAction_CreatedAt DEFAULT SYSUTCDATETIME(),
    updated_at datetime2(3) NOT NULL CONSTRAINT DF_ResponsePolicyAction_UpdatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_ResponsePolicyAction_Policy FOREIGN KEY (policy_id) REFERENCES dbo.ResponsePolicy(policy_id),
    CONSTRAINT FK_ResponsePolicyAction_TargetRole FOREIGN KEY (target_role_id) REFERENCES dbo.Role(role_id),
    CONSTRAINT FK_ResponsePolicyAction_TargetIncidentType FOREIGN KEY (target_incident_type_id)
        REFERENCES dbo.IncidentType(incident_type_id),
    CONSTRAINT CK_ResponsePolicyAction_Type CHECK
        (action_type IN (N'NOTIFY', N'GENERATE_RECOMMENDATION', N'CREATE_OPERATIONAL_TASK', N'QUALIFY_INCIDENT')),
    CONSTRAINT CK_ResponsePolicyAction_Mode CHECK
        (execution_mode IN (N'AUTOMATIC', N'APPROVAL_REQUIRED')),
    CONSTRAINT CK_ResponsePolicyAction_ConditionJson CHECK
        (condition_json IS NULL OR ISJSON(condition_json) = 1),
    CONSTRAINT CK_ResponsePolicyAction_ParametersJson CHECK
        (action_parameters_json IS NULL OR ISJSON(action_parameters_json) = 1),
    CONSTRAINT CK_ResponsePolicyAction_IncidentQualification CHECK
        (action_type <> N'QUALIFY_INCIDENT' OR
         (target_incident_type_id IS NOT NULL AND proposed_incident_severity IS NOT NULL))
);

/* ----------------------------------------------------------------------
   Task lifecycle and evidence
   ---------------------------------------------------------------------- */

CREATE TABLE dbo.Task
(
    task_id uniqueidentifier NOT NULL CONSTRAINT PK_Task PRIMARY KEY
        CONSTRAINT DF_Task_Id DEFAULT NEWSEQUENTIALID(),
    incident_id uniqueidentifier NULL,
    zone_id uniqueidentifier NOT NULL,
    title nvarchar(200) NOT NULL,
    description nvarchar(4000) NULL,
    priority nvarchar(40) NOT NULL,
    status nvarchar(60) NOT NULL,
    current_assignee_user_id uniqueidentifier NULL,
    assigned_by_user_id uniqueidentifier NULL,
    assigned_at datetime2(3) NULL,
    accepted_at datetime2(3) NULL,
    started_at datetime2(3) NULL,
    submitted_at datetime2(3) NULL,
    verified_by_user_id uniqueidentifier NULL,
    verified_at datetime2(3) NULL,
    created_at datetime2(3) NOT NULL CONSTRAINT DF_Task_CreatedAt DEFAULT SYSUTCDATETIME(),
    updated_at datetime2(3) NOT NULL CONSTRAINT DF_Task_UpdatedAt DEFAULT SYSUTCDATETIME(),
    origin_type nvarchar(40) NOT NULL,
    event_id uniqueidentifier NULL,
    staff_report_id uniqueidentifier NULL,
    CONSTRAINT FK_Task_Incident FOREIGN KEY (incident_id) REFERENCES dbo.Incident(incident_id),
    CONSTRAINT FK_Task_Zone FOREIGN KEY (zone_id) REFERENCES dbo.Zone(zone_id),
    CONSTRAINT FK_Task_CurrentAssignee FOREIGN KEY (current_assignee_user_id) REFERENCES dbo.UserAccount(user_id),
    CONSTRAINT FK_Task_AssignedBy FOREIGN KEY (assigned_by_user_id) REFERENCES dbo.UserAccount(user_id),
    CONSTRAINT FK_Task_VerifiedBy FOREIGN KEY (verified_by_user_id) REFERENCES dbo.UserAccount(user_id),
    CONSTRAINT FK_Task_Event FOREIGN KEY (event_id) REFERENCES dbo.OperationalEvent(event_id),
    CONSTRAINT FK_Task_StaffReport FOREIGN KEY (staff_report_id) REFERENCES dbo.StaffReport(report_id),
    CONSTRAINT CK_Task_ExclusiveOrigin CHECK
    (
        (origin_type = N'OPERATIONAL_EVENT' AND event_id IS NOT NULL AND incident_id IS NULL AND staff_report_id IS NULL)
     OR (origin_type = N'INCIDENT' AND incident_id IS NOT NULL AND event_id IS NULL AND staff_report_id IS NULL)
     OR (origin_type = N'STAFF_REPORT' AND staff_report_id IS NOT NULL AND event_id IS NULL AND incident_id IS NULL)
     OR (origin_type = N'MANUAL' AND event_id IS NULL AND incident_id IS NULL AND staff_report_id IS NULL)
    )
);
CREATE INDEX IX_Task_Assignee_Status ON dbo.Task(current_assignee_user_id, status);
CREATE INDEX IX_Task_Zone_Status ON dbo.Task(zone_id, status);

CREATE TABLE dbo.TaskAssignmentHistory
(
    task_assignment_id uniqueidentifier NOT NULL CONSTRAINT PK_TaskAssignmentHistory PRIMARY KEY
        CONSTRAINT DF_TaskAssignmentHistory_Id DEFAULT NEWSEQUENTIALID(),
    task_id uniqueidentifier NOT NULL,
    staff_user_id uniqueidentifier NOT NULL,
    assigned_by_user_id uniqueidentifier NULL,
    assignment_type nvarchar(40) NOT NULL,
    status nvarchar(40) NOT NULL,
    assigned_at datetime2(3) NOT NULL CONSTRAINT DF_TaskAssignmentHistory_AssignedAt DEFAULT SYSUTCDATETIME(),
    responded_at datetime2(3) NULL,
    ended_at datetime2(3) NULL,
    reason nvarchar(2000) NULL,
    CONSTRAINT FK_TaskAssignmentHistory_Task FOREIGN KEY (task_id) REFERENCES dbo.Task(task_id),
    CONSTRAINT FK_TaskAssignmentHistory_Staff FOREIGN KEY (staff_user_id) REFERENCES dbo.UserAccount(user_id),
    CONSTRAINT FK_TaskAssignmentHistory_AssignedBy FOREIGN KEY (assigned_by_user_id) REFERENCES dbo.UserAccount(user_id),
    CONSTRAINT CK_TaskAssignmentHistory_Times CHECK
        ((responded_at IS NULL OR responded_at >= assigned_at) AND
         (ended_at IS NULL OR ended_at >= assigned_at))
);

CREATE TABLE dbo.TaskEvidence
(
    evidence_id uniqueidentifier NOT NULL CONSTRAINT PK_TaskEvidence PRIMARY KEY
        CONSTRAINT DF_TaskEvidence_Id DEFAULT NEWSEQUENTIALID(),
    task_id uniqueidentifier NOT NULL,
    submitted_by_user_id uniqueidentifier NOT NULL,
    evidence_type nvarchar(50) NOT NULL,
    evidence_image nvarchar(2000) NULL,
    note nvarchar(2000) NULL,
    review_status nvarchar(40) NOT NULL,
    reject_reason nvarchar(2000) NULL,
    created_at datetime2(3) NOT NULL CONSTRAINT DF_TaskEvidence_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_TaskEvidence_Task FOREIGN KEY (task_id) REFERENCES dbo.Task(task_id),
    CONSTRAINT FK_TaskEvidence_Submitter FOREIGN KEY (submitted_by_user_id) REFERENCES dbo.UserAccount(user_id)
);

/* ----------------------------------------------------------------------
   Notifications and recommendations
   ---------------------------------------------------------------------- */

CREATE TABLE dbo.Notification
(
    notification_id uniqueidentifier NOT NULL CONSTRAINT PK_Notification PRIMARY KEY
        CONSTRAINT DF_Notification_Id DEFAULT NEWSEQUENTIALID(),
    task_id uniqueidentifier NULL,
    incident_id uniqueidentifier NULL,
    camera_id uniqueidentifier NULL,
    notification_type nvarchar(60) NOT NULL,
    title nvarchar(200) NOT NULL,
    message nvarchar(4000) NOT NULL,
    severity nvarchar(40) NULL,
    created_at datetime2(3) NOT NULL CONSTRAINT DF_Notification_CreatedAt DEFAULT SYSUTCDATETIME(),
    event_id uniqueidentifier NULL,
    CONSTRAINT FK_Notification_Task FOREIGN KEY (task_id) REFERENCES dbo.Task(task_id),
    CONSTRAINT FK_Notification_Incident FOREIGN KEY (incident_id) REFERENCES dbo.Incident(incident_id),
    CONSTRAINT FK_Notification_Camera FOREIGN KEY (camera_id) REFERENCES dbo.Camera(camera_id),
    CONSTRAINT FK_Notification_Event FOREIGN KEY (event_id) REFERENCES dbo.OperationalEvent(event_id)
);

CREATE TABLE dbo.NotificationRecipient
(
    notification_recipient_id uniqueidentifier NOT NULL CONSTRAINT PK_NotificationRecipient PRIMARY KEY
        CONSTRAINT DF_NotificationRecipient_Id DEFAULT NEWSEQUENTIALID(),
    notification_id uniqueidentifier NOT NULL,
    user_id uniqueidentifier NOT NULL,
    delivery_channel nvarchar(40) NOT NULL,
    delivery_status nvarchar(40) NOT NULL,
    recipient_reason nvarchar(1000) NULL,
    delivered_at datetime2(3) NULL,
    read_at datetime2(3) NULL,
    CONSTRAINT FK_NotificationRecipient_Notification FOREIGN KEY (notification_id)
        REFERENCES dbo.Notification(notification_id),
    CONSTRAINT FK_NotificationRecipient_User FOREIGN KEY (user_id) REFERENCES dbo.UserAccount(user_id),
    CONSTRAINT UQ_NotificationRecipient UNIQUE (notification_id, user_id, delivery_channel),
    CONSTRAINT CK_NotificationRecipient_Times CHECK
        (read_at IS NULL OR delivered_at IS NULL OR read_at >= delivered_at)
);

CREATE TABLE dbo.NotificationConfig
(
    notification_config_id uniqueidentifier NOT NULL CONSTRAINT PK_NotificationConfig PRIMARY KEY
        CONSTRAINT DF_NotificationConfig_Id DEFAULT NEWSEQUENTIALID(),
    retry_interval_sec int NOT NULL,
    max_retry_count int NOT NULL,
    updated_at datetime2(3) NOT NULL CONSTRAINT DF_NotificationConfig_UpdatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT CK_NotificationConfig_Retry CHECK (retry_interval_sec > 0 AND max_retry_count >= 0)
);

CREATE TABLE dbo.Recommendation
(
    recommendation_id uniqueidentifier NOT NULL CONSTRAINT PK_Recommendation PRIMARY KEY
        CONSTRAINT DF_Recommendation_Id DEFAULT NEWSEQUENTIALID(),
    supermarket_id uniqueidentifier NOT NULL,
    zone_id uniqueidentifier NULL,
    incident_id uniqueidentifier NULL,
    recommendation_type nvarchar(100) NOT NULL,
    title nvarchar(200) NOT NULL,
    description nvarchar(4000) NOT NULL,
    supporting_data_json nvarchar(max) NULL,
    status nvarchar(40) NOT NULL,
    reviewed_by_user_id uniqueidentifier NULL,
    reviewed_at datetime2(3) NULL,
    generated_at datetime2(3) NOT NULL CONSTRAINT DF_Recommendation_GeneratedAt DEFAULT SYSUTCDATETIME(),
    expires_at datetime2(3) NULL,
    event_id uniqueidentifier NULL,
    CONSTRAINT FK_Recommendation_Supermarket FOREIGN KEY (supermarket_id) REFERENCES dbo.Supermarket(supermarket_id),
    CONSTRAINT FK_Recommendation_Zone FOREIGN KEY (zone_id) REFERENCES dbo.Zone(zone_id),
    CONSTRAINT FK_Recommendation_Incident FOREIGN KEY (incident_id) REFERENCES dbo.Incident(incident_id),
    CONSTRAINT FK_Recommendation_Reviewer FOREIGN KEY (reviewed_by_user_id) REFERENCES dbo.UserAccount(user_id),
    CONSTRAINT FK_Recommendation_Event FOREIGN KEY (event_id) REFERENCES dbo.OperationalEvent(event_id),
    CONSTRAINT CK_Recommendation_SupportingJson CHECK
        (supporting_data_json IS NULL OR ISJSON(supporting_data_json) = 1),
    CONSTRAINT CK_Recommendation_Expiry CHECK (expires_at IS NULL OR expires_at >= generated_at)
);

/* ----------------------------------------------------------------------
   Metrics and audit
   ---------------------------------------------------------------------- */

CREATE TABLE dbo.ZoneMetric
(
    metric_id uniqueidentifier NOT NULL CONSTRAINT PK_ZoneMetric PRIMARY KEY
        CONSTRAINT DF_ZoneMetric_Id DEFAULT NEWSEQUENTIALID(),
    zone_id uniqueidentifier NOT NULL,
    camera_id uniqueidentifier NULL,
    metric_type nvarchar(100) NOT NULL,
    metric_value decimal(18,4) NOT NULL,
    unit nvarchar(60) NOT NULL,
    period_start datetime2(3) NOT NULL,
    period_end datetime2(3) NOT NULL,
    metadata_json nvarchar(max) NULL,
    created_at datetime2(3) NOT NULL CONSTRAINT DF_ZoneMetric_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_ZoneMetric_Zone FOREIGN KEY (zone_id) REFERENCES dbo.Zone(zone_id),
    CONSTRAINT FK_ZoneMetric_Camera FOREIGN KEY (camera_id) REFERENCES dbo.Camera(camera_id),
    CONSTRAINT CK_ZoneMetric_Period CHECK (period_end >= period_start),
    CONSTRAINT CK_ZoneMetric_Json CHECK (metadata_json IS NULL OR ISJSON(metadata_json) = 1)
);
CREATE INDEX IX_ZoneMetric_Zone_Type_Period ON dbo.ZoneMetric(zone_id, metric_type, period_start DESC);

CREATE TABLE dbo.AuditLog
(
    audit_log_id uniqueidentifier NOT NULL CONSTRAINT PK_AuditLog PRIMARY KEY
        CONSTRAINT DF_AuditLog_Id DEFAULT NEWSEQUENTIALID(),
    user_id uniqueidentifier NULL,
    action nvarchar(100) NOT NULL,
    entity_type nvarchar(100) NOT NULL,
    entity_id uniqueidentifier NULL,
    old_values_json nvarchar(max) NULL,
    new_values_json nvarchar(max) NULL,
    reason nvarchar(2000) NULL,
    ip_address nvarchar(45) NULL,
    created_at datetime2(3) NOT NULL CONSTRAINT DF_AuditLog_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_AuditLog_User FOREIGN KEY (user_id) REFERENCES dbo.UserAccount(user_id),
    CONSTRAINT CK_AuditLog_OldJson CHECK (old_values_json IS NULL OR ISJSON(old_values_json) = 1),
    CONSTRAINT CK_AuditLog_NewJson CHECK (new_values_json IS NULL OR ISJSON(new_values_json) = 1)
);
CREATE INDEX IX_AuditLog_Entity ON dbo.AuditLog(entity_type, entity_id, created_at DESC);

GO

SELECT
    (SELECT COUNT_BIG(*) FROM dbo.OperationalEventType) AS operational_event_types,
    (SELECT COUNT_BIG(*) FROM dbo.MonitoringRule) AS monitoring_rules,
    (SELECT COUNT_BIG(*) FROM dbo.OperationalEvent) AS operational_events,
    N'ERD v4 additive migration completed.' AS result;
GO
