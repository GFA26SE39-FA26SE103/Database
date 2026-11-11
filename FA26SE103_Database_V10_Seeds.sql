/*
  FA26SE103 Database V10 - ERD V7 reference and Incident SLA seeds

  Prerequisite: Database V9 ERD V7 schema migration.

  Seeds:
    - 7 fixed StaffSpecialties.
    - 16 fixed TaskTypes, including TT-16 Respond to Fallen Person.
    - 5 proposed/approved IncidentType default SLA matches using current codes.

  Boundaries:
    - Existing Staff accounts are not assigned specialties.
    - Existing Tasks/Incidents/history are not rewritten.
    - No Scenario field or free-text classification is introduced.
    - TT-16 and TT-12/TT-13 are catalog entries only; automatic scenario task
      generation still requires a reliable confirmed scenario source.
    - No legacy ResponsePolicy row is converted because WARNING/CRITICAL alert
      levels do not deterministically map to SLA response priorities.
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;

IF OBJECT_ID(N'dbo.StaffSpecialty', N'U') IS NULL
   OR OBJECT_ID(N'dbo.TaskType', N'U') IS NULL
   OR OBJECT_ID(N'dbo.SLAPolicy', N'U') IS NULL
   OR COL_LENGTH(N'dbo.MonitoringRule', N'clear_duration_sec') IS NULL
   OR COL_LENGTH(N'dbo.Incident', N'severity') IS NOT NULL
   OR COL_LENGTH(N'dbo.IncidentType', N'default_severity') IS NOT NULL
    THROW 51700, 'Apply Database V9 ERD V7 schema migration before V10.', 1;

DECLARE @RequiredIncidentTypes TABLE
(
    code nvarchar(100) NOT NULL PRIMARY KEY,
    priority_code nvarchar(40) NOT NULL,
    response_target_sec int NOT NULL,
    resolution_target_sec int NOT NULL,
    offer_timeout_sec int NOT NULL
);

INSERT @RequiredIncidentTypes
    (code, priority_code, response_target_sec, resolution_target_sec, offer_timeout_sec)
VALUES
    (N'SPILL_BROKEN_EQUIPMENT', N'HIGH',     180, 1800, 45),
    (N'EQUIPMENT_MALFUNCTION',  N'HIGH',     180, 1800, 45),
    (N'PATHWAY_OBSTRUCTION',    N'HIGH',     180, 1800, 45),
    (N'CLEANLINESS_ISSUE',      N'LOW',      600, 7200, 90),
    (N'SAFETY_HAZARD',          N'CRITICAL',  60,  900, 20);

IF EXISTS
(
    SELECT 1
    FROM @RequiredIncidentTypes required
    LEFT JOIN dbo.IncidentType incident_type ON incident_type.code = required.code
    WHERE incident_type.incident_type_id IS NULL
)
    THROW 51701, 'One or more required IncidentType codes are missing; do not fabricate replacements.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @Specialties TABLE
    (
        code nvarchar(100) NOT NULL PRIMARY KEY,
        name nvarchar(200) NOT NULL,
        description nvarchar(1000) NOT NULL
    );

    INSERT @Specialties (code, name, description)
    VALUES
        (N'SPC-01', N'Cashier', N'Checkout operation and customer transaction support.'),
        (N'SPC-02', N'Floor Staff', N'General sales-floor operations, customer flow and obstruction response.'),
        (N'SPC-03', N'Cleaner', N'Cleaning, spill containment and affected-area sanitation.'),
        (N'SPC-04', N'Security Guard', N'Area safety, access control and immediate scene security.'),
        (N'SPC-05', N'Electrician', N'Qualified response to electrical equipment and electrical hazards.'),
        (N'SPC-06', N'Plumber', N'Qualified response to plumbing equipment and plumbing hazards.'),
        (N'SPC-07', N'Maintenance Technician', N'General mechanical equipment maintenance and repair.');

    UPDATE target
       SET target.name = source.name,
           target.description = source.description
    FROM dbo.StaffSpecialty target
    JOIN @Specialties source ON source.code = target.code;

    INSERT dbo.StaffSpecialty (code, name, description)
    SELECT source.code, source.name, source.description
    FROM @Specialties source
    WHERE NOT EXISTS
    (
        SELECT 1 FROM dbo.StaffSpecialty target WHERE target.code = source.code
    );

    DECLARE @TaskTypes TABLE
    (
        code nvarchar(100) NOT NULL PRIMARY KEY,
        name nvarchar(200) NOT NULL,
        description nvarchar(1000) NOT NULL,
        source_category nvarchar(200) NOT NULL,
        specialty_code nvarchar(100) NOT NULL
    );

    INSERT @TaskTypes (code, name, description, source_category, specialty_code)
    VALUES
        (N'TT-01', N'Open Additional Checkout', N'Open and operate an additional checkout to reduce a long queue.', N'Long Queue', N'SPC-01'),
        (N'TT-02', N'Support Checkout Service', N'Assist checkout service to reduce excessive customer waiting time.', N'Excessive Waiting Time', N'SPC-01'),
        (N'TT-03', N'Redirect Customer Flow', N'Redirect customers to reduce congestion and maintain safe movement.', N'Overcrowding / Congestion', N'SPC-02'),
        (N'TT-04', N'Manage Congested Access', N'Secure and manage access around a congested area.', N'Overcrowding / Congestion', N'SPC-04'),
        (N'TT-05', N'Reinforce Checkout Capacity', N'Reinforce active checkout capacity when service capacity is insufficient.', N'Checkout Capacity Issue', N'SPC-01'),
        (N'TT-06', N'Clean Liquid Spill', N'Contain and clean a confirmed liquid spill using approved safety procedures.', N'Spills', N'SPC-03'),
        (N'TT-07', N'Repair Electrical Equipment', N'Inspect and repair an electrical equipment fault within qualified responsibility.', N'Equipment Faults', N'SPC-05'),
        (N'TT-08', N'Repair Plumbing Equipment', N'Inspect and repair a plumbing equipment fault within qualified responsibility.', N'Equipment Faults', N'SPC-06'),
        (N'TT-09', N'Repair General Equipment', N'Inspect and repair a general mechanical equipment fault.', N'Equipment Faults', N'SPC-07'),
        (N'TT-10', N'Remove Pathway Obstruction', N'Remove or safely control an obstruction affecting a customer or staff pathway.', N'Pathway Obstruction', N'SPC-02'),
        (N'TT-11', N'Clean Affected Area', N'Clean and restore an area reported for a cleanliness problem.', N'Cleanliness Problems', N'SPC-03'),
        (N'TT-12', N'Isolate Hazardous Area', N'Isolate access to a confirmed hazardous area before corrective work proceeds.', N'Safety Hazards', N'SPC-04'),
        (N'TT-13', N'Resolve Electrical Hazard', N'Correct a confirmed electrical hazard after the area is safely isolated.', N'Safety Hazards', N'SPC-05'),
        (N'TT-14', N'Resolve Plumbing Hazard', N'Correct a confirmed plumbing hazard within qualified responsibility.', N'Safety Hazards', N'SPC-06'),
        (N'TT-15', N'Resolve Mechanical Hazard', N'Correct a confirmed mechanical hazard within qualified responsibility.', N'Safety Hazards', N'SPC-07'),
        (N'TT-16', N'Respond to Fallen Person', N'Secure the scene, assess immediate safety and notify the Operator; request qualified emergency assistance when indicated.', N'Safety Hazards', N'SPC-04');

    UPDATE target
       SET target.name = source.name,
           target.description = source.description,
           target.source_category = source.source_category,
           target.required_specialty_id = specialty.specialty_id
    FROM dbo.TaskType target
    JOIN @TaskTypes source ON source.code = target.code
    JOIN dbo.StaffSpecialty specialty ON specialty.code = source.specialty_code;

    INSERT dbo.TaskType
        (code, name, description, required_specialty_id, source_category)
    SELECT source.code,
           source.name,
           source.description,
           specialty.specialty_id,
           source.source_category
    FROM @TaskTypes source
    JOIN dbo.StaffSpecialty specialty ON specialty.code = source.specialty_code
    WHERE NOT EXISTS
    (
        SELECT 1 FROM dbo.TaskType target WHERE target.code = source.code
    );

    /* Preserve configured policies on rerun. Insert only a missing enabled
       IncidentType scope; do not silently overwrite Administrator changes. */
    INSERT dbo.SLAPolicy
    (
        is_enabled,
        version,
        problem_domain,
        event_type_id,
        incident_type_id,
        priority_code,
        response_target_sec,
        resolution_target_sec,
        offer_timeout_sec,
        warning_percent
    )
    SELECT 1,
           1,
           N'INCIDENT',
           NULL,
           incident_type.incident_type_id,
           required.priority_code,
           required.response_target_sec,
           required.resolution_target_sec,
           required.offer_timeout_sec,
           80
    FROM @RequiredIncidentTypes required
    JOIN dbo.IncidentType incident_type ON incident_type.code = required.code
    WHERE NOT EXISTS
    (
        SELECT 1
        FROM dbo.SLAPolicy existing
        WHERE existing.problem_domain = N'INCIDENT'
          AND existing.incident_type_id = incident_type.incident_type_id
          AND existing.is_enabled = 1
    );

    IF (SELECT COUNT(*) FROM dbo.StaffSpecialty WHERE code IN (SELECT code FROM @Specialties)) <> 7
        THROW 51702, 'V10 could not establish all seven StaffSpecialty seeds.', 1;

    IF (SELECT COUNT(*) FROM dbo.TaskType WHERE code IN (SELECT code FROM @TaskTypes)) <> 16
        THROW 51703, 'V10 could not establish all sixteen TaskType seeds.', 1;

    IF EXISTS
    (
        SELECT 1
        FROM @TaskTypes required
        LEFT JOIN dbo.TaskType task_type ON task_type.code = required.code
        LEFT JOIN dbo.StaffSpecialty specialty ON specialty.specialty_id = task_type.required_specialty_id
        WHERE specialty.code <> required.specialty_code OR specialty.code IS NULL
    )
        THROW 51704, 'A TaskType does not reference its required StaffSpecialty.', 1;

    IF NOT EXISTS
    (
        SELECT 1
        FROM dbo.TaskType task_type
        JOIN dbo.StaffSpecialty specialty ON specialty.specialty_id = task_type.required_specialty_id
        WHERE task_type.code = N'TT-16' AND specialty.code = N'SPC-04'
    )
        THROW 51705, 'TT-16 must reference Security Guard (SPC-04).', 1;

    IF EXISTS
    (
        SELECT 1
        FROM @RequiredIncidentTypes required
        JOIN dbo.IncidentType incident_type ON incident_type.code = required.code
        LEFT JOIN dbo.SLAPolicy policy
          ON policy.problem_domain = N'INCIDENT'
         AND policy.incident_type_id = incident_type.incident_type_id
         AND policy.is_enabled = 1
        WHERE policy.policy_id IS NULL
    )
        THROW 51706, 'V10 could not establish all five enabled IncidentType SLA mappings.', 1;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT specialty.code, specialty.name
