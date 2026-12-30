-- Application policy reference. API additionally checks authenticated role/department.
CREATE OR ALTER VIEW dbo.IFGLDepartmentSectionPermissions AS
SELECT p.Department,p.SectionName FROM (VALUES ('Monolithic','bd'),('Monolithic','water'),('Monolithic','sleeve'),('Monolithic','ccs'),('Monolithic','mechanical'),('Monolithic','chemical'),('Brick','bd'),('Brick','ap'),('Brick','wa'),('Brick','ccs'),('Brick','chemical'),('Brick','mechanical'),('Casting Flux','bd'),('Casting Flux','sleeve'),('Casting Flux','flowability')) p(Department,SectionName);
GO
GRANT SELECT ON dbo.IFGLDepartmentSectionPermissions TO ifgl_app;
GO
