/* ============================================================
   FA26SE103 - AI-Powered Smart Supermarket Operations
   MF-01: Setup & System Configuration
   Database: Microsoft SQL Server
   ============================================================ */

IF DB_ID('FA26SE103') IS NULL
BEGIN
    CREATE DATABASE FA26SE103;
END;
GO

USE FA26SE103;
GO

/* 1. ROLE */
CREATE TABLE dbo.Role
(
    role_id UNIQUEIDENTIFIER NOT NULL
        CONSTRAINT PK_Role PRIMARY KEY
        DEFAULT NEWSEQUENTIALID(),
    name NVARCHAR(50) NOT NULL,
    description NVARCHAR(255) NULL,
    created_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_Role_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT UQ_Role_Name UNIQUE (name)
);
GO

/* 2. USER ACCOUNT */
CREATE TABLE dbo.UserAccount
(
    user_id UNIQUEIDENTIFIER NOT NULL
        CONSTRAINT PK_UserAccount PRIMARY KEY
        DEFAULT NEWSEQUENTIALID(),
    role_id UNIQUEIDENTIFIER NOT NULL,
    email NVARCHAR(255) NOT NULL,
    password_hash NVARCHAR(500) NOT NULL,
    full_name NVARCHAR(150) NOT NULL,
    status NVARCHAR(20) NOT NULL
        CONSTRAINT DF_UserAccount_Status DEFAULT 'PENDING',
    reviewed_by_user_id UNIQUEIDENTIFIER NULL,
    reviewed_at DATETIME2(3) NULL,
    created_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_UserAccount_CreatedAt DEFAULT SYSUTCDATETIME(),
    updated_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_UserAccount_UpdatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT UQ_UserAccount_Email UNIQUE (email),
    CONSTRAINT CK_UserAccount_Status
        CHECK (status IN ('PENDING', 'ACTIVE', 'DISABLED')),
    CONSTRAINT FK_UserAccount_Role
        FOREIGN KEY (role_id) REFERENCES dbo.Role(role_id),
    CONSTRAINT FK_UserAccount_ReviewedBy
        FOREIGN KEY (reviewed_by_user_id) REFERENCES dbo.UserAccount(user_id)
);
GO

/* 3. SUPERMARKET */
CREATE TABLE dbo.Supermarket
(
    supermarket_id UNIQUEIDENTIFIER NOT NULL
        CONSTRAINT PK_Supermarket PRIMARY KEY
        DEFAULT NEWSEQUENTIALID(),
    code NVARCHAR(50) NOT NULL,
    name NVARCHAR(150) NOT NULL,
    address NVARCHAR(500) NULL,
    status NVARCHAR(20) NOT NULL
        CONSTRAINT DF_Supermarket_Status DEFAULT 'ACTIVE',
    created_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_Supermarket_CreatedAt DEFAULT SYSUTCDATETIME(),
    updated_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_Supermarket_UpdatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT UQ_Supermarket_Code UNIQUE (code),
    CONSTRAINT CK_Supermarket_Status
        CHECK (status IN ('ACTIVE', 'INACTIVE'))
);
GO

/* 4. FLOOR */
CREATE TABLE dbo.Floor
(
    floor_id UNIQUEIDENTIFIER NOT NULL
        CONSTRAINT PK_Floor PRIMARY KEY
        DEFAULT NEWSEQUENTIALID(),
    supermarket_id UNIQUEIDENTIFIER NOT NULL,
    floor_number INT NOT NULL,
    name NVARCHAR(100) NOT NULL,
    map_asset_url NVARCHAR(1000) NULL,
    map_width INT NULL,
    map_height INT NULL,
    created_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_Floor_CreatedAt DEFAULT SYSUTCDATETIME(),
    updated_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_Floor_UpdatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_Floor_Supermarket
        FOREIGN KEY (supermarket_id) REFERENCES dbo.Supermarket(supermarket_id),
    CONSTRAINT UQ_Floor_Number UNIQUE (supermarket_id, floor_number),
    CONSTRAINT CK_Floor_MapSize
        CHECK ((map_width IS NULL AND map_height IS NULL)
            OR (map_width > 0 AND map_height > 0))
);
GO

