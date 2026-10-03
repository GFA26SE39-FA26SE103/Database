param([string]$Server = '.\SQLEXPRESS')

$ErrorActionPreference = 'Stop'
if ($Server -notin @('.\SQLEXPRESS', 'localhost\SQLEXPRESS')) {
    throw 'This test runner is restricted to the local SQL Express instance, never the shared Dev server.'
}
$repoRoot = Split-Path $PSScriptRoot -Parent
$baseline = Get-Content -LiteralPath (Join-Path $repoRoot 'FA26SE103_Database_V0.1.sql') -Raw
$migrationPath = Join-Path $repoRoot 'migrations\20261003_01_monitoring_rules_erd_v3.sql'
$migration = if (Test-Path -LiteralPath $migrationPath) { Get-Content -LiteralPath $migrationPath -Raw } else { '' }
$assertions = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'assert-monitoring-migration.sql') -Raw
$fixture = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'monitoring-fixture.sql') -Raw
$createdDatabases = [Collections.Generic.List[string]]::new()
$testRun = [Guid]::NewGuid().ToString('N')

function Invoke-TestSql {
    param([string]$Database, [string]$Sql, [switch]$ExpectFailure)
    $output = $Sql | & sqlcmd -S $Server -d $Database -E -C -b -r 1 -l 5 -t 30 2>&1
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0 -and -not $ExpectFailure) {
        throw "SQL test failed in ${Database}:`n$($output -join "`n")"
    }
    if ($ExpectFailure) {
        return [pscustomobject]@{ ExitCode = $exitCode; Output = ($output -join "`n") }
    }
}

function New-TestDatabase {
    param([string]$Case)
    $database = "FA26SE103_MF01_Test_Monitoring_${testRun}_${Case}"
    if ($database -notmatch '^FA26SE103_MF01_Test_Monitoring_[a-f0-9]{32}_[a-z]+$') {
        throw 'Unsafe temporary database name.'
    }
    Invoke-TestSql -Database master -Sql "IF DB_ID(N'$database') IS NOT NULL THROW 52001, 'Test database already exists; refusing to use it.', 1; CREATE DATABASE [$database];"
    $createdDatabases.Add($database)
    Invoke-TestSql -Database $database -Sql ($baseline.Replace('FA26SE103', $database))
    Invoke-TestSql -Database $database -Sql $fixture
    return $database
}

function Get-TestMigration {
    param([string]$Database)
    # Only the expected database literal is retargeted. The DDL, transaction,
    # locking, seed, validation and error handling are the delivered migration.
    return $migration.Replace("DB_NAME() <> N'FA26SE103_Dev'", "DB_NAME() <> N'$Database'")
}

function Assert-SqlRejected {
    param([string]$Database, [string]$Sql, [int]$Code)
    $result = Invoke-TestSql -Database $Database -Sql $Sql -ExpectFailure
    if ($result.ExitCode -eq 0 -or $result.Output -notmatch "\b$Code\b") {
        throw "Expected SQL error $Code, received:`n$($result.Output)"
    }
}

