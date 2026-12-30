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
