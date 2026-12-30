-- Apply after 02-schema.sql. Historical JSON rows are preserved.
CREATE OR ALTER VIEW dbo.IFGLFluxFlowability AS
SELECT r.* FROM dbo.IFGLState s CROSS APPLY OPENJSON(s.Json,'$.flowabilityRecords') WITH
(Id nvarchar(100) '$.id',MaterialType nvarchar(20) '$.materialType',TestDate date '$.date',ProductionDate date '$.productionDate',Customer nvarchar(100) '$.customer',ProductType nvarchar(100) '$.productType',BatchNo nvarchar(100) '$.batch',SampleNo nvarchar(100) '$.sampleNo',FlowabilityUSL float '$.flowabilityUsl',FlowabilityLSL float '$.flowabilityLsl',Flowability float '$.flowability',BasicityUSL float '$.basicityUsl',BasicityLSL float '$.basicityLsl',Basicity float '$.basicity',FlowabilityStatus nvarchar(40) '$.flowabilityStatus',BasicityStatus nvarchar(40) '$.basicityStatus',Status nvarchar(40) '$.status',EnteredBy nvarchar(100) '$.enteredBy',CreatedAt nvarchar(40) '$.createdAt') r WHERE s.Id=1 AND r.MaterialType='Casting Flux';
GO
GRANT SELECT ON dbo.IFGLFluxFlowability TO ifgl_app;
GO
