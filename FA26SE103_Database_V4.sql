/* ============================================================================
   FA26SE103 Database V4 - ERD v5 additive upgrade (Microsoft SQL Server)

   Adds the ERD v5 delta that is not already covered by Database V2/V3:
   - ResponsePolicy Incident qualification fields
   - UserDevice
   - ShiftSwapRequest
   - StaffReportMedia

   Before running:
   1. Database V2 and Database V3 must already be applied.
   2. Stop backend/AI writers.
   3. Keep a current database backup available.
   4. Run this entire file in SSMS against FA26SE103_Dev.

   This migration is additive. Existing rows are not deleted or rewritten.
   ============================================================================ */

USE [FA26SE103_Dev];
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'dbo.Task', N'U') IS NULL
   OR COL_LENGTH(N'dbo.Task', N'planned_start_at') IS NULL
    THROW 51201, 'Apply FA26SE103 Database V2 and V3 before V4.', 1;

IF OBJECT_ID(N'dbo.ResponsePolicy', N'U') IS NULL
   OR OBJECT_ID(N'dbo.IncidentType', N'U') IS NULL
   OR OBJECT_ID(N'dbo.UserAccount', N'U') IS NULL
   OR OBJECT_ID(N'dbo.ShiftAssignment', N'U') IS NULL
   OR OBJECT_ID(N'dbo.StaffReport', N'U') IS NULL
    THROW 51202, 'Database V4 prerequisites are missing.', 1;

