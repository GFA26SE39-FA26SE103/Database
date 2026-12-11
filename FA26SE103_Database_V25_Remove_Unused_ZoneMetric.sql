-- V25: remove only an EMPTY, externally unreferenced dbo.ZoneMetric table.
-- Inspect/back up its schema first. No table other than ZoneMetric is modified.
-- Default is a rollback-only preflight. To apply in this same SQL session:
-- EXEC sys.sp_set_session_context @key=N'AllowZoneMetricDrop', @value=1;
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() IN (N'master', N'model', N'msdb', N'tempdb')
    THROW 51000, 'Select the intended user database before applying V25.', 1;
IF @@TRANCOUNT <> 0
    THROW 51000, 'Run V25 without an existing transaction.', 1;
IF ISNULL(HAS_PERMS_BY_NAME(DB_NAME(), N'DATABASE', N'VIEW DEFINITION'),0) <> 1
    THROW 51000, 'V25 requires VIEW DEFINITION to inspect dependencies.', 1;
DECLARE @id int=OBJECT_ID(N'dbo.ZoneMetric', N'U');
IF @id IS NULL RETURN;

BEGIN TRY
    BEGIN TRANSACTION;
    -- The lock prevents an insert between the empty check and DROP TABLE.
    IF EXISTS (SELECT 1 FROM dbo.ZoneMetric WITH (TABLOCKX, HOLDLOCK))
        THROW 51000, 'ZoneMetric contains data; V25 will not delete it.', 1;
    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE referenced_object_id=@id)
        THROW 51000, 'ZoneMetric has inbound foreign keys; review before removing it.', 1;
    -- Constraints owned by ZoneMetric are not external dependencies.
    IF EXISTS (SELECT 1 FROM sys.sql_expression_dependencies d
        JOIN sys.objects o ON o.object_id=d.referencing_id
        WHERE (d.referenced_id=@id OR d.referenced_entity_name=N'ZoneMetric')
        AND d.referencing_id<>@id AND o.parent_object_id<>@id)
        THROW 51000, 'ZoneMetric has SQL dependencies; review before removing it.', 1;
    IF EXISTS (SELECT 1 FROM sys.sql_modules WHERE definition IS NULL
        OR definition COLLATE Latin1_General_100_CI_AS LIKE N'%ZoneMetric%'
        OR definition COLLATE Latin1_General_100_CI_AS LIKE N'%zone_metric%')
        THROW 51000, 'A SQL module references ZoneMetric or cannot be inspected.', 1;
    IF EXISTS (SELECT 1 FROM sys.synonyms WHERE PARSENAME(base_object_name,1)=N'ZoneMetric')
        THROW 51000, 'A synonym references ZoneMetric; review before removing it.', 1;
    IF EXISTS (SELECT 1 FROM sys.triggers WHERE parent_id=@id OR (parent_class=0 AND is_disabled=0))
        THROW 51000, 'Table/database triggers require review before removing ZoneMetric.', 1;
    IF EXISTS (SELECT 1 FROM sys.tables WHERE object_id=@id AND (temporal_type<>0 OR is_tracked_by_cdc=1
        OR is_replicated=1 OR is_merge_published=1 OR is_sync_tran_subscribed=1 OR is_memory_optimized=1))
        OR EXISTS (SELECT 1 FROM sys.change_tracking_tables WHERE object_id=@id)
        THROW 51000, 'ZoneMetric uses tracked/replicated/temporal features; review before removing it.', 1;
    IF EXISTS (SELECT 1 FROM sys.database_permissions WHERE class=1 AND major_id=@id)
        THROW 51000, 'ZoneMetric has explicit permissions; preserve/review them before removing it.', 1;

    IF ISNULL(TRY_CONVERT(bit,SESSION_CONTEXT(N'AllowZoneMetricDrop')),0)<>1
    BEGIN
        ROLLBACK TRANSACTION;
        PRINT 'V25 preflight passed; dry run only, ZoneMetric was NOT dropped.';
        RETURN;
    END;
    DROP TABLE dbo.ZoneMetric;
    COMMIT TRANSACTION;
    PRINT 'V25 applied: the empty, unreferenced ZoneMetric table was removed.';
END TRY
BEGIN CATCH
    IF XACT_STATE()<>0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
-- Recovery: run the reviewed pre-change CREATE TABLE/index/default/FK/check script.
-- No metric rows need restoring: V25 refuses to remove a nonempty table.
