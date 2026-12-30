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
