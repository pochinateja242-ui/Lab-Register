-- Apply after 02-schema.sql. Records are transactional in IFGLState.Json.
CREATE OR ALTER VIEW dbo.IFGLMechanicalProperty AS
SELECT r.*,CAST(110 AS int) AS TestTemperatureC,CAST(16 AS int) AS DurationHours,CAST(1450 AS int) AS PLCTemperatureC,CAST(2 AS int) AS PLCDurationHours FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.mechanicalRecords') WITH
(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',QualityGrade nvarchar(100) '$.quality',BatchNo nvarchar(100) '$.batch',SampleNo nvarchar(100) '$.sampleNo',MOR_USL_KgPerCm2 float '$.usl',MOR_LSL_KgPerCm2 float '$.lsl',MOR_110C_16Hours_KgPerCm2 float '$.value',PLC_USL_Percent float '$.plcUsl',PLC_LSL_Percent float '$.plcLsl',PLC_1450C_2Hours_Percent float '$.plcValue',MORStatus nvarchar(30) '$.morStatus',PLCStatus nvarchar(30) '$.plcStatus',Status nvarchar(30) '$.status',EnteredBy nvarchar(100) '$.enteredBy') r WHERE s.Id=1;
GO
GRANT SELECT ON dbo.IFGLMechanicalProperty TO ifgl_app;
GO
