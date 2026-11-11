-- Approved TaskType-scoped SLA for standalone Routine StaffReport and Operator Tasks.
-- Incident and OperationalEvent Tasks retain their source policy; do not backfill them.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;
    IF DB_NAME() <> N'FA26SE103_Dev'
        THROW 51050, 'V16 is guarded for the approved development database.', 1;
    IF OBJECT_ID(N'dbo.SLAPolicy', N'U') IS NULL OR OBJECT_ID(N'dbo.TaskType', N'U') IS NULL
        THROW 51051, 'SLAPolicy and TaskType are required before V16.', 1;
    IF COL_LENGTH(N'dbo.SLAPolicy', N'task_type_id') IS NOT NULL
        THROW 51052, 'SLAPolicy.task_type_id already exists; inspect migration state.', 1;
    IF (SELECT COUNT(*) FROM dbo.TaskType WHERE code IN
        (N'TT-01',N'TT-02',N'TT-03',N'TT-04',N'TT-05',N'TT-06',N'TT-07',N'TT-08',N'TT-09',N'TT-10',N'TT-11')) <> 11
        THROW 51053, 'Expected TT-01 through TT-11 catalog entries are missing or duplicated.', 1;
    IF EXISTS (SELECT 1 FROM dbo.SLAPolicy WHERE NOT
       ((problem_domain=N'INCIDENT' AND event_type_id IS NULL)
        OR (problem_domain=N'OPERATIONAL_EVENT' AND event_type_id IS NOT NULL AND incident_type_id IS NULL)))
        THROW 51054, 'Existing SLAPolicy scope rows require review before V16.', 1;
    IF OBJECT_ID(N'CK_SLAPolicy_Domain', N'C') IS NULL OR OBJECT_ID(N'CK_SLAPolicy_Scope', N'C') IS NULL
        THROW 51055, 'Expected SLAPolicy scope constraints are missing.', 1;

    ALTER TABLE dbo.SLAPolicy ADD task_type_id uniqueidentifier NULL;
    ALTER TABLE dbo.SLAPolicy DROP CONSTRAINT CK_SLAPolicy_Domain, CK_SLAPolicy_Scope;
    EXEC(N'ALTER TABLE dbo.SLAPolicy WITH CHECK ADD CONSTRAINT CK_SLAPolicy_Domain
        CHECK (problem_domain IN (N''INCIDENT'',N''OPERATIONAL_EVENT'',N''STANDALONE_TASK''));');
    EXEC(N'ALTER TABLE dbo.SLAPolicy WITH CHECK ADD CONSTRAINT CK_SLAPolicy_Scope CHECK (
        (problem_domain=N''INCIDENT'' AND event_type_id IS NULL AND task_type_id IS NULL)
        OR (problem_domain=N''OPERATIONAL_EVENT'' AND event_type_id IS NOT NULL AND incident_type_id IS NULL AND task_type_id IS NULL)
        OR (problem_domain=N''STANDALONE_TASK'' AND task_type_id IS NOT NULL AND event_type_id IS NULL AND incident_type_id IS NULL));');
    EXEC(N'ALTER TABLE dbo.SLAPolicy WITH CHECK ADD CONSTRAINT FK_SLAPolicy_TaskType
        FOREIGN KEY (task_type_id) REFERENCES dbo.TaskType(task_type_id);');
    EXEC(N'CREATE UNIQUE INDEX UX_SLAPolicy_Enabled_StandaloneTaskType ON dbo.SLAPolicy(task_type_id)
        WHERE is_enabled=1 AND problem_domain=N''STANDALONE_TASK'' AND task_type_id IS NOT NULL;');

    EXEC(N'INSERT dbo.SLAPolicy(problem_domain,task_type_id,priority_code,response_target_sec,resolution_target_sec,offer_timeout_sec,warning_percent)
        SELECT N''STANDALONE_TASK'', task_type.task_type_id, seed.priority_code,
               seed.response_target_sec, seed.resolution_target_sec, seed.offer_timeout_sec, 80
        FROM dbo.TaskType AS task_type
        JOIN (VALUES
            (N''TT-01'',N''HIGH'',180,1800,45),
            (N''TT-02'',N''MEDIUM'',300,3600,60),
            (N''TT-03'',N''CRITICAL'',60,900,20),
            (N''TT-04'',N''CRITICAL'',60,900,20),
            (N''TT-05'',N''MEDIUM'',300,3600,60),
            (N''TT-06'',N''HIGH'',180,1800,45),
            (N''TT-07'',N''HIGH'',180,1800,45),
            (N''TT-08'',N''HIGH'',180,1800,45),
            (N''TT-09'',N''HIGH'',180,1800,45),
            (N''TT-10'',N''HIGH'',180,1800,45),
            (N''TT-11'',N''LOW'',600,7200,90)
        ) AS seed(code,priority_code,response_target_sec,resolution_target_sec,offer_timeout_sec)
          ON seed.code=task_type.code;');
    IF (SELECT COUNT(*) FROM dbo.SLAPolicy WHERE problem_domain=N'STANDALONE_TASK' AND is_enabled=1) <> 11
        THROW 51056, 'Standalone Task policy seed count mismatch.', 1;
    COMMIT TRANSACTION;
    SELECT DB_NAME() AS database_name, COUNT(*) AS enabled_standalone_task_policies
      FROM dbo.SLAPolicy WHERE problem_domain=N'STANDALONE_TASK' AND is_enabled=1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