/* 5. ZONE */
CREATE TABLE dbo.Zone
(
    zone_id UNIQUEIDENTIFIER NOT NULL
        CONSTRAINT PK_Zone PRIMARY KEY
        DEFAULT NEWSEQUENTIALID(),
    floor_id UNIQUEIDENTIFIER NOT NULL,
    code NVARCHAR(50) NOT NULL,
    name NVARCHAR(100) NOT NULL,
    zone_type NVARCHAR(50) NULL,
    map_polygon NVARCHAR(MAX) NOT NULL,
    status NVARCHAR(20) NOT NULL
        CONSTRAINT DF_Zone_Status DEFAULT 'ACTIVE',
    created_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_Zone_CreatedAt DEFAULT SYSUTCDATETIME(),
    updated_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_Zone_UpdatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_Zone_Floor
        FOREIGN KEY (floor_id) REFERENCES dbo.Floor(floor_id),
    CONSTRAINT UQ_Zone_Code UNIQUE (floor_id, code),
    CONSTRAINT CK_Zone_MapPolygon_JSON CHECK (ISJSON(map_polygon) = 1),
    CONSTRAINT CK_Zone_Status CHECK (status IN ('ACTIVE', 'INACTIVE'))
);
GO

/* 6. CAMERA */
CREATE TABLE dbo.Camera
(
    camera_id UNIQUEIDENTIFIER NOT NULL
        CONSTRAINT PK_Camera PRIMARY KEY
        DEFAULT NEWSEQUENTIALID(),
    floor_id UNIQUEIDENTIFIER NOT NULL,
    code NVARCHAR(50) NOT NULL,
    name NVARCHAR(100) NOT NULL,
    manufacturer NVARCHAR(100) NULL,
    model NVARCHAR(100) NULL,
    serial_number NVARCHAR(150) NULL,
    installed_at DATETIME2(3) NULL,
    warranty_expires_at DATETIME2(3) NULL,
    map_x DECIMAL(9,6) NULL,
    map_y DECIMAL(9,6) NULL,
    map_rotation_deg DECIMAL(6,2) NULL,
    status NVARCHAR(20) NOT NULL
        CONSTRAINT DF_Camera_Status DEFAULT 'INACTIVE',
    health_status NVARCHAR(20) NOT NULL
        CONSTRAINT DF_Camera_HealthStatus DEFAULT 'UNKNOWN',
    last_seen_at DATETIME2(3) NULL,
    created_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_Camera_CreatedAt DEFAULT SYSUTCDATETIME(),
    updated_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_Camera_UpdatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_Camera_Floor
        FOREIGN KEY (floor_id) REFERENCES dbo.Floor(floor_id),
    CONSTRAINT UQ_Camera_Code UNIQUE (code),
    CONSTRAINT CK_Camera_Status
        CHECK (status IN ('ACTIVE', 'INACTIVE', 'DISABLED')),
    CONSTRAINT CK_Camera_HealthStatus
        CHECK (health_status IN ('UNKNOWN', 'ONLINE', 'OFFLINE', 'ERROR')),
    CONSTRAINT CK_Camera_MapX
        CHECK (map_x IS NULL OR map_x BETWEEN 0 AND 1),
    CONSTRAINT CK_Camera_MapY
        CHECK (map_y IS NULL OR map_y BETWEEN 0 AND 1),
    CONSTRAINT CK_Camera_Rotation
        CHECK (map_rotation_deg IS NULL
            OR (map_rotation_deg >= 0 AND map_rotation_deg < 360))
);
GO

/* 7. CAMERA CONNECTION */
CREATE TABLE dbo.CameraConnection
(
    connection_id UNIQUEIDENTIFIER NOT NULL
        CONSTRAINT PK_CameraConnection PRIMARY KEY
        DEFAULT NEWSEQUENTIALID(),
    camera_id UNIQUEIDENTIFIER NOT NULL,
    source_type NVARCHAR(20) NOT NULL,
    protocol NVARCHAR(20) NOT NULL,
    stream_uri NVARCHAR(1000) NOT NULL,
    snapshot_uri NVARCHAR(1000) NULL,
    username NVARCHAR(150) NULL,
    credential_secret_ref NVARCHAR(500) NULL,
    is_enabled BIT NOT NULL
        CONSTRAINT DF_CameraConnection_IsEnabled DEFAULT 1,
    last_tested_at DATETIME2(3) NULL,
    last_test_result NVARCHAR(20) NULL,
    last_test_message NVARCHAR(500) NULL,
    created_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_CameraConnection_CreatedAt DEFAULT SYSUTCDATETIME(),
    updated_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_CameraConnection_UpdatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_CameraConnection_Camera
        FOREIGN KEY (camera_id) REFERENCES dbo.Camera(camera_id),
    CONSTRAINT UQ_CameraConnection_Camera UNIQUE (camera_id),
    CONSTRAINT CK_CameraConnection_SourceType
        CHECK (source_type IN ('LIVE', 'RECORDED', 'DEMO')),
    CONSTRAINT CK_CameraConnection_Protocol
        CHECK (protocol IN ('RTSP', 'HTTP', 'HLS', 'WEBRTC', 'FILE')),
    CONSTRAINT CK_CameraConnection_TestResult
        CHECK (last_test_result IS NULL
            OR last_test_result IN ('SUCCESS', 'FAILED'))
);
GO

