-- SQL Server 2019+ / Azure SQL. Select the target database before running.
-- Additive, rerunnable schema. No accounts, passwords or laboratory records are seeded.
SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF OBJECT_ID(N'dbo.IFGLSchemaVersion', N'U') IS NULL
 CREATE TABLE dbo.IFGLSchemaVersion(Version int NOT NULL PRIMARY KEY, AppliedAt datetime2 NOT NULL DEFAULT SYSUTCDATETIME());
IF EXISTS(SELECT 1 FROM dbo.IFGLSchemaVersion WHERE Version>1)
 THROW 51000, 'Database schema is newer than this application.', 1;
IF OBJECT_ID(N'dbo.IFGLUsers', N'U') IS NULL
 CREATE TABLE dbo.IFGLUsers(
  Id nvarchar(100) NOT NULL PRIMARY KEY,
  LoginId nvarchar(64) COLLATE Latin1_General_100_CI_AS NOT NULL UNIQUE,
  Email nvarchar(254) COLLATE Latin1_General_100_CI_AS NOT NULL UNIQUE,
  Role nvarchar(32) NOT NULL CHECK(Role IN(N'Operator',N'Lab In Charge',N'Lab Head',N'Administrator')),
  Active bit NOT NULL,
  Json nvarchar(max) NOT NULL CHECK(ISJSON(Json)=1));
IF OBJECT_ID(N'dbo.IFGLState', N'U') IS NULL
 CREATE TABLE dbo.IFGLState(Id int NOT NULL PRIMARY KEY CHECK(Id=1), Revision int NOT NULL CHECK(Revision>=0), AccountRevision int NOT NULL DEFAULT 0, Json nvarchar(max) NOT NULL CHECK(ISJSON(Json)=1));
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLState WHERE Id=1)
 INSERT dbo.IFGLState(Id,Revision,AccountRevision,Json) VALUES(1,0,0,N'{"schema":2,"workflow":2,"masters":{"customers":[],"products":["Magnesia Carbon Brick"],"qualities":[]},"specifications":[],"brickSpecifications":[],"masterTrash":[]}');
IF OBJECT_ID(N'dbo.IFGLTests', N'U') IS NULL
BEGIN
 CREATE TABLE dbo.IFGLTests(
  Id nvarchar(100) NOT NULL PRIMARY KEY,
  OwnerId nvarchar(100) NOT NULL REFERENCES dbo.IFGLUsers(Id),
  Batch nvarchar(60) COLLATE Latin1_General_100_CI_AS NOT NULL,
  Specimen nvarchar(60) COLLATE Latin1_General_100_CI_AS NOT NULL,
  Status nvarchar(20) NOT NULL CHECK(Status IN(N'Draft',N'Pending',N'PendingHead',N'Approved',N'Rejected')),
  TestDate date NOT NULL, Version int NOT NULL CHECK(Version>=1),
  Json nvarchar(max) NOT NULL CHECK(ISJSON(Json)=1),
  CONSTRAINT UQ_IFGLTests_BatchSpecimen UNIQUE(Batch,Specimen));
 CREATE INDEX IX_IFGLTests_OwnerDate ON dbo.IFGLTests(OwnerId,TestDate);
 CREATE INDEX IX_IFGLTests_StatusDate ON dbo.IFGLTests(Status,TestDate);
END;
IF OBJECT_ID(N'dbo.IFGLAuditEvents', N'U') IS NULL
 CREATE TABLE dbo.IFGLAuditEvents(
  Seq bigint IDENTITY(1,1) NOT NULL PRIMARY KEY, Id nvarchar(100) NOT NULL UNIQUE,
  Category nvarchar(10) NOT NULL CHECK(Category IN(N'lab',N'account')),
  Json nvarchar(max) NOT NULL CHECK(ISJSON(Json)=1),
  PreviousHash varchar(64) NOT NULL, Hash varchar(64) NOT NULL);
-- These tables provide relational access to the shared master configuration.
-- Config JSON remains the complete, versioned application representation.
IF OBJECT_ID(N'dbo.IFGLMasters', N'U') IS NULL
 CREATE TABLE dbo.IFGLMasters(Kind nvarchar(16) NOT NULL CHECK(Kind IN(N'customers',N'products',N'qualities')),Name nvarchar(80) COLLATE Latin1_General_100_CI_AS NOT NULL,PRIMARY KEY(Kind,Name));
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLMasters WHERE Kind=N'products' AND Name=N'Magnesia Carbon Brick')
 INSERT dbo.IFGLMasters(Kind,Name) VALUES(N'products',N'Magnesia Carbon Brick');
