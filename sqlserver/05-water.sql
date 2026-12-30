-- Apply after 02-schema.sql; keeps historic percentage records in IFGLState.Json.
CREATE OR ALTER VIEW dbo.IFGLWaterResults AS
SELECT w.* FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.waterRecords') WITH
(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',BatchNo nvarchar(100) '$.sample',FlowLslMm float '$.flowLslMm',FlowUslMm float '$.flowUslMm',FlowDiameterMm float '$.flowDiameterMm',WaterLSLPercent float '$.waterLslPercent',WaterUSLPercent float '$.waterUslPercent',WaterPercent float '$.waterPercent',WaterStatus nvarchar(30) '$.waterStatus',MeasurementType nvarchar(20) '$.measurementType',Status nvarchar(30) '$.status',EnteredBy nvarchar(100) '$.enteredBy') w WHERE s.Id=1 AND w.MeasurementType='flow';
GO
GRANT SELECT ON dbo.IFGLWaterResults TO ifgl_app;
GO
