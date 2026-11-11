-- StaffReport classification cutover. Run only on the intended non-production database.
-- Preserve legacy category/classification text in original_input_json and abort on unmappable codes.
SET XACT_ABORT ON;
SET NOCOUNT ON;
BEGIN TRY
    BEGIN TRANSACTION;

    IF OBJECT_ID(N'dbo.StaffReport', N'U') IS NULL OR OBJECT_ID(N'dbo.IncidentType', N'U') IS NULL
        THROW 51000, 'StaffReport and IncidentType must exist before V12.', 1;
    IF COL_LENGTH(N'dbo.StaffReport', N'incident_type_id') IS NOT NULL
        THROW 51001, 'StaffReport incident_type_id already exists; inspect migration state.', 1;
    IF COL_LENGTH(N'dbo.StaffReport', N'report_category') IS NULL OR COL_LENGTH(N'dbo.StaffReport', N'classification') IS NULL
        THROW 51002, 'Expected legacy StaffReport columns are missing; inspect migration state.', 1;

    IF EXISTS (SELECT 1 FROM dbo.StaffReport WHERE original_input_json IS NOT NULL
               AND LEFT(LTRIM(original_input_json), 1) <> N'{')
        THROW 51003, 'Non-object original_input_json requires review before archiving legacy fields.', 1;
    IF EXISTS (SELECT 1 FROM dbo.StaffReport WHERE JSON_VALUE(original_input_json, N'$.legacyReportCategory') IS NOT NULL
               OR JSON_VALUE(original_input_json, N'$.legacyClassificationCode') IS NOT NULL)
        THROW 51007, 'Legacy archive keys already exist in original_input_json; review before migration.', 1;
    IF EXISTS (SELECT 1 FROM dbo.StaffReport WHERE classification IS NOT NULL
               AND NULLIF(LTRIM(RTRIM(classification)), N'') IS NULL)
        THROW 51006, 'Blank StaffReport classification values require explicit review before dropping the column.', 1;
    IF EXISTS (
        SELECT 1 FROM dbo.StaffReport AS report
        LEFT JOIN dbo.IncidentType AS incident_type ON incident_type.code = LTRIM(RTRIM(report.classification))
        WHERE NULLIF(LTRIM(RTRIM(report.classification)), N'') IS NOT NULL
          AND incident_type.incident_type_id IS NULL
    )
        THROW 51004, 'Unknown StaffReport classification codes exist; correct or map them explicitly before V12.', 1;

    ALTER TABLE dbo.StaffReport ADD incident_type_id uniqueidentifier NULL;
    EXEC(N'UPDATE report SET incident_type_id = incident_type.incident_type_id
           FROM dbo.StaffReport AS report
           JOIN dbo.IncidentType AS incident_type ON incident_type.code = LTRIM(RTRIM(report.classification))
           WHERE NULLIF(LTRIM(RTRIM(report.classification)), N'''') IS NOT NULL;');

    UPDATE dbo.StaffReport
       SET original_input_json = JSON_MODIFY(
           JSON_MODIFY(COALESCE(original_input_json, N'{}'), N'$.legacyReportCategory', report_category),
           N'$.legacyClassificationCode', classification);

    EXEC(N'IF EXISTS (SELECT 1 FROM dbo.StaffReport
           WHERE NULLIF(LTRIM(RTRIM(classification)), N'''') IS NOT NULL AND incident_type_id IS NULL)
           THROW 51005, ''StaffReport classification backfill incomplete; rollback required.'', 1;');

    CREATE INDEX IX_StaffReport_IncidentType ON dbo.StaffReport(incident_type_id);
    ALTER TABLE dbo.StaffReport WITH CHECK ADD CONSTRAINT FK_StaffReport_IncidentType
        FOREIGN KEY (incident_type_id) REFERENCES dbo.IncidentType(incident_type_id);
    ALTER TABLE dbo.StaffReport DROP COLUMN classification, report_category;

    COMMIT TRANSACTION;
    EXEC(N'SELECT DB_NAME() AS database_name, COUNT(*) AS staff_report_rows,
           SUM(CASE WHEN incident_type_id IS NOT NULL THEN 1 ELSE 0 END) AS mapped_incident_types
           FROM dbo.StaffReport;');
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
