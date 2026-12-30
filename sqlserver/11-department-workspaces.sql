-- Apply after 02-schema.sql. Department configuration is preserved in IFGLState.Json.
CREATE OR ALTER VIEW dbo.IFGLDepartmentConfiguration AS
SELECT d.[key] AS Department,d.value AS ConfigurationJson
FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.departmentConfigs') d WHERE s.Id=1;
GO
CREATE OR ALTER VIEW dbo.IFGLDepartmentMasters AS
SELECT c.Department,m.[key] AS MasterKind,v.value AS MasterValue
FROM dbo.IFGLDepartmentConfiguration c CROSS APPLY OPENJSON(c.ConfigurationJson,'$.masters') m CROSS APPLY OPENJSON(m.value) v
WHERE m.[key] IN (N'customers',N'products',N'qualities',N'productTypes');
GO
CREATE OR ALTER VIEW dbo.IFGLDepartmentSpecifications AS
SELECT c.Department,s.value AS SpecificationJson FROM dbo.IFGLDepartmentConfiguration c CROSS APPLY OPENJSON(c.ConfigurationJson,'$.specifications') s;
GO
CREATE OR ALTER VIEW dbo.IFGLDepartmentDrawings AS
SELECT c.Department,d.value AS DrawingJson FROM dbo.IFGLDepartmentConfiguration c CROSS APPLY OPENJSON(c.ConfigurationJson,'$.brickSpecifications') d;
GO
GRANT SELECT ON dbo.IFGLDepartmentConfiguration TO ifgl_app;
GRANT SELECT ON dbo.IFGLDepartmentMasters TO ifgl_app;
GRANT SELECT ON dbo.IFGLDepartmentSpecifications TO ifgl_app;
GRANT SELECT ON dbo.IFGLDepartmentDrawings TO ifgl_app;
GO
