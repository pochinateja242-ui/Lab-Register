-- Apply after 24. Preserve legacy measurements and report the new peak-load calculation.
CREATE OR ALTER VIEW dbo.IFGLMonolithicCCS AS
SELECT c.*, c.Result AS CCSMPa,b.DryMassG,b.MeanLengthMm,b.MeanBreadthMm,b.MeanDepthMm,
 COALESCE(b.VolumeDm3,c.VolumeDm3) AS SampleVolumeDm3,
 COALESCE(b.Result,c.DensityBd) AS SampleBD,
 COALESCE(b.DryMassG/1000.0,c.WeightKg) AS SampleWeightKg,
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
