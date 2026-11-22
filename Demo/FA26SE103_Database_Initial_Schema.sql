-- FA26SE103 schema reset. Run against the user database selected in your SQL client.
-- WARNING: Deletes ALL user tables and their data in that database before recreating this schema.
-- Recreates schema, reference catalogs/policies, and the Defense 1.1 demo dataset.
-- After success, the results show the demo dates and fixed application logins for this demo.
-- Camera streams, floor-plan uploads, and mobile push registration need the running application.
-- Current Backend still expects legacy nullable columns/index names; checks below forbid their obsolete Incident paths.
-- Run as one script in one SQL Server session. Verify the selected database before execution.
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
IF DB_NAME() IN (N'master',N'model',N'msdb',N'tempdb')
BEGIN
    RAISERROR(N'Select a user database; system databases cannot be reset.',16,1);
    SET NOEXEC ON;
END
GO
-- Remove foreign keys first so tables can be dropped regardless of dependency order.
BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @dropSql nvarchar(max);
    SELECT @dropSql = STRING_AGG(CONVERT(nvarchar(max),
        N'ALTER TABLE ' + QUOTENAME(OBJECT_SCHEMA_NAME(parent_object_id)) + N'.' + QUOTENAME(OBJECT_NAME(parent_object_id))
        + N' DROP CONSTRAINT ' + QUOTENAME(name) + N';'), CHAR(10))
    FROM sys.foreign_keys
    WHERE parent_object_id IN (SELECT object_id FROM sys.tables WHERE is_ms_shipped = 0);
    IF @dropSql IS NOT NULL EXEC sys.sp_executesql @dropSql;

    SELECT @dropSql = STRING_AGG(CONVERT(nvarchar(max),
        N'DROP TABLE ' + QUOTENAME(SCHEMA_NAME(schema_id)) + N'.' + QUOTENAME(name) + N';'), CHAR(10))
    FROM sys.tables WHERE is_ms_shipped = 0;
    IF @dropSql IS NOT NULL EXEC sys.sp_executesql @dropSql;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    DECLARE @resetError nvarchar(2048) = ERROR_MESSAGE();
    RAISERROR(N'Table reset failed: %s',16,1,@resetError);
    SET NOEXEC ON;
