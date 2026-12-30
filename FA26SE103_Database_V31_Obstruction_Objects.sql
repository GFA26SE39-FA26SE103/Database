-- V31, after V30: objects the AI looks for in pathway obstruction monitoring (maintained by Admin).
-- Additive and rerunnable. Matches the table and default objects applied to FA26SE103 (Main) on 2026-12-28.
-- An existing table and its objects are left unchanged; Admin edits the list in Web.
-- Review/back up the intended database, then run as one batch without an open transaction.
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() IN (N'master', N'model', N'msdb', N'tempdb')
    THROW 53100, 'Select the intended user database before applying V31.', 1;

IF OBJECT_ID(N'dbo.ObstructionObject', N'U') IS NULL
BEGIN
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
END;
