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
