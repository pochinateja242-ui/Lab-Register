-- Apply after 02-schema.sql. Chemical records are stored transactionally in IFGLState.Json.
CREATE OR ALTER VIEW dbo.IFGLChemicalAnalysis AS
SELECT r.* FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.chemicalRecords') WITH
(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',QualityGrade nvarchar(100) '$.quality',BatchNo nvarchar(100) '$.batch',SampleNo nvarchar(100) '$.sampleNo',[Na2OPercent] float '$.Na2O',[MgOPercent] float '$.MgO',[Al2O3Percent] float '$.Al2O3',[SiO2Percent] float '$.SiO2',[P2O5Percent] float '$.P2O5',[SO3Percent] float '$.SO3',[K2OPercent] float '$.K2O',[CaOPercent] float '$.CaO',[TiO2Percent] float '$.TiO2',[V2O5Percent] float '$.V2O5',[Cr2O3Percent] float '$.Cr2O3',[NiOPercent] float '$.NiO',[CuOPercent] float '$.CuO',[ZnOPercent] float '$.ZnO',[SrOPercent] float '$.SrO',[ZrO2Percent] float '$.ZrO2',[BaOPercent] float '$.BaO',[HfO2Percent] float '$.HfO2',[PbOPercent] float '$.PbO',[Mn2O3Percent] float '$.Mn2O3',[FPercent] float '$.F',TotalLOIPercent float '$.totalLoi',EnteredBy nvarchar(100) '$.enteredBy',CreatedAt nvarchar(40) '$.createdAt') r WHERE s.Id=1;
GO
GRANT SELECT ON dbo.IFGLChemicalAnalysis TO ifgl_app;
GO