try {
    $upgrade = New-TestDatabase -Case upgrade
    Invoke-TestSql -Database $upgrade -Sql (Get-TestMigration $upgrade)
    Invoke-TestSql -Database $upgrade -Sql "IF OBJECT_ID(N'dbo.IncidentType', N'U') IS NULL THROW 52002, 'Migration must create the IncidentType catalog.', 1;"
    Invoke-TestSql -Database $upgrade -Sql $assertions
    Write-Host 'PASS: schema, seed, preserved setup, constraints and foreign keys.'

    $nestedMigration = (Get-TestMigration $upgrade).Replace("'", "''")
    Invoke-TestSql -Database $upgrade -Sql @"
SET XACT_ABORT ON;
BEGIN TRANSACTION;
UPDATE dbo.MonitoringConfiguration SET name=N'Pending caller edit' WHERE config_id='90000000-0000-0000-0000-000000000001';
DECLARE @rejected bit=0;
BEGIN TRY
    EXEC sys.sp_executesql N'$nestedMigration';
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()=51001 SET @rejected=1;
    ELSE THROW;
END CATCH;
IF @rejected=0 THROW 52017, 'Nested transaction was not refused.', 1;
IF @@TRANCOUNT<>1 OR XACT_STATE()<>1
BEGIN
    DECLARE @guardDiagnostic nvarchar(200)=CONCAT(N'Migration damaged the caller transaction: count=',@@TRANCOUNT,N', state=',XACT_STATE());
    THROW 52018, @guardDiagnostic, 1;
END;
IF NOT EXISTS (SELECT 1 FROM dbo.MonitoringConfiguration WHERE config_id='90000000-0000-0000-0000-000000000001' AND name=N'Pending caller edit')
    THROW 52019, 'Caller pending changes were lost.', 1;
ROLLBACK TRANSACTION;
"@
    Write-Host 'PASS: nested-transaction guard preserves the caller transaction.'

    Invoke-TestSql -Database $upgrade -Sql @'
INSERT dbo.MonitoringRule (config_id, incident_type_id, warning_threshold, critical_threshold, threshold_unit)
SELECT '90000000-0000-0000-0000-000000000001', incident_type_id, 3, 5, N'PEOPLE'
FROM dbo.IncidentType WHERE code = N'LONG_QUEUE';
UPDATE dbo.IncidentType SET name = N'Local queue label', updated_at = '2026-10-03T00:00:00' WHERE code = N'LONG_QUEUE';
'@
    Invoke-TestSql -Database $upgrade -Sql (Get-TestMigration $upgrade)
    Invoke-TestSql -Database $upgrade -Sql @'
IF (SELECT COUNT(*) FROM dbo.IncidentType) <> 10 THROW 52003, 'Rerun duplicated incident types.', 1;
IF (SELECT COUNT(*) FROM dbo.MonitoringRule) <> 1 THROW 52004, 'Rerun changed existing v3 rules.', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.IncidentType WHERE code=N'LONG_QUEUE' AND name=N'Local queue label' AND updated_at='2026-10-03T00:00:00')
    THROW 52005, 'Rerun overwrote incident type edits.', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.MonitoringRule WHERE warning_threshold=3 AND critical_threshold=5 AND sustain_sec=30 AND cooldown_sec=300)
    THROW 52006, 'Rerun changed configured values or defaults.', 1;
'@
    Write-Host 'PASS: rerun preserves edited catalog and existing v3 rules.'

    $legacy = New-TestDatabase -Case legacy
    Invoke-TestSql -Database $legacy -Sql "INSERT dbo.MonitoringRule (config_id,rule_type,threshold_value) VALUES ('90000000-0000-0000-0000-000000000001',N'LEGACY_QUEUE',3);"
    Assert-SqlRejected -Database $legacy -Sql (Get-TestMigration $legacy) -Code 51003
    Invoke-TestSql -Database $legacy -Sql @'
IF COL_LENGTH(N'dbo.MonitoringRule',N'rule_type') IS NULL THROW 52007, 'Legacy schema was lost.', 1;
IF (SELECT COUNT(*) FROM dbo.MonitoringRule)<>1 THROW 52008, 'Legacy data was lost.', 1;
IF OBJECT_ID(N'dbo.IncidentType',N'U') IS NOT NULL THROW 52009, 'Rejected migration made partial changes.', 1;
'@
    Write-Host 'PASS: non-empty legacy table is refused without changes.'

    $custom = New-TestDatabase -Case custom
    Invoke-TestSql -Database $custom -Sql 'CREATE INDEX IX_CustomRule ON dbo.MonitoringRule(enabled);'
    Assert-SqlRejected -Database $custom -Sql (Get-TestMigration $custom) -Code 51005
    Invoke-TestSql -Database $custom -Sql "IF COL_LENGTH(N'dbo.MonitoringRule',N'rule_type') IS NULL OR OBJECT_ID(N'dbo.IncidentType',N'U') IS NOT NULL THROW 52015, 'Custom legacy schema was changed.', 1;"
    Write-Host 'PASS: custom legacy metadata is refused without changes.'

    $partial = New-TestDatabase -Case partial
    Invoke-TestSql -Database $partial -Sql (Get-TestMigration $partial)
    Invoke-TestSql -Database $partial -Sql 'ALTER TABLE dbo.MonitoringRule DROP CONSTRAINT CK_MonitoringRule_Cooldown;'
    Assert-SqlRejected -Database $partial -Sql (Get-TestMigration $partial) -Code 51007
    Invoke-TestSql -Database $partial -Sql "IF (SELECT COUNT(*) FROM dbo.IncidentType)<>10 THROW 52016, 'Partial-schema rejection changed catalog.', 1;"
    Write-Host 'PASS: rerun refuses an incomplete v3 constraint set.'

    $dev = New-TestDatabase -Case dev
    # Exercise the named-constraint variant observed on Dev as well as V0.1.
    Invoke-TestSql -Database $dev -Sql @'