/* 8. CAMERA - ZONE MAPPING */
CREATE TABLE dbo.CameraZoneMapping
(
    camera_zone_id UNIQUEIDENTIFIER NOT NULL
        CONSTRAINT PK_CameraZoneMapping PRIMARY KEY
        DEFAULT NEWSEQUENTIALID(),
    camera_id UNIQUEIDENTIFIER NOT NULL,
    zone_id UNIQUEIDENTIFIER NOT NULL,
    roi_polygon NVARCHAR(MAX) NOT NULL,
    status NVARCHAR(20) NOT NULL
        CONSTRAINT DF_CameraZoneMapping_Status DEFAULT 'ACTIVE',
    created_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_CameraZoneMapping_CreatedAt DEFAULT SYSUTCDATETIME(),
    updated_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_CameraZoneMapping_UpdatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_CameraZoneMapping_Camera
        FOREIGN KEY (camera_id) REFERENCES dbo.Camera(camera_id),
    CONSTRAINT FK_CameraZoneMapping_Zone
        FOREIGN KEY (zone_id) REFERENCES dbo.Zone(zone_id),
    CONSTRAINT UQ_CameraZoneMapping UNIQUE (camera_id, zone_id),
    CONSTRAINT CK_CameraZoneMapping_ROI_JSON CHECK (ISJSON(roi_polygon) = 1),
    CONSTRAINT CK_CameraZoneMapping_Status
        CHECK (status IN ('ACTIVE', 'INACTIVE'))
);
GO

/* 9. MONITORING CONFIGURATION */
CREATE TABLE dbo.MonitoringConfiguration
(
    config_id UNIQUEIDENTIFIER NOT NULL
        CONSTRAINT PK_MonitoringConfiguration PRIMARY KEY
        DEFAULT NEWSEQUENTIALID(),
    zone_id UNIQUEIDENTIFIER NOT NULL,
    name NVARCHAR(100) NOT NULL,
    confidence_threshold DECIMAL(5,4) NOT NULL
        CONSTRAINT DF_MonitoringConfiguration_Confidence DEFAULT 0.5000,
    status NVARCHAR(20) NOT NULL
        CONSTRAINT DF_MonitoringConfiguration_Status DEFAULT 'DRAFT',
    created_by_user_id UNIQUEIDENTIFIER NOT NULL,
    created_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_MonitoringConfiguration_CreatedAt DEFAULT SYSUTCDATETIME(),
    updated_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_MonitoringConfiguration_UpdatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_MonitoringConfiguration_Zone
        FOREIGN KEY (zone_id) REFERENCES dbo.Zone(zone_id),
    CONSTRAINT FK_MonitoringConfiguration_CreatedBy
        FOREIGN KEY (created_by_user_id) REFERENCES dbo.UserAccount(user_id),
    CONSTRAINT UQ_MonitoringConfiguration_Zone UNIQUE (zone_id),
    CONSTRAINT CK_MonitoringConfiguration_Confidence
        CHECK (confidence_threshold >= 0 AND confidence_threshold <= 1),
    CONSTRAINT CK_MonitoringConfiguration_Status
        CHECK (status IN ('DRAFT', 'ACTIVE', 'INACTIVE'))
);
GO

