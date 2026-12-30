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
