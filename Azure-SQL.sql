-- 02-schema.sql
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
-- 04-statistical-analysis.sql
-- Optional analysis study persistence scaffolding. Apply after 02-schema.sql.
-- Current review UI exports evidence and does not write these tables.
SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF OBJECT_ID(N'dbo.Statistical_Analysis',N'U') IS NULL CREATE TABLE dbo.Statistical_Analysis(Id uniqueidentifier NOT NULL DEFAULT NEWID() PRIMARY KEY,CreatedAt datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CreatedBy nvarchar(100) NOT NULL REFERENCES dbo.IFGLUsers(Id),Payload nvarchar(max) NOT NULL CHECK(ISJSON(Payload)=1));
IF OBJECT_ID(N'dbo.Control_Charts',N'U') IS NULL CREATE TABLE dbo.Control_Charts(Id uniqueidentifier NOT NULL DEFAULT NEWID() PRIMARY KEY,CreatedAt datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CreatedBy nvarchar(100) NOT NULL REFERENCES dbo.IFGLUsers(Id),Payload nvarchar(max) NOT NULL CHECK(ISJSON(Payload)=1));
IF OBJECT_ID(N'dbo.Capability_Results',N'U') IS NULL CREATE TABLE dbo.Capability_Results(Id uniqueidentifier NOT NULL DEFAULT NEWID() PRIMARY KEY,CreatedAt datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CreatedBy nvarchar(100) NOT NULL REFERENCES dbo.IFGLUsers(Id),Payload nvarchar(max) NOT NULL CHECK(ISJSON(Payload)=1));
IF OBJECT_ID(N'dbo.Specification_Limits',N'U') IS NULL CREATE TABLE dbo.Specification_Limits(Id uniqueidentifier NOT NULL DEFAULT NEWID() PRIMARY KEY,CreatedAt datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CreatedBy nvarchar(100) NOT NULL REFERENCES dbo.IFGLUsers(Id),Payload nvarchar(max) NOT NULL CHECK(ISJSON(Payload)=1));
IF OBJECT_ID(N'dbo.Trend_Analysis',N'U') IS NULL CREATE TABLE dbo.Trend_Analysis(Id uniqueidentifier NOT NULL DEFAULT NEWID() PRIMARY KEY,CreatedAt datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CreatedBy nvarchar(100) NOT NULL REFERENCES dbo.IFGLUsers(Id),Payload nvarchar(max) NOT NULL CHECK(ISJSON(Payload)=1));
IF OBJECT_ID(N'dbo.Correlation_Results',N'U') IS NULL CREATE TABLE dbo.Correlation_Results(Id uniqueidentifier NOT NULL DEFAULT NEWID() PRIMARY KEY,CreatedAt datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CreatedBy nvarchar(100) NOT NULL REFERENCES dbo.IFGLUsers(Id),Payload nvarchar(max) NOT NULL CHECK(ISJSON(Payload)=1));
IF OBJECT_ID(N'dbo.Regression_Models',N'U') IS NULL CREATE TABLE dbo.Regression_Models(Id uniqueidentifier NOT NULL DEFAULT NEWID() PRIMARY KEY,CreatedAt datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CreatedBy nvarchar(100) NOT NULL REFERENCES dbo.IFGLUsers(Id),Payload nvarchar(max) NOT NULL CHECK(ISJSON(Payload)=1));
IF OBJECT_ID(N'dbo.AI_Insights',N'U') IS NULL CREATE TABLE dbo.AI_Insights(Id uniqueidentifier NOT NULL DEFAULT NEWID() PRIMARY KEY,CreatedAt datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CreatedBy nvarchar(100) NOT NULL REFERENCES dbo.IFGLUsers(Id),Payload nvarchar(max) NOT NULL CHECK(ISJSON(Payload)=1));
COMMIT;
GO
CREATE OR ALTER VIEW dbo.Lab_Test_Results AS SELECT * FROM dbo.IFGLTestResults;
GO
-- 05-water.sql
-- Apply after 02-schema.sql; keeps historic percentage records in IFGLState.Json.
CREATE OR ALTER VIEW dbo.IFGLWaterResults AS
SELECT w.* FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.waterRecords') WITH
(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',BatchNo nvarchar(100) '$.sample',FlowLslMm float '$.flowLslMm',FlowUslMm float '$.flowUslMm',FlowDiameterMm float '$.flowDiameterMm',WaterLSLPercent float '$.waterLslPercent',WaterUSLPercent float '$.waterUslPercent',WaterPercent float '$.waterPercent',WaterStatus nvarchar(30) '$.waterStatus',MeasurementType nvarchar(20) '$.measurementType',Status nvarchar(30) '$.status',EnteredBy nvarchar(100) '$.enteredBy') w WHERE s.Id=1 AND w.MeasurementType='flow';
GO
GRANT SELECT ON dbo.IFGLWaterResults TO ifgl_app;
GO
-- 06-property-registers.sql
-- Apply after 02-schema.sql. Register data are transactional in IFGLState.Json.
CREATE OR ALTER VIEW dbo.IFGLPropertyRegisters AS
SELECT source.Kind,r.* FROM dbo.IFGLState s CROSS APPLY(VALUES('BD','$.bdRecords'),('AP','$.apRecords'),('CCS','$.ccsRecords')) source(Kind,JsonPath)
CROSS APPLY OPENJSON(s.Json,source.JsonPath) WITH(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',QualityGrade nvarchar(100) '$.quality',BatchNo nvarchar(100) '$.batch',SampleNo nvarchar(100) '$.sampleNo',DryWeightG float '$.d',SuspendedWeightG float '$.w',SaturatedWeightG float '$.s',WaterAbsorptionPercent float '$.wa',WaterAbsorptionUSL float '$.waUsl',WaterAbsorptionLSL float '$.waLsl',WaterAbsorptionStatus nvarchar(40) '$.waStatus',BDStatus nvarchar(40) '$.bdStatus',LSL float '$.lsl',USL float '$.usl',Result float '$.value',Length1Mm float '$.length1',Length2Mm float '$.length2',Length3Mm float '$.length3',LengthAverageMm float '$.lengthAvg',Breadth1Mm float '$.breadth1',Breadth2Mm float '$.breadth2',Breadth3Mm float '$.breadth3',BreadthAverageMm float '$.breadthAvg',Depth1Mm float '$.depth1',Depth2Mm float '$.depth2',Depth3Mm float '$.depth3',DepthAverageMm float '$.depthAvg',VolumeDm3 float '$.volumeDm3',DensityBd float '$.densityBd',WeightKg float '$.weightKg',BDSourceId nvarchar(100) '$.bdSourceId',BDMatchStatus nvarchar(100) '$.bdMatchStatus',Status nvarchar(30) '$.status',EnteredBy nvarchar(100) '$.enteredBy') r WHERE s.Id=1;
GO
GRANT SELECT ON dbo.IFGLPropertyRegisters TO ifgl_app;
GO
-- 07-casting-flux.sql
-- Apply after 06-property-registers.sql. API access is scoped to the signed-in user.
CREATE OR ALTER VIEW dbo.IFGLCastingFluxResults AS
SELECT * FROM dbo.IFGLPropertyRegisters WHERE MaterialType=N'Casting Flux';
GO
GRANT SELECT ON dbo.IFGLCastingFluxResults TO ifgl_app;
GO
-- 08-chemical-analysis.sql
-- Apply after 02-schema.sql. Chemical records are stored transactionally in IFGLState.Json.
CREATE OR ALTER VIEW dbo.IFGLChemicalAnalysis AS
SELECT r.* FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.chemicalRecords') WITH
(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',QualityGrade nvarchar(100) '$.quality',BatchNo nvarchar(100) '$.batch',SampleNo nvarchar(100) '$.sampleNo',[Na2OPercent] float '$.Na2O',[MgOPercent] float '$.MgO',[Al2O3Percent] float '$.Al2O3',[SiO2Percent] float '$.SiO2',[P2O5Percent] float '$.P2O5',[SO3Percent] float '$.SO3',[K2OPercent] float '$.K2O',[CaOPercent] float '$.CaO',[TiO2Percent] float '$.TiO2',[V2O5Percent] float '$.V2O5',[Cr2O3Percent] float '$.Cr2O3',[NiOPercent] float '$.NiO',[CuOPercent] float '$.CuO',[ZnOPercent] float '$.ZnO',[SrOPercent] float '$.SrO',[ZrO2Percent] float '$.ZrO2',[BaOPercent] float '$.BaO',[HfO2Percent] float '$.HfO2',[PbOPercent] float '$.PbO',[Mn2O3Percent] float '$.Mn2O3',[FPercent] float '$.F',TotalLOIPercent float '$.totalLoi',EnteredBy nvarchar(100) '$.enteredBy',CreatedAt nvarchar(40) '$.createdAt') r WHERE s.Id=1;
GO
GRANT SELECT ON dbo.IFGLChemicalAnalysis TO ifgl_app;
GO
-- 09-sleeve-analysis.sql
-- Apply after 02-schema.sql; data persist transactionally in IFGLState.Json.
CREATE OR ALTER VIEW dbo.IFGLSleeveAnalysis AS
SELECT r.* FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.sleeveRecords') WITH
(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',QualityGrade nvarchar(100) '$.quality',BatchNo nvarchar(100) '$.batch',SampleNo nvarchar(100) '$.sampleNo',[plus600micron] float '$.plus600micron',[plus500micron] float '$.plus500micron',[plus400micron] float '$.plus400micron',[plus250micron] float '$.plus250micron',[plus125micron] float '$.plus125micron',[minus125micron] float '$.minus125micron',[plus5] float '$.plus5',[plus3] float '$.plus3',[plus2] float '$.plus2',[sieveSum123] float '$.sieveSum123',[plus1] float '$.plus1',[plus05] float '$.plus05',[plus025] float '$.plus025',[plus0212] float '$.plus0212',[plus02] float '$.plus02',[plus015] float '$.plus015',[plus009] float '$.plus009',[plus0075] float '$.plus0075',[minus0075] float '$.minus0075',[sieveSum075] float '$.sieveSum075',[plus0063] float '$.plus0063',[minus0063] float '$.minus0063',EnteredBy nvarchar(100) '$.enteredBy',CreatedAt nvarchar(40) '$.createdAt') r WHERE s.Id=1;
GO
GRANT SELECT ON dbo.IFGLSleeveAnalysis TO ifgl_app;
GO
-- 10-mechanical-property.sql
-- Apply after 02-schema.sql. Records are transactional in IFGLState.Json.
CREATE OR ALTER VIEW dbo.IFGLMechanicalProperty AS
SELECT r.*,CAST(110 AS int) AS TestTemperatureC,CAST(16 AS int) AS DurationHours,CAST(1450 AS int) AS PLCTemperatureC,CAST(2 AS int) AS PLCDurationHours FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.mechanicalRecords') WITH
(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',QualityGrade nvarchar(100) '$.quality',BatchNo nvarchar(100) '$.batch',SampleNo nvarchar(100) '$.sampleNo',MOR_USL_KgPerCm2 float '$.usl',MOR_LSL_KgPerCm2 float '$.lsl',MOR_110C_16Hours_KgPerCm2 float '$.value',PLC_USL_Percent float '$.plcUsl',PLC_LSL_Percent float '$.plcLsl',PLC_1450C_2Hours_Percent float '$.plcValue',MORStatus nvarchar(30) '$.morStatus',PLCStatus nvarchar(30) '$.plcStatus',Status nvarchar(30) '$.status',EnteredBy nvarchar(100) '$.enteredBy') r WHERE s.Id=1;
GO
GRANT SELECT ON dbo.IFGLMechanicalProperty TO ifgl_app;
GO
-- 11-department-workspaces.sql
-- Apply after 02-schema.sql. Department configuration is preserved in IFGLState.Json.
CREATE OR ALTER VIEW dbo.IFGLDepartmentConfiguration AS
SELECT d.[key] AS Department,d.value AS ConfigurationJson
FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.departmentConfigs') d WHERE s.Id=1;
GO
CREATE OR ALTER VIEW dbo.IFGLDepartmentMasters AS
SELECT c.Department,m.[key] AS MasterKind,v.value AS MasterValue
FROM dbo.IFGLDepartmentConfiguration c CROSS APPLY OPENJSON(c.ConfigurationJson,'$.masters') m CROSS APPLY OPENJSON(m.value) v
WHERE m.[key] IN (N'customers',N'products',N'qualities',N'productTypes');
GO
CREATE OR ALTER VIEW dbo.IFGLDepartmentSpecifications AS
SELECT c.Department,s.value AS SpecificationJson FROM dbo.IFGLDepartmentConfiguration c CROSS APPLY OPENJSON(c.ConfigurationJson,'$.specifications') s;
GO
CREATE OR ALTER VIEW dbo.IFGLDepartmentDrawings AS
SELECT c.Department,d.value AS DrawingJson FROM dbo.IFGLDepartmentConfiguration c CROSS APPLY OPENJSON(c.ConfigurationJson,'$.brickSpecifications') d;
GO
GRANT SELECT ON dbo.IFGLDepartmentConfiguration TO ifgl_app;
GRANT SELECT ON dbo.IFGLDepartmentMasters TO ifgl_app;
GRANT SELECT ON dbo.IFGLDepartmentSpecifications TO ifgl_app;
GRANT SELECT ON dbo.IFGLDepartmentDrawings TO ifgl_app;
GO
-- 12-flux-flowability.sql
-- Apply after 02-schema.sql. Historical JSON rows are preserved.
CREATE OR ALTER VIEW dbo.IFGLFluxFlowability AS
SELECT r.* FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.flowabilityRecords') WITH
(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',ProductType nvarchar(100) '$.productType',BatchNo nvarchar(100) '$.batch',SampleNo nvarchar(100) '$.sampleNo',FlowabilityUSL float '$.flowabilityUsl',FlowabilityLSL float '$.flowabilityLsl',Flowability float '$.flowability',BasicityUSL float '$.basicityUsl',BasicityLSL float '$.basicityLsl',Basicity float '$.basicity',FlowabilityStatus nvarchar(40) '$.flowabilityStatus',BasicityStatus nvarchar(40) '$.basicityStatus',Status nvarchar(40) '$.status',EnteredBy nvarchar(100) '$.enteredBy',CreatedAt nvarchar(40) '$.createdAt') r WHERE s.Id=1 AND r.MaterialType='Casting Flux';
GO
GRANT SELECT ON dbo.IFGLFluxFlowability TO ifgl_app;
GO
-- 13-specification-revisions.sql
-- Apply after 11-department-workspaces.sql. Existing metadata remains NULL.
CREATE OR ALTER VIEW dbo.IFGLSpecificationRevisions AS
SELECT d.Department,p.* FROM dbo.IFGLDepartmentSpecifications d CROSS APPLY OPENJSON(d.SpecificationJson) WITH(Id nvarchar(100) '$.id',Customer nvarchar(100) '$.customer',Product nvarchar(100) '$.product',Quality nvarchar(100) '$.quality',RevisionDate date '$.revisionDate',RevisionNo nvarchar(100) '$.revision',ReasonForRevision nvarchar(1000) '$.revisionReason',SourceReference nvarchar(300) '$.reference',LimitsJson nvarchar(max) '$.limits' AS JSON) p;
GO
CREATE OR ALTER VIEW dbo.IFGLSpecificationLimits AS
SELECT s.Department,s.Id,s.Customer,s.Product,s.Quality,s.RevisionDate,s.RevisionNo,s.ReasonForRevision,l.[key] AS Property,TRY_CONVERT(float,JSON_VALUE(l.value,'$.min')) AS LSL,TRY_CONVERT(float,JSON_VALUE(l.value,'$.max')) AS USL FROM dbo.IFGLSpecificationRevisions s CROSS APPLY OPENJSON(s.LimitsJson) l;
GO
GRANT SELECT ON dbo.IFGLSpecificationRevisions TO ifgl_app;
GRANT SELECT ON dbo.IFGLSpecificationLimits TO ifgl_app;
GO
-- 14-register-specification-evidence.sql
-- Apply after 02-schema.sql. Captured snapshots remain tied to each result.
CREATE OR ALTER VIEW dbo.IFGLRegisterSpecificationEvidence AS
SELECT k.Kind,JSON_VALUE(r.value,'$.id') AS ResultId,JSON_VALUE(r.value,'$.materialType') AS Department,JSON_VALUE(r.value,'$.customer') AS Customer,JSON_VALUE(r.value,'$.product') AS Product,JSON_VALUE(r.value,'$.quality') AS Quality,JSON_VALUE(r.value,'$.specificationId') AS SpecificationId,JSON_VALUE(r.value,'$.specificationSnapshot.revision') AS RevisionNo,JSON_QUERY(r.value,'$.specificationSnapshot') AS SpecificationSnapshot,JSON_VALUE(r.value,'$.status') AS Status FROM dbo.IFGLState s CROSS APPLY(VALUES('BD','$.bdRecords'),('AP','$.apRecords'),('CCS','$.ccsRecords'),('Chemical','$.chemicalRecords'),('Sleeve','$.sleeveRecords'),('Mechanical','$.mechanicalRecords'),('Flowability','$.flowabilityRecords'),('WaterFlow','$.waterRecords')) k(Kind,JsonPath) CROSS APPLY OPENJSON(s.Json,k.JsonPath) r WHERE s.Id=1;
GO
GRANT SELECT ON dbo.IFGLRegisterSpecificationEvidence TO ifgl_app;
GO
-- 15-department-section-permissions.sql
-- Application policy reference. API additionally checks authenticated role/department.
CREATE OR ALTER VIEW dbo.IFGLDepartmentSectionPermissions AS
SELECT p.Department,p.SectionName FROM (VALUES ('Monolithic','bd'),('Monolithic','water'),('Monolithic','sleeve'),('Monolithic','ccs'),('Monolithic','mechanical'),('Monolithic','chemical'),('Brick','bd'),('Brick','ap'),('Brick','wa'),('Brick','ccs'),('Brick','chemical'),('Brick','mechanical'),('Casting Flux','bd'),('Casting Flux','sleeve'),('Casting Flux','flowability')) p(Department,SectionName);
GO
GRANT SELECT ON dbo.IFGLDepartmentSectionPermissions TO ifgl_app;
GO
-- 16-login-profiles.sql
-- Login profile is stored in IFGLUsers.Json; this view never returns password material.
CREATE OR ALTER VIEW dbo.IFGLUserLoginProfiles AS
SELECT Id,LoginId,JSON_VALUE(Json,'$.displayName') AS DisplayName,Role AS RoleName,
 JSON_VALUE(Json,'$.department') AS Department,JSON_VALUE(Json,'$.loginProfile') AS LoginProfile,
 Active, g.LoginGroup,
 CASE WHEN JSON_VALUE(Json,'$.loginProfile') IS NULL THEN NULL
      WHEN g.LoginGroup=N'Admin' THEN JSON_VALUE(Json,'$.loginProfile')
      WHEN g.LoginGroup IN (N'Monolithic',N'Brick',N'Casting Flux') THEN
      CONCAT(CASE WHEN g.LoginGroup=N'Brick' THEN N'Bricks' ELSE g.LoginGroup END,N' ',JSON_VALUE(Json,'$.loginProfile'))
 END AS LoginLabel
FROM dbo.IFGLUsers
CROSS APPLY (VALUES(CASE WHEN Role IN (N'Administrator',N'Lab Head') THEN N'Admin'
 ELSE COALESCE(NULLIF(JSON_VALUE(Json,'$.department'),N''),JSON_VALUE(Json,'$.laboratory')) END)) g(LoginGroup);
GO
GRANT SELECT ON dbo.IFGLUserLoginProfiles TO ifgl_app;
GO
-- 17-specification-entry.sql
-- Apply after 16-login-profiles.sql. Reporting only. The application enforces writes.
CREATE OR ALTER VIEW dbo.IFGLSpecificationEntryAccess AS
SELECT u.Id AS UserId, u.LoginId, u.RoleName, d.Department,
       CAST(1 AS bit) AS CanCreateRevision,
       CAST(1 AS bit) AS CanImportExcel,
       CAST(CASE WHEN u.RoleName IN (N'Administrator',N'Lab Head') THEN 1 ELSE 0 END AS bit) AS CanEditOrDelete
FROM dbo.IFGLUserLoginProfiles AS u
CROSS JOIN (VALUES (N'Monolithic'),(N'Brick'),(N'Casting Flux')) AS d(Department)
WHERE u.Active=1 AND (u.RoleName IN (N'Administrator',N'Lab Head')
 OR (u.RoleName=N'Lab In Charge' AND u.LoginGroup=d.Department));
GO
GRANT SELECT ON dbo.IFGLSpecificationEntryAccess TO ifgl_app;
GO
-- 18-brick-ccs.sql
-- Brick measurements and drawing evidence as recorded at test time.
CREATE OR ALTER VIEW dbo.IFGLBrickCCS AS
SELECT b.*,
 -- Highlight only failed averages. Unassessed dimensions remain NULL.
 CAST(CASE WHEN [LengthCheck] IN (N'Undersized', N'Oversized') THEN 1 WHEN [LengthCheck] = N'Within limits' THEN 0 END AS bit) AS [LengthOutOfTolerance],
 CAST(CASE WHEN [Breadth1Check] IN (N'Undersized', N'Oversized') THEN 1 WHEN [Breadth1Check] = N'Within limits' THEN 0 END AS bit) AS [Breadth1OutOfTolerance],
 CAST(CASE WHEN [Breadth2Check] IN (N'Undersized', N'Oversized') THEN 1 WHEN [Breadth2Check] = N'Within limits' THEN 0 END AS bit) AS [Breadth2OutOfTolerance],
 CAST(CASE WHEN [DepthCheck] IN (N'Undersized', N'Oversized') THEN 1 WHEN [DepthCheck] = N'Within limits' THEN 0 END AS bit) AS [DepthOutOfTolerance]
FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.ccsRecords') WITH (
 Department nvarchar(30) '$.materialType',
 [ResultId] nvarchar(1000) '$.id',
 [TestDate] date '$.date',
 [ProductionDate] date '$.productionDate',
 [Customer] nvarchar(1000) '$.customer',
 [Product] nvarchar(1000) '$.product',
 [Quality] nvarchar(1000) '$.quality',
 [BatchNo] nvarchar(1000) '$.batch',
 [SampleNo] nvarchar(1000) '$.sampleNo',
 [DrawingId] nvarchar(1000) '$.dimensionSpecId',
 [Drawing] nvarchar(1000) '$.sizeDrawing',
 [DimensionResult] nvarchar(1000) '$.sizeDecision',
 [MeanBreadthMm] float '$.breadthAvg',
 [VolumeDm3] float '$.volumeDm3',
 [BulkDensity] float '$.densityBd',
 [WeightKg] float '$.weightKg',
 [CCSMPa] float '$.value',
 [CCSStatus] nvarchar(1000) '$.status',
 [LengthAverageMm] float '$.lengthAvg',
 [LengthStandardMm] nvarchar(1000) '$.size_lengthMm',
 [LengthCheck] nvarchar(1000) '$.sizeCheck_lengthMm',
 [Breadth1AverageMm] float '$.breadthAAvg',
 [Breadth1StandardMm] nvarchar(1000) '$.size_breadthMm',
 [Breadth1Check] nvarchar(1000) '$.sizeCheck_breadthMm',
 [Breadth2AverageMm] float '$.breadthBAvg',
 [Breadth2StandardMm] nvarchar(1000) '$.size_breadth2Mm',
 [Breadth2Check] nvarchar(1000) '$.sizeCheck_breadth2Mm',
 [DepthAverageMm] float '$.depthAvg',
 [DepthStandardMm] nvarchar(1000) '$.size_depthMm',
 [DepthCheck] nvarchar(1000) '$.sizeCheck_depthMm',
 [LengthReading1] float '$.length1',
 [LengthReading2] float '$.length2',
 [LengthReading3] float '$.length3',
 [Breadth1Reading1] float '$.breadthA1',
 [Breadth1Reading2] float '$.breadthA2',
 [Breadth1Reading3] float '$.breadthA3',
 [Breadth2Reading1] float '$.breadthB1',
 [Breadth2Reading2] float '$.breadthB2',
 [Breadth2Reading3] float '$.breadthB3',
 [DepthReading1] float '$.depth1',
 [DepthReading2] float '$.depth2',
 [DepthReading3] float '$.depth3',
 DrawingLimits nvarchar(max) '$.sizeSnapshot' AS JSON
) b WHERE s.Id=1 AND b.Department=N'Brick';
GO
CREATE OR ALTER VIEW dbo.IFGLBrickCCSOverview AS
SELECT Department,
 [ResultId],
 [TestDate],
 [ProductionDate],
 [Customer],
 [Product],
 [Quality],
 [BatchNo],
 [SampleNo],
 [DrawingId],
 [Drawing],
 COALESCE(DimensionResult,N'Not assessed') AS DimensionResult,
 [MeanBreadthMm],
 [VolumeDm3],
 [BulkDensity],
 [WeightKg],
 [CCSMPa],
 [CCSStatus],
 [LengthAverageMm],
 [LengthStandardMm],
 [LengthCheck],
 [Breadth1AverageMm],
 [Breadth1StandardMm],
 [Breadth1Check],
 [Breadth2AverageMm],
 [Breadth2StandardMm],
 [Breadth2Check],
 [DepthAverageMm],
 [DepthStandardMm],
 [DepthCheck],
 [LengthOutOfTolerance], [Breadth1OutOfTolerance],
 [Breadth2OutOfTolerance], [DepthOutOfTolerance]
FROM dbo.IFGLBrickCCS;
GO
GRANT SELECT ON dbo.IFGLBrickCCS TO ifgl_app;
GRANT SELECT ON dbo.IFGLBrickCCSOverview TO ifgl_app;
GO
-- 19-register-reporting.sql
-- Run after 01-18, or on a database already at 18. Views only.
-- Missing register identifies pre-split Inprocess history.
CREATE OR ALTER VIEW dbo.IFGLTestResults AS
SELECT CASE COALESCE(JSON_VALUE(Json,'$.register'),N'inprocess') WHEN N'inprocess' THEN N'Inprocess' WHEN N'finished' THEN N'Finished Goods' ELSE N'Unknown' END AS RegisterName, JSON_VALUE(Json,'$.materialType') AS Department, Id,OwnerId,Batch,Specimen,Status,TestDate,Version,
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
CREATE OR ALTER VIEW dbo.IFGLWaterResults AS
SELECT w.*, CASE COALESCE(w.RegisterCode,N'inprocess') WHEN N'inprocess' THEN N'Inprocess' WHEN N'finished' THEN N'Finished Goods' ELSE N'Unknown' END AS RegisterName FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.waterRecords') WITH
(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',RegisterCode nvarchar(32) '$.register',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',BatchNo nvarchar(100) '$.sample',FlowLslMm float '$.flowLslMm',FlowUslMm float '$.flowUslMm',FlowDiameterMm float '$.flowDiameterMm',WaterLSLPercent float '$.waterLslPercent',WaterUSLPercent float '$.waterUslPercent',WaterPercent float '$.waterPercent',WaterStatus nvarchar(30) '$.waterStatus',MeasurementType nvarchar(20) '$.measurementType',Status nvarchar(30) '$.status',EnteredBy nvarchar(100) '$.enteredBy') w WHERE s.Id=1 AND w.MeasurementType='flow';
GO
CREATE OR ALTER VIEW dbo.IFGLPropertyRegisters AS
SELECT source.Kind,r.*, CASE COALESCE(r.RegisterCode,N'inprocess') WHEN N'inprocess' THEN N'Inprocess' WHEN N'finished' THEN N'Finished Goods' ELSE N'Unknown' END AS RegisterName FROM dbo.IFGLState s CROSS APPLY(VALUES('BD','$.bdRecords'),('AP','$.apRecords'),('CCS','$.ccsRecords')) source(Kind,JsonPath)
CROSS APPLY OPENJSON(s.Json,source.JsonPath) WITH(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',RegisterCode nvarchar(32) '$.register',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',QualityGrade nvarchar(100) '$.quality',BatchNo nvarchar(100) '$.batch',SampleNo nvarchar(100) '$.sampleNo',DryWeightG float '$.d',SuspendedWeightG float '$.w',SaturatedWeightG float '$.s',WaterAbsorptionPercent float '$.wa',WaterAbsorptionUSL float '$.waUsl',WaterAbsorptionLSL float '$.waLsl',WaterAbsorptionStatus nvarchar(40) '$.waStatus',BDStatus nvarchar(40) '$.bdStatus',LSL float '$.lsl',USL float '$.usl',Result float '$.value',Length1Mm float '$.length1',Length2Mm float '$.length2',Length3Mm float '$.length3',LengthAverageMm float '$.lengthAvg',Breadth1Mm float '$.breadth1',Breadth2Mm float '$.breadth2',Breadth3Mm float '$.breadth3',BreadthAverageMm float '$.breadthAvg',Depth1Mm float '$.depth1',Depth2Mm float '$.depth2',Depth3Mm float '$.depth3',DepthAverageMm float '$.depthAvg',VolumeDm3 float '$.volumeDm3',DensityBd float '$.densityBd',WeightKg float '$.weightKg',BDSourceId nvarchar(100) '$.bdSourceId',BDMatchStatus nvarchar(100) '$.bdMatchStatus',Status nvarchar(30) '$.status',EnteredBy nvarchar(100) '$.enteredBy') r WHERE s.Id=1;
GO
CREATE OR ALTER VIEW dbo.IFGLCastingFluxResults AS
SELECT * FROM dbo.IFGLPropertyRegisters WHERE MaterialType=N'Casting Flux';
GO
CREATE OR ALTER VIEW dbo.IFGLChemicalAnalysis AS
SELECT r.*, CASE COALESCE(r.RegisterCode,N'inprocess') WHEN N'inprocess' THEN N'Inprocess' WHEN N'finished' THEN N'Finished Goods' ELSE N'Unknown' END AS RegisterName FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.chemicalRecords') WITH
(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',RegisterCode nvarchar(32) '$.register',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',QualityGrade nvarchar(100) '$.quality',BatchNo nvarchar(100) '$.batch',SampleNo nvarchar(100) '$.sampleNo',[Na2OPercent] float '$.Na2O',[MgOPercent] float '$.MgO',[Al2O3Percent] float '$.Al2O3',[SiO2Percent] float '$.SiO2',[P2O5Percent] float '$.P2O5',[SO3Percent] float '$.SO3',[K2OPercent] float '$.K2O',[CaOPercent] float '$.CaO',[TiO2Percent] float '$.TiO2',[V2O5Percent] float '$.V2O5',[Cr2O3Percent] float '$.Cr2O3',[NiOPercent] float '$.NiO',[CuOPercent] float '$.CuO',[ZnOPercent] float '$.ZnO',[SrOPercent] float '$.SrO',[ZrO2Percent] float '$.ZrO2',[BaOPercent] float '$.BaO',[HfO2Percent] float '$.HfO2',[PbOPercent] float '$.PbO',[Mn2O3Percent] float '$.Mn2O3',[FPercent] float '$.F',TotalLOIPercent float '$.totalLoi',EnteredBy nvarchar(100) '$.enteredBy',CreatedAt nvarchar(40) '$.createdAt') r WHERE s.Id=1;
GO
CREATE OR ALTER VIEW dbo.IFGLSleeveAnalysis AS
SELECT r.*, CASE COALESCE(r.RegisterCode,N'inprocess') WHEN N'inprocess' THEN N'Inprocess' WHEN N'finished' THEN N'Finished Goods' ELSE N'Unknown' END AS RegisterName FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.sleeveRecords') WITH
(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',RegisterCode nvarchar(32) '$.register',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',QualityGrade nvarchar(100) '$.quality',BatchNo nvarchar(100) '$.batch',SampleNo nvarchar(100) '$.sampleNo',[plus600micron] float '$.plus600micron',[plus500micron] float '$.plus500micron',[plus400micron] float '$.plus400micron',[plus250micron] float '$.plus250micron',[plus125micron] float '$.plus125micron',[minus125micron] float '$.minus125micron',[plus5] float '$.plus5',[plus3] float '$.plus3',[plus2] float '$.plus2',[sieveSum123] float '$.sieveSum123',[plus1] float '$.plus1',[plus05] float '$.plus05',[plus025] float '$.plus025',[plus0212] float '$.plus0212',[plus02] float '$.plus02',[plus015] float '$.plus015',[plus009] float '$.plus009',[plus0075] float '$.plus0075',[minus0075] float '$.minus0075',[sieveSum075] float '$.sieveSum075',[plus0063] float '$.plus0063',[minus0063] float '$.minus0063',EnteredBy nvarchar(100) '$.enteredBy',CreatedAt nvarchar(40) '$.createdAt') r WHERE s.Id=1;
GO
CREATE OR ALTER VIEW dbo.IFGLMechanicalProperty AS
SELECT r.*, CASE COALESCE(r.RegisterCode,N'inprocess') WHEN N'inprocess' THEN N'Inprocess' WHEN N'finished' THEN N'Finished Goods' ELSE N'Unknown' END AS RegisterName,CAST(110 AS int) AS TestTemperatureC,CAST(16 AS int) AS DurationHours,CAST(1450 AS int) AS PLCTemperatureC,CAST(2 AS int) AS PLCDurationHours FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.mechanicalRecords') WITH
(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',RegisterCode nvarchar(32) '$.register',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',QualityGrade nvarchar(100) '$.quality',BatchNo nvarchar(100) '$.batch',SampleNo nvarchar(100) '$.sampleNo',MOR_USL_KgPerCm2 float '$.usl',MOR_LSL_KgPerCm2 float '$.lsl',MOR_110C_16Hours_KgPerCm2 float '$.value',PLC_USL_Percent float '$.plcUsl',PLC_LSL_Percent float '$.plcLsl',PLC_1450C_2Hours_Percent float '$.plcValue',MORStatus nvarchar(30) '$.morStatus',PLCStatus nvarchar(30) '$.plcStatus',Status nvarchar(30) '$.status',EnteredBy nvarchar(100) '$.enteredBy') r WHERE s.Id=1;
GO
CREATE OR ALTER VIEW dbo.IFGLFluxFlowability AS
SELECT r.*, CASE COALESCE(r.RegisterCode,N'inprocess') WHEN N'inprocess' THEN N'Inprocess' WHEN N'finished' THEN N'Finished Goods' ELSE N'Unknown' END AS RegisterName FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.flowabilityRecords') WITH
(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',RegisterCode nvarchar(32) '$.register',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',ProductType nvarchar(100) '$.productType',BatchNo nvarchar(100) '$.batch',SampleNo nvarchar(100) '$.sampleNo',FlowabilityUSL float '$.flowabilityUsl',FlowabilityLSL float '$.flowabilityLsl',Flowability float '$.flowability',BasicityUSL float '$.basicityUsl',BasicityLSL float '$.basicityLsl',Basicity float '$.basicity',FlowabilityStatus nvarchar(40) '$.flowabilityStatus',BasicityStatus nvarchar(40) '$.basicityStatus',Status nvarchar(40) '$.status',EnteredBy nvarchar(100) '$.enteredBy',CreatedAt nvarchar(40) '$.createdAt') r WHERE s.Id=1 AND r.MaterialType='Casting Flux';
GO
CREATE OR ALTER VIEW dbo.IFGLRegisterSpecificationEvidence AS
SELECT k.Kind,CASE COALESCE(JSON_VALUE(r.value,'$.register'),N'inprocess') WHEN N'inprocess' THEN N'Inprocess' WHEN N'finished' THEN N'Finished Goods' ELSE N'Unknown' END AS RegisterName,JSON_VALUE(r.value,'$.id') AS ResultId,JSON_VALUE(r.value,'$.materialType') AS Department,JSON_VALUE(r.value,'$.customer') AS Customer,JSON_VALUE(r.value,'$.product') AS Product,JSON_VALUE(r.value,'$.quality') AS Quality,JSON_VALUE(r.value,'$.specificationId') AS SpecificationId,JSON_VALUE(r.value,'$.specificationSnapshot.revision') AS RevisionNo,JSON_QUERY(r.value,'$.specificationSnapshot') AS SpecificationSnapshot,JSON_VALUE(r.value,'$.status') AS Status FROM dbo.IFGLState s CROSS APPLY(VALUES('BD','$.bdRecords'),('AP','$.apRecords'),('CCS','$.ccsRecords'),('Chemical','$.chemicalRecords'),('Sleeve','$.sleeveRecords'),('Mechanical','$.mechanicalRecords'),('Flowability','$.flowabilityRecords'),('WaterFlow','$.waterRecords')) k(Kind,JsonPath) CROSS APPLY OPENJSON(s.Json,k.JsonPath) r WHERE s.Id=1;
GO
CREATE OR ALTER VIEW dbo.IFGLBrickCCS AS
SELECT b.*, CASE COALESCE(b.RegisterCode,N'inprocess') WHEN N'inprocess' THEN N'Inprocess' WHEN N'finished' THEN N'Finished Goods' ELSE N'Unknown' END AS RegisterName,
 -- Highlight only failed averages. Unassessed dimensions remain NULL.
 CAST(CASE WHEN [LengthCheck] IN (N'Undersized', N'Oversized') THEN 1 WHEN [LengthCheck] = N'Within limits' THEN 0 END AS bit) AS [LengthOutOfTolerance],
 CAST(CASE WHEN [Breadth1Check] IN (N'Undersized', N'Oversized') THEN 1 WHEN [Breadth1Check] = N'Within limits' THEN 0 END AS bit) AS [Breadth1OutOfTolerance],
 CAST(CASE WHEN [Breadth2Check] IN (N'Undersized', N'Oversized') THEN 1 WHEN [Breadth2Check] = N'Within limits' THEN 0 END AS bit) AS [Breadth2OutOfTolerance],
 CAST(CASE WHEN [DepthCheck] IN (N'Undersized', N'Oversized') THEN 1 WHEN [DepthCheck] = N'Within limits' THEN 0 END AS bit) AS [DepthOutOfTolerance]
FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.ccsRecords') WITH (
 Department nvarchar(30) '$.materialType',RegisterCode nvarchar(32) '$.register',
 [ResultId] nvarchar(1000) '$.id',
 [TestDate] date '$.date',
 [ProductionDate] date '$.productionDate',
 [Customer] nvarchar(1000) '$.customer',
 [Product] nvarchar(1000) '$.product',
 [Quality] nvarchar(1000) '$.quality',
 [BatchNo] nvarchar(1000) '$.batch',
 [SampleNo] nvarchar(1000) '$.sampleNo',
 [DrawingId] nvarchar(1000) '$.dimensionSpecId',
 [Drawing] nvarchar(1000) '$.sizeDrawing',
 [DimensionResult] nvarchar(1000) '$.sizeDecision',
 [MeanBreadthMm] float '$.breadthAvg',
 [VolumeDm3] float '$.volumeDm3',
 [BulkDensity] float '$.densityBd',
 [WeightKg] float '$.weightKg',
 [CCSMPa] float '$.value',
 [CCSStatus] nvarchar(1000) '$.status',
 [LengthAverageMm] float '$.lengthAvg',
 [LengthStandardMm] nvarchar(1000) '$.size_lengthMm',
 [LengthCheck] nvarchar(1000) '$.sizeCheck_lengthMm',
 [Breadth1AverageMm] float '$.breadthAAvg',
 [Breadth1StandardMm] nvarchar(1000) '$.size_breadthMm',
 [Breadth1Check] nvarchar(1000) '$.sizeCheck_breadthMm',
 [Breadth2AverageMm] float '$.breadthBAvg',
 [Breadth2StandardMm] nvarchar(1000) '$.size_breadth2Mm',
 [Breadth2Check] nvarchar(1000) '$.sizeCheck_breadth2Mm',
 [DepthAverageMm] float '$.depthAvg',
 [DepthStandardMm] nvarchar(1000) '$.size_depthMm',
 [DepthCheck] nvarchar(1000) '$.sizeCheck_depthMm',
 [LengthReading1] float '$.length1',
 [LengthReading2] float '$.length2',
 [LengthReading3] float '$.length3',
 [Breadth1Reading1] float '$.breadthA1',
 [Breadth1Reading2] float '$.breadthA2',
 [Breadth1Reading3] float '$.breadthA3',
 [Breadth2Reading1] float '$.breadthB1',
 [Breadth2Reading2] float '$.breadthB2',
 [Breadth2Reading3] float '$.breadthB3',
 [DepthReading1] float '$.depth1',
 [DepthReading2] float '$.depth2',
 [DepthReading3] float '$.depth3',
 DrawingLimits nvarchar(max) '$.sizeSnapshot' AS JSON
) b WHERE s.Id=1 AND b.Department=N'Brick';
GO
CREATE OR ALTER VIEW dbo.IFGLBrickCCSOverview AS
SELECT Department, RegisterName,
 [ResultId],
 [TestDate],
 [ProductionDate],
 [Customer],
 [Product],
 [Quality],
 [BatchNo],
 [SampleNo],
 [DrawingId],
 [Drawing],
 COALESCE(DimensionResult,N'Not assessed') AS DimensionResult,
 [MeanBreadthMm],
 [VolumeDm3],
 [BulkDensity],
 [WeightKg],
 [CCSMPa],
 [CCSStatus],
 [LengthAverageMm],
 [LengthStandardMm],
 [LengthCheck],
 [Breadth1AverageMm],
 [Breadth1StandardMm],
 [Breadth1Check],
 [Breadth2AverageMm],
 [Breadth2StandardMm],
 [Breadth2Check],
 [DepthAverageMm],
 [DepthStandardMm],
 [DepthCheck],
 [LengthOutOfTolerance], [Breadth1OutOfTolerance],
 [Breadth2OutOfTolerance], [DepthOutOfTolerance]
FROM dbo.IFGLBrickCCS;
GO
CREATE OR ALTER VIEW dbo.Lab_Test_Results AS SELECT * FROM dbo.IFGLTestResults;
GO
CREATE OR ALTER VIEW dbo.IFGLRegisterAudit AS
SELECT Seq,Id,JSON_VALUE(Json,'$.department') AS Department,
 CASE COALESCE(JSON_VALUE(Json,'$.register'),N'inprocess') WHEN N'inprocess' THEN N'Inprocess' WHEN N'finished' THEN N'Finished Goods' ELSE N'Unknown' END AS RegisterName,Json AS EventJson
FROM dbo.IFGLAuditEvents WHERE Category=N'lab';
GO
GRANT SELECT ON dbo.IFGLRegisterAudit TO ifgl_app;
GO
-- 20-register-specifications.sql
-- Apply after 19. Existing specification lists belong to Inprocess.
CREATE OR ALTER VIEW dbo.IFGLDepartmentSpecifications AS
SELECT c.Department,s.value AS SpecificationJson,N'Inprocess' AS RegisterName
FROM dbo.IFGLDepartmentConfiguration c CROSS APPLY OPENJSON(c.ConfigurationJson,'$.specifications') s
UNION ALL
SELECT c.Department,s.value,N'Finished Goods'
FROM dbo.IFGLDepartmentConfiguration c CROSS APPLY OPENJSON(c.ConfigurationJson,'$.finishedSpecifications') s;
GO
-- Apply after 11-department-workspaces.sql. Existing metadata remains NULL.
CREATE OR ALTER VIEW dbo.IFGLSpecificationRevisions AS
SELECT d.Department,d.RegisterName,p.* FROM dbo.IFGLDepartmentSpecifications d CROSS APPLY OPENJSON(d.SpecificationJson) WITH(Id nvarchar(100) '$.id',Customer nvarchar(100) '$.customer',Product nvarchar(100) '$.product',Quality nvarchar(100) '$.quality',RevisionDate date '$.revisionDate',RevisionNo nvarchar(100) '$.revision',ReasonForRevision nvarchar(1000) '$.revisionReason',SourceReference nvarchar(300) '$.reference',LimitsJson nvarchar(max) '$.limits' AS JSON) p;
GO
CREATE OR ALTER VIEW dbo.IFGLSpecificationLimits AS
SELECT s.Department,s.RegisterName,s.Id,s.Customer,s.Product,s.Quality,s.RevisionDate,s.RevisionNo,s.ReasonForRevision,l.[key] AS Property,TRY_CONVERT(float,JSON_VALUE(l.value,'$.min')) AS LSL,TRY_CONVERT(float,JSON_VALUE(l.value,'$.max')) AS USL FROM dbo.IFGLSpecificationRevisions s CROSS APPLY OPENJSON(s.LimitsJson) l;
GO
GRANT SELECT ON dbo.IFGLSpecificationRevisions TO ifgl_app;
GRANT SELECT ON dbo.IFGLSpecificationLimits TO ifgl_app;
GO
-- 21-brick-register-drawings.sql
-- Apply after script 20. Existing Brick drawings remain in Inprocess.
CREATE OR ALTER VIEW dbo.IFGLDepartmentDrawings AS
SELECT c.Department,d.value AS DrawingJson,
 CASE WHEN c.Department=N'Brick' THEN N'Inprocess' ELSE N'Shared' END AS RegisterName
FROM dbo.IFGLDepartmentConfiguration c CROSS APPLY OPENJSON(c.ConfigurationJson,'$.brickSpecifications') d
UNION ALL
SELECT c.Department,d.value,N'Finished Goods'
FROM dbo.IFGLDepartmentConfiguration c CROSS APPLY OPENJSON(c.ConfigurationJson,'$.finishedBrickSpecifications') d
WHERE c.Department=N'Brick';
GO
GRANT SELECT ON dbo.IFGLDepartmentDrawings TO ifgl_app;
GO
-- 22-casting-flux-drawings.sql
-- Apply after script 21. Existing Casting Flux drawings remain in Inprocess.
CREATE OR ALTER VIEW dbo.IFGLDepartmentDrawings AS
SELECT c.Department,d.value AS DrawingJson,
 CASE WHEN c.Department IN (N'Brick',N'Casting Flux') THEN N'Inprocess' ELSE N'Shared' END AS RegisterName
FROM dbo.IFGLDepartmentConfiguration c CROSS APPLY OPENJSON(c.ConfigurationJson,'$.brickSpecifications') d
UNION ALL
SELECT c.Department,d.value,N'Finished Goods'
FROM dbo.IFGLDepartmentConfiguration c CROSS APPLY OPENJSON(c.ConfigurationJson,'$.finishedBrickSpecifications') d
WHERE c.Department IN (N'Brick',N'Casting Flux');
GO
GRANT SELECT ON dbo.IFGLDepartmentDrawings TO ifgl_app;
GO

-- Application policy reference. API additionally checks authenticated role/department.
CREATE OR ALTER VIEW dbo.IFGLDepartmentSectionPermissions AS
SELECT p.Department,p.SectionName FROM (VALUES ('Monolithic','bd'),('Monolithic','water'),('Monolithic','sleeve'),('Monolithic','ccs'),('Monolithic','mechanical'),('Monolithic','chemical'),('Brick','bd'),('Brick','ap'),('Brick','wa'),('Brick','ccs'),('Brick','chemical'),('Brick','mechanical'),('Casting Flux','bd'),('Casting Flux','sleeve'),('Casting Flux','flowability'),('Casting Flux','brickdimensions'),('Brick','brickdimensions')) p(Department,SectionName);
GO
GRANT SELECT ON dbo.IFGLDepartmentSectionPermissions TO ifgl_app;
GO
-- 23-register-scope.sql
SET XACT_ABORT ON;
BEGIN TRANSACTION;
DECLARE @old sysname;
SELECT @old=name FROM sys.check_constraints
WHERE parent_object_id=OBJECT_ID('dbo.IFGLMasters')
AND parent_column_id=COLUMNPROPERTY(OBJECT_ID('dbo.IFGLMasters'),'Kind','ColumnId')
AND definition LIKE '%customers%' AND definition LIKE '%products%' AND definition LIKE '%qualities%' AND definition NOT LIKE '%productTypes%';
IF @old IS NOT NULL
BEGIN
 DECLARE @ddl nvarchar(500)=N'ALTER TABLE dbo.IFGLMasters DROP CONSTRAINT '+QUOTENAME(@old);
 EXEC sys.sp_executesql @ddl;
 ALTER TABLE dbo.IFGLMasters WITH CHECK ADD CONSTRAINT CK_IFGLMasters_Kind CHECK(Kind IN(N'customers',N'products',N'qualities',N'productTypes'));
END;
IF COL_LENGTH('dbo.IFGLTests','ScopeDepartment') IS NULL
 ALTER TABLE dbo.IFGLTests ADD ScopeDepartment AS CONVERT(nvarchar(32),COALESCE(JSON_VALUE(Json,'$.materialType'),N'')) PERSISTED;
IF COL_LENGTH('dbo.IFGLTests','ScopeRegister') IS NULL
 ALTER TABLE dbo.IFGLTests ADD ScopeRegister AS CONVERT(nvarchar(32),COALESCE(JSON_VALUE(Json,'$.register'),N'inprocess')) PERSISTED;
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.IFGLTests') AND name='UX_IFGLTests_Scope')
 EXEC(N'CREATE UNIQUE INDEX UX_IFGLTests_Scope ON dbo.IFGLTests(ScopeDepartment,ScopeRegister,Batch,Specimen)');
IF OBJECT_ID('dbo.UQ_IFGLTests_BatchSpecimen','UQ') IS NOT NULL
 ALTER TABLE dbo.IFGLTests DROP CONSTRAINT UQ_IFGLTests_BatchSpecimen;
COMMIT;
GO
-- 24-monolithic-bd-ccs.sql
-- Apply after 23. Reporting views only. No historical rows are modified.
CREATE OR ALTER VIEW dbo.IFGLMonolithicBD AS
SELECT r.*, r.DryWeightG AS DryMassG,
 COALESCE(b.LengthMm,a.L) AS MeanLengthMm,COALESCE(b.BreadthMm,a.B) AS MeanBreadthMm,COALESCE(b.DepthMm,a.D) AS MeanDepthMm,
 v.Volume AS CalculatedVolumeDm3,
 v.WeightKg/NULLIF(v.Volume,0) AS CalculatedBD,
 COALESCE(v.WeightKg/NULLIF(v.Volume,0),r.Result) AS BulkDensityGPerCm3,
 v.WeightKg AS SampleWeightKg,b.Breadth01Mm,b.Breadth02Mm
FROM dbo.IFGLPropertyRegisters r
LEFT JOIN (
 SELECT x.Id,x.WeightKg,x.LengthMm,x.Breadth01Mm,x.Breadth02Mm,x.DepthMm,
  COALESCE(NULLIF(x.SingleBreadthMm,0), CASE WHEN x.Breadth01Mm>0 AND x.Breadth02Mm>0 THEN (x.Breadth01Mm+x.Breadth02Mm)/2.0 END) AS BreadthMm
 FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.bdRecords') WITH (
  Id nvarchar(100) '$.id',MaterialType nvarchar(40) '$.materialType',WeightKg float '$.brickWeightKg',
  LengthMm float '$.lengthMm',Breadth01Mm float '$.breadth1Mm',Breadth02Mm float '$.breadth2Mm',DepthMm float '$.depthMm',SingleBreadthMm float '$.breadthMm'
 ) x
 WHERE s.Id=1 AND x.MaterialType=N'Monolithic' AND x.WeightKg>0
) b ON b.Id=r.Id
CROSS APPLY (SELECT
 CASE WHEN Length1Mm>0 AND Length2Mm>0 AND Length3Mm>0 THEN (Length1Mm+Length2Mm+Length3Mm)/3.0 END,
 CASE WHEN Breadth1Mm>0 AND Breadth2Mm>0 AND Breadth3Mm>0 THEN (Breadth1Mm+Breadth2Mm+Breadth3Mm)/3.0 END,
 CASE WHEN Depth1Mm>0 AND Depth2Mm>0 AND Depth3Mm>0 THEN (Depth1Mm+Depth2Mm+Depth3Mm)/3.0 END
) a(L,B,D)
CROSS APPLY (SELECT
 CASE WHEN b.Id IS NOT NULL THEN b.LengthMm*b.BreadthMm*b.DepthMm/1000000.0 ELSE a.L*a.B*a.D/1000000.0 END,
 COALESCE(b.WeightKg,r.DryWeightG/1000.0)
) v(Volume,WeightKg)
WHERE r.Kind='BD' AND r.MaterialType=N'Monolithic';
GO
CREATE OR ALTER VIEW dbo.IFGLMonolithicCCS AS
SELECT c.*, c.Result AS CCSMPa,b.DryMassG,b.MeanLengthMm,b.MeanBreadthMm,b.MeanDepthMm,
 COALESCE(b.VolumeDm3,c.VolumeDm3) AS SampleVolumeDm3,
 COALESCE(b.Result,c.DensityBd) AS SampleBD,
 COALESCE(b.SampleWeightKg,c.WeightKg) AS SampleWeightKg,
 CASE WHEN b.Id IS NOT NULL THEN N'BD linked' WHEN c.Length1Mm IS NOT NULL THEN N'Legacy CCS' ELSE N'Check BD link' END AS VolumeSource
FROM dbo.IFGLPropertyRegisters c
LEFT JOIN dbo.IFGLMonolithicBD b ON b.Id=c.BDSourceId
 AND COALESCE(b.RegisterCode,N'inprocess')=COALESCE(c.RegisterCode,N'inprocess')
 AND b.TestDate=c.TestDate AND b.ProductionDate=c.ProductionDate
 AND LOWER(TRIM(b.Customer))=LOWER(TRIM(c.Customer))
 AND LOWER(TRIM(b.BatchNo))=LOWER(TRIM(c.BatchNo))
 AND LOWER(TRIM(b.SampleNo))=LOWER(TRIM(c.SampleNo))
 AND b.VolumeDm3>0 AND c.Length1Mm IS NULL
WHERE c.Kind='CCS' AND c.MaterialType=N'Monolithic';
GO
GRANT SELECT ON dbo.IFGLMonolithicBD TO ifgl_app;
GRANT SELECT ON dbo.IFGLMonolithicCCS TO ifgl_app;
GO
-- 25-monolithic-ccs-strength.sql
-- Apply after 24. Preserve legacy measurements and report the new peak-load calculation.
CREATE OR ALTER VIEW dbo.IFGLMonolithicCCS AS
SELECT c.*, c.Result AS CCSMPa,b.DryMassG,b.MeanLengthMm,b.MeanBreadthMm,b.MeanDepthMm,
 COALESCE(b.VolumeDm3,c.VolumeDm3) AS SampleVolumeDm3,
 COALESCE(b.Result,c.DensityBd) AS SampleBD,
 COALESCE(b.SampleWeightKg,c.WeightKg) AS SampleWeightKg,
 CASE WHEN b.Id IS NOT NULL THEN N'BD linked' WHEN c.Length1Mm IS NOT NULL THEN N'Legacy CCS' ELSE N'Check BD link' END AS VolumeSource,
 x.PeakLoadKN,x.Original1Cm,x.Original2Cm,x.Original3Cm,x.Final1Cm,x.Final2Cm,x.Final3Cm,
 m.OriginalCm AS OriginalLengthAvgCm,m.FinalCm AS FinalLengthAvgCm,m.WidthCm AS BDBreadthCm,
 a.AreaCm2 AS LoadedAreaCm2,x.StoredKgCm2 AS CCSKgPerCm2,
 CASE WHEN x.PeakLoadKN>0 THEN x.PeakLoadKN*101.97/NULLIF(a.AreaCm2,0) END AS CalculatedCCSKgPerCm2,
 CASE WHEN x.PeakLoadKN>0 THEN x.PeakLoadKN*10.0/NULLIF(a.AreaCm2,0) END AS CalculatedCCSMPa
FROM dbo.IFGLPropertyRegisters c
LEFT JOIN dbo.IFGLMonolithicBD b ON b.Id=c.BDSourceId
 AND COALESCE(b.RegisterCode,N'inprocess')=COALESCE(c.RegisterCode,N'inprocess')
 AND b.TestDate=c.TestDate AND b.ProductionDate=c.ProductionDate
 AND LOWER(TRIM(b.Customer))=LOWER(TRIM(c.Customer))
 AND LOWER(TRIM(b.BatchNo))=LOWER(TRIM(c.BatchNo))
 AND LOWER(TRIM(b.SampleNo))=LOWER(TRIM(c.SampleNo))
 AND b.VolumeDm3>0 AND c.Length1Mm IS NULL
LEFT JOIN (
 SELECT r.* FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.ccsRecords') WITH(
  Id nvarchar(100) '$.id', Dept nvarchar(20) '$.materialType', Reg nvarchar(32) '$.register',
  PeakLoadKN float '$.peakLoadKn',Original1Cm float '$.ccsOriginal1',Original2Cm float '$.ccsOriginal2',
  Original3Cm float '$.ccsOriginal3',Final1Cm float '$.ccsFinal1',Final2Cm float '$.ccsFinal2',
  Final3Cm float '$.ccsFinal3',SavedWidthCm float '$.bdBreadthCm',StoredKgCm2 float '$.ccsKgCm2'
 ) r WHERE s.Id=1 AND r.Dept=N'Monolithic'
) x ON x.Id=c.Id AND COALESCE(x.Reg,N'inprocess')=COALESCE(c.RegisterCode,N'inprocess')
CROSS APPLY (SELECT
 CASE WHEN x.Original1Cm>0 AND x.Original2Cm>0 AND x.Original3Cm>0 THEN (x.Original1Cm+x.Original2Cm+x.Original3Cm)/3.0 END,
 CASE WHEN x.Final1Cm>0 AND x.Final2Cm>0 AND x.Final3Cm>0 THEN (x.Final1Cm+x.Final2Cm+x.Final3Cm)/3.0 END,
 COALESCE(x.SavedWidthCm,b.MeanBreadthMm/10.0)
) m(OriginalCm,FinalCm,WidthCm)
CROSS APPLY (SELECT CASE WHEN m.WidthCm>0 THEN m.OriginalCm*m.WidthCm END) a(AreaCm2)
WHERE c.Kind='CCS' AND c.MaterialType=N'Monolithic';
GO
GRANT SELECT ON dbo.IFGLMonolithicBD TO ifgl_app;
GRANT SELECT ON dbo.IFGLMonolithicCCS TO ifgl_app;
GO
-- 26-brick-green-rejection.sql
-- Release 26. Reporting only. No historical records are changed.
CREATE OR ALTER VIEW dbo.IFGLBrickGreenRejection AS
SELECT g.Id,g.ProductionDate,g.Press,g.Quality,g.BrickShape,g.UnitWeightKg,
 (g.produced) AS ProductionPieces, (g.produced)*g.UnitWeightKg/1000.0 AS ProductionMT,
 (g.corner) AS CornerBreakPieces, (g.corner)*g.UnitWeightKg/1000.0 AS CornerBreakMT,
 (g.segmented) AS SegmentedPieces, (g.segmented)*g.UnitWeightKg/1000.0 AS SegmentedMT,
 (g.crack) AS CrackPieces, (g.crack)*g.UnitWeightKg/1000.0 AS CrackMT,
 (g.lamination) AS LaminationPieces, (g.lamination)*g.UnitWeightKg/1000.0 AS LaminationMT,
 (g.laboratory) AS LaboratoryPieces, (g.laboratory)*g.UnitWeightKg/1000.0 AS LaboratoryMT,
 (g.rag) AS RagPieces, (g.rag)*g.UnitWeightKg/1000.0 AS RagMT,
 (g.others) AS OthersPieces, (g.others)*g.UnitWeightKg/1000.0 AS OthersMT,
 (r.Rejected) AS RejectedPieces, (r.Rejected)*g.UnitWeightKg/1000.0 AS RejectedMT,
 (g.produced-r.Rejected) AS OKPieces, (g.produced-r.Rejected)*g.UnitWeightKg/1000.0 AS OKMT,
 g.EnteredBy,g.CreatedAt
FROM dbo.IFGLState s
CROSS APPLY OPENJSON(s.Json,'$.greenEntries') WITH(
 Id nvarchar(100) '$.id', Department nvarchar(32) '$.materialType', RegisterCode nvarchar(32) '$.register',
 ProductionDate date '$.date', Press nvarchar(100) '$.press', Quality nvarchar(100) '$.quality',
 BrickShape nvarchar(100) '$.shape', UnitWeightKg decimal(18,9) '$.unitKg',
 produced bigint '$.produced', corner bigint '$.corner', segmented bigint '$.segmented', crack bigint '$.crack', lamination bigint '$.lamination', laboratory bigint '$.laboratory', rag bigint '$.rag', others bigint '$.others',
 EnteredBy nvarchar(100) '$.enteredBy', CreatedAt datetimeoffset '$.createdAt'
) g
CROSS APPLY (SELECT g.corner+g.segmented+g.crack+g.lamination+g.laboratory+g.rag+g.others AS Rejected) r
WHERE s.Id=1 AND g.Department=N'Brick' AND COALESCE(g.RegisterCode,N'inprocess')=N'inprocess';
GO
CREATE OR ALTER VIEW dbo.IFGLBrickGreenTotals AS
SELECT COUNT_BIG(*) AS EntryCount,
 COALESCE(SUM(ProductionPieces),0) AS TotalProductionPieces,
 COALESCE(SUM(ProductionMT),0) AS TotalProductionMT,
 COALESCE(SUM(RejectedPieces),0) AS TotalRejectedPieces,
 COALESCE(SUM(RejectedMT),0) AS TotalRejectedMT,
 COALESCE(SUM(OKPieces),0) AS TotalOKPieces,
 COALESCE(SUM(OKMT),0) AS TotalOKMT
FROM dbo.IFGLBrickGreenRejection;
GO
CREATE OR ALTER VIEW dbo.IFGLRegisterSectionPermissions AS
SELECT p.Department,r.RegisterCode,p.SectionName FROM dbo.IFGLDepartmentSectionPermissions p
CROSS JOIN (VALUES(N'inprocess'),(N'finished')) r(RegisterCode)
UNION ALL SELECT N'Brick',N'inprocess',N'green';
GO
GRANT SELECT ON dbo.IFGLBrickGreenRejection TO ifgl_app;
GRANT SELECT ON dbo.IFGLBrickGreenTotals TO ifgl_app;
GRANT SELECT ON dbo.IFGLRegisterSectionPermissions TO ifgl_app;
GO
-- 27-brick-tempered-press.sql
-- Release 27. Apply after 26. Views only, with no changes to stored records.
CREATE OR ALTER VIEW dbo.IFGLDepartmentMasters AS
SELECT c.Department,m.[key] AS MasterKind,v.value AS MasterValue
FROM dbo.IFGLDepartmentConfiguration c CROSS APPLY OPENJSON(c.ConfigurationJson,'$.masters') m CROSS APPLY OPENJSON(m.value) v
WHERE m.[key] IN (N'customers',N'products',N'qualities',N'productTypes')
 OR (c.Department=N'Brick' AND m.[key]=N'presses');
GO
CREATE OR ALTER VIEW dbo.IFGLRegisterSectionPermissions AS
SELECT p.Department,r.RegisterCode,p.SectionName FROM dbo.IFGLDepartmentSectionPermissions p
CROSS JOIN (VALUES(N'inprocess'),(N'finished')) r(RegisterCode)
UNION ALL SELECT N'Brick',N'inprocess',N'green'
UNION ALL SELECT N'Brick',N'finished',N'tempered';
GO
CREATE OR ALTER VIEW dbo.IFGLBrickTemperedRejection AS
SELECT g.Id,g.ProductionDate,g.CarNo,g.Quality,g.BrickShape,g.UnitWeightKg,
 (g.produced) AS ProductionPieces, (g.produced)*g.UnitWeightKg/1000.0 AS ProductionMT,
 (g.corner) AS CornerBreakPieces, (g.corner)*g.UnitWeightKg/1000.0 AS CornerBreakMT,
 (g.segmented) AS SegmentedPieces, (g.segmented)*g.UnitWeightKg/1000.0 AS SegmentedMT,
 (g.crack) AS CrackPieces, (g.crack)*g.UnitWeightKg/1000.0 AS CrackMT,
 (g.lamination) AS LaminationPieces, (g.lamination)*g.UnitWeightKg/1000.0 AS LaminationMT,
 (g.laboratory) AS LaboratoryPieces, (g.laboratory)*g.UnitWeightKg/1000.0 AS LaboratoryMT,
 (g.rag) AS RagPieces, (g.rag)*g.UnitWeightKg/1000.0 AS RagMT,
 (g.others) AS OthersPieces, (g.others)*g.UnitWeightKg/1000.0 AS OthersMT,
 (r.Rejected) AS RejectedPieces, (r.Rejected)*g.UnitWeightKg/1000.0 AS RejectedMT,
 (g.produced-r.Rejected) AS OKPieces, (g.produced-r.Rejected)*g.UnitWeightKg/1000.0 AS OKMT,
 g.EnteredBy,g.CreatedAt
FROM dbo.IFGLState s
CROSS APPLY OPENJSON(s.Json,'$.temperedEntries') WITH(
 Id nvarchar(100) '$.id', Department nvarchar(32) '$.materialType', RegisterCode nvarchar(32) '$.register',
 ProductionDate date '$.date', CarNo nvarchar(100) '$.carNo', Quality nvarchar(100) '$.quality',
 BrickShape nvarchar(100) '$.shape', UnitWeightKg decimal(18,9) '$.unitKg',
 produced bigint '$.produced', corner bigint '$.corner', segmented bigint '$.segmented', crack bigint '$.crack', lamination bigint '$.lamination', laboratory bigint '$.laboratory', rag bigint '$.rag', others bigint '$.others',
 EnteredBy nvarchar(100) '$.enteredBy', CreatedAt datetimeoffset '$.createdAt'
) g
CROSS APPLY (SELECT g.corner+g.segmented+g.crack+g.lamination+g.laboratory+g.rag+g.others AS Rejected) r
WHERE s.Id=1 AND g.Department=N'Brick' AND g.RegisterCode=N'finished';
GO
CREATE OR ALTER VIEW dbo.IFGLBrickTemperedTotals AS
SELECT COUNT_BIG(*) AS EntryCount,
 COALESCE(SUM(ProductionPieces),0) AS TotalProductionPieces,
 COALESCE(SUM(ProductionMT),0) AS TotalProductionMT,
 COALESCE(SUM(RejectedPieces),0) AS TotalRejectedPieces,
 COALESCE(SUM(RejectedMT),0) AS TotalRejectedMT,
 COALESCE(SUM(OKPieces),0) AS TotalOKPieces,
 COALESCE(SUM(OKMT),0) AS TotalOKMT
FROM dbo.IFGLBrickTemperedRejection;
GO
CREATE OR ALTER VIEW dbo.IFGLBrickRejectionDaily AS
SELECT RegisterCode,ProductionDate,Equipment,Quality,BrickShape,
 SUM(ProductionPieces) AS ProductionPieces,SUM(ProductionMT) AS ProductionMT,
 SUM(RejectedPieces) AS RejectedPieces,SUM(RejectedMT) AS RejectedMT,
 SUM(OKPieces) AS OKPieces,SUM(OKMT) AS OKMT,
 100.0*SUM(RejectedPieces)/NULLIF(SUM(ProductionPieces),0) AS RejectionPctPieces,
 100.0*SUM(RejectedMT)/NULLIF(SUM(ProductionMT),0) AS RejectionPctMT
FROM (
 SELECT N'inprocess' AS RegisterCode,ProductionDate,Press AS Equipment,Quality,BrickShape,ProductionPieces,ProductionMT,RejectedPieces,RejectedMT,OKPieces,OKMT FROM dbo.IFGLBrickGreenRejection
 UNION ALL
 SELECT N'finished' AS RegisterCode,ProductionDate,CarNo AS Equipment,Quality,BrickShape,ProductionPieces,ProductionMT,RejectedPieces,RejectedMT,OKPieces,OKMT FROM dbo.IFGLBrickTemperedRejection
) d GROUP BY RegisterCode,ProductionDate,Equipment,Quality,BrickShape;
GO
CREATE OR ALTER VIEW dbo.IFGLBrickRejectionPareto AS
WITH records AS (
 SELECT N'inprocess' AS RegisterCode,CornerBreakPieces,CornerBreakMT,SegmentedPieces,SegmentedMT,CrackPieces,CrackMT,LaminationPieces,LaminationMT,LaboratoryPieces,LaboratoryMT,RagPieces,RagMT,OthersPieces,OthersMT FROM dbo.IFGLBrickGreenRejection
 UNION ALL
 SELECT N'finished' AS RegisterCode,CornerBreakPieces,CornerBreakMT,SegmentedPieces,SegmentedMT,CrackPieces,CrackMT,LaminationPieces,LaminationMT,LaboratoryPieces,LaboratoryMT,RagPieces,RagMT,OthersPieces,OthersMT FROM dbo.IFGLBrickTemperedRejection
), categories AS (
 SELECT RegisterCode,v.Seq,v.Cause,SUM(v.Pieces) AS Pieces,SUM(v.MT) AS MT
 FROM records CROSS APPLY (VALUES
 (1,N'Corner break',CornerBreakPieces,CornerBreakMT),
 (2,N'Segmented',SegmentedPieces,SegmentedMT),
 (3,N'Crack',CrackPieces,CrackMT),
 (4,N'Lamination',LaminationPieces,LaminationMT),
 (5,N'Laboratory',LaboratoryPieces,LaboratoryMT),
 (6,N'Rag',RagPieces,RagMT),
 (7,N'Others',OthersPieces,OthersMT)
 ) v(Seq,Cause,Pieces,MT) GROUP BY RegisterCode,v.Seq,v.Cause
)
SELECT RegisterCode,Cause,Pieces,MT,
 ROW_NUMBER() OVER(PARTITION BY RegisterCode ORDER BY Pieces DESC,Seq) AS PieceRank,
 ROW_NUMBER() OVER(PARTITION BY RegisterCode ORDER BY MT DESC,Seq) AS MTRank,
 100.0*SUM(Pieces) OVER(PARTITION BY RegisterCode ORDER BY Pieces DESC,Seq ROWS UNBOUNDED PRECEDING)/NULLIF(SUM(Pieces) OVER(PARTITION BY RegisterCode),0) AS CumulativePiecePct,
 100.0*SUM(MT) OVER(PARTITION BY RegisterCode ORDER BY MT DESC,Seq ROWS UNBOUNDED PRECEDING)/NULLIF(SUM(MT) OVER(PARTITION BY RegisterCode),0) AS CumulativeMTPct
FROM categories;
GO
GRANT SELECT ON dbo.IFGLDepartmentMasters TO ifgl_app;
GRANT SELECT ON dbo.IFGLRegisterSectionPermissions TO ifgl_app;
GRANT SELECT ON dbo.IFGLBrickTemperedRejection TO ifgl_app;
GRANT SELECT ON dbo.IFGLBrickTemperedTotals TO ifgl_app;
GRANT SELECT ON dbo.IFGLBrickRejectionDaily TO ifgl_app;
GRANT SELECT ON dbo.IFGLBrickRejectionPareto TO ifgl_app;
GO
-- 28-brick-inprocess-bd.sql
-- Release 28, after 27. Reporting only. Historical measurements remain intact.
CREATE OR ALTER VIEW dbo.IFGLRegisterSectionPermissions AS
SELECT p.Department,r.RegisterCode,p.SectionName FROM dbo.IFGLDepartmentSectionPermissions p
CROSS JOIN (VALUES(N'inprocess'),(N'finished')) r(RegisterCode)
WHERE NOT (p.Department=N'Brick' AND r.RegisterCode=N'inprocess' AND p.SectionName IN ('ap','wa'))
UNION ALL SELECT N'Brick',N'inprocess',N'green'
UNION ALL SELECT N'Brick',N'finished',N'tempered';
GO
CREATE OR ALTER VIEW dbo.IFGLBrickInprocessBD AS
SELECT b.Id,b.TestDate,b.ProductionDate,b.Customer,b.Product,b.Quality,b.Batch,b.SampleNo,
 b.BrickWeightKg,b.LengthMm,b.Breadth01Mm,b.Breadth02Mm,b.DepthMm,
 v.VolumeDm3,b.BDLSL,b.BDUSL,
 CASE WHEN b.BrickWeightKg IS NULL AND b.LengthMm IS NULL THEN b.StoredBD
 WHEN b.BrickWeightKg>0 THEN b.BrickWeightKg/NULLIF(v.VolumeDm3,0) END AS BulkDensityGPerCm3,
 b.StoredBD,b.ResultStatus,b.SpecificationId
FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.bdRecords') WITH (
 Id nvarchar(100) '$.id',MaterialType nvarchar(40) '$.materialType',RegisterCode nvarchar(30) '$.register',
 TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',
 Product nvarchar(100) '$.product',Quality nvarchar(100) '$.quality',Batch nvarchar(100) '$.batch',
 SampleNo nvarchar(100) '$.sampleNo',BrickWeightKg float '$.brickWeightKg',LengthMm float '$.lengthMm',
 Breadth01Mm float '$.breadth1Mm',Breadth02Mm float '$.breadth2Mm',DepthMm float '$.depthMm',
 BDLSL float '$.lsl',BDUSL float '$.usl',StoredBD float '$.value',ResultStatus nvarchar(100) '$.status',
 SpecificationId nvarchar(100) '$.specificationId') b
CROSS APPLY (SELECT CASE WHEN b.LengthMm>0 AND b.Breadth01Mm>0 AND b.Breadth02Mm>0 AND b.DepthMm>0
 THEN b.LengthMm*((b.Breadth01Mm+b.Breadth02Mm)/2.0)*b.DepthMm/1000000.0 END) v(VolumeDm3)
WHERE b.MaterialType=N'Brick' AND COALESCE(b.RegisterCode,N'inprocess')=N'inprocess';
GO
-- 29-brick-ccs-flux-bd.sql
-- Release 29. Apply after 28. Read-only reporting views, no data migration.
CREATE OR ALTER VIEW dbo.IFGLBrickInprocessCCS AS
SELECT c.*, b.Breadth01Mm,b.Breadth02Mm,b.VolumeDm3,b.BrickWeightKg,b.BulkDensityGPerCm3,
 m.OriginalCm AS OriginalLengthAvgCm,m.FinalCm AS FinalLengthAvgCm,m.WidthCm AS BDBreadthCm,
 a.AreaCm2 AS LoadedAreaCm2,
 CASE WHEN c.PeakLoadKN>0 THEN c.PeakLoadKN*101.97/NULLIF(a.AreaCm2,0) END AS CalculatedCCSKgPerCm2,
 CASE WHEN c.PeakLoadKN>0 THEN c.PeakLoadKN*10.0/NULLIF(a.AreaCm2,0) END AS CalculatedCCSMPa
FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.ccsRecords') WITH (
 Id nvarchar(100) '$.id',MaterialType nvarchar(40) '$.materialType',RegisterCode nvarchar(30) '$.register',
 TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',
 Product nvarchar(100) '$.product',Quality nvarchar(100) '$.quality',Batch nvarchar(100) '$.batch',
 SampleNo nvarchar(100) '$.sampleNo',BDSourceId nvarchar(100) '$.bdSourceId',
 PeakLoadKN float '$.peakLoadKn',Original1Cm float '$.ccsOriginal1',Original2Cm float '$.ccsOriginal2',
 Original3Cm float '$.ccsOriginal3',Final1Cm float '$.ccsFinal1',Final2Cm float '$.ccsFinal2',
 Final3Cm float '$.ccsFinal3',StoredKgCm2 float '$.ccsKgCm2',StoredMPa float '$.value',
 USLMPa float '$.usl',ResultStatus nvarchar(100) '$.status',SpecificationId nvarchar(100) '$.specificationId') c
