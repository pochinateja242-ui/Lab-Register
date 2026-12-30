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
