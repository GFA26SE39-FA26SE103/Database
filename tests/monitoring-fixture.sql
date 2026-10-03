SET NOCOUNT ON;
INSERT dbo.UserAccount (user_id,role_id,email,password_hash,full_name)
SELECT '10000000-0000-0000-0000-000000000001',role_id,N'migration@example.test',N'test-fixture-hash',N'Migration test'
FROM dbo.Role WHERE name=N'ADMIN';
INSERT dbo.Supermarket (supermarket_id,code,name) VALUES ('20000000-0000-0000-0000-000000000001',N'TEST',N'Preserve supermarket');
INSERT dbo.Floor (floor_id,supermarket_id,floor_number,name)
VALUES ('30000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001',1,N'Preserve floor');
INSERT dbo.Zone (zone_id,floor_id,code,name,map_polygon)
VALUES ('40000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001',N'QUEUE',N'Preserve zone',N'[{"x":0,"y":0},{"x":1,"y":0},{"x":0,"y":1}]');
INSERT dbo.Camera (camera_id,floor_id,code,name,status)
VALUES ('50000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001',N'CAM-TEST',N'Preserve camera',N'ACTIVE');
INSERT dbo.CameraConnection (camera_id,source_type,protocol,stream_uri,is_enabled,last_test_result)
VALUES ('50000000-0000-0000-0000-000000000001',N'DEMO',N'HTTP',N'demo://camera/main',1,N'SUCCESS');
INSERT dbo.CameraZoneMapping (camera_id,zone_id,roi_polygon)
VALUES ('50000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001',N'[{"x":0.1,"y":0.1},{"x":0.8,"y":0.1},{"x":0.1,"y":0.8}]');
INSERT dbo.MonitoringConfiguration (config_id,zone_id,name,confidence_threshold,created_by_user_id,updated_at)
VALUES ('90000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001',N'Preserve draft',0.6500,'10000000-0000-0000-0000-000000000001','2026-10-01T00:00:00');
