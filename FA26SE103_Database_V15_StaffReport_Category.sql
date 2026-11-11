-- Restore an explicit StaffReport category after V12.
-- New reports use ROUTINE_REQUEST or POTENTIAL_INCIDENT. Legacy rows that cannot
-- be classified without guessing remain NULL; the original V12 archive is preserved.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF DB_NAME() <> N'FA26SE103_Dev'
        THROW 51040, 'V15 is guarded for the approved development database; review target before running elsewhere.', 1;
    IF OBJECT_ID(N'dbo.StaffReport', N'U') IS NULL
        THROW 51041, 'StaffReport table is missing.', 1;
    IF COL_LENGTH(N'dbo.StaffReport', N'incident_type_id') IS NULL
        THROW 51042, 'Run the V12 StaffReport IncidentType migration before V15.', 1;
    IF COL_LENGTH(N'dbo.StaffReport', N'report_category') IS NOT NULL
        THROW 51043, 'StaffReport.report_category already exists; inspect migration state.', 1;
    IF EXISTS (
        SELECT 1 FROM dbo.StaffReport
        WHERE incident_type_id IS NOT NULL
          AND UPPER(LTRIM(RTRIM(JSON_VALUE(original_input_json, N'$.legacyReportCategory')))) = N'ROUTINE_REQUEST'
    )
        THROW 51045, 'A legacy routine category conflicts with a confirmed IncidentType; review StaffReport rows before V15.', 1;

    ALTER TABLE dbo.StaffReport ADD report_category nvarchar(32) NULL;

    -- A confirmed IncidentType is definitive evidence of the Incident branch.
    EXEC(N'UPDATE dbo.StaffReport
             SET report_category = N''POTENTIAL_INCIDENT''
           WHERE incident_type_id IS NOT NULL;');

    -- Recover only canonical archived values. Unknown legacy labels remain NULL
    -- rather than being silently coerced to a routine request.
    EXEC(N'UPDATE report
             SET report_category = CASE UPPER(LTRIM(RTRIM(JSON_VALUE(report.original_input_json, N''$.legacyReportCategory''))))
                 WHEN N''ROUTINE_REQUEST'' THEN N''ROUTINE_REQUEST''
                 WHEN N''POTENTIAL_INCIDENT'' THEN N''POTENTIAL_INCIDENT''
             END
            FROM dbo.StaffReport AS report
           WHERE report.report_category IS NULL
             AND JSON_VALUE(report.original_input_json, N''$.legacyReportCategory'') IS NOT NULL
             AND UPPER(LTRIM(RTRIM(JSON_VALUE(report.original_input_json, N''$.legacyReportCategory''))))
                 IN (N''ROUTINE_REQUEST'', N''POTENTIAL_INCIDENT'');');

    DECLARE @CategoryConflict bit = 0;
    EXEC sys.sp_executesql
        N'SELECT @HasConflict = CASE WHEN EXISTS (
              SELECT 1 FROM dbo.StaffReport
               WHERE incident_type_id IS NOT NULL AND report_category <> N''POTENTIAL_INCIDENT''
          ) THEN 1 ELSE 0 END;',
        N'@HasConflict bit OUTPUT', @HasConflict = @CategoryConflict OUTPUT;
    IF @CategoryConflict = 1
        THROW 51044, 'IncidentType/category backfill conflict; review StaffReport rows before V15.', 1;

    EXEC(N'ALTER TABLE dbo.StaffReport WITH CHECK ADD CONSTRAINT CK_StaffReport_ReportCategory
          CHECK (report_category IS NULL OR report_category IN (N''ROUTINE_REQUEST'', N''POTENTIAL_INCIDENT''));');

    COMMIT TRANSACTION;

    EXEC(N'SELECT DB_NAME() AS database_name,
                 COUNT(*) AS staff_report_rows,
                 SUM(CASE WHEN report_category = N''ROUTINE_REQUEST'' THEN 1 ELSE 0 END) AS routine_requests,
                 SUM(CASE WHEN report_category = N''POTENTIAL_INCIDENT'' THEN 1 ELSE 0 END) AS potential_incidents,
                 SUM(CASE WHEN report_category IS NULL THEN 1 ELSE 0 END) AS legacy_category_review_required
            FROM dbo.StaffReport;');
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
