-- V23, 10/12/2026. Existing UserAccount only; NO new table, NO backfill of existing accounts.
-- Select and back up the intended database explicitly before applying. No USE statement by design.
SET XACT_ABORT ON;
IF OBJECT_ID(N'dbo.UserAccount',N'U') IS NULL THROW 51000, 'UserAccount is missing; select the intended database.', 1;
IF EXISTS(SELECT 1 FROM sys.check_constraints WHERE parent_object_id=OBJECT_ID(N'dbo.UserAccount')
    AND definition LIKE '%status%' AND name NOT IN (N'CK_UserAccount_Status',N'CK_UserAccount_TemporaryPassword',N'CK_UserAccount_InvitationEmail'))
    THROW 51000, 'Unknown UserAccount status constraint; review it before applying V23.', 1;
IF EXISTS(SELECT 1 FROM dbo.UserAccount WHERE status NOT IN ('ACTIVE','DISABLED','PENDING_ACTIVATION'))
    THROW 51000, 'Unexpected account statuses; review before applying V23.', 1;
BEGIN TRANSACTION;
IF COL_LENGTH(N'dbo.UserAccount',N'temporary_password_issued_at') IS NULL
    ALTER TABLE dbo.UserAccount ADD temporary_password_issued_at datetime2(3) NULL;
IF COL_LENGTH(N'dbo.UserAccount',N'temporary_password_expires_at') IS NULL
    ALTER TABLE dbo.UserAccount ADD temporary_password_expires_at datetime2(3) NULL;
IF COL_LENGTH(N'dbo.UserAccount',N'invitation_email_status') IS NULL
    ALTER TABLE dbo.UserAccount ADD invitation_email_status varchar(16) NULL;
IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.types t ON c.user_type_id=t.user_type_id
    WHERE c.object_id=OBJECT_ID(N'dbo.UserAccount') AND (
        (c.name IN (N'temporary_password_issued_at',N'temporary_password_expires_at') AND (t.name<>N'datetime2' OR c.scale<>3 OR c.is_nullable<>1))
        OR (c.name=N'invitation_email_status' AND (t.name<>N'varchar' OR c.max_length<>16 OR c.is_nullable<>1))))
    THROW 51000, 'Existing activation columns have incompatible types; review before continuing.', 1;
IF OBJECT_ID(N'dbo.CK_UserAccount_Status',N'C') IS NOT NULL
    ALTER TABLE dbo.UserAccount DROP CONSTRAINT CK_UserAccount_Status;
ALTER TABLE dbo.UserAccount WITH CHECK ADD CONSTRAINT CK_UserAccount_Status
    CHECK(status IN ('ACTIVE','DISABLED','PENDING_ACTIVATION'));
IF OBJECT_ID(N'dbo.CK_UserAccount_TemporaryPassword',N'C') IS NULL
    EXEC(N'ALTER TABLE dbo.UserAccount WITH CHECK ADD CONSTRAINT CK_UserAccount_TemporaryPassword CHECK (
        (temporary_password_issued_at IS NULL AND temporary_password_expires_at IS NULL AND status <> ''PENDING_ACTIVATION'')
        OR (temporary_password_issued_at IS NOT NULL AND temporary_password_expires_at IS NOT NULL
            AND temporary_password_expires_at > temporary_password_issued_at AND status IN (''PENDING_ACTIVATION'',''DISABLED'')))');
IF OBJECT_ID(N'dbo.CK_UserAccount_InvitationEmail',N'C') IS NULL
    EXEC(N'ALTER TABLE dbo.UserAccount WITH CHECK ADD CONSTRAINT CK_UserAccount_InvitationEmail
        CHECK(invitation_email_status IS NULL OR invitation_email_status IN (''PENDING'',''SENT'',''UNCONFIRMED''))');
COMMIT;
SELECT DB_NAME() AS target_database, COUNT_BIG(*) AS existing_account_count FROM dbo.UserAccount;
-- Rollback: disable creation first. Retain the new columns/status while pending accounts exist.
-- Never change pending accounts to ACTIVE just to roll back: they must set their own password first.