/* 10. MONITORING RULE */
CREATE TABLE dbo.MonitoringRule
(
    rule_id UNIQUEIDENTIFIER NOT NULL
        CONSTRAINT PK_MonitoringRule PRIMARY KEY
        DEFAULT NEWSEQUENTIALID(),
    config_id UNIQUEIDENTIFIER NOT NULL,
    rule_type NVARCHAR(50) NOT NULL,
    threshold_value DECIMAL(18,4) NULL,
    threshold_unit NVARCHAR(30) NULL,
    minimum_duration_sec INT NULL,
    severity NVARCHAR(20) NOT NULL
        CONSTRAINT DF_MonitoringRule_Severity DEFAULT 'MEDIUM',
    parameters_json NVARCHAR(MAX) NULL,
    enabled BIT NOT NULL
        CONSTRAINT DF_MonitoringRule_Enabled DEFAULT 1,
    created_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_MonitoringRule_CreatedAt DEFAULT SYSUTCDATETIME(),
    updated_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_MonitoringRule_UpdatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_MonitoringRule_Configuration
        FOREIGN KEY (config_id) REFERENCES dbo.MonitoringConfiguration(config_id),
    CONSTRAINT UQ_MonitoringRule_Type UNIQUE (config_id, rule_type),
    CONSTRAINT CK_MonitoringRule_Duration
        CHECK (minimum_duration_sec IS NULL OR minimum_duration_sec >= 0),
    CONSTRAINT CK_MonitoringRule_Severity
        CHECK (severity IN ('INFO', 'LOW', 'MEDIUM', 'HIGH', 'CRITICAL')),
    CONSTRAINT CK_MonitoringRule_Parameters_JSON
        CHECK (parameters_json IS NULL OR ISJSON(parameters_json) = 1)
);
GO

/* 11. CAMERA HEALTH EVENT */
CREATE TABLE dbo.CameraHealthEvent
(
    health_event_id UNIQUEIDENTIFIER NOT NULL
        CONSTRAINT PK_CameraHealthEvent PRIMARY KEY
        DEFAULT NEWSEQUENTIALID(),
    camera_id UNIQUEIDENTIFIER NOT NULL,
    event_type NVARCHAR(50) NOT NULL,
    status NVARCHAR(20) NOT NULL
        CONSTRAINT DF_CameraHealthEvent_Status DEFAULT 'OPEN',
    detected_at DATETIME2(3) NOT NULL
        CONSTRAINT DF_CameraHealthEvent_DetectedAt DEFAULT SYSUTCDATETIME(),
    investigated_by_user_id UNIQUEIDENTIFIER NULL,
    investigated_at DATETIME2(3) NULL,
    resolved_at DATETIME2(3) NULL,
    resolution_note NVARCHAR(1000) NULL,
    CONSTRAINT FK_CameraHealthEvent_Camera
        FOREIGN KEY (camera_id) REFERENCES dbo.Camera(camera_id),
    CONSTRAINT FK_CameraHealthEvent_Investigator
        FOREIGN KEY (investigated_by_user_id) REFERENCES dbo.UserAccount(user_id),
    CONSTRAINT CK_CameraHealthEvent_Status
        CHECK (status IN ('OPEN', 'INVESTIGATING', 'RESOLVED'))
);
GO

/* INDEXES */
CREATE INDEX IX_UserAccount_RoleId ON dbo.UserAccount(role_id);
GO
CREATE INDEX IX_Floor_SupermarketId ON dbo.Floor(supermarket_id);
GO
CREATE INDEX IX_Zone_FloorId ON dbo.Zone(floor_id);
GO
CREATE INDEX IX_Camera_FloorId ON dbo.Camera(floor_id);
GO
CREATE INDEX IX_Camera_Status ON dbo.Camera(status);
GO
CREATE INDEX IX_Camera_HealthStatus ON dbo.Camera(health_status);
GO
CREATE INDEX IX_CameraZoneMapping_ZoneId ON dbo.CameraZoneMapping(zone_id);
GO
CREATE INDEX IX_MonitoringRule_ConfigId ON dbo.MonitoringRule(config_id);
GO
CREATE INDEX IX_CameraHealthEvent_Camera_DetectedAt
    ON dbo.CameraHealthEvent(camera_id, detected_at DESC);
GO
CREATE INDEX IX_CameraHealthEvent_Status ON dbo.CameraHealthEvent(status);
GO

/* DEFAULT ROLES */
INSERT INTO dbo.Role (name, description)
VALUES
    ('ADMIN', 'System administrator'),
    ('OPERATOR', 'Supermarket operations monitoring operator'),
    ('MANAGER', 'Supermarket operations manager'),
    ('STAFF', 'Operational staff member');
GO