IF OBJECT_ID(N'dbo.UserDevice', N'U') IS NOT NULL
   OR OBJECT_ID(N'dbo.ShiftSwapRequest', N'U') IS NOT NULL
   OR OBJECT_ID(N'dbo.StaffReportMedia', N'U') IS NOT NULL
   OR COL_LENGTH(N'dbo.ResponsePolicy', N'incident_type_id') IS NOT NULL
   OR COL_LENGTH(N'dbo.ResponsePolicy', N'incident_severity') IS NOT NULL
    THROW 51203, 'Database V4 already appears to be applied or partially applied.', 1;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    /* ------------------------------------------------------------------
       Response policy Incident qualification
       ------------------------------------------------------------------ */

    ALTER TABLE dbo.ResponsePolicy ADD
        incident_type_id uniqueidentifier NULL,
        incident_severity nvarchar(40) NULL;

    /* Compile these constraints after SQL Server refreshes the new-column metadata. */
    EXEC sys.sp_executesql N'
        ALTER TABLE dbo.ResponsePolicy WITH CHECK
            ADD CONSTRAINT FK_ResponsePolicy_IncidentType
            FOREIGN KEY (incident_type_id) REFERENCES dbo.IncidentType(incident_type_id);';

    EXEC sys.sp_executesql N'
        ALTER TABLE dbo.ResponsePolicy
            ADD CONSTRAINT CK_ResponsePolicy_IncidentSeverity
            CHECK (incident_severity IS NULL OR LEN(LTRIM(RTRIM(incident_severity))) > 0);';

    /* ------------------------------------------------------------------
       User push-notification devices
       ------------------------------------------------------------------ */

    CREATE TABLE dbo.UserDevice
    (
        device_id uniqueidentifier NOT NULL CONSTRAINT PK_UserDevice PRIMARY KEY
            CONSTRAINT DF_UserDevice_Id DEFAULT NEWSEQUENTIALID(),
        user_id uniqueidentifier NOT NULL,
        fcm_token nvarchar(512) NOT NULL,
        platform nvarchar(40) NOT NULL,
        app_version nvarchar(100) NULL,
        created_at datetime2(3) NOT NULL CONSTRAINT DF_UserDevice_CreatedAt DEFAULT SYSUTCDATETIME(),
        last_seen_at datetime2(3) NULL,
        revoked_at datetime2(3) NULL,
        CONSTRAINT FK_UserDevice_User FOREIGN KEY (user_id) REFERENCES dbo.UserAccount(user_id),
        CONSTRAINT UQ_UserDevice_FcmToken UNIQUE (fcm_token),
        CONSTRAINT CK_UserDevice_Platform CHECK (LEN(LTRIM(RTRIM(platform))) > 0),
        CONSTRAINT CK_UserDevice_SeenAt CHECK
            (last_seen_at IS NULL OR last_seen_at >= created_at),
        CONSTRAINT CK_UserDevice_RevokedAt CHECK
            (revoked_at IS NULL OR revoked_at >= created_at)
    );

    CREATE INDEX IX_UserDevice_User_RevokedAt
        ON dbo.UserDevice(user_id, revoked_at);

    /* ------------------------------------------------------------------
       Staff shift change/swap requests
       ------------------------------------------------------------------ */

    CREATE TABLE dbo.ShiftSwapRequest
    (
        swap_request_id uniqueidentifier NOT NULL CONSTRAINT PK_ShiftSwapRequest PRIMARY KEY
            CONSTRAINT DF_ShiftSwapRequest_Id DEFAULT NEWSEQUENTIALID(),
        request_type nvarchar(40) NOT NULL,
        requested_by_user_id uniqueidentifier NOT NULL,
        requester_shift_assignment_id uniqueidentifier NOT NULL,
        target_user_id uniqueidentifier NULL,
        target_shift_assignment_id uniqueidentifier NULL,
        reason_code nvarchar(100) NULL,
        note nvarchar(1000) NULL,
        status nvarchar(40) NOT NULL,
        target_responded_at datetime2(3) NULL,
        decided_by_user_id uniqueidentifier NULL,
        decided_at datetime2(3) NULL,
        decision_note nvarchar(1000) NULL,
        created_at datetime2(3) NOT NULL CONSTRAINT DF_ShiftSwapRequest_CreatedAt DEFAULT SYSUTCDATETIME(),
        updated_at datetime2(3) NOT NULL CONSTRAINT DF_ShiftSwapRequest_UpdatedAt DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_ShiftSwapRequest_Requester FOREIGN KEY (requested_by_user_id)
            REFERENCES dbo.UserAccount(user_id),
        CONSTRAINT FK_ShiftSwapRequest_RequesterAssignment FOREIGN KEY (requester_shift_assignment_id)
            REFERENCES dbo.ShiftAssignment(shift_assignment_id),
        CONSTRAINT FK_ShiftSwapRequest_TargetUser FOREIGN KEY (target_user_id)
            REFERENCES dbo.UserAccount(user_id),
        CONSTRAINT FK_ShiftSwapRequest_TargetAssignment FOREIGN KEY (target_shift_assignment_id)
            REFERENCES dbo.ShiftAssignment(shift_assignment_id),
        CONSTRAINT FK_ShiftSwapRequest_Decider FOREIGN KEY (decided_by_user_id)
            REFERENCES dbo.UserAccount(user_id),
        CONSTRAINT CK_ShiftSwapRequest_Type CHECK (LEN(LTRIM(RTRIM(request_type))) > 0),
        CONSTRAINT CK_ShiftSwapRequest_Status CHECK (LEN(LTRIM(RTRIM(status))) > 0)
    );

    CREATE INDEX IX_ShiftSwapRequest_Status_CreatedAt
        ON dbo.ShiftSwapRequest(status, created_at DESC);
    CREATE INDEX IX_ShiftSwapRequest_Requester_CreatedAt
        ON dbo.ShiftSwapRequest(requested_by_user_id, created_at DESC);
    CREATE INDEX IX_ShiftSwapRequest_Target_Status
        ON dbo.ShiftSwapRequest(target_user_id, status)
        WHERE target_user_id IS NOT NULL;

    /* ------------------------------------------------------------------
       Durable StaffReport media references
       ------------------------------------------------------------------ */

    CREATE TABLE dbo.StaffReportMedia
    (
        media_id uniqueidentifier NOT NULL CONSTRAINT PK_StaffReportMedia PRIMARY KEY
            CONSTRAINT DF_StaffReportMedia_Id DEFAULT NEWSEQUENTIALID(),
        report_id uniqueidentifier NOT NULL,
        uploaded_by_user_id uniqueidentifier NOT NULL,
        media_type nvarchar(50) NOT NULL,
        storage_key nvarchar(1000) NOT NULL,
        content_type nvarchar(200) NOT NULL,
        size_bytes bigint NOT NULL,
        uploaded_at datetime2(3) NOT NULL CONSTRAINT DF_StaffReportMedia_UploadedAt DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_StaffReportMedia_Report FOREIGN KEY (report_id)
            REFERENCES dbo.StaffReport(report_id),
        CONSTRAINT FK_StaffReportMedia_Uploader FOREIGN KEY (uploaded_by_user_id)
            REFERENCES dbo.UserAccount(user_id),
        CONSTRAINT CK_StaffReportMedia_Type CHECK (LEN(LTRIM(RTRIM(media_type))) > 0),
        CONSTRAINT CK_StaffReportMedia_StorageKey CHECK (LEN(LTRIM(RTRIM(storage_key))) > 0),
        CONSTRAINT CK_StaffReportMedia_ContentType CHECK (LEN(LTRIM(RTRIM(content_type))) > 0),
        CONSTRAINT CK_StaffReportMedia_Size CHECK (size_bytes >= 0)
    );

    CREATE INDEX IX_StaffReportMedia_Report_UploadedAt
        ON dbo.StaffReportMedia(report_id, uploaded_at DESC);

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

SELECT
    COL_LENGTH(N'dbo.ResponsePolicy', N'incident_type_id') AS response_policy_incident_type_column,
    COL_LENGTH(N'dbo.ResponsePolicy', N'incident_severity') AS response_policy_incident_severity_column,
    OBJECT_ID(N'dbo.UserDevice', N'U') AS user_device_object_id,
    OBJECT_ID(N'dbo.ShiftSwapRequest', N'U') AS shift_swap_request_object_id,
    OBJECT_ID(N'dbo.StaffReportMedia', N'U') AS staff_report_media_object_id,
    N'ERD v5 additive migration completed.' AS result;
GO
