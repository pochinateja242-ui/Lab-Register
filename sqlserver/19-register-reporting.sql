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
