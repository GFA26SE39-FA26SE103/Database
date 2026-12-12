-- Run after V26. Never overwrite administrator-selected mappings on rerun.
SET XACT_ABORT ON;
SET LOCK_TIMEOUT 5000;
BEGIN TRY
    BEGIN TRAN;
    IF COL_LENGTH('dbo.TaskType','status') IS NULL THROW 52700, 'Apply V26 first.', 1;
    IF OBJECT_ID('dbo.IncidentTypeTaskType','U') IS NOT NULL AND OBJECT_ID('dbo.OperationalEventTypeTaskType','U') IS NOT NULL
    BEGIN
        COMMIT;
        RETURN;
    END;

    CREATE TABLE dbo.IncidentTypeTaskType (
        incident_type_id uniqueidentifier NOT NULL REFERENCES dbo.IncidentType(incident_type_id),
        task_type_id uniqueidentifier NOT NULL REFERENCES dbo.TaskType(task_type_id),
        CONSTRAINT PK_IncidentTypeTaskType PRIMARY KEY (incident_type_id, task_type_id)
    );
    CREATE INDEX IX_IncidentTypeTaskType_Task ON dbo.IncidentTypeTaskType(task_type_id);
    INSERT dbo.IncidentTypeTaskType (incident_type_id, task_type_id)
    SELECT p.incident_type_id, t.task_type_id
    FROM (VALUES
        ('SPILL_BROKEN_EQUIPMENT', 'TT-06'),
        ('SPILL_BROKEN_EQUIPMENT', 'TT-07'),
        ('SPILL_BROKEN_EQUIPMENT', 'TT-08'),
        ('SPILL_BROKEN_EQUIPMENT', 'TT-09'),
        ('EQUIPMENT_MALFUNCTION', 'TT-07'),
        ('EQUIPMENT_MALFUNCTION', 'TT-08'),
        ('EQUIPMENT_MALFUNCTION', 'TT-09'),
        ('PATHWAY_OBSTRUCTION', 'TT-10'),
        ('CLEANLINESS_ISSUE', 'TT-11'),
        ('SAFETY_HAZARD', 'TT-12'),
        ('SAFETY_HAZARD', 'TT-13'),
        ('SAFETY_HAZARD', 'TT-14'),
        ('SAFETY_HAZARD', 'TT-15'),
        ('SAFETY_HAZARD', 'TT-16'),
        ('FALLEN_PERSON', 'TT-16')
    ) m(parent_code, task_code)
    JOIN dbo.IncidentType p ON p.code = m.parent_code
    JOIN dbo.TaskType t ON t.code = m.task_code;
    IF (SELECT COUNT(*) FROM dbo.IncidentTypeTaskType) <> 14 + (SELECT COUNT(*) FROM dbo.IncidentType WHERE code = 'FALLEN_PERSON')
        THROW 52701, 'Missing or ambiguous IncidentTypeTaskType seed data.', 1;

    CREATE TABLE dbo.OperationalEventTypeTaskType (
        event_type_id uniqueidentifier NOT NULL REFERENCES dbo.OperationalEventType(event_type_id),
        task_type_id uniqueidentifier NOT NULL REFERENCES dbo.TaskType(task_type_id),
        CONSTRAINT PK_OperationalEventTypeTaskType PRIMARY KEY (event_type_id, task_type_id)
    );
    CREATE INDEX IX_OperationalEventTypeTaskType_Task ON dbo.OperationalEventTypeTaskType(task_type_id);
    INSERT dbo.OperationalEventTypeTaskType (event_type_id, task_type_id)
    SELECT p.event_type_id, t.task_type_id
    FROM (VALUES
        ('LONG_QUEUE', 'TT-01'),
        ('EXCESSIVE_WAIT', 'TT-02'),
        ('CONGESTION', 'TT-03'),
        ('CONGESTION', 'TT-04'),
        ('CHECKOUT_CAPACITY', 'TT-05')
    ) m(parent_code, task_code)
    JOIN dbo.OperationalEventType p ON p.code = m.parent_code
    JOIN dbo.TaskType t ON t.code = m.task_code;
    IF (SELECT COUNT(*) FROM dbo.OperationalEventTypeTaskType) <> 5
        THROW 52701, 'Missing or ambiguous OperationalEventTypeTaskType seed data.', 1;

    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;