LEFT JOIN dbo.IFGLBrickInprocessBD b ON b.Id=c.BDSourceId
 AND b.TestDate=c.TestDate AND b.ProductionDate=c.ProductionDate
 AND LOWER(TRIM(b.Customer))=LOWER(TRIM(c.Customer))
 AND LOWER(TRIM(b.Batch))=LOWER(TRIM(c.Batch))
 AND LOWER(TRIM(b.SampleNo))=LOWER(TRIM(c.SampleNo))
 AND b.VolumeDm3>0 AND b.BrickWeightKg>0
CROSS APPLY (SELECT
 CASE WHEN c.Original1Cm>0 AND c.Original2Cm>0 AND c.Original3Cm>0 THEN (c.Original1Cm+c.Original2Cm+c.Original3Cm)/3.0 END,
 CASE WHEN c.Final1Cm>0 AND c.Final2Cm>0 AND c.Final3Cm>0 THEN (c.Final1Cm+c.Final2Cm+c.Final3Cm)/3.0 END,
 (b.Breadth01Mm+b.Breadth02Mm)/20.0
) m(OriginalCm,FinalCm,WidthCm)
CROSS APPLY (SELECT m.OriginalCm*m.WidthCm) a(AreaCm2)
WHERE s.Id=1 AND c.MaterialType=N'Brick' AND COALESCE(c.RegisterCode,N'inprocess')=N'inprocess';
GO
CREATE OR ALTER VIEW dbo.IFGLCastingFluxBD AS
SELECT r.*,CASE COALESCE(r.RegisterCode,N'inprocess') WHEN N'finished' THEN N'Finished Goods' ELSE N'Inprocess' END AS RegisterName,
 v.Density AS CalculatedBD,
 CASE WHEN r.MassG IS NULL AND r.PycnometerVolumeCm3 IS NULL THEN r.StoredBD ELSE v.Density END AS BulkDensityGPerCm3
FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.bdRecords') WITH (
 Id nvarchar(100) '$.id',MaterialType nvarchar(40) '$.materialType',RegisterCode nvarchar(30) '$.register',
 TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',
 Product nvarchar(100) '$.product',Quality nvarchar(100) '$.quality',Batch nvarchar(100) '$.batch',
 SampleNo nvarchar(100) '$.sampleNo',MassG float '$.massG',PycnometerVolumeCm3 float '$.pycnometerVolumeCm3',
 BDLSL float '$.lsl',BDUSL float '$.usl',StoredBD float '$.value',ResultStatus nvarchar(100) '$.status',
 SpecificationId nvarchar(100) '$.specificationId') r
CROSS APPLY (SELECT CASE WHEN r.MassG>0 AND r.PycnometerVolumeCm3>0 THEN r.MassG/NULLIF(r.PycnometerVolumeCm3,0) END) v(Density)
WHERE s.Id=1 AND r.MaterialType=N'Casting Flux' AND COALESCE(r.RegisterCode,N'inprocess') IN (N'inprocess',N'finished');
GO
GRANT SELECT ON dbo.IFGLBrickInprocessCCS TO ifgl_app;
GRANT SELECT ON dbo.IFGLCastingFluxBD TO ifgl_app;
GO
-- 30-flux-mc.sql
CREATE OR ALTER VIEW dbo.IFGLFluxFlowability AS
SELECT r.Id,r.MaterialType,r.RegisterCode,r.TestDate,r.ProductionDate,r.Customer,r.ProductType,r.BatchNo,r.SampleNo,r.FlowabilityUSL,r.FlowabilityLSL,r.Flowability,r.BasicityUSL,r.BasicityLSL,r.Basicity,r.FlowabilityStatus,r.BasicityStatus,r.Status,r.EnteredBy,r.CreatedAt, CASE COALESCE(r.RegisterCode,N'inprocess') WHEN N'inprocess' THEN N'Inprocess' WHEN N'finished' THEN N'Finished Goods' ELSE N'Unknown' END AS RegisterName,r.MCPercent FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.flowabilityRecords') WITH
(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',RegisterCode nvarchar(32) '$.register',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',ProductType nvarchar(100) '$.productType',BatchNo nvarchar(100) '$.batch',SampleNo nvarchar(100) '$.sampleNo',FlowabilityUSL float '$.flowabilityUsl',FlowabilityLSL float '$.flowabilityLsl',Flowability float '$.flowability',BasicityUSL float '$.basicityUsl',BasicityLSL float '$.basicityLsl',Basicity float '$.basicity',MCPercent float '$.mcPercent',FlowabilityStatus nvarchar(40) '$.flowabilityStatus',BasicityStatus nvarchar(40) '$.basicityStatus',Status nvarchar(40) '$.status',EnteredBy nvarchar(100) '$.enteredBy',CreatedAt nvarchar(40) '$.createdAt') r WHERE s.Id=1 AND r.MaterialType='Casting Flux';
GO
-- 31-monolithic-rejection.sql
-- Apply after Release 30. Views only.
CREATE OR ALTER VIEW dbo.IFGLRegisterSectionPermissions AS
SELECT p.Department,r.RegisterCode,p.SectionName FROM dbo.IFGLDepartmentSectionPermissions p
CROSS JOIN (VALUES(N'inprocess'),(N'finished')) r(RegisterCode)
WHERE NOT (p.Department=N'Brick' AND r.RegisterCode=N'inprocess' AND p.SectionName IN ('ap','wa'))
UNION ALL SELECT N'Brick',N'inprocess',N'green'
UNION ALL SELECT N'Brick',N'finished',N'tempered'
UNION ALL SELECT N'Monolithic',N'inprocess',N'rejection'
UNION ALL SELECT N'Monolithic',N'finished',N'rejection';
GO
CREATE OR ALTER VIEW dbo.IFGLMonolithicRejection AS
SELECT r.Id,COALESCE(r.Reg,N'inprocess') AS RegisterCode,r.TestDate,r.ProductionDate,r.Customer,r.ProductType,r.Quality,r.UOM,
 r.ProductionQuantity,r.RejectionReason,r.RejectionQty,r.ProductionQuantity-r.RejectionQty AS OKQty,r.Remarks,r.EnteredBy,r.CreatedAt
FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.monoRejections') WITH(
 Id nvarchar(100) '$.id',Dept nvarchar(40) '$.materialType',Reg nvarchar(32) '$.register',TestDate date '$.date',
 ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',ProductType nvarchar(100) '$.productType',
 Quality nvarchar(100) '$.quality',UOM nvarchar(20) '$.uom',ProductionQuantity decimal(30,12) '$.produced',
 RejectionReason nvarchar(100) '$.reason',RejectionQty decimal(30,12) '$.rejected',Remarks nvarchar(500) '$.remarks',
 EnteredBy nvarchar(100) '$.enteredBy',CreatedAt nvarchar(50) '$.createdAt'
) r WHERE s.Id=1 AND r.Dept=N'Monolithic' AND COALESCE(r.Reg,N'inprocess') IN (N'inprocess',N'finished');
GO
CREATE OR ALTER VIEW dbo.IFGLMonolithicRejectionPareto AS
WITH causes AS (
 SELECT RegisterCode,UOM,LOWER(RejectionReason) AS Reason,SUM(RejectionQty) AS Qty
 FROM dbo.IFGLMonolithicRejection WHERE RejectionQty>0 GROUP BY RegisterCode,UOM,LOWER(RejectionReason)
)
SELECT *,ROW_NUMBER() OVER(PARTITION BY RegisterCode,UOM ORDER BY Qty DESC,Reason) AS CauseRank,
 100e0*Qty/NULLIF(SUM(Qty) OVER(PARTITION BY RegisterCode,UOM),0) AS SharePct,
 100e0*SUM(Qty) OVER(PARTITION BY RegisterCode,UOM ORDER BY Qty DESC,Reason ROWS UNBOUNDED PRECEDING)/
 NULLIF(SUM(Qty) OVER(PARTITION BY RegisterCode,UOM),0) AS CumulativePct FROM causes;
