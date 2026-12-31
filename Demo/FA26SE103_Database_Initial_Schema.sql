-- FA26SE103 schema reset. Run against the user database selected in your SQL client.
-- WARNING: Deletes ALL user tables and their data in that database before recreating this schema.
-- Manager demo uses Vietnam today. Set @ManagerDemo = 0 below for the original council scenario.
-- After success, the results show the demo dates and fixed application logins for this demo.
-- Camera streams, floor-plan uploads, and mobile push registration need the running application.
-- Includes V23 activation fields. Seeded demo accounts remain ACTIVE with their fixed passwords;
-- invitation/first-password setup applies only to accounts subsequently created through Admin.
-- Current Backend still expects legacy nullable columns/index names; checks below forbid their obsolete Incident paths.
-- Run as one script in one SQL Server session. Verify the selected database before execution.
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
EXEC sys.sp_set_session_context N'ManagerDemo', NULL;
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
	[warning_threshold] [decimal](18, 4) NULL,
	[critical_threshold] [decimal](18, 4) NULL,
	[threshold_unit] [nvarchar](30) NULL,
	[sustain_sec] [int] NOT NULL,
	[cooldown_sec] [int] NOT NULL,
	[parameters_json] [nvarchar](max) NULL,
	[enabled] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](3) NOT NULL,
	[event_type_id] [uniqueidentifier] NULL,
	[incident_type_id] [uniqueidentifier] NULL,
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
	[task_type_id] [uniqueidentifier] NULL,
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
	[required_specialty_id] [uniqueidentifier] NULL,
	[status] [nvarchar](20) NOT NULL CONSTRAINT [DF_TaskType_Status] DEFAULT (N'ACTIVE') CONSTRAINT [CK_TaskType_Status] CHECK ([status] IN (N'ACTIVE', N'INACTIVE')),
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
	[temporary_password_issued_at] [datetime2](3) NULL,
	[temporary_password_expires_at] [datetime2](3) NULL,
	[invitation_email_status] [varchar](16) NULL,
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
CREATE UNIQUE NONCLUSTERED INDEX [UX_MonitoringRule_Config_IncidentType] ON [dbo].[MonitoringRule] ([config_id], [incident_type_id]) WHERE [outcome_type]=N'INCIDENT' AND [incident_type_id] IS NOT NULL;
GO

CREATE UNIQUE NONCLUSTERED INDEX [UX_MonitoringRule_Config_EventType] ON [dbo].[MonitoringRule]
(
	[config_id] ASC,
	[event_type_id] ASC
)
WHERE ([outcome_type]=N'OPERATIONAL_EVENT' AND [event_type_id] IS NOT NULL)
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
CREATE NONCLUSTERED INDEX [IX_SLAPolicyAction_TaskTypeId] ON [dbo].[SLAPolicyAction]
(
	[task_type_id] ASC
)
WHERE ([task_type_id] IS NOT NULL)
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
-- Five-minute UTC intervals. One observation stream per camera, never sum overlapping cameras.
CREATE TABLE dbo.TrafficMetricBucket (
    zone_id uniqueidentifier NOT NULL REFERENCES dbo.Zone(zone_id),
    bucket_utc datetime2(0) NOT NULL,
    camera_id uniqueidentifier NOT NULL REFERENCES dbo.Camera(camera_id),
    configuration_key nvarchar(128) NOT NULL,
    observed_seconds int NOT NULL,
    people_seconds bigint NOT NULL,
    queue_seconds bigint NULL,
    max_wait_seconds int NULL CONSTRAINT CK_TrafficMetricBucket_Wait CHECK (max_wait_seconds >= 0),
    source_type nvarchar(20) NOT NULL CONSTRAINT DF_TrafficMetricBucket_Source DEFAULT (N'LIVE')
        CONSTRAINT CK_TrafficMetricBucket_Source CHECK (source_type IN (N'LIVE', N'RECORDED')),
    CONSTRAINT PK_TrafficMetricBucket PRIMARY KEY(zone_id,bucket_utc,camera_id,source_type),
    CONSTRAINT CK_TrafficMetricBucket_Valid CHECK (observed_seconds BETWEEN 1 AND 300
        AND people_seconds >= 0 AND queue_seconds >= 0 AND DATEPART(second,bucket_utc)=0 AND DATEPART(minute,bucket_utc)%5=0)
);

-- V35: five-minute totals per checkout counter.
CREATE TABLE dbo.CheckoutMetricBucket (
    -- The Zone comes from the counter. A counter with history can be disabled, not deleted.
    checkout_counter_id uniqueidentifier NOT NULL REFERENCES dbo.CheckoutCounter(checkout_counter_id),
    bucket_utc datetime2(0) NOT NULL,
    camera_id uniqueidentifier NOT NULL REFERENCES dbo.Camera(camera_id),
    source_type nvarchar(20) NOT NULL CONSTRAINT CK_CheckoutMetricBucket_Source CHECK (source_type IN (N'LIVE', N'RECORDED')),
    observed_seconds int NOT NULL,
    -- NULL means not measured, never zero.
    staffed_seconds int NULL,
    busy_seconds int NULL,
    finished_waits int NOT NULL,
    total_wait_seconds int NOT NULL,
    served_count int NOT NULL,
    left_count int NOT NULL,
    lost_count int NOT NULL,
    CONSTRAINT PK_CheckoutMetricBucket PRIMARY KEY(checkout_counter_id,bucket_utc,camera_id,source_type),
    CONSTRAINT CK_CheckoutMetricBucket_Interval CHECK (observed_seconds BETWEEN 1 AND 300
        AND DATEPART(second,bucket_utc)=0 AND DATEPART(minute,bucket_utc)%5=0),
    CONSTRAINT CK_CheckoutMetricBucket_Use CHECK (staffed_seconds BETWEEN 0 AND observed_seconds AND busy_seconds BETWEEN 0 AND staffed_seconds),
    CONSTRAINT CK_CheckoutMetricBucket_Counts CHECK (finished_waits >= 0 AND total_wait_seconds >= 0 AND served_count >= finished_waits
        AND left_count >= 0 AND lost_count >= 0)
);
CREATE INDEX IX_CheckoutMetricBucket_Period ON dbo.CheckoutMetricBucket(source_type,bucket_utc);

-- V35: confirmed task types of a Staff Report.
CREATE TABLE dbo.StaffReportTaskType (
    report_id uniqueidentifier NOT NULL REFERENCES dbo.StaffReport(report_id),
    task_type_id uniqueidentifier NOT NULL REFERENCES dbo.TaskType(task_type_id),
    CONSTRAINT PK_StaffReportTaskType PRIMARY KEY (report_id, task_type_id)
);
CREATE INDEX IX_StaffReportTaskType_Task ON dbo.StaffReportTaskType(task_type_id);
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
ALTER TABLE [dbo].[MonitoringRule] WITH CHECK ADD CONSTRAINT [FK_MonitoringRule_IncidentType] FOREIGN KEY ([incident_type_id]) REFERENCES [dbo].[IncidentType] ([incident_type_id]);
GO

ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [FK_MonitoringRule_Configuration] FOREIGN KEY([config_id])
REFERENCES [dbo].[MonitoringConfiguration] ([config_id])
GO
ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [FK_MonitoringRule_Configuration]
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
ALTER TABLE [dbo].[SLAPolicyAction]  WITH CHECK ADD  CONSTRAINT [FK_SLAPolicyAction_TaskType] FOREIGN KEY([task_type_id])
REFERENCES [dbo].[TaskType] ([task_type_id])
GO
ALTER TABLE [dbo].[SLAPolicyAction] CHECK CONSTRAINT [FK_SLAPolicyAction_TaskType]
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
ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [CK_Incident_Closure] CHECK  ((([status]=N'DISMISSED' OR [status]=N'CLOSED') AND [closed_at] IS NOT NULL OR NOT ([status]=N'DISMISSED' OR [status]=N'CLOSED') AND [closed_at] IS NULL))
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_Closure]
GO
ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [CK_Incident_MitigatedAt] CHECK  (([mitigated_at] IS NULL OR [mitigated_at]>=[created_at]))
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_MitigatedAt]
GO
ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [CK_Incident_Reason] CHECK  ((NOT ([status]=N'DISMISSED') OR [status_reason] IS NOT NULL AND len(ltrim(rtrim([status_reason])))>(0)))
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_Reason]
GO
ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [CK_Incident_SlaSnapshotJson] CHECK  (([sla_snapshot_json] IS NULL OR isjson([sla_snapshot_json])=(1)))
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_SlaSnapshotJson]
GO
ALTER TABLE [dbo].[Incident] WITH CHECK ADD CONSTRAINT [CK_Incident_Source] CHECK ([source_type]=N'STAFF_REPORT' AND [staff_report_id] IS NOT NULL OR [source_type]=N'AI_DETECTION' AND [staff_report_id] IS NULL AND [reported_by_user_id] IS NULL)
GO
ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_Source]
GO
ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [CK_Incident_Status] CHECK  (([status]=N'DISMISSED' OR [status]=N'CLOSED' OR [status]=N'PENDING_VERIFICATION' OR [status]=N'IN_HANDLING' OR [status]=N'DISPATCHED' OR [status]=N'DETECTED'))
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
ALTER TABLE [dbo].[MonitoringRule] WITH CHECK ADD CONSTRAINT [CK_MonitoringRule_ExactlyOneOutcome] CHECK (([outcome_type]=N'OPERATIONAL_EVENT' AND [event_type_id] IS NOT NULL AND [incident_type_id] IS NULL) OR ([outcome_type]=N'INCIDENT' AND [event_type_id] IS NULL AND [incident_type_id] IS NOT NULL))
GO
ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_ExactlyOneOutcome]
GO
ALTER TABLE [dbo].[MonitoringRule] WITH CHECK ADD CONSTRAINT [CK_MonitoringRule_OutcomeType] CHECK ([outcome_type] IN (N'OPERATIONAL_EVENT', N'INCIDENT'))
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
ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringRule_Thresholds] CHECK (([outcome_type]=N'INCIDENT' AND [warning_threshold] IS NULL AND [critical_threshold] IS NULL) OR ([outcome_type]=N'OPERATIONAL_EVENT' AND [warning_threshold] IS NOT NULL AND [critical_threshold] IS NOT NULL AND [warning_threshold]>=(0) AND [critical_threshold]>[warning_threshold]))
GO
ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_Thresholds]
GO
ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringRule_Unit] CHECK (([outcome_type]=N'INCIDENT' AND [threshold_unit] IS NULL) OR ([outcome_type]=N'OPERATIONAL_EVENT' AND [threshold_unit] IS NOT NULL AND len(ltrim(rtrim([threshold_unit])))>(0)))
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
ALTER TABLE [dbo].[UserAccount]  WITH CHECK ADD  CONSTRAINT [CK_UserAccount_Status] CHECK (status IN ('ACTIVE','DISABLED','PENDING_ACTIVATION'))
GO
ALTER TABLE [dbo].[UserAccount] CHECK CONSTRAINT [CK_UserAccount_Status]
GO
ALTER TABLE dbo.UserAccount WITH CHECK ADD CONSTRAINT CK_UserAccount_TemporaryPassword CHECK (
    (temporary_password_issued_at IS NULL AND temporary_password_expires_at IS NULL AND status <> 'PENDING_ACTIVATION')
    OR (temporary_password_issued_at IS NOT NULL AND temporary_password_expires_at IS NOT NULL
        AND temporary_password_expires_at > temporary_password_issued_at AND status IN ('PENDING_ACTIVATION','DISABLED')))
GO
ALTER TABLE dbo.UserAccount WITH CHECK ADD CONSTRAINT CK_UserAccount_InvitationEmail
    CHECK(invitation_email_status IS NULL OR invitation_email_status IN ('PENDING','SENT','UNCONFIRMED'))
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







-- Reference-data snapshot from FA26SE103_Dev (source selection supplied by the team).
-- Seed contains catalog/policy rows only; no users, credentials, or operational records.
-- Shared AI detection evidence: Fallen Person, Spill and Pathway Obstruction.
CREATE TABLE [dbo].[IncidentDetection] (
    [incident_id] [uniqueidentifier] NOT NULL,
    [camera_id] [uniqueidentifier] NOT NULL,
    [zone_id] [uniqueidentifier] NOT NULL,
    [ai_session_id] [uniqueidentifier] NOT NULL,
    [episode_id] [uniqueidentifier] NOT NULL,
    [track_id] [int] NULL,
    [detection_method] [nvarchar](30) NOT NULL,
    [confidence] [decimal](5,4) NOT NULL,
    [detected_at] [datetime2](3) NOT NULL,
    [last_observed_at] [datetime2](3) NOT NULL,
    [ended_at] [datetime2](3) NULL,
    [evidence_url] [nvarchar](1000) NULL,
    [metadata_json] [nvarchar](max) NULL,
    [created_at] [datetime2](3) NOT NULL CONSTRAINT [DF_IncidentDetection_CreatedAt] DEFAULT (sysutcdatetime()),
    [updated_at] [datetime2](3) NOT NULL CONSTRAINT [DF_IncidentDetection_UpdatedAt] DEFAULT (sysutcdatetime()),
    CONSTRAINT [PK_IncidentDetection] PRIMARY KEY CLUSTERED ([incident_id])
);
GO
ALTER TABLE [dbo].[IncidentDetection] WITH CHECK ADD CONSTRAINT [FK_IncidentDetection_Camera] FOREIGN KEY ([camera_id]) REFERENCES [dbo].[Camera] ([camera_id]);
GO
ALTER TABLE [dbo].[IncidentDetection] WITH CHECK ADD CONSTRAINT [FK_IncidentDetection_Incident] FOREIGN KEY ([incident_id]) REFERENCES [dbo].[Incident] ([incident_id]);
GO
ALTER TABLE [dbo].[IncidentDetection] WITH CHECK ADD CONSTRAINT [FK_IncidentDetection_Zone] FOREIGN KEY ([zone_id]) REFERENCES [dbo].[Zone] ([zone_id]);
GO
ALTER TABLE [dbo].[IncidentDetection] WITH CHECK ADD CONSTRAINT [CK_IncidentDetection_Confidence] CHECK ([confidence]>=(0) AND [confidence]<=(1));
GO
ALTER TABLE [dbo].[IncidentDetection] WITH CHECK ADD CONSTRAINT [CK_IncidentDetection_Metadata] CHECK ([metadata_json] IS NULL OR isjson([metadata_json])=(1));
GO
ALTER TABLE [dbo].[IncidentDetection] WITH CHECK ADD CONSTRAINT [CK_IncidentDetection_Method] CHECK ([detection_method] IN (N'POSE', N'BOX', N'OBSTRUCTION', N'SPILL'));
GO
ALTER TABLE [dbo].[IncidentDetection] WITH CHECK ADD CONSTRAINT [CK_IncidentDetection_Times] CHECK ([last_observed_at]>=[detected_at] AND ([ended_at] IS NULL OR [ended_at]>=[detected_at]));
GO
ALTER TABLE [dbo].[IncidentDetection] WITH CHECK ADD CONSTRAINT [CK_IncidentDetection_Track] CHECK ([track_id] IS NULL OR [track_id]>(0));
GO
CREATE NONCLUSTERED INDEX [IX_IncidentDetection_Camera_Zone_Open] ON [dbo].[IncidentDetection] ([camera_id], [zone_id]) WHERE ([ended_at] IS NULL);
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_IncidentDetection_Episode] ON [dbo].[IncidentDetection] ([ai_session_id], [episode_id]);
GO

