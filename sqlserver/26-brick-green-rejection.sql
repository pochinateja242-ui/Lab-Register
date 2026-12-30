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