GO
GRANT SELECT ON dbo.IFGLMonolithicRejection TO ifgl_app;
GRANT SELECT ON dbo.IFGLMonolithicRejectionPareto TO ifgl_app;
GO
-- 32-casting-flux-rejection.sql
-- Apply after Release 31. Views only.
CREATE OR ALTER VIEW dbo.IFGLRegisterSectionPermissions AS
SELECT p.Department,r.RegisterCode,p.SectionName FROM dbo.IFGLDepartmentSectionPermissions p
CROSS JOIN (VALUES(N'inprocess'),(N'finished')) r(RegisterCode)
WHERE NOT (p.Department=N'Brick' AND r.RegisterCode=N'inprocess' AND p.SectionName IN ('ap','wa'))
UNION ALL SELECT N'Brick',N'inprocess',N'green'
UNION ALL SELECT N'Brick',N'finished',N'tempered'
UNION ALL SELECT N'Monolithic',N'inprocess',N'rejection'
UNION ALL SELECT N'Monolithic',N'finished',N'rejection'
UNION ALL SELECT N'Casting Flux',N'inprocess',N'rejection'
UNION ALL SELECT N'Casting Flux',N'finished',N'rejection';
GO
CREATE OR ALTER VIEW dbo.IFGLCastingFluxRejection AS
SELECT r.Id,COALESCE(r.Reg,N'inprocess') AS RegisterCode,r.TestDate,r.ProductionDate,r.Customer,r.ProductType,r.Quality,r.UOM,
 r.ProductionQuantity,r.RejectionReason,r.RejectionQty,r.ProductionQuantity-r.RejectionQty AS OKQty,r.Remarks,r.EnteredBy,r.CreatedAt
FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.fluxRejections') WITH(
 Id nvarchar(100) '$.id',Dept nvarchar(40) '$.materialType',Reg nvarchar(32) '$.register',TestDate date '$.date',
 ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',ProductType nvarchar(100) '$.productType',
 Quality nvarchar(100) '$.quality',UOM nvarchar(20) '$.uom',ProductionQuantity decimal(30,12) '$.produced',
 RejectionReason nvarchar(100) '$.reason',RejectionQty decimal(30,12) '$.rejected',Remarks nvarchar(500) '$.remarks',
 EnteredBy nvarchar(100) '$.enteredBy',CreatedAt nvarchar(50) '$.createdAt'
) r WHERE s.Id=1 AND r.Dept=N'Casting Flux' AND COALESCE(r.Reg,N'inprocess') IN (N'inprocess',N'finished');
GO
CREATE OR ALTER VIEW dbo.IFGLCastingFluxRejectionPareto AS
WITH causes AS (
 SELECT RegisterCode,UOM,LOWER(RejectionReason) AS Reason,SUM(RejectionQty) AS Qty
 FROM dbo.IFGLCastingFluxRejection WHERE RejectionQty>0 GROUP BY RegisterCode,UOM,LOWER(RejectionReason)
)
SELECT *,ROW_NUMBER() OVER(PARTITION BY RegisterCode,UOM ORDER BY Qty DESC,Reason) AS CauseRank,
 100e0*Qty/NULLIF(SUM(Qty) OVER(PARTITION BY RegisterCode,UOM),0) AS SharePct,
 100e0*SUM(Qty) OVER(PARTITION BY RegisterCode,UOM ORDER BY Qty DESC,Reason ROWS UNBOUNDED PRECEDING)/
 NULLIF(SUM(Qty) OVER(PARTITION BY RegisterCode,UOM),0) AS CumulativePct FROM causes;
GO
GRANT SELECT ON dbo.IFGLCastingFluxRejection TO ifgl_app;
GRANT SELECT ON dbo.IFGLCastingFluxRejectionPareto TO ifgl_app;
GO
