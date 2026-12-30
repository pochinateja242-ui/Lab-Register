-- Apply after 02-schema.sql; data persist transactionally in IFGLState.Json.
CREATE OR ALTER VIEW dbo.IFGLSleeveAnalysis AS
SELECT r.* FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.sleeveRecords') WITH
(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',QualityGrade nvarchar(100) '$.quality',BatchNo nvarchar(100) '$.batch',SampleNo nvarchar(100) '$.sampleNo',[plus600micron] float '$.plus600micron',[plus500micron] float '$.plus500micron',[plus400micron] float '$.plus400micron',[plus250micron] float '$.plus250micron',[plus125micron] float '$.plus125micron',[minus125micron] float '$.minus125micron',[plus5] float '$.plus5',[plus3] float '$.plus3',[plus2] float '$.plus2',[sieveSum123] float '$.sieveSum123',[plus1] float '$.plus1',[plus05] float '$.plus05',[plus025] float '$.plus025',[plus0212] float '$.plus0212',[plus02] float '$.plus02',[plus015] float '$.plus015',[plus009] float '$.plus009',[plus0075] float '$.plus0075',[minus0075] float '$.minus0075',[sieveSum075] float '$.sieveSum075',[plus0063] float '$.plus0063',[minus0063] float '$.minus0063',EnteredBy nvarchar(100) '$.enteredBy',CreatedAt nvarchar(40) '$.createdAt') r WHERE s.Id=1;
GO
GRANT SELECT ON dbo.IFGLSleeveAnalysis TO ifgl_app;
GO
