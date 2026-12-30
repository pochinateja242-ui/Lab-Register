-- Apply after 16-login-profiles.sql. Reporting only. The application enforces writes.
CREATE OR ALTER VIEW dbo.IFGLSpecificationEntryAccess AS
SELECT u.Id AS UserId, u.LoginId, u.RoleName, d.Department,
       CAST(1 AS bit) AS CanCreateRevision,
       CAST(1 AS bit) AS CanImportExcel,
       CAST(CASE WHEN u.RoleName IN (N'Administrator',N'Lab Head') THEN 1 ELSE 0 END AS bit) AS CanEditOrDelete
FROM dbo.IFGLUserLoginProfiles AS u
CROSS JOIN (VALUES (N'Monolithic'),(N'Brick'),(N'Casting Flux')) AS d(Department)
WHERE u.Active=1 AND (u.RoleName IN (N'Administrator',N'Lab Head')
 OR (u.RoleName=N'Lab In Charge' AND u.LoginGroup=d.Department));
GO
GRANT SELECT ON dbo.IFGLSpecificationEntryAccess TO ifgl_app;
GO
