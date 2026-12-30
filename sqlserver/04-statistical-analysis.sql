-- Optional analysis study persistence scaffolding. Apply after 02-schema.sql.
-- Current review UI exports evidence and does not write these tables.
SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF OBJECT_ID(N'dbo.Statistical_Analysis',N'U') IS NULL CREATE TABLE dbo.Statistical_Analysis(Id uniqueidentifier NOT NULL DEFAULT NEWID() PRIMARY KEY,CreatedAt datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CreatedBy nvarchar(100) NOT NULL REFERENCES dbo.IFGLUsers(Id),Payload nvarchar(max) NOT NULL CHECK(ISJSON(Payload)=1));
IF OBJECT_ID(N'dbo.Control_Charts',N'U') IS NULL CREATE TABLE dbo.Control_Charts(Id uniqueidentifier NOT NULL DEFAULT NEWID() PRIMARY KEY,CreatedAt datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CreatedBy nvarchar(100) NOT NULL REFERENCES dbo.IFGLUsers(Id),Payload nvarchar(max) NOT NULL CHECK(ISJSON(Payload)=1));
IF OBJECT_ID(N'dbo.Capability_Results',N'U') IS NULL CREATE TABLE dbo.Capability_Results(Id uniqueidentifier NOT NULL DEFAULT NEWID() PRIMARY KEY,CreatedAt datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CreatedBy nvarchar(100) NOT NULL REFERENCES dbo.IFGLUsers(Id),Payload nvarchar(max) NOT NULL CHECK(ISJSON(Payload)=1));
IF OBJECT_ID(N'dbo.Specification_Limits',N'U') IS NULL CREATE TABLE dbo.Specification_Limits(Id uniqueidentifier NOT NULL DEFAULT NEWID() PRIMARY KEY,CreatedAt datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CreatedBy nvarchar(100) NOT NULL REFERENCES dbo.IFGLUsers(Id),Payload nvarchar(max) NOT NULL CHECK(ISJSON(Payload)=1));
IF OBJECT_ID(N'dbo.Trend_Analysis',N'U') IS NULL CREATE TABLE dbo.Trend_Analysis(Id uniqueidentifier NOT NULL DEFAULT NEWID() PRIMARY KEY,CreatedAt datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CreatedBy nvarchar(100) NOT NULL REFERENCES dbo.IFGLUsers(Id),Payload nvarchar(max) NOT NULL CHECK(ISJSON(Payload)=1));
IF OBJECT_ID(N'dbo.Correlation_Results',N'U') IS NULL CREATE TABLE dbo.Correlation_Results(Id uniqueidentifier NOT NULL DEFAULT NEWID() PRIMARY KEY,CreatedAt datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CreatedBy nvarchar(100) NOT NULL REFERENCES dbo.IFGLUsers(Id),Payload nvarchar(max) NOT NULL CHECK(ISJSON(Payload)=1));
IF OBJECT_ID(N'dbo.Regression_Models',N'U') IS NULL CREATE TABLE dbo.Regression_Models(Id uniqueidentifier NOT NULL DEFAULT NEWID() PRIMARY KEY,CreatedAt datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CreatedBy nvarchar(100) NOT NULL REFERENCES dbo.IFGLUsers(Id),Payload nvarchar(max) NOT NULL CHECK(ISJSON(Payload)=1));
IF OBJECT_ID(N'dbo.AI_Insights',N'U') IS NULL CREATE TABLE dbo.AI_Insights(Id uniqueidentifier NOT NULL DEFAULT NEWID() PRIMARY KEY,CreatedAt datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CreatedBy nvarchar(100) NOT NULL REFERENCES dbo.IFGLUsers(Id),Payload nvarchar(max) NOT NULL CHECK(ISJSON(Payload)=1));
COMMIT;
GO
CREATE OR ALTER VIEW dbo.Lab_Test_Results AS SELECT * FROM dbo.IFGLTestResults;
GO
