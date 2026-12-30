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