END CATCH;
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[AuditLog](
	[audit_log_id] [uniqueidentifier] NOT NULL,
	[user_id] [uniqueidentifier] NULL,
	[action] [nvarchar](100) NOT NULL,
	[entity_type] [nvarchar](100) NOT NULL,
	[entity_id] [uniqueidentifier] NULL,
	[old_values_json] [nvarchar](max) NULL,
	[new_values_json] [nvarchar](max) NULL,
	[reason] [nvarchar](2000) NULL,
	[ip_address] [nvarchar](45) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[result_status] [nvarchar](40) NULL,
 CONSTRAINT [PK_AuditLog] PRIMARY KEY CLUSTERED
(
	[audit_log_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Camera](
	[camera_id] [uniqueidentifier] NOT NULL,
	[floor_id] [uniqueidentifier] NOT NULL,
	[code] [nvarchar](50) NOT NULL,
	[name] [nvarchar](100) NOT NULL,
	[manufacturer] [nvarchar](100) NULL,
	[model] [nvarchar](100) NULL,
	[serial_number] [nvarchar](150) NULL,
	[installed_at] [datetime2](3) NULL,
	[warranty_expires_at] [datetime2](3) NULL,
	[map_x] [decimal](9, 6) NULL,
	[map_y] [decimal](9, 6) NULL,
	[map_rotation_deg] [decimal](6, 2) NULL,
	[status] [nvarchar](20) NOT NULL,
	[health_status] [nvarchar](20) NOT NULL,
	[last_seen_at] [datetime2](3) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
	[last_maintenance_at] [datetime2](3) NULL,
	[last_maintenance_note] [nvarchar](1000) NULL,
 CONSTRAINT [PK_Camera] PRIMARY KEY CLUSTERED
(
	[camera_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_Camera_Code] UNIQUE NONCLUSTERED
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[CameraCheckoutMapping](
	[mapping_id] [uniqueidentifier] NOT NULL,
	[camera_id] [uniqueidentifier] NOT NULL,
	[checkout_counter_id] [uniqueidentifier] NOT NULL,
	[lane_roi] [nvarchar](max) NOT NULL,
	[staff_roi] [nvarchar](max) NOT NULL,
	[is_enabled] [bit] NOT NULL,
	[is_queue_source] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
	[service_roi] [nvarchar](max) NULL,
 CONSTRAINT [PK_CameraCheckoutMapping] PRIMARY KEY CLUSTERED
(
	[mapping_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_CameraCheckoutMapping_Camera_Counter] UNIQUE NONCLUSTERED
(
	[camera_id] ASC,
	[checkout_counter_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[CameraConnection](
	[connection_id] [uniqueidentifier] NOT NULL,
	[camera_id] [uniqueidentifier] NOT NULL,
	[source_type] [nvarchar](20) NOT NULL,
	[protocol] [nvarchar](20) NOT NULL,
	[stream_uri] [nvarchar](1000) NOT NULL,
	[snapshot_uri] [nvarchar](1000) NULL,
	[username] [nvarchar](150) NULL,
	[credential_secret_ref] [nvarchar](500) NULL,
	[is_enabled] [bit] NOT NULL,
	[last_tested_at] [datetime2](3) NULL,
	[last_test_result] [nvarchar](20) NULL,
	[last_test_message] [nvarchar](500) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_CameraConnection] PRIMARY KEY CLUSTERED
(
	[connection_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_CameraConnection_Camera] UNIQUE NONCLUSTERED
(
	[camera_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[CameraHealthEvent](
	[health_event_id] [uniqueidentifier] NOT NULL,
	[camera_id] [uniqueidentifier] NOT NULL,
	[event_type] [nvarchar](50) NOT NULL,
	[status] [nvarchar](20) NOT NULL,
	[detected_at] [datetime2](3) NOT NULL,
	[investigated_by_user_id] [uniqueidentifier] NULL,
	[investigated_at] [datetime2](3) NULL,
	[resolved_at] [datetime2](3) NULL,
	[resolution_note] [nvarchar](1000) NULL,
 CONSTRAINT [PK_CameraHealthEvent] PRIMARY KEY CLUSTERED
(
	[health_event_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[CameraZoneMapping](
	[camera_zone_id] [uniqueidentifier] NOT NULL,
	[camera_id] [uniqueidentifier] NOT NULL,
	[zone_id] [uniqueidentifier] NOT NULL,
	[roi_polygon] [nvarchar](max) NOT NULL,
	[status] [nvarchar](20) NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_CameraZoneMapping] PRIMARY KEY CLUSTERED
(
	[camera_zone_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[CheckoutCounter](
	[checkout_counter_id] [uniqueidentifier] NOT NULL,
	[zone_id] [uniqueidentifier] NOT NULL,
	[code] [nvarchar](50) NOT NULL,
	[name] [nvarchar](100) NOT NULL,
	[is_enabled] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_CheckoutCounter] PRIMARY KEY CLUSTERED
(
	[checkout_counter_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_CheckoutCounter_Zone_Code] UNIQUE NONCLUSTERED
(
	[zone_id] ASC,
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Floor](
	[floor_id] [uniqueidentifier] NOT NULL,
	[supermarket_id] [uniqueidentifier] NOT NULL,
	[floor_number] [int] NOT NULL,
	[name] [nvarchar](100) NOT NULL,
	[map_asset_url] [nvarchar](1000) NULL,
	[map_width] [int] NULL,
	[map_height] [int] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_Floor] PRIMARY KEY CLUSTERED
(
	[floor_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_Floor_Number] UNIQUE NONCLUSTERED
(
	[supermarket_id] ASC,
	[floor_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Incident](
	[incident_id] [uniqueidentifier] NOT NULL,
	[incident_type_id] [uniqueidentifier] NOT NULL,
	[zone_id] [uniqueidentifier] NOT NULL,
	[reported_by_user_id] [uniqueidentifier] NULL,
	[source_type] [nvarchar](20) NOT NULL,
	[title] [nvarchar](200) NOT NULL,
	[description] [nvarchar](2000) NULL,
	[status] [nvarchar](30) NOT NULL,
	[status_reason] [nvarchar](1000) NULL,
	[closed_at] [datetime2](3) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
	[staff_report_id] [uniqueidentifier] NULL,
	[monitoring_rule_id] [uniqueidentifier] NULL,
	[sla_policy_id] [uniqueidentifier] NULL,
	[sla_snapshot_json] [nvarchar](max) NULL,
	[resolution_deadline_at] [datetime2](3) NULL,
	[mitigated_at] [datetime2](3) NULL,
 CONSTRAINT [PK_Incident] PRIMARY KEY CLUSTERED
(
	[incident_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[IncidentMedia](
	[incident_media_id] [uniqueidentifier] NOT NULL,
	[incident_id] [uniqueidentifier] NOT NULL,
	[media_type] [nvarchar](50) NOT NULL,
	[file_url] [nvarchar](2000) NOT NULL,
	[uploaded_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_IncidentMedia] PRIMARY KEY CLUSTERED
(
	[incident_media_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[IncidentType](
	[incident_type_id] [uniqueidentifier] NOT NULL,
	[code] [nvarchar](50) NOT NULL,
	[name] [nvarchar](100) NOT NULL,
	[description] [nvarchar](500) NULL,
	[requires_before_photo] [bit] NOT NULL,
	[status] [nvarchar](20) NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_IncidentType] PRIMARY KEY CLUSTERED
(
	[incident_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_IncidentType_Code] UNIQUE NONCLUSTERED
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[MonitoringConfiguration](
	[config_id] [uniqueidentifier] NOT NULL,
	[zone_id] [uniqueidentifier] NOT NULL,
	[name] [nvarchar](100) NOT NULL,
	[confidence_threshold] [decimal](5, 4) NOT NULL,
	[status] [nvarchar](20) NOT NULL,
	[created_by_user_id] [uniqueidentifier] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_MonitoringConfiguration] PRIMARY KEY CLUSTERED
(
	[config_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_MonitoringConfiguration_Zone] UNIQUE NONCLUSTERED
(
	[zone_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[MonitoringRule](
	[rule_id] [uniqueidentifier] NOT NULL,
	[config_id] [uniqueidentifier] NOT NULL,
	[incident_type_id] [uniqueidentifier] NULL,
	[warning_threshold] [decimal](18, 4) NOT NULL,
	[critical_threshold] [decimal](18, 4) NOT NULL,
	[threshold_unit] [nvarchar](30) NOT NULL,
	[sustain_sec] [int] NOT NULL,
	[cooldown_sec] [int] NOT NULL,
	[parameters_json] [nvarchar](max) NULL,
	[enabled] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
	[event_type_id] [uniqueidentifier] NULL,
	[outcome_type] [nvarchar](40) NOT NULL,
	[clear_duration_sec] [int] NOT NULL,
 CONSTRAINT [PK_MonitoringRule] PRIMARY KEY CLUSTERED
(
	[rule_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Notification](
	[notification_id] [uniqueidentifier] NOT NULL,
	[task_id] [uniqueidentifier] NULL,
	[incident_id] [uniqueidentifier] NULL,
	[camera_id] [uniqueidentifier] NULL,
	[notification_type] [nvarchar](60) NOT NULL,
	[title] [nvarchar](200) NOT NULL,
	[message] [nvarchar](4000) NOT NULL,
	[severity] [nvarchar](40) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[event_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_Notification] PRIMARY KEY CLUSTERED
(
	[notification_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[NotificationRecipient](
	[notification_recipient_id] [uniqueidentifier] NOT NULL,
	[notification_id] [uniqueidentifier] NOT NULL,
	[user_id] [uniqueidentifier] NOT NULL,
	[delivery_channel] [nvarchar](40) NOT NULL,
	[delivery_status] [nvarchar](40) NOT NULL,
	[recipient_reason] [nvarchar](1000) NULL,
	[delivered_at] [datetime2](3) NULL,
	[read_at] [datetime2](3) NULL,
	[attempt_count] [int] NOT NULL,
	[last_attempt_at] [datetime2](3) NULL,
	[provider_status] [nvarchar](200) NULL,
 CONSTRAINT [PK_NotificationRecipient] PRIMARY KEY CLUSTERED
(
	[notification_recipient_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_NotificationRecipient] UNIQUE NONCLUSTERED
(
	[notification_id] ASC,
	[user_id] ASC,
	[delivery_channel] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[OperationalEvent](
	[event_id] [uniqueidentifier] NOT NULL,
	[camera_id] [uniqueidentifier] NOT NULL,
	[zone_id] [uniqueidentifier] NOT NULL,
	[rule_id] [uniqueidentifier] NULL,
	[metric_value] [decimal](18, 4) NOT NULL,
	[detected_at] [datetime2](3) NOT NULL,
	[metadata_json] [nvarchar](max) NULL,
	[status] [nvarchar](30) NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[event_type_id] [uniqueidentifier] NOT NULL,
	[priority] [nvarchar](40) NOT NULL,
	[last_observed_at] [datetime2](3) NOT NULL,
	[cleared_at] [datetime2](3) NULL,
	[updated_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_OperationalEvent] PRIMARY KEY CLUSTERED
(
	[event_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[OperationalEventType](
	[event_type_id] [uniqueidentifier] NOT NULL,
	[code] [nvarchar](100) NOT NULL,
	[name] [nvarchar](200) NOT NULL,
	[description] [nvarchar](1000) NULL,
	[measurement_type] [nvarchar](100) NOT NULL,
	[status] [nvarchar](40) NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_OperationalEventType] PRIMARY KEY CLUSTERED
(
	[event_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_OperationalEventType_Code] UNIQUE NONCLUSTERED
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Recommendation](
	[recommendation_id] [uniqueidentifier] NOT NULL,
	[supermarket_id] [uniqueidentifier] NOT NULL,
	[zone_id] [uniqueidentifier] NULL,
	[recommendation_type] [nvarchar](100) NOT NULL,
	[title] [nvarchar](200) NOT NULL,
	[description] [nvarchar](4000) NOT NULL,
	[supporting_data_json] [nvarchar](max) NULL,
	[status] [nvarchar](40) NOT NULL,
	[reviewed_by_user_id] [uniqueidentifier] NULL,
	[reviewed_at] [datetime2](3) NULL,
	[generated_at] [datetime2](3) NOT NULL,
	[expires_at] [datetime2](3) NULL,
	[event_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_Recommendation] PRIMARY KEY CLUSTERED
(
	[recommendation_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Role](
	[role_id] [uniqueidentifier] NOT NULL,
	[name] [nvarchar](50) NOT NULL,
	[description] [nvarchar](255) NULL,
	[created_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_Role] PRIMARY KEY CLUSTERED
(
	[role_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_Role_Name] UNIQUE NONCLUSTERED
(
	[name] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[ServiceHealthEvent](
	[health_event_id] [uniqueidentifier] NOT NULL,
	[service_name] [nvarchar](200) NOT NULL,
	[status] [nvarchar](40) NOT NULL,
	[error_summary] [nvarchar](2000) NULL,
	[detected_at] [datetime2](3) NOT NULL,
	[resolved_at] [datetime2](3) NULL,
 CONSTRAINT [PK_ServiceHealthEvent] PRIMARY KEY CLUSTERED
(
	[health_event_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Shift](
	[shift_id] [uniqueidentifier] NOT NULL,
	[supermarket_id] [uniqueidentifier] NOT NULL,
	[name] [nvarchar](200) NOT NULL,
	[start_time] [time](0) NOT NULL,
	[end_time] [time](0) NOT NULL,
	[status] [nvarchar](40) NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
	[week_start] [date] NOT NULL,
 CONSTRAINT [PK_Shift] PRIMARY KEY CLUSTERED
(
	[shift_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[ShiftAssignment](
	[shift_assignment_id] [uniqueidentifier] NOT NULL,
	[user_id] [uniqueidentifier] NOT NULL,
	[shift_id] [uniqueidentifier] NOT NULL,
	[work_date] [date] NOT NULL,
	[check_in_at] [datetime2](3) NULL,
	[check_out_at] [datetime2](3) NULL,
	[status] [nvarchar](40) NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_ShiftAssignment] PRIMARY KEY CLUSTERED
(
	[shift_assignment_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_ShiftAssignment_User_Shift_Date] UNIQUE NONCLUSTERED
(
	[user_id] ASC,
	[shift_id] ASC,
	[work_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[ShiftSwapRequest](
	[swap_request_id] [uniqueidentifier] NOT NULL,
	[request_type] [nvarchar](40) NOT NULL,
	[requested_by_user_id] [uniqueidentifier] NOT NULL,
	[requester_shift_assignment_id] [uniqueidentifier] NOT NULL,
	[target_user_id] [uniqueidentifier] NULL,
	[target_shift_assignment_id] [uniqueidentifier] NULL,
	[reason_code] [nvarchar](100) NULL,
	[note] [nvarchar](1000) NULL,
	[status] [nvarchar](40) NOT NULL,
	[target_responded_at] [datetime2](3) NULL,
	[decided_by_user_id] [uniqueidentifier] NULL,
	[decided_at] [datetime2](3) NULL,
	[decision_note] [nvarchar](1000) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
	[expires_at] [datetime2](3) NULL,
	[cancelled_by_user_id] [uniqueidentifier] NULL,
	[cancelled_at] [datetime2](3) NULL,
	[cancellation_reason] [nvarchar](1000) NULL,
 CONSTRAINT [PK_ShiftSwapRequest] PRIMARY KEY CLUSTERED
(
	[swap_request_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[SLAPolicy](
	[policy_id] [uniqueidentifier] NOT NULL,
	[is_enabled] [bit] NOT NULL,
	[version] [int] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
	[problem_domain] [nvarchar](40) NOT NULL,
	[event_type_id] [uniqueidentifier] NULL,
	[incident_type_id] [uniqueidentifier] NULL,
	[priority_code] [nvarchar](40) NOT NULL,
	[response_target_sec] [int] NOT NULL,
	[resolution_target_sec] [int] NOT NULL,
	[offer_timeout_sec] [int] NOT NULL,
	[warning_percent] [int] NOT NULL,
	[task_type_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_SLAPolicy] PRIMARY KEY CLUSTERED
(
	[policy_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[SLAPolicyAction](
	[action_id] [uniqueidentifier] NOT NULL,
	[policy_id] [uniqueidentifier] NOT NULL,
	[action_type] [nvarchar](120) NOT NULL,
	[target_role_id] [uniqueidentifier] NULL,
	[execution_mode] [nvarchar](80) NOT NULL,
	[condition_json] [nvarchar](max) NULL,
	[action_parameters_json] [nvarchar](max) NULL,
	[is_enabled] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_SLAPolicyAction] PRIMARY KEY CLUSTERED
(
	[action_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[StaffReport](
	[report_id] [uniqueidentifier] NOT NULL,
	[reported_by_user_id] [uniqueidentifier] NOT NULL,
	[zone_id] [uniqueidentifier] NOT NULL,
	[title] [nvarchar](200) NOT NULL,
	[description] [nvarchar](4000) NULL,
	[original_input_json] [nvarchar](max) NULL,
	[ai_extracted_json] [nvarchar](max) NULL,
	[status] [nvarchar](40) NOT NULL,
	[confirmed_at] [datetime2](3) NULL,
	[classified_at] [datetime2](3) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
	[location_description] [nvarchar](1000) NULL,
	[incident_type_id] [uniqueidentifier] NULL,
	[report_category] [nvarchar](32) NULL,
 CONSTRAINT [PK_StaffReport] PRIMARY KEY CLUSTERED
(
	[report_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[StaffReportMedia](
	[media_id] [uniqueidentifier] NOT NULL,
	[report_id] [uniqueidentifier] NOT NULL,
	[uploaded_by_user_id] [uniqueidentifier] NOT NULL,
	[media_type] [nvarchar](50) NOT NULL,
	[storage_key] [nvarchar](1000) NOT NULL,
	[content_type] [nvarchar](200) NOT NULL,
	[size_bytes] [bigint] NOT NULL,
	[uploaded_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_StaffReportMedia] PRIMARY KEY CLUSTERED
(
	[media_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[StaffSpecialty](
	[specialty_id] [uniqueidentifier] NOT NULL,
	[code] [nvarchar](100) NOT NULL,
	[name] [nvarchar](200) NOT NULL,
	[description] [nvarchar](1000) NULL,
 CONSTRAINT [PK_StaffSpecialty] PRIMARY KEY CLUSTERED
(
	[specialty_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_StaffSpecialty_Code] UNIQUE NONCLUSTERED
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[StaffUnavailability](
	[unavailability_id] [uniqueidentifier] NOT NULL,
	[user_id] [uniqueidentifier] NOT NULL,
	[start_at] [datetime2](3) NOT NULL,
	[end_at] [datetime2](3) NOT NULL,
	[note] [nvarchar](1000) NULL,
	[created_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_StaffUnavailability] PRIMARY KEY CLUSTERED
(
	[unavailability_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[StaffZoneAssignment](
	[staff_zone_assignment_id] [uniqueidentifier] NOT NULL,
	[shift_assignment_id] [uniqueidentifier] NOT NULL,
	[zone_id] [uniqueidentifier] NOT NULL,
	[status] [nvarchar](40) NOT NULL,
	[assigned_at] [datetime2](3) NOT NULL,
	[unassigned_at] [datetime2](3) NULL,
 CONSTRAINT [PK_StaffZoneAssignment] PRIMARY KEY CLUSTERED
(
	[staff_zone_assignment_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Supermarket](
	[supermarket_id] [uniqueidentifier] NOT NULL,
	[code] [nvarchar](50) NOT NULL,
	[name] [nvarchar](150) NOT NULL,
	[address] [nvarchar](500) NULL,
	[status] [nvarchar](20) NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_Supermarket] PRIMARY KEY CLUSTERED
(
	[supermarket_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_Supermarket_Code] UNIQUE NONCLUSTERED
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[SystemSetting](
	[setting_id] [uniqueidentifier] NOT NULL,
	[setting_key] [nvarchar](200) NOT NULL,
	[setting_value] [nvarchar](max) NOT NULL,
	[value_type] [nvarchar](40) NOT NULL,
	[updated_by_user_id] [uniqueidentifier] NULL,
	[updated_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_SystemSetting] PRIMARY KEY CLUSTERED
(
	[setting_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_SystemSetting_Key] UNIQUE NONCLUSTERED
(
	[setting_key] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Task](
	[task_id] [uniqueidentifier] NOT NULL,
	[incident_id] [uniqueidentifier] NULL,
	[zone_id] [uniqueidentifier] NOT NULL,
	[title] [nvarchar](200) NOT NULL,
	[description] [nvarchar](4000) NULL,
	[priority] [nvarchar](40) NOT NULL,
	[status] [nvarchar](60) NOT NULL,
	[current_assignee_user_id] [uniqueidentifier] NULL,
	[assigned_by_user_id] [uniqueidentifier] NULL,
	[assigned_at] [datetime2](3) NULL,
	[accepted_at] [datetime2](3) NULL,
	[started_at] [datetime2](3) NULL,
	[submitted_at] [datetime2](3) NULL,
	[verified_by_user_id] [uniqueidentifier] NULL,
	[verified_at] [datetime2](3) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
	[origin_type] [nvarchar](40) NOT NULL,
	[event_id] [uniqueidentifier] NULL,
	[staff_report_id] [uniqueidentifier] NULL,
	[planned_start_at] [datetime2](3) NULL,
	[rejection_count] [int] NOT NULL,
	[task_type_id] [uniqueidentifier] NULL,
	[sla_policy_id] [uniqueidentifier] NULL,
	[sla_snapshot_json] [nvarchar](max) NULL,
	[response_deadline_at] [datetime2](3) NULL,
	[resolution_deadline_at] [datetime2](3) NULL,
	[verification_mode] [nvarchar](40) NULL,
	[verification_method] [nvarchar](80) NULL,
	[is_mandatory] [bit] NOT NULL,
 CONSTRAINT [PK_Task] PRIMARY KEY CLUSTERED
(
	[task_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[TaskAssignmentHistory](
	[task_assignment_id] [uniqueidentifier] NOT NULL,
	[task_id] [uniqueidentifier] NOT NULL,
	[staff_user_id] [uniqueidentifier] NOT NULL,
	[assigned_by_user_id] [uniqueidentifier] NULL,
	[assignment_type] [nvarchar](40) NOT NULL,
	[status] [nvarchar](40) NOT NULL,
	[assigned_at] [datetime2](3) NOT NULL,
	[responded_at] [datetime2](3) NULL,
	[ended_at] [datetime2](3) NULL,
	[reason] [nvarchar](2000) NULL,
 CONSTRAINT [PK_TaskAssignmentHistory] PRIMARY KEY CLUSTERED
(
	[task_assignment_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[TaskEvidence](
	[evidence_id] [uniqueidentifier] NOT NULL,
	[task_id] [uniqueidentifier] NOT NULL,
	[submitted_by_user_id] [uniqueidentifier] NOT NULL,
	[evidence_type] [nvarchar](50) NOT NULL,
	[evidence_image] [nvarchar](2000) NULL,
	[note] [nvarchar](2000) NULL,
	[review_status] [nvarchar](40) NOT NULL,
	[reject_reason] [nvarchar](2000) NULL,
	[created_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_TaskEvidence] PRIMARY KEY CLUSTERED
(
	[evidence_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[TaskOffer](
	[offer_id] [uniqueidentifier] NOT NULL,
	[task_id] [uniqueidentifier] NOT NULL,
	[staff_user_id] [uniqueidentifier] NOT NULL,
	[dispatch_cycle_id] [uniqueidentifier] NOT NULL,
	[wave_number] [int] NOT NULL,
	[dispatch_scope] [nvarchar](80) NOT NULL,
	[status] [nvarchar](40) NOT NULL,
	[decline_reason_code] [nvarchar](200) NULL,
	[offered_at] [datetime2](3) NOT NULL,
	[expires_at] [datetime2](3) NOT NULL,
	[responded_at] [datetime2](3) NULL,
 CONSTRAINT [PK_TaskOffer] PRIMARY KEY CLUSTERED
(
	[offer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_TaskOffer_Task_Cycle_Staff] UNIQUE NONCLUSTERED
(
	[task_id] ASC,
	[dispatch_cycle_id] ASC,
	[staff_user_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[TaskType](
	[task_type_id] [uniqueidentifier] NOT NULL,
	[code] [nvarchar](100) NOT NULL,
	[name] [nvarchar](200) NOT NULL,
	[description] [nvarchar](1000) NULL,
	[required_specialty_id] [uniqueidentifier] NOT NULL,
	[source_category] [nvarchar](200) NOT NULL,
 CONSTRAINT [PK_TaskType] PRIMARY KEY CLUSTERED
(
	[task_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_TaskType_Code] UNIQUE NONCLUSTERED
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[UserAccount](
	[user_id] [uniqueidentifier] NOT NULL,
	[role_id] [uniqueidentifier] NOT NULL,
	[email] [nvarchar](255) NOT NULL,
	[password_hash] [nvarchar](500) NOT NULL,
	[full_name] [nvarchar](150) NOT NULL,
	[status] [nvarchar](20) NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
	[phone] [nvarchar](30) NULL,
	[code] [nvarchar](50) NOT NULL,
	[specialty_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_UserAccount] PRIMARY KEY CLUSTERED
(
	[user_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_UserAccount_Code] UNIQUE NONCLUSTERED
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_UserAccount_Email] UNIQUE NONCLUSTERED
(
	[email] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[UserDevice](
	[device_id] [uniqueidentifier] NOT NULL,
	[user_id] [uniqueidentifier] NOT NULL,
	[fcm_token] [nvarchar](512) NOT NULL,
	[platform] [nvarchar](40) NOT NULL,
	[app_version] [nvarchar](100) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[last_seen_at] [datetime2](3) NULL,
	[revoked_at] [datetime2](3) NULL,
 CONSTRAINT [PK_UserDevice] PRIMARY KEY CLUSTERED
(
	[device_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_UserDevice_FcmToken] UNIQUE NONCLUSTERED
(
	[fcm_token] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Zone](
	[zone_id] [uniqueidentifier] NOT NULL,
	[floor_id] [uniqueidentifier] NOT NULL,
	[code] [nvarchar](50) NOT NULL,
	[name] [nvarchar](100) NOT NULL,
	[zone_type] [nvarchar](50) NULL,
	[map_polygon] [nvarchar](max) NOT NULL,
	[status] [nvarchar](20) NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
	[color_hex] [nvarchar](7) NULL,
	[area_m2] [decimal](12, 2) NULL,
	[min_staff] [int] NOT NULL,
 CONSTRAINT [PK_Zone] PRIMARY KEY CLUSTERED
(
	[zone_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_Zone_Code] UNIQUE NONCLUSTERED
(
	[floor_id] ASC,
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[ZoneAdjacency](
	[zone_adjacency_id] [uniqueidentifier] NOT NULL,
	[zone_id] [uniqueidentifier] NOT NULL,
	[adjacent_zone_id] [uniqueidentifier] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_ZoneAdjacency] PRIMARY KEY CLUSTERED
(
	[zone_adjacency_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_ZoneAdjacency_Pair] UNIQUE NONCLUSTERED
(
	[zone_id] ASC,
	[adjacent_zone_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[ZoneMetric](
	[metric_id] [uniqueidentifier] NOT NULL,
	[zone_id] [uniqueidentifier] NOT NULL,
	[camera_id] [uniqueidentifier] NULL,
	[metric_type] [nvarchar](100) NOT NULL,
	[metric_value] [decimal](18, 4) NOT NULL,
	[unit] [nvarchar](60) NOT NULL,
	[period_start] [datetime2](3) NOT NULL,
	[period_end] [datetime2](3) NOT NULL,
	[metadata_json] [nvarchar](max) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[config_version] [int] NULL,
 CONSTRAINT [PK_ZoneMetric] PRIMARY KEY CLUSTERED
(
	[metric_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
CREATE NONCLUSTERED INDEX [IX_AuditLog_Entity] ON [dbo].[AuditLog]
(
	[entity_type] ASC,
	[entity_id] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_Camera_FloorId] ON [dbo].[Camera]
(
	[floor_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
CREATE NONCLUSTERED INDEX [IX_Camera_HealthStatus] ON [dbo].[Camera]
(
	[health_status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
CREATE NONCLUSTERED INDEX [IX_Camera_Status] ON [dbo].[Camera]
(
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_CameraCheckoutMapping_CounterId] ON [dbo].[CameraCheckoutMapping]
(
	[checkout_counter_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_CameraCheckoutMapping_EnabledQueueSource] ON [dbo].[CameraCheckoutMapping]
(
	[checkout_counter_id] ASC
)
WHERE ([is_enabled]=(1) AND [is_queue_source]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_CameraHealthEvent_Camera_DetectedAt] ON [dbo].[CameraHealthEvent]
(
	[camera_id] ASC,
	[detected_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
CREATE NONCLUSTERED INDEX [IX_CameraHealthEvent_Status] ON [dbo].[CameraHealthEvent]
(
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_CameraZoneMapping_Camera_Zone] ON [dbo].[CameraZoneMapping]
(
	[camera_id] ASC,
	[zone_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_CameraZoneMapping_ZoneId] ON [dbo].[CameraZoneMapping]
(
	[zone_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_Floor_SupermarketId] ON [dbo].[Floor]
(
	[supermarket_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_Incident_MonitoringRuleId] ON [dbo].[Incident]
(
	[monitoring_rule_id] ASC
)
WHERE ([monitoring_rule_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_Incident_ResolutionDeadline_Open] ON [dbo].[Incident]
(
	[resolution_deadline_at] ASC
)
WHERE ([resolution_deadline_at] IS NOT NULL AND [closed_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_Incident_SLAPolicyId] ON [dbo].[Incident]
(
	[sla_policy_id] ASC
)
WHERE ([sla_policy_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_Incident_Zone_Type_Closed] ON [dbo].[Incident]
(
	[zone_id] ASC,
	[incident_type_id] ASC,
	[closed_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_Incident_Open_MonitoringRule_Zone_Type] ON [dbo].[Incident]
(
	[monitoring_rule_id] ASC,
	[zone_id] ASC,
	[incident_type_id] ASC
)
WHERE ([closed_at] IS NULL AND [monitoring_rule_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_Incident_StaffReport] ON [dbo].[Incident]
(
	[staff_report_id] ASC
)
WHERE ([staff_report_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_MonitoringRule_ConfigId] ON [dbo].[MonitoringRule]
(
	[config_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_MonitoringRule_EventTypeId] ON [dbo].[MonitoringRule]
(
	[event_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_MonitoringRule_IncidentTypeId] ON [dbo].[MonitoringRule]
(
	[incident_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_MonitoringRule_Config_EventType] ON [dbo].[MonitoringRule]
(
	[config_id] ASC,
	[event_type_id] ASC
)
WHERE ([outcome_type]=N'OPERATIONAL_EVENT' AND [event_type_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_MonitoringRule_Config_IncidentType] ON [dbo].[MonitoringRule]
(
	[config_id] ASC,
	[incident_type_id] ASC
)
WHERE ([outcome_type]=N'INCIDENT' AND [incident_type_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_OperationalEvent_EventType_Time] ON [dbo].[OperationalEvent]
(
	[event_type_id] ASC,
	[detected_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_OperationalEvent_Zone_Time] ON [dbo].[OperationalEvent]
(
	[zone_id] ASC,
	[detected_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_OperationalEvent_Active_Rule_Zone] ON [dbo].[OperationalEvent]
(
	[rule_id] ASC,
	[zone_id] ASC
)
WHERE ([cleared_at] IS NULL AND [rule_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
CREATE NONCLUSTERED INDEX [IX_ServiceHealthEvent_Service_DetectedAt] ON [dbo].[ServiceHealthEvent]
(
	[service_name] ASC,
	[detected_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
CREATE NONCLUSTERED INDEX [IX_ServiceHealthEvent_Unresolved] ON [dbo].[ServiceHealthEvent]
(
	[service_name] ASC,
	[status] ASC,
	[detected_at] DESC
)
WHERE ([resolved_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
CREATE UNIQUE NONCLUSTERED INDEX [UQ_Shift_Supermarket_Week_Name] ON [dbo].[Shift]
(
	[supermarket_id] ASC,
	[week_start] ASC,
	[name] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_ShiftSwapRequest_ExpiresAt] ON [dbo].[ShiftSwapRequest]
(
	[expires_at] ASC
)
WHERE ([expires_at] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_ShiftSwapRequest_Requester_CreatedAt] ON [dbo].[ShiftSwapRequest]
(
	[requested_by_user_id] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
CREATE NONCLUSTERED INDEX [IX_ShiftSwapRequest_Status_CreatedAt] ON [dbo].[ShiftSwapRequest]
(
	[status] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
CREATE NONCLUSTERED INDEX [IX_ShiftSwapRequest_Target_Status] ON [dbo].[ShiftSwapRequest]
(
	[target_user_id] ASC,
	[status] ASC
)
WHERE ([target_user_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_SLAPolicy_EventTypeId] ON [dbo].[SLAPolicy]
(
	[event_type_id] ASC
)
WHERE ([event_type_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_SLAPolicy_IncidentTypeId] ON [dbo].[SLAPolicy]
(
	[incident_type_id] ASC
)
WHERE ([incident_type_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_SLAPolicy_Enabled_IncidentFallback] ON [dbo].[SLAPolicy]
(
	[problem_domain] ASC
)
WHERE ([is_enabled]=(1) AND [problem_domain]=N'INCIDENT' AND [incident_type_id] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_SLAPolicy_Enabled_IncidentScope] ON [dbo].[SLAPolicy]
(
	[incident_type_id] ASC
)
WHERE ([is_enabled]=(1) AND [problem_domain]=N'INCIDENT')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_SLAPolicy_Enabled_IncidentType] ON [dbo].[SLAPolicy]
(
	[incident_type_id] ASC
)
WHERE ([is_enabled]=(1) AND [problem_domain]=N'INCIDENT' AND [incident_type_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_SLAPolicy_Enabled_OperationalEventType] ON [dbo].[SLAPolicy]
(
	[event_type_id] ASC
)
WHERE ([is_enabled]=(1) AND [problem_domain]=N'OPERATIONAL_EVENT')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_SLAPolicy_Enabled_StandaloneTaskType] ON [dbo].[SLAPolicy]
(
	[task_type_id] ASC
)
WHERE ([is_enabled]=(1) AND [problem_domain]=N'STANDALONE_TASK' AND [task_type_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_SLAPolicyAction_PolicyId] ON [dbo].[SLAPolicyAction]
(
	[policy_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_SLAPolicyAction_TargetRoleId] ON [dbo].[SLAPolicyAction]
(
	[target_role_id] ASC
)
WHERE ([target_role_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_StaffReport_IncidentType] ON [dbo].[StaffReport]
(
	[incident_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_StaffReportMedia_Report_UploadedAt] ON [dbo].[StaffReportMedia]
(
	[report_id] ASC,
	[uploaded_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_StaffZoneAssignment_Active] ON [dbo].[StaffZoneAssignment]
(
	[shift_assignment_id] ASC,
	[zone_id] ASC
)
WHERE ([unassigned_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
CREATE NONCLUSTERED INDEX [IX_Task_Assignee_Status] ON [dbo].[Task]
(
	[current_assignee_user_id] ASC,
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_Task_PlannedStart_Open] ON [dbo].[Task]
(
	[planned_start_at] ASC
)
WHERE ([planned_start_at] IS NOT NULL AND [started_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_Task_ResolutionDeadline_Open] ON [dbo].[Task]
(
	[resolution_deadline_at] ASC
)
WHERE ([resolution_deadline_at] IS NOT NULL AND [verified_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_Task_ResponseDeadline_Open] ON [dbo].[Task]
(
	[response_deadline_at] ASC
)
WHERE ([response_deadline_at] IS NOT NULL AND [accepted_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_Task_SLAPolicyId] ON [dbo].[Task]
(
	[sla_policy_id] ASC
)
WHERE ([sla_policy_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_Task_TaskTypeId] ON [dbo].[Task]
(
	[task_type_id] ASC
)
WHERE ([task_type_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
CREATE NONCLUSTERED INDEX [IX_Task_Zone_Status] ON [dbo].[Task]
(
	[zone_id] ASC,
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
CREATE NONCLUSTERED INDEX [IX_TaskOffer_Staff_Status_Expiry] ON [dbo].[TaskOffer]
(
	[staff_user_id] ASC,
	[status] ASC,
	[expires_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
CREATE NONCLUSTERED INDEX [IX_TaskOffer_Task_Status] ON [dbo].[TaskOffer]
(
	[task_id] ASC,
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_TaskOffer_Accepted_Task] ON [dbo].[TaskOffer]
(
	[task_id] ASC
)
WHERE ([status]=N'ACCEPTED')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_TaskType_RequiredSpecialtyId] ON [dbo].[TaskType]
(
	[required_specialty_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_UserAccount_RoleId] ON [dbo].[UserAccount]
(
	[role_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_UserAccount_SpecialtyId] ON [dbo].[UserAccount]
(
	[specialty_id] ASC
)
WHERE ([specialty_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_UserDevice_User_RevokedAt] ON [dbo].[UserDevice]
(
	[user_id] ASC,
	[revoked_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_Zone_FloorId] ON [dbo].[Zone]
(
	[floor_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
CREATE NONCLUSTERED INDEX [IX_ZoneMetric_Zone_Type_Period] ON [dbo].[ZoneMetric]
(
	[zone_id] ASC,
	[metric_type] ASC,
	[period_start] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
ALTER TABLE [dbo].[AuditLog] ADD  CONSTRAINT [DF_AuditLog_Id]  DEFAULT (newsequentialid()) FOR [audit_log_id]
GO
ALTER TABLE [dbo].[AuditLog] ADD  CONSTRAINT [DF_AuditLog_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[Camera] ADD  DEFAULT (newsequentialid()) FOR [camera_id]
GO
ALTER TABLE [dbo].[Camera] ADD  CONSTRAINT [DF_Camera_Status]  DEFAULT ('INACTIVE') FOR [status]
GO
ALTER TABLE [dbo].[Camera] ADD  CONSTRAINT [DF_Camera_HealthStatus]  DEFAULT ('UNKNOWN') FOR [health_status]
GO
ALTER TABLE [dbo].[Camera] ADD  CONSTRAINT [DF_Camera_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[Camera] ADD  CONSTRAINT [DF_Camera_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[CameraCheckoutMapping] ADD  DEFAULT (newsequentialid()) FOR [mapping_id]
GO
ALTER TABLE [dbo].[CameraCheckoutMapping] ADD  CONSTRAINT [DF_CameraCheckoutMapping_IsEnabled]  DEFAULT ((0)) FOR [is_enabled]
GO
ALTER TABLE [dbo].[CameraCheckoutMapping] ADD  CONSTRAINT [DF_CameraCheckoutMapping_IsQueueSource]  DEFAULT ((0)) FOR [is_queue_source]
GO
ALTER TABLE [dbo].[CameraCheckoutMapping] ADD  CONSTRAINT [DF_CameraCheckoutMapping_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[CameraCheckoutMapping] ADD  CONSTRAINT [DF_CameraCheckoutMapping_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[CameraConnection] ADD  DEFAULT (newsequentialid()) FOR [connection_id]
GO
ALTER TABLE [dbo].[CameraConnection] ADD  CONSTRAINT [DF_CameraConnection_IsEnabled]  DEFAULT ((0)) FOR [is_enabled]
GO
ALTER TABLE [dbo].[CameraConnection] ADD  CONSTRAINT [DF_CameraConnection_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[CameraConnection] ADD  CONSTRAINT [DF_CameraConnection_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[CameraHealthEvent] ADD  DEFAULT (newsequentialid()) FOR [health_event_id]
GO
ALTER TABLE [dbo].[CameraHealthEvent] ADD  CONSTRAINT [DF_CameraHealthEvent_Status]  DEFAULT ('OPEN') FOR [status]
GO
ALTER TABLE [dbo].[CameraHealthEvent] ADD  CONSTRAINT [DF_CameraHealthEvent_DetectedAt]  DEFAULT (sysutcdatetime()) FOR [detected_at]
GO
ALTER TABLE [dbo].[CameraZoneMapping] ADD  DEFAULT (newsequentialid()) FOR [camera_zone_id]
GO
ALTER TABLE [dbo].[CameraZoneMapping] ADD  CONSTRAINT [DF_CameraZoneMapping_Status]  DEFAULT ('ACTIVE') FOR [status]
GO
ALTER TABLE [dbo].[CameraZoneMapping] ADD  CONSTRAINT [DF_CameraZoneMapping_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[CameraZoneMapping] ADD  CONSTRAINT [DF_CameraZoneMapping_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[CheckoutCounter] ADD  DEFAULT (newsequentialid()) FOR [checkout_counter_id]
GO
ALTER TABLE [dbo].[CheckoutCounter] ADD  CONSTRAINT [DF_CheckoutCounter_IsEnabled]  DEFAULT ((0)) FOR [is_enabled]
GO
ALTER TABLE [dbo].[CheckoutCounter] ADD  CONSTRAINT [DF_CheckoutCounter_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[CheckoutCounter] ADD  CONSTRAINT [DF_CheckoutCounter_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[Floor] ADD  DEFAULT (newsequentialid()) FOR [floor_id]
GO
ALTER TABLE [dbo].[Floor] ADD  CONSTRAINT [DF_Floor_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[Floor] ADD  CONSTRAINT [DF_Floor_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[Incident] ADD  CONSTRAINT [DF_Incident_Id]  DEFAULT (newsequentialid()) FOR [incident_id]
GO
ALTER TABLE [dbo].[Incident] ADD  CONSTRAINT [DF_Incident_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[Incident] ADD  CONSTRAINT [DF_Incident_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[IncidentMedia] ADD  CONSTRAINT [DF_IncidentMedia_Id]  DEFAULT (newsequentialid()) FOR [incident_media_id]
GO
ALTER TABLE [dbo].[IncidentMedia] ADD  CONSTRAINT [DF_IncidentMedia_UploadedAt]  DEFAULT (sysutcdatetime()) FOR [uploaded_at]
GO
ALTER TABLE [dbo].[IncidentType] ADD  CONSTRAINT [DF_IncidentType_Id]  DEFAULT (newsequentialid()) FOR [incident_type_id]
GO
ALTER TABLE [dbo].[IncidentType] ADD  CONSTRAINT [DF_IncidentType_BeforePhoto]  DEFAULT ((0)) FOR [requires_before_photo]
GO
ALTER TABLE [dbo].[IncidentType] ADD  CONSTRAINT [DF_IncidentType_Status]  DEFAULT (N'ACTIVE') FOR [status]
GO
ALTER TABLE [dbo].[IncidentType] ADD  CONSTRAINT [DF_IncidentType_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[IncidentType] ADD  CONSTRAINT [DF_IncidentType_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[MonitoringConfiguration] ADD  DEFAULT (newsequentialid()) FOR [config_id]
GO
ALTER TABLE [dbo].[MonitoringConfiguration] ADD  CONSTRAINT [DF_MonitoringConfiguration_Confidence]  DEFAULT ((0.5000)) FOR [confidence_threshold]
GO
ALTER TABLE [dbo].[MonitoringConfiguration] ADD  CONSTRAINT [DF_MonitoringConfiguration_Status]  DEFAULT ('DRAFT') FOR [status]
GO
ALTER TABLE [dbo].[MonitoringConfiguration] ADD  CONSTRAINT [DF_MonitoringConfiguration_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[MonitoringConfiguration] ADD  CONSTRAINT [DF_MonitoringConfiguration_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[MonitoringRule] ADD  CONSTRAINT [DF_MonitoringRule_Id]  DEFAULT (newsequentialid()) FOR [rule_id]
GO
ALTER TABLE [dbo].[MonitoringRule] ADD  CONSTRAINT [DF_MonitoringRule_Sustain]  DEFAULT ((30)) FOR [sustain_sec]
GO
ALTER TABLE [dbo].[MonitoringRule] ADD  CONSTRAINT [DF_MonitoringRule_Cooldown]  DEFAULT ((300)) FOR [cooldown_sec]
GO
ALTER TABLE [dbo].[MonitoringRule] ADD  CONSTRAINT [DF_MonitoringRule_Enabled]  DEFAULT ((1)) FOR [enabled]
GO
ALTER TABLE [dbo].[MonitoringRule] ADD  CONSTRAINT [DF_MonitoringRule_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[MonitoringRule] ADD  CONSTRAINT [DF_MonitoringRule_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[MonitoringRule] ADD  CONSTRAINT [DF_MonitoringRule_OutcomeType]  DEFAULT (N'OPERATIONAL_EVENT') FOR [outcome_type]
GO
ALTER TABLE [dbo].[MonitoringRule] ADD  CONSTRAINT [DF_MonitoringRule_ClearDuration]  DEFAULT ((60)) FOR [clear_duration_sec]
GO
ALTER TABLE [dbo].[Notification] ADD  CONSTRAINT [DF_Notification_Id]  DEFAULT (newsequentialid()) FOR [notification_id]
GO
ALTER TABLE [dbo].[Notification] ADD  CONSTRAINT [DF_Notification_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[NotificationRecipient] ADD  CONSTRAINT [DF_NotificationRecipient_Id]  DEFAULT (newsequentialid()) FOR [notification_recipient_id]
GO
ALTER TABLE [dbo].[NotificationRecipient] ADD  CONSTRAINT [DF_NotificationRecipient_AttemptCount]  DEFAULT ((0)) FOR [attempt_count]
GO
ALTER TABLE [dbo].[OperationalEvent] ADD  CONSTRAINT [DF_OperationalEvent_Id]  DEFAULT (newsequentialid()) FOR [event_id]
GO
ALTER TABLE [dbo].[OperationalEvent] ADD  CONSTRAINT [DF_OperationalEvent_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[OperationalEventType] ADD  CONSTRAINT [DF_OperationalEventType_Id]  DEFAULT (newsequentialid()) FOR [event_type_id]
GO
ALTER TABLE [dbo].[OperationalEventType] ADD  CONSTRAINT [DF_OperationalEventType_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[OperationalEventType] ADD  CONSTRAINT [DF_OperationalEventType_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[Recommendation] ADD  CONSTRAINT [DF_Recommendation_Id]  DEFAULT (newsequentialid()) FOR [recommendation_id]
GO
ALTER TABLE [dbo].[Recommendation] ADD  CONSTRAINT [DF_Recommendation_GeneratedAt]  DEFAULT (sysutcdatetime()) FOR [generated_at]
GO
ALTER TABLE [dbo].[Role] ADD  DEFAULT (newsequentialid()) FOR [role_id]
GO
ALTER TABLE [dbo].[Role] ADD  CONSTRAINT [DF_Role_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[ServiceHealthEvent] ADD  CONSTRAINT [DF_ServiceHealthEvent_Id]  DEFAULT (newsequentialid()) FOR [health_event_id]
GO
ALTER TABLE [dbo].[ServiceHealthEvent] ADD  CONSTRAINT [DF_ServiceHealthEvent_DetectedAt]  DEFAULT (sysutcdatetime()) FOR [detected_at]
GO
ALTER TABLE [dbo].[Shift] ADD  CONSTRAINT [DF_Shift_Id]  DEFAULT (newsequentialid()) FOR [shift_id]
GO
ALTER TABLE [dbo].[Shift] ADD  CONSTRAINT [DF_Shift_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[Shift] ADD  CONSTRAINT [DF_Shift_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[ShiftAssignment] ADD  CONSTRAINT [DF_ShiftAssignment_Id]  DEFAULT (newsequentialid()) FOR [shift_assignment_id]
GO
ALTER TABLE [dbo].[ShiftAssignment] ADD  CONSTRAINT [DF_ShiftAssignment_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[ShiftAssignment] ADD  CONSTRAINT [DF_ShiftAssignment_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[ShiftSwapRequest] ADD  CONSTRAINT [DF_ShiftSwapRequest_Id]  DEFAULT (newsequentialid()) FOR [swap_request_id]
GO
ALTER TABLE [dbo].[ShiftSwapRequest] ADD  CONSTRAINT [DF_ShiftSwapRequest_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[ShiftSwapRequest] ADD  CONSTRAINT [DF_ShiftSwapRequest_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[SLAPolicy] ADD  CONSTRAINT [DF_SLAPolicy_Id]  DEFAULT (newsequentialid()) FOR [policy_id]
GO
ALTER TABLE [dbo].[SLAPolicy] ADD  CONSTRAINT [DF_SLAPolicy_Enabled]  DEFAULT ((1)) FOR [is_enabled]
GO
ALTER TABLE [dbo].[SLAPolicy] ADD  CONSTRAINT [DF_SLAPolicy_Version]  DEFAULT ((1)) FOR [version]
GO
ALTER TABLE [dbo].[SLAPolicy] ADD  CONSTRAINT [DF_SLAPolicy_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[SLAPolicy] ADD  CONSTRAINT [DF_SLAPolicy_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[SLAPolicy] ADD  CONSTRAINT [DF_SLAPolicy_WarningPercent]  DEFAULT ((80)) FOR [warning_percent]
GO
ALTER TABLE [dbo].[SLAPolicyAction] ADD  CONSTRAINT [DF_SLAPolicyAction_Id]  DEFAULT (newsequentialid()) FOR [action_id]
GO
ALTER TABLE [dbo].[SLAPolicyAction] ADD  CONSTRAINT [DF_SLAPolicyAction_Enabled]  DEFAULT ((1)) FOR [is_enabled]
GO
ALTER TABLE [dbo].[SLAPolicyAction] ADD  CONSTRAINT [DF_SLAPolicyAction_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[SLAPolicyAction] ADD  CONSTRAINT [DF_SLAPolicyAction_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[StaffReport] ADD  CONSTRAINT [DF_StaffReport_Id]  DEFAULT (newsequentialid()) FOR [report_id]
GO
ALTER TABLE [dbo].[StaffReport] ADD  CONSTRAINT [DF_StaffReport_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[StaffReport] ADD  CONSTRAINT [DF_StaffReport_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[StaffReportMedia] ADD  CONSTRAINT [DF_StaffReportMedia_Id]  DEFAULT (newsequentialid()) FOR [media_id]
GO
ALTER TABLE [dbo].[StaffReportMedia] ADD  CONSTRAINT [DF_StaffReportMedia_UploadedAt]  DEFAULT (sysutcdatetime()) FOR [uploaded_at]
GO
ALTER TABLE [dbo].[StaffSpecialty] ADD  CONSTRAINT [DF_StaffSpecialty_Id]  DEFAULT (newsequentialid()) FOR [specialty_id]
GO
ALTER TABLE [dbo].[StaffUnavailability] ADD  CONSTRAINT [DF_StaffUnavailability_Id]  DEFAULT (newsequentialid()) FOR [unavailability_id]
GO
ALTER TABLE [dbo].[StaffUnavailability] ADD  CONSTRAINT [DF_StaffUnavailability_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[StaffZoneAssignment] ADD  CONSTRAINT [DF_StaffZoneAssignment_Id]  DEFAULT (newsequentialid()) FOR [staff_zone_assignment_id]
GO
ALTER TABLE [dbo].[StaffZoneAssignment] ADD  CONSTRAINT [DF_StaffZoneAssignment_AssignedAt]  DEFAULT (sysutcdatetime()) FOR [assigned_at]
GO
ALTER TABLE [dbo].[Supermarket] ADD  DEFAULT (newsequentialid()) FOR [supermarket_id]
GO
ALTER TABLE [dbo].[Supermarket] ADD  CONSTRAINT [DF_Supermarket_Status]  DEFAULT ('ACTIVE') FOR [status]
GO
ALTER TABLE [dbo].[Supermarket] ADD  CONSTRAINT [DF_Supermarket_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[Supermarket] ADD  CONSTRAINT [DF_Supermarket_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[SystemSetting] ADD  CONSTRAINT [DF_SystemSetting_Id]  DEFAULT (newsequentialid()) FOR [setting_id]
GO
ALTER TABLE [dbo].[SystemSetting] ADD  CONSTRAINT [DF_SystemSetting_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[Task] ADD  CONSTRAINT [DF_Task_Id]  DEFAULT (newsequentialid()) FOR [task_id]
GO
ALTER TABLE [dbo].[Task] ADD  CONSTRAINT [DF_Task_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[Task] ADD  CONSTRAINT [DF_Task_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[Task] ADD  CONSTRAINT [DF_Task_RejectionCount]  DEFAULT ((0)) FOR [rejection_count]
GO
ALTER TABLE [dbo].[Task] ADD  CONSTRAINT [DF_Task_IsMandatory]  DEFAULT ((0)) FOR [is_mandatory]
GO
ALTER TABLE [dbo].[TaskAssignmentHistory] ADD  CONSTRAINT [DF_TaskAssignmentHistory_Id]  DEFAULT (newsequentialid()) FOR [task_assignment_id]
GO
ALTER TABLE [dbo].[TaskAssignmentHistory] ADD  CONSTRAINT [DF_TaskAssignmentHistory_AssignedAt]  DEFAULT (sysutcdatetime()) FOR [assigned_at]
GO
ALTER TABLE [dbo].[TaskEvidence] ADD  CONSTRAINT [DF_TaskEvidence_Id]  DEFAULT (newsequentialid()) FOR [evidence_id]
GO
ALTER TABLE [dbo].[TaskEvidence] ADD  CONSTRAINT [DF_TaskEvidence_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[TaskOffer] ADD  CONSTRAINT [DF_TaskOffer_Id]  DEFAULT (newsequentialid()) FOR [offer_id]
GO
ALTER TABLE [dbo].[TaskOffer] ADD  CONSTRAINT [DF_TaskOffer_Status]  DEFAULT (N'PENDING') FOR [status]
GO
ALTER TABLE [dbo].[TaskOffer] ADD  CONSTRAINT [DF_TaskOffer_OfferedAt]  DEFAULT (sysutcdatetime()) FOR [offered_at]
GO
ALTER TABLE [dbo].[TaskType] ADD  CONSTRAINT [DF_TaskType_Id]  DEFAULT (newsequentialid()) FOR [task_type_id]
GO
ALTER TABLE [dbo].[UserAccount] ADD  DEFAULT (newsequentialid()) FOR [user_id]
GO
ALTER TABLE [dbo].[UserAccount] ADD  CONSTRAINT [DF_UserAccount_Status]  DEFAULT (N'ACTIVE') FOR [status]
GO
ALTER TABLE [dbo].[UserAccount] ADD  CONSTRAINT [DF_UserAccount_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[UserAccount] ADD  CONSTRAINT [DF_UserAccount_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[UserDevice] ADD  CONSTRAINT [DF_UserDevice_Id]  DEFAULT (newsequentialid()) FOR [device_id]
GO
ALTER TABLE [dbo].[UserDevice] ADD  CONSTRAINT [DF_UserDevice_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[Zone] ADD  DEFAULT (newsequentialid()) FOR [zone_id]
GO
ALTER TABLE [dbo].[Zone] ADD  CONSTRAINT [DF_Zone_Status]  DEFAULT ('ACTIVE') FOR [status]
GO
ALTER TABLE [dbo].[Zone] ADD  CONSTRAINT [DF_Zone_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[Zone] ADD  CONSTRAINT [DF_Zone_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
ALTER TABLE [dbo].[Zone] ADD  CONSTRAINT [DF_Zone_MinStaff]  DEFAULT ((0)) FOR [min_staff]
GO
ALTER TABLE [dbo].[ZoneAdjacency] ADD  CONSTRAINT [DF_ZoneAdjacency_Id]  DEFAULT (newsequentialid()) FOR [zone_adjacency_id]
GO
ALTER TABLE [dbo].[ZoneAdjacency] ADD  CONSTRAINT [DF_ZoneAdjacency_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[ZoneMetric] ADD  CONSTRAINT [DF_ZoneMetric_Id]  DEFAULT (newsequentialid()) FOR [metric_id]
GO
ALTER TABLE [dbo].[ZoneMetric] ADD  CONSTRAINT [DF_ZoneMetric_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
ALTER TABLE [dbo].[AuditLog]  WITH CHECK ADD  CONSTRAINT [FK_AuditLog_User] FOREIGN KEY([user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[AuditLog] CHECK CONSTRAINT [FK_AuditLog_User]
GO
ALTER TABLE [dbo].[Camera]  WITH CHECK ADD  CONSTRAINT [FK_Camera_Floor] FOREIGN KEY([floor_id])
REFERENCES [dbo].[Floor] ([floor_id])
GO
ALTER TABLE [dbo].[Camera] CHECK CONSTRAINT [FK_Camera_Floor]
GO
ALTER TABLE [dbo].[CameraCheckoutMapping]  WITH CHECK ADD  CONSTRAINT [FK_CameraCheckoutMapping_Camera] FOREIGN KEY([camera_id])
REFERENCES [dbo].[Camera] ([camera_id])
GO
ALTER TABLE [dbo].[CameraCheckoutMapping] CHECK CONSTRAINT [FK_CameraCheckoutMapping_Camera]
GO
ALTER TABLE [dbo].[CameraCheckoutMapping]  WITH CHECK ADD  CONSTRAINT [FK_CameraCheckoutMapping_Counter] FOREIGN KEY([checkout_counter_id])
REFERENCES [dbo].[CheckoutCounter] ([checkout_counter_id])
GO
ALTER TABLE [dbo].[CameraCheckoutMapping] CHECK CONSTRAINT [FK_CameraCheckoutMapping_Counter]
GO
ALTER TABLE [dbo].[CameraConnection]  WITH CHECK ADD  CONSTRAINT [FK_CameraConnection_Camera] FOREIGN KEY([camera_id])
REFERENCES [dbo].[Camera] ([camera_id])
GO
ALTER TABLE [dbo].[CameraConnection] CHECK CONSTRAINT [FK_CameraConnection_Camera]
GO
ALTER TABLE [dbo].[CameraHealthEvent]  WITH CHECK ADD  CONSTRAINT [FK_CameraHealthEvent_Camera] FOREIGN KEY([camera_id])
REFERENCES [dbo].[Camera] ([camera_id])
GO
ALTER TABLE [dbo].[CameraHealthEvent] CHECK CONSTRAINT [FK_CameraHealthEvent_Camera]
GO
ALTER TABLE [dbo].[CameraHealthEvent]  WITH CHECK ADD  CONSTRAINT [FK_CameraHealthEvent_Investigator] FOREIGN KEY([investigated_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[CameraHealthEvent] CHECK CONSTRAINT [FK_CameraHealthEvent_Investigator]
GO
ALTER TABLE [dbo].[CameraZoneMapping]  WITH CHECK ADD  CONSTRAINT [FK_CameraZoneMapping_Camera] FOREIGN KEY([camera_id])
REFERENCES [dbo].[Camera] ([camera_id])
GO
ALTER TABLE [dbo].[CameraZoneMapping] CHECK CONSTRAINT [FK_CameraZoneMapping_Camera]
GO
ALTER TABLE [dbo].[CameraZoneMapping]  WITH CHECK ADD  CONSTRAINT [FK_CameraZoneMapping_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])
GO
ALTER TABLE [dbo].[CameraZoneMapping] CHECK CONSTRAINT [FK_CameraZoneMapping_Zone]
GO
ALTER TABLE [dbo].[CheckoutCounter]  WITH CHECK ADD  CONSTRAINT [FK_CheckoutCounter_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])
GO
ALTER TABLE [dbo].[CheckoutCounter] CHECK CONSTRAINT [FK_CheckoutCounter_Zone]
GO
ALTER TABLE [dbo].[Floor]  WITH CHECK ADD  CONSTRAINT [FK_Floor_Supermarket] FOREIGN KEY([supermarket_id])
REFERENCES [dbo].[Supermarket] ([supermarket_id])
GO
ALTER TABLE [dbo].[Floor] CHECK CONSTRAINT [FK_Floor_Supermarket]
GO
ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [FK_Incident_MonitoringRule] FOREIGN KEY([monitoring_rule_id])
REFERENCES [dbo].[MonitoringRule] ([rule_id])
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [FK_Incident_MonitoringRule]
GO
ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [FK_Incident_Reporter] FOREIGN KEY([reported_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [FK_Incident_Reporter]
GO
ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [FK_Incident_SLAPolicy] FOREIGN KEY([sla_policy_id])
REFERENCES [dbo].[SLAPolicy] ([policy_id])
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [FK_Incident_SLAPolicy]
GO
ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [FK_Incident_StaffReport] FOREIGN KEY([staff_report_id])
REFERENCES [dbo].[StaffReport] ([report_id])
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [FK_Incident_StaffReport]
GO
ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [FK_Incident_Type] FOREIGN KEY([incident_type_id])
REFERENCES [dbo].[IncidentType] ([incident_type_id])
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [FK_Incident_Type]
GO
ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [FK_Incident_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [FK_Incident_Zone]
GO
ALTER TABLE [dbo].[IncidentMedia]  WITH CHECK ADD  CONSTRAINT [FK_IncidentMedia_Incident] FOREIGN KEY([incident_id])
REFERENCES [dbo].[Incident] ([incident_id])
GO
ALTER TABLE [dbo].[IncidentMedia] CHECK CONSTRAINT [FK_IncidentMedia_Incident]
GO
ALTER TABLE [dbo].[MonitoringConfiguration]  WITH CHECK ADD  CONSTRAINT [FK_MonitoringConfiguration_CreatedBy] FOREIGN KEY([created_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[MonitoringConfiguration] CHECK CONSTRAINT [FK_MonitoringConfiguration_CreatedBy]
GO
ALTER TABLE [dbo].[MonitoringConfiguration]  WITH CHECK ADD  CONSTRAINT [FK_MonitoringConfiguration_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])
GO
ALTER TABLE [dbo].[MonitoringConfiguration] CHECK CONSTRAINT [FK_MonitoringConfiguration_Zone]
GO
ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [FK_MonitoringRule_Configuration] FOREIGN KEY([config_id])
REFERENCES [dbo].[MonitoringConfiguration] ([config_id])
GO
ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [FK_MonitoringRule_Configuration]
GO
ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [FK_MonitoringRule_IncidentType] FOREIGN KEY([incident_type_id])
REFERENCES [dbo].[IncidentType] ([incident_type_id])
GO
ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [FK_MonitoringRule_IncidentType]
GO
ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [FK_MonitoringRule_OperationalEventType] FOREIGN KEY([event_type_id])
REFERENCES [dbo].[OperationalEventType] ([event_type_id])
GO
ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [FK_MonitoringRule_OperationalEventType]
GO
ALTER TABLE [dbo].[Notification]  WITH CHECK ADD  CONSTRAINT [FK_Notification_Camera] FOREIGN KEY([camera_id])
REFERENCES [dbo].[Camera] ([camera_id])
GO
ALTER TABLE [dbo].[Notification] CHECK CONSTRAINT [FK_Notification_Camera]
GO
ALTER TABLE [dbo].[Notification]  WITH CHECK ADD  CONSTRAINT [FK_Notification_Event] FOREIGN KEY([event_id])
REFERENCES [dbo].[OperationalEvent] ([event_id])
GO
ALTER TABLE [dbo].[Notification] CHECK CONSTRAINT [FK_Notification_Event]
GO
ALTER TABLE [dbo].[Notification]  WITH CHECK ADD  CONSTRAINT [FK_Notification_Incident] FOREIGN KEY([incident_id])
REFERENCES [dbo].[Incident] ([incident_id])
GO
ALTER TABLE [dbo].[Notification] CHECK CONSTRAINT [FK_Notification_Incident]
GO
ALTER TABLE [dbo].[Notification]  WITH CHECK ADD  CONSTRAINT [FK_Notification_Task] FOREIGN KEY([task_id])
REFERENCES [dbo].[Task] ([task_id])
GO
ALTER TABLE [dbo].[Notification] CHECK CONSTRAINT [FK_Notification_Task]
GO
ALTER TABLE [dbo].[NotificationRecipient]  WITH CHECK ADD  CONSTRAINT [FK_NotificationRecipient_Notification] FOREIGN KEY([notification_id])
REFERENCES [dbo].[Notification] ([notification_id])
GO
ALTER TABLE [dbo].[NotificationRecipient] CHECK CONSTRAINT [FK_NotificationRecipient_Notification]
GO
ALTER TABLE [dbo].[NotificationRecipient]  WITH CHECK ADD  CONSTRAINT [FK_NotificationRecipient_User] FOREIGN KEY([user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[NotificationRecipient] CHECK CONSTRAINT [FK_NotificationRecipient_User]
GO
ALTER TABLE [dbo].[OperationalEvent]  WITH CHECK ADD  CONSTRAINT [FK_OperationalEvent_Camera] FOREIGN KEY([camera_id])
REFERENCES [dbo].[Camera] ([camera_id])
GO
ALTER TABLE [dbo].[OperationalEvent] CHECK CONSTRAINT [FK_OperationalEvent_Camera]
GO
ALTER TABLE [dbo].[OperationalEvent]  WITH CHECK ADD  CONSTRAINT [FK_OperationalEvent_OperationalEventType] FOREIGN KEY([event_type_id])
REFERENCES [dbo].[OperationalEventType] ([event_type_id])
GO
ALTER TABLE [dbo].[OperationalEvent] CHECK CONSTRAINT [FK_OperationalEvent_OperationalEventType]
GO
ALTER TABLE [dbo].[OperationalEvent]  WITH CHECK ADD  CONSTRAINT [FK_OperationalEvent_Rule] FOREIGN KEY([rule_id])
REFERENCES [dbo].[MonitoringRule] ([rule_id])
GO
ALTER TABLE [dbo].[OperationalEvent] CHECK CONSTRAINT [FK_OperationalEvent_Rule]
GO
ALTER TABLE [dbo].[OperationalEvent]  WITH CHECK ADD  CONSTRAINT [FK_OperationalEvent_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])
GO
ALTER TABLE [dbo].[OperationalEvent] CHECK CONSTRAINT [FK_OperationalEvent_Zone]
GO
ALTER TABLE [dbo].[Recommendation]  WITH CHECK ADD  CONSTRAINT [FK_Recommendation_Event] FOREIGN KEY([event_id])
REFERENCES [dbo].[OperationalEvent] ([event_id])
GO
ALTER TABLE [dbo].[Recommendation] CHECK CONSTRAINT [FK_Recommendation_Event]
GO
ALTER TABLE [dbo].[Recommendation]  WITH CHECK ADD  CONSTRAINT [FK_Recommendation_Reviewer] FOREIGN KEY([reviewed_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[Recommendation] CHECK CONSTRAINT [FK_Recommendation_Reviewer]
GO
ALTER TABLE [dbo].[Recommendation]  WITH CHECK ADD  CONSTRAINT [FK_Recommendation_Supermarket] FOREIGN KEY([supermarket_id])
REFERENCES [dbo].[Supermarket] ([supermarket_id])
GO
ALTER TABLE [dbo].[Recommendation] CHECK CONSTRAINT [FK_Recommendation_Supermarket]
GO
ALTER TABLE [dbo].[Recommendation]  WITH CHECK ADD  CONSTRAINT [FK_Recommendation_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])
GO
ALTER TABLE [dbo].[Recommendation] CHECK CONSTRAINT [FK_Recommendation_Zone]
GO
ALTER TABLE [dbo].[Shift]  WITH CHECK ADD  CONSTRAINT [FK_Shift_Supermarket] FOREIGN KEY([supermarket_id])
REFERENCES [dbo].[Supermarket] ([supermarket_id])
GO
ALTER TABLE [dbo].[Shift] CHECK CONSTRAINT [FK_Shift_Supermarket]
GO
ALTER TABLE [dbo].[ShiftAssignment]  WITH CHECK ADD  CONSTRAINT [FK_ShiftAssignment_Shift] FOREIGN KEY([shift_id])
REFERENCES [dbo].[Shift] ([shift_id])
GO
ALTER TABLE [dbo].[ShiftAssignment] CHECK CONSTRAINT [FK_ShiftAssignment_Shift]
GO
ALTER TABLE [dbo].[ShiftAssignment]  WITH CHECK ADD  CONSTRAINT [FK_ShiftAssignment_User] FOREIGN KEY([user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[ShiftAssignment] CHECK CONSTRAINT [FK_ShiftAssignment_User]
GO
ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [FK_ShiftSwapRequest_CancelledBy] FOREIGN KEY([cancelled_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [FK_ShiftSwapRequest_CancelledBy]
GO
ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [FK_ShiftSwapRequest_Decider] FOREIGN KEY([decided_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [FK_ShiftSwapRequest_Decider]
GO
ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [FK_ShiftSwapRequest_Requester] FOREIGN KEY([requested_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [FK_ShiftSwapRequest_Requester]
GO
ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [FK_ShiftSwapRequest_RequesterAssignment] FOREIGN KEY([requester_shift_assignment_id])
REFERENCES [dbo].[ShiftAssignment] ([shift_assignment_id])
GO
ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [FK_ShiftSwapRequest_RequesterAssignment]
GO
ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [FK_ShiftSwapRequest_TargetAssignment] FOREIGN KEY([target_shift_assignment_id])
REFERENCES [dbo].[ShiftAssignment] ([shift_assignment_id])
GO
ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [FK_ShiftSwapRequest_TargetAssignment]
GO
ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [FK_ShiftSwapRequest_TargetUser] FOREIGN KEY([target_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [FK_ShiftSwapRequest_TargetUser]
GO
ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [FK_SLAPolicy_EventType] FOREIGN KEY([event_type_id])
REFERENCES [dbo].[OperationalEventType] ([event_type_id])
GO
ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [FK_SLAPolicy_EventType]
GO
ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [FK_SLAPolicy_IncidentType] FOREIGN KEY([incident_type_id])
REFERENCES [dbo].[IncidentType] ([incident_type_id])
GO
ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [FK_SLAPolicy_IncidentType]
GO
ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [FK_SLAPolicy_TaskType] FOREIGN KEY([task_type_id])
REFERENCES [dbo].[TaskType] ([task_type_id])
GO
ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [FK_SLAPolicy_TaskType]
GO
ALTER TABLE [dbo].[SLAPolicyAction]  WITH CHECK ADD  CONSTRAINT [FK_SLAPolicyAction_Policy] FOREIGN KEY([policy_id])
REFERENCES [dbo].[SLAPolicy] ([policy_id])
GO
ALTER TABLE [dbo].[SLAPolicyAction] CHECK CONSTRAINT [FK_SLAPolicyAction_Policy]
GO
ALTER TABLE [dbo].[SLAPolicyAction]  WITH CHECK ADD  CONSTRAINT [FK_SLAPolicyAction_TargetRole] FOREIGN KEY([target_role_id])
REFERENCES [dbo].[Role] ([role_id])
GO
ALTER TABLE [dbo].[SLAPolicyAction] CHECK CONSTRAINT [FK_SLAPolicyAction_TargetRole]
GO
ALTER TABLE [dbo].[StaffReport]  WITH CHECK ADD  CONSTRAINT [FK_StaffReport_IncidentType] FOREIGN KEY([incident_type_id])
REFERENCES [dbo].[IncidentType] ([incident_type_id])
GO
ALTER TABLE [dbo].[StaffReport] CHECK CONSTRAINT [FK_StaffReport_IncidentType]
GO
ALTER TABLE [dbo].[StaffReport]  WITH CHECK ADD  CONSTRAINT [FK_StaffReport_Reporter] FOREIGN KEY([reported_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[StaffReport] CHECK CONSTRAINT [FK_StaffReport_Reporter]
GO
ALTER TABLE [dbo].[StaffReport]  WITH CHECK ADD  CONSTRAINT [FK_StaffReport_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])
GO
ALTER TABLE [dbo].[StaffReport] CHECK CONSTRAINT [FK_StaffReport_Zone]
GO
ALTER TABLE [dbo].[StaffReportMedia]  WITH CHECK ADD  CONSTRAINT [FK_StaffReportMedia_Report] FOREIGN KEY([report_id])
REFERENCES [dbo].[StaffReport] ([report_id])
GO
ALTER TABLE [dbo].[StaffReportMedia] CHECK CONSTRAINT [FK_StaffReportMedia_Report]
GO
ALTER TABLE [dbo].[StaffReportMedia]  WITH CHECK ADD  CONSTRAINT [FK_StaffReportMedia_Uploader] FOREIGN KEY([uploaded_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[StaffReportMedia] CHECK CONSTRAINT [FK_StaffReportMedia_Uploader]
GO
ALTER TABLE [dbo].[StaffUnavailability]  WITH CHECK ADD  CONSTRAINT [FK_StaffUnavailability_User] FOREIGN KEY([user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[StaffUnavailability] CHECK CONSTRAINT [FK_StaffUnavailability_User]
GO
ALTER TABLE [dbo].[StaffZoneAssignment]  WITH CHECK ADD  CONSTRAINT [FK_StaffZoneAssignment_ShiftAssignment] FOREIGN KEY([shift_assignment_id])
REFERENCES [dbo].[ShiftAssignment] ([shift_assignment_id])
GO
ALTER TABLE [dbo].[StaffZoneAssignment] CHECK CONSTRAINT [FK_StaffZoneAssignment_ShiftAssignment]
GO
ALTER TABLE [dbo].[StaffZoneAssignment]  WITH CHECK ADD  CONSTRAINT [FK_StaffZoneAssignment_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])
GO
ALTER TABLE [dbo].[StaffZoneAssignment] CHECK CONSTRAINT [FK_StaffZoneAssignment_Zone]
GO
ALTER TABLE [dbo].[SystemSetting]  WITH CHECK ADD  CONSTRAINT [FK_SystemSetting_UpdatedBy] FOREIGN KEY([updated_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[SystemSetting] CHECK CONSTRAINT [FK_SystemSetting_UpdatedBy]
GO
ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_AssignedBy] FOREIGN KEY([assigned_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_AssignedBy]
GO
ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_CurrentAssignee] FOREIGN KEY([current_assignee_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_CurrentAssignee]
GO
ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_Event] FOREIGN KEY([event_id])
REFERENCES [dbo].[OperationalEvent] ([event_id])
GO
ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_Event]
GO
ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_Incident] FOREIGN KEY([incident_id])
REFERENCES [dbo].[Incident] ([incident_id])
GO
ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_Incident]
GO
ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_SLAPolicy] FOREIGN KEY([sla_policy_id])
REFERENCES [dbo].[SLAPolicy] ([policy_id])
GO
ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_SLAPolicy]
GO
ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_StaffReport] FOREIGN KEY([staff_report_id])
REFERENCES [dbo].[StaffReport] ([report_id])
GO
ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_StaffReport]
GO
ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_TaskType] FOREIGN KEY([task_type_id])
REFERENCES [dbo].[TaskType] ([task_type_id])
GO
ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_TaskType]
GO
ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_VerifiedBy] FOREIGN KEY([verified_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_VerifiedBy]
GO
ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])
GO
ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_Zone]
GO
ALTER TABLE [dbo].[TaskAssignmentHistory]  WITH CHECK ADD  CONSTRAINT [FK_TaskAssignmentHistory_AssignedBy] FOREIGN KEY([assigned_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[TaskAssignmentHistory] CHECK CONSTRAINT [FK_TaskAssignmentHistory_AssignedBy]
GO
ALTER TABLE [dbo].[TaskAssignmentHistory]  WITH CHECK ADD  CONSTRAINT [FK_TaskAssignmentHistory_Staff] FOREIGN KEY([staff_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[TaskAssignmentHistory] CHECK CONSTRAINT [FK_TaskAssignmentHistory_Staff]
GO
ALTER TABLE [dbo].[TaskAssignmentHistory]  WITH CHECK ADD  CONSTRAINT [FK_TaskAssignmentHistory_Task] FOREIGN KEY([task_id])
REFERENCES [dbo].[Task] ([task_id])
GO
ALTER TABLE [dbo].[TaskAssignmentHistory] CHECK CONSTRAINT [FK_TaskAssignmentHistory_Task]
GO
ALTER TABLE [dbo].[TaskEvidence]  WITH CHECK ADD  CONSTRAINT [FK_TaskEvidence_Submitter] FOREIGN KEY([submitted_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[TaskEvidence] CHECK CONSTRAINT [FK_TaskEvidence_Submitter]
GO
ALTER TABLE [dbo].[TaskEvidence]  WITH CHECK ADD  CONSTRAINT [FK_TaskEvidence_Task] FOREIGN KEY([task_id])
REFERENCES [dbo].[Task] ([task_id])
GO
ALTER TABLE [dbo].[TaskEvidence] CHECK CONSTRAINT [FK_TaskEvidence_Task]
GO
ALTER TABLE [dbo].[TaskOffer]  WITH CHECK ADD  CONSTRAINT [FK_TaskOffer_StaffUser] FOREIGN KEY([staff_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[TaskOffer] CHECK CONSTRAINT [FK_TaskOffer_StaffUser]
GO
ALTER TABLE [dbo].[TaskOffer]  WITH CHECK ADD  CONSTRAINT [FK_TaskOffer_Task] FOREIGN KEY([task_id])
REFERENCES [dbo].[Task] ([task_id])
GO
ALTER TABLE [dbo].[TaskOffer] CHECK CONSTRAINT [FK_TaskOffer_Task]
GO
ALTER TABLE [dbo].[TaskType]  WITH CHECK ADD  CONSTRAINT [FK_TaskType_RequiredSpecialty] FOREIGN KEY([required_specialty_id])
REFERENCES [dbo].[StaffSpecialty] ([specialty_id])
GO
ALTER TABLE [dbo].[TaskType] CHECK CONSTRAINT [FK_TaskType_RequiredSpecialty]
GO
ALTER TABLE [dbo].[UserAccount]  WITH CHECK ADD  CONSTRAINT [FK_UserAccount_Role] FOREIGN KEY([role_id])
REFERENCES [dbo].[Role] ([role_id])
GO
ALTER TABLE [dbo].[UserAccount] CHECK CONSTRAINT [FK_UserAccount_Role]
GO
ALTER TABLE [dbo].[UserAccount]  WITH CHECK ADD  CONSTRAINT [FK_UserAccount_Specialty] FOREIGN KEY([specialty_id])
REFERENCES [dbo].[StaffSpecialty] ([specialty_id])
GO
ALTER TABLE [dbo].[UserAccount] CHECK CONSTRAINT [FK_UserAccount_Specialty]
GO
ALTER TABLE [dbo].[UserDevice]  WITH CHECK ADD  CONSTRAINT [FK_UserDevice_User] FOREIGN KEY([user_id])
REFERENCES [dbo].[UserAccount] ([user_id])
GO
ALTER TABLE [dbo].[UserDevice] CHECK CONSTRAINT [FK_UserDevice_User]
GO
ALTER TABLE [dbo].[Zone]  WITH CHECK ADD  CONSTRAINT [FK_Zone_Floor] FOREIGN KEY([floor_id])
REFERENCES [dbo].[Floor] ([floor_id])
GO
ALTER TABLE [dbo].[Zone] CHECK CONSTRAINT [FK_Zone_Floor]
GO
ALTER TABLE [dbo].[ZoneAdjacency]  WITH CHECK ADD  CONSTRAINT [FK_ZoneAdjacency_AdjacentZone] FOREIGN KEY([adjacent_zone_id])
REFERENCES [dbo].[Zone] ([zone_id])
GO
ALTER TABLE [dbo].[ZoneAdjacency] CHECK CONSTRAINT [FK_ZoneAdjacency_AdjacentZone]
GO
ALTER TABLE [dbo].[ZoneAdjacency]  WITH CHECK ADD  CONSTRAINT [FK_ZoneAdjacency_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])
GO
ALTER TABLE [dbo].[ZoneAdjacency] CHECK CONSTRAINT [FK_ZoneAdjacency_Zone]
GO
ALTER TABLE [dbo].[ZoneMetric]  WITH CHECK ADD  CONSTRAINT [FK_ZoneMetric_Camera] FOREIGN KEY([camera_id])
REFERENCES [dbo].[Camera] ([camera_id])
GO
ALTER TABLE [dbo].[ZoneMetric] CHECK CONSTRAINT [FK_ZoneMetric_Camera]
GO
ALTER TABLE [dbo].[ZoneMetric]  WITH CHECK ADD  CONSTRAINT [FK_ZoneMetric_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])
GO
ALTER TABLE [dbo].[ZoneMetric] CHECK CONSTRAINT [FK_ZoneMetric_Zone]
GO
ALTER TABLE [dbo].[AuditLog]  WITH CHECK ADD  CONSTRAINT [CK_AuditLog_NewJson] CHECK  (([new_values_json] IS NULL OR isjson([new_values_json])=(1)))
GO
ALTER TABLE [dbo].[AuditLog] CHECK CONSTRAINT [CK_AuditLog_NewJson]
GO
ALTER TABLE [dbo].[AuditLog]  WITH CHECK ADD  CONSTRAINT [CK_AuditLog_OldJson] CHECK  (([old_values_json] IS NULL OR isjson([old_values_json])=(1)))
GO
ALTER TABLE [dbo].[AuditLog] CHECK CONSTRAINT [CK_AuditLog_OldJson]
GO
ALTER TABLE [dbo].[AuditLog]  WITH CHECK ADD  CONSTRAINT [CK_AuditLog_ResultStatus] CHECK  (([result_status] IS NULL OR len(ltrim(rtrim([result_status])))>(0)))
GO
ALTER TABLE [dbo].[AuditLog] CHECK CONSTRAINT [CK_AuditLog_ResultStatus]
GO
ALTER TABLE [dbo].[Camera]  WITH CHECK ADD  CONSTRAINT [CK_Camera_HealthStatus] CHECK  (([health_status]='ERROR' OR [health_status]='OFFLINE' OR [health_status]='ONLINE' OR [health_status]='UNKNOWN'))
GO
ALTER TABLE [dbo].[Camera] CHECK CONSTRAINT [CK_Camera_HealthStatus]
GO
ALTER TABLE [dbo].[Camera]  WITH CHECK ADD  CONSTRAINT [CK_Camera_MapX] CHECK  (([map_x] IS NULL OR [map_x]>=(0) AND [map_x]<=(1)))
GO
ALTER TABLE [dbo].[Camera] CHECK CONSTRAINT [CK_Camera_MapX]
GO
ALTER TABLE [dbo].[Camera]  WITH CHECK ADD  CONSTRAINT [CK_Camera_MapY] CHECK  (([map_y] IS NULL OR [map_y]>=(0) AND [map_y]<=(1)))
GO
ALTER TABLE [dbo].[Camera] CHECK CONSTRAINT [CK_Camera_MapY]
GO
ALTER TABLE [dbo].[Camera]  WITH CHECK ADD  CONSTRAINT [CK_Camera_Rotation] CHECK  (([map_rotation_deg] IS NULL OR [map_rotation_deg]>=(0) AND [map_rotation_deg]<(360)))
GO
ALTER TABLE [dbo].[Camera] CHECK CONSTRAINT [CK_Camera_Rotation]
GO
ALTER TABLE [dbo].[Camera]  WITH CHECK ADD  CONSTRAINT [CK_Camera_Status] CHECK  (([status]='DISABLED' OR [status]='INACTIVE' OR [status]='ACTIVE'))
GO
ALTER TABLE [dbo].[Camera] CHECK CONSTRAINT [CK_Camera_Status]
GO
ALTER TABLE [dbo].[CameraCheckoutMapping]  WITH CHECK ADD  CONSTRAINT [CK_CameraCheckoutMapping_LaneROI_JSON] CHECK  ((isjson([lane_roi])=(1) AND len(replace(replace(replace(replace([lane_roi],N' ',N''),nchar((9)),N''),nchar((10)),N''),nchar((13)),N''))>(2)))
GO
ALTER TABLE [dbo].[CameraCheckoutMapping] CHECK CONSTRAINT [CK_CameraCheckoutMapping_LaneROI_JSON]
GO
ALTER TABLE [dbo].[CameraCheckoutMapping]  WITH CHECK ADD  CONSTRAINT [CK_CameraCheckoutMapping_ServiceROI_JSON] CHECK  (([service_roi] IS NULL OR isjson([service_roi])=(1) AND len(ltrim(rtrim([service_roi])))>(2)))
GO
ALTER TABLE [dbo].[CameraCheckoutMapping] CHECK CONSTRAINT [CK_CameraCheckoutMapping_ServiceROI_JSON]
GO
ALTER TABLE [dbo].[CameraCheckoutMapping]  WITH CHECK ADD  CONSTRAINT [CK_CameraCheckoutMapping_StaffROI_JSON] CHECK  ((isjson([staff_roi])=(1) AND len(replace(replace(replace(replace([staff_roi],N' ',N''),nchar((9)),N''),nchar((10)),N''),nchar((13)),N''))>(2)))
GO
ALTER TABLE [dbo].[CameraCheckoutMapping] CHECK CONSTRAINT [CK_CameraCheckoutMapping_StaffROI_JSON]
GO
ALTER TABLE [dbo].[CameraConnection]  WITH CHECK ADD  CONSTRAINT [CK_CameraConnection_Protocol] CHECK  (([protocol]='FILE' OR [protocol]='WEBRTC' OR [protocol]='HLS' OR [protocol]='HTTP' OR [protocol]='RTSP'))
GO
ALTER TABLE [dbo].[CameraConnection] CHECK CONSTRAINT [CK_CameraConnection_Protocol]
GO
ALTER TABLE [dbo].[CameraConnection]  WITH CHECK ADD  CONSTRAINT [CK_CameraConnection_SourceType] CHECK  (([source_type]='DEMO' OR [source_type]='RECORDED' OR [source_type]='LIVE'))
GO
ALTER TABLE [dbo].[CameraConnection] CHECK CONSTRAINT [CK_CameraConnection_SourceType]
GO
ALTER TABLE [dbo].[CameraConnection]  WITH CHECK ADD  CONSTRAINT [CK_CameraConnection_TestResult] CHECK  (([last_test_result] IS NULL OR ([last_test_result]='FAILED' OR [last_test_result]='SUCCESS')))
GO
ALTER TABLE [dbo].[CameraConnection] CHECK CONSTRAINT [CK_CameraConnection_TestResult]
GO
ALTER TABLE [dbo].[CameraHealthEvent]  WITH CHECK ADD  CONSTRAINT [CK_CameraHealthEvent_Status] CHECK  (([status]='RESOLVED' OR [status]='INVESTIGATING' OR [status]='OPEN'))
GO
ALTER TABLE [dbo].[CameraHealthEvent] CHECK CONSTRAINT [CK_CameraHealthEvent_Status]
GO
ALTER TABLE [dbo].[CameraZoneMapping]  WITH CHECK ADD  CONSTRAINT [CK_CameraZoneMapping_ROI_JSON] CHECK  ((isjson([roi_polygon])=(1)))
GO
ALTER TABLE [dbo].[CameraZoneMapping] CHECK CONSTRAINT [CK_CameraZoneMapping_ROI_JSON]
GO
ALTER TABLE [dbo].[CameraZoneMapping]  WITH CHECK ADD  CONSTRAINT [CK_CameraZoneMapping_Status] CHECK  (([status]='INACTIVE' OR [status]='ACTIVE'))
GO
ALTER TABLE [dbo].[CameraZoneMapping] CHECK CONSTRAINT [CK_CameraZoneMapping_Status]
GO
ALTER TABLE [dbo].[Floor]  WITH CHECK ADD  CONSTRAINT [CK_Floor_MapSize] CHECK  (([map_width] IS NULL AND [map_height] IS NULL OR [map_width]>(0) AND [map_height]>(0)))
GO
ALTER TABLE [dbo].[Floor] CHECK CONSTRAINT [CK_Floor_MapSize]
GO
ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [CK_Incident_Closure] CHECK  ((([status]=N'CANCELLED' OR [status]=N'DISMISSED' OR [status]=N'CLOSED') AND [closed_at] IS NOT NULL OR NOT ([status]=N'CANCELLED' OR [status]=N'DISMISSED' OR [status]=N'CLOSED') AND [closed_at] IS NULL))
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_Closure]
GO
ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [CK_Incident_MitigatedAt] CHECK  (([mitigated_at] IS NULL OR [mitigated_at]>=[created_at]))
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_MitigatedAt]
GO
ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [CK_Incident_Reason] CHECK  ((NOT ([status]=N'CANCELLED' OR [status]=N'DISMISSED') OR [status_reason] IS NOT NULL AND len(ltrim(rtrim([status_reason])))>(0)))
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_Reason]
GO
ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [CK_Incident_SlaSnapshotJson] CHECK  (([sla_snapshot_json] IS NULL OR isjson([sla_snapshot_json])=(1)))
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_SlaSnapshotJson]
GO
ALTER TABLE [dbo].[Incident] WITH CHECK ADD CONSTRAINT [CK_Incident_Source] CHECK (([source_type]=N'STAFF_REPORT' AND [staff_report_id] IS NOT NULL AND [monitoring_rule_id] IS NULL))
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_Source]
GO
ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [CK_Incident_Status] CHECK  (([status]=N'CANCELLED' OR [status]=N'DISMISSED' OR [status]=N'CLOSED' OR [status]=N'PENDING_VERIFICATION' OR [status]=N'IN_HANDLING' OR [status]=N'DISPATCHED' OR [status]=N'DETECTED'))
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_Status]
GO
ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [CK_Incident_Title] CHECK  ((len(ltrim(rtrim([title])))>(0)))
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_Title]
GO
ALTER TABLE [dbo].[IncidentType]  WITH CHECK ADD  CONSTRAINT [CK_IncidentType_Status] CHECK  (([status]=N'INACTIVE' OR [status]=N'ACTIVE'))
GO
ALTER TABLE [dbo].[IncidentType] CHECK CONSTRAINT [CK_IncidentType_Status]
GO
ALTER TABLE [dbo].[MonitoringConfiguration]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringConfiguration_Confidence] CHECK  (([confidence_threshold]>=(0) AND [confidence_threshold]<=(1)))
GO
ALTER TABLE [dbo].[MonitoringConfiguration] CHECK CONSTRAINT [CK_MonitoringConfiguration_Confidence]
GO
ALTER TABLE [dbo].[MonitoringConfiguration]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringConfiguration_Status] CHECK  (([status]='INACTIVE' OR [status]='ACTIVE' OR [status]='DRAFT'))
GO
ALTER TABLE [dbo].[MonitoringConfiguration] CHECK CONSTRAINT [CK_MonitoringConfiguration_Status]
GO
ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringRule_ClearDuration] CHECK  (([clear_duration_sec]>(0)))
GO
ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_ClearDuration]
GO
ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringRule_Cooldown] CHECK  (([cooldown_sec]>=(0)))
GO
ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_Cooldown]
GO
ALTER TABLE [dbo].[MonitoringRule] WITH CHECK ADD CONSTRAINT [CK_MonitoringRule_ExactlyOneOutcome] CHECK (([outcome_type]=N'OPERATIONAL_EVENT' AND [event_type_id] IS NOT NULL AND [incident_type_id] IS NULL))
GO
ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_ExactlyOneOutcome]
GO
ALTER TABLE [dbo].[MonitoringRule] WITH CHECK ADD CONSTRAINT [CK_MonitoringRule_OutcomeType] CHECK (([outcome_type]=N'OPERATIONAL_EVENT'))
GO
ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_OutcomeType]
GO
ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringRule_ParametersJson] CHECK  (([parameters_json] IS NULL OR isjson([parameters_json])=(1)))
GO
ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_ParametersJson]
GO
ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringRule_Sustain] CHECK  (([sustain_sec]>=(0)))
GO
ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_Sustain]
GO
ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringRule_Thresholds] CHECK  (([warning_threshold]>=(0) AND [critical_threshold]>[warning_threshold]))
GO
ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_Thresholds]
GO
ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringRule_Unit] CHECK  ((len(ltrim(rtrim([threshold_unit])))>(0)))
GO
ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_Unit]
GO
ALTER TABLE [dbo].[NotificationRecipient]  WITH CHECK ADD  CONSTRAINT [CK_NotificationRecipient_AttemptCount] CHECK  (([attempt_count]>=(0)))
GO
ALTER TABLE [dbo].[NotificationRecipient] CHECK CONSTRAINT [CK_NotificationRecipient_AttemptCount]
GO
ALTER TABLE [dbo].[NotificationRecipient]  WITH CHECK ADD  CONSTRAINT [CK_NotificationRecipient_AttemptState] CHECK  (([attempt_count]=(0) AND [last_attempt_at] IS NULL OR [attempt_count]>(0) AND [last_attempt_at] IS NOT NULL))
GO
ALTER TABLE [dbo].[NotificationRecipient] CHECK CONSTRAINT [CK_NotificationRecipient_AttemptState]
GO
ALTER TABLE [dbo].[NotificationRecipient]  WITH CHECK ADD  CONSTRAINT [CK_NotificationRecipient_Times] CHECK  (([read_at] IS NULL OR [delivered_at] IS NULL OR [read_at]>=[delivered_at]))
GO
ALTER TABLE [dbo].[NotificationRecipient] CHECK CONSTRAINT [CK_NotificationRecipient_Times]
GO
ALTER TABLE [dbo].[OperationalEvent]  WITH CHECK ADD  CONSTRAINT [CK_OperationalEvent_Json] CHECK  (([metadata_json] IS NULL OR isjson([metadata_json])=(1)))
GO
ALTER TABLE [dbo].[OperationalEvent] CHECK CONSTRAINT [CK_OperationalEvent_Json]
GO
ALTER TABLE [dbo].[OperationalEvent]  WITH CHECK ADD  CONSTRAINT [CK_OperationalEvent_Metric] CHECK  (([metric_value]>=(0)))
GO
ALTER TABLE [dbo].[OperationalEvent] CHECK CONSTRAINT [CK_OperationalEvent_Metric]
GO
ALTER TABLE [dbo].[OperationalEvent]  WITH CHECK ADD  CONSTRAINT [CK_OperationalEvent_Priority] CHECK  (([priority]=N'CRITICAL' OR [priority]=N'WARNING' OR [priority]=N'INFO'))
GO
ALTER TABLE [dbo].[OperationalEvent] CHECK CONSTRAINT [CK_OperationalEvent_Priority]
GO
ALTER TABLE [dbo].[OperationalEvent]  WITH CHECK ADD  CONSTRAINT [CK_OperationalEvent_Status_V4] CHECK  ((len(ltrim(rtrim([status])))>(0)))
GO
ALTER TABLE [dbo].[OperationalEvent] CHECK CONSTRAINT [CK_OperationalEvent_Status_V4]
GO
ALTER TABLE [dbo].[OperationalEventType]  WITH CHECK ADD  CONSTRAINT [CK_OperationalEventType_Code] CHECK  ((len(ltrim(rtrim([code])))>(0)))
GO
ALTER TABLE [dbo].[OperationalEventType] CHECK CONSTRAINT [CK_OperationalEventType_Code]
GO
ALTER TABLE [dbo].[OperationalEventType]  WITH CHECK ADD  CONSTRAINT [CK_OperationalEventType_Measurement] CHECK  ((len(ltrim(rtrim([measurement_type])))>(0)))
GO
ALTER TABLE [dbo].[OperationalEventType] CHECK CONSTRAINT [CK_OperationalEventType_Measurement]
GO
ALTER TABLE [dbo].[OperationalEventType]  WITH CHECK ADD  CONSTRAINT [CK_OperationalEventType_Status] CHECK  (([status]=N'INACTIVE' OR [status]=N'ACTIVE'))
GO
ALTER TABLE [dbo].[OperationalEventType] CHECK CONSTRAINT [CK_OperationalEventType_Status]
GO
ALTER TABLE [dbo].[Recommendation]  WITH CHECK ADD  CONSTRAINT [CK_Recommendation_Expiry] CHECK  (([expires_at] IS NULL OR [expires_at]>=[generated_at]))
GO
ALTER TABLE [dbo].[Recommendation] CHECK CONSTRAINT [CK_Recommendation_Expiry]
GO
ALTER TABLE [dbo].[Recommendation]  WITH CHECK ADD  CONSTRAINT [CK_Recommendation_SupportingJson] CHECK  (([supporting_data_json] IS NULL OR isjson([supporting_data_json])=(1)))
GO
ALTER TABLE [dbo].[Recommendation] CHECK CONSTRAINT [CK_Recommendation_SupportingJson]
GO
ALTER TABLE [dbo].[ServiceHealthEvent]  WITH CHECK ADD  CONSTRAINT [CK_ServiceHealthEvent_ServiceName] CHECK  ((len(ltrim(rtrim([service_name])))>(0)))
GO
ALTER TABLE [dbo].[ServiceHealthEvent] CHECK CONSTRAINT [CK_ServiceHealthEvent_ServiceName]
GO
ALTER TABLE [dbo].[ServiceHealthEvent]  WITH CHECK ADD  CONSTRAINT [CK_ServiceHealthEvent_Status] CHECK  ((len(ltrim(rtrim([status])))>(0)))
GO
ALTER TABLE [dbo].[ServiceHealthEvent] CHECK CONSTRAINT [CK_ServiceHealthEvent_Status]
GO
ALTER TABLE [dbo].[ServiceHealthEvent]  WITH CHECK ADD  CONSTRAINT [CK_ServiceHealthEvent_Times] CHECK  (([resolved_at] IS NULL OR [resolved_at]>=[detected_at]))
GO
ALTER TABLE [dbo].[ServiceHealthEvent] CHECK CONSTRAINT [CK_ServiceHealthEvent_Times]
GO
ALTER TABLE [dbo].[Shift]  WITH CHECK ADD  CONSTRAINT [CK_Shift_Status] CHECK  ((len(ltrim(rtrim([status])))>(0)))
GO
ALTER TABLE [dbo].[Shift] CHECK CONSTRAINT [CK_Shift_Status]
GO
ALTER TABLE [dbo].[Shift]  WITH CHECK ADD  CONSTRAINT [CK_Shift_Time] CHECK  (([start_time]<>[end_time]))
GO
ALTER TABLE [dbo].[Shift] CHECK CONSTRAINT [CK_Shift_Time]
GO
ALTER TABLE [dbo].[Shift]  WITH CHECK ADD  CONSTRAINT [CK_Shift_WeekStart_Monday] CHECK  ((datediff(day,CONVERT([date],'19000101'),[week_start])%(7)=(0)))
GO
ALTER TABLE [dbo].[Shift] CHECK CONSTRAINT [CK_Shift_WeekStart_Monday]
GO
ALTER TABLE [dbo].[ShiftAssignment]  WITH CHECK ADD  CONSTRAINT [CK_ShiftAssignment_CheckTimes] CHECK  (([check_out_at] IS NULL OR [check_in_at] IS NOT NULL AND [check_out_at]>=[check_in_at]))
GO
ALTER TABLE [dbo].[ShiftAssignment] CHECK CONSTRAINT [CK_ShiftAssignment_CheckTimes]
GO
ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [CK_ShiftSwapRequest_Cancellation] CHECK  (([cancelled_at] IS NULL AND [cancelled_by_user_id] IS NULL AND [cancellation_reason] IS NULL OR [cancelled_at] IS NOT NULL AND [cancelled_by_user_id] IS NOT NULL AND [cancelled_at]>=[created_at]))
GO
ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [CK_ShiftSwapRequest_Cancellation]
GO
ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [CK_ShiftSwapRequest_Expiry] CHECK  (([expires_at] IS NULL OR [expires_at]>=[created_at]))
GO
ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [CK_ShiftSwapRequest_Expiry]
GO
ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [CK_ShiftSwapRequest_Status] CHECK  ((len(ltrim(rtrim([status])))>(0)))
GO
ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [CK_ShiftSwapRequest_Status]
GO
ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [CK_ShiftSwapRequest_Type] CHECK  ((len(ltrim(rtrim([request_type])))>(0)))
GO
ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [CK_ShiftSwapRequest_Type]
GO
ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicy_Domain] CHECK  (([problem_domain]=N'STANDALONE_TASK' OR [problem_domain]=N'OPERATIONAL_EVENT' OR [problem_domain]=N'INCIDENT'))
GO
ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [CK_SLAPolicy_Domain]
GO
ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicy_Priority] CHECK  (([priority_code]=N'CRITICAL' OR [priority_code]=N'HIGH' OR [priority_code]=N'MEDIUM' OR [priority_code]=N'LOW'))
GO
ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [CK_SLAPolicy_Priority]
GO
ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicy_Scope] CHECK  (([problem_domain]=N'INCIDENT' AND [event_type_id] IS NULL AND [task_type_id] IS NULL OR [problem_domain]=N'OPERATIONAL_EVENT' AND [event_type_id] IS NOT NULL AND [incident_type_id] IS NULL AND [task_type_id] IS NULL OR [problem_domain]=N'STANDALONE_TASK' AND [task_type_id] IS NOT NULL AND [event_type_id] IS NULL AND [incident_type_id] IS NULL))
GO
ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [CK_SLAPolicy_Scope]
GO
ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicy_Targets] CHECK  (([response_target_sec]>(0) AND [resolution_target_sec]>(0) AND [offer_timeout_sec]>(0)))
GO
ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [CK_SLAPolicy_Targets]
GO
ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicy_Version] CHECK  (([version]>(0)))
GO
ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [CK_SLAPolicy_Version]
GO
ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicy_WarningPercent] CHECK  (([warning_percent]>(0) AND [warning_percent]<(100)))
GO
ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [CK_SLAPolicy_WarningPercent]
GO
ALTER TABLE [dbo].[SLAPolicyAction]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicyAction_ActionType] CHECK  ((len(ltrim(rtrim([action_type])))>(0)))
GO
ALTER TABLE [dbo].[SLAPolicyAction] CHECK CONSTRAINT [CK_SLAPolicyAction_ActionType]
GO
ALTER TABLE [dbo].[SLAPolicyAction]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicyAction_ConditionJson] CHECK  (([condition_json] IS NULL OR isjson([condition_json])=(1)))
GO
ALTER TABLE [dbo].[SLAPolicyAction] CHECK CONSTRAINT [CK_SLAPolicyAction_ConditionJson]
GO
ALTER TABLE [dbo].[SLAPolicyAction]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicyAction_ExecutionMode] CHECK  ((len(ltrim(rtrim([execution_mode])))>(0)))
GO
ALTER TABLE [dbo].[SLAPolicyAction] CHECK CONSTRAINT [CK_SLAPolicyAction_ExecutionMode]
GO
ALTER TABLE [dbo].[SLAPolicyAction]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicyAction_ParametersJson] CHECK  (([action_parameters_json] IS NULL OR isjson([action_parameters_json])=(1)))
GO
ALTER TABLE [dbo].[SLAPolicyAction] CHECK CONSTRAINT [CK_SLAPolicyAction_ParametersJson]
GO
ALTER TABLE [dbo].[StaffReport]  WITH CHECK ADD  CONSTRAINT [CK_StaffReport_ExtractedJson] CHECK  (([ai_extracted_json] IS NULL OR isjson([ai_extracted_json])=(1)))
GO
ALTER TABLE [dbo].[StaffReport] CHECK CONSTRAINT [CK_StaffReport_ExtractedJson]
GO
ALTER TABLE [dbo].[StaffReport]  WITH CHECK ADD  CONSTRAINT [CK_StaffReport_OriginalJson] CHECK  (([original_input_json] IS NULL OR isjson([original_input_json])=(1)))
GO
ALTER TABLE [dbo].[StaffReport] CHECK CONSTRAINT [CK_StaffReport_OriginalJson]
GO
ALTER TABLE [dbo].[StaffReport]  WITH CHECK ADD  CONSTRAINT [CK_StaffReport_ReportCategory] CHECK  (([report_category] IS NULL OR ([report_category]=N'POTENTIAL_INCIDENT' OR [report_category]=N'ROUTINE_REQUEST')))
GO
ALTER TABLE [dbo].[StaffReport] CHECK CONSTRAINT [CK_StaffReport_ReportCategory]
GO
ALTER TABLE [dbo].[StaffReportMedia]  WITH CHECK ADD  CONSTRAINT [CK_StaffReportMedia_ContentType] CHECK  ((len(ltrim(rtrim([content_type])))>(0)))
GO
ALTER TABLE [dbo].[StaffReportMedia] CHECK CONSTRAINT [CK_StaffReportMedia_ContentType]
GO
ALTER TABLE [dbo].[StaffReportMedia]  WITH CHECK ADD  CONSTRAINT [CK_StaffReportMedia_Size] CHECK  (([size_bytes]>=(0)))
GO
ALTER TABLE [dbo].[StaffReportMedia] CHECK CONSTRAINT [CK_StaffReportMedia_Size]
GO
ALTER TABLE [dbo].[StaffReportMedia]  WITH CHECK ADD  CONSTRAINT [CK_StaffReportMedia_StorageKey] CHECK  ((len(ltrim(rtrim([storage_key])))>(0)))
GO
ALTER TABLE [dbo].[StaffReportMedia] CHECK CONSTRAINT [CK_StaffReportMedia_StorageKey]
GO
ALTER TABLE [dbo].[StaffReportMedia]  WITH CHECK ADD  CONSTRAINT [CK_StaffReportMedia_Type] CHECK  ((len(ltrim(rtrim([media_type])))>(0)))
GO
ALTER TABLE [dbo].[StaffReportMedia] CHECK CONSTRAINT [CK_StaffReportMedia_Type]
GO
ALTER TABLE [dbo].[StaffSpecialty]  WITH CHECK ADD  CONSTRAINT [CK_StaffSpecialty_Code] CHECK  ((len(ltrim(rtrim([code])))>(0)))
GO
ALTER TABLE [dbo].[StaffSpecialty] CHECK CONSTRAINT [CK_StaffSpecialty_Code]
GO
ALTER TABLE [dbo].[StaffSpecialty]  WITH CHECK ADD  CONSTRAINT [CK_StaffSpecialty_Name] CHECK  ((len(ltrim(rtrim([name])))>(0)))
GO
ALTER TABLE [dbo].[StaffSpecialty] CHECK CONSTRAINT [CK_StaffSpecialty_Name]
GO
ALTER TABLE [dbo].[StaffUnavailability]  WITH CHECK ADD  CONSTRAINT [CK_StaffUnavailability_Times] CHECK  (([end_at]>[start_at]))
GO
ALTER TABLE [dbo].[StaffUnavailability] CHECK CONSTRAINT [CK_StaffUnavailability_Times]
GO
ALTER TABLE [dbo].[StaffZoneAssignment]  WITH CHECK ADD  CONSTRAINT [CK_StaffZoneAssignment_Times] CHECK  (([unassigned_at] IS NULL OR [unassigned_at]>=[assigned_at]))
GO
ALTER TABLE [dbo].[StaffZoneAssignment] CHECK CONSTRAINT [CK_StaffZoneAssignment_Times]
GO
ALTER TABLE [dbo].[Supermarket]  WITH CHECK ADD  CONSTRAINT [CK_Supermarket_Status] CHECK  (([status]='INACTIVE' OR [status]='ACTIVE'))
GO
ALTER TABLE [dbo].[Supermarket] CHECK CONSTRAINT [CK_Supermarket_Status]
GO
ALTER TABLE [dbo].[SystemSetting]  WITH CHECK ADD  CONSTRAINT [CK_SystemSetting_Key] CHECK  ((len(ltrim(rtrim([setting_key])))>(0)))
GO
ALTER TABLE [dbo].[SystemSetting] CHECK CONSTRAINT [CK_SystemSetting_Key]
GO
ALTER TABLE [dbo].[SystemSetting]  WITH CHECK ADD  CONSTRAINT [CK_SystemSetting_ValueType] CHECK  ((len(ltrim(rtrim([value_type])))>(0)))
GO
ALTER TABLE [dbo].[SystemSetting] CHECK CONSTRAINT [CK_SystemSetting_ValueType]
GO
ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [CK_Task_Deadlines] CHECK  (([response_deadline_at] IS NULL OR [resolution_deadline_at] IS NULL OR [response_deadline_at]<=[resolution_deadline_at]))
GO
ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [CK_Task_Deadlines]
GO
ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [CK_Task_ExclusiveOrigin] CHECK  (([origin_type]=N'OPERATIONAL_EVENT' AND [event_id] IS NOT NULL AND [incident_id] IS NULL AND [staff_report_id] IS NULL OR [origin_type]=N'INCIDENT' AND [incident_id] IS NOT NULL AND [event_id] IS NULL AND [staff_report_id] IS NULL OR [origin_type]=N'STAFF_REPORT' AND [staff_report_id] IS NOT NULL AND [event_id] IS NULL AND [incident_id] IS NULL OR [origin_type]=N'MANUAL' AND [event_id] IS NULL AND [incident_id] IS NULL AND [staff_report_id] IS NULL))
GO
ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [CK_Task_ExclusiveOrigin]
GO
ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [CK_Task_PlannedStart] CHECK  (([planned_start_at] IS NULL OR [accepted_at] IS NOT NULL AND [planned_start_at]>=[accepted_at]))
GO
ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [CK_Task_PlannedStart]
GO
ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [CK_Task_RejectionCount] CHECK  (([rejection_count]>=(0)))
GO
ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [CK_Task_RejectionCount]
GO
ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [CK_Task_SlaSnapshotJson] CHECK  (([sla_snapshot_json] IS NULL OR isjson([sla_snapshot_json])=(1)))
GO
ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [CK_Task_SlaSnapshotJson]
GO
ALTER TABLE [dbo].[TaskAssignmentHistory]  WITH CHECK ADD  CONSTRAINT [CK_TaskAssignmentHistory_Times] CHECK  ((([responded_at] IS NULL OR [responded_at]>=[assigned_at]) AND ([ended_at] IS NULL OR [ended_at]>=[assigned_at])))
GO
ALTER TABLE [dbo].[TaskAssignmentHistory] CHECK CONSTRAINT [CK_TaskAssignmentHistory_Times]
GO
ALTER TABLE [dbo].[TaskOffer]  WITH CHECK ADD  CONSTRAINT [CK_TaskOffer_Expiry] CHECK  (([expires_at]>[offered_at]))
GO
ALTER TABLE [dbo].[TaskOffer] CHECK CONSTRAINT [CK_TaskOffer_Expiry]
GO
ALTER TABLE [dbo].[TaskOffer]  WITH CHECK ADD  CONSTRAINT [CK_TaskOffer_ResponseTime] CHECK  (([responded_at] IS NULL OR [responded_at]>=[offered_at]))
GO
ALTER TABLE [dbo].[TaskOffer] CHECK CONSTRAINT [CK_TaskOffer_ResponseTime]
GO
ALTER TABLE [dbo].[TaskOffer]  WITH CHECK ADD  CONSTRAINT [CK_TaskOffer_Scope] CHECK  ((len(ltrim(rtrim([dispatch_scope])))>(0)))
GO
ALTER TABLE [dbo].[TaskOffer] CHECK CONSTRAINT [CK_TaskOffer_Scope]
GO
ALTER TABLE [dbo].[TaskOffer]  WITH CHECK ADD  CONSTRAINT [CK_TaskOffer_Status] CHECK  (([status]=N'CANCELLED' OR [status]=N'EXPIRED' OR [status]=N'DECLINED' OR [status]=N'ACCEPTED' OR [status]=N'PENDING'))
GO
ALTER TABLE [dbo].[TaskOffer] CHECK CONSTRAINT [CK_TaskOffer_Status]
GO
ALTER TABLE [dbo].[TaskOffer]  WITH CHECK ADD  CONSTRAINT [CK_TaskOffer_Wave] CHECK  (([wave_number]>(0)))
GO
ALTER TABLE [dbo].[TaskOffer] CHECK CONSTRAINT [CK_TaskOffer_Wave]
GO
ALTER TABLE [dbo].[TaskType]  WITH CHECK ADD  CONSTRAINT [CK_TaskType_Code] CHECK  ((len(ltrim(rtrim([code])))>(0)))
GO
ALTER TABLE [dbo].[TaskType] CHECK CONSTRAINT [CK_TaskType_Code]
GO
ALTER TABLE [dbo].[TaskType]  WITH CHECK ADD  CONSTRAINT [CK_TaskType_Name] CHECK  ((len(ltrim(rtrim([name])))>(0)))
GO
ALTER TABLE [dbo].[TaskType] CHECK CONSTRAINT [CK_TaskType_Name]
GO
ALTER TABLE [dbo].[TaskType]  WITH CHECK ADD  CONSTRAINT [CK_TaskType_SourceCategory] CHECK  ((len(ltrim(rtrim([source_category])))>(0)))
GO
ALTER TABLE [dbo].[TaskType] CHECK CONSTRAINT [CK_TaskType_SourceCategory]
GO
ALTER TABLE [dbo].[UserAccount]  WITH CHECK ADD  CONSTRAINT [CK_UserAccount_Status] CHECK  (([status]=N'DISABLED' OR [status]=N'ACTIVE'))
GO
ALTER TABLE [dbo].[UserAccount] CHECK CONSTRAINT [CK_UserAccount_Status]
GO
ALTER TABLE [dbo].[UserDevice]  WITH CHECK ADD  CONSTRAINT [CK_UserDevice_Platform] CHECK  ((len(ltrim(rtrim([platform])))>(0)))
GO
ALTER TABLE [dbo].[UserDevice] CHECK CONSTRAINT [CK_UserDevice_Platform]
GO
ALTER TABLE [dbo].[UserDevice]  WITH CHECK ADD  CONSTRAINT [CK_UserDevice_RevokedAt] CHECK  (([revoked_at] IS NULL OR [revoked_at]>=[created_at]))
GO
ALTER TABLE [dbo].[UserDevice] CHECK CONSTRAINT [CK_UserDevice_RevokedAt]
GO
ALTER TABLE [dbo].[UserDevice]  WITH CHECK ADD  CONSTRAINT [CK_UserDevice_SeenAt] CHECK  (([last_seen_at] IS NULL OR [last_seen_at]>=[created_at]))
GO
ALTER TABLE [dbo].[UserDevice] CHECK CONSTRAINT [CK_UserDevice_SeenAt]
GO
ALTER TABLE [dbo].[Zone]  WITH CHECK ADD  CONSTRAINT [CK_Zone_MapPolygon_JSON] CHECK  ((isjson([map_polygon])=(1)))
GO
ALTER TABLE [dbo].[Zone] CHECK CONSTRAINT [CK_Zone_MapPolygon_JSON]
GO
ALTER TABLE [dbo].[Zone]  WITH CHECK ADD  CONSTRAINT [CK_Zone_MinStaff] CHECK  (([min_staff]>=(0)))
GO
ALTER TABLE [dbo].[Zone] CHECK CONSTRAINT [CK_Zone_MinStaff]
GO
ALTER TABLE [dbo].[Zone]  WITH CHECK ADD  CONSTRAINT [CK_Zone_Status] CHECK  (([status]='INACTIVE' OR [status]='ACTIVE'))
GO
ALTER TABLE [dbo].[Zone] CHECK CONSTRAINT [CK_Zone_Status]
GO
ALTER TABLE [dbo].[ZoneAdjacency]  WITH CHECK ADD  CONSTRAINT [CK_ZoneAdjacency_DifferentZones] CHECK  (([zone_id]<>[adjacent_zone_id]))
GO
ALTER TABLE [dbo].[ZoneAdjacency] CHECK CONSTRAINT [CK_ZoneAdjacency_DifferentZones]
GO
ALTER TABLE [dbo].[ZoneMetric]  WITH CHECK ADD  CONSTRAINT [CK_ZoneMetric_ConfigVersion] CHECK  (([config_version] IS NULL OR [config_version]>(0)))
GO
ALTER TABLE [dbo].[ZoneMetric] CHECK CONSTRAINT [CK_ZoneMetric_ConfigVersion]
GO
ALTER TABLE [dbo].[ZoneMetric]  WITH CHECK ADD  CONSTRAINT [CK_ZoneMetric_Json] CHECK  (([metadata_json] IS NULL OR isjson([metadata_json])=(1)))
GO
ALTER TABLE [dbo].[ZoneMetric] CHECK CONSTRAINT [CK_ZoneMetric_Json]
GO
ALTER TABLE [dbo].[ZoneMetric]  WITH CHECK ADD  CONSTRAINT [CK_ZoneMetric_Period] CHECK  (([period_end]>=[period_start]))
GO
ALTER TABLE [dbo].[ZoneMetric] CHECK CONSTRAINT [CK_ZoneMetric_Period]
GO

-- Reference-data snapshot from FA26SE103_Dev (source selection supplied by the team).
-- Seed contains catalog/policy rows only; no users, credentials, or operational records.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT dbo.[Role] ([role_id], [name], [description])
    SELECT [role_id], [name], [description]
    FROM OPENJSON(N'[{"role_id":"A9F5423E-F36B-1410-8EA0-00A58C1F9867","name":"ADMIN","description":"System administrator"},{"role_id":"ACF5423E-F36B-1410-8EA0-00A58C1F9867","name":"OPERATOR","description":"Supermarket operations monitoring operator"},{"role_id":"AFF5423E-F36B-1410-8EA0-00A58C1F9867","name":"MANAGER","description":"Supermarket operations manager"},{"role_id":"B2F5423E-F36B-1410-8EA0-00A58C1F9867","name":"STAFF","description":"Operational staff member"}]')
    WITH ([role_id] uniqueidentifier '$.role_id', [name] nvarchar(max) '$.name', [description] nvarchar(max) '$.description');
    IF (SELECT COUNT(*) FROM dbo.[Role]) <> 4 THROW 51234, 'Seed count mismatch for Role.', 1;
    INSERT dbo.[StaffSpecialty] ([specialty_id], [code], [name], [description])
    SELECT [specialty_id], [code], [name], [description]
    FROM OPENJSON(N'[{"specialty_id":"38C1423E-F36B-1410-8EA3-00A58C1F9867","code":"SPC-01","name":"Cashier","description":"Checkout operation and customer transaction support."},{"specialty_id":"3FC1423E-F36B-1410-8EA3-00A58C1F9867","code":"SPC-02","name":"Floor Staff","description":"General sales-floor operations, customer flow and obstruction response."},{"specialty_id":"46C1423E-F36B-1410-8EA3-00A58C1F9867","code":"SPC-03","name":"Cleaner","description":"Cleaning, spill containment and affected-area sanitation."},{"specialty_id":"4DC1423E-F36B-1410-8EA3-00A58C1F9867","code":"SPC-04","name":"Security Guard","description":"Area safety, access control and immediate scene security."},{"specialty_id":"54C1423E-F36B-1410-8EA3-00A58C1F9867","code":"SPC-05","name":"Electrician","description":"Qualified response to electrical equipment and electrical hazards."},{"specialty_id":"5BC1423E-F36B-1410-8EA3-00A58C1F9867","code":"SPC-06","name":"Plumber","description":"Qualified response to plumbing equipment and plumbing hazards."},{"specialty_id":"62C1423E-F36B-1410-8EA3-00A58C1F9867","code":"SPC-07","name":"Maintenance Technician","description":"General mechanical equipment maintenance and repair."}]')
    WITH ([specialty_id] uniqueidentifier '$.specialty_id', [code] nvarchar(max) '$.code', [name] nvarchar(max) '$.name', [description] nvarchar(max) '$.description');
    IF (SELECT COUNT(*) FROM dbo.[StaffSpecialty]) <> 7 THROW 51234, 'Seed count mismatch for StaffSpecialty.', 1;
    INSERT dbo.[TaskType] ([task_type_id], [code], [name], [description], [required_specialty_id], [source_category])
    SELECT [task_type_id], [code], [name], [description], [required_specialty_id], [source_category]
    FROM OPENJSON(CONVERT(nvarchar(max), N'') + N'[{"task_type_id":"69C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-01","name":"Open Additional Checkout","description":"Open and operate an additional checkout to reduce a long queue.","required_specialty_id":"38C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Long Queue"},{"task_type_id":"70C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-02","name":"Support Checkout Service","description":"Assist checkout service to reduce excessive customer waiting time.","required_specialty_id":"38C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Excessive Waiting Time"},{"task_type_id":"85C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-05","name":"Reinforce Checkout Capacity","description":"Reinforce active checkout capacity when service capacity is insufficient.","required_specialty_id":"38C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Checkout Capacity Issue"},{"task_type_id":"77C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-03","name":"Redirect Customer Flow","description":"Redirect customers to reduce congestion and maintain safe movement.","required_specialty_id":"3FC1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Overcrowding \/ Congestion"},{"task_type_id":"A8C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-10","name":"Remove Pathway Obstruction","description":"Remove or safely control an obstruction affecting a customer or staff pathway.","required_specialty_id":"3FC1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Pathway Obstruction"},{"task_type_id":"8CC1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-06","name":"Clean Liquid Spill","description":"Contain and clean a confirmed liquid spill using approved safety procedures.","required_specialty_id":"46C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Spills"},{"task_type_id":"AFC1423E-F36B-1410-8' +
        N'EA3-00A58C1F9867","code":"TT-11","name":"Clean Affected Area","description":"Clean and restore an area reported for a cleanliness problem.","required_specialty_id":"46C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Cleanliness Problems"},{"task_type_id":"7EC1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-04","name":"Manage Congested Access","description":"Secure and manage access around a congested area.","required_specialty_id":"4DC1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Overcrowding \/ Congestion"},{"task_type_id":"B6C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-12","name":"Isolate Hazardous Area","description":"Isolate access to a confirmed hazardous area before corrective work proceeds.","required_specialty_id":"4DC1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Safety Hazards"},{"task_type_id":"D2C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-16","name":"Respond to Fallen Person","description":"Secure the scene, assess immediate safety and notify the Operator; request qualified emergency assistance when indicated.","required_specialty_id":"4DC1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Safety Hazards"},{"task_type_id":"93C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-07","name":"Repair Electrical Equipment","description":"Inspect and repair an electrical equipment fault within qualified responsibility.","required_specialty_id":"54C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Equipment Faults"},{"task_type_id":"BDC1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-13","name":"Resolve Electrical Hazard","description":"Correct a confirmed electrical hazard after the area is safely isolated.","required_specialty_id":"54C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Safety Hazards"},{"task_type_id":"9AC1423E-F36B-1410-8EA3' +
        N'-00A58C1F9867","code":"TT-08","name":"Repair Plumbing Equipment","description":"Inspect and repair a plumbing equipment fault within qualified responsibility.","required_specialty_id":"5BC1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Equipment Faults"},{"task_type_id":"C4C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-14","name":"Resolve Plumbing Hazard","description":"Correct a confirmed plumbing hazard within qualified responsibility.","required_specialty_id":"5BC1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Safety Hazards"},{"task_type_id":"A1C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-09","name":"Repair General Equipment","description":"Inspect and repair a general mechanical equipment fault.","required_specialty_id":"62C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Equipment Faults"},{"task_type_id":"CBC1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-15","name":"Resolve Mechanical Hazard","description":"Correct a confirmed mechanical hazard within qualified responsibility.","required_specialty_id":"62C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Safety Hazards"}]')
    WITH ([task_type_id] uniqueidentifier '$.task_type_id', [code] nvarchar(max) '$.code', [name] nvarchar(max) '$.name', [description] nvarchar(max) '$.description', [required_specialty_id] uniqueidentifier '$.required_specialty_id', [source_category] nvarchar(max) '$.source_category');
    IF (SELECT COUNT(*) FROM dbo.[TaskType]) <> 16 THROW 51234, 'Seed count mismatch for TaskType.', 1;
    INSERT dbo.[OperationalEventType] ([event_type_id], [code], [name], [description], [measurement_type], [status])
    SELECT [event_type_id], [code], [name], [description], [measurement_type], [status]
    FROM OPENJSON(N'[{"event_type_id":"A976BFD1-125B-4EEC-96FF-0B1A94B15F9F","code":"CHECKOUT_CAPACITY","name":"Checkout Capacity Issue","description":null,"measurement_type":"CHECKOUT_CAPACITY","status":"ACTIVE"},{"event_type_id":"5408F066-5F5C-47EB-A175-136E889F5DDF","code":"CONGESTION","name":"Overcrowding \/ Congestion","description":null,"measurement_type":"CROWD_DENSITY","status":"ACTIVE"},{"event_type_id":"DDE08EA2-42FC-4B62-9A94-53389FC4367E","code":"LONG_QUEUE","name":"Long Queue","description":null,"measurement_type":"QUEUE_LENGTH","status":"ACTIVE"},{"event_type_id":"105F035D-703E-4B15-AB8A-5B6CAD7F0FEA","code":"EXCESSIVE_WAIT","name":"Excessive Waiting Time","description":null,"measurement_type":"WAITING_TIME","status":"ACTIVE"}]')
    WITH ([event_type_id] uniqueidentifier '$.event_type_id', [code] nvarchar(max) '$.code', [name] nvarchar(max) '$.name', [description] nvarchar(max) '$.description', [measurement_type] nvarchar(max) '$.measurement_type', [status] nvarchar(max) '$.status');
    IF (SELECT COUNT(*) FROM dbo.[OperationalEventType]) <> 4 THROW 51234, 'Seed count mismatch for OperationalEventType.', 1;
    INSERT dbo.[IncidentType] ([incident_type_id], [code], [name], [description], [requires_before_photo], [status])
    SELECT [incident_type_id], [code], [name], [description], [requires_before_photo], [status]
    FROM OPENJSON(CONVERT(nvarchar(max), N'') + N'[{"incident_type_id":"E1C7423E-F36B-1410-8EA1-00A58C1F9867","code":"LONG_QUEUE","name":"Long Queue","description":null,"requires_before_photo":false,"status":"ACTIVE"},{"incident_type_id":"E7C7423E-F36B-1410-8EA1-00A58C1F9867","code":"EXCESSIVE_WAITING_TIME","name":"Excessive Waiting Time","description":null,"requires_before_photo":false,"status":"ACTIVE"},{"incident_type_id":"EDC7423E-F36B-1410-8EA1-00A58C1F9867","code":"OVERCROWDING_CONGESTION","name":"Overcrowding \/ Congestion","description":null,"requires_before_photo":false,"status":"ACTIVE"},{"incident_type_id":"F3C7423E-F36B-1410-8EA1-00A58C1F9867","code":"CHECKOUT_CAPACITY_ISSUE","name":"Checkout Capacity Issue","description":null,"requires_before_photo":false,"status":"ACTIVE"},{"incident_type_id":"F9C7423E-F36B-1410-8EA1-00A58C1F9867","code":"SPILL_BROKEN_EQUIPMENT","name":"Spill \/ Broken Equipment","description":null,"requires_before_photo":true,"status":"ACTIVE"},{"incident_type_id":"FFC7423E-F36B-1410-8EA1-00A58C1F9867","code":"EQUIPMENT_MALFUNCTION","name":"Equipment Malfunction","description":null,"requires_before_photo":false,"status":"ACTIVE"},{"incident_type_id":"05C8423E-F36B-1410-8EA1-00A58C1F9867","code":"PATHWAY_OBSTRUCTION","name":"Pathway Obstruction","description":null,"requires_before_photo":true,"status":"ACTIVE"},{"incident_type_id":"0BC8423E-F36B-1410-8EA1-00A58C1F9867","code":"CLEANLINESS_ISSUE","name":"Cleanliness Issue","description":null,"requires_before_photo":true,"status":"ACTIVE"},{"incident_type_id":"11C8423E-F36B-1410-8EA1-00A58C1F9867","code":"SAFETY_HAZARD","name":"Safety Hazard","description":null,"requires_before_photo":true,"status":"ACTIVE"},{"incident_type_id":"17C8423E-F36B-1410-8EA1-00A58C1F9867","code":"OTHER_OPERATIONAL_ISSUE","name":"Other Operational Issue","descript' +
        N'ion":null,"requires_before_photo":false,"status":"ACTIVE"}]')
    WITH ([incident_type_id] uniqueidentifier '$.incident_type_id', [code] nvarchar(max) '$.code', [name] nvarchar(max) '$.name', [description] nvarchar(max) '$.description', [requires_before_photo] bit '$.requires_before_photo', [status] nvarchar(max) '$.status');
    IF (SELECT COUNT(*) FROM dbo.[IncidentType]) <> 10 THROW 51234, 'Seed count mismatch for IncidentType.', 1;
    INSERT dbo.[SLAPolicy] ([policy_id], [problem_domain], [event_type_id], [incident_type_id], [task_type_id], [priority_code], [response_target_sec], [resolution_target_sec], [offer_timeout_sec], [warning_percent], [is_enabled], [version])
    SELECT [policy_id], [problem_domain], [event_type_id], [incident_type_id], [task_type_id], [priority_code], [response_target_sec], [resolution_target_sec], [offer_timeout_sec], [warning_percent], [is_enabled], [version]
    FROM OPENJSON(CONVERT(nvarchar(max), N'') + N'[{"policy_id":"D9C1423E-F36B-1410-8EA3-00A58C1F9867","problem_domain":"INCIDENT","event_type_id":null,"incident_type_id":"0BC8423E-F36B-1410-8EA1-00A58C1F9867","task_type_id":null,"priority_code":"LOW","response_target_sec":600,"resolution_target_sec":7200,"offer_timeout_sec":90,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"E0C1423E-F36B-1410-8EA3-00A58C1F9867","problem_domain":"INCIDENT","event_type_id":null,"incident_type_id":"FFC7423E-F36B-1410-8EA1-00A58C1F9867","task_type_id":null,"priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"E7C1423E-F36B-1410-8EA3-00A58C1F9867","problem_domain":"INCIDENT","event_type_id":null,"incident_type_id":"05C8423E-F36B-1410-8EA1-00A58C1F9867","task_type_id":null,"priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"EEC1423E-F36B-1410-8EA3-00A58C1F9867","problem_domain":"INCIDENT","event_type_id":null,"incident_type_id":"11C8423E-F36B-1410-8EA1-00A58C1F9867","task_type_id":null,"priority_code":"CRITICAL","response_target_sec":60,"resolution_target_sec":900,"offer_timeout_sec":20,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"F5C1423E-F36B-1410-8EA3-00A58C1F9867","problem_domain":"INCIDENT","event_type_id":null,"incident_type_id":"F9C7423E-F36B-1410-8EA1-00A58C1F9867","task_type_id":null,"priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"C3BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_' +
        N'type_id":"69C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"C5BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"70C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"MEDIUM","response_target_sec":300,"resolution_target_sec":3600,"offer_timeout_sec":60,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"C7BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"77C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"CRITICAL","response_target_sec":60,"resolution_target_sec":900,"offer_timeout_sec":20,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"C9BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"7EC1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"CRITICAL","response_target_sec":60,"resolution_target_sec":900,"offer_timeout_sec":20,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"CBBD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"85C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"MEDIUM","response_target_sec":300,"resolution_target_sec":3600,"offer_timeout_sec":60,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"CDBD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"8CC1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,' +
        N'"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"CFBD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"93C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"D1BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"9AC1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"D3BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"A1C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"D5BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"A8C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"D7BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"AFC1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"LOW","response_target_sec":600,"resolution_target_sec":7200,"offer_timeout_sec":90,"warning_percent":80,"is_enabled":true,"version":1},{"' +
        N'policy_id":"70C269E5-B18C-495A-82AA-2D58969CA699","problem_domain":"OPERATIONAL_EVENT","event_type_id":"A976BFD1-125B-4EEC-96FF-0B1A94B15F9F","incident_type_id":null,"task_type_id":null,"priority_code":"MEDIUM","response_target_sec":300,"resolution_target_sec":3600,"offer_timeout_sec":60,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"AB08E9B4-9B1B-45D5-B0E6-76C43949CFBE","problem_domain":"OPERATIONAL_EVENT","event_type_id":"5408F066-5F5C-47EB-A175-136E889F5DDF","incident_type_id":null,"task_type_id":null,"priority_code":"CRITICAL","response_target_sec":60,"resolution_target_sec":900,"offer_timeout_sec":20,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"F33DBAAA-A8C5-48BA-93E3-9BEC922C473E","problem_domain":"OPERATIONAL_EVENT","event_type_id":"DDE08EA2-42FC-4B62-9A94-53389FC4367E","incident_type_id":null,"task_type_id":null,"priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"433C8283-1D6A-4CBB-BD9D-ED09DA11B52D","problem_domain":"OPERATIONAL_EVENT","event_type_id":"105F035D-703E-4B15-AB8A-5B6CAD7F0FEA","incident_type_id":null,"task_type_id":null,"priority_code":"MEDIUM","response_target_sec":300,"resolution_target_sec":3600,"offer_timeout_sec":60,"warning_percent":80,"is_enabled":true,"version":1}]')
    WITH ([policy_id] uniqueidentifier '$.policy_id', [problem_domain] nvarchar(max) '$.problem_domain', [event_type_id] uniqueidentifier '$.event_type_id', [incident_type_id] uniqueidentifier '$.incident_type_id', [task_type_id] uniqueidentifier '$.task_type_id', [priority_code] nvarchar(max) '$.priority_code', [response_target_sec] int '$.response_target_sec', [resolution_target_sec] int '$.resolution_target_sec', [offer_timeout_sec] int '$.offer_timeout_sec', [warning_percent] int '$.warning_percent', [is_enabled] bit '$.is_enabled', [version] int '$.version');
    IF (SELECT COUNT(*) FROM dbo.[SLAPolicy]) <> 20 THROW 51234, 'Seed count mismatch for SLAPolicy.', 1;
    INSERT dbo.[SLAPolicyAction] ([action_id], [policy_id], [target_role_id], [action_type], [execution_mode], [condition_json], [action_parameters_json], [is_enabled])
    SELECT [action_id], [policy_id], [target_role_id], [action_type], [execution_mode], [condition_json], [action_parameters_json], [is_enabled]
    FROM OPENJSON(CONVERT(nvarchar(max), N'') + N'[{"action_id":"05D6750E-782B-42F4-BABE-764C11C7B80F","policy_id":"70C269E5-B18C-495A-82AA-2D58969CA699","target_role_id":"ACF5423E-F36B-1410-8EA0-00A58C1F9867","action_type":"NOTIFY_OPERATOR","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"WARNING\"}","action_parameters_json":"{}","is_enabled":true},{"action_id":"9C2DB118-721B-46CB-9984-83E9C9F130B0","policy_id":"70C269E5-B18C-495A-82AA-2D58969CA699","target_role_id":null,"action_type":"CREATE_OPERATIONAL_TASK","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"CRITICAL\"}","action_parameters_json":"{\"taskTypeCode\":\"TT-05\"}","is_enabled":true},{"action_id":"BA1FA062-3836-421D-B13B-B34F099D6A26","policy_id":"AB08E9B4-9B1B-45D5-B0E6-76C43949CFBE","target_role_id":null,"action_type":"CREATE_OPERATIONAL_TASK","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"CRITICAL\"}","action_parameters_json":"{\"taskTypeCode\":\"TT-03\"}","is_enabled":true},{"action_id":"9B0B8914-77A8-47B4-A1BF-B3896C0545EC","policy_id":"AB08E9B4-9B1B-45D5-B0E6-76C43949CFBE","target_role_id":"ACF5423E-F36B-1410-8EA0-00A58C1F9867","action_type":"NOTIFY_OPERATOR","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"WARNING\"}","action_parameters_json":"{}","is_enabled":true},{"action_id":"92139AEA-0620-4241-97F9-BDC668A79EF6","policy_id":"F33DBAAA-A8C5-48BA-93E3-9BEC922C473E","target_role_id":null,"action_type":"CREATE_OPERATIONAL_TASK","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"CRITICAL\"}","action_parameters_json":"{\"taskTypeCode\":\"TT-03\"}","is_enabled":true},{"action_id":"A448C7F2-6C9F-4FEE-B80D-C893EFB200AE","policy_id":"F33DBAAA-A8C5-48BA-93E3-9BEC922C473E","target_role_id":"ACF5423E-F36B-1410-8EA0-00A58C1F9867","action_type":"NOTIFY_OPERATOR","execution_mode' +
        N'":"AUTOMATIC","condition_json":"{\"alert_level\":\"WARNING\"}","action_parameters_json":"{}","is_enabled":true},{"action_id":"990ECD77-37CD-4608-A727-A51E0E66C0EE","policy_id":"433C8283-1D6A-4CBB-BD9D-ED09DA11B52D","target_role_id":"ACF5423E-F36B-1410-8EA0-00A58C1F9867","action_type":"NOTIFY_OPERATOR","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"WARNING\"}","action_parameters_json":"{}","is_enabled":true},{"action_id":"599B1329-45B1-479F-B704-C9FDAC6D926D","policy_id":"433C8283-1D6A-4CBB-BD9D-ED09DA11B52D","target_role_id":null,"action_type":"CREATE_OPERATIONAL_TASK","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"CRITICAL\"}","action_parameters_json":"{\"taskTypeCode\":\"TT-02\"}","is_enabled":true}]')
    WITH ([action_id] uniqueidentifier '$.action_id', [policy_id] uniqueidentifier '$.policy_id', [target_role_id] uniqueidentifier '$.target_role_id', [action_type] nvarchar(max) '$.action_type', [execution_mode] nvarchar(max) '$.execution_mode', [condition_json] nvarchar(max) '$.condition_json', [action_parameters_json] nvarchar(max) '$.action_parameters_json', [is_enabled] bit '$.is_enabled');
    IF (SELECT COUNT(*) FROM dbo.[SLAPolicyAction]) <> 8 THROW 51234, 'Seed count mismatch for SLAPolicyAction.', 1;

    -- Defense 1.1 demo seed. The entire reference and demo dataset commits together.
    DECLARE @DemoNow datetime2(3) = SYSUTCDATETIME();
    DECLARE @DemoLocal datetime2(3) = DATEADD(hour, 7, @DemoNow);
    DECLARE @MinuteAnchor datetime2(0) = '20000101';
    DECLARE @DemoStart datetime2(0) = DATEADD(minute, DATEDIFF(minute, @MinuteAnchor, @DemoLocal) + 10, @MinuteAnchor);
    DECLARE @DemoEnd datetime2(0) = DATEADD(hour, 8, @DemoStart);
    DECLARE @DemoDay date = CONVERT(date, @DemoStart);
    DECLARE @DemoTomorrow date = DATEADD(day, 1, @DemoDay);
    DECLARE @DemoTomorrowWeek date = DATEADD(day, -(DATEDIFF(day, '19000101', @DemoTomorrow) % 7), @DemoTomorrow);
    DECLARE @DemoMonday date = DATEADD(day, -(DATEDIFF(day, '19000101', @DemoDay) % 7), @DemoDay);
    DECLARE @DemoNextMonday date = DATEADD(day, 7, @DemoMonday);
    -- Keep the swap week separate from the next-day shift week. Each has its own Morning Shift.
    -- The earliest peer-swap slot (Tuesday 08:00) also needs more than 48 hours of lead time.
    IF @DemoTomorrowWeek = @DemoNextMonday
       OR DATEADD(hour, 32, CONVERT(datetime2(0), @DemoNextMonday)) <= DATEADD(hour, 48, @DemoLocal)
        SET @DemoNextMonday = DATEADD(day, 7, @DemoNextMonday);
    DECLARE @DemoHistoryDay date = DATEADD(day, -2, @DemoDay);
    DECLARE @DemoHistoryAt datetime2(3) = DATEADD(hour, 3, CONVERT(datetime2(3), @DemoHistoryDay));
    DECLARE @LateShiftEnd datetime2(0) = DATEADD(minute, 30, @DemoStart);
    DECLARE @LateShiftStart datetime2(0) = DATEADD(hour, -4, @LateShiftEnd);
    DECLARE @LateShiftDay date = CONVERT(date, @LateShiftStart);
    DECLARE @LateShiftWeek date = DATEADD(day, -(DATEDIFF(day, '19000101', @LateShiftDay) % 7), @LateShiftDay);
    DECLARE @DemoStoreId uniqueidentifier = NEWID();
    -- Preserve the floor IDs used by the uploaded map URLs and by storage ownership checks.
    -- These authenticated Main API URLs reference the uploaded Cloudinary floor plans.
    DECLARE @RetailFloorId uniqueidentifier = 'ae4e2bca-d3e9-45a2-be17-07e3d1d36ac8';
    DECLARE @SupportFloorId uniqueidentifier = '76fe662d-9209-4c08-a1f4-7dc4d4be8728';

    INSERT dbo.Supermarket (supermarket_id, code, name, address, status, created_at, updated_at)
    VALUES (@DemoStoreId, 'DEMO-MAIN', N'Riverside Supermarket', N'Riverside district', 'ACTIVE', @DemoNow, @DemoNow);

    INSERT dbo.Floor (floor_id, supermarket_id, floor_number, name, map_asset_url, map_width, map_height, created_at, updated_at)
    VALUES (@RetailFloorId, @DemoStoreId, 1, N'First Floor',
            N'https://supermarket-api.kitsuracloud.com/api/floors/ae4e2bca-d3e9-45a2-be17-07e3d1d36ac8/map?v=cld1%3Av5ydvdcv%3Aae4e2bcad3e945a2be1707e3d1d36ac8%3Ae8474578dbf9c7627857593db45fbd70%3Ajpg', NULL, NULL, @DemoNow, @DemoNow),
           (@SupportFloorId, @DemoStoreId, 3, N'Service Floor',
            N'https://supermarket-api.kitsuracloud.com/api/floors/76fe662d-9209-4c08-a1f4-7dc4d4be8728/map?v=cld1%3Av5ydvdcv%3A76fe662d92094c08a1f47dc4d4be8728%3A8107ce34e9d9ebd1710d2da92f937815%3Apng', 1573, 1000, @DemoNow, @DemoNow);
    IF @@ROWCOUNT <> 2 THROW 51242, 'Expected two demo floors with their uploaded maps.', 1;

    -- Demo layout captured from Main. Rectangle bounds use normalized map coordinates.
    INSERT dbo.Zone (zone_id, floor_id, code, name, zone_type, map_polygon, status, created_at, updated_at, color_hex, area_m2, min_staff)
    SELECT z.zone_id, z.floor_id, z.code, z.name, z.zone_type,
           (SELECT p.x AS [X], p.y AS [Y]
            FROM (VALUES (1, z.left_x, z.top_y), (2, z.right_x, z.top_y),
                         (3, z.right_x, z.bottom_y), (4, z.left_x, z.bottom_y)) p(ordinal, x, y)
            ORDER BY p.ordinal FOR JSON PATH),
           z.status, @DemoNow, @DemoNow, z.color, z.area_m2, z.min_staff
    FROM (VALUES
        ('7ec1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-CHECKOUT-1', N'Checkout 1', 'CHECKOUT', 'ACTIVE', '#3B82F6', NULL, 0,
         0.34027343596191134, 0.5843577856138671, 0.43022378240562553, 0.8290358073104884),
        ('80c1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-CHECKOUT-2', N'Checkout 2', 'CHECKOUT', 'ACTIVE', '#2563EB', NULL, 0,
         0.4334990917559756, 0.5824025423800873, 0.5136731068045356, 0.8270805640767086),
        ('82c1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-AISLE', N'Household Aisle', 'STORE_AISLE', 'ACTIVE', '#22C55E', NULL, 0,
         0.41236788013955616, 0.18608951353244024, 0.5310751806644282, 0.5523646270408215),
        ('88c1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-ENTRANCE', N'Store Entrance', 'ENTRANCE', 'ACTIVE', '#14B8A6', NULL, 0,
         0.43, 0.885, 0.552, 0.97),
        ('8ac1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-EXIT', N'Customer Exit', 'ENTRANCE', 'ACTIVE', '#64748B', NULL, 0,
         0.598, 0.885, 0.692, 0.97),
        ('8cc1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-BEVERAGES', N'Beverage Aisle', 'STORE_AISLE', 'ACTIVE', '#0EA5E9', NULL, 0,
         0.17868241684633912, 0.19, 0.28931008959990606, 0.5582304462474591),
        ('8ec1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-SNACKS', N'Snack Aisle', 'STORE_AISLE', 'ACTIVE', '#F97316', NULL, 0,
         0.2911746015777795, 0.19, 0.4092603791432303, 0.5543199597798993),
        ('90c1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-CARE', N'Personal Care', 'STORE_AISLE', 'ACTIVE', '#EC4899', NULL, 0,
         0.5316966467234593, 0.19, 0.6659415091303503, 0.5523646270408215),
        ('92c1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-DAIRY', N'Dairy & Refrigerated', 'STORE_AISLE', 'ACTIVE', '#06B6D4', NULL, 0,
         0.121, 0.07, 0.558, 0.17),
        ('94c1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-FROZEN', N'Frozen Foods', 'STORE_AISLE', 'ACTIVE', '#6366F1', NULL, 0,
         0.66, 0.066, 0.849, 0.164),
        ('96c1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-PRODUCE', N'Fresh Produce', 'STORE_AISLE', 'ACTIVE', '#84CC16', NULL, 0,
         0.05, 0.126, 0.1805469288242126, 0.5640962654540966),
        ('98c1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-BAKERY', N'Bakery', 'STORE_AISLE', 'ACTIVE', '#B45309', NULL, 0,
         0.052, 0.665, 0.199, 0.828),
        ('9ac1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-STORAGE', N'Stockroom', 'STAFF_SERVICE', 'ACTIVE', '#78716C', NULL, 0,
         0.865, 0.028, 0.981, 0.19),
        ('3aaea4dd-f18a-4b08-81bb-db56f1880cc5', @RetailFloorId, 'GENERAL-MERCHANDISE', N'General Merchandise', 'STORE_AISLE', 'ACTIVE', '#3B82F6', 30, 0,
         0.6845866289090853, 0.19552732180546864, 0.8362336789766488, 0.5709397510302731),
        ('9cc1433e-f36b-1410-8ea4-00a58c1f9867', @SupportFloorId, 'D1-SUPPORT', N'Maintenance Room', 'STAFF_SERVICE', 'ACTIVE', '#8B5CF6', NULL, 0,
         0.055624626306689004, 0.07949324340613372, 0.4323741437344818, 0.5574463085474658),
        ('9ec1433e-f36b-1410-8ea4-00a58c1f9867', @SupportFloorId, 'D1-BREAK', N'Staff Break Room', 'STAFF_SERVICE', 'ACTIVE', '#64748B', NULL, 0,
         0.44157860572650076, 0.08446153984712389, 0.8, 0.55),
        ('a9a113fd-4e53-4805-ab1f-aa1d1aedbd6e', @SupportFloorId, 'STAFF-LOCKERS-ROOM', N'Staff Lockers Room', 'STAFF_SERVICE', 'ACTIVE', '#3B82F6', NULL, 0,
         0.05065255643209974, 0.6677431399928259, 0.32224983914259764, 0.9588870581122293),
        ('5dd37942-10d8-44f4-bcf9-f36e0eeb8f4f', @SupportFloorId, 'STOCKROOM', N'Stockroom', 'STAFF_SERVICE', 'ACTIVE', '#EC4899', 20, 0,
         0.8001863715372414, 0.0755185744128685, 0.9735859854794757, 0.5594335861861108)
    ) z(zone_id, floor_id, code, name, zone_type, status, color, area_m2, min_staff, left_x, top_y, right_x, bottom_y);
    IF @@ROWCOUNT <> 18 THROW 51243, 'Expected 18 demo zones from the saved layout.', 1;

    -- Store each pair in both directions, as the zone-adjacency API does.
    INSERT dbo.ZoneAdjacency (zone_id, adjacent_zone_id, created_at)
    SELECT direction.zone_id, direction.adjacent_zone_id, @DemoNow
    FROM (VALUES
        ('D1-AISLE', 'D1-CHECKOUT-1'),
        ('D1-AISLE', 'D1-CHECKOUT-2'),
        ('D1-AISLE', 'D1-DAIRY'),
        ('D1-BAKERY', 'D1-ENTRANCE'),
        ('D1-BAKERY', 'D1-PRODUCE'),
        ('D1-BEVERAGES', 'D1-DAIRY'),
        ('D1-BEVERAGES', 'D1-PRODUCE'),
        ('D1-BEVERAGES', 'D1-SNACKS'),
        ('D1-DAIRY', 'D1-FROZEN'),
        ('D1-FROZEN', 'D1-STORAGE'),
        ('D1-BREAK', 'D1-SUPPORT'),
        ('D1-BREAK', 'STAFF-LOCKERS-ROOM'),
        ('D1-SUPPORT', 'STAFF-LOCKERS-ROOM'),
        ('STAFF-LOCKERS-ROOM', 'STOCKROOM')
    ) pair(left_code, right_code)
    JOIN dbo.Zone a ON a.code = pair.left_code
    JOIN dbo.Zone b ON b.code = pair.right_code AND b.floor_id = a.floor_id
    CROSS APPLY (VALUES (a.zone_id, b.zone_id), (b.zone_id, a.zone_id)) direction(zone_id, adjacent_zone_id);
    IF @@ROWCOUNT <> 28 THROW 51240, 'Expected 14 bidirectional demo adjacency pairs.', 1;

    -- Checkout 3 is created through the demo UI. All camera ROIs are drawn during the demo.
    INSERT dbo.CheckoutCounter (zone_id, code, name, is_enabled, created_at, updated_at)
    SELECT z.zone_id, c.code, c.name, 0, @DemoNow, @DemoNow
    FROM dbo.Zone z
    JOIN (VALUES ('D1-CHECKOUT-1', 'C01', N'Checkout Counter 1'),
                 ('D1-CHECKOUT-2', 'C02', N'Checkout Counter 2')) c(zone_code, code, name)
      ON c.zone_code = z.code;
    IF @@ROWCOUNT <> 2 THROW 51241, 'Expected two seeded checkout counters.', 1;

    DECLARE @DemoAccounts table (
        code nvarchar(50) PRIMARY KEY, email nvarchar(255) NOT NULL UNIQUE, full_name nvarchar(150) NOT NULL,
        role_name nvarchar(50) NOT NULL, account_number int NOT NULL, specialty_code nvarchar(100) NULL,
        demo_password varchar(36) NOT NULL, password_hash nvarchar(500) NULL
    );
    INSERT @DemoAccounts (code, email, full_name, role_name, account_number, specialty_code, demo_password)
    VALUES ('D1-ADMIN', 'admin@gmail.com', N'Store Admin', 'ADMIN', 0, NULL, 'admin123@'),
           ('D1-OPERATOR-A', 'operator@gmail.com', N'Operations Lead', 'OPERATOR', 0, NULL, 'oper123@'),
           ('D1-OPERATOR-B', 'operator1@gmail.com', N'Operations Assistant', 'OPERATOR', 1, NULL, 'oper123@'),
           ('D1-MANAGER', 'manager@gmail.com', N'Store Manager', 'MANAGER', 0, NULL, 'manager123@'),
           ('D1-MANAGER-B', 'manager1@gmail.com', N'Assistant Manager', 'MANAGER', 1, NULL, 'manager123@');

    -- Keep roster ordering, but number demo email addresses within each staff specialty.
    WITH DemoStaff AS (
        SELECT g.prefix, g.email_prefix, g.display_name, g.specialty_code, s.suffix, s.number AS specialty_number,
               g.email_offset + s.number - 1 AS account_number
        FROM (VALUES ('CASHIER', 'cashier', N'Cashier', 'SPC-01', 3, 0),
                     ('FLOOR', 'floorstaff', N'Floor Staff', 'SPC-02', 6, 8),
                     ('CLEANER', 'janitor', N'Cleaner', 'SPC-03', 6, 14),
                     ('SECURITY', 'security', N'Security Guard', 'SPC-04', 4, 20),
                     ('ELECTRICIAN', 'electrician', N'Electrician', 'SPC-05', 4, 24),
                     ('PLUMBER', 'plumber', N'Plumber', 'SPC-06', 2, 28),
                     ('TECHNICIAN', 'technician', N'Technician', 'SPC-07', 2, 30))
                     g(prefix, email_prefix, display_name, specialty_code, staff_count, email_offset)
        CROSS JOIN (VALUES ('A', 1), ('B', 2), ('C', 3), ('D', 4),
                           ('E', 5), ('F', 6), ('G', 7), ('H', 8)) s(suffix, number)
        WHERE s.number <= g.staff_count
    )
    INSERT @DemoAccounts (code, email, full_name, role_name, account_number, specialty_code, demo_password)
    SELECT CONCAT('D1-', prefix, '-', suffix), CONCAT(email_prefix, specialty_number, '@gmail.com'),
           CONCAT(display_name, N' ', suffix), 'STAFF', account_number, specialty_code, 'staff123@'
    FROM DemoStaff;

    -- ASP.NET Identity V3 password format used by Back-End PasswordService.
    -- PBKDF2-HMAC-SHA512, 100,000 rounds, fresh 16-byte salt per account, first 32 bytes of block 1.
    DECLARE @AccountCode nvarchar(50), @Password varchar(36);
    DECLARE demo_accounts CURSOR LOCAL FAST_FORWARD FOR SELECT code, demo_password FROM @DemoAccounts ORDER BY code;
    OPEN demo_accounts;
    FETCH NEXT FROM demo_accounts INTO @AccountCode, @Password;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        DECLARE @Salt binary(16) = CRYPT_GEN_RANDOM(16);
        DECLARE @PasswordBytes varbinary(36) = CONVERT(varbinary(36), @Password);
        DECLARE @InnerPad varbinary(128) = 0x, @OuterPad varbinary(128) = 0x;
        DECLARE @ByteIndex int = 1, @KeyByte int;
        WHILE @ByteIndex <= 128
        BEGIN
            SET @KeyByte = CASE WHEN @ByteIndex <= DATALENGTH(@PasswordBytes)
                                THEN CONVERT(int, SUBSTRING(@PasswordBytes, @ByteIndex, 1)) ELSE 0 END;
            SET @InnerPad = @InnerPad + CONVERT(binary(1), @KeyByte ^ 54);
            SET @OuterPad = @OuterPad + CONVERT(binary(1), @KeyByte ^ 92);
            SET @ByteIndex += 1;
        END;

        DECLARE @U binary(64) = HASHBYTES('SHA2_512', @OuterPad + HASHBYTES('SHA2_512', @InnerPad + @Salt + 0x00000001));
        DECLARE @Part1 bigint = CONVERT(bigint, SUBSTRING(@U, 1, 8)), @Part2 bigint = CONVERT(bigint, SUBSTRING(@U, 9, 8)),
                @Part3 bigint = CONVERT(bigint, SUBSTRING(@U, 17, 8)), @Part4 bigint = CONVERT(bigint, SUBSTRING(@U, 25, 8));
        DECLARE @Round int = 1;
        WHILE @Round < 100000
        BEGIN
            SET @U = HASHBYTES('SHA2_512', @OuterPad + HASHBYTES('SHA2_512', @InnerPad + @U));
            SET @Part1 = @Part1 ^ CONVERT(bigint, SUBSTRING(@U, 1, 8));
            SET @Part2 = @Part2 ^ CONVERT(bigint, SUBSTRING(@U, 9, 8));
            SET @Part3 = @Part3 ^ CONVERT(bigint, SUBSTRING(@U, 17, 8));
            SET @Part4 = @Part4 ^ CONVERT(bigint, SUBSTRING(@U, 25, 8));
            SET @Round += 1;
        END;

        DECLARE @IdentityV3 binary(61) = 0x0100000002000186A000000010 + @Salt
            + CONVERT(binary(8), @Part1) + CONVERT(binary(8), @Part2) + CONVERT(binary(8), @Part3) + CONVERT(binary(8), @Part4);
        UPDATE @DemoAccounts
        SET password_hash = CAST(N'' AS xml).value('xs:base64Binary(sql:variable("@IdentityV3"))', 'nvarchar(500)')
        WHERE code = @AccountCode;
        FETCH NEXT FROM demo_accounts INTO @AccountCode, @Password;
    END;
    CLOSE demo_accounts;
    DEALLOCATE demo_accounts;

    INSERT dbo.UserAccount (role_id, email, password_hash, full_name, status, created_at, updated_at, code, specialty_id)
    SELECT r.role_id, a.email, a.password_hash, a.full_name, 'ACTIVE', @DemoNow, @DemoNow, a.code, sp.specialty_id
    FROM @DemoAccounts a JOIN dbo.Role r ON r.name = a.role_name
    LEFT JOIN dbo.StaffSpecialty sp ON sp.code = a.specialty_code
    WHERE a.specialty_code IS NULL OR sp.specialty_id IS NOT NULL;
    IF @@ROWCOUNT <> 32 THROW 51235, 'Expected 32 Defense demo accounts.', 1;

    -- Review and activate these drafts after installing and testing the actual camera ROIs.
    DECLARE @DemoAdminId uniqueidentifier = (SELECT user_id FROM dbo.UserAccount WHERE code = 'D1-ADMIN');
    DECLARE @QueueConfig1 uniqueidentifier = NEWID(), @QueueConfig2 uniqueidentifier = NEWID();
    INSERT dbo.MonitoringConfiguration (config_id, zone_id, name, confidence_threshold, status, created_by_user_id, created_at, updated_at)
    SELECT v.config_id, z.zone_id, v.name, 0.50, 'DRAFT', @DemoAdminId, @DemoNow, @DemoNow
    FROM (VALUES (@QueueConfig1, 'D1-CHECKOUT-1', N'Checkout 1 Queue Monitoring'),
                 (@QueueConfig2, 'D1-CHECKOUT-2', N'Checkout 2 Queue Monitoring')) v(config_id, zone_code, name)
    JOIN dbo.Zone z ON z.code = v.zone_code;

    INSERT dbo.MonitoringRule (config_id, event_type_id, outcome_type, warning_threshold, critical_threshold,
                               threshold_unit, sustain_sec, cooldown_sec, clear_duration_sec, parameters_json, enabled, created_at, updated_at)
    SELECT v.config_id, t.event_type_id, 'OPERATIONAL_EVENT', v.warning, v.critical, v.unit,
           5, 30, 5, v.parameters, 1, @DemoNow, @DemoNow
    FROM (VALUES (@QueueConfig1, 'LONG_QUEUE', 3.00, 5.00, 'PEOPLE', N'{"warningExitThreshold":2,"criticalExitThreshold":4}'),
                 (@QueueConfig2, 'LONG_QUEUE', 3.00, 5.00, 'PEOPLE', N'{"warningExitThreshold":2,"criticalExitThreshold":4}'))
                 v(config_id, event_code, warning, critical, unit, parameters)
    JOIN dbo.OperationalEventType t ON t.code = v.event_code AND t.status = 'ACTIVE';
    IF @@ROWCOUNT <> 2 THROW 51239, 'Expected two Defense demo monitoring rules.', 1;

    DECLARE @LiveShift uniqueidentifier = NEWID();
    DECLARE @TomorrowShift uniqueidentifier = NEWID();
    DECLARE @LateShift uniqueidentifier = NEWID();
    DECLARE @SwapShift uniqueidentifier = NEWID();
    DECLARE @SecondSwapShift uniqueidentifier = NEWID();
    DECLARE @ConflictMorning uniqueidentifier = NEWID();
    DECLARE @ConflictAfternoon uniqueidentifier = NEWID();
    INSERT dbo.Shift (shift_id, supermarket_id, name, start_time, end_time, status, created_at, updated_at, week_start)
    VALUES (@LiveShift, @DemoStoreId, N'Demo Operations Shift', CONVERT(time(0), @DemoStart), CONVERT(time(0), @DemoEnd), 'ACTIVE', @DemoNow, @DemoNow, @DemoMonday),
           (@TomorrowShift, @DemoStoreId, N'Morning Shift', '08:00', '16:00', 'ACTIVE', @DemoNow, @DemoNow, @DemoTomorrowWeek),
           (@LateShift, @DemoStoreId, N'Maintenance Closing Shift', CONVERT(time(0), @LateShiftStart), CONVERT(time(0), @LateShiftEnd), 'ACTIVE', @DemoNow, @DemoNow, @LateShiftWeek),
           (@SwapShift, @DemoStoreId, N'Morning Shift', '08:00', '16:00', 'ACTIVE', @DemoNow, @DemoNow, @DemoNextMonday),
           (@SecondSwapShift, @DemoStoreId, N'Morning Shift', '08:00', '16:00', 'ACTIVE', @DemoNow, @DemoNow, DATEADD(day, 7, @DemoNextMonday)),
           (@ConflictMorning, @DemoStoreId, N'Morning Shift', '08:00', '16:00', 'ACTIVE', @DemoNow, @DemoNow, DATEADD(day, 14, @DemoNextMonday)),
           (@ConflictAfternoon, @DemoStoreId, N'Afternoon Shift', '12:00', '20:00', 'ACTIVE', @DemoNow, @DemoNow, DATEADD(day, 14, @DemoNextMonday));

    DECLARE @DemoSlots table (
        assignment_id uniqueidentifier DEFAULT NEWID(), code nvarchar(50), shift_id uniqueidentifier,
        work_date date, zone_code nvarchar(50), status nvarchar(40) DEFAULT 'SCHEDULED',
        PRIMARY KEY (code, shift_id, work_date)
    );
    INSERT @DemoSlots (code, shift_id, work_date, zone_code)
    VALUES ('D1-CASHIER-A', @LiveShift, @DemoDay, 'D1-CHECKOUT-1'), ('D1-CASHIER-B', @LiveShift, @DemoDay, 'D1-CHECKOUT-2'),
           ('D1-CASHIER-A', @TomorrowShift, @DemoTomorrow, 'D1-CHECKOUT-1'),
           ('D1-CLEANER-A', @LiveShift, @DemoDay, 'D1-AISLE'), ('D1-CLEANER-B', @LiveShift, @DemoDay, 'D1-AISLE'),
           ('D1-FLOOR-B', @LiveShift, @DemoDay, 'D1-AISLE'),
           ('D1-SECURITY-A', @LiveShift, @DemoDay, 'D1-SUPPORT'),
           ('D1-ELECTRICIAN-A', @LiveShift, @DemoDay, 'D1-SUPPORT'),
           ('D1-CLEANER-C', @LateShift, @LateShiftDay, 'D1-SUPPORT'),
           ('D1-CASHIER-A', @SecondSwapShift, DATEADD(day, 8, @DemoNextMonday), 'D1-AISLE'),
           ('D1-CASHIER-B', @SecondSwapShift, DATEADD(day, 9, @DemoNextMonday), 'D1-AISLE'),
           ('D1-CASHIER-A', @SecondSwapShift, DATEADD(day, 10, @DemoNextMonday), 'D1-AISLE'),
           ('D1-CASHIER-A', @ConflictMorning, DATEADD(day, 15, @DemoNextMonday), 'D1-AISLE'),
           ('D1-CASHIER-B', @ConflictAfternoon, DATEADD(day, 15, @DemoNextMonday), 'D1-AISLE'),
           ('D1-CASHIER-A', @ConflictMorning, DATEADD(day, 17, @DemoNextMonday), 'D1-AISLE');
    INSERT @DemoSlots (code, shift_id, work_date, zone_code, status)
    VALUES ('D1-CASHIER-C', @ConflictMorning, DATEADD(day, 18, @DemoNextMonday), 'D1-AISLE', 'DRAFT');

    INSERT dbo.ShiftAssignment (shift_assignment_id, user_id, shift_id, work_date, status, created_at, updated_at)
    SELECT s.assignment_id, u.user_id, s.shift_id, s.work_date, s.status, @DemoNow, @DemoNow
    FROM @DemoSlots s JOIN dbo.UserAccount u ON u.code = s.code;
    IF @@ROWCOUNT <> 16 THROW 51236, 'Expected 16 Defense demo shift assignments.', 1;

    INSERT dbo.StaffZoneAssignment (shift_assignment_id, zone_id, status, assigned_at)
    SELECT s.assignment_id, z.zone_id, 'ACTIVE', @DemoNow
    FROM @DemoSlots s JOIN dbo.Zone z ON z.code = s.zone_code;
    IF @@ROWCOUNT <> 16 THROW 51237, 'Expected 16 Defense demo zone assignments.', 1;

    -- An existing Manager-help request for the DS-04b duplicate request check.
    INSERT dbo.ShiftSwapRequest (request_type, requested_by_user_id, requester_shift_assignment_id,
                                reason_code, note, status, created_at, updated_at, expires_at)
    SELECT 'COVER', a.user_id, a.shift_assignment_id, 'PERSONAL', N'D1 demo pending cover', 'PENDING_MANAGER',
           @DemoNow, @DemoNow, DATEADD(hour, 1, CONVERT(datetime2(3), a.work_date))
    FROM dbo.ShiftAssignment a JOIN dbo.UserAccount u ON u.user_id = a.user_id
    WHERE a.shift_id = @ConflictMorning AND a.work_date = DATEADD(day, 17, @DemoNextMonday) AND u.code = 'D1-CASHIER-A';
    IF @@ROWCOUNT <> 1 THROW 51238, 'Expected one Defense demo pending cover request.', 1;

    -- DS-05a uses Household Aisle over T-2 through T-1. The history camera has no active stream.
    DECLARE @HistoryCamera uniqueidentifier = NEWID();
    DECLARE @HistoryZone uniqueidentifier = (SELECT zone_id FROM dbo.Zone WHERE code = 'D1-AISLE');
    DECLARE @HistoryReporter uniqueidentifier = (SELECT user_id FROM dbo.UserAccount WHERE code = 'D1-CLEANER-A');
    DECLARE @HistoryFloorStaff uniqueidentifier = (SELECT user_id FROM dbo.UserAccount WHERE code = 'D1-FLOOR-A');
    DECLARE @HistoryOperator uniqueidentifier = (SELECT user_id FROM dbo.UserAccount WHERE code = 'D1-OPERATOR-A');
    DECLARE @HistoryEventType uniqueidentifier = (SELECT event_type_id FROM dbo.OperationalEventType WHERE code = 'CONGESTION');
    DECLARE @HistoryIncidentType uniqueidentifier = (SELECT incident_type_id FROM dbo.IncidentType WHERE code = 'SPILL_BROKEN_EQUIPMENT');
    DECLARE @HistoryFlowTaskType uniqueidentifier = (SELECT task_type_id FROM dbo.TaskType WHERE code = 'TT-03');
    DECLARE @HistorySpillTaskType uniqueidentifier = (SELECT task_type_id FROM dbo.TaskType WHERE code = 'TT-06');
    DECLARE @WarningEvent uniqueidentifier = NEWID(), @CriticalEvent uniqueidentifier = NEWID();
    DECLARE @FirstReport uniqueidentifier = NEWID(), @SecondReport uniqueidentifier = NEWID();
    DECLARE @ClosedIncident uniqueidentifier = NEWID(), @DismissedIncident uniqueidentifier = NEWID();
    DECLARE @HistorySecondDayAt datetime2(3) = DATEADD(day, 1, @DemoHistoryAt);
    DECLARE @A1Report uniqueidentifier = NEWID(), @A1Incident uniqueidentifier = NEWID();
    DECLARE @A1Reporter uniqueidentifier = (SELECT user_id FROM dbo.UserAccount WHERE code = 'D1-CLEANER-B');

    INSERT dbo.Camera (camera_id, floor_id, code, name, status, health_status, created_at, updated_at)
    VALUES (@HistoryCamera, @RetailFloorId, 'CAM-D1-HISTORY', N'Household Aisle Archive', 'INACTIVE', 'UNKNOWN', @DemoHistoryAt, @DemoHistoryAt);

    INSERT dbo.OperationalEvent (event_id, camera_id, zone_id, metric_value, detected_at, metadata_json, status, created_at,
                                 event_type_id, priority, last_observed_at, cleared_at, updated_at)
    SELECT v.event_id, @HistoryCamera, @HistoryZone, v.metric_value, v.detected_at, N'{"demo":true}', 'CLEARED', v.detected_at,
           @HistoryEventType, v.priority, DATEADD(minute, 5, v.detected_at), DATEADD(minute, 5, v.detected_at), DATEADD(minute, 5, v.detected_at)
    FROM (VALUES (@WarningEvent, 3, @DemoHistoryAt, 'WARNING'),
                 (@CriticalEvent, 5, @HistorySecondDayAt, 'CRITICAL')) v(event_id, metric_value, detected_at, priority);

    INSERT dbo.StaffReport (report_id, reported_by_user_id, zone_id, title, status, confirmed_at, classified_at,
                            created_at, updated_at, location_description, incident_type_id, report_category)
    SELECT v.report_id, @HistoryReporter, @HistoryZone, v.title, 'CONFIRMED', v.reported_at, v.reported_at,
           v.reported_at, v.reported_at, v.location, @HistoryIncidentType, 'POTENTIAL_INCIDENT'
    FROM (VALUES (@FirstReport, N'Spill Near Shelf H1', DATEADD(hour, 1, @DemoHistoryAt), N'End of rack H1'),
                 (@SecondReport, N'Spill Near Shelf H2', DATEADD(hour, 2, @HistorySecondDayAt), N'End of rack H2')) v(report_id, title, reported_at, location);

    INSERT dbo.Incident (incident_id, incident_type_id, zone_id, reported_by_user_id, source_type, title,
                         status, status_reason, closed_at, created_at, updated_at, staff_report_id)
    SELECT v.incident_id, @HistoryIncidentType, @HistoryZone, @HistoryReporter, 'STAFF_REPORT', r.title,
           v.status, v.reason, DATEADD(minute, 20, r.created_at), r.created_at, DATEADD(minute, 20, r.created_at), r.report_id
    FROM (VALUES (@ClosedIncident, @FirstReport, 'CLOSED', NULL),
                 (@DismissedIncident, @SecondReport, 'DISMISSED', N'D1 Analytics comparison fixture')) v(incident_id, report_id, status, reason)
    JOIN dbo.StaffReport r ON r.report_id = v.report_id;

    INSERT dbo.Task (incident_id, zone_id, title, priority, status, current_assignee_user_id, verification_mode,
                     verified_by_user_id, verified_at, created_at, updated_at, origin_type, event_id, rejection_count, task_type_id)
    VALUES (NULL, @HistoryZone, N'Redirect Customers in Household Aisle', 'CRITICAL', 'VERIFIED', @HistoryFloorStaff, 'MANUAL',
            @HistoryOperator, DATEADD(minute, 5, @HistorySecondDayAt), @HistorySecondDayAt, DATEADD(minute, 5, @HistorySecondDayAt),
            'OPERATIONAL_EVENT', @CriticalEvent, 0, @HistoryFlowTaskType),
           (@ClosedIncident, @HistoryZone, N'Clean Spill Near Shelf H1', 'HIGH', 'VERIFIED', @HistoryReporter, 'MANUAL',
            @HistoryOperator, DATEADD(minute, 80, @DemoHistoryAt), DATEADD(hour, 1, @DemoHistoryAt), DATEADD(minute, 80, @DemoHistoryAt),
            'INCIDENT', NULL, 0, @HistorySpillTaskType),
           (@DismissedIncident, @HistoryZone, N'Clean Spill Near Shelf H2', 'HIGH', 'CANCELLED', NULL, 'MANUAL',
            NULL, NULL, DATEADD(hour, 2, @HistorySecondDayAt), DATEADD(minute, 140, @HistorySecondDayAt),
            'INCIDENT', NULL, 0, @HistorySpillTaskType);

    -- DS-02b finds this open Incident by Zone and type. The tester uploads the new report photo in Mobile.
    -- A reset just before midnight can schedule T on the next day. Keep A1 out of the T-1 report.
    DECLARE @DemoDayStartUtc datetime2(3) = DATEADD(hour, -7, CONVERT(datetime2(3), @DemoDay));
    DECLARE @A1ReportedAt datetime2(3) = CASE WHEN @DemoNow < @DemoDayStartUtc THEN @DemoDayStartUtc ELSE @DemoNow END;
    INSERT dbo.StaffReport (report_id, reported_by_user_id, zone_id, title, description, original_input_json, status, confirmed_at,
                            classified_at, created_at, updated_at, location_description, incident_type_id, report_category)
    VALUES (@A1Report, @A1Reporter, @HistoryZone, N'Spill Near Shelf A1',
            N'Water was found on the floor near shelf A1 in Household Aisle.', N'{"confirmedTaskTypeCodes":["TT-06"]}',
            'CONFIRMED', @A1ReportedAt, @A1ReportedAt, @A1ReportedAt, @A1ReportedAt, N'Near shelf A1', @HistoryIncidentType, 'POTENTIAL_INCIDENT');
    INSERT dbo.Incident (incident_id, incident_type_id, zone_id, reported_by_user_id, source_type, title,
                         description, status, created_at, updated_at, staff_report_id)
    SELECT @A1Incident, incident_type_id, zone_id, reported_by_user_id, 'STAFF_REPORT', title,
           description, 'DETECTED', @A1ReportedAt, @A1ReportedAt, report_id
    FROM dbo.StaffReport WHERE report_id = @A1Report;

    COMMIT TRANSACTION;

    SELECT DB_NAME() AS database_name, @DemoDay AS demo_date_vietnam,
           @DemoStart AS shift_start_vietnam, @DemoEnd AS shift_end_vietnam,
           @LateShiftEnd AS maintenance_shift_end_vietnam, DATEADD(minute, -2, @LateShiftEnd) AS test_handle_later_at_vietnam,
           @DemoNextMonday AS first_swap_week, DATEADD(day, 7, @DemoNextMonday) AS second_swap_week,
           DATEADD(day, 14, @DemoNextMonday) AS conflict_test_week, DATEADD(day, 21, @DemoNextMonday) AS empty_publish_week,
           @DemoHistoryDay AS analytics_from, DATEADD(day, 1, @DemoHistoryDay) AS analytics_to, 'Household Aisle' AS analytics_zone,
           DATEADD(day, -30, @DemoDay) AS empty_analytics_from, DATEADD(day, -29, @DemoDay) AS empty_analytics_to,
           2 AS expected_events, 1 AS expected_incidents, 3 AS expected_tasks,
           @DemoLocal AS seed_at_vietnam, @DemoTomorrow AS tomorrow_shift_date_vietnam;

    SELECT @A1Incident AS a1_open_incident_id, @WarningEvent AS analytics_warning_event_id, @CriticalEvent AS analytics_critical_event_id,
           @ClosedIncident AS analytics_closed_incident_id, @DismissedIncident AS analytics_dismissed_incident_id,
           (SELECT task_id FROM dbo.Task WHERE incident_id = @DismissedIncident) AS task_from_dismissed_incident_id;

    -- The demo login password is fixed by role. Only salted hashes are written to dbo.UserAccount.
    SELECT role_name, email, demo_password, full_name, specialty_code FROM @DemoAccounts
    ORDER BY CASE role_name WHEN 'ADMIN' THEN 1 WHEN 'OPERATOR' THEN 2 WHEN 'STAFF' THEN 3 ELSE 4 END, account_number;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
SET NOEXEC OFF;
GO
