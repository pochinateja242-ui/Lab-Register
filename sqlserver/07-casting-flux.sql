-- Apply after 06-property-registers.sql. API access is scoped to the signed-in user.
CREATE OR ALTER VIEW dbo.IFGLCastingFluxResults AS
SELECT * FROM dbo.IFGLPropertyRegisters WHERE MaterialType=N'Casting Flux';
GO
GRANT SELECT ON dbo.IFGLCastingFluxResults TO ifgl_app;
GO
