/* MF-01 monitoring persistence increment, approved ERD v3, 2026-10-03.
   Run the entire file in SSMS with FA26SE103_Dev selected. No SQLCMD mode.
   Back up first and pause configuration writers. Never run the V0.1 installer
   on an existing database. This migration does NOT activate monitoring.
   Legacy MonitoringRule must be empty: no automatic data conversion.
*/
IF @@TRANCOUNT <> 0
BEGIN
    -- Disable abort before raising this precondition error, preserving the
    -- caller's pending work. In a direct SSMS batch this leaves XACT_ABORT OFF;
    -- restore the caller's setting after resolving their transaction.
    SET XACT_ABORT OFF;
    THROW 51001, 'Run this migration outside an existing transaction. Pending work is preserved; XACT_ABORT is now OFF for this batch.', 1;
END;
IF DB_NAME() <> N'FA26SE103_Dev'
    THROW 51000, 'Select FA26SE103_Dev before running this migration.', 1;

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @lockResult int;
    EXEC @lockResult = sys.sp_getapplock
        @Resource = N'FA26SE103:MF01:MonitoringSchema',
        @LockMode = N'Exclusive', @LockOwner = N'Transaction', @LockTimeout = 10000;
    IF @lockResult < 0 THROW 51002, 'Could not acquire migration lock.', 1;

    IF OBJECT_ID(N'dbo.MonitoringConfiguration', N'U') IS NULL
       OR OBJECT_ID(N'dbo.MonitoringRule', N'U') IS NULL
        THROW 51002, 'Required MF-01 baseline tables are missing.', 1;

    DECLARE @legacy bit = CASE WHEN COL_LENGTH(N'dbo.MonitoringRule', N'rule_type') IS NOT NULL THEN 1 ELSE 0 END;
    IF @legacy = 1
    BEGIN
        -- Lock the old table until commit so a concurrent writer cannot add
        -- a rule between this check and replacement.
        IF EXISTS (SELECT 1 FROM dbo.MonitoringRule WITH (TABLOCKX, HOLDLOCK))
            THROW 51003, 'Legacy MonitoringRule contains data. Stop and agree a data conversion before migration.', 1;
        IF (SELECT COUNT(*) FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.MonitoringRule')) <> 11
           OR EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.MonitoringRule')
                AND name NOT IN (N'rule_id',N'config_id',N'rule_type',N'threshold_value',N'threshold_unit',
                    N'minimum_duration_sec',N'severity',N'parameters_json',N'enabled',N'created_at',N'updated_at'))
            THROW 51004, 'Unrecognized legacy rule schema; no changes made.', 1;
        IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE referenced_object_id = OBJECT_ID(N'dbo.MonitoringRule'))
           OR EXISTS (SELECT 1 FROM sys.triggers WHERE parent_id = OBJECT_ID(N'dbo.MonitoringRule'))
           OR EXISTS (SELECT 1 FROM sys.database_permissions WHERE class = 1 AND major_id = OBJECT_ID(N'dbo.MonitoringRule'))
           OR EXISTS (SELECT 1 FROM sys.extended_properties WHERE class = 1 AND major_id = OBJECT_ID(N'dbo.MonitoringRule'))
           OR EXISTS (SELECT 1 FROM sys.sql_expression_dependencies WHERE referenced_id = OBJECT_ID(N'dbo.MonitoringRule')
                AND referencing_id <> OBJECT_ID(N'dbo.MonitoringRule')
                AND referencing_id NOT IN (SELECT object_id FROM sys.objects WHERE parent_object_id=OBJECT_ID(N'dbo.MonitoringRule')))
           OR EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.MonitoringRule')
                AND name IS NOT NULL AND name NOT IN (N'PK_MonitoringRule',N'UQ_MonitoringRule_Type',N'UQ_MonitoringRule_Config_RuleType',N'IX_MonitoringRule_ConfigId'))
           OR EXISTS (SELECT 1 FROM sys.objects WHERE parent_object_id = OBJECT_ID(N'dbo.MonitoringRule')
                AND name NOT IN (N'PK_MonitoringRule',N'UQ_MonitoringRule_Type',N'UQ_MonitoringRule_Config_RuleType',N'FK_MonitoringRule_Configuration',
                    N'DF_MonitoringRule_Id',N'DF_MonitoringRule_Severity',N'DF_MonitoringRule_Enabled',
                    N'DF_MonitoringRule_CreatedAt',N'DF_MonitoringRule_UpdatedAt',
                    N'CK_MonitoringRule_Duration',N'CK_MonitoringRule_Severity',N'CK_MonitoringRule_Parameters_JSON',N'CK_MonitoringRule_ParametersJson')
                -- V0.1 gives rule_id's NEWSEQUENTIALID default a system name.
                AND object_id NOT IN (SELECT object_id FROM sys.default_constraints
                    WHERE parent_object_id=OBJECT_ID(N'dbo.MonitoringRule') AND is_system_named=1
                        AND parent_column_id=COLUMNPROPERTY(OBJECT_ID(N'dbo.MonitoringRule'),N'rule_id','ColumnId')))
            THROW 51005, 'Legacy rule has custom metadata or dependencies. Review them before replacement.', 1;
    END;

    IF OBJECT_ID(N'dbo.IncidentType', N'U') IS NULL
    BEGIN
        CREATE TABLE dbo.IncidentType
        (
            incident_type_id uniqueidentifier NOT NULL CONSTRAINT DF_IncidentType_Id DEFAULT NEWSEQUENTIALID(),
            code nvarchar(50) NOT NULL,
            name nvarchar(100) NOT NULL,
            description nvarchar(500) NULL,
            source_type nvarchar(20) NOT NULL,
            measurement_type nvarchar(50) NULL,
            requires_before_photo bit NOT NULL CONSTRAINT DF_IncidentType_BeforePhoto DEFAULT 0,
            default_severity nvarchar(20) NOT NULL CONSTRAINT DF_IncidentType_Severity DEFAULT N'WARNING',
            status nvarchar(20) NOT NULL CONSTRAINT DF_IncidentType_Status DEFAULT N'ACTIVE',
            created_at datetime2(3) NOT NULL CONSTRAINT DF_IncidentType_CreatedAt DEFAULT SYSUTCDATETIME(),
            updated_at datetime2(3) NOT NULL CONSTRAINT DF_IncidentType_UpdatedAt DEFAULT SYSUTCDATETIME(),
            CONSTRAINT PK_IncidentType PRIMARY KEY (incident_type_id),
            CONSTRAINT UQ_IncidentType_Code UNIQUE (code),
            CONSTRAINT CK_IncidentType_Source CHECK (source_type IN (N'AI_DETECTED',N'STAFF_REPORTED')),
            CONSTRAINT CK_IncidentType_Measurement CHECK
                ((source_type = N'AI_DETECTED' AND measurement_type IS NOT NULL AND LEN(LTRIM(RTRIM(measurement_type))) > 0)
                 OR (source_type = N'STAFF_REPORTED' AND measurement_type IS NULL)),
            CONSTRAINT CK_IncidentType_Severity CHECK (default_severity IN (N'INFO',N'WARNING',N'CRITICAL')),
            CONSTRAINT CK_IncidentType_Status CHECK (status IN (N'ACTIVE',N'INACTIVE'))
        );
    END;

    IF @legacy = 1
    BEGIN
        DROP TABLE dbo.MonitoringRule;
        -- Dynamic DDL avoids binding this batch to the old table's columns.
        EXEC sys.sp_executesql N'
        CREATE TABLE dbo.MonitoringRule
        (
            rule_id uniqueidentifier NOT NULL CONSTRAINT DF_MonitoringRule_Id DEFAULT NEWSEQUENTIALID(),
            config_id uniqueidentifier NOT NULL,
            incident_type_id uniqueidentifier NOT NULL,
            warning_threshold decimal(18,4) NOT NULL,
            critical_threshold decimal(18,4) NOT NULL,
            threshold_unit nvarchar(30) NOT NULL,
            sustain_sec int NOT NULL CONSTRAINT DF_MonitoringRule_Sustain DEFAULT 30,
            cooldown_sec int NOT NULL CONSTRAINT DF_MonitoringRule_Cooldown DEFAULT 300,
            parameters_json nvarchar(max) NULL,
            enabled bit NOT NULL CONSTRAINT DF_MonitoringRule_Enabled DEFAULT 1,
            created_at datetime2(3) NOT NULL CONSTRAINT DF_MonitoringRule_CreatedAt DEFAULT SYSUTCDATETIME(),
            updated_at datetime2(3) NOT NULL CONSTRAINT DF_MonitoringRule_UpdatedAt DEFAULT SYSUTCDATETIME(),
            CONSTRAINT PK_MonitoringRule PRIMARY KEY (rule_id),
            CONSTRAINT UQ_MonitoringRule_Config_IncidentType UNIQUE (config_id, incident_type_id),
            CONSTRAINT FK_MonitoringRule_Configuration FOREIGN KEY (config_id) REFERENCES dbo.MonitoringConfiguration(config_id),
            CONSTRAINT FK_MonitoringRule_IncidentType FOREIGN KEY (incident_type_id) REFERENCES dbo.IncidentType(incident_type_id),
            CONSTRAINT CK_MonitoringRule_Thresholds CHECK (warning_threshold >= 0 AND critical_threshold > warning_threshold),
            CONSTRAINT CK_MonitoringRule_Unit CHECK (LEN(LTRIM(RTRIM(threshold_unit))) > 0),
            CONSTRAINT CK_MonitoringRule_Sustain CHECK (sustain_sec >= 0),
            CONSTRAINT CK_MonitoringRule_Cooldown CHECK (cooldown_sec >= 0),
            CONSTRAINT CK_MonitoringRule_ParametersJson CHECK (parameters_json IS NULL OR ISJSON(parameters_json) = 1)
        );
        CREATE INDEX IX_MonitoringRule_ConfigId ON dbo.MonitoringRule(config_id);
        CREATE INDEX IX_MonitoringRule_IncidentTypeId ON dbo.MonitoringRule(incident_type_id);';
    END;

    -- Reject partial/incompatible upgrades rather than silently ignoring them.
    -- SQL Server stores nvarchar max_length in bytes; -1 denotes MAX.
    DECLARE @expected TABLE (table_name sysname, column_name sysname, type_name sysname,
        max_length smallint, precision_value tinyint, scale_value tinyint, is_nullable bit);
    INSERT @expected VALUES
    (N'IncidentType',N'incident_type_id',N'uniqueidentifier',16,0,0,0),
    (N'IncidentType',N'code',N'nvarchar',100,0,0,0),
    (N'IncidentType',N'name',N'nvarchar',200,0,0,0),
    (N'IncidentType',N'description',N'nvarchar',1000,0,0,1),
    (N'IncidentType',N'source_type',N'nvarchar',40,0,0,0),
    (N'IncidentType',N'measurement_type',N'nvarchar',100,0,0,1),
    (N'IncidentType',N'requires_before_photo',N'bit',1,1,0,0),
    (N'IncidentType',N'default_severity',N'nvarchar',40,0,0,0),
    (N'IncidentType',N'status',N'nvarchar',40,0,0,0),
    (N'IncidentType',N'created_at',N'datetime2',7,23,3,0),
    (N'IncidentType',N'updated_at',N'datetime2',7,23,3,0),
    (N'MonitoringRule',N'rule_id',N'uniqueidentifier',16,0,0,0),
    (N'MonitoringRule',N'config_id',N'uniqueidentifier',16,0,0,0),
    (N'MonitoringRule',N'incident_type_id',N'uniqueidentifier',16,0,0,0),
    (N'MonitoringRule',N'warning_threshold',N'decimal',9,18,4,0),
    (N'MonitoringRule',N'critical_threshold',N'decimal',9,18,4,0),
    (N'MonitoringRule',N'threshold_unit',N'nvarchar',60,0,0,0),
    (N'MonitoringRule',N'sustain_sec',N'int',4,10,0,0),
    (N'MonitoringRule',N'cooldown_sec',N'int',4,10,0,0),
    (N'MonitoringRule',N'parameters_json',N'nvarchar',-1,0,0,1),
    (N'MonitoringRule',N'enabled',N'bit',1,1,0,0),
    (N'MonitoringRule',N'created_at',N'datetime2',7,23,3,0),
    (N'MonitoringRule',N'updated_at',N'datetime2',7,23,3,0);

    IF EXISTS (SELECT 1 FROM @expected e LEFT JOIN sys.columns c
            ON c.object_id = OBJECT_ID(N'dbo.' + e.table_name) AND c.name = e.column_name
        WHERE c.column_id IS NULL OR TYPE_NAME(c.user_type_id) <> e.type_name
           OR c.max_length <> e.max_length OR c.precision <> e.precision_value
           OR c.scale <> e.scale_value OR c.is_nullable <> e.is_nullable OR c.is_computed = 1)
       OR EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id IN (OBJECT_ID(N'dbo.IncidentType'),OBJECT_ID(N'dbo.MonitoringRule'))
            AND NOT EXISTS (SELECT 1 FROM @expected e WHERE c.object_id = OBJECT_ID(N'dbo.'+e.table_name) AND c.name = e.column_name))
        THROW 51006, 'IncidentType or MonitoringRule has an incompatible column definition.', 1;

    DECLARE @checks TABLE (table_name sysname, constraint_name sysname);
    INSERT @checks VALUES
        (N'IncidentType',N'CK_IncidentType_Source'),(N'IncidentType',N'CK_IncidentType_Measurement'),
        (N'IncidentType',N'CK_IncidentType_Severity'),(N'IncidentType',N'CK_IncidentType_Status'),
        (N'MonitoringRule',N'CK_MonitoringRule_Thresholds'),(N'MonitoringRule',N'CK_MonitoringRule_Unit'),
        (N'MonitoringRule',N'CK_MonitoringRule_Sustain'),(N'MonitoringRule',N'CK_MonitoringRule_Cooldown'),
        (N'MonitoringRule',N'CK_MonitoringRule_ParametersJson');
    IF EXISTS (SELECT 1 FROM @checks e WHERE NOT EXISTS (SELECT 1 FROM sys.check_constraints c
        WHERE c.parent_object_id = OBJECT_ID(N'dbo.'+e.table_name) AND c.name = e.constraint_name
            AND c.is_disabled = 0 AND c.is_not_trusted = 0))
        THROW 51007, 'Required enabled/trusted check constraints are missing.', 1;
    IF NOT EXISTS (SELECT 1 FROM sys.key_constraints WHERE parent_object_id = OBJECT_ID(N'dbo.IncidentType') AND name=N'PK_IncidentType' AND type=N'PK')
       OR NOT EXISTS (SELECT 1 FROM sys.key_constraints WHERE parent_object_id = OBJECT_ID(N'dbo.IncidentType') AND name=N'UQ_IncidentType_Code' AND type=N'UQ')
       OR NOT EXISTS (SELECT 1 FROM sys.key_constraints WHERE parent_object_id = OBJECT_ID(N'dbo.MonitoringRule') AND name=N'PK_MonitoringRule' AND type=N'PK')
       OR NOT EXISTS (SELECT 1 FROM sys.key_constraints WHERE parent_object_id = OBJECT_ID(N'dbo.MonitoringRule') AND name=N'UQ_MonitoringRule_Config_IncidentType' AND type=N'UQ')
       OR (SELECT COUNT(*) FROM sys.foreign_keys WHERE parent_object_id=OBJECT_ID(N'dbo.MonitoringRule')
            AND ((name=N'FK_MonitoringRule_Configuration' AND referenced_object_id=OBJECT_ID(N'dbo.MonitoringConfiguration'))
                OR (name=N'FK_MonitoringRule_IncidentType' AND referenced_object_id=OBJECT_ID(N'dbo.IncidentType')))
            AND is_disabled=0 AND is_not_trusted=0) <> 2
        THROW 51007, 'Required keys or trusted foreign keys are missing.', 1;

    -- Catalog identity uses stable codes. Inserts only: never overwrite admin
    -- edits to names, evidence flags, severity, status or timestamps on rerun.
    EXEC sys.sp_executesql N'
    DECLARE @seed TABLE (code nvarchar(50), name nvarchar(100), source_type nvarchar(20),
        measurement_type nvarchar(50), requires_before_photo bit);
    INSERT @seed VALUES
        (N''LONG_QUEUE'',N''Long Queue'',N''AI_DETECTED'',N''QUEUE_LENGTH'',0),
        (N''EXCESSIVE_WAITING_TIME'',N''Excessive Waiting Time'',N''AI_DETECTED'',N''WAITING_TIME'',0),
        (N''OVERCROWDING_CONGESTION'',N''Overcrowding / Congestion'',N''AI_DETECTED'',N''CROWD_DENSITY'',0),
        (N''CHECKOUT_CAPACITY_ISSUE'',N''Checkout Capacity Issue'',N''AI_DETECTED'',N''CHECKOUT_CAPACITY'',0),
        (N''SPILL_BROKEN_EQUIPMENT'',N''Spill / Broken Equipment'',N''STAFF_REPORTED'',NULL,1),
        (N''EQUIPMENT_MALFUNCTION'',N''Equipment Malfunction'',N''STAFF_REPORTED'',NULL,0),
        (N''PATHWAY_OBSTRUCTION'',N''Pathway Obstruction'',N''STAFF_REPORTED'',NULL,1),
        (N''CLEANLINESS_ISSUE'',N''Cleanliness Issue'',N''STAFF_REPORTED'',NULL,1),
        (N''SAFETY_HAZARD'',N''Safety Hazard'',N''STAFF_REPORTED'',NULL,1),
        (N''OTHER_OPERATIONAL_ISSUE'',N''Other Operational Issue'',N''STAFF_REPORTED'',NULL,0);
    IF EXISTS (SELECT 1 FROM @seed s JOIN dbo.IncidentType t WITH (UPDLOCK,HOLDLOCK) ON t.code=s.code
        WHERE t.source_type<>s.source_type OR ISNULL(t.measurement_type,N'''')<>ISNULL(s.measurement_type,N''''))
        THROW 51008, ''Existing baseline incident code has conflicting source or measurement; review before migration.'', 1;
    INSERT dbo.IncidentType (code,name,source_type,measurement_type,requires_before_photo)
        SELECT s.code,s.name,s.source_type,s.measurement_type,s.requires_before_photo FROM @seed s
        WHERE NOT EXISTS (SELECT 1 FROM dbo.IncidentType t WITH (UPDLOCK,HOLDLOCK) WHERE t.code=s.code);';

    COMMIT TRANSACTION;
    PRINT 'MF-01 monitoring schema ready. No zone configuration was changed or activated.';
    EXEC sys.sp_executesql N'SELECT code,name,source_type,measurement_type,requires_before_photo,default_severity,status
        FROM dbo.IncidentType ORDER BY source_type,code;';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
