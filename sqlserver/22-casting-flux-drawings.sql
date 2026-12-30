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
