/* ============================================================================
   FA26SE103 Database V3 - deferred Task start (Microsoft SQL Server)

   Purpose: the MF-03 "Accept and Handle Later" response keeps responsibility
   with the accepting Staff member but records when the work is planned to
   start. ERD v4 / Database V2 has accepted_at and started_at but no planned
   start, so a deferred task could not become overdue. This script adds one
   nullable column; existing rows are unchanged.

   Before running:
   1. Database V2 must already be applied.
   2. Stop backend writers.
   3. Run this entire file in SSMS against FA26SE103_Dev.
   ============================================================================ */

USE [FA26SE103_Dev];
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'dbo.Task', N'U') IS NULL
    THROW 51101, 'Apply FA26SE103 Database V2 before V3.', 1;
IF COL_LENGTH(N'dbo.Task', N'planned_start_at') IS NOT NULL
    THROW 51102, 'Database V3 already appears to be applied.', 1;
GO

ALTER TABLE dbo.Task ADD planned_start_at datetime2(3) NULL;
GO

/* A planned start only exists for a task someone has accepted. */
ALTER TABLE dbo.Task WITH CHECK ADD CONSTRAINT CK_Task_PlannedStart CHECK
    (planned_start_at IS NULL OR (accepted_at IS NOT NULL AND planned_start_at >= accepted_at));

/* Overdue lookups: accepted, not started, planned start passed. */
CREATE INDEX IX_Task_PlannedStart_Open
    ON dbo.Task(planned_start_at)
    WHERE planned_start_at IS NOT NULL AND started_at IS NULL;
GO

SELECT N'Database V3 (Task.planned_start_at) completed.' AS result;
GO
