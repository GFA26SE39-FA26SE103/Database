SET NOCOUNT ON;
IF (SELECT COUNT(*) FROM dbo.IncidentType)<>10 THROW 52100, 'Expected ten baseline incident types.', 1;
IF (SELECT COUNT(*) FROM dbo.IncidentType WHERE source_type=N'AI_DETECTED' AND measurement_type IS NOT NULL)<>4
    THROW 52101, 'Expected four AI measurement-backed types.', 1;
IF (SELECT COUNT(*) FROM dbo.IncidentType WHERE source_type=N'STAFF_REPORTED' AND measurement_type IS NULL)<>6
    THROW 52102, 'Expected six staff-report-only types.', 1;
IF COL_LENGTH(N'dbo.MonitoringRule',N'rule_type') IS NOT NULL OR COL_LENGTH(N'dbo.MonitoringRule',N'severity') IS NOT NULL
    THROW 52103, 'Obsolete rule columns remain.', 1;
IF COL_LENGTH(N'dbo.IncidentType',N'requires_operator_review') IS NOT NULL
    THROW 52104, 'Unapproved review flag was introduced.', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.MonitoringConfiguration WHERE name=N'Preserve draft' AND confidence_threshold=0.6500 AND status=N'DRAFT' AND updated_at='2026-10-01T00:00:00')
    THROW 52105, 'Existing monitoring configuration was changed.', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.Zone WHERE name=N'Preserve zone' AND map_polygon=N'[{"x":0,"y":0},{"x":1,"y":0},{"x":0,"y":1}]')
    THROW 52106, 'Zone geometry changed.', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.Camera WHERE code=N'CAM-TEST' AND status=N'ACTIVE') THROW 52107, 'Camera changed.', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.CameraConnection WHERE stream_uri=N'demo://camera/main' AND is_enabled=1 AND last_test_result=N'SUCCESS')
    THROW 52108, 'Connection changed.', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.CameraZoneMapping WHERE roi_polygon=N'[{"x":0.1,"y":0.1},{"x":0.8,"y":0.1},{"x":0.1,"y":0.8}]')
    THROW 52109, 'Camera ROI changed.', 1;

DECLARE @config uniqueidentifier='90000000-0000-0000-0000-000000000001';
DECLARE @type uniqueidentifier=(SELECT incident_type_id FROM dbo.IncidentType WHERE code=N'LONG_QUEUE');
DECLARE @rejected bit;
-- Each invalid write exercises SQL Server constraints, not source text.
SET @rejected=0;
BEGIN TRY
    INSERT dbo.MonitoringRule (config_id,incident_type_id,warning_threshold,critical_threshold,threshold_unit) VALUES (@config,@type,5,3,N'PEOPLE');
END TRY BEGIN CATCH IF ERROR_NUMBER()=547 SET @rejected=1; ELSE THROW; END CATCH;
IF @rejected=0 THROW 52110, 'Reversed thresholds were accepted.', 1;
SET @rejected=0;
BEGIN TRY
    INSERT dbo.MonitoringRule (config_id,incident_type_id,warning_threshold,critical_threshold,threshold_unit) VALUES (@config,@type,3,3,N'PEOPLE');
END TRY BEGIN CATCH IF ERROR_NUMBER()=547 SET @rejected=1; ELSE THROW; END CATCH;
IF @rejected=0 THROW 52111, 'Equal thresholds were accepted.', 1;
SET @rejected=0;
BEGIN TRY
    INSERT dbo.MonitoringRule (config_id,incident_type_id,warning_threshold,critical_threshold,threshold_unit,sustain_sec) VALUES (@config,@type,3,5,N'PEOPLE',-1);
END TRY BEGIN CATCH IF ERROR_NUMBER()=547 SET @rejected=1; ELSE THROW; END CATCH;
IF @rejected=0 THROW 52112, 'Negative sustain was accepted.', 1;
SET @rejected=0;
BEGIN TRY
    INSERT dbo.MonitoringRule (config_id,incident_type_id,warning_threshold,critical_threshold,threshold_unit,cooldown_sec) VALUES (@config,@type,3,5,N'PEOPLE',-1);
END TRY BEGIN CATCH IF ERROR_NUMBER()=547 SET @rejected=1; ELSE THROW; END CATCH;
IF @rejected=0 THROW 52113, 'Negative cooldown was accepted.', 1;
SET @rejected=0;
BEGIN TRY
    INSERT dbo.MonitoringRule (config_id,incident_type_id,warning_threshold,critical_threshold,threshold_unit,parameters_json) VALUES (@config,@type,3,5,N'PEOPLE',N'not-json');
END TRY BEGIN CATCH IF ERROR_NUMBER()=547 SET @rejected=1; ELSE THROW; END CATCH;
IF @rejected=0 THROW 52114, 'Invalid JSON was accepted.', 1;
SET @rejected=0;
BEGIN TRY
    INSERT dbo.MonitoringRule (config_id,incident_type_id,warning_threshold,critical_threshold,threshold_unit) VALUES (@config,NEWID(),3,5,N'PEOPLE');
END TRY BEGIN CATCH IF ERROR_NUMBER()=547 SET @rejected=1; ELSE THROW; END CATCH;
IF @rejected=0 THROW 52115, 'Missing incident type was accepted.', 1;
SET @rejected=0;
BEGIN TRY
    INSERT dbo.MonitoringRule (config_id,incident_type_id,warning_threshold,critical_threshold,threshold_unit) VALUES (NEWID(),@type,3,5,N'PEOPLE');
END TRY BEGIN CATCH IF ERROR_NUMBER()=547 SET @rejected=1; ELSE THROW; END CATCH;
IF @rejected=0 THROW 52116, 'Missing configuration was accepted.', 1;
DECLARE @rule uniqueidentifier=NEWID();
INSERT dbo.MonitoringRule (rule_id,config_id,incident_type_id,warning_threshold,critical_threshold,threshold_unit) VALUES (@rule,@config,@type,3,5,N'PEOPLE');
IF NOT EXISTS (SELECT 1 FROM dbo.MonitoringRule WHERE rule_id=@rule AND sustain_sec=30 AND cooldown_sec=300 AND enabled=1)
    THROW 52117, 'Rule defaults differ from the agreed baseline.', 1;
SET @rejected=0;
BEGIN TRY
    INSERT dbo.MonitoringRule (config_id,incident_type_id,warning_threshold,critical_threshold,threshold_unit) VALUES (@config,@type,4,6,N'PEOPLE');
END TRY BEGIN CATCH IF ERROR_NUMBER() IN (2601,2627) SET @rejected=1; ELSE THROW; END CATCH;
IF @rejected=0 THROW 52118, 'Duplicate incident type rule was accepted.', 1;
DELETE dbo.MonitoringRule WHERE rule_id=@rule;
SET @rejected=0;
BEGIN TRY
    INSERT dbo.IncidentType (code,name,source_type,measurement_type,default_severity) VALUES (N'TEST_INVALID',N'Test',N'AI_DETECTED',NULL,N'WARNING');
END TRY BEGIN CATCH IF ERROR_NUMBER()=547 SET @rejected=1; ELSE THROW; END CATCH;
IF @rejected=0 THROW 52119, 'AI type without a measurement was accepted.', 1;
