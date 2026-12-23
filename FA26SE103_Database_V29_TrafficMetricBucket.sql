-- Additive upgrade for existing databases. No rehearsal data.
IF OBJECT_ID('dbo.TrafficMetricBucket','U') IS NULL
BEGIN
-- Five-minute UTC intervals. One observation stream per camera, never sum overlapping cameras.
CREATE TABLE dbo.TrafficMetricBucket (
    zone_id uniqueidentifier NOT NULL REFERENCES dbo.Zone(zone_id),
    bucket_utc datetime2(0) NOT NULL,
    camera_id uniqueidentifier NOT NULL REFERENCES dbo.Camera(camera_id),
    configuration_key nvarchar(128) NOT NULL,
    observed_seconds int NOT NULL,
    people_seconds bigint NOT NULL,
    queue_seconds bigint NULL,
    CONSTRAINT PK_TrafficMetricBucket PRIMARY KEY(zone_id,bucket_utc,camera_id),
    CONSTRAINT CK_TrafficMetricBucket_Valid CHECK (observed_seconds BETWEEN 1 AND 300
        AND people_seconds >= 0 AND queue_seconds >= 0 AND DATEPART(second,bucket_utc)=0 AND DATEPART(minute,bucket_utc)%5=0)
);
END;