BEGIN TRY
    BEGIN TRANSACTION;
    INSERT dbo.[Role] ([role_id], [name], [description])
    SELECT [role_id], [name], [description]
    FROM OPENJSON(CONVERT(nvarchar(max), N'') + N'[{"role_id":"A9F5423E-F36B-1410-8EA0-00A58C1F9867","name":"ADMIN","description":"System administrator"},{"role_id":"ACF5423E-F36B-1410-8EA0-00A58C1F9867","name":"OPERATOR","description":"Supermarket operations monitoring operator"},{"role_id":"AFF5423E-F36B-1410-8EA0-00A58C1F9867","name":"MANAGER","description":"Supermarket operations manager"},{"role_id":"B2F5423E-F36B-1410-8EA0-00A58C1F9867","name":"STAFF","description":"Operational staff member"}]')
    WITH ([role_id] uniqueidentifier '$.role_id', [name] nvarchar(max) '$.name', [description] nvarchar(max) '$.description');
    IF (SELECT COUNT(*) FROM dbo.[Role]) <> 4 THROW 51234, 'Seed count mismatch for Role.', 1;
    INSERT dbo.[StaffSpecialty] ([specialty_id], [code], [name], [description])
    SELECT [specialty_id], [code], [name], [description]
    FROM OPENJSON(CONVERT(nvarchar(max), N'') + N'[{"specialty_id":"38C1423E-F36B-1410-8EA3-00A58C1F9867","code":"SPC-01","name":"Cashier","description":"Checkout operation and customer transaction support."},{"specialty_id":"3FC1423E-F36B-1410-8EA3-00A58C1F9867","code":"SPC-02","name":"Floor Staff","description":"General sales-floor operations, customer flow and obstruction response."},{"specialty_id":"46C1423E-F36B-1410-8EA3-00A58C1F9867","code":"SPC-03","name":"Janitor","description":"Cleaning, spill containment and affected-area sanitation."},{"specialty_id":"4DC1423E-F36B-1410-8EA3-00A58C1F9867","code":"SPC-04","name":"Security Guard","description":"Area safety, access control and immediate scene security."},{"specialty_id":"54C1423E-F36B-1410-8EA3-00A58C1F9867","code":"SPC-05","name":"Electrician","description":"Qualified response to electrical equipment and electrical hazards."},{"specialty_id":"5BC1423E-F36B-1410-8EA3-00A58C1F9867","code":"SPC-06","name":"Plumber","description":"Qualified response to plumbing equipment and plumbing hazards."},{"specialty_id":"62C1423E-F36B-1410-8EA3-00A58C1F9867","code":"SPC-07","name":"Maintenance Technician","description":"General mechanical equipment maintenance and repair."}]')
    WITH ([specialty_id] uniqueidentifier '$.specialty_id', [code] nvarchar(max) '$.code', [name] nvarchar(max) '$.name', [description] nvarchar(max) '$.description');
    IF (SELECT COUNT(*) FROM dbo.[StaffSpecialty]) <> 7 THROW 51234, 'Seed count mismatch for StaffSpecialty.', 1;
    -- Keep the specialty identity and code so existing TaskType links remain valid.
    UPDATE dbo.[StaffSpecialty] SET [name] = N'Janitor' WHERE [code] = 'SPC-03';
    INSERT dbo.[TaskType] ([task_type_id], [code], [name], [description], [required_specialty_id], [source_category])
    SELECT [task_type_id], [code], [name], [description], [required_specialty_id], [source_category]
    FROM OPENJSON(CONVERT(nvarchar(max), N'') + N'[{"task_type_id":"69C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-01","name":"Open Additional Checkout","description":"Open and operate an additional checkout to reduce a long queue.","required_specialty_id":"38C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Long Queue"},{"task_type_id":"70C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-02","name":"Support Checkout Service","description":"Assist checkout service to reduce excessive customer waiting time.","required_specialty_id":"38C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Excessive Waiting Time"},{"task_type_id":"77C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-03","name":"Redirect Customer Flow","description":"Redirect customers to reduce congestion and maintain safe movement.","required_specialty_id":"3FC1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Overcrowding / Congestion"},{"task_type_id":"7EC1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-04","name":"Manage Congested Access","description":"Secure and manage access around a congested area.","required_specialty_id":"4DC1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Overcrowding / Congestion"},{"task_type_id":"85C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-05","name":"Reinforce Checkout Capacity","description":"Reinforce active checkout capacity when service capacity is insufficient.","required_specialty_id":"38C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Checkout Capacity Issue"},{"task_type_id":"8CC1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-06","name":"Clean Liquid Spill","description":"Contain and clean a confirmed liquid spill using approved safety procedures.","required_specialty_id":"46C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Spills"},{"task_type_id":"93C1423E-F36B-1410-8EA3-00A58C1F9867","code":"T' +
        N'T-07","name":"Repair Electrical Equipment","description":"Inspect and repair an electrical equipment fault within qualified responsibility.","required_specialty_id":"54C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Equipment Faults"},{"task_type_id":"9AC1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-08","name":"Repair Plumbing Equipment","description":"Inspect and repair a plumbing equipment fault within qualified responsibility.","required_specialty_id":"5BC1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Equipment Faults"},{"task_type_id":"A1C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-09","name":"Repair General Equipment","description":"Inspect and repair a general mechanical equipment fault.","required_specialty_id":"62C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Equipment Faults"},{"task_type_id":"A8C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-10","name":"Remove Pathway Obstruction","description":"Remove or safely control an obstruction affecting a customer or staff pathway.","required_specialty_id":"3FC1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Pathway Obstruction"},{"task_type_id":"AFC1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-11","name":"Clean Affected Area","description":"Clean and restore an area reported for a cleanliness problem.","required_specialty_id":"46C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Cleanliness Problems"},{"task_type_id":"D2C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-12","name":"Respond to Fallen Person","description":"Secure the scene, assess immediate safety and notify the Operator; request qualified emergency assistance when indicated.","required_specialty_id":null,"source_category":"Safety Hazards"}]')
    WITH ([task_type_id] uniqueidentifier '$.task_type_id', [code] nvarchar(max) '$.code', [name] nvarchar(max) '$.name', [description] nvarchar(max) '$.description', [required_specialty_id] uniqueidentifier '$.required_specialty_id', [source_category] nvarchar(max) '$.source_category');
    IF (SELECT COUNT(*) FROM dbo.[TaskType]) <> 12 THROW 51234, 'Seed count mismatch for TaskType.', 1;
    INSERT dbo.[OperationalEventType] ([event_type_id], [code], [name], [description], [measurement_type], [status])
    SELECT [event_type_id], [code], [name], [description], [measurement_type], [status]
    FROM OPENJSON(CONVERT(nvarchar(max), N'') + N'[{"event_type_id":"A976BFD1-125B-4EEC-96FF-0B1A94B15F9F","code":"CHECKOUT_CAPACITY","name":"Checkout Capacity Issue","description":null,"measurement_type":"CHECKOUT_CAPACITY","status":"ACTIVE"},{"event_type_id":"5408F066-5F5C-47EB-A175-136E889F5DDF","code":"CONGESTION","name":"Overcrowding / Congestion","description":null,"measurement_type":"CROWD_DENSITY","status":"ACTIVE"},{"event_type_id":"DDE08EA2-42FC-4B62-9A94-53389FC4367E","code":"LONG_QUEUE","name":"Long Queue","description":null,"measurement_type":"QUEUE_LENGTH","status":"ACTIVE"},{"event_type_id":"105F035D-703E-4B15-AB8A-5B6CAD7F0FEA","code":"EXCESSIVE_WAIT","name":"Excessive Waiting Time","description":null,"measurement_type":"WAITING_TIME","status":"ACTIVE"}]')
    WITH ([event_type_id] uniqueidentifier '$.event_type_id', [code] nvarchar(max) '$.code', [name] nvarchar(max) '$.name', [description] nvarchar(max) '$.description', [measurement_type] nvarchar(max) '$.measurement_type', [status] nvarchar(max) '$.status');
    IF (SELECT COUNT(*) FROM dbo.[OperationalEventType]) <> 4 THROW 51234, 'Seed count mismatch for OperationalEventType.', 1;
    INSERT dbo.[IncidentType] ([incident_type_id], [code], [name], [description], [requires_before_photo], [status])
    SELECT [incident_type_id], [code], [name], [description], [requires_before_photo], [status]
    FROM OPENJSON(CONVERT(nvarchar(max), N'') + N'[{"incident_type_id":"F9C7423E-F36B-1410-8EA1-00A58C1F9867","code":"SPILL_BROKEN_EQUIPMENT","name":"Spill","description":null,"requires_before_photo":true,"status":"ACTIVE"},{"incident_type_id":"FFC7423E-F36B-1410-8EA1-00A58C1F9867","code":"EQUIPMENT_MALFUNCTION","name":"Equipment Malfunction","description":null,"requires_before_photo":false,"status":"ACTIVE"},{"incident_type_id":"05C8423E-F36B-1410-8EA1-00A58C1F9867","code":"PATHWAY_OBSTRUCTION","name":"Pathway Obstruction","description":null,"requires_before_photo":true,"status":"ACTIVE"},{"incident_type_id":"0BC8423E-F36B-1410-8EA1-00A58C1F9867","code":"CLEANLINESS_ISSUE","name":"Cleanliness Issue","description":null,"requires_before_photo":true,"status":"ACTIVE"},{"incident_type_id":"B4DF433E-F36B-1410-8EA4-00A58C1F9867","code":"FALLEN_PERSON","name":"Fallen Person","description":"A person detected lying on the floor by the approved Fallen Person AI. Created directly from the validated detection.","requires_before_photo":false,"status":"INACTIVE"}]')
    WITH ([incident_type_id] uniqueidentifier '$.incident_type_id', [code] nvarchar(max) '$.code', [name] nvarchar(max) '$.name', [description] nvarchar(max) '$.description', [requires_before_photo] bit '$.requires_before_photo', [status] nvarchar(max) '$.status');
    IF (SELECT COUNT(*) FROM dbo.[IncidentType]) <> 5 THROW 51234, 'Seed count mismatch for IncidentType.', 1;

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
        ('EQUIPMENT_MALFUNCTION', 'TT-07'),
        ('EQUIPMENT_MALFUNCTION', 'TT-08'),
        ('EQUIPMENT_MALFUNCTION', 'TT-09'),
        ('PATHWAY_OBSTRUCTION', 'TT-10'),
        ('CLEANLINESS_ISSUE', 'TT-11'),
        ('FALLEN_PERSON', 'TT-12')
    ) m(parent_code, task_code)
    JOIN dbo.IncidentType p ON p.code = m.parent_code
    JOIN dbo.TaskType t ON t.code = m.task_code;
    IF (SELECT COUNT(*) FROM dbo.IncidentTypeTaskType) <> 7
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

    INSERT dbo.[SLAPolicy] ([policy_id], [problem_domain], [event_type_id], [incident_type_id], [task_type_id], [priority_code], [response_target_sec], [resolution_target_sec], [offer_timeout_sec], [warning_percent], [is_enabled], [version])
    SELECT [policy_id], [problem_domain], [event_type_id], [incident_type_id], [task_type_id], [priority_code], [response_target_sec], [resolution_target_sec], [offer_timeout_sec], [warning_percent], [is_enabled], [version]
    FROM OPENJSON(CONVERT(nvarchar(max), N'') + N'[{"policy_id":"D9C1423E-F36B-1410-8EA3-00A58C1F9867","problem_domain":"INCIDENT","event_type_id":null,"incident_type_id":"0BC8423E-F36B-1410-8EA1-00A58C1F9867","task_type_id":null,"priority_code":"LOW","response_target_sec":600,"resolution_target_sec":7200,"offer_timeout_sec":90,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"E0C1423E-F36B-1410-8EA3-00A58C1F9867","problem_domain":"INCIDENT","event_type_id":null,"incident_type_id":"FFC7423E-F36B-1410-8EA1-00A58C1F9867","task_type_id":null,"priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"E7C1423E-F36B-1410-8EA3-00A58C1F9867","problem_domain":"INCIDENT","event_type_id":null,"incident_type_id":"05C8423E-F36B-1410-8EA1-00A58C1F9867","task_type_id":null,"priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"F5C1423E-F36B-1410-8EA3-00A58C1F9867","problem_domain":"INCIDENT","event_type_id":null,"incident_type_id":"F9C7423E-F36B-1410-8EA1-00A58C1F9867","task_type_id":null,"priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"C3BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_' +
        N'type_id":"69C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"C5BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"70C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"MEDIUM","response_target_sec":300,"resolution_target_sec":3600,"offer_timeout_sec":60,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"C7BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"77C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":60,"resolution_target_sec":900,"offer_timeout_sec":20,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"C9BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"7EC1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":60,"resolution_target_sec":900,"offer_timeout_sec":20,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"CBBD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"85C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"MEDIUM","response_target_sec":300,"resolution_target_sec":3600,"offer_timeout_sec":60,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"CDBD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"8CC1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,"resolut' +
        N'ion_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"CFBD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"93C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"D1BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"9AC1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"D3BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"A1C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"D5BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"A8C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"D7BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"AFC1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"LOW","response_target_sec":600,"resolution_target_sec":7200,"offer_timeout_sec":90,"warning_percent":80,"is_enabled":true,"version":1},{"policy_i' +
        N'd":"BBDF433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"INCIDENT","event_type_id":null,"incident_type_id":"B4DF433E-F36B-1410-8EA4-00A58C1F9867","task_type_id":null,"priority_code":"CRITICAL","response_target_sec":60,"resolution_target_sec":900,"offer_timeout_sec":20,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"70C269E5-B18C-495A-82AA-2D58969CA699","problem_domain":"OPERATIONAL_EVENT","event_type_id":"A976BFD1-125B-4EEC-96FF-0B1A94B15F9F","incident_type_id":null,"task_type_id":null,"priority_code":"MEDIUM","response_target_sec":300,"resolution_target_sec":3600,"offer_timeout_sec":60,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"AB08E9B4-9B1B-45D5-B0E6-76C43949CFBE","problem_domain":"OPERATIONAL_EVENT","event_type_id":"5408F066-5F5C-47EB-A175-136E889F5DDF","incident_type_id":null,"task_type_id":null,"priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":900,"offer_timeout_sec":60,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"56DE0047-8962-4BCE-A18A-CEB1F92FF256","problem_domain":"OPERATIONAL_EVENT","event_type_id":"DDE08EA2-42FC-4B62-9A94-53389FC4367E","incident_type_id":null,"task_type_id":null,"priority_code":"HIGH","response_target_sec":120,"resolution_target_sec":1200,"offer_timeout_sec":60,"warning_percent":80,"is_enabled":true,"version":6},{"policy_id":"433C8283-1D6A-4CBB-BD9D-ED09DA11B52D","problem_domain":"OPERATIONAL_EVENT","event_type_id":"105F035D-703E-4B15-AB8A-5B6CAD7F0FEA","incident_type_id":null,"task_type_id":null,"priority_code":"MEDIUM","response_target_sec":300,"resolution_target_sec":3600,"offer_timeout_sec":60,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"E424B732-535A-43DF-9A77-034281DCB156","problem_domain":"STANDALONE_TASK","event_type_id":null,"i' +
        N'ncident_type_id":null,"task_type_id":"D2C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1}]')
    WITH ([policy_id] uniqueidentifier '$.policy_id', [problem_domain] nvarchar(max) '$.problem_domain', [event_type_id] uniqueidentifier '$.event_type_id', [incident_type_id] uniqueidentifier '$.incident_type_id', [task_type_id] uniqueidentifier '$.task_type_id', [priority_code] nvarchar(max) '$.priority_code', [response_target_sec] int '$.response_target_sec', [resolution_target_sec] int '$.resolution_target_sec', [offer_timeout_sec] int '$.offer_timeout_sec', [warning_percent] int '$.warning_percent', [is_enabled] bit '$.is_enabled', [version] int '$.version');
    IF (SELECT COUNT(*) FROM dbo.[SLAPolicy]) <> 21 THROW 51234, 'Seed count mismatch for SLAPolicy.', 1;
    IF EXISTS (
        SELECT t.task_type_id FROM dbo.TaskType t
        LEFT JOIN dbo.SLAPolicy p ON p.task_type_id = t.task_type_id AND p.problem_domain = 'STANDALONE_TASK' AND p.is_enabled = 1
        GROUP BY t.task_type_id HAVING COUNT(p.policy_id) <> 1
    ) THROW 51234, 'Each demo task type needs one enabled standalone policy.', 1;
    INSERT dbo.[SLAPolicyAction] ([action_id], [policy_id], [target_role_id], [task_type_id], [action_type], [execution_mode], [condition_json], [action_parameters_json], [is_enabled])
    SELECT [action_id], [policy_id], [target_role_id], [task_type_id], [action_type], [execution_mode], [condition_json], [action_parameters_json], [is_enabled]
    FROM OPENJSON(CONVERT(nvarchar(max), N'') + N'[{"action_id":"12876E6D-F13C-468C-9864-5C148617D07B","policy_id":"56DE0047-8962-4BCE-A18A-CEB1F92FF256","target_role_id":"ACF5423E-F36B-1410-8EA0-00A58C1F9867","action_type":"NOTIFY_OPERATOR","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"WARNING\"}","action_parameters_json":"{\"title\":null,\"instructions\":null}","is_enabled":true},{"action_id":"05D6750E-782B-42F4-BABE-764C11C7B80F","policy_id":"70C269E5-B18C-495A-82AA-2D58969CA699","target_role_id":"ACF5423E-F36B-1410-8EA0-00A58C1F9867","action_type":"NOTIFY_OPERATOR","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"WARNING\"}","action_parameters_json":"{}","is_enabled":true},{"action_id":"B70187DD-2228-457A-97D7-7CBEF86C4E03","policy_id":"56DE0047-8962-4BCE-A18A-CEB1F92FF256","target_role_id":null,"action_type":"CREATE_OPERATIONAL_TASK","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"CRITICAL\"}","task_type_id":"69C1423E-F36B-1410-8EA3-00A58C1F9867","action_parameters_json":"{\"title\":null,\"instructions\":null}","is_enabled":true},{"action_id":"9C2DB118-721B-46CB-9984-83E9C9F130B0","policy_id":"70C269E5-B18C-495A-82AA-2D58969CA699","target_role_id":null,"action_type":"CREATE_OPERATIONAL_TASK","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"CRITICAL\"}","task_type_id":"85C1423E-F36B-1410-8EA3-00A58C1F9867","action_parameters_json":"{}","is_enabled":true},{"action_id":"990ECD77-37CD-4608-A727-A51E0E66C0EE","policy_id":"433C8283-1D6A-4CBB-BD9D-ED09DA11B52D","target_role_id":"ACF5423E-F36B-1410-8EA0-00A58C1F9867","action_type":"NOTIFY_OPERATOR","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"WARNING\"}","action_parameters_json":"{}","is_enabled":true},{"action_id":"BA1FA062-3836-421D-B13B-B34F099D6A26","policy_id":"AB08E9B4-9B1B-45D5-B0E6-76C43949CFBE","target_r' +
        N'ole_id":null,"action_type":"CREATE_OPERATIONAL_TASK","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"CRITICAL\"}","task_type_id":"77C1423E-F36B-1410-8EA3-00A58C1F9867","action_parameters_json":"{}","is_enabled":true},{"action_id":"9B0B8914-77A8-47B4-A1BF-B3896C0545EC","policy_id":"AB08E9B4-9B1B-45D5-B0E6-76C43949CFBE","target_role_id":"ACF5423E-F36B-1410-8EA0-00A58C1F9867","action_type":"NOTIFY_OPERATOR","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"WARNING\"}","action_parameters_json":"{}","is_enabled":true},{"action_id":"599B1329-45B1-479F-B704-C9FDAC6D926D","policy_id":"433C8283-1D6A-4CBB-BD9D-ED09DA11B52D","target_role_id":null,"action_type":"CREATE_OPERATIONAL_TASK","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"CRITICAL\"}","task_type_id":"70C1423E-F36B-1410-8EA3-00A58C1F9867","action_parameters_json":"{}","is_enabled":true}]')
    WITH ([action_id] uniqueidentifier '$.action_id', [policy_id] uniqueidentifier '$.policy_id', [target_role_id] uniqueidentifier '$.target_role_id', [task_type_id] uniqueidentifier '$.task_type_id', [action_type] nvarchar(max) '$.action_type', [execution_mode] nvarchar(max) '$.execution_mode', [condition_json] nvarchar(max) '$.condition_json', [action_parameters_json] nvarchar(max) '$.action_parameters_json', [is_enabled] bit '$.is_enabled');
    IF (SELECT COUNT(*) FROM dbo.[SLAPolicyAction]) <> 8 THROW 51234, 'Seed count mismatch for SLAPolicyAction.', 1;

    -- Main monitoring demo: CONGESTION, triggered by people per m² (people in the Zone ROI / Zone area).
    -- Create the General Merchandise camera mapping and monitoring rule through the demo UI; no checkout ROI is required.
    -- The rule needs the measured Zone area and exactly one ROI covering it; enter the area in Store layout.
    -- All SLA policies/actions are preseeded. Congestion SLA priority is HIGH; its CRITICAL alert
    -- dispatches TT-03 (Redirect Customer Flow) to eligible, checked-in Floor Staff.
    -- Defense 1.1 demo seed. The entire reference and demo dataset commits together.
    DECLARE @DemoNow datetime2(3) = SYSUTCDATETIME();
    -- The demo server supplies Firebase credentials; keep global push delivery enabled after each reset.
    INSERT dbo.SystemSetting (setting_id, setting_key, setting_value, value_type, updated_by_user_id, updated_at)
    VALUES (NEWID(), N'notification.push_enabled', N'true', N'BOOLEAN', NULL, @DemoNow);
    DECLARE @DemoLocal datetime2(3) = DATEADD(hour, 7, @DemoNow);
    -- Fixed council slot in Vietnam time, independent of when the seed runs.
    DECLARE @ManagerDemo bit = 1;
    DECLARE @DemoStart datetime2(0) = CASE WHEN @ManagerDemo=1 THEN DATEADD(minute,735,CAST(CAST(DATEADD(hour,7,@DemoNow) AS date) AS datetime2(0))) ELSE '2026-12-13T12:15:00' END;
    DECLARE @DemoEnd datetime2(0) = DATEADD(hour, 1, @DemoStart);
    DECLARE @DemoDay date = CONVERT(date, @DemoStart);
    DECLARE @DemoTomorrow date = DATEADD(day, 1, @DemoDay);
    DECLARE @DemoTomorrowWeek date = DATEADD(day, -(DATEDIFF(day, '19000101', @DemoTomorrow) % 7), @DemoTomorrow);
    DECLARE @DemoMonday date = DATEADD(day, -(DATEDIFF(day, '19000101', @DemoDay) % 7), @DemoDay);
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
    VALUES (@RetailFloorId, @DemoStoreId, 1, N'Retail & Checkout',
            N'https://supermarket-api.kitsuracloud.com/api/floors/ae4e2bca-d3e9-45a2-be17-07e3d1d36ac8/map?v=cld1%3Av5ydvdcv%3Aae4e2bcad3e945a2be1707e3d1d36ac8%3Ae8474578dbf9c7627857593db45fbd70%3Ajpg', NULL, NULL, @DemoNow, @DemoNow),
           (@SupportFloorId, @DemoStoreId, 3, N'Staff & Operations',
            N'https://supermarket-api.kitsuracloud.com/api/floors/76fe662d-9209-4c08-a1f4-7dc4d4be8728/map?v=cld1%3Av5ydvdcv%3A76fe662d92094c08a1f47dc4d4be8728%3A8107ce34e9d9ebd1710d2da92f937815%3Apng', 1573, 1000, @DemoNow, @DemoNow);
    IF @@ROWCOUNT <> 2 THROW 51242, 'Expected two demo floors with their uploaded maps.', 1;

    -- Zone areas are sample values scaled from the map, not measurements. Replace them in Store layout for a real camera view.
    -- Demo layout from Main, including General Merchandise for the live assignment.
    -- Rectangle bounds use normalized map coordinates.
    INSERT dbo.Zone (zone_id, floor_id, code, name, zone_type, map_polygon, status, created_at, updated_at, color_hex, area_m2, min_staff)
    SELECT z.zone_id, z.floor_id, z.code, z.name, z.zone_type,
           (SELECT p.x AS [X], p.y AS [Y]
            FROM (VALUES (1, z.left_x, z.top_y), (2, z.right_x, z.top_y),
                         (3, z.right_x, z.bottom_y), (4, z.left_x, z.bottom_y)) p(ordinal, x, y)
            ORDER BY p.ordinal FOR JSON PATH),
           z.status, @DemoNow, @DemoNow, z.color, z.area_m2, z.min_staff
    FROM (VALUES
        ('7ec1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-CHECKOUT-1', N'Checkout 1', 'CHECKOUT', 'ACTIVE', '#3B82F6', 10, 0,
         0.34027343596191134, 0.5843577856138671, 0.43022378240562553, 0.8290358073104884),
        ('80c1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-CHECKOUT-2', N'Checkout 2', 'CHECKOUT', 'ACTIVE', '#2563EB', 10, 0,
         0.4334990917559756, 0.5824025423800873, 0.5136731068045356, 0.8270805640767086),
        ('0263e305-aeb4-4fc7-8725-48f88bcf9d7a', @RetailFloorId, 'D1-CHECKOUT-3', N'Checkout 3', 'CHECKOUT', 'ACTIVE', '#3B82F6', 10, 0,
         0.5167805509004715, 0.5826713894435482, 0.6068987056982099, 0.8300134624918651),
        ('0fc6deb9-e193-48b5-afdf-67b9ffea3c04', @RetailFloorId, 'D1-CHECKOUT-4', N'Checkout 4', 'CHECKOUT', 'ACTIVE', '#3B82F6', 10, 0,
         0.6100061497941458, 0.5826713894435482, 0.6982597926140107, 0.8339239489594248),
        ('82c1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-AISLE', N'Household Aisle', 'STORE_AISLE', 'ACTIVE', '#22C55E', 23, 0,
         0.41236788013955616, 0.18608951353244024, 0.5310751806644282, 0.5523646270408215),
        ('88c1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-ENTRANCE', N'Store Entrance', 'ENTRANCE', 'ACTIVE', '#14B8A6', 5, 0,
         0.43, 0.885, 0.552, 0.97),
        ('8ac1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-EXIT', N'Customer Exit', 'ENTRANCE', 'ACTIVE', '#64748B', 4, 0,
         0.598, 0.885, 0.692, 0.97),
        ('8cc1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-BEVERAGES', N'Beverage Aisle', 'STORE_AISLE', 'ACTIVE', '#0EA5E9', 21, 0,
         0.17868241684633912, 0.19, 0.28931008959990606, 0.5582304462474591),
        ('8ec1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-SNACKS', N'Snack Aisle', 'STORE_AISLE', 'ACTIVE', '#F97316', 23, 0,
         0.2911746015777795, 0.19, 0.4092603791432303, 0.5543199597798993),
        ('90c1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-CARE', N'Personal Care', 'STORE_AISLE', 'ACTIVE', '#EC4899', 26, 0,
         0.5316966467234593, 0.19, 0.6659415091303503, 0.5523646270408215),
        ('92c1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-DAIRY', N'Dairy & Refrigerated', 'STORE_AISLE', 'ACTIVE', '#06B6D4', 23, 0,
         0.121, 0.07, 0.558, 0.17),
        ('94c1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-FROZEN', N'Frozen Foods', 'STORE_AISLE', 'ACTIVE', '#6366F1', 10, 0,
         0.66, 0.066, 0.849, 0.164),
        ('96c1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-PRODUCE', N'Fresh Produce', 'STORE_AISLE', 'ACTIVE', '#84CC16', 30, 0,
         0.05, 0.126, 0.1805469288242126, 0.5640962654540966),
        ('98c1433e-f36b-1410-8ea4-00a58c1f9867', @RetailFloorId, 'D1-BAKERY', N'Bakery', 'STORE_AISLE', 'ACTIVE', '#B45309', 13, 0,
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
    IF @@ROWCOUNT <> 20 THROW 51243, 'Expected 20 demo zones from the saved layout.', 1;

    -- Store each pair in both directions, as the zone-adjacency API does.
    INSERT dbo.ZoneAdjacency (zone_id, adjacent_zone_id, created_at)
    SELECT direction.zone_id, direction.adjacent_zone_id, @DemoNow
    FROM (VALUES
        ('D1-AISLE', 'D1-CHECKOUT-1'),
        ('D1-AISLE', 'D1-CHECKOUT-2'),
        ('D1-AISLE', 'D1-CHECKOUT-3'),
        ('D1-CHECKOUT-1', 'D1-CHECKOUT-3'),
        ('D1-CHECKOUT-2', 'D1-CHECKOUT-3'),
        ('D1-CHECKOUT-3', 'D1-CHECKOUT-4'),
        ('D1-CHECKOUT-3', 'D1-PRODUCE'),
        ('D1-CHECKOUT-3', 'GENERAL-MERCHANDISE'),
        ('GENERAL-MERCHANDISE', 'D1-STORAGE'),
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
    IF @@ROWCOUNT <> 42 THROW 51240, 'Expected 21 bidirectional demo adjacency pairs.', 1;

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

    -- 58 staff: 48 on the roster plus 2 cashiers, 5 floor staff, 2 janitors and 1 guard for Auto Assign.
    -- Keep roster ordering, but number demo email addresses within each staff specialty.
    WITH DemoStaff AS (
        SELECT g.prefix, g.email_prefix, g.display_name, g.specialty_code, s.suffix, s.number AS specialty_number,
               g.email_offset + s.number - 1 AS account_number
        FROM (VALUES ('CASHIER', 'cashier', N'Cashier', 'SPC-01', 12, 0),
                     ('FLOOR', 'floorstaff', N'Floor Staff', 'SPC-02', 26, 12),
                     ('CLEANER', 'janitor', N'Janitor', 'SPC-03', 8, 38),
                     ('SECURITY', 'security', N'Security Guard', 'SPC-04', 4, 46),
                     ('ELECTRICIAN', 'electrician', N'Electrician', 'SPC-05', 3, 50),
                     ('PLUMBER', 'plumber', N'Plumber', 'SPC-06', 2, 53),
                     ('TECHNICIAN', 'technician', N'Technician', 'SPC-07', 3, 55))
                     g(prefix, email_prefix, display_name, specialty_code, staff_count, email_offset)
        CROSS JOIN (VALUES ('A', 1), ('B', 2), ('C', 3), ('D', 4),
                           ('E', 5), ('F', 6), ('G', 7), ('H', 8),
                           ('I', 9), ('J', 10), ('K', 11), ('L', 12),
                           ('M', 13), ('N', 14), ('O', 15), ('P', 16),
                           ('Q', 17), ('R', 18), ('S', 19), ('T', 20), ('U', 21),
                           ('V', 22), ('W', 23), ('X', 24), ('Y', 25), ('Z', 26)) s(suffix, number)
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
    IF @@ROWCOUNT <> 63 THROW 51235, 'Expected 63 Defense demo accounts (58 Staff and 5 management accounts).', 1;

    -- Reserve only next week's Evening template for Manager scheduling and Auto Assign.
    DECLARE @PlanningMonday date = DATEADD(day, 7, @DemoMonday);
    DECLARE @ScheduleFirst date = DATEADD(day, -14, @DemoDay), @ScheduleLast date = DATEADD(day, 14, @DemoDay);
    DECLARE @ScheduleWeeks table (week_start date PRIMARY KEY);
    DECLARE @ScheduleDays table (work_date date PRIMARY KEY, week_start date NOT NULL, weekday_index int NOT NULL);
    DECLARE @ScheduleDate date = @ScheduleFirst;
    WHILE @ScheduleDate <= @ScheduleLast
    BEGIN
        DECLARE @WeekStart date = DATEADD(day, -(DATEDIFF(day, '19000101', @ScheduleDate) % 7), @ScheduleDate);
        IF NOT EXISTS (SELECT 1 FROM @ScheduleWeeks WHERE week_start = @WeekStart) INSERT @ScheduleWeeks VALUES (@WeekStart);
        INSERT @ScheduleDays VALUES (@ScheduleDate, @WeekStart, DATEDIFF(day, @WeekStart, @ScheduleDate));
        SET @ScheduleDate = DATEADD(day, 1, @ScheduleDate);
    END;
    INSERT dbo.Shift (shift_id, supermarket_id, name, start_time, end_time, status, created_at, updated_at, week_start)
    SELECT NEWID(), @DemoStoreId, template.name, template.start_time, template.end_time, 'ACTIVE', @DemoNow, @DemoNow, w.week_start
    FROM @ScheduleWeeks w CROSS JOIN (VALUES
        (N'Morning Shift', CONVERT(time(0),'10:00'), CONVERT(time(0),'14:00')),
        (N'Afternoon Shift', CONVERT(time(0),'14:00'), CONVERT(time(0),'18:00')),
        (N'Evening Shift', CONVERT(time(0),'18:00'), CONVERT(time(0),'22:00'))
    ) template(name, start_time, end_time)
    WHERE w.week_start <> @PlanningMonday OR template.name <> N'Evening Shift';
    IF (SELECT COUNT(*) FROM @ScheduleDays WHERE week_start = @PlanningMonday) <> 7
        THROW 51236, 'The planning week must include seven days.', 1;

    -- Two regular staff per zone; one relief worker covers a group of two or three zones.
    -- Each weekday block is morning/afternoon/evening: E = early, L = late, R = relief.
    -- With no evening template, use the two outer positions to keep staff free for Auto Assign.
    DECLARE @ExpectedSlots int = (SELECT COUNT(*) * 20 FROM @ScheduleDays d
        JOIN dbo.Shift s ON s.supermarket_id = @DemoStoreId AND s.week_start = d.week_start);
    DECLARE @DemoSlots table (
        assignment_id uniqueidentifier DEFAULT NEWID(), code nvarchar(50), shift_id uniqueidentifier,
        work_date date, zone_code nvarchar(50), status nvarchar(40) DEFAULT 'SCHEDULED',
        PRIMARY KEY (code, shift_id, work_date), UNIQUE (work_date, shift_id, zone_code)
    );
    ;WITH Rotation(pattern, mon, tue, wed, thu, fri, sat, sun) AS (
        SELECT * FROM (VALUES
            ('2a', 'RRL','ERR','EEL','EEL','RLL','EEL','ELL'),
            ('2b', 'EEL','EEL','RRL','ERR','EEL','ELL','ELL'),
            ('3a', 'RRL','EER','EEL','EEL','ELL','ELL','ELL'),
            ('3b', 'EEL','EEL','RRL','EER','ELL','ELL','ELL'),
            ('3c', 'EEL','EEL','ELL','ELL','RRL','EER','ELL')
        ) p(pattern, mon, tue, wed, thu, fri, sat, sun)
    ), Teams(zone_code, early_staff, late_staff, relief_staff, pattern) AS (
        SELECT * FROM (VALUES
            ('D1-CHECKOUT-4', 'CASHIER-A', 'CASHIER-E', 'CASHIER-I', '2a'),
            ('D1-CHECKOUT-2', 'CASHIER-B', 'CASHIER-F', 'CASHIER-I', '2b'),
            ('D1-CHECKOUT-1', 'CASHIER-C', 'CASHIER-G', 'CASHIER-J', '2a'),
            ('D1-CHECKOUT-3', 'CASHIER-D', 'CASHIER-H', 'CASHIER-J', '2b'),
            -- Planning week swap: A on Wed morning for B on Fri afternoon; B covers Thu morning.
            ('GENERAL-MERCHANDISE', 'FLOOR-A', 'FLOOR-J', 'FLOOR-S', '3a'),
            ('D1-BEVERAGES', 'FLOOR-C', 'FLOOR-L', 'FLOOR-S', '3b'),
            ('D1-SNACKS', 'FLOOR-D', 'FLOOR-M', 'FLOOR-S', '3c'),
            ('D1-AISLE', 'FLOOR-K', 'FLOOR-B', 'FLOOR-T', '3a'),
            ('D1-CARE', 'FLOOR-E', 'FLOOR-N', 'FLOOR-T', '3b'),
            ('D1-DAIRY', 'FLOOR-F', 'FLOOR-O', 'FLOOR-T', '3c'),
            ('D1-FROZEN', 'FLOOR-G', 'FLOOR-P', 'FLOOR-U', '3a'),
            ('D1-PRODUCE', 'FLOOR-H', 'FLOOR-Q', 'FLOOR-U', '3b'),
            ('D1-BAKERY', 'FLOOR-I', 'FLOOR-R', 'FLOOR-U', '3c'),
            ('D1-ENTRANCE', 'SECURITY-A', 'CLEANER-B', 'SECURITY-C', '2a'),
            ('D1-EXIT', 'CLEANER-C', 'SECURITY-B', 'SECURITY-C', '2b'),
            ('D1-STORAGE', 'CLEANER-A', 'CLEANER-D', 'CLEANER-F', '2a'),
            ('D1-BREAK', 'CLEANER-E', 'ELECTRICIAN-C', 'CLEANER-F', '2b'),
            ('D1-SUPPORT', 'TECHNICIAN-A', 'TECHNICIAN-B', 'TECHNICIAN-C', '3a'),
            ('STOCKROOM', 'PLUMBER-A', 'PLUMBER-B', 'TECHNICIAN-C', '3b'),
            ('STAFF-LOCKERS-ROOM', 'ELECTRICIAN-A', 'ELECTRICIAN-B', 'TECHNICIAN-C', '3c')
        ) t(zone_code, early_staff, late_staff, relief_staff, pattern)
    )
    INSERT @DemoSlots (code, shift_id, work_date, zone_code)
    SELECT CONCAT('D1-', CASE duty.position_code
               WHEN 'R' THEN t.relief_staff
               WHEN 'E' THEN CASE WHEN cycle.reverse_pair = 0 THEN t.early_staff ELSE t.late_staff END
               ELSE CASE WHEN cycle.reverse_pair = 0 THEN t.late_staff ELSE t.early_staff END END),
           sh.shift_id, d.work_date, t.zone_code
    FROM @ScheduleDays d
    JOIN dbo.Shift sh ON sh.supermarket_id = @DemoStoreId AND sh.week_start = d.week_start
    CROSS JOIN Teams t
    JOIN Rotation r ON r.pattern = t.pattern
    CROSS APPLY (VALUES (CASE
        WHEN d.week_start = @PlanningMonday THEN 0
        WHEN d.week_start = @DemoMonday THEN CASE WHEN CAST(@DemoStart AS time) >= '18:00' THEN 1 ELSE 0 END
        ELSE ABS(DATEDIFF(day, @DemoMonday, d.week_start) / 7) % 2 END)) cycle(reverse_pair)
    CROSS APPLY (VALUES (SUBSTRING(CHOOSE(d.weekday_index + 1, r.mon, r.tue, r.wed, r.thu, r.fri, r.sat, r.sun),
        CASE WHEN sh.name = N'Morning Shift' THEN 1
             WHEN sh.name = N'Evening Shift' OR d.week_start = @PlanningMonday THEN 3 ELSE 2 END, 1))) duty(position_code);

    -- Leave the receiving days open for swap and cover, even if both work every evening.
    -- Same-zone partners take both daytime shifts before Auto Assign runs.
    UPDATE @DemoSlots SET code = 'D1-FLOOR-K'
    WHERE code = 'D1-FLOOR-B' AND zone_code = 'D1-AISLE'
      AND work_date IN (DATEADD(day, 2, @PlanningMonday), DATEADD(day, 3, @PlanningMonday));
    UPDATE @DemoSlots SET code = 'D1-FLOOR-J'
    WHERE code = 'D1-FLOOR-A' AND zone_code = 'GENERAL-MERCHANDISE'
      AND work_date = DATEADD(day, 4, @PlanningMonday);

    IF (SELECT COUNT(*) FROM dbo.Shift WHERE supermarket_id = @DemoStoreId AND week_start = @PlanningMonday) <> 2
       OR EXISTS (SELECT 1 FROM dbo.Shift WHERE supermarket_id = @DemoStoreId AND week_start = @PlanningMonday AND name = N'Evening Shift')
        THROW 51236, 'Reserve the planning week evening template for Auto Assign.', 1;
    IF (SELECT COUNT(*) FROM @DemoSlots) <> @ExpectedSlots
        THROW 51236, 'Expected one staff member per zone per shift.', 1;
    IF EXISTS (SELECT 1 FROM @DemoSlots a JOIN dbo.Shift s ON s.shift_id = a.shift_id
        GROUP BY a.code, a.work_date HAVING COUNT(*) > 2 OR DATEDIFF(hour, MIN(s.start_time), MAX(s.end_time)) > 8)
        THROW 51236, 'Staff shifts must be consecutive and at most eight hours per day.', 1;
    IF EXISTS (SELECT 1 FROM @DemoSlots a JOIN @ScheduleDays d ON d.work_date = a.work_date
        GROUP BY a.code, d.week_start HAVING COUNT(*) > 10 OR COUNT(DISTINCT a.work_date) > 6)
        THROW 51236, 'Seed roster exceeds 40 hours or lacks a weekly rest day.', 1;

    -- Reserve General Merchandise for manual setup. Drafts need camera/ROI setup before activation.
    DECLARE @DemoConfigs table (config_id uniqueidentifier PRIMARY KEY, zone_id uniqueidentifier UNIQUE);
    INSERT dbo.MonitoringConfiguration (zone_id, name, confidence_threshold, status, created_by_user_id)
    OUTPUT inserted.config_id, inserted.zone_id INTO @DemoConfigs
    SELECT z.zone_id, CONCAT(z.name, N' monitoring'), 0.50, 'DRAFT', u.user_id
    FROM dbo.Zone z
    JOIN dbo.UserAccount u ON u.code = 'D1-ADMIN' AND u.status = 'ACTIVE'
    WHERE z.floor_id = @RetailFloorId AND z.status = 'ACTIVE'
      AND z.zone_type IN ('CHECKOUT', 'STORE_AISLE', 'ENTRANCE') AND z.code <> 'GENERAL-MERCHANDISE'
      AND NOT EXISTS (SELECT 1 FROM dbo.MonitoringConfiguration m WITH (UPDLOCK, HOLDLOCK) WHERE m.zone_id = z.zone_id);
    IF (SELECT COUNT(*) FROM @DemoConfigs) <> 14 THROW 51240, 'Expected 14 new monitoring drafts.', 1;

    INSERT dbo.MonitoringRule (config_id, event_type_id, outcome_type, warning_threshold, critical_threshold,
                               threshold_unit, sustain_sec, cooldown_sec, clear_duration_sec, enabled, parameters_json)
    SELECT c.config_id, e.event_type_id, 'OPERATIONAL_EVENT', r.warning, r.critical, r.unit, 5, 15, 5, 1,
           CASE WHEN e.code = 'CONGESTION' THEN N'{"warningExitThreshold":0.4,"criticalExitThreshold":0.8}'
                WHEN e.code = 'CHECKOUT_CAPACITY'
                THEN N'{"warningExitThreshold":1,"criticalExitThreshold":3,"minQueue":2,"noStaffedAlertLevel":"CRITICAL"}'
                ELSE N'{"warningExitThreshold":1,"criticalExitThreshold":3}' END
    FROM @DemoConfigs c
    JOIN dbo.Zone z ON z.zone_id = c.zone_id
    JOIN (VALUES (1, 'LONG_QUEUE', 'PEOPLE', 2.0, 4.0),
                 (1, 'EXCESSIVE_WAIT', 'MINUTES', 2.0, 4.0),
                 (1, 'CHECKOUT_CAPACITY', 'PEOPLE_PER_STAFFED_COUNTER', 2.0, 4.0),
                 (0, 'CONGESTION', 'PEOPLE_PER_M2', 0.5, 1.0)) r(checkout, event_code, unit, warning, critical)
      ON r.checkout = CASE WHEN z.zone_type = 'CHECKOUT' THEN 1 ELSE 0 END
    JOIN dbo.OperationalEventType e ON e.code = r.event_code AND e.status = 'ACTIVE';
    IF @@ROWCOUNT <> 22 THROW 51241, 'Expected 22 monitoring rules.', 1;

    -- Council morning only: store the three staff check-ins at shift start in UTC (Vietnam UTC+7).
    INSERT dbo.ShiftAssignment (shift_assignment_id, user_id, shift_id, work_date, status, check_in_at, created_at, updated_at)
    SELECT slots.assignment_id, u.user_id, slots.shift_id, slots.work_date, slots.status,
           CASE WHEN @ManagerDemo=0 AND slots.work_date = @DemoDay AND sh.name = N'Morning Shift'
                     AND slots.code IN ('D1-CASHIER-A', 'D1-FLOOR-A', 'D1-CLEANER-A')
                THEN DATEADD(minute, DATEDIFF(minute, '00:00', sh.start_time) - 7 * 60, CAST(slots.work_date AS datetime2(3)))
           END, @DemoNow, @DemoNow
    FROM @DemoSlots slots
    JOIN dbo.UserAccount u ON u.code = slots.code
    JOIN dbo.Shift sh ON sh.shift_id = slots.shift_id;
    IF @@ROWCOUNT <> @ExpectedSlots THROW 51236, 'A scheduled staff account is missing.', 1;
    IF @ManagerDemo=0 AND (SELECT COUNT(*) FROM dbo.ShiftAssignment a JOIN dbo.Shift s ON s.shift_id = a.shift_id
        WHERE a.work_date = @DemoDay AND a.check_in_at IS NOT NULL
          AND s.start_time <= CAST(@DemoStart AS time) AND s.end_time >= CAST(@DemoEnd AS time)) <> 3
        THROW 51245, 'Expected three checked-in staff covering the council slot.', 1;
    INSERT dbo.StaffZoneAssignment (shift_assignment_id, zone_id, status, assigned_at)
    SELECT slots.assignment_id, z.zone_id, 'ACTIVE', @DemoNow
    FROM @DemoSlots slots JOIN dbo.Zone z ON z.code = slots.zone_code;
    IF @@ROWCOUNT <> @ExpectedSlots THROW 51237, 'A scheduled zone is missing.', 1;

    -- DS-05a: camera-free staff-reported incident history for Household Aisle.
    DECLARE @HistoryZone uniqueidentifier = (SELECT zone_id FROM dbo.Zone WHERE code = 'D1-AISLE');
    DECLARE @HistoryReporter uniqueidentifier = (SELECT user_id FROM dbo.UserAccount WHERE code = 'D1-CLEANER-A');
    DECLARE @HistoryOperator uniqueidentifier = (SELECT user_id FROM dbo.UserAccount WHERE code = 'D1-OPERATOR-A');
    DECLARE @HistoryIncidentType uniqueidentifier = (SELECT incident_type_id FROM dbo.IncidentType WHERE code = 'SPILL_BROKEN_EQUIPMENT');
    DECLARE @HistorySpillTaskType uniqueidentifier = (SELECT task_type_id FROM dbo.TaskType WHERE code = 'TT-06');
    DECLARE @FirstReport uniqueidentifier = NEWID(), @SecondReport uniqueidentifier = NEWID();
    DECLARE @ClosedIncident uniqueidentifier = NEWID(), @DismissedIncident uniqueidentifier = NEWID();
    DECLARE @HistorySecondDayAt datetime2(3) = DATEADD(day, 1, @DemoHistoryAt);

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
    VALUES (@ClosedIncident, @HistoryZone, N'Clean Spill Near Shelf H1', 'HIGH', 'VERIFIED', @HistoryReporter, 'MANUAL',
            @HistoryOperator, DATEADD(minute, 80, @DemoHistoryAt), DATEADD(hour, 1, @DemoHistoryAt), DATEADD(minute, 80, @DemoHistoryAt),
            'INCIDENT', NULL, 0, @HistorySpillTaskType),
           (@DismissedIncident, @HistoryZone, N'Clean Spill Near Shelf H2', 'HIGH', 'CANCELLED', NULL, 'MANUAL',
            NULL, NULL, DATEADD(hour, 2, @HistorySecondDayAt), DATEADD(minute, 140, @HistorySecondDayAt),
            'INCIDENT', NULL, 0, @HistorySpillTaskType);

CREATE TABLE dbo.StaffingRequirement (
    staffing_requirement_id uniqueidentifier NOT NULL CONSTRAINT PK_StaffingRequirement PRIMARY KEY,
    recommendation_id uniqueidentifier NOT NULL REFERENCES dbo.Recommendation(recommendation_id),
    shift_id uniqueidentifier NOT NULL REFERENCES dbo.[Shift](shift_id),
    work_date date NOT NULL,
    zone_id uniqueidentifier NOT NULL REFERENCES dbo.Zone(zone_id),
    specialty_id uniqueidentifier NOT NULL REFERENCES dbo.StaffSpecialty(specialty_id),
    required_staff int NOT NULL CHECK (required_staff > 0),
    approved_by uniqueidentifier NOT NULL REFERENCES dbo.UserAccount(user_id),
    approved_at datetime2(3) NOT NULL,
    status varchar(12) NOT NULL CHECK (status IN ('APPROVED','CANCELLED'))
);
-- Fulfillment is derived from live assignments so cancellation and swaps cannot leave stale totals.
CREATE UNIQUE INDEX UX_StaffingRequirement_Slot ON dbo.StaffingRequirement(work_date,shift_id,zone_id,specialty_id) WHERE status='APPROVED';
CREATE UNIQUE INDEX UX_StaffingRequirement_Source ON dbo.StaffingRequirement(recommendation_id,work_date,shift_id) WHERE status='APPROVED';

-- V31: objects the AI looks for in pathway obstruction monitoring. Admin maintains the list.
CREATE TABLE dbo.ObstructionObject (
    obstruction_object_id uniqueidentifier NOT NULL CONSTRAINT DF_ObstructionObject_Id DEFAULT (newsequentialid())
        CONSTRAINT PK_ObstructionObject PRIMARY KEY,
    name nvarchar(100) NOT NULL,
    prompt nvarchar(40) NOT NULL CONSTRAINT UQ_ObstructionObject_Prompt UNIQUE,
    status nvarchar(20) NOT NULL CONSTRAINT DF_ObstructionObject_Status DEFAULT (N'ACTIVE')
        CONSTRAINT CK_ObstructionObject_Status CHECK (status IN (N'ACTIVE', N'INACTIVE')),
    created_at datetime2(3) NOT NULL CONSTRAINT DF_ObstructionObject_CreatedAt DEFAULT (sysutcdatetime()),
    updated_at datetime2(3) NOT NULL CONSTRAINT DF_ObstructionObject_UpdatedAt DEFAULT (sysutcdatetime()),
    CONSTRAINT CK_ObstructionObject_Text CHECK (LEN(LTRIM(RTRIM(name))) > 0 AND LEN(LTRIM(RTRIM(prompt))) > 0)
);
INSERT dbo.ObstructionObject (name, prompt) VALUES
    (N'Cardboard box', N'cardboard box'), (N'Shopping cart', N'shopping cart'), (N'Pallet', N'pallet'),
    (N'Hand truck', N'hand truck'), (N'Ladder', N'ladder'), (N'Plastic crate', N'plastic crate'), (N'Trolley', N'trolley');

    -- Manager rehearsal. Synthetic records simulate the LIVE path only on this reset dataset.
    IF @ManagerDemo = 1
    BEGIN
        -- Keep evening shifts unassigned so Suggest assignments can fill the approved target.
        INSERT dbo.Shift(shift_id,supermarket_id,name,start_time,end_time,status,created_at,updated_at,week_start)
        VALUES(NEWID(),@DemoStoreId,'Evening Shift','18:00','22:00','ACTIVE',@DemoNow,@DemoNow,@PlanningMonday);
        DECLARE @historyCam uniqueidentifier = NEWID();
        INSERT dbo.Camera(camera_id,floor_id,code,name,status,health_status)
        VALUES (@historyCam,@RetailFloorId,'DEMO-HISTORY','Historical observations','INACTIVE','UNKNOWN');

        INSERT dbo.CheckoutCounter(zone_id,code,name,is_enabled)
        SELECT z.zone_id, CONCAT(z.code,'-1'), CONCAT(z.name,' lane 1'),1
        FROM dbo.Zone z
        WHERE z.code IN ('D1-CHECKOUT-1','D1-CHECKOUT-2','D1-CHECKOUT-3','D1-CHECKOUT-4');

        DECLARE @past table (n int PRIMARY KEY, midnight datetime2(0));
        INSERT @past SELECT n, DATEADD(hour,-7,CAST(DATEADD(day,-n,@DemoDay) AS datetime2(0)))
        FROM (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12),(13),(14)) days(n);

        UPDATE a SET check_in_at=DATEADD(hour,DATEPART(hour,s.start_time),p.midnight),
                     check_out_at=DATEADD(hour,DATEPART(hour,s.end_time),p.midnight)
        FROM dbo.ShiftAssignment a JOIN dbo.Shift s ON a.shift_id=s.shift_id
        JOIN @past p ON a.work_date=DATEADD(day,-p.n,@DemoDay)
        WHERE a.status='SCHEDULED' AND p.n<>7;
        UPDATE za SET assigned_at=DATEADD(day,-1,p.midnight)
        FROM dbo.StaffZoneAssignment za JOIN dbo.ShiftAssignment a ON a.shift_assignment_id=za.shift_assignment_id
        JOIN @past p ON a.work_date=DATEADD(day,-p.n,@DemoDay);

        INSERT dbo.OperationalEvent(camera_id,zone_id,metric_value,detected_at,metadata_json,status,created_at,
            event_type_id,priority,last_observed_at,cleared_at,updated_at)
        SELECT @historyCam,z.zone_id,v.metric,t.at_utc,
            CONCAT(N'{"videoSourceType":"',v.src,'","fixture":"manager-demo"',CASE WHEN z.zone_type='CHECKOUT' THEN
                CONCAT(N',"openingCheckout":{"queueCount":',IIF(v.event_code='EXCESSIVE_WAIT',5,CONVERT(int,v.metric)),',"staffedCounterCount":',1,'}') END,'}'),'CLEARED',t.at_utc,
            e.event_type_id,v.severity,DATEADD(second,-1,t.end_utc),t.end_utc,t.end_utc
        FROM @past p CROSS JOIN (VALUES
            ('D1-CHECKOUT-1','LONG_QUEUE',1110,12,8,'WARNING',1,'LIVE'),
            ('D1-CHECKOUT-1','LONG_QUEUE',1125,8,6,'WARNING',3,'LIVE'),
            ('GENERAL-MERCHANDISE','CONGESTION',975,17,13,'WARNING',2,'LIVE'),
            ('D1-BEVERAGES','CONGESTION',725,4,12,'CRITICAL',14,'LIVE'),
            ('D1-CHECKOUT-2','LONG_QUEUE',800,3,4,'WARNING',14,'LIVE'),
            ('D1-CHECKOUT-4','LONG_QUEUE',735,9,7,'WARNING',2,'RECORDED')
        ) v(zone_code,event_code,mins,duration,metric,severity,stride,src)
        JOIN dbo.Zone z ON z.code=v.zone_code JOIN dbo.OperationalEventType e ON e.code=v.event_code
        CROSS APPLY (VALUES(DATEADD(minute,v.mins,p.midnight),DATEADD(minute,v.mins+v.duration,p.midnight))) t(at_utc,end_utc)
        WHERE (p.n-1)%v.stride=0 AND NOT (p.n=2 AND v.zone_code='D1-CHECKOUT-1');
        IF @@ROWCOUNT<>34 THROW 51350,'Check Manager event types and zones.',1;

        ;WITH digits(n) AS (SELECT n FROM (VALUES(0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) v(n))
        INSERT dbo.TrafficMetricBucket(zone_id,bucket_utc,camera_id,configuration_key,observed_seconds,people_seconds,queue_seconds)
        SELECT z.zone_id,DATEADD(minute,600+5*i.slot,p.midnight),@historyCam,'manager-demo',300,
           300*CASE WHEN z.code='D1-CHECKOUT-1' AND i.slot BETWEEN 96 AND 107 THEN 10
                    WHEN z.code='GENERAL-MERCHANDISE' AND i.slot BETWEEN 72 AND 83 THEN 13 ELSE 3 END,
           CASE WHEN z.zone_type='CHECKOUT' THEN 300*CASE WHEN z.code='D1-CHECKOUT-1' AND i.slot BETWEEN 96 AND 107 THEN IIF(p.n=2,3,8) ELSE 1 END END
        FROM @past p CROSS JOIN digits a CROSS JOIN digits b CROSS JOIN digits c
        CROSS APPLY (VALUES (100*a.n+10*b.n+c.n)) i(slot)
        CROSS JOIN dbo.Zone z WHERE i.slot<144 AND z.code IN ('D1-CHECKOUT-1','D1-CHECKOUT-3','GENERAL-MERCHANDISE')
        AND NOT (z.code='D1-CHECKOUT-3' AND p.n=2 AND i.slot BETWEEN 96 AND 107);

        -- Completed queue support trial. The API computes the outcome from the roster and all 12 samples per hour.
        DECLARE @trialDate date=DATEADD(day,-2,@DemoDay), @trialId uniqueidentifier=NEWID(),
            @trialAssignment uniqueidentifier=NEWID(), @trialShift uniqueidentifier, @trialZone uniqueidentifier,
            @trialManager uniqueidentifier=(SELECT user_id FROM dbo.UserAccount WHERE code='D1-MANAGER'),
            @trialStart datetime2=(SELECT DATEADD(hour,18,midnight) FROM @past WHERE n=2),
            @trialApproval datetime2=(SELECT DATEADD(hour,12,midnight) FROM @past WHERE n=5);
        SELECT @trialShift=s.shift_id, @trialZone=z.zone_id
        FROM @DemoSlots d JOIN dbo.Shift s ON s.shift_id=d.shift_id JOIN dbo.Zone z ON z.code=d.zone_code
        WHERE d.zone_code='D1-CHECKOUT-1' AND d.work_date=@trialDate AND s.start_time='18:00';

        -- Match the historical reader's ordered UTC event fingerprint for subsequent evidence checks.
        DECLARE @trialFingerprint varchar(64);
        SELECT @trialFingerprint=CONVERT(varchar(64),HASHBYTES('SHA2_256',
            STRING_AGG(CONVERT(varchar(max),LOWER(CONVERT(varchar(36),event_id)))+':'+
                CONVERT(varchar(19),detected_at,126)+'.0000000:CLEARED:LIVE',CHAR(10))
                WITHIN GROUP (ORDER BY LOWER(CONVERT(varchar(36),event_id)) COLLATE Latin1_General_100_BIN2)),2)
        FROM dbo.OperationalEvent WHERE zone_id=@trialZone AND camera_id=@historyCam
            AND detected_at < (SELECT midnight FROM @past WHERE n=8);
        DECLARE @trialEvidence nvarchar(max) = (SELECT
            DATEADD(day,-14,@DemoDay) AS [from],DATEADD(day,-9,@DemoDay) AS [to],
            'Asia/Ho_Chi_Minh' AS timeZone,@trialZone AS zoneId,@trialZone AS filterZoneId,'Checkout 1' AS zoneName,
            'LONG_QUEUE' AS eventType,'Long Queue' AS eventTypeName,18 AS localHour,COUNT(*) AS eventCount,
            COUNT(DISTINCT CAST(DATEADD(hour,7,detected_at) AS date)) AS daysWithEvents,
            'EVENTS' AS [source],'LIVE' AS dataScope,'historical-pattern-v3' AS ruleVersion,@trialFingerprint AS recordFingerprint
            FROM dbo.OperationalEvent WHERE zone_id=@trialZone AND camera_id=@historyCam
            AND detected_at < (SELECT midnight FROM @past WHERE n=8) FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
        DECLARE @trialRecords nvarchar(max)=(SELECT event_id AS recordId,'EVENTS' AS [source],'Long Queue' AS typeName,
            'Checkout 1' AS zoneName,detected_at AS recordedAt,status,'LIVE' AS sourceKind
            FROM dbo.OperationalEvent WHERE zone_id=@trialZone AND camera_id=@historyCam
            AND detected_at < (SELECT midnight FROM @past WHERE n=8) FOR JSON PATH);
        INSERT dbo.Recommendation(recommendation_id,supermarket_id,zone_id,recommendation_type,title,description,
            supporting_data_json,status,reviewed_by_user_id,reviewed_at,generated_at)
        VALUES (@trialId,@DemoStoreId,@trialZone,'REVIEW_HISTORICAL_CHECKOUT_COVERAGE',
            'Queue support at Checkout 1','Assign Floor Staff to guide the queue from 18:00 to 19:00. Keep one cashier at the register.',
            (SELECT JSON_QUERY(@trialEvidence) AS historicalEvidence, JSON_QUERY(@trialRecords) AS historicalRecords
             FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),'ACCEPTED',@trialManager,@trialApproval,DATEADD(hour,-1,@trialApproval));
        INSERT dbo.StaffingRequirement(staffing_requirement_id,recommendation_id,shift_id,work_date,zone_id,
            specialty_id,required_staff,approved_by,approved_at,status)
        SELECT NEWID(),@trialId,@trialShift,@trialDate,@trialZone,specialty_id,1,@trialManager,@trialApproval,'APPROVED'
        FROM dbo.StaffSpecialty WHERE code='SPC-02';
        INSERT dbo.ShiftAssignment(shift_assignment_id,user_id,shift_id,work_date,status,check_in_at,check_out_at,created_at,updated_at)
        SELECT @trialAssignment,user_id,@trialShift,@trialDate,'SCHEDULED',@trialStart,DATEADD(hour,4,@trialStart),
            @trialApproval,DATEADD(hour,4,@trialStart) FROM dbo.UserAccount WHERE code='D1-FLOOR-Z';
        INSERT dbo.StaffZoneAssignment(shift_assignment_id,zone_id,status,assigned_at)
        VALUES (@trialAssignment,@trialZone,'ACTIVE',@trialApproval);

        -- Manager scenarios. Day offsets use the store calendar. Keep Checkout 1 isolated for the completed trial.
        -- Wait: recurring lunch peak. Capacity: 5 recent vs 1 previous. Entrance: two independent events in one hour.
        -- Counter: Checkout 3 was mostly unattended, Checkout 4 always, Checkout 1 and 2 attended.
        -- Bakery: isolated short observation. Recorded video and missing provenance must not enter live analysis.
        INSERT dbo.OperationalEvent(camera_id,zone_id,metric_value,detected_at,metadata_json,status,created_at,
            event_type_id,priority,last_observed_at,cleared_at,updated_at)
        SELECT @historyCam,z.zone_id,v.metric,t.at_utc,
            CONCAT(N'{"videoSourceType":"',v.src,'","fixture":"manager-scenarios"',CASE WHEN z.zone_type='CHECKOUT' THEN
                CONCAT(N',"openingCheckout":{"queueCount":',IIF(v.event_code='EXCESSIVE_WAIT',5,CONVERT(int,v.metric)),',"staffedCounterCount":',
                IIF(v.event_code='CHECKOUT_CAPACITY' OR z.code='D1-CHECKOUT-3' AND p.n%4<>0,0,1),'}') END,'}'),'CLEARED',t.at_utc,
            e.event_type_id,v.severity,DATEADD(second,-1,t.end_utc),t.end_utc,t.end_utc
        FROM @past p CROSS JOIN (VALUES
            ('D1-CHECKOUT-2','EXCESSIVE_WAIT',735,10,3,'WARNING','LIVE','1,2,3,4,5,6,7,8,9,10,11,12,13,14'),
            ('D1-CHECKOUT-2','EXCESSIVE_WAIT',765,7,3,'WARNING','LIVE','2,4,6,8,10,12,14'),
            ('D1-CHECKOUT-4','CHECKOUT_CAPACITY',1035,9,4,'CRITICAL','LIVE','1,2,3,4,5,12'),
            ('D1-ENTRANCE','CONGESTION',905,4,3,'WARNING','LIVE','8,10,12,14'),
            ('D1-ENTRANCE','CONGESTION',940,4,3,'WARNING','LIVE','8,10,12,14'),
            ('D1-BAKERY','CONGESTION',655,2,3,'WARNING','LIVE','4'),
            ('D1-SNACKS','CONGESTION',855,5,5,'CRITICAL','RECORDED','1,2,3,4,5'),
            ('D1-SNACKS','CONGESTION',920,7,3,'WARNING','UNKNOWN','1,2,3,4,5'),
            ('D1-PRODUCE','CONGESTION',1160,18,4,'WARNING','LIVE','8,9,10,11,12,13,14'),
            ('D1-CHECKOUT-3','LONG_QUEUE',805,8,6,'CRITICAL','LIVE','8,9,10,11,12,13,14')
        ) v(zone_code,event_code,mins,duration,metric,severity,src,days_ago)
        JOIN dbo.Zone z ON z.code=v.zone_code JOIN dbo.OperationalEventType e ON e.code=v.event_code AND e.status='ACTIVE'
        CROSS APPLY (VALUES(DATEADD(minute,v.mins,p.midnight),DATEADD(minute,v.mins+v.duration,p.midnight))) t(at_utc,end_utc)
        WHERE CHARINDEX(CONCAT(',',p.n,','),CONCAT(',',v.days_ago,','))>0;
        IF @@ROWCOUNT<>60 THROW 51351,'Unexpected Manager event count.',1;

        -- Include quiet five-minute periods as well as peaks for comparison and future staffing exercises.
        ;WITH digits(n) AS (SELECT n FROM (VALUES(0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) v(n))
        INSERT dbo.TrafficMetricBucket(zone_id,bucket_utc,camera_id,configuration_key,observed_seconds,people_seconds,queue_seconds)
        SELECT z.zone_id,DATEADD(minute,600+5*i.slot,p.midnight),@historyCam,'manager-demo',300,
            300*CASE WHEN z.code='D1-CHECKOUT-2' AND i.slot BETWEEN 24 AND 35 THEN 7
                     WHEN z.code='D1-CHECKOUT-4' AND i.slot BETWEEN 84 AND 95 THEN 5
                     WHEN z.code='D1-PRODUCE' AND i.slot BETWEEN 108 AND 119 THEN 9
                     ELSE 3 END,
            CASE WHEN z.zone_type='CHECKOUT' THEN 300*CASE
                WHEN z.code='D1-CHECKOUT-2' AND i.slot BETWEEN 24 AND 35 THEN 5
                WHEN z.code='D1-CHECKOUT-4' AND i.slot BETWEEN 84 AND 95 THEN 3 ELSE 1 END END
        FROM @past p CROSS JOIN digits a CROSS JOIN digits b CROSS JOIN digits c
        CROSS APPLY (VALUES (100*a.n+10*b.n+c.n)) i(slot)
        CROSS JOIN dbo.Zone z WHERE i.slot<144 AND z.code IN ('D1-CHECKOUT-2','D1-CHECKOUT-4','D1-PRODUCE','D1-ENTRANCE');
        UPDATE b SET people_seconds=2400,queue_seconds=1800
        FROM dbo.TrafficMetricBucket b JOIN dbo.Zone z ON z.zone_id=b.zone_id
        JOIN @past p ON b.bucket_utc>=DATEADD(hour,13,p.midnight) AND b.bucket_utc<DATEADD(hour,14,p.midnight)
        WHERE z.code='D1-CHECKOUT-3' AND p.n>=8 AND b.camera_id=@historyCam;
        -- Synthetic longest wait: about one minute per queued person.
        UPDATE dbo.TrafficMetricBucket SET max_wait_seconds=queue_seconds*65/observed_seconds+DATEPART(minute,bucket_utc)/5%4*5
        WHERE camera_id=@historyCam AND queue_seconds IS NOT NULL;

        -- Report-linked incidents. The dismissed and single-report cases exercise eligibility and monitoring.
        DECLARE @cases table (id uniqueidentifier PRIMARY KEY, zone_id uniqueidentifier, type_id uniqueidentifier,
            title nvarchar(180), reported datetime2(0), disposition varchar(20));
        INSERT @cases
        SELECT NEWID(),z.zone_id,it.incident_type_id,v.title,DATEADD(minute,v.mins,p.midnight),v.disposition
        FROM @past p CROSS JOIN (VALUES
            ('D1-FROZEN','EQUIPMENT_MALFUNCTION',855,'Freezer temperature alarm','CLOSED','1,2,3,4,5,6,7,8,9,10,11,12,13,14'),
            ('D1-EXIT','PATHWAY_OBSTRUCTION',1090,'Cart blocking exit aisle','CLOSED','3,9,13'),
            ('D1-EXIT','PATHWAY_OBSTRUCTION',1130,'Delivery crates blocking exit','CLOSED','3,9,13'),
            ('D1-DAIRY','CLEANLINESS_ISSUE',645,'Dirty dairy display','CLOSED','2,6,10,14'),
            ('D1-DAIRY','CLEANLINESS_ISSUE',995,'Debris by dairy shelves','CLOSED','4,8,12'),
            ('D1-BAKERY','EQUIPMENT_MALFUNCTION',925,'Display light fault','CLOSED','5'),
            ('D1-BAKERY','EQUIPMENT_MALFUNCTION',930,'Unconfirmed display fault','DISMISSED','2,4,6'),
            ('D1-CARE','SPILL_BROKEN_EQUIPMENT',800,'Leaking soap bottle','CLOSED','8,9,10,11,12,13,14'),
            ('D1-STORAGE','PATHWAY_OBSTRUCTION',690,'Pallet obstructing access','CLOSED','8,9,10,11,12,13,14'),
            ('D1-BREAK','CLEANLINESS_ISSUE',1210,'Waste bin overflow','CLOSED','8,9,10,11,12,13,14')
        ) v(zone_code,type_code,mins,title,disposition,days_ago)
        JOIN dbo.Zone z ON z.code=v.zone_code JOIN dbo.IncidentType it ON it.code=v.type_code AND it.status='ACTIVE'
        WHERE CHARINDEX(CONCAT(',',p.n,','),CONCAT(',',v.days_ago,','))>0;
        IF @@ROWCOUNT<>52 THROW 51352,'Unexpected Manager incident count.',1;
        INSERT dbo.StaffReport(report_id,reported_by_user_id,zone_id,title,status,confirmed_at,classified_at,
            created_at,updated_at,location_description,incident_type_id,report_category)
        SELECT c.id,@HistoryReporter,c.zone_id,c.title,'CONFIRMED',c.reported,c.reported,
            c.reported,c.reported,z.name,c.type_id,'POTENTIAL_INCIDENT' FROM @cases c JOIN dbo.Zone z ON z.zone_id=c.zone_id;
        INSERT dbo.Incident(incident_id,incident_type_id,zone_id,reported_by_user_id,source_type,title,status,status_reason,
            closed_at,created_at,updated_at,staff_report_id)
        SELECT NEWID(),type_id,zone_id,@HistoryReporter,'STAFF_REPORT',title,disposition,
            CASE WHEN disposition='DISMISSED' THEN 'Not confirmed on inspection' END,
            DATEADD(minute,20,reported),reported,DATEADD(minute,20,reported),id FROM @cases;

        -- An accepted action whose review day is today. The API counts the alarms seven days before and after it.
        DECLARE @freezer uniqueidentifier=(SELECT zone_id FROM dbo.Zone WHERE code='D1-FROZEN'),
            @checkAccepted datetime2=(SELECT DATEADD(hour,10,midnight) FROM @past WHERE n=8), @alarms int;
        SELECT @alarms=COUNT(*) FROM @cases WHERE zone_id=@freezer AND reported<@checkAccepted;
        INSERT dbo.Recommendation(recommendation_id,supermarket_id,zone_id,recommendation_type,title,description,
            supporting_data_json,status,reviewed_by_user_id,reviewed_at,generated_at)
        SELECT NEWID(),@DemoStoreId,@freezer,'REVIEW_HISTORICAL_INCIDENT_PREVENTION','Check Frozen Foods more often',
            CONCAT(N'“Freezer temperature alarm” was reported ',@alarms,N' times. Add a check before 14:00.'),
            (SELECT JSON_QUERY((SELECT DATEADD(day,-14,@DemoDay) AS [from],DATEADD(day,-9,@DemoDay) AS [to],'Asia/Ho_Chi_Minh' AS timeZone,
                    @freezer AS zoneId,z.name AS zoneName,it.code AS eventType,it.name AS eventTypeName,@alarms AS eventCount,
                    @alarms AS daysWithEvents,'INCIDENTS' AS [source],'LIVE' AS dataScope,'historical-pattern-v5' AS ruleVersion,
                    JSON_QUERY(CONCAT(N'{"trigger":"REPEATED","priority":"MEDIUM","criticalCount":0,"repeatHour":14,"repeatDays":',@alarms,'}')) AS assessment
                    FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)) AS historicalEvidence,
                JSON_QUERY((SELECT i.incident_id AS recordId,'INCIDENTS' AS [source],it.name AS typeName,z.name AS zoneName,i.created_at AS recordedAt,
                    i.status,'STAFF_REPORT' AS sourceKind FROM dbo.Incident i WHERE i.zone_id=@freezer AND i.incident_type_id=it.incident_type_id
                    AND i.created_at<@checkAccepted FOR JSON PATH)) AS historicalRecords,
                JSON_QUERY(CONCAT(N'{"action":"CHECK_MORE_OFTEN","mainIssue":{"title":"Freezer temperature alarm","count":',@alarms,'}}')) AS context,
                'standard-wording' AS historicalModel,
                JSON_QUERY(CONCAT(N'{"action":"CHECK_MORE_OFTEN","reviewOn":"',CONVERT(char(10),@DemoDay,23),'"}')) AS actionPlan
             FOR JSON PATH,WITHOUT_ARRAY_WRAPPER),
            'ACCEPTED',@trialManager,@checkAccepted,DATEADD(hour,-1,@checkAccepted)
        FROM dbo.Zone z JOIN dbo.IncidentType it ON it.code='EQUIPMENT_MALFUNCTION' WHERE z.zone_id=@freezer AND @alarms>0;
        IF @@ROWCOUNT<>1 THROW 51353,'Check the Frozen Foods scenario.',1;

        DECLARE @spills table(id uniqueidentifier,reported datetime2(0));
        INSERT @spills SELECT NEWID(),DATEADD(minute,680,midnight) FROM @past WHERE n IN (1,3,5,9,12);
        INSERT dbo.StaffReport(report_id,reported_by_user_id,zone_id,title,status,confirmed_at,classified_at,
            created_at,updated_at,location_description,incident_type_id,report_category)
        SELECT id,@HistoryReporter,@HistoryZone,'Spill near shelf H3','CONFIRMED',reported,reported,
            reported,reported,'Shelf H3',@HistoryIncidentType,'POTENTIAL_INCIDENT' FROM @spills;
        INSERT dbo.Incident(incident_id,incident_type_id,zone_id,reported_by_user_id,source_type,title,status,
            closed_at,created_at,updated_at,staff_report_id)
        SELECT NEWID(),@HistoryIncidentType,@HistoryZone,@HistoryReporter,'STAFF_REPORT','Spill near shelf H3','CLOSED',
            DATEADD(minute,20,reported),reported,DATEADD(minute,20,reported),id FROM @spills;
    END;
    -- Live crowd heatmap starting values, same as V34.
    INSERT dbo.SystemSetting (setting_id, setting_key, setting_value, value_type, updated_by_user_id, updated_at)
    SELECT NEWID(), v.setting_key, v.setting_value, v.value_type, NULL, SYSUTCDATETIME()
    FROM (VALUES
        (N'crowd_heatmap.window_seconds', N'60', N'INTEGER'),
        (N'crowd_heatmap.medium_density', N'0.25', N'DECIMAL'),
        (N'crowd_heatmap.high_density', N'0.5', N'DECIMAL'),
        (N'crowd_heatmap.very_high_density', N'1', N'DECIMAL')
    ) AS v(setting_key, setting_value, value_type)
    WHERE NOT EXISTS (SELECT 1 FROM dbo.SystemSetting AS s WHERE s.setting_key = v.setting_key);
    COMMIT TRANSACTION;
    EXEC sys.sp_set_session_context N'ManagerDemo', @ManagerDemo;

    IF @ManagerDemo=1
        SELECT DATEADD(day,-6,@DemoDay) AS manager_from, @trialId AS impact_recommendation, @trialDate AS impact_after, @DemoDay AS manager_to,
            'Checkout 1' AS focus_zone, '18:00' AS peak_hour, DATEADD(day,2,@PlanningMonday) AS staffing_date,
            (SELECT COUNT(*) FROM dbo.OperationalEvent) AS seeded_events,
            (SELECT COUNT(*) FROM dbo.TrafficMetricBucket) AS traffic_buckets;

    SELECT DB_NAME() AS database_name, @DemoDay AS demo_date_vietnam,
           @ScheduleFirst AS schedule_from, @ScheduleLast AS schedule_to,
           @PlanningMonday AS reserved_swap_week,
           @DemoHistoryDay AS analytics_from, DATEADD(day, 1, @DemoHistoryDay) AS analytics_to, 'Household Aisle' AS analytics_zone,
           DATEADD(day, -30, @DemoDay) AS empty_analytics_from, DATEADD(day, -29, @DemoDay) AS empty_analytics_to,
           0 AS expected_events, CASE WHEN @ManagerDemo=1 THEN 2 ELSE 1 END AS expected_incidents, 2 AS expected_tasks,
           @DemoLocal AS seed_at_vietnam, @DemoTomorrow AS tomorrow_shift_date_vietnam;

    SELECT @ClosedIncident AS analytics_closed_incident_id, @DismissedIncident AS analytics_dismissed_incident_id,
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
-- Manager top-up: skipped for the council scenario or when the seed above failed.
IF ISNULL(CONVERT(int, SESSION_CONTEXT(N'ManagerDemo')), 0) <> 1 SET NOEXEC ON;
GO
-- BEGIN MANAGER TOP-UP
-- Manager demo top-up. The Initial Schema demo already contains this script (keep both copies equal).
-- Run this file alone only to fill later days without a reset.
-- Adds rows only; the one update fills check-in/out on past seeded shifts that have none.
-- 1. Repeats the latest seeded week for every missing day up to yesterday (Vietnam time).
-- 2. Adds finished Tasks with SLA times for the seeded events and incidents.
-- Rerunnable: days and records already filled are skipped. All rows are synthetic demo data.
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRY
BEGIN TRANSACTION;

DECLARE @cam uniqueidentifier = (SELECT camera_id FROM dbo.Camera WHERE code = 'DEMO-HISTORY');
DECLARE @reporter uniqueidentifier = (SELECT user_id FROM dbo.UserAccount WHERE code = 'D1-CLEANER-A');
DECLARE @operator uniqueidentifier = (SELECT user_id FROM dbo.UserAccount WHERE code = 'D1-OPERATOR-A');
IF @cam IS NULL OR @reporter IS NULL OR @operator IS NULL
    THROW 51400, 'Manager demo data not found. Run the Initial Schema demo first.', 1;

DECLARE @today date = CONVERT(date, DATEADD(hour, 7, SYSUTCDATETIME()));
DECLARE @last date = (SELECT MAX(CONVERT(date, DATEADD(hour, 7, bucket_utc))) FROM dbo.TrafficMetricBucket WHERE camera_id = @cam);
IF @last IS NULL THROW 51401, 'Seeded traffic not found.', 1;

-- Each missing day repeats the same weekday. A completed staffing trial day is replaced by the week before it.
DECLARE @days table (day date PRIMARY KEY, shift_days int NOT NULL);
INSERT @days
SELECT d.day, DATEDIFF(day, s.source_day, d.day)
FROM (SELECT TOP (366) DATEADD(day, ROW_NUMBER() OVER (ORDER BY (SELECT NULL)), @last) AS day FROM sys.all_objects) d
CROSS APPLY (VALUES (DATEADD(day, -7 * ((DATEDIFF(day, @last, d.day) + 6) / 7), d.day))) w(week_day)
CROSS APPLY (VALUES (CASE WHEN EXISTS (SELECT 1 FROM dbo.StaffingRequirement r WHERE r.work_date = w.week_day AND r.status = 'APPROVED')
                          THEN DATEADD(day, -7, w.week_day) ELSE w.week_day END)) s(source_day)
WHERE d.day < @today;

INSERT dbo.OperationalEvent (camera_id, zone_id, metric_value, detected_at, metadata_json, status, created_at,
    event_type_id, priority, last_observed_at, cleared_at, updated_at)
SELECT e.camera_id, e.zone_id, e.metric_value, DATEADD(day, d.shift_days, e.detected_at), e.metadata_json, e.status,
    DATEADD(day, d.shift_days, e.created_at), e.event_type_id, e.priority, DATEADD(day, d.shift_days, e.last_observed_at),
    DATEADD(day, d.shift_days, e.cleared_at), DATEADD(day, d.shift_days, e.updated_at)
FROM @days d JOIN dbo.OperationalEvent e
    ON CONVERT(date, DATEADD(hour, 7, e.detected_at)) = DATEADD(day, -d.shift_days, d.day)
WHERE e.camera_id = @cam AND e.status = 'CLEARED';
DECLARE @events int = @@ROWCOUNT;

-- Rows seeded before V33 have no wait yet. Same synthetic formula as the Initial Schema demo.
UPDATE dbo.TrafficMetricBucket SET max_wait_seconds = queue_seconds * 65 / observed_seconds + DATEPART(minute, bucket_utc) / 5 % 4 * 5
WHERE camera_id = @cam AND queue_seconds IS NOT NULL AND max_wait_seconds IS NULL;

INSERT dbo.TrafficMetricBucket (zone_id, bucket_utc, camera_id, configuration_key, observed_seconds, people_seconds, queue_seconds, max_wait_seconds, source_type)
SELECT b.zone_id, DATEADD(day, d.shift_days, b.bucket_utc), b.camera_id, b.configuration_key, b.observed_seconds,
    b.people_seconds, b.queue_seconds, b.max_wait_seconds, b.source_type
FROM @days d JOIN dbo.TrafficMetricBucket b
    ON CONVERT(date, DATEADD(hour, 7, b.bucket_utc)) = DATEADD(day, -d.shift_days, d.day)
WHERE b.camera_id = @cam;
DECLARE @buckets int = @@ROWCOUNT;

-- Incidents handled by the application always have an SLA snapshot; seeded ones do not.
DECLARE @reports table (new_id uniqueidentifier PRIMARY KEY, old_id uniqueidentifier NOT NULL, shift_days int NOT NULL);
INSERT @reports
SELECT NEWID(), i.staff_report_id, d.shift_days
FROM @days d JOIN dbo.Incident i ON CONVERT(date, DATEADD(hour, 7, i.created_at)) = DATEADD(day, -d.shift_days, d.day)
WHERE i.reported_by_user_id = @reporter AND i.source_type = 'STAFF_REPORT' AND i.sla_snapshot_json IS NULL
    AND i.status IN ('CLOSED', 'DISMISSED');
INSERT dbo.StaffReport (report_id, reported_by_user_id, zone_id, title, status, confirmed_at, classified_at,
    created_at, updated_at, location_description, incident_type_id, report_category)
SELECT n.new_id, r.reported_by_user_id, r.zone_id, r.title, r.status, DATEADD(day, n.shift_days, r.confirmed_at),
    DATEADD(day, n.shift_days, r.classified_at), DATEADD(day, n.shift_days, r.created_at),
    DATEADD(day, n.shift_days, r.updated_at), r.location_description, r.incident_type_id, r.report_category
FROM @reports n JOIN dbo.StaffReport r ON r.report_id = n.old_id;
INSERT dbo.Incident (incident_id, incident_type_id, zone_id, reported_by_user_id, source_type, title, status, status_reason,
    closed_at, created_at, updated_at, staff_report_id)
SELECT NEWID(), i.incident_type_id, i.zone_id, i.reported_by_user_id, i.source_type, i.title, i.status, i.status_reason,
    DATEADD(day, n.shift_days, i.closed_at), DATEADD(day, n.shift_days, i.created_at), DATEADD(day, n.shift_days, i.updated_at), n.new_id
FROM @reports n JOIN dbo.Incident i ON i.staff_report_id = n.old_id;
DECLARE @incidents int = @@ROWCOUNT;

UPDATE a SET check_in_at = t.starts, check_out_at = t.ends, updated_at = t.ends
FROM dbo.ShiftAssignment a JOIN dbo.[Shift] s ON s.shift_id = a.shift_id JOIN @days d ON d.day = a.work_date
CROSS APPLY (VALUES (DATEADD(minute, DATEDIFF(minute, '00:00', s.start_time) - 420, CAST(a.work_date AS datetime2(3))),
                     DATEADD(minute, DATEDIFF(minute, '00:00', s.end_time) - 420, CAST(a.work_date AS datetime2(3))))) t(starts, ends)
WHERE a.status = 'SCHEDULED' AND a.check_in_at IS NULL AND a.check_out_at IS NULL;
DECLARE @checkins int = @@ROWCOUNT;

-- One Task per live event or incident, handled by a checked-in person with the required specialty.
-- About one response in six is late. An event that ends before anyone accepts leaves a cancelled Task.
DECLARE @tasks table (task_id uniqueidentifier PRIMARY KEY DEFAULT NEWID(), event_id uniqueidentifier, incident_id uniqueidentifier,
    zone_id uniqueidentifier, type_id uniqueidentifier, policy_id uniqueidentifier, title nvarchar(200), staff_id uniqueidentifier,
    created datetime2(3), accepted datetime2(3), submitted datetime2(3), verified datetime2(3), cancelled datetime2(3), roll int);
INSERT @tasks (event_id, incident_id, zone_id, type_id, policy_id, title, staff_id, created, accepted, submitted, verified, cancelled, roll)
SELECT x.event_id, x.incident_id, x.zone_id, tt.task_type_id, p.policy_id, LEFT(x.title, 200), who.user_id, x.at_utc,
    IIF(c.is_cancelled = 1, NULL, DATEADD(second, a.sec, x.at_utc)),
    IIF(c.is_cancelled = 1, NULL, DATEADD(second, v.sec - 60, x.at_utc)),
    IIF(c.is_cancelled = 1, NULL, DATEADD(second, v.sec, x.at_utc)),
    IIF(c.is_cancelled = 1, x.end_utc, NULL), h.roll
FROM (
    SELECT e.event_id, CAST(NULL AS uniqueidentifier) AS incident_id, e.zone_id, e.detected_at AS at_utc, e.cleared_at AS end_utc,
        CONCAT(et.name, NCHAR(32), NCHAR(8212), NCHAR(32), z.name) AS title, 0 AS dismissed, e.event_type_id, CAST(NULL AS uniqueidentifier) AS incident_type_id
    FROM dbo.OperationalEvent e JOIN dbo.OperationalEventType et ON et.event_type_id = e.event_type_id JOIN dbo.Zone z ON z.zone_id = e.zone_id
    WHERE e.camera_id = @cam AND e.status = 'CLEARED' AND JSON_VALUE(e.metadata_json, '$.videoSourceType') = 'LIVE'
        AND NOT EXISTS (SELECT 1 FROM dbo.Task t WHERE t.event_id = e.event_id)
    UNION ALL
    SELECT NULL, i.incident_id, i.zone_id, i.created_at, i.closed_at, i.title, IIF(i.status = 'DISMISSED', 1, 0), NULL, i.incident_type_id
    FROM dbo.Incident i
    WHERE i.reported_by_user_id = @reporter AND i.source_type = 'STAFF_REPORT' AND i.sla_snapshot_json IS NULL
        AND i.status IN ('CLOSED', 'DISMISSED') AND NOT EXISTS (SELECT 1 FROM dbo.Task t WHERE t.incident_id = i.incident_id)
) x
JOIN dbo.SLAPolicy p ON p.is_enabled = 1 AND ((p.problem_domain = 'OPERATIONAL_EVENT' AND p.event_type_id = x.event_type_id)
    OR (p.problem_domain = 'INCIDENT' AND p.incident_type_id = x.incident_type_id))
CROSS APPLY (SELECT TOP (1) t.task_type_id, t.required_specialty_id FROM dbo.TaskType t
    WHERE t.task_type_id IN (SELECT task_type_id FROM dbo.OperationalEventTypeTaskType WHERE event_type_id = x.event_type_id
        UNION ALL SELECT task_type_id FROM dbo.IncidentTypeTaskType WHERE incident_type_id = x.incident_type_id) ORDER BY t.code) tt
CROSS APPLY (VALUES (CONVERT(int, ABS(CONVERT(bigint, CHECKSUM(x.zone_id, x.at_utc, x.title))) % 100))) h(roll)
CROSS APPLY (VALUES (CONVERT(int, p.response_target_sec * IIF(h.roll < 84, 0.25 + h.roll * 0.007, 1.05 + (h.roll - 84) * 0.02)))) a(sec)
CROSS APPLY (VALUES (CASE WHEN x.incident_id IS NOT NULL THEN IIF(a.sec + 240 > 660 + h.roll * 4, a.sec + 240, 660 + h.roll * 4)
    ELSE CONVERT(int, a.sec + 180 + (p.resolution_target_sec - a.sec) * IIF(h.roll % 11 = 0, 0.95, 0.15 + (h.roll % 7) * 0.07)) END)) v(sec)
CROSS APPLY (VALUES (IIF(x.dismissed = 1 OR (x.event_id IS NOT NULL AND DATEADD(second, a.sec, x.at_utc) >= x.end_utc), 1, 0))) c(is_cancelled)
CROSS APPLY (SELECT TOP (1) u.user_id FROM dbo.ShiftAssignment sa JOIN dbo.UserAccount u ON u.user_id = sa.user_id
    LEFT JOIN dbo.StaffZoneAssignment za ON za.shift_assignment_id = sa.shift_assignment_id AND za.zone_id = x.zone_id AND za.unassigned_at IS NULL
    WHERE sa.status = 'SCHEDULED' AND u.specialty_id = tt.required_specialty_id AND sa.check_in_at <= x.at_utc AND sa.check_out_at > x.at_utc
    ORDER BY IIF(za.zone_id IS NULL, 1, 0), CHECKSUM(u.user_id, x.at_utc)) who;

INSERT dbo.Task (task_id, incident_id, event_id, zone_id, title, priority, status, current_assignee_user_id, assigned_at, accepted_at,
    started_at, submitted_at, verified_by_user_id, verified_at, created_at, updated_at, origin_type, rejection_count, task_type_id,
    sla_policy_id, sla_snapshot_json, response_deadline_at, resolution_deadline_at, verification_mode, is_mandatory)
SELECT t.task_id, t.incident_id, t.event_id, t.zone_id, t.title, p.priority_code, IIF(t.verified IS NULL, 'CANCELLED', 'VERIFIED'),
    IIF(t.verified IS NULL, NULL, t.staff_id), t.accepted, t.accepted, t.accepted, t.submitted,
    IIF(t.verified IS NULL, NULL, @operator), t.verified, t.created, COALESCE(t.verified, t.cancelled),
    IIF(t.event_id IS NULL, 'INCIDENT', 'OPERATIONAL_EVENT'), 0, t.type_id, p.policy_id,
    (SELECT p.policy_id AS policyId, p.version AS policyVersion, p.event_type_id AS eventTypeId, p.incident_type_id AS incidentTypeId,
        p.priority_code AS priorityCode, p.response_target_sec AS responseTargetSec, p.resolution_target_sec AS resolutionTargetSec,
        p.offer_timeout_sec AS offerTimeoutSec, p.warning_percent AS warningPercent, CONCAT(CONVERT(varchar(23), t.created, 126), 'Z') AS appliedAt,
        CONCAT(CONVERT(varchar(23), DATEADD(second, p.response_target_sec, t.created), 126), 'Z') AS responseDeadlineAt,
        CONCAT(CONVERT(varchar(23), DATEADD(second, p.resolution_target_sec, t.created), 126), 'Z') AS resolutionDeadlineAt
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
    DATEADD(second, p.response_target_sec, t.created), DATEADD(second, p.resolution_target_sec, t.created), 'MANUAL', 1
FROM @tasks t JOIN dbo.SLAPolicy p ON p.policy_id = t.policy_id;
DECLARE @taskCount int = @@ROWCOUNT;

INSERT dbo.TaskAssignmentHistory (task_assignment_id, task_id, staff_user_id, assignment_type, status, assigned_at, responded_at)
SELECT NEWID(), task_id, staff_id, 'OFFER', 'ACCEPTED', created, accepted FROM @tasks WHERE accepted IS NOT NULL;

COMMIT TRANSACTION;
SELECT DB_NAME() AS [database], (SELECT COUNT(*) FROM @days) AS days_added, @events AS events_added, @buckets AS traffic_added,
    @incidents AS incidents_added, @checkins AS shifts_checked_in, @taskCount AS tasks_added;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
-- END MANAGER TOP-UP
GO
SET NOEXEC OFF;
GO
