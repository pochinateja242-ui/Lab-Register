-- Apply after script 20. Existing Brick drawings remain in Inprocess.
CREATE OR ALTER VIEW dbo.IFGLDepartmentDrawings AS
SELECT c.Department,d.value AS DrawingJson,
 CASE WHEN c.Department=N'Brick' THEN N'Inprocess' ELSE N'Shared' END AS RegisterName
FROM dbo.IFGLDepartmentConfiguration c CROSS APPLY OPENJSON(c.ConfigurationJson,'$.brickSpecifications') d
UNION ALL
SELECT c.Department,d.value,N'Finished Goods'
FROM dbo.IFGLDepartmentConfiguration c CROSS APPLY OPENJSON(c.ConfigurationJson,'$.finishedBrickSpecifications') d
WHERE c.Department=N'Brick';
GO
GRANT SELECT ON dbo.IFGLDepartmentDrawings TO ifgl_app;
GO