FROM dbo.StaffSpecialty specialty
WHERE specialty.code LIKE N'SPC-0%'
ORDER BY specialty.code;

SELECT task_type.code,
       task_type.name,
       task_type.source_category,
       specialty.code AS required_specialty_code
FROM dbo.TaskType task_type
JOIN dbo.StaffSpecialty specialty ON specialty.specialty_id = task_type.required_specialty_id
WHERE task_type.code LIKE N'TT-%'
ORDER BY task_type.code;

SELECT incident_type.code AS incident_type_code,
       policy.priority_code,
       policy.response_target_sec,
       policy.resolution_target_sec,
       policy.offer_timeout_sec,
       policy.warning_percent,
       policy.version,
       policy.is_enabled
FROM dbo.SLAPolicy policy
JOIN dbo.IncidentType incident_type ON incident_type.incident_type_id = policy.incident_type_id
WHERE policy.problem_domain = N'INCIDENT'
  AND incident_type.code IN
  (
      N'SPILL_BROKEN_EQUIPMENT',
      N'EQUIPMENT_MALFUNCTION',
      N'PATHWAY_OBSTRUCTION',
      N'CLEANLINESS_ISSUE',
      N'SAFETY_HAZARD'
  )
ORDER BY incident_type.code;

/* V11 may have removed the legacy table. Late binding keeps this diagnostic
   rerunnable without compiling a reference to an absent object. */
IF OBJECT_ID(N'dbo.ResponsePolicy', N'U') IS NOT NULL
    EXEC sys.sp_executesql N'SELECT COUNT(*) AS legacy_response_policy_rows,
        N''Legacy policies retained and intentionally not auto-mapped to SLA priority.'' AS compatibility_status
        FROM dbo.ResponsePolicy;';
ELSE
    SELECT CAST(NULL AS int) AS legacy_response_policy_rows,
        N'Legacy ResponsePolicy is absent (V11 cutover); no legacy count queried.' AS compatibility_status;

