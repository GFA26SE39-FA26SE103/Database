-- Run on the selected application DB only. Additive, safe to retry.
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET NOCOUNT ON;
IF DB_NAME() IN ('master','tempdb','msdb','model') OR OBJECT_ID('dbo.Recommendation','U') IS NULL
    THROW 51280, 'Select a configured supermarket database.', 1;
IF OBJECT_ID('dbo.StaffingRequirement','U') IS NOT NULL
BEGIN
    IF COL_LENGTH('dbo.StaffingRequirement','required_staff') IS NULL
       OR (SELECT COUNT(*) FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.StaffingRequirement')
           AND name IN ('UX_StaffingRequirement_Slot','UX_StaffingRequirement_Source') AND is_unique=1 AND is_disabled=0) <> 2
       OR (SELECT COUNT(*) FROM sys.foreign_keys WHERE parent_object_id=OBJECT_ID('dbo.StaffingRequirement') AND is_disabled=0) <> 5
        THROW 51281, 'Check existing StaffingRequirement schema.', 1;
    RETURN;
END;
BEGIN TRANSACTION;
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
COMMIT TRANSACTION;
