SET XACT_ABORT ON;
BEGIN TRANSACTION;
DECLARE @old sysname;
SELECT @old=name FROM sys.check_constraints
WHERE parent_object_id=OBJECT_ID('dbo.IFGLMasters')
AND parent_column_id=COLUMNPROPERTY(OBJECT_ID('dbo.IFGLMasters'),'Kind','ColumnId')
AND definition LIKE '%customers%' AND definition LIKE '%products%' AND definition LIKE '%qualities%' AND definition NOT LIKE '%productTypes%';
IF @old IS NOT NULL
BEGIN
 DECLARE @ddl nvarchar(500)=N'ALTER TABLE dbo.IFGLMasters DROP CONSTRAINT '+QUOTENAME(@old);
 EXEC sys.sp_executesql @ddl;
 ALTER TABLE dbo.IFGLMasters WITH CHECK ADD CONSTRAINT CK_IFGLMasters_Kind CHECK(Kind IN(N'customers',N'products',N'qualities',N'productTypes'));
END;
IF COL_LENGTH('dbo.IFGLTests','ScopeDepartment') IS NULL
 ALTER TABLE dbo.IFGLTests ADD ScopeDepartment AS CONVERT(nvarchar(32),COALESCE(JSON_VALUE(Json,'$.materialType'),N'')) PERSISTED;
IF COL_LENGTH('dbo.IFGLTests','ScopeRegister') IS NULL
 ALTER TABLE dbo.IFGLTests ADD ScopeRegister AS CONVERT(nvarchar(32),COALESCE(JSON_VALUE(Json,'$.register'),N'inprocess')) PERSISTED;
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.IFGLTests') AND name='UX_IFGLTests_Scope')
 EXEC(N'CREATE UNIQUE INDEX UX_IFGLTests_Scope ON dbo.IFGLTests(ScopeDepartment,ScopeRegister,Batch,Specimen)');
IF OBJECT_ID('dbo.UQ_IFGLTests_BatchSpecimen','UQ') IS NOT NULL
 ALTER TABLE dbo.IFGLTests DROP CONSTRAINT UQ_IFGLTests_BatchSpecimen;
COMMIT;
GO
