-- V26. Run against the selected application DB before starting the new backend.
-- One specialty or NULL (any). Never broaden a restricted multi-specialty rule.
SET XACT_ABORT ON;
SET LOCK_TIMEOUT 5000;
BEGIN TRY
    BEGIN TRANSACTION;
    IF OBJECT_ID('dbo.TaskType','U') IS NULL OR OBJECT_ID('dbo.SystemSetting','U') IS NULL
        THROW 52600, 'Missing task catalog or settings.', 1;
    DECLARE @prefix nvarchar(64) = N'task_type.eligible_specialties.';
    SELECT task_type_id, code, required_specialty_id INTO #original
    FROM dbo.TaskType WITH (TABLOCKX, HOLDLOCK);
    SELECT setting_id, setting_value, TRY_CONVERT(uniqueidentifier, RIGHT(setting_key,36)) AS type_id
    INTO #rules FROM dbo.SystemSetting WITH (UPDLOCK,HOLDLOCK)
    WHERE LEFT(setting_key,LEN(@prefix)) = @prefix;

    IF EXISTS (SELECT 1 FROM #rules r LEFT JOIN #original t ON t.task_type_id = r.type_id
               WHERE t.task_type_id IS NULL OR ISNULL(ISJSON(setting_value),0) <> 1)
        THROW 52601, 'Invalid or orphaned specialty override.', 1;
    IF EXISTS (SELECT type_id FROM #rules GROUP BY type_id HAVING COUNT(*) > 1)
        THROW 52602, 'Duplicate specialty overrides.', 1;

    IF COL_LENGTH('dbo.TaskType','status') IS NULL
    BEGIN
        SELECT type_id, JSON_VALUE(setting_value,'$.anySpecialty') AS any_flag,
               TRY_CONVERT(uniqueidentifier,JSON_VALUE(setting_value,'$.specialtyIds[0]')) AS specialty_id,
               (SELECT COUNT(*) FROM OPENJSON(setting_value,'$.specialtyIds')) AS id_count
        INTO #parsed FROM #rules;
        IF EXISTS (SELECT 1 FROM #parsed p LEFT JOIN dbo.StaffSpecialty s ON s.specialty_id=p.specialty_id
                   WHERE ISNULL(any_flag,'') NOT IN ('true','false') OR id_count > 1
                   OR (any_flag='true' AND id_count<>0)
                   OR (any_flag='false' AND (id_count<>1 OR s.specialty_id IS NULL)))
            THROW 52603, 'Invalid or multiple specialties. Resolve manually before migration.', 1;

        ALTER TABLE dbo.TaskType ALTER COLUMN required_specialty_id uniqueidentifier NULL;
        ALTER TABLE dbo.TaskType ADD status nvarchar(20) NOT NULL
            CONSTRAINT DF_TaskType_Status DEFAULT (N'ACTIVE') WITH VALUES;
        EXEC(N'ALTER TABLE dbo.TaskType WITH CHECK ADD CONSTRAINT CK_TaskType_Status CHECK (status IN (N''ACTIVE'',N''INACTIVE''))');

        UPDATE t SET required_specialty_id=p.specialty_id
        FROM dbo.TaskType t LEFT JOIN #parsed p ON p.type_id=t.task_type_id
        WHERE t.code=N'TT-16' OR p.type_id IS NOT NULL;
        IF EXISTS (SELECT o.task_type_id, CASE WHEN p.type_id IS NOT NULL OR o.code=N'TT-16'
                                               THEN p.specialty_id ELSE o.required_specialty_id END
                   FROM #original o LEFT JOIN #parsed p ON p.type_id=o.task_type_id
                   EXCEPT SELECT task_type_id,required_specialty_id FROM dbo.TaskType)
            THROW 52604, 'Task type migration mismatch.', 1;
        DELETE s FROM dbo.SystemSetting s JOIN #rules r ON s.setting_id=r.setting_id;
        DROP TABLE #parsed;
    END
    ELSE IF EXISTS (SELECT 1 FROM #rules) OR COLUMNPROPERTY(OBJECT_ID('dbo.TaskType'),'required_specialty_id','AllowsNull') <> 1
        THROW 52605, 'Partial migration or legacy settings detected.', 1;
    DROP TABLE #rules, #original;
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;