EXEC sys.sp_rename N'dbo.UQ_MonitoringRule_Type', N'UQ_MonitoringRule_Config_RuleType', N'OBJECT';
EXEC sys.sp_rename N'dbo.CK_MonitoringRule_Parameters_JSON', N'CK_MonitoringRule_ParametersJson', N'OBJECT';
DECLARE @default sysname=(SELECT name FROM sys.default_constraints WHERE parent_object_id=OBJECT_ID(N'dbo.MonitoringRule') AND is_system_named=1);
DECLARE @dropDefault nvarchar(max)=N'ALTER TABLE dbo.MonitoringRule DROP CONSTRAINT '+QUOTENAME(@default);
EXEC sys.sp_executesql @dropDefault;
ALTER TABLE dbo.MonitoringRule ADD CONSTRAINT DF_MonitoringRule_Id DEFAULT NEWSEQUENTIALID() FOR rule_id;
'@
    Invoke-TestSql -Database $dev -Sql (Get-TestMigration $dev)
    Invoke-TestSql -Database $dev -Sql $assertions
    Write-Host 'PASS: observed Dev legacy constraint naming is supported.'

    $wrong = New-TestDatabase -Case wrong
    Assert-SqlRejected -Database $wrong -Sql $migration -Code 51000
    Invoke-TestSql -Database $wrong -Sql "IF OBJECT_ID(N'dbo.IncidentType',N'U') IS NOT NULL THROW 52010, 'Wrong-target guard failed.', 1;"
    Write-Host 'PASS: unmodified migration refuses a database other than FA26SE103_Dev.'

    $rollback = New-TestDatabase -Case rollback
    # Force an error after DDL by installing a trigger on the catalog. The
    # migration must roll back both catalog inserts and rule table replacement.
    $catalogMatch = [regex]::Match($migration, '(?s)CREATE TABLE dbo\.IncidentType\s*\(.*?\n\s*\);')
    if (-not $catalogMatch.Success) { throw 'Catalog DDL is not available for the rollback fixture.' }
    Invoke-TestSql -Database $rollback -Sql $catalogMatch.Value
    Invoke-TestSql -Database $rollback -Sql "CREATE TRIGGER dbo.TestRejectIncidentSeed ON dbo.IncidentType AFTER INSERT AS THROW 52011, 'Controlled seed failure for rollback test.', 1;"
    Assert-SqlRejected -Database $rollback -Sql (Get-TestMigration $rollback) -Code 52011
    Invoke-TestSql -Database $rollback -Sql @'
IF COL_LENGTH(N'dbo.MonitoringRule',N'rule_type') IS NULL THROW 52012, 'DDL was not rolled back.', 1;
IF COL_LENGTH(N'dbo.MonitoringRule',N'warning_threshold') IS NOT NULL THROW 52013, 'Partial new rule schema remains.', 1;
IF (SELECT COUNT(*) FROM dbo.IncidentType)<>0 THROW 52014, 'Partial seed remains after rollback.', 1;
'@
    Write-Host 'PASS: failure after DDL rolls back the schema and seed.'
    Write-Host 'All monitoring migration scenarios passed.'
} finally {
    foreach ($database in $createdDatabases) {
        if ($database -notmatch '^FA26SE103_MF01_Test_Monitoring_[a-f0-9]{32}_[a-z]+$') { throw 'Refusing unsafe test cleanup.' }
        Invoke-TestSql -Database master -Sql "DROP DATABASE [$database];"
        Write-Host "Removed isolated test database $database."
    }
}
