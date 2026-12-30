-- Login profile is stored in IFGLUsers.Json; this view never returns password material.
CREATE OR ALTER VIEW dbo.IFGLUserLoginProfiles AS
SELECT Id,LoginId,JSON_VALUE(Json,'$.displayName') AS DisplayName,Role AS RoleName,
 JSON_VALUE(Json,'$.department') AS Department,JSON_VALUE(Json,'$.loginProfile') AS LoginProfile,
 Active, g.LoginGroup,
 CASE WHEN JSON_VALUE(Json,'$.loginProfile') IS NULL THEN NULL
      WHEN g.LoginGroup=N'Admin' THEN JSON_VALUE(Json,'$.loginProfile')
      WHEN g.LoginGroup IN (N'Monolithic',N'Brick',N'Casting Flux') THEN
      CONCAT(CASE WHEN g.LoginGroup=N'Brick' THEN N'Bricks' ELSE g.LoginGroup END,N' ',JSON_VALUE(Json,'$.loginProfile'))
 END AS LoginLabel
FROM dbo.IFGLUsers
CROSS APPLY (VALUES(CASE WHEN Role IN (N'Administrator',N'Lab Head') THEN N'Admin'
 ELSE COALESCE(NULLIF(JSON_VALUE(Json,'$.department'),N''),JSON_VALUE(Json,'$.laboratory')) END)) g(LoginGroup);
GO
GRANT SELECT ON dbo.IFGLUserLoginProfiles TO ifgl_app;
GO