IF OBJECT_ID(N'dbo.IFGLSpecifications', N'U') IS NULL
 CREATE TABLE dbo.IFGLSpecifications(Id nvarchar(100) NOT NULL PRIMARY KEY, Json nvarchar(max) NOT NULL CHECK(ISJSON(Json)=1));
IF OBJECT_ID(N'dbo.IFGLBrickDimensions', N'U') IS NULL
 CREATE TABLE dbo.IFGLBrickDimensions(Id nvarchar(100) NOT NULL PRIMARY KEY, Json nvarchar(max) NOT NULL CHECK(ISJSON(Json)=1));
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLSchemaVersion WHERE Version=1) INSERT dbo.IFGLSchemaVersion(Version) VALUES(1);
COMMIT;
GO
CREATE OR ALTER TRIGGER dbo.IFGLAuditAppendOnly ON dbo.IFGLAuditEvents
INSTEAD OF UPDATE, DELETE AS
BEGIN
 THROW 51001, 'Audit events are append-only.', 1;
END;
GO
CREATE OR ALTER VIEW dbo.IFGLTestResults AS
SELECT Id,OwnerId,Batch,Specimen,Status,TestDate,Version,
 JSON_QUERY(Json,'$.dimensionReadings') AS DimensionReadingsJson,JSON_QUERY(Json,'$.radiusReadings') AS RadiusReadingsJson,
 JSON_VALUE(Json,'$.customer') AS Customer,JSON_VALUE(Json,'$.product') AS ProductShape,JSON_VALUE(Json,'$.quality') AS QualityGrade,
 TRY_CONVERT(float,JSON_VALUE(Json,'$.d')) AS DryWeightG,
 TRY_CONVERT(float,JSON_VALUE(Json,'$.w')) AS SuspendedWeightG,
 TRY_CONVERT(float,JSON_VALUE(Json,'$.s')) AS SaturatedWeightG,
 TRY_CONVERT(float,JSON_VALUE(Json,'$.ap')) AS ApparentPorosityPct,
 TRY_CONVERT(float,JSON_VALUE(Json,'$.bd')) AS BulkDensityGPerCm3,
 TRY_CONVERT(float,JSON_VALUE(Json,'$.wa')) AS WaterAbsorptionPct,
 TRY_CONVERT(float,JSON_VALUE(Json,'$.radiusMm')) AS SampleRadiusMm,
 TRY_CONVERT(float,JSON_VALUE(Json,'$.peakLoadKn')) AS PeakLoadKn,
 TRY_CONVERT(float,JSON_VALUE(Json,'$.ccsMpa')) AS ColdCrushingStrengthMPa,
 TRY_CONVERT(float,JSON_VALUE(Json,'$.lengthMm')) AS LengthMm,
 TRY_CONVERT(float,JSON_VALUE(Json,'$.breadthMm')) AS BreadthMm,
 TRY_CONVERT(float,JSON_VALUE(Json,'$.breadth2Mm')) AS Breadth2Mm,
 TRY_CONVERT(float,JSON_VALUE(Json,'$.depthMm')) AS DepthMm,
 TRY_CONVERT(float,JSON_VALUE(Json,'$.volumeDm3')) AS VolumeDm3,
 TRY_CONVERT(float,JSON_VALUE(Json,'$.weightKg')) AS EstimatedWeightKg,
 JSON_VALUE(Json,'$.sizeStatus') AS SizeStatus,
 JSON_VALUE(Json,'$.method') AS MethodReference,
 JSON_VALUE(Json,'$.reviewedBy') AS ReviewedBy,JSON_VALUE(Json,'$.approvedBy') AS ApprovedBy
FROM dbo.IFGLTests;
GO
IF DATABASE_PRINCIPAL_ID(N'ifgl_app') IS NULL CREATE ROLE ifgl_app AUTHORIZATION dbo;
GRANT SELECT ON dbo.IFGLSchemaVersion TO ifgl_app;
GRANT SELECT,INSERT,UPDATE ON dbo.IFGLUsers TO ifgl_app;
GRANT SELECT,UPDATE ON dbo.IFGLState TO ifgl_app;
GRANT SELECT,INSERT,UPDATE ON dbo.IFGLTests TO ifgl_app;
GRANT SELECT,INSERT ON dbo.IFGLAuditEvents TO ifgl_app;
DENY UPDATE,DELETE ON dbo.IFGLAuditEvents TO ifgl_app;
GRANT SELECT,INSERT,DELETE ON dbo.IFGLMasters TO ifgl_app;
GRANT SELECT,INSERT,DELETE ON dbo.IFGLSpecifications TO ifgl_app;
GRANT SELECT,INSERT,DELETE ON dbo.IFGLBrickDimensions TO ifgl_app;
GRANT SELECT ON dbo.IFGLTestResults TO ifgl_app;
GO
