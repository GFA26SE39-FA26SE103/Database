-- FA26SE103: initialize an existing, empty user database.
-- Select the target database in your SQL client and verify SELECT DB_NAME() first.
-- Run the whole file as one batch in a dedicated session, without an open transaction.
-- Includes approved reference catalogs and SLA policy defaults from the demo script.
-- No demo accounts, store layout, or runtime history. Provision the first Administrator
-- separately using the Back-End bootstrap instructions.
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

IF DB_NAME() IN (N'master', N'model', N'msdb', N'tempdb')
    THROW 51250, 'Select an empty user database before running this initializer.', 1;
IF @@TRANCOUNT <> 0
    THROW 51251, 'Run the initializer in a session without an open transaction.', 1;
IF EXISTS (SELECT 1 FROM sys.objects WHERE is_ms_shipped = 0)
    THROW 51252, 'The selected database is not empty. No changes were made.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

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

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON



SET ANSI_PADDING ON

CREATE NONCLUSTERED INDEX [IX_AuditLog_Entity] ON [dbo].[AuditLog]
(
	[entity_type] ASC,
	[entity_id] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_Camera_FloorId] ON [dbo].[Camera]
(
	[floor_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

SET ANSI_PADDING ON

CREATE NONCLUSTERED INDEX [IX_Camera_HealthStatus] ON [dbo].[Camera]
(
	[health_status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

SET ANSI_PADDING ON

CREATE NONCLUSTERED INDEX [IX_Camera_Status] ON [dbo].[Camera]
(
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_CameraCheckoutMapping_CounterId] ON [dbo].[CameraCheckoutMapping]
(
	[checkout_counter_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_CameraHealthEvent_Camera_DetectedAt] ON [dbo].[CameraHealthEvent]
(
	[camera_id] ASC,
	[detected_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

SET ANSI_PADDING ON

CREATE NONCLUSTERED INDEX [IX_CameraHealthEvent_Status] ON [dbo].[CameraHealthEvent]
(
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_CameraZoneMapping_Camera_Zone] ON [dbo].[CameraZoneMapping]
(
	[camera_id] ASC,
	[zone_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_CameraZoneMapping_ZoneId] ON [dbo].[CameraZoneMapping]
(
	[zone_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_Floor_SupermarketId] ON [dbo].[Floor]
(
	[supermarket_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_Incident_ResolutionDeadline_Open] ON [dbo].[Incident]
(
	[resolution_deadline_at] ASC
)
WHERE ([resolution_deadline_at] IS NOT NULL AND [closed_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_Incident_SLAPolicyId] ON [dbo].[Incident]
(
	[sla_policy_id] ASC
)
WHERE ([sla_policy_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_Incident_Zone_Type_Closed] ON [dbo].[Incident]
(
	[zone_id] ASC,
	[incident_type_id] ASC,
	[closed_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE UNIQUE NONCLUSTERED INDEX [UX_Incident_StaffReport] ON [dbo].[Incident]
(
	[staff_report_id] ASC
)
WHERE ([staff_report_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_MonitoringRule_ConfigId] ON [dbo].[MonitoringRule]
(
	[config_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_MonitoringRule_EventTypeId] ON [dbo].[MonitoringRule]
(
	[event_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE UNIQUE NONCLUSTERED INDEX [UX_MonitoringRule_Config_IncidentType] ON [dbo].[MonitoringRule] ([config_id], [incident_type_id]) WHERE [outcome_type]=N'INCIDENT' AND [incident_type_id] IS NOT NULL;

CREATE UNIQUE NONCLUSTERED INDEX [UX_MonitoringRule_Config_EventType] ON [dbo].[MonitoringRule]
(
	[config_id] ASC,
	[event_type_id] ASC
)
WHERE ([outcome_type]=N'OPERATIONAL_EVENT' AND [event_type_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_OperationalEvent_EventType_Time] ON [dbo].[OperationalEvent]
(
	[event_type_id] ASC,
	[detected_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_OperationalEvent_Zone_Time] ON [dbo].[OperationalEvent]
(
	[zone_id] ASC,
	[detected_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE UNIQUE NONCLUSTERED INDEX [UX_OperationalEvent_Active_Rule_Zone] ON [dbo].[OperationalEvent]
(
	[rule_id] ASC,
	[zone_id] ASC
)
WHERE ([cleared_at] IS NULL AND [rule_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

SET ANSI_PADDING ON

CREATE NONCLUSTERED INDEX [IX_ServiceHealthEvent_Service_DetectedAt] ON [dbo].[ServiceHealthEvent]
(
	[service_name] ASC,
	[detected_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

SET ANSI_PADDING ON

CREATE NONCLUSTERED INDEX [IX_ServiceHealthEvent_Unresolved] ON [dbo].[ServiceHealthEvent]
(
	[service_name] ASC,
	[status] ASC,
	[detected_at] DESC
)
WHERE ([resolved_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

SET ANSI_PADDING ON

CREATE UNIQUE NONCLUSTERED INDEX [UQ_Shift_Supermarket_Week_Name] ON [dbo].[Shift]
(
	[supermarket_id] ASC,
	[week_start] ASC,
	[name] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_ShiftSwapRequest_ExpiresAt] ON [dbo].[ShiftSwapRequest]
(
	[expires_at] ASC
)
WHERE ([expires_at] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_ShiftSwapRequest_Requester_CreatedAt] ON [dbo].[ShiftSwapRequest]
(
	[requested_by_user_id] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

SET ANSI_PADDING ON

CREATE NONCLUSTERED INDEX [IX_ShiftSwapRequest_Status_CreatedAt] ON [dbo].[ShiftSwapRequest]
(
	[status] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

SET ANSI_PADDING ON

CREATE NONCLUSTERED INDEX [IX_ShiftSwapRequest_Target_Status] ON [dbo].[ShiftSwapRequest]
(
	[target_user_id] ASC,
	[status] ASC
)
WHERE ([target_user_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_SLAPolicy_EventTypeId] ON [dbo].[SLAPolicy]
(
	[event_type_id] ASC
)
WHERE ([event_type_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_SLAPolicy_IncidentTypeId] ON [dbo].[SLAPolicy]
(
	[incident_type_id] ASC
)
WHERE ([incident_type_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

SET ANSI_PADDING ON

CREATE UNIQUE NONCLUSTERED INDEX [UX_SLAPolicy_Enabled_IncidentFallback] ON [dbo].[SLAPolicy]
(
	[problem_domain] ASC
)
WHERE ([is_enabled]=(1) AND [problem_domain]=N'INCIDENT' AND [incident_type_id] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE UNIQUE NONCLUSTERED INDEX [UX_SLAPolicy_Enabled_IncidentScope] ON [dbo].[SLAPolicy]
(
	[incident_type_id] ASC
)
WHERE ([is_enabled]=(1) AND [problem_domain]=N'INCIDENT')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE UNIQUE NONCLUSTERED INDEX [UX_SLAPolicy_Enabled_IncidentType] ON [dbo].[SLAPolicy]
(
	[incident_type_id] ASC
)
WHERE ([is_enabled]=(1) AND [problem_domain]=N'INCIDENT' AND [incident_type_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE UNIQUE NONCLUSTERED INDEX [UX_SLAPolicy_Enabled_OperationalEventType] ON [dbo].[SLAPolicy]
(
	[event_type_id] ASC
)
WHERE ([is_enabled]=(1) AND [problem_domain]=N'OPERATIONAL_EVENT')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE UNIQUE NONCLUSTERED INDEX [UX_SLAPolicy_Enabled_StandaloneTaskType] ON [dbo].[SLAPolicy]
(
	[task_type_id] ASC
)
WHERE ([is_enabled]=(1) AND [problem_domain]=N'STANDALONE_TASK' AND [task_type_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_SLAPolicyAction_PolicyId] ON [dbo].[SLAPolicyAction]
(
	[policy_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_SLAPolicyAction_TargetRoleId] ON [dbo].[SLAPolicyAction]
(
	[target_role_id] ASC
)
WHERE ([target_role_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
CREATE NONCLUSTERED INDEX [IX_SLAPolicyAction_TaskTypeId] ON [dbo].[SLAPolicyAction]
(
	[task_type_id] ASC
)
WHERE ([task_type_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_StaffReport_IncidentType] ON [dbo].[StaffReport]
(
	[incident_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_StaffReportMedia_Report_UploadedAt] ON [dbo].[StaffReportMedia]
(
	[report_id] ASC,
	[uploaded_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE UNIQUE NONCLUSTERED INDEX [UX_StaffZoneAssignment_Active] ON [dbo].[StaffZoneAssignment]
(
	[shift_assignment_id] ASC,
	[zone_id] ASC
)
WHERE ([unassigned_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

SET ANSI_PADDING ON

CREATE NONCLUSTERED INDEX [IX_Task_Assignee_Status] ON [dbo].[Task]
(
	[current_assignee_user_id] ASC,
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_Task_PlannedStart_Open] ON [dbo].[Task]
(
	[planned_start_at] ASC
)
WHERE ([planned_start_at] IS NOT NULL AND [started_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_Task_ResolutionDeadline_Open] ON [dbo].[Task]
(
	[resolution_deadline_at] ASC
)
WHERE ([resolution_deadline_at] IS NOT NULL AND [verified_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_Task_ResponseDeadline_Open] ON [dbo].[Task]
(
	[response_deadline_at] ASC
)
WHERE ([response_deadline_at] IS NOT NULL AND [accepted_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_Task_SLAPolicyId] ON [dbo].[Task]
(
	[sla_policy_id] ASC
)
WHERE ([sla_policy_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_Task_TaskTypeId] ON [dbo].[Task]
(
	[task_type_id] ASC
)
WHERE ([task_type_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

SET ANSI_PADDING ON

CREATE NONCLUSTERED INDEX [IX_Task_Zone_Status] ON [dbo].[Task]
(
	[zone_id] ASC,
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

SET ANSI_PADDING ON

CREATE NONCLUSTERED INDEX [IX_TaskOffer_Staff_Status_Expiry] ON [dbo].[TaskOffer]
(
	[staff_user_id] ASC,
	[status] ASC,
	[expires_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

SET ANSI_PADDING ON

CREATE NONCLUSTERED INDEX [IX_TaskOffer_Task_Status] ON [dbo].[TaskOffer]
(
	[task_id] ASC,
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE UNIQUE NONCLUSTERED INDEX [UX_TaskOffer_Accepted_Task] ON [dbo].[TaskOffer]
(
	[task_id] ASC
)
WHERE ([status]=N'ACCEPTED')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_TaskType_RequiredSpecialtyId] ON [dbo].[TaskType]
(
	[required_specialty_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_UserAccount_RoleId] ON [dbo].[UserAccount]
(
	[role_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_UserAccount_SpecialtyId] ON [dbo].[UserAccount]
(
	[specialty_id] ASC
)
WHERE ([specialty_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_UserDevice_User_RevokedAt] ON [dbo].[UserDevice]
(
	[user_id] ASC,
	[revoked_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

CREATE NONCLUSTERED INDEX [IX_Zone_FloorId] ON [dbo].[Zone]
(
	[floor_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]

SET ANSI_PADDING ON



ALTER TABLE [dbo].[AuditLog] ADD  CONSTRAINT [DF_AuditLog_Id]  DEFAULT (newsequentialid()) FOR [audit_log_id]

ALTER TABLE [dbo].[AuditLog] ADD  CONSTRAINT [DF_AuditLog_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[Camera] ADD  DEFAULT (newsequentialid()) FOR [camera_id]

ALTER TABLE [dbo].[Camera] ADD  CONSTRAINT [DF_Camera_Status]  DEFAULT ('INACTIVE') FOR [status]

ALTER TABLE [dbo].[Camera] ADD  CONSTRAINT [DF_Camera_HealthStatus]  DEFAULT ('UNKNOWN') FOR [health_status]

ALTER TABLE [dbo].[Camera] ADD  CONSTRAINT [DF_Camera_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[Camera] ADD  CONSTRAINT [DF_Camera_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[CameraCheckoutMapping] ADD  DEFAULT (newsequentialid()) FOR [mapping_id]

ALTER TABLE [dbo].[CameraCheckoutMapping] ADD  CONSTRAINT [DF_CameraCheckoutMapping_IsEnabled]  DEFAULT ((0)) FOR [is_enabled]

ALTER TABLE [dbo].[CameraCheckoutMapping] ADD  CONSTRAINT [DF_CameraCheckoutMapping_IsQueueSource]  DEFAULT ((0)) FOR [is_queue_source]

ALTER TABLE [dbo].[CameraCheckoutMapping] ADD  CONSTRAINT [DF_CameraCheckoutMapping_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[CameraCheckoutMapping] ADD  CONSTRAINT [DF_CameraCheckoutMapping_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[CameraConnection] ADD  DEFAULT (newsequentialid()) FOR [connection_id]

ALTER TABLE [dbo].[CameraConnection] ADD  CONSTRAINT [DF_CameraConnection_IsEnabled]  DEFAULT ((0)) FOR [is_enabled]

ALTER TABLE [dbo].[CameraConnection] ADD  CONSTRAINT [DF_CameraConnection_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[CameraConnection] ADD  CONSTRAINT [DF_CameraConnection_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[CameraHealthEvent] ADD  DEFAULT (newsequentialid()) FOR [health_event_id]

ALTER TABLE [dbo].[CameraHealthEvent] ADD  CONSTRAINT [DF_CameraHealthEvent_Status]  DEFAULT ('OPEN') FOR [status]

ALTER TABLE [dbo].[CameraHealthEvent] ADD  CONSTRAINT [DF_CameraHealthEvent_DetectedAt]  DEFAULT (sysutcdatetime()) FOR [detected_at]

ALTER TABLE [dbo].[CameraZoneMapping] ADD  DEFAULT (newsequentialid()) FOR [camera_zone_id]

ALTER TABLE [dbo].[CameraZoneMapping] ADD  CONSTRAINT [DF_CameraZoneMapping_Status]  DEFAULT ('ACTIVE') FOR [status]

ALTER TABLE [dbo].[CameraZoneMapping] ADD  CONSTRAINT [DF_CameraZoneMapping_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[CameraZoneMapping] ADD  CONSTRAINT [DF_CameraZoneMapping_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[CheckoutCounter] ADD  DEFAULT (newsequentialid()) FOR [checkout_counter_id]

ALTER TABLE [dbo].[CheckoutCounter] ADD  CONSTRAINT [DF_CheckoutCounter_IsEnabled]  DEFAULT ((0)) FOR [is_enabled]

ALTER TABLE [dbo].[CheckoutCounter] ADD  CONSTRAINT [DF_CheckoutCounter_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[CheckoutCounter] ADD  CONSTRAINT [DF_CheckoutCounter_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[Floor] ADD  DEFAULT (newsequentialid()) FOR [floor_id]

ALTER TABLE [dbo].[Floor] ADD  CONSTRAINT [DF_Floor_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[Floor] ADD  CONSTRAINT [DF_Floor_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[Incident] ADD  CONSTRAINT [DF_Incident_Id]  DEFAULT (newsequentialid()) FOR [incident_id]

ALTER TABLE [dbo].[Incident] ADD  CONSTRAINT [DF_Incident_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[Incident] ADD  CONSTRAINT [DF_Incident_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[IncidentMedia] ADD  CONSTRAINT [DF_IncidentMedia_Id]  DEFAULT (newsequentialid()) FOR [incident_media_id]

ALTER TABLE [dbo].[IncidentMedia] ADD  CONSTRAINT [DF_IncidentMedia_UploadedAt]  DEFAULT (sysutcdatetime()) FOR [uploaded_at]

ALTER TABLE [dbo].[IncidentType] ADD  CONSTRAINT [DF_IncidentType_Id]  DEFAULT (newsequentialid()) FOR [incident_type_id]

ALTER TABLE [dbo].[IncidentType] ADD  CONSTRAINT [DF_IncidentType_BeforePhoto]  DEFAULT ((0)) FOR [requires_before_photo]

ALTER TABLE [dbo].[IncidentType] ADD  CONSTRAINT [DF_IncidentType_Status]  DEFAULT (N'ACTIVE') FOR [status]

ALTER TABLE [dbo].[IncidentType] ADD  CONSTRAINT [DF_IncidentType_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[IncidentType] ADD  CONSTRAINT [DF_IncidentType_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[MonitoringConfiguration] ADD  DEFAULT (newsequentialid()) FOR [config_id]

ALTER TABLE [dbo].[MonitoringConfiguration] ADD  CONSTRAINT [DF_MonitoringConfiguration_Confidence]  DEFAULT ((0.5000)) FOR [confidence_threshold]

ALTER TABLE [dbo].[MonitoringConfiguration] ADD  CONSTRAINT [DF_MonitoringConfiguration_Status]  DEFAULT ('DRAFT') FOR [status]

ALTER TABLE [dbo].[MonitoringConfiguration] ADD  CONSTRAINT [DF_MonitoringConfiguration_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[MonitoringConfiguration] ADD  CONSTRAINT [DF_MonitoringConfiguration_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[MonitoringRule] ADD  CONSTRAINT [DF_MonitoringRule_Id]  DEFAULT (newsequentialid()) FOR [rule_id]

ALTER TABLE [dbo].[MonitoringRule] ADD  CONSTRAINT [DF_MonitoringRule_Sustain]  DEFAULT ((30)) FOR [sustain_sec]

ALTER TABLE [dbo].[MonitoringRule] ADD  CONSTRAINT [DF_MonitoringRule_Cooldown]  DEFAULT ((300)) FOR [cooldown_sec]

ALTER TABLE [dbo].[MonitoringRule] ADD  CONSTRAINT [DF_MonitoringRule_Enabled]  DEFAULT ((1)) FOR [enabled]

ALTER TABLE [dbo].[MonitoringRule] ADD  CONSTRAINT [DF_MonitoringRule_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[MonitoringRule] ADD  CONSTRAINT [DF_MonitoringRule_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[MonitoringRule] ADD  CONSTRAINT [DF_MonitoringRule_OutcomeType]  DEFAULT (N'OPERATIONAL_EVENT') FOR [outcome_type]

ALTER TABLE [dbo].[MonitoringRule] ADD  CONSTRAINT [DF_MonitoringRule_ClearDuration]  DEFAULT ((60)) FOR [clear_duration_sec]

ALTER TABLE [dbo].[Notification] ADD  CONSTRAINT [DF_Notification_Id]  DEFAULT (newsequentialid()) FOR [notification_id]

ALTER TABLE [dbo].[Notification] ADD  CONSTRAINT [DF_Notification_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[NotificationRecipient] ADD  CONSTRAINT [DF_NotificationRecipient_Id]  DEFAULT (newsequentialid()) FOR [notification_recipient_id]

ALTER TABLE [dbo].[NotificationRecipient] ADD  CONSTRAINT [DF_NotificationRecipient_AttemptCount]  DEFAULT ((0)) FOR [attempt_count]

ALTER TABLE [dbo].[OperationalEvent] ADD  CONSTRAINT [DF_OperationalEvent_Id]  DEFAULT (newsequentialid()) FOR [event_id]

ALTER TABLE [dbo].[OperationalEvent] ADD  CONSTRAINT [DF_OperationalEvent_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[OperationalEventType] ADD  CONSTRAINT [DF_OperationalEventType_Id]  DEFAULT (newsequentialid()) FOR [event_type_id]

ALTER TABLE [dbo].[OperationalEventType] ADD  CONSTRAINT [DF_OperationalEventType_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[OperationalEventType] ADD  CONSTRAINT [DF_OperationalEventType_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[Recommendation] ADD  CONSTRAINT [DF_Recommendation_Id]  DEFAULT (newsequentialid()) FOR [recommendation_id]

ALTER TABLE [dbo].[Recommendation] ADD  CONSTRAINT [DF_Recommendation_GeneratedAt]  DEFAULT (sysutcdatetime()) FOR [generated_at]

ALTER TABLE [dbo].[Role] ADD  DEFAULT (newsequentialid()) FOR [role_id]

ALTER TABLE [dbo].[Role] ADD  CONSTRAINT [DF_Role_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[ServiceHealthEvent] ADD  CONSTRAINT [DF_ServiceHealthEvent_Id]  DEFAULT (newsequentialid()) FOR [health_event_id]

ALTER TABLE [dbo].[ServiceHealthEvent] ADD  CONSTRAINT [DF_ServiceHealthEvent_DetectedAt]  DEFAULT (sysutcdatetime()) FOR [detected_at]

ALTER TABLE [dbo].[Shift] ADD  CONSTRAINT [DF_Shift_Id]  DEFAULT (newsequentialid()) FOR [shift_id]

ALTER TABLE [dbo].[Shift] ADD  CONSTRAINT [DF_Shift_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[Shift] ADD  CONSTRAINT [DF_Shift_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[ShiftAssignment] ADD  CONSTRAINT [DF_ShiftAssignment_Id]  DEFAULT (newsequentialid()) FOR [shift_assignment_id]

ALTER TABLE [dbo].[ShiftAssignment] ADD  CONSTRAINT [DF_ShiftAssignment_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[ShiftAssignment] ADD  CONSTRAINT [DF_ShiftAssignment_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[ShiftSwapRequest] ADD  CONSTRAINT [DF_ShiftSwapRequest_Id]  DEFAULT (newsequentialid()) FOR [swap_request_id]

ALTER TABLE [dbo].[ShiftSwapRequest] ADD  CONSTRAINT [DF_ShiftSwapRequest_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[ShiftSwapRequest] ADD  CONSTRAINT [DF_ShiftSwapRequest_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[SLAPolicy] ADD  CONSTRAINT [DF_SLAPolicy_Id]  DEFAULT (newsequentialid()) FOR [policy_id]

ALTER TABLE [dbo].[SLAPolicy] ADD  CONSTRAINT [DF_SLAPolicy_Enabled]  DEFAULT ((1)) FOR [is_enabled]

ALTER TABLE [dbo].[SLAPolicy] ADD  CONSTRAINT [DF_SLAPolicy_Version]  DEFAULT ((1)) FOR [version]

ALTER TABLE [dbo].[SLAPolicy] ADD  CONSTRAINT [DF_SLAPolicy_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[SLAPolicy] ADD  CONSTRAINT [DF_SLAPolicy_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[SLAPolicy] ADD  CONSTRAINT [DF_SLAPolicy_WarningPercent]  DEFAULT ((80)) FOR [warning_percent]

ALTER TABLE [dbo].[SLAPolicyAction] ADD  CONSTRAINT [DF_SLAPolicyAction_Id]  DEFAULT (newsequentialid()) FOR [action_id]

ALTER TABLE [dbo].[SLAPolicyAction] ADD  CONSTRAINT [DF_SLAPolicyAction_Enabled]  DEFAULT ((1)) FOR [is_enabled]

ALTER TABLE [dbo].[SLAPolicyAction] ADD  CONSTRAINT [DF_SLAPolicyAction_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[SLAPolicyAction] ADD  CONSTRAINT [DF_SLAPolicyAction_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[StaffReport] ADD  CONSTRAINT [DF_StaffReport_Id]  DEFAULT (newsequentialid()) FOR [report_id]

ALTER TABLE [dbo].[StaffReport] ADD  CONSTRAINT [DF_StaffReport_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[StaffReport] ADD  CONSTRAINT [DF_StaffReport_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[StaffReportMedia] ADD  CONSTRAINT [DF_StaffReportMedia_Id]  DEFAULT (newsequentialid()) FOR [media_id]

ALTER TABLE [dbo].[StaffReportMedia] ADD  CONSTRAINT [DF_StaffReportMedia_UploadedAt]  DEFAULT (sysutcdatetime()) FOR [uploaded_at]

ALTER TABLE [dbo].[StaffSpecialty] ADD  CONSTRAINT [DF_StaffSpecialty_Id]  DEFAULT (newsequentialid()) FOR [specialty_id]

ALTER TABLE [dbo].[StaffUnavailability] ADD  CONSTRAINT [DF_StaffUnavailability_Id]  DEFAULT (newsequentialid()) FOR [unavailability_id]

ALTER TABLE [dbo].[StaffUnavailability] ADD  CONSTRAINT [DF_StaffUnavailability_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[StaffZoneAssignment] ADD  CONSTRAINT [DF_StaffZoneAssignment_Id]  DEFAULT (newsequentialid()) FOR [staff_zone_assignment_id]

ALTER TABLE [dbo].[StaffZoneAssignment] ADD  CONSTRAINT [DF_StaffZoneAssignment_AssignedAt]  DEFAULT (sysutcdatetime()) FOR [assigned_at]

ALTER TABLE [dbo].[Supermarket] ADD  DEFAULT (newsequentialid()) FOR [supermarket_id]

ALTER TABLE [dbo].[Supermarket] ADD  CONSTRAINT [DF_Supermarket_Status]  DEFAULT ('ACTIVE') FOR [status]

ALTER TABLE [dbo].[Supermarket] ADD  CONSTRAINT [DF_Supermarket_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[Supermarket] ADD  CONSTRAINT [DF_Supermarket_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[SystemSetting] ADD  CONSTRAINT [DF_SystemSetting_Id]  DEFAULT (newsequentialid()) FOR [setting_id]

ALTER TABLE [dbo].[SystemSetting] ADD  CONSTRAINT [DF_SystemSetting_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[Task] ADD  CONSTRAINT [DF_Task_Id]  DEFAULT (newsequentialid()) FOR [task_id]

ALTER TABLE [dbo].[Task] ADD  CONSTRAINT [DF_Task_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[Task] ADD  CONSTRAINT [DF_Task_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[Task] ADD  CONSTRAINT [DF_Task_RejectionCount]  DEFAULT ((0)) FOR [rejection_count]

ALTER TABLE [dbo].[Task] ADD  CONSTRAINT [DF_Task_IsMandatory]  DEFAULT ((0)) FOR [is_mandatory]

ALTER TABLE [dbo].[TaskAssignmentHistory] ADD  CONSTRAINT [DF_TaskAssignmentHistory_Id]  DEFAULT (newsequentialid()) FOR [task_assignment_id]

ALTER TABLE [dbo].[TaskAssignmentHistory] ADD  CONSTRAINT [DF_TaskAssignmentHistory_AssignedAt]  DEFAULT (sysutcdatetime()) FOR [assigned_at]

ALTER TABLE [dbo].[TaskEvidence] ADD  CONSTRAINT [DF_TaskEvidence_Id]  DEFAULT (newsequentialid()) FOR [evidence_id]

ALTER TABLE [dbo].[TaskEvidence] ADD  CONSTRAINT [DF_TaskEvidence_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[TaskOffer] ADD  CONSTRAINT [DF_TaskOffer_Id]  DEFAULT (newsequentialid()) FOR [offer_id]

ALTER TABLE [dbo].[TaskOffer] ADD  CONSTRAINT [DF_TaskOffer_Status]  DEFAULT (N'PENDING') FOR [status]

ALTER TABLE [dbo].[TaskOffer] ADD  CONSTRAINT [DF_TaskOffer_OfferedAt]  DEFAULT (sysutcdatetime()) FOR [offered_at]

ALTER TABLE [dbo].[TaskType] ADD  CONSTRAINT [DF_TaskType_Id]  DEFAULT (newsequentialid()) FOR [task_type_id]

ALTER TABLE [dbo].[UserAccount] ADD  DEFAULT (newsequentialid()) FOR [user_id]

ALTER TABLE [dbo].[UserAccount] ADD  CONSTRAINT [DF_UserAccount_Status]  DEFAULT (N'ACTIVE') FOR [status]

ALTER TABLE [dbo].[UserAccount] ADD  CONSTRAINT [DF_UserAccount_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[UserAccount] ADD  CONSTRAINT [DF_UserAccount_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[UserDevice] ADD  CONSTRAINT [DF_UserDevice_Id]  DEFAULT (newsequentialid()) FOR [device_id]

ALTER TABLE [dbo].[UserDevice] ADD  CONSTRAINT [DF_UserDevice_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[Zone] ADD  DEFAULT (newsequentialid()) FOR [zone_id]

ALTER TABLE [dbo].[Zone] ADD  CONSTRAINT [DF_Zone_Status]  DEFAULT ('ACTIVE') FOR [status]

ALTER TABLE [dbo].[Zone] ADD  CONSTRAINT [DF_Zone_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]

ALTER TABLE [dbo].[Zone] ADD  CONSTRAINT [DF_Zone_UpdatedAt]  DEFAULT (sysutcdatetime()) FOR [updated_at]

ALTER TABLE [dbo].[Zone] ADD  CONSTRAINT [DF_Zone_MinStaff]  DEFAULT ((0)) FOR [min_staff]

ALTER TABLE [dbo].[ZoneAdjacency] ADD  CONSTRAINT [DF_ZoneAdjacency_Id]  DEFAULT (newsequentialid()) FOR [zone_adjacency_id]

ALTER TABLE [dbo].[ZoneAdjacency] ADD  CONSTRAINT [DF_ZoneAdjacency_CreatedAt]  DEFAULT (sysutcdatetime()) FOR [created_at]





ALTER TABLE [dbo].[AuditLog]  WITH CHECK ADD  CONSTRAINT [FK_AuditLog_User] FOREIGN KEY([user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[AuditLog] CHECK CONSTRAINT [FK_AuditLog_User]

ALTER TABLE [dbo].[Camera]  WITH CHECK ADD  CONSTRAINT [FK_Camera_Floor] FOREIGN KEY([floor_id])
REFERENCES [dbo].[Floor] ([floor_id])

ALTER TABLE [dbo].[Camera] CHECK CONSTRAINT [FK_Camera_Floor]

ALTER TABLE [dbo].[CameraCheckoutMapping]  WITH CHECK ADD  CONSTRAINT [FK_CameraCheckoutMapping_Camera] FOREIGN KEY([camera_id])
REFERENCES [dbo].[Camera] ([camera_id])

ALTER TABLE [dbo].[CameraCheckoutMapping] CHECK CONSTRAINT [FK_CameraCheckoutMapping_Camera]

ALTER TABLE [dbo].[CameraCheckoutMapping]  WITH CHECK ADD  CONSTRAINT [FK_CameraCheckoutMapping_Counter] FOREIGN KEY([checkout_counter_id])
REFERENCES [dbo].[CheckoutCounter] ([checkout_counter_id])

ALTER TABLE [dbo].[CameraCheckoutMapping] CHECK CONSTRAINT [FK_CameraCheckoutMapping_Counter]

ALTER TABLE [dbo].[CameraConnection]  WITH CHECK ADD  CONSTRAINT [FK_CameraConnection_Camera] FOREIGN KEY([camera_id])
REFERENCES [dbo].[Camera] ([camera_id])

ALTER TABLE [dbo].[CameraConnection] CHECK CONSTRAINT [FK_CameraConnection_Camera]

ALTER TABLE [dbo].[CameraHealthEvent]  WITH CHECK ADD  CONSTRAINT [FK_CameraHealthEvent_Camera] FOREIGN KEY([camera_id])
REFERENCES [dbo].[Camera] ([camera_id])

ALTER TABLE [dbo].[CameraHealthEvent] CHECK CONSTRAINT [FK_CameraHealthEvent_Camera]

ALTER TABLE [dbo].[CameraHealthEvent]  WITH CHECK ADD  CONSTRAINT [FK_CameraHealthEvent_Investigator] FOREIGN KEY([investigated_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[CameraHealthEvent] CHECK CONSTRAINT [FK_CameraHealthEvent_Investigator]

ALTER TABLE [dbo].[CameraZoneMapping]  WITH CHECK ADD  CONSTRAINT [FK_CameraZoneMapping_Camera] FOREIGN KEY([camera_id])
REFERENCES [dbo].[Camera] ([camera_id])

ALTER TABLE [dbo].[CameraZoneMapping] CHECK CONSTRAINT [FK_CameraZoneMapping_Camera]

ALTER TABLE [dbo].[CameraZoneMapping]  WITH CHECK ADD  CONSTRAINT [FK_CameraZoneMapping_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])

ALTER TABLE [dbo].[CameraZoneMapping] CHECK CONSTRAINT [FK_CameraZoneMapping_Zone]

ALTER TABLE [dbo].[CheckoutCounter]  WITH CHECK ADD  CONSTRAINT [FK_CheckoutCounter_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])

ALTER TABLE [dbo].[CheckoutCounter] CHECK CONSTRAINT [FK_CheckoutCounter_Zone]

ALTER TABLE [dbo].[Floor]  WITH CHECK ADD  CONSTRAINT [FK_Floor_Supermarket] FOREIGN KEY([supermarket_id])
REFERENCES [dbo].[Supermarket] ([supermarket_id])

ALTER TABLE [dbo].[Floor] CHECK CONSTRAINT [FK_Floor_Supermarket]

ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [FK_Incident_Reporter] FOREIGN KEY([reported_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [FK_Incident_Reporter]

ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [FK_Incident_SLAPolicy] FOREIGN KEY([sla_policy_id])
REFERENCES [dbo].[SLAPolicy] ([policy_id])

ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [FK_Incident_SLAPolicy]

ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [FK_Incident_StaffReport] FOREIGN KEY([staff_report_id])
REFERENCES [dbo].[StaffReport] ([report_id])

ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [FK_Incident_StaffReport]

ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [FK_Incident_Type] FOREIGN KEY([incident_type_id])
REFERENCES [dbo].[IncidentType] ([incident_type_id])

ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [FK_Incident_Type]

ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [FK_Incident_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])

ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [FK_Incident_Zone]

ALTER TABLE [dbo].[IncidentMedia]  WITH CHECK ADD  CONSTRAINT [FK_IncidentMedia_Incident] FOREIGN KEY([incident_id])
REFERENCES [dbo].[Incident] ([incident_id])

ALTER TABLE [dbo].[IncidentMedia] CHECK CONSTRAINT [FK_IncidentMedia_Incident]

ALTER TABLE [dbo].[MonitoringConfiguration]  WITH CHECK ADD  CONSTRAINT [FK_MonitoringConfiguration_CreatedBy] FOREIGN KEY([created_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[MonitoringConfiguration] CHECK CONSTRAINT [FK_MonitoringConfiguration_CreatedBy]

ALTER TABLE [dbo].[MonitoringConfiguration]  WITH CHECK ADD  CONSTRAINT [FK_MonitoringConfiguration_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])

ALTER TABLE [dbo].[MonitoringConfiguration] CHECK CONSTRAINT [FK_MonitoringConfiguration_Zone]

ALTER TABLE [dbo].[MonitoringRule] WITH CHECK ADD CONSTRAINT [FK_MonitoringRule_IncidentType] FOREIGN KEY ([incident_type_id]) REFERENCES [dbo].[IncidentType] ([incident_type_id]);

ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [FK_MonitoringRule_Configuration] FOREIGN KEY([config_id])
REFERENCES [dbo].[MonitoringConfiguration] ([config_id])

ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [FK_MonitoringRule_Configuration]

ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [FK_MonitoringRule_OperationalEventType] FOREIGN KEY([event_type_id])
REFERENCES [dbo].[OperationalEventType] ([event_type_id])

ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [FK_MonitoringRule_OperationalEventType]

ALTER TABLE [dbo].[Notification]  WITH CHECK ADD  CONSTRAINT [FK_Notification_Camera] FOREIGN KEY([camera_id])
REFERENCES [dbo].[Camera] ([camera_id])

ALTER TABLE [dbo].[Notification] CHECK CONSTRAINT [FK_Notification_Camera]

ALTER TABLE [dbo].[Notification]  WITH CHECK ADD  CONSTRAINT [FK_Notification_Event] FOREIGN KEY([event_id])
REFERENCES [dbo].[OperationalEvent] ([event_id])

ALTER TABLE [dbo].[Notification] CHECK CONSTRAINT [FK_Notification_Event]

ALTER TABLE [dbo].[Notification]  WITH CHECK ADD  CONSTRAINT [FK_Notification_Incident] FOREIGN KEY([incident_id])
REFERENCES [dbo].[Incident] ([incident_id])

ALTER TABLE [dbo].[Notification] CHECK CONSTRAINT [FK_Notification_Incident]

ALTER TABLE [dbo].[Notification]  WITH CHECK ADD  CONSTRAINT [FK_Notification_Task] FOREIGN KEY([task_id])
REFERENCES [dbo].[Task] ([task_id])

ALTER TABLE [dbo].[Notification] CHECK CONSTRAINT [FK_Notification_Task]

ALTER TABLE [dbo].[NotificationRecipient]  WITH CHECK ADD  CONSTRAINT [FK_NotificationRecipient_Notification] FOREIGN KEY([notification_id])
REFERENCES [dbo].[Notification] ([notification_id])

ALTER TABLE [dbo].[NotificationRecipient] CHECK CONSTRAINT [FK_NotificationRecipient_Notification]

ALTER TABLE [dbo].[NotificationRecipient]  WITH CHECK ADD  CONSTRAINT [FK_NotificationRecipient_User] FOREIGN KEY([user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[NotificationRecipient] CHECK CONSTRAINT [FK_NotificationRecipient_User]

ALTER TABLE [dbo].[OperationalEvent]  WITH CHECK ADD  CONSTRAINT [FK_OperationalEvent_Camera] FOREIGN KEY([camera_id])
REFERENCES [dbo].[Camera] ([camera_id])

ALTER TABLE [dbo].[OperationalEvent] CHECK CONSTRAINT [FK_OperationalEvent_Camera]

ALTER TABLE [dbo].[OperationalEvent]  WITH CHECK ADD  CONSTRAINT [FK_OperationalEvent_OperationalEventType] FOREIGN KEY([event_type_id])
REFERENCES [dbo].[OperationalEventType] ([event_type_id])

ALTER TABLE [dbo].[OperationalEvent] CHECK CONSTRAINT [FK_OperationalEvent_OperationalEventType]

ALTER TABLE [dbo].[OperationalEvent]  WITH CHECK ADD  CONSTRAINT [FK_OperationalEvent_Rule] FOREIGN KEY([rule_id])
REFERENCES [dbo].[MonitoringRule] ([rule_id])

ALTER TABLE [dbo].[OperationalEvent] CHECK CONSTRAINT [FK_OperationalEvent_Rule]

ALTER TABLE [dbo].[OperationalEvent]  WITH CHECK ADD  CONSTRAINT [FK_OperationalEvent_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])

ALTER TABLE [dbo].[OperationalEvent] CHECK CONSTRAINT [FK_OperationalEvent_Zone]

ALTER TABLE [dbo].[Recommendation]  WITH CHECK ADD  CONSTRAINT [FK_Recommendation_Event] FOREIGN KEY([event_id])
REFERENCES [dbo].[OperationalEvent] ([event_id])

ALTER TABLE [dbo].[Recommendation] CHECK CONSTRAINT [FK_Recommendation_Event]

ALTER TABLE [dbo].[Recommendation]  WITH CHECK ADD  CONSTRAINT [FK_Recommendation_Reviewer] FOREIGN KEY([reviewed_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[Recommendation] CHECK CONSTRAINT [FK_Recommendation_Reviewer]

ALTER TABLE [dbo].[Recommendation]  WITH CHECK ADD  CONSTRAINT [FK_Recommendation_Supermarket] FOREIGN KEY([supermarket_id])
REFERENCES [dbo].[Supermarket] ([supermarket_id])

ALTER TABLE [dbo].[Recommendation] CHECK CONSTRAINT [FK_Recommendation_Supermarket]

ALTER TABLE [dbo].[Recommendation]  WITH CHECK ADD  CONSTRAINT [FK_Recommendation_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])

ALTER TABLE [dbo].[Recommendation] CHECK CONSTRAINT [FK_Recommendation_Zone]

ALTER TABLE [dbo].[Shift]  WITH CHECK ADD  CONSTRAINT [FK_Shift_Supermarket] FOREIGN KEY([supermarket_id])
REFERENCES [dbo].[Supermarket] ([supermarket_id])

ALTER TABLE [dbo].[Shift] CHECK CONSTRAINT [FK_Shift_Supermarket]

ALTER TABLE [dbo].[ShiftAssignment]  WITH CHECK ADD  CONSTRAINT [FK_ShiftAssignment_Shift] FOREIGN KEY([shift_id])
REFERENCES [dbo].[Shift] ([shift_id])

ALTER TABLE [dbo].[ShiftAssignment] CHECK CONSTRAINT [FK_ShiftAssignment_Shift]

ALTER TABLE [dbo].[ShiftAssignment]  WITH CHECK ADD  CONSTRAINT [FK_ShiftAssignment_User] FOREIGN KEY([user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[ShiftAssignment] CHECK CONSTRAINT [FK_ShiftAssignment_User]

ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [FK_ShiftSwapRequest_CancelledBy] FOREIGN KEY([cancelled_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [FK_ShiftSwapRequest_CancelledBy]

ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [FK_ShiftSwapRequest_Decider] FOREIGN KEY([decided_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [FK_ShiftSwapRequest_Decider]

ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [FK_ShiftSwapRequest_Requester] FOREIGN KEY([requested_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [FK_ShiftSwapRequest_Requester]

ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [FK_ShiftSwapRequest_RequesterAssignment] FOREIGN KEY([requester_shift_assignment_id])
REFERENCES [dbo].[ShiftAssignment] ([shift_assignment_id])

ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [FK_ShiftSwapRequest_RequesterAssignment]

ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [FK_ShiftSwapRequest_TargetAssignment] FOREIGN KEY([target_shift_assignment_id])
REFERENCES [dbo].[ShiftAssignment] ([shift_assignment_id])

ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [FK_ShiftSwapRequest_TargetAssignment]

ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [FK_ShiftSwapRequest_TargetUser] FOREIGN KEY([target_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [FK_ShiftSwapRequest_TargetUser]

ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [FK_SLAPolicy_EventType] FOREIGN KEY([event_type_id])
REFERENCES [dbo].[OperationalEventType] ([event_type_id])

ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [FK_SLAPolicy_EventType]

ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [FK_SLAPolicy_IncidentType] FOREIGN KEY([incident_type_id])
REFERENCES [dbo].[IncidentType] ([incident_type_id])

ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [FK_SLAPolicy_IncidentType]

ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [FK_SLAPolicy_TaskType] FOREIGN KEY([task_type_id])
REFERENCES [dbo].[TaskType] ([task_type_id])

ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [FK_SLAPolicy_TaskType]

ALTER TABLE [dbo].[SLAPolicyAction]  WITH CHECK ADD  CONSTRAINT [FK_SLAPolicyAction_Policy] FOREIGN KEY([policy_id])
REFERENCES [dbo].[SLAPolicy] ([policy_id])

ALTER TABLE [dbo].[SLAPolicyAction] CHECK CONSTRAINT [FK_SLAPolicyAction_Policy]

ALTER TABLE [dbo].[SLAPolicyAction]  WITH CHECK ADD  CONSTRAINT [FK_SLAPolicyAction_TargetRole] FOREIGN KEY([target_role_id])
REFERENCES [dbo].[Role] ([role_id])

ALTER TABLE [dbo].[SLAPolicyAction] CHECK CONSTRAINT [FK_SLAPolicyAction_TargetRole]
ALTER TABLE [dbo].[SLAPolicyAction]  WITH CHECK ADD  CONSTRAINT [FK_SLAPolicyAction_TaskType] FOREIGN KEY([task_type_id])
REFERENCES [dbo].[TaskType] ([task_type_id])

ALTER TABLE [dbo].[SLAPolicyAction] CHECK CONSTRAINT [FK_SLAPolicyAction_TaskType]

ALTER TABLE [dbo].[StaffReport]  WITH CHECK ADD  CONSTRAINT [FK_StaffReport_IncidentType] FOREIGN KEY([incident_type_id])
REFERENCES [dbo].[IncidentType] ([incident_type_id])

ALTER TABLE [dbo].[StaffReport] CHECK CONSTRAINT [FK_StaffReport_IncidentType]

ALTER TABLE [dbo].[StaffReport]  WITH CHECK ADD  CONSTRAINT [FK_StaffReport_Reporter] FOREIGN KEY([reported_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[StaffReport] CHECK CONSTRAINT [FK_StaffReport_Reporter]

ALTER TABLE [dbo].[StaffReport]  WITH CHECK ADD  CONSTRAINT [FK_StaffReport_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])

ALTER TABLE [dbo].[StaffReport] CHECK CONSTRAINT [FK_StaffReport_Zone]

ALTER TABLE [dbo].[StaffReportMedia]  WITH CHECK ADD  CONSTRAINT [FK_StaffReportMedia_Report] FOREIGN KEY([report_id])
REFERENCES [dbo].[StaffReport] ([report_id])

ALTER TABLE [dbo].[StaffReportMedia] CHECK CONSTRAINT [FK_StaffReportMedia_Report]

ALTER TABLE [dbo].[StaffReportMedia]  WITH CHECK ADD  CONSTRAINT [FK_StaffReportMedia_Uploader] FOREIGN KEY([uploaded_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[StaffReportMedia] CHECK CONSTRAINT [FK_StaffReportMedia_Uploader]

ALTER TABLE [dbo].[StaffUnavailability]  WITH CHECK ADD  CONSTRAINT [FK_StaffUnavailability_User] FOREIGN KEY([user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[StaffUnavailability] CHECK CONSTRAINT [FK_StaffUnavailability_User]

ALTER TABLE [dbo].[StaffZoneAssignment]  WITH CHECK ADD  CONSTRAINT [FK_StaffZoneAssignment_ShiftAssignment] FOREIGN KEY([shift_assignment_id])
REFERENCES [dbo].[ShiftAssignment] ([shift_assignment_id])

ALTER TABLE [dbo].[StaffZoneAssignment] CHECK CONSTRAINT [FK_StaffZoneAssignment_ShiftAssignment]

ALTER TABLE [dbo].[StaffZoneAssignment]  WITH CHECK ADD  CONSTRAINT [FK_StaffZoneAssignment_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])

ALTER TABLE [dbo].[StaffZoneAssignment] CHECK CONSTRAINT [FK_StaffZoneAssignment_Zone]

ALTER TABLE [dbo].[SystemSetting]  WITH CHECK ADD  CONSTRAINT [FK_SystemSetting_UpdatedBy] FOREIGN KEY([updated_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[SystemSetting] CHECK CONSTRAINT [FK_SystemSetting_UpdatedBy]

ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_AssignedBy] FOREIGN KEY([assigned_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_AssignedBy]

ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_CurrentAssignee] FOREIGN KEY([current_assignee_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_CurrentAssignee]

ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_Event] FOREIGN KEY([event_id])
REFERENCES [dbo].[OperationalEvent] ([event_id])

ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_Event]

ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_Incident] FOREIGN KEY([incident_id])
REFERENCES [dbo].[Incident] ([incident_id])

ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_Incident]

ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_SLAPolicy] FOREIGN KEY([sla_policy_id])
REFERENCES [dbo].[SLAPolicy] ([policy_id])

ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_SLAPolicy]

ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_StaffReport] FOREIGN KEY([staff_report_id])
REFERENCES [dbo].[StaffReport] ([report_id])

ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_StaffReport]

ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_TaskType] FOREIGN KEY([task_type_id])
REFERENCES [dbo].[TaskType] ([task_type_id])

ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_TaskType]

ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_VerifiedBy] FOREIGN KEY([verified_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_VerifiedBy]

ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [FK_Task_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])

ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [FK_Task_Zone]

ALTER TABLE [dbo].[TaskAssignmentHistory]  WITH CHECK ADD  CONSTRAINT [FK_TaskAssignmentHistory_AssignedBy] FOREIGN KEY([assigned_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[TaskAssignmentHistory] CHECK CONSTRAINT [FK_TaskAssignmentHistory_AssignedBy]

ALTER TABLE [dbo].[TaskAssignmentHistory]  WITH CHECK ADD  CONSTRAINT [FK_TaskAssignmentHistory_Staff] FOREIGN KEY([staff_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[TaskAssignmentHistory] CHECK CONSTRAINT [FK_TaskAssignmentHistory_Staff]

ALTER TABLE [dbo].[TaskAssignmentHistory]  WITH CHECK ADD  CONSTRAINT [FK_TaskAssignmentHistory_Task] FOREIGN KEY([task_id])
REFERENCES [dbo].[Task] ([task_id])

ALTER TABLE [dbo].[TaskAssignmentHistory] CHECK CONSTRAINT [FK_TaskAssignmentHistory_Task]

ALTER TABLE [dbo].[TaskEvidence]  WITH CHECK ADD  CONSTRAINT [FK_TaskEvidence_Submitter] FOREIGN KEY([submitted_by_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[TaskEvidence] CHECK CONSTRAINT [FK_TaskEvidence_Submitter]

ALTER TABLE [dbo].[TaskEvidence]  WITH CHECK ADD  CONSTRAINT [FK_TaskEvidence_Task] FOREIGN KEY([task_id])
REFERENCES [dbo].[Task] ([task_id])

ALTER TABLE [dbo].[TaskEvidence] CHECK CONSTRAINT [FK_TaskEvidence_Task]

ALTER TABLE [dbo].[TaskOffer]  WITH CHECK ADD  CONSTRAINT [FK_TaskOffer_StaffUser] FOREIGN KEY([staff_user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[TaskOffer] CHECK CONSTRAINT [FK_TaskOffer_StaffUser]

ALTER TABLE [dbo].[TaskOffer]  WITH CHECK ADD  CONSTRAINT [FK_TaskOffer_Task] FOREIGN KEY([task_id])
REFERENCES [dbo].[Task] ([task_id])

ALTER TABLE [dbo].[TaskOffer] CHECK CONSTRAINT [FK_TaskOffer_Task]

ALTER TABLE [dbo].[TaskType]  WITH CHECK ADD  CONSTRAINT [FK_TaskType_RequiredSpecialty] FOREIGN KEY([required_specialty_id])
REFERENCES [dbo].[StaffSpecialty] ([specialty_id])

ALTER TABLE [dbo].[TaskType] CHECK CONSTRAINT [FK_TaskType_RequiredSpecialty]

ALTER TABLE [dbo].[UserAccount]  WITH CHECK ADD  CONSTRAINT [FK_UserAccount_Role] FOREIGN KEY([role_id])
REFERENCES [dbo].[Role] ([role_id])

ALTER TABLE [dbo].[UserAccount] CHECK CONSTRAINT [FK_UserAccount_Role]

ALTER TABLE [dbo].[UserAccount]  WITH CHECK ADD  CONSTRAINT [FK_UserAccount_Specialty] FOREIGN KEY([specialty_id])
REFERENCES [dbo].[StaffSpecialty] ([specialty_id])

ALTER TABLE [dbo].[UserAccount] CHECK CONSTRAINT [FK_UserAccount_Specialty]

ALTER TABLE [dbo].[UserDevice]  WITH CHECK ADD  CONSTRAINT [FK_UserDevice_User] FOREIGN KEY([user_id])
REFERENCES [dbo].[UserAccount] ([user_id])

ALTER TABLE [dbo].[UserDevice] CHECK CONSTRAINT [FK_UserDevice_User]

ALTER TABLE [dbo].[Zone]  WITH CHECK ADD  CONSTRAINT [FK_Zone_Floor] FOREIGN KEY([floor_id])
REFERENCES [dbo].[Floor] ([floor_id])

ALTER TABLE [dbo].[Zone] CHECK CONSTRAINT [FK_Zone_Floor]

ALTER TABLE [dbo].[ZoneAdjacency]  WITH CHECK ADD  CONSTRAINT [FK_ZoneAdjacency_AdjacentZone] FOREIGN KEY([adjacent_zone_id])
REFERENCES [dbo].[Zone] ([zone_id])

ALTER TABLE [dbo].[ZoneAdjacency] CHECK CONSTRAINT [FK_ZoneAdjacency_AdjacentZone]

ALTER TABLE [dbo].[ZoneAdjacency]  WITH CHECK ADD  CONSTRAINT [FK_ZoneAdjacency_Zone] FOREIGN KEY([zone_id])
REFERENCES [dbo].[Zone] ([zone_id])

ALTER TABLE [dbo].[ZoneAdjacency] CHECK CONSTRAINT [FK_ZoneAdjacency_Zone]









ALTER TABLE [dbo].[AuditLog]  WITH CHECK ADD  CONSTRAINT [CK_AuditLog_NewJson] CHECK  (([new_values_json] IS NULL OR isjson([new_values_json])=(1)))

ALTER TABLE [dbo].[AuditLog] CHECK CONSTRAINT [CK_AuditLog_NewJson]

ALTER TABLE [dbo].[AuditLog]  WITH CHECK ADD  CONSTRAINT [CK_AuditLog_OldJson] CHECK  (([old_values_json] IS NULL OR isjson([old_values_json])=(1)))

ALTER TABLE [dbo].[AuditLog] CHECK CONSTRAINT [CK_AuditLog_OldJson]

ALTER TABLE [dbo].[AuditLog]  WITH CHECK ADD  CONSTRAINT [CK_AuditLog_ResultStatus] CHECK  (([result_status] IS NULL OR len(ltrim(rtrim([result_status])))>(0)))

ALTER TABLE [dbo].[AuditLog] CHECK CONSTRAINT [CK_AuditLog_ResultStatus]

ALTER TABLE [dbo].[Camera]  WITH CHECK ADD  CONSTRAINT [CK_Camera_HealthStatus] CHECK  (([health_status]='ERROR' OR [health_status]='OFFLINE' OR [health_status]='ONLINE' OR [health_status]='UNKNOWN'))

ALTER TABLE [dbo].[Camera] CHECK CONSTRAINT [CK_Camera_HealthStatus]

ALTER TABLE [dbo].[Camera]  WITH CHECK ADD  CONSTRAINT [CK_Camera_MapX] CHECK  (([map_x] IS NULL OR [map_x]>=(0) AND [map_x]<=(1)))

ALTER TABLE [dbo].[Camera] CHECK CONSTRAINT [CK_Camera_MapX]

ALTER TABLE [dbo].[Camera]  WITH CHECK ADD  CONSTRAINT [CK_Camera_MapY] CHECK  (([map_y] IS NULL OR [map_y]>=(0) AND [map_y]<=(1)))

ALTER TABLE [dbo].[Camera] CHECK CONSTRAINT [CK_Camera_MapY]

ALTER TABLE [dbo].[Camera]  WITH CHECK ADD  CONSTRAINT [CK_Camera_Rotation] CHECK  (([map_rotation_deg] IS NULL OR [map_rotation_deg]>=(0) AND [map_rotation_deg]<(360)))

ALTER TABLE [dbo].[Camera] CHECK CONSTRAINT [CK_Camera_Rotation]

ALTER TABLE [dbo].[Camera]  WITH CHECK ADD  CONSTRAINT [CK_Camera_Status] CHECK  (([status]='DISABLED' OR [status]='INACTIVE' OR [status]='ACTIVE'))

ALTER TABLE [dbo].[Camera] CHECK CONSTRAINT [CK_Camera_Status]

ALTER TABLE [dbo].[CameraCheckoutMapping]  WITH CHECK ADD  CONSTRAINT [CK_CameraCheckoutMapping_LaneROI_JSON] CHECK  ((isjson([lane_roi])=(1) AND len(replace(replace(replace(replace([lane_roi],N' ',N''),nchar((9)),N''),nchar((10)),N''),nchar((13)),N''))>(2)))

ALTER TABLE [dbo].[CameraCheckoutMapping] CHECK CONSTRAINT [CK_CameraCheckoutMapping_LaneROI_JSON]

ALTER TABLE [dbo].[CameraCheckoutMapping]  WITH CHECK ADD  CONSTRAINT [CK_CameraCheckoutMapping_ServiceROI_JSON] CHECK  (([service_roi] IS NULL OR isjson([service_roi])=(1) AND len(ltrim(rtrim([service_roi])))>(2)))

ALTER TABLE [dbo].[CameraCheckoutMapping] CHECK CONSTRAINT [CK_CameraCheckoutMapping_ServiceROI_JSON]

ALTER TABLE [dbo].[CameraCheckoutMapping]  WITH CHECK ADD  CONSTRAINT [CK_CameraCheckoutMapping_StaffROI_JSON] CHECK  ((isjson([staff_roi])=(1) AND len(replace(replace(replace(replace([staff_roi],N' ',N''),nchar((9)),N''),nchar((10)),N''),nchar((13)),N''))>(2)))

ALTER TABLE [dbo].[CameraCheckoutMapping] CHECK CONSTRAINT [CK_CameraCheckoutMapping_StaffROI_JSON]

ALTER TABLE [dbo].[CameraConnection]  WITH CHECK ADD  CONSTRAINT [CK_CameraConnection_Protocol] CHECK  (([protocol]='FILE' OR [protocol]='WEBRTC' OR [protocol]='HLS' OR [protocol]='HTTP' OR [protocol]='RTSP'))

ALTER TABLE [dbo].[CameraConnection] CHECK CONSTRAINT [CK_CameraConnection_Protocol]

ALTER TABLE [dbo].[CameraConnection]  WITH CHECK ADD  CONSTRAINT [CK_CameraConnection_SourceType] CHECK  (([source_type]='DEMO' OR [source_type]='RECORDED' OR [source_type]='LIVE'))

ALTER TABLE [dbo].[CameraConnection] CHECK CONSTRAINT [CK_CameraConnection_SourceType]

ALTER TABLE [dbo].[CameraConnection]  WITH CHECK ADD  CONSTRAINT [CK_CameraConnection_TestResult] CHECK  (([last_test_result] IS NULL OR ([last_test_result]='FAILED' OR [last_test_result]='SUCCESS')))

ALTER TABLE [dbo].[CameraConnection] CHECK CONSTRAINT [CK_CameraConnection_TestResult]

ALTER TABLE [dbo].[CameraHealthEvent]  WITH CHECK ADD  CONSTRAINT [CK_CameraHealthEvent_Status] CHECK  (([status]='RESOLVED' OR [status]='INVESTIGATING' OR [status]='OPEN'))

ALTER TABLE [dbo].[CameraHealthEvent] CHECK CONSTRAINT [CK_CameraHealthEvent_Status]

ALTER TABLE [dbo].[CameraZoneMapping]  WITH CHECK ADD  CONSTRAINT [CK_CameraZoneMapping_ROI_JSON] CHECK  ((isjson([roi_polygon])=(1)))

ALTER TABLE [dbo].[CameraZoneMapping] CHECK CONSTRAINT [CK_CameraZoneMapping_ROI_JSON]

ALTER TABLE [dbo].[CameraZoneMapping]  WITH CHECK ADD  CONSTRAINT [CK_CameraZoneMapping_Status] CHECK  (([status]='INACTIVE' OR [status]='ACTIVE'))

ALTER TABLE [dbo].[CameraZoneMapping] CHECK CONSTRAINT [CK_CameraZoneMapping_Status]

ALTER TABLE [dbo].[Floor]  WITH CHECK ADD  CONSTRAINT [CK_Floor_MapSize] CHECK  (([map_width] IS NULL AND [map_height] IS NULL OR [map_width]>(0) AND [map_height]>(0)))

ALTER TABLE [dbo].[Floor] CHECK CONSTRAINT [CK_Floor_MapSize]

ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [CK_Incident_Closure] CHECK  ((([status]=N'DISMISSED' OR [status]=N'CLOSED') AND [closed_at] IS NOT NULL OR NOT ([status]=N'DISMISSED' OR [status]=N'CLOSED') AND [closed_at] IS NULL))

ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_Closure]

ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [CK_Incident_MitigatedAt] CHECK  (([mitigated_at] IS NULL OR [mitigated_at]>=[created_at]))

ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_MitigatedAt]

ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [CK_Incident_Reason] CHECK  ((NOT ([status]=N'DISMISSED') OR [status_reason] IS NOT NULL AND len(ltrim(rtrim([status_reason])))>(0)))

ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_Reason]

ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [CK_Incident_SlaSnapshotJson] CHECK  (([sla_snapshot_json] IS NULL OR isjson([sla_snapshot_json])=(1)))

ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_SlaSnapshotJson]

ALTER TABLE [dbo].[Incident] WITH CHECK ADD CONSTRAINT [CK_Incident_Source] CHECK ([source_type]=N'STAFF_REPORT' AND [staff_report_id] IS NOT NULL OR [source_type]=N'AI_DETECTION' AND [staff_report_id] IS NULL AND [reported_by_user_id] IS NULL)

ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_Source]

ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [CK_Incident_Status] CHECK  (([status]=N'DISMISSED' OR [status]=N'CLOSED' OR [status]=N'PENDING_VERIFICATION' OR [status]=N'IN_HANDLING' OR [status]=N'DISPATCHED' OR [status]=N'DETECTED'))

ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_Status]

ALTER TABLE [dbo].[Incident]  WITH CHECK ADD  CONSTRAINT [CK_Incident_Title] CHECK  ((len(ltrim(rtrim([title])))>(0)))

ALTER TABLE [dbo].[Incident] CHECK CONSTRAINT [CK_Incident_Title]

ALTER TABLE [dbo].[IncidentType]  WITH CHECK ADD  CONSTRAINT [CK_IncidentType_Status] CHECK  (([status]=N'INACTIVE' OR [status]=N'ACTIVE'))

ALTER TABLE [dbo].[IncidentType] CHECK CONSTRAINT [CK_IncidentType_Status]

ALTER TABLE [dbo].[MonitoringConfiguration]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringConfiguration_Confidence] CHECK  (([confidence_threshold]>=(0) AND [confidence_threshold]<=(1)))

ALTER TABLE [dbo].[MonitoringConfiguration] CHECK CONSTRAINT [CK_MonitoringConfiguration_Confidence]

ALTER TABLE [dbo].[MonitoringConfiguration]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringConfiguration_Status] CHECK  (([status]='INACTIVE' OR [status]='ACTIVE' OR [status]='DRAFT'))

ALTER TABLE [dbo].[MonitoringConfiguration] CHECK CONSTRAINT [CK_MonitoringConfiguration_Status]

ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringRule_ClearDuration] CHECK  (([clear_duration_sec]>(0)))

ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_ClearDuration]

ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringRule_Cooldown] CHECK  (([cooldown_sec]>=(0)))

ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_Cooldown]

ALTER TABLE [dbo].[MonitoringRule] WITH CHECK ADD CONSTRAINT [CK_MonitoringRule_ExactlyOneOutcome] CHECK (([outcome_type]=N'OPERATIONAL_EVENT' AND [event_type_id] IS NOT NULL AND [incident_type_id] IS NULL) OR ([outcome_type]=N'INCIDENT' AND [event_type_id] IS NULL AND [incident_type_id] IS NOT NULL))

ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_ExactlyOneOutcome]

ALTER TABLE [dbo].[MonitoringRule] WITH CHECK ADD CONSTRAINT [CK_MonitoringRule_OutcomeType] CHECK ([outcome_type] IN (N'OPERATIONAL_EVENT', N'INCIDENT'))

ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_OutcomeType]

ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringRule_ParametersJson] CHECK  (([parameters_json] IS NULL OR isjson([parameters_json])=(1)))

ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_ParametersJson]

ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringRule_Sustain] CHECK  (([sustain_sec]>=(0)))

ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_Sustain]

ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringRule_Thresholds] CHECK (([outcome_type]=N'INCIDENT' AND [warning_threshold] IS NULL AND [critical_threshold] IS NULL) OR ([outcome_type]=N'OPERATIONAL_EVENT' AND [warning_threshold] IS NOT NULL AND [critical_threshold] IS NOT NULL AND [warning_threshold]>=(0) AND [critical_threshold]>[warning_threshold]))

ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_Thresholds]

ALTER TABLE [dbo].[MonitoringRule]  WITH CHECK ADD  CONSTRAINT [CK_MonitoringRule_Unit] CHECK (([outcome_type]=N'INCIDENT' AND [threshold_unit] IS NULL) OR ([outcome_type]=N'OPERATIONAL_EVENT' AND [threshold_unit] IS NOT NULL AND len(ltrim(rtrim([threshold_unit])))>(0)))

ALTER TABLE [dbo].[MonitoringRule] CHECK CONSTRAINT [CK_MonitoringRule_Unit]

ALTER TABLE [dbo].[NotificationRecipient]  WITH CHECK ADD  CONSTRAINT [CK_NotificationRecipient_AttemptCount] CHECK  (([attempt_count]>=(0)))

ALTER TABLE [dbo].[NotificationRecipient] CHECK CONSTRAINT [CK_NotificationRecipient_AttemptCount]

ALTER TABLE [dbo].[NotificationRecipient]  WITH CHECK ADD  CONSTRAINT [CK_NotificationRecipient_AttemptState] CHECK  (([attempt_count]=(0) AND [last_attempt_at] IS NULL OR [attempt_count]>(0) AND [last_attempt_at] IS NOT NULL))

ALTER TABLE [dbo].[NotificationRecipient] CHECK CONSTRAINT [CK_NotificationRecipient_AttemptState]

ALTER TABLE [dbo].[NotificationRecipient]  WITH CHECK ADD  CONSTRAINT [CK_NotificationRecipient_Times] CHECK  (([read_at] IS NULL OR [delivered_at] IS NULL OR [read_at]>=[delivered_at]))

ALTER TABLE [dbo].[NotificationRecipient] CHECK CONSTRAINT [CK_NotificationRecipient_Times]

ALTER TABLE [dbo].[OperationalEvent]  WITH CHECK ADD  CONSTRAINT [CK_OperationalEvent_Json] CHECK  (([metadata_json] IS NULL OR isjson([metadata_json])=(1)))

ALTER TABLE [dbo].[OperationalEvent] CHECK CONSTRAINT [CK_OperationalEvent_Json]

ALTER TABLE [dbo].[OperationalEvent]  WITH CHECK ADD  CONSTRAINT [CK_OperationalEvent_Metric] CHECK  (([metric_value]>=(0)))

ALTER TABLE [dbo].[OperationalEvent] CHECK CONSTRAINT [CK_OperationalEvent_Metric]

ALTER TABLE [dbo].[OperationalEvent]  WITH CHECK ADD  CONSTRAINT [CK_OperationalEvent_Priority] CHECK  (([priority]=N'CRITICAL' OR [priority]=N'WARNING' OR [priority]=N'INFO'))

ALTER TABLE [dbo].[OperationalEvent] CHECK CONSTRAINT [CK_OperationalEvent_Priority]

ALTER TABLE [dbo].[OperationalEvent]  WITH CHECK ADD  CONSTRAINT [CK_OperationalEvent_Status_V4] CHECK  ((len(ltrim(rtrim([status])))>(0)))

ALTER TABLE [dbo].[OperationalEvent] CHECK CONSTRAINT [CK_OperationalEvent_Status_V4]

ALTER TABLE [dbo].[OperationalEventType]  WITH CHECK ADD  CONSTRAINT [CK_OperationalEventType_Code] CHECK  ((len(ltrim(rtrim([code])))>(0)))

ALTER TABLE [dbo].[OperationalEventType] CHECK CONSTRAINT [CK_OperationalEventType_Code]

ALTER TABLE [dbo].[OperationalEventType]  WITH CHECK ADD  CONSTRAINT [CK_OperationalEventType_Measurement] CHECK  ((len(ltrim(rtrim([measurement_type])))>(0)))

ALTER TABLE [dbo].[OperationalEventType] CHECK CONSTRAINT [CK_OperationalEventType_Measurement]

ALTER TABLE [dbo].[OperationalEventType]  WITH CHECK ADD  CONSTRAINT [CK_OperationalEventType_Status] CHECK  (([status]=N'INACTIVE' OR [status]=N'ACTIVE'))

ALTER TABLE [dbo].[OperationalEventType] CHECK CONSTRAINT [CK_OperationalEventType_Status]

ALTER TABLE [dbo].[Recommendation]  WITH CHECK ADD  CONSTRAINT [CK_Recommendation_Expiry] CHECK  (([expires_at] IS NULL OR [expires_at]>=[generated_at]))

ALTER TABLE [dbo].[Recommendation] CHECK CONSTRAINT [CK_Recommendation_Expiry]

ALTER TABLE [dbo].[Recommendation]  WITH CHECK ADD  CONSTRAINT [CK_Recommendation_SupportingJson] CHECK  (([supporting_data_json] IS NULL OR isjson([supporting_data_json])=(1)))

ALTER TABLE [dbo].[Recommendation] CHECK CONSTRAINT [CK_Recommendation_SupportingJson]

ALTER TABLE [dbo].[ServiceHealthEvent]  WITH CHECK ADD  CONSTRAINT [CK_ServiceHealthEvent_ServiceName] CHECK  ((len(ltrim(rtrim([service_name])))>(0)))

ALTER TABLE [dbo].[ServiceHealthEvent] CHECK CONSTRAINT [CK_ServiceHealthEvent_ServiceName]

ALTER TABLE [dbo].[ServiceHealthEvent]  WITH CHECK ADD  CONSTRAINT [CK_ServiceHealthEvent_Status] CHECK  ((len(ltrim(rtrim([status])))>(0)))

ALTER TABLE [dbo].[ServiceHealthEvent] CHECK CONSTRAINT [CK_ServiceHealthEvent_Status]

ALTER TABLE [dbo].[ServiceHealthEvent]  WITH CHECK ADD  CONSTRAINT [CK_ServiceHealthEvent_Times] CHECK  (([resolved_at] IS NULL OR [resolved_at]>=[detected_at]))

ALTER TABLE [dbo].[ServiceHealthEvent] CHECK CONSTRAINT [CK_ServiceHealthEvent_Times]

ALTER TABLE [dbo].[Shift]  WITH CHECK ADD  CONSTRAINT [CK_Shift_Status] CHECK  ((len(ltrim(rtrim([status])))>(0)))

ALTER TABLE [dbo].[Shift] CHECK CONSTRAINT [CK_Shift_Status]

ALTER TABLE [dbo].[Shift]  WITH CHECK ADD  CONSTRAINT [CK_Shift_Time] CHECK  (([start_time]<>[end_time]))

ALTER TABLE [dbo].[Shift] CHECK CONSTRAINT [CK_Shift_Time]

ALTER TABLE [dbo].[Shift]  WITH CHECK ADD  CONSTRAINT [CK_Shift_WeekStart_Monday] CHECK  ((datediff(day,CONVERT([date],'19000101'),[week_start])%(7)=(0)))

ALTER TABLE [dbo].[Shift] CHECK CONSTRAINT [CK_Shift_WeekStart_Monday]

ALTER TABLE [dbo].[ShiftAssignment]  WITH CHECK ADD  CONSTRAINT [CK_ShiftAssignment_CheckTimes] CHECK  (([check_out_at] IS NULL OR [check_in_at] IS NOT NULL AND [check_out_at]>=[check_in_at]))

ALTER TABLE [dbo].[ShiftAssignment] CHECK CONSTRAINT [CK_ShiftAssignment_CheckTimes]

ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [CK_ShiftSwapRequest_Cancellation] CHECK  (([cancelled_at] IS NULL AND [cancelled_by_user_id] IS NULL AND [cancellation_reason] IS NULL OR [cancelled_at] IS NOT NULL AND [cancelled_by_user_id] IS NOT NULL AND [cancelled_at]>=[created_at]))

ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [CK_ShiftSwapRequest_Cancellation]

ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [CK_ShiftSwapRequest_Expiry] CHECK  (([expires_at] IS NULL OR [expires_at]>=[created_at]))

ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [CK_ShiftSwapRequest_Expiry]

ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [CK_ShiftSwapRequest_Status] CHECK  ((len(ltrim(rtrim([status])))>(0)))

ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [CK_ShiftSwapRequest_Status]

ALTER TABLE [dbo].[ShiftSwapRequest]  WITH CHECK ADD  CONSTRAINT [CK_ShiftSwapRequest_Type] CHECK  ((len(ltrim(rtrim([request_type])))>(0)))

ALTER TABLE [dbo].[ShiftSwapRequest] CHECK CONSTRAINT [CK_ShiftSwapRequest_Type]

ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicy_Domain] CHECK  (([problem_domain]=N'STANDALONE_TASK' OR [problem_domain]=N'OPERATIONAL_EVENT' OR [problem_domain]=N'INCIDENT'))

ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [CK_SLAPolicy_Domain]

ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicy_Priority] CHECK  (([priority_code]=N'CRITICAL' OR [priority_code]=N'HIGH' OR [priority_code]=N'MEDIUM' OR [priority_code]=N'LOW'))

ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [CK_SLAPolicy_Priority]

ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicy_Scope] CHECK  (([problem_domain]=N'INCIDENT' AND [event_type_id] IS NULL AND [task_type_id] IS NULL OR [problem_domain]=N'OPERATIONAL_EVENT' AND [event_type_id] IS NOT NULL AND [incident_type_id] IS NULL AND [task_type_id] IS NULL OR [problem_domain]=N'STANDALONE_TASK' AND [task_type_id] IS NOT NULL AND [event_type_id] IS NULL AND [incident_type_id] IS NULL))

ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [CK_SLAPolicy_Scope]

ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicy_Targets] CHECK  (([response_target_sec]>(0) AND [resolution_target_sec]>(0) AND [offer_timeout_sec]>(0)))

ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [CK_SLAPolicy_Targets]

ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicy_Version] CHECK  (([version]>(0)))

ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [CK_SLAPolicy_Version]

ALTER TABLE [dbo].[SLAPolicy]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicy_WarningPercent] CHECK  (([warning_percent]>(0) AND [warning_percent]<(100)))

ALTER TABLE [dbo].[SLAPolicy] CHECK CONSTRAINT [CK_SLAPolicy_WarningPercent]

ALTER TABLE [dbo].[SLAPolicyAction]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicyAction_ActionType] CHECK  ((len(ltrim(rtrim([action_type])))>(0)))

ALTER TABLE [dbo].[SLAPolicyAction] CHECK CONSTRAINT [CK_SLAPolicyAction_ActionType]

ALTER TABLE [dbo].[SLAPolicyAction]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicyAction_ConditionJson] CHECK  (([condition_json] IS NULL OR isjson([condition_json])=(1)))

ALTER TABLE [dbo].[SLAPolicyAction] CHECK CONSTRAINT [CK_SLAPolicyAction_ConditionJson]

ALTER TABLE [dbo].[SLAPolicyAction]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicyAction_ExecutionMode] CHECK  ((len(ltrim(rtrim([execution_mode])))>(0)))

ALTER TABLE [dbo].[SLAPolicyAction] CHECK CONSTRAINT [CK_SLAPolicyAction_ExecutionMode]

ALTER TABLE [dbo].[SLAPolicyAction]  WITH CHECK ADD  CONSTRAINT [CK_SLAPolicyAction_ParametersJson] CHECK  (([action_parameters_json] IS NULL OR isjson([action_parameters_json])=(1)))

ALTER TABLE [dbo].[SLAPolicyAction] CHECK CONSTRAINT [CK_SLAPolicyAction_ParametersJson]

ALTER TABLE [dbo].[StaffReport]  WITH CHECK ADD  CONSTRAINT [CK_StaffReport_ExtractedJson] CHECK  (([ai_extracted_json] IS NULL OR isjson([ai_extracted_json])=(1)))

ALTER TABLE [dbo].[StaffReport] CHECK CONSTRAINT [CK_StaffReport_ExtractedJson]

ALTER TABLE [dbo].[StaffReport]  WITH CHECK ADD  CONSTRAINT [CK_StaffReport_OriginalJson] CHECK  (([original_input_json] IS NULL OR isjson([original_input_json])=(1)))

ALTER TABLE [dbo].[StaffReport] CHECK CONSTRAINT [CK_StaffReport_OriginalJson]

ALTER TABLE [dbo].[StaffReport]  WITH CHECK ADD  CONSTRAINT [CK_StaffReport_ReportCategory] CHECK  (([report_category] IS NULL OR ([report_category]=N'POTENTIAL_INCIDENT' OR [report_category]=N'ROUTINE_REQUEST')))

ALTER TABLE [dbo].[StaffReport] CHECK CONSTRAINT [CK_StaffReport_ReportCategory]

ALTER TABLE [dbo].[StaffReportMedia]  WITH CHECK ADD  CONSTRAINT [CK_StaffReportMedia_ContentType] CHECK  ((len(ltrim(rtrim([content_type])))>(0)))

ALTER TABLE [dbo].[StaffReportMedia] CHECK CONSTRAINT [CK_StaffReportMedia_ContentType]

ALTER TABLE [dbo].[StaffReportMedia]  WITH CHECK ADD  CONSTRAINT [CK_StaffReportMedia_Size] CHECK  (([size_bytes]>=(0)))

ALTER TABLE [dbo].[StaffReportMedia] CHECK CONSTRAINT [CK_StaffReportMedia_Size]

ALTER TABLE [dbo].[StaffReportMedia]  WITH CHECK ADD  CONSTRAINT [CK_StaffReportMedia_StorageKey] CHECK  ((len(ltrim(rtrim([storage_key])))>(0)))

ALTER TABLE [dbo].[StaffReportMedia] CHECK CONSTRAINT [CK_StaffReportMedia_StorageKey]

ALTER TABLE [dbo].[StaffReportMedia]  WITH CHECK ADD  CONSTRAINT [CK_StaffReportMedia_Type] CHECK  ((len(ltrim(rtrim([media_type])))>(0)))

ALTER TABLE [dbo].[StaffReportMedia] CHECK CONSTRAINT [CK_StaffReportMedia_Type]

ALTER TABLE [dbo].[StaffSpecialty]  WITH CHECK ADD  CONSTRAINT [CK_StaffSpecialty_Code] CHECK  ((len(ltrim(rtrim([code])))>(0)))

ALTER TABLE [dbo].[StaffSpecialty] CHECK CONSTRAINT [CK_StaffSpecialty_Code]

ALTER TABLE [dbo].[StaffSpecialty]  WITH CHECK ADD  CONSTRAINT [CK_StaffSpecialty_Name] CHECK  ((len(ltrim(rtrim([name])))>(0)))

ALTER TABLE [dbo].[StaffSpecialty] CHECK CONSTRAINT [CK_StaffSpecialty_Name]

ALTER TABLE [dbo].[StaffUnavailability]  WITH CHECK ADD  CONSTRAINT [CK_StaffUnavailability_Times] CHECK  (([end_at]>[start_at]))

ALTER TABLE [dbo].[StaffUnavailability] CHECK CONSTRAINT [CK_StaffUnavailability_Times]

ALTER TABLE [dbo].[StaffZoneAssignment]  WITH CHECK ADD  CONSTRAINT [CK_StaffZoneAssignment_Times] CHECK  (([unassigned_at] IS NULL OR [unassigned_at]>=[assigned_at]))

ALTER TABLE [dbo].[StaffZoneAssignment] CHECK CONSTRAINT [CK_StaffZoneAssignment_Times]

ALTER TABLE [dbo].[Supermarket]  WITH CHECK ADD  CONSTRAINT [CK_Supermarket_Status] CHECK  (([status]='INACTIVE' OR [status]='ACTIVE'))

ALTER TABLE [dbo].[Supermarket] CHECK CONSTRAINT [CK_Supermarket_Status]

ALTER TABLE [dbo].[SystemSetting]  WITH CHECK ADD  CONSTRAINT [CK_SystemSetting_Key] CHECK  ((len(ltrim(rtrim([setting_key])))>(0)))

ALTER TABLE [dbo].[SystemSetting] CHECK CONSTRAINT [CK_SystemSetting_Key]

ALTER TABLE [dbo].[SystemSetting]  WITH CHECK ADD  CONSTRAINT [CK_SystemSetting_ValueType] CHECK  ((len(ltrim(rtrim([value_type])))>(0)))

ALTER TABLE [dbo].[SystemSetting] CHECK CONSTRAINT [CK_SystemSetting_ValueType]

ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [CK_Task_Deadlines] CHECK  (([response_deadline_at] IS NULL OR [resolution_deadline_at] IS NULL OR [response_deadline_at]<=[resolution_deadline_at]))

ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [CK_Task_Deadlines]

ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [CK_Task_ExclusiveOrigin] CHECK  (([origin_type]=N'OPERATIONAL_EVENT' AND [event_id] IS NOT NULL AND [incident_id] IS NULL AND [staff_report_id] IS NULL OR [origin_type]=N'INCIDENT' AND [incident_id] IS NOT NULL AND [event_id] IS NULL AND [staff_report_id] IS NULL OR [origin_type]=N'STAFF_REPORT' AND [staff_report_id] IS NOT NULL AND [event_id] IS NULL AND [incident_id] IS NULL OR [origin_type]=N'MANUAL' AND [event_id] IS NULL AND [incident_id] IS NULL AND [staff_report_id] IS NULL))

ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [CK_Task_ExclusiveOrigin]

ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [CK_Task_PlannedStart] CHECK  (([planned_start_at] IS NULL OR [accepted_at] IS NOT NULL AND [planned_start_at]>=[accepted_at]))

ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [CK_Task_PlannedStart]

ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [CK_Task_RejectionCount] CHECK  (([rejection_count]>=(0)))

ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [CK_Task_RejectionCount]

ALTER TABLE [dbo].[Task]  WITH CHECK ADD  CONSTRAINT [CK_Task_SlaSnapshotJson] CHECK  (([sla_snapshot_json] IS NULL OR isjson([sla_snapshot_json])=(1)))

ALTER TABLE [dbo].[Task] CHECK CONSTRAINT [CK_Task_SlaSnapshotJson]

ALTER TABLE [dbo].[TaskAssignmentHistory]  WITH CHECK ADD  CONSTRAINT [CK_TaskAssignmentHistory_Times] CHECK  ((([responded_at] IS NULL OR [responded_at]>=[assigned_at]) AND ([ended_at] IS NULL OR [ended_at]>=[assigned_at])))

ALTER TABLE [dbo].[TaskAssignmentHistory] CHECK CONSTRAINT [CK_TaskAssignmentHistory_Times]

ALTER TABLE [dbo].[TaskOffer]  WITH CHECK ADD  CONSTRAINT [CK_TaskOffer_Expiry] CHECK  (([expires_at]>[offered_at]))

ALTER TABLE [dbo].[TaskOffer] CHECK CONSTRAINT [CK_TaskOffer_Expiry]

ALTER TABLE [dbo].[TaskOffer]  WITH CHECK ADD  CONSTRAINT [CK_TaskOffer_ResponseTime] CHECK  (([responded_at] IS NULL OR [responded_at]>=[offered_at]))

ALTER TABLE [dbo].[TaskOffer] CHECK CONSTRAINT [CK_TaskOffer_ResponseTime]

ALTER TABLE [dbo].[TaskOffer]  WITH CHECK ADD  CONSTRAINT [CK_TaskOffer_Scope] CHECK  ((len(ltrim(rtrim([dispatch_scope])))>(0)))

ALTER TABLE [dbo].[TaskOffer] CHECK CONSTRAINT [CK_TaskOffer_Scope]

ALTER TABLE [dbo].[TaskOffer]  WITH CHECK ADD  CONSTRAINT [CK_TaskOffer_Status] CHECK  (([status]=N'CANCELLED' OR [status]=N'EXPIRED' OR [status]=N'DECLINED' OR [status]=N'ACCEPTED' OR [status]=N'PENDING'))

ALTER TABLE [dbo].[TaskOffer] CHECK CONSTRAINT [CK_TaskOffer_Status]

ALTER TABLE [dbo].[TaskOffer]  WITH CHECK ADD  CONSTRAINT [CK_TaskOffer_Wave] CHECK  (([wave_number]>(0)))

ALTER TABLE [dbo].[TaskOffer] CHECK CONSTRAINT [CK_TaskOffer_Wave]

ALTER TABLE [dbo].[TaskType]  WITH CHECK ADD  CONSTRAINT [CK_TaskType_Code] CHECK  ((len(ltrim(rtrim([code])))>(0)))

ALTER TABLE [dbo].[TaskType] CHECK CONSTRAINT [CK_TaskType_Code]

ALTER TABLE [dbo].[TaskType]  WITH CHECK ADD  CONSTRAINT [CK_TaskType_Name] CHECK  ((len(ltrim(rtrim([name])))>(0)))

ALTER TABLE [dbo].[TaskType] CHECK CONSTRAINT [CK_TaskType_Name]

ALTER TABLE [dbo].[TaskType]  WITH CHECK ADD  CONSTRAINT [CK_TaskType_SourceCategory] CHECK  ((len(ltrim(rtrim([source_category])))>(0)))

ALTER TABLE [dbo].[TaskType] CHECK CONSTRAINT [CK_TaskType_SourceCategory]

ALTER TABLE [dbo].[UserAccount]  WITH CHECK ADD  CONSTRAINT [CK_UserAccount_Status] CHECK (status IN ('ACTIVE','DISABLED','PENDING_ACTIVATION'))

ALTER TABLE [dbo].[UserAccount] CHECK CONSTRAINT [CK_UserAccount_Status]

ALTER TABLE dbo.UserAccount WITH CHECK ADD CONSTRAINT CK_UserAccount_TemporaryPassword CHECK (
    (temporary_password_issued_at IS NULL AND temporary_password_expires_at IS NULL AND status <> 'PENDING_ACTIVATION')
    OR (temporary_password_issued_at IS NOT NULL AND temporary_password_expires_at IS NOT NULL
        AND temporary_password_expires_at > temporary_password_issued_at AND status IN ('PENDING_ACTIVATION','DISABLED')))

ALTER TABLE dbo.UserAccount WITH CHECK ADD CONSTRAINT CK_UserAccount_InvitationEmail
    CHECK(invitation_email_status IS NULL OR invitation_email_status IN ('PENDING','SENT','UNCONFIRMED'))

ALTER TABLE [dbo].[UserDevice]  WITH CHECK ADD  CONSTRAINT [CK_UserDevice_Platform] CHECK  ((len(ltrim(rtrim([platform])))>(0)))

ALTER TABLE [dbo].[UserDevice] CHECK CONSTRAINT [CK_UserDevice_Platform]

ALTER TABLE [dbo].[UserDevice]  WITH CHECK ADD  CONSTRAINT [CK_UserDevice_RevokedAt] CHECK  (([revoked_at] IS NULL OR [revoked_at]>=[created_at]))

ALTER TABLE [dbo].[UserDevice] CHECK CONSTRAINT [CK_UserDevice_RevokedAt]

ALTER TABLE [dbo].[UserDevice]  WITH CHECK ADD  CONSTRAINT [CK_UserDevice_SeenAt] CHECK  (([last_seen_at] IS NULL OR [last_seen_at]>=[created_at]))

ALTER TABLE [dbo].[UserDevice] CHECK CONSTRAINT [CK_UserDevice_SeenAt]

ALTER TABLE [dbo].[Zone]  WITH CHECK ADD  CONSTRAINT [CK_Zone_MapPolygon_JSON] CHECK  ((isjson([map_polygon])=(1)))

ALTER TABLE [dbo].[Zone] CHECK CONSTRAINT [CK_Zone_MapPolygon_JSON]

ALTER TABLE [dbo].[Zone]  WITH CHECK ADD  CONSTRAINT [CK_Zone_MinStaff] CHECK  (([min_staff]>=(0)))

ALTER TABLE [dbo].[Zone] CHECK CONSTRAINT [CK_Zone_MinStaff]

ALTER TABLE [dbo].[Zone]  WITH CHECK ADD  CONSTRAINT [CK_Zone_Status] CHECK  (([status]='INACTIVE' OR [status]='ACTIVE'))

ALTER TABLE [dbo].[Zone] CHECK CONSTRAINT [CK_Zone_Status]

ALTER TABLE [dbo].[ZoneAdjacency]  WITH CHECK ADD  CONSTRAINT [CK_ZoneAdjacency_DifferentZones] CHECK  (([zone_id]<>[adjacent_zone_id]))

ALTER TABLE [dbo].[ZoneAdjacency] CHECK CONSTRAINT [CK_ZoneAdjacency_DifferentZones]














-- Shared AI detection evidence; no detector selector or enabled hazard rules.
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

ALTER TABLE [dbo].[IncidentDetection] WITH CHECK ADD CONSTRAINT [FK_IncidentDetection_Camera] FOREIGN KEY ([camera_id]) REFERENCES [dbo].[Camera] ([camera_id]);

ALTER TABLE [dbo].[IncidentDetection] WITH CHECK ADD CONSTRAINT [FK_IncidentDetection_Incident] FOREIGN KEY ([incident_id]) REFERENCES [dbo].[Incident] ([incident_id]);

ALTER TABLE [dbo].[IncidentDetection] WITH CHECK ADD CONSTRAINT [FK_IncidentDetection_Zone] FOREIGN KEY ([zone_id]) REFERENCES [dbo].[Zone] ([zone_id]);

ALTER TABLE [dbo].[IncidentDetection] WITH CHECK ADD CONSTRAINT [CK_IncidentDetection_Confidence] CHECK ([confidence]>=(0) AND [confidence]<=(1));

ALTER TABLE [dbo].[IncidentDetection] WITH CHECK ADD CONSTRAINT [CK_IncidentDetection_Metadata] CHECK ([metadata_json] IS NULL OR isjson([metadata_json])=(1));

ALTER TABLE [dbo].[IncidentDetection] WITH CHECK ADD CONSTRAINT [CK_IncidentDetection_Method] CHECK ([detection_method] IN (N'POSE', N'BOX', N'OBSTRUCTION', N'SPILL'));

ALTER TABLE [dbo].[IncidentDetection] WITH CHECK ADD CONSTRAINT [CK_IncidentDetection_Times] CHECK ([last_observed_at]>=[detected_at] AND ([ended_at] IS NULL OR [ended_at]>=[detected_at]));

ALTER TABLE [dbo].[IncidentDetection] WITH CHECK ADD CONSTRAINT [CK_IncidentDetection_Track] CHECK ([track_id] IS NULL OR [track_id]>(0));

CREATE NONCLUSTERED INDEX [IX_IncidentDetection_Camera_Zone_Open] ON [dbo].[IncidentDetection] ([camera_id], [zone_id]) WHERE ([ended_at] IS NULL);

CREATE UNIQUE NONCLUSTERED INDEX [UX_IncidentDetection_Episode] ON [dbo].[IncidentDetection] ([ai_session_id], [episode_id]);

    -- Bootstrap reference data only.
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
    -- Keep the specialty identity and code so existing TaskType links remain valid.
    UPDATE dbo.[StaffSpecialty] SET [name] = N'Janitor' WHERE [code] = 'SPC-03';
    INSERT dbo.[TaskType] ([task_type_id], [code], [name], [description], [required_specialty_id], [source_category])
    SELECT [task_type_id], [code], [name], [description], [required_specialty_id], [source_category]
    FROM OPENJSON(CONVERT(nvarchar(max), N'') + N'[{"task_type_id":"69C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-01","name":"Open Additional Checkout","description":"Open and operate an additional checkout to reduce a long queue.","required_specialty_id":"38C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Long Queue"},{"task_type_id":"70C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-02","name":"Support Checkout Service","description":"Assist checkout service to reduce excessive customer waiting time.","required_specialty_id":"38C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Excessive Waiting Time"},{"task_type_id":"85C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-05","name":"Reinforce Checkout Capacity","description":"Reinforce active checkout capacity when service capacity is insufficient.","required_specialty_id":"38C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Checkout Capacity Issue"},{"task_type_id":"77C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-03","name":"Redirect Customer Flow","description":"Redirect customers to reduce congestion and maintain safe movement.","required_specialty_id":"3FC1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Overcrowding \/ Congestion"},{"task_type_id":"A8C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-10","name":"Remove Pathway Obstruction","description":"Remove or safely control an obstruction affecting a customer or staff pathway.","required_specialty_id":"3FC1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Pathway Obstruction"},{"task_type_id":"8CC1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-06","name":"Clean Liquid Spill","description":"Contain and clean a confirmed liquid spill using approved safety procedures.","required_specialty_id":"46C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Spills"},{"task_type_id":"AFC1423E-F36B-1410-8' +
        N'EA3-00A58C1F9867","code":"TT-11","name":"Clean Affected Area","description":"Clean and restore an area reported for a cleanliness problem.","required_specialty_id":"46C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Cleanliness Problems"},{"task_type_id":"7EC1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-04","name":"Manage Congested Access","description":"Secure and manage access around a congested area.","required_specialty_id":"4DC1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Overcrowding \/ Congestion"},{"task_type_id":"B6C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-12","name":"Isolate Hazardous Area","description":"Isolate access to a confirmed hazardous area before corrective work proceeds.","required_specialty_id":"4DC1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Safety Hazards"},{"task_type_id":"D2C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-16","name":"Respond to Fallen Person","description":"Secure the scene, assess immediate safety and notify the Operator; request qualified emergency assistance when indicated.","required_specialty_id":null,"source_category":"Safety Hazards"},{"task_type_id":"93C1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-07","name":"Repair Electrical Equipment","description":"Inspect and repair an electrical equipment fault within qualified responsibility.","required_specialty_id":"54C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Equipment Faults"},{"task_type_id":"BDC1423E-F36B-1410-8EA3-00A58C1F9867","code":"TT-13","name":"Resolve Electrical Hazard","description":"Correct a confirmed electrical hazard after the area is safely isolated.","required_specialty_id":"54C1423E-F36B-1410-8EA3-00A58C1F9867","source_category":"Safety Hazards"},{"task_type_id":"9AC1423E-F36B-1410-8EA3' +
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
    FROM OPENJSON(CONVERT(nvarchar(max), N'') + N'[{"incident_type_id":"F9C7423E-F36B-1410-8EA1-00A58C1F9867","code":"SPILL_BROKEN_EQUIPMENT","name":"Spill / Broken Equipment","description":null,"requires_before_photo":true,"status":"ACTIVE"},{"incident_type_id":"FFC7423E-F36B-1410-8EA1-00A58C1F9867","code":"EQUIPMENT_MALFUNCTION","name":"Equipment Malfunction","description":null,"requires_before_photo":false,"status":"ACTIVE"},{"incident_type_id":"05C8423E-F36B-1410-8EA1-00A58C1F9867","code":"PATHWAY_OBSTRUCTION","name":"Pathway Obstruction","description":null,"requires_before_photo":true,"status":"ACTIVE"},{"incident_type_id":"0BC8423E-F36B-1410-8EA1-00A58C1F9867","code":"CLEANLINESS_ISSUE","name":"Cleanliness Issue","description":null,"requires_before_photo":true,"status":"ACTIVE"},{"incident_type_id":"11C8423E-F36B-1410-8EA1-00A58C1F9867","code":"SAFETY_HAZARD","name":"Safety Hazard","description":null,"requires_before_photo":true,"status":"ACTIVE"},{"incident_type_id":"17C8423E-F36B-1410-8EA1-00A58C1F9867","code":"OTHER_OPERATIONAL_ISSUE","name":"Other Operational Issue","description":null,"requires_before_photo":false,"status":"ACTIVE"}]') WITH ([incident_type_id] uniqueidentifier '$.incident_type_id', [code] nvarchar(max) '$.code', [name] nvarchar(max) '$.name', [description] nvarchar(max) '$.description', [requires_before_photo] bit '$.requires_before_photo', [status] nvarchar(max) '$.status');
    IF (SELECT COUNT(*) FROM dbo.[IncidentType]) <> 6 THROW 51234, 'Seed count mismatch for IncidentType.', 1;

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
        ('SAFETY_HAZARD', 'TT-12'),
        ('SAFETY_HAZARD', 'TT-13'),
        ('SAFETY_HAZARD', 'TT-14'),
        ('SAFETY_HAZARD', 'TT-15'),
        ('SAFETY_HAZARD', 'TT-16'),
        ('FALLEN_PERSON', 'TT-16')
    ) m(parent_code, task_code)
    JOIN dbo.IncidentType p ON p.code = m.parent_code
    JOIN dbo.TaskType t ON t.code = m.task_code;
    IF (SELECT COUNT(*) FROM dbo.IncidentTypeTaskType) <> 11 + (SELECT COUNT(*) FROM dbo.IncidentType WHERE code = 'FALLEN_PERSON')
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
    FROM OPENJSON(CONVERT(nvarchar(max), N'') + N'[{"policy_id":"D9C1423E-F36B-1410-8EA3-00A58C1F9867","problem_domain":"INCIDENT","event_type_id":null,"incident_type_id":"0BC8423E-F36B-1410-8EA1-00A58C1F9867","task_type_id":null,"priority_code":"LOW","response_target_sec":600,"resolution_target_sec":7200,"offer_timeout_sec":90,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"E0C1423E-F36B-1410-8EA3-00A58C1F9867","problem_domain":"INCIDENT","event_type_id":null,"incident_type_id":"FFC7423E-F36B-1410-8EA1-00A58C1F9867","task_type_id":null,"priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"E7C1423E-F36B-1410-8EA3-00A58C1F9867","problem_domain":"INCIDENT","event_type_id":null,"incident_type_id":"05C8423E-F36B-1410-8EA1-00A58C1F9867","task_type_id":null,"priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"EEC1423E-F36B-1410-8EA3-00A58C1F9867","problem_domain":"INCIDENT","event_type_id":null,"incident_type_id":"11C8423E-F36B-1410-8EA1-00A58C1F9867","task_type_id":null,"priority_code":"CRITICAL","response_target_sec":60,"resolution_target_sec":900,"offer_timeout_sec":20,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"F5C1423E-F36B-1410-8EA3-00A58C1F9867","problem_domain":"INCIDENT","event_type_id":null,"incident_type_id":"F9C7423E-F36B-1410-8EA1-00A58C1F9867","task_type_id":null,"priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"C3BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_' +
        N'type_id":"69C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"C5BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"70C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"MEDIUM","response_target_sec":300,"resolution_target_sec":3600,"offer_timeout_sec":60,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"C7BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"77C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"CRITICAL","response_target_sec":60,"resolution_target_sec":900,"offer_timeout_sec":20,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"C9BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"7EC1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"CRITICAL","response_target_sec":60,"resolution_target_sec":900,"offer_timeout_sec":20,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"CBBD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"85C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"MEDIUM","response_target_sec":300,"resolution_target_sec":3600,"offer_timeout_sec":60,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"CDBD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"8CC1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,' +
        N'"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"CFBD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"93C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"D1BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"9AC1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"D3BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"A1C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"D5BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"A8C1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"D7BD433E-F36B-1410-8EA4-00A58C1F9867","problem_domain":"STANDALONE_TASK","event_type_id":null,"incident_type_id":null,"task_type_id":"AFC1423E-F36B-1410-8EA3-00A58C1F9867","priority_code":"LOW","response_target_sec":600,"resolution_target_sec":7200,"offer_timeout_sec":90,"warning_percent":80,"is_enabled":true,"version":1},{"' +
        N'policy_id":"70C269E5-B18C-495A-82AA-2D58969CA699","problem_domain":"OPERATIONAL_EVENT","event_type_id":"A976BFD1-125B-4EEC-96FF-0B1A94B15F9F","incident_type_id":null,"task_type_id":null,"priority_code":"MEDIUM","response_target_sec":300,"resolution_target_sec":3600,"offer_timeout_sec":60,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"AB08E9B4-9B1B-45D5-B0E6-76C43949CFBE","problem_domain":"OPERATIONAL_EVENT","event_type_id":"5408F066-5F5C-47EB-A175-136E889F5DDF","incident_type_id":null,"task_type_id":null,"priority_code":"CRITICAL","response_target_sec":60,"resolution_target_sec":900,"offer_timeout_sec":20,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"F33DBAAA-A8C5-48BA-93E3-9BEC922C473E","problem_domain":"OPERATIONAL_EVENT","event_type_id":"DDE08EA2-42FC-4B62-9A94-53389FC4367E","incident_type_id":null,"task_type_id":null,"priority_code":"HIGH","response_target_sec":180,"resolution_target_sec":1800,"offer_timeout_sec":45,"warning_percent":80,"is_enabled":true,"version":1},{"policy_id":"433C8283-1D6A-4CBB-BD9D-ED09DA11B52D","problem_domain":"OPERATIONAL_EVENT","event_type_id":"105F035D-703E-4B15-AB8A-5B6CAD7F0FEA","incident_type_id":null,"task_type_id":null,"priority_code":"MEDIUM","response_target_sec":300,"resolution_target_sec":3600,"offer_timeout_sec":60,"warning_percent":80,"is_enabled":true,"version":1}]')
    WITH ([policy_id] uniqueidentifier '$.policy_id', [problem_domain] nvarchar(max) '$.problem_domain', [event_type_id] uniqueidentifier '$.event_type_id', [incident_type_id] uniqueidentifier '$.incident_type_id', [task_type_id] uniqueidentifier '$.task_type_id', [priority_code] nvarchar(max) '$.priority_code', [response_target_sec] int '$.response_target_sec', [resolution_target_sec] int '$.resolution_target_sec', [offer_timeout_sec] int '$.offer_timeout_sec', [warning_percent] int '$.warning_percent', [is_enabled] bit '$.is_enabled', [version] int '$.version')
    WHERE [policy_id] <> 'F33DBAAA-A8C5-48BA-93E3-9BEC922C473E'; -- This policy is not part of the reference seed.
    IF (SELECT COUNT(*) FROM dbo.[SLAPolicy]) <> 19 THROW 51234, 'Seed count mismatch for SLAPolicy.', 1;
    INSERT dbo.[SLAPolicyAction] ([action_id], [policy_id], [target_role_id], [task_type_id], [action_type], [execution_mode], [condition_json], [action_parameters_json], [is_enabled])
    SELECT [action_id], [policy_id], [target_role_id], [task_type_id], [action_type], [execution_mode], [condition_json], [action_parameters_json], [is_enabled]
    FROM OPENJSON(CONVERT(nvarchar(max), N'') + N'[{"action_id":"05D6750E-782B-42F4-BABE-764C11C7B80F","policy_id":"70C269E5-B18C-495A-82AA-2D58969CA699","target_role_id":"ACF5423E-F36B-1410-8EA0-00A58C1F9867","action_type":"NOTIFY_OPERATOR","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"WARNING\"}","action_parameters_json":"{}","is_enabled":true},{"action_id":"9C2DB118-721B-46CB-9984-83E9C9F130B0","policy_id":"70C269E5-B18C-495A-82AA-2D58969CA699","target_role_id":null,"action_type":"CREATE_OPERATIONAL_TASK","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"CRITICAL\"}","task_type_id":"85C1423E-F36B-1410-8EA3-00A58C1F9867","action_parameters_json":"{}","is_enabled":true},{"action_id":"BA1FA062-3836-421D-B13B-B34F099D6A26","policy_id":"AB08E9B4-9B1B-45D5-B0E6-76C43949CFBE","target_role_id":null,"action_type":"CREATE_OPERATIONAL_TASK","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"CRITICAL\"}","task_type_id":"77C1423E-F36B-1410-8EA3-00A58C1F9867","action_parameters_json":"{}","is_enabled":true},{"action_id":"9B0B8914-77A8-47B4-A1BF-B3896C0545EC","policy_id":"AB08E9B4-9B1B-45D5-B0E6-76C43949CFBE","target_role_id":"ACF5423E-F36B-1410-8EA0-00A58C1F9867","action_type":"NOTIFY_OPERATOR","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"WARNING\"}","action_parameters_json":"{}","is_enabled":true},{"action_id":"92139AEA-0620-4241-97F9-BDC668A79EF6","policy_id":"F33DBAAA-A8C5-48BA-93E3-9BEC922C473E","target_role_id":null,"action_type":"CREATE_OPERATIONAL_TASK","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"CRITICAL\"}","task_type_id":"77C1423E-F36B-1410-8EA3-00A58C1F9867","action_parameters_json":"{}","is_enabled":true},{"action_id":"A448C7F2-6C9F-4FEE-B80D-C893EFB200AE","policy_id":"F33DBAAA-A8C5-48BA-93E3-9BEC922C473E","target_role_id":"ACF5423E-F36B-1410-8EA0-00A58C1F9867","action_type":"NOTIFY_OPERATOR","execution_mode' +
        N'":"AUTOMATIC","condition_json":"{\"alert_level\":\"WARNING\"}","action_parameters_json":"{}","is_enabled":true},{"action_id":"990ECD77-37CD-4608-A727-A51E0E66C0EE","policy_id":"433C8283-1D6A-4CBB-BD9D-ED09DA11B52D","target_role_id":"ACF5423E-F36B-1410-8EA0-00A58C1F9867","action_type":"NOTIFY_OPERATOR","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"WARNING\"}","action_parameters_json":"{}","is_enabled":true},{"action_id":"599B1329-45B1-479F-B704-C9FDAC6D926D","policy_id":"433C8283-1D6A-4CBB-BD9D-ED09DA11B52D","target_role_id":null,"action_type":"CREATE_OPERATIONAL_TASK","execution_mode":"AUTOMATIC","condition_json":"{\"alert_level\":\"CRITICAL\"}","task_type_id":"70C1423E-F36B-1410-8EA3-00A58C1F9867","action_parameters_json":"{}","is_enabled":true}]')
    WITH ([action_id] uniqueidentifier '$.action_id', [policy_id] uniqueidentifier '$.policy_id', [target_role_id] uniqueidentifier '$.target_role_id', [task_type_id] uniqueidentifier '$.task_type_id', [action_type] nvarchar(max) '$.action_type', [execution_mode] nvarchar(max) '$.execution_mode', [condition_json] nvarchar(max) '$.condition_json', [action_parameters_json] nvarchar(max) '$.action_parameters_json', [is_enabled] bit '$.is_enabled')
    WHERE [policy_id] <> 'F33DBAAA-A8C5-48BA-93E3-9BEC922C473E'; -- Exclude actions for the omitted policy.
    IF (SELECT COUNT(*) FROM dbo.[SLAPolicyAction]) <> 6 THROW 51234, 'Seed count mismatch for SLAPolicyAction.', 1;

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

-- V29/V32: five-minute UTC intervals, live camera and recorded video kept apart.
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


    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT DB_NAME() AS initialized_database;
