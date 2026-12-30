-- Apply after 02-schema.sql. Captured snapshots remain tied to each result.
CREATE OR ALTER VIEW dbo.IFGLRegisterSpecificationEvidence AS
SELECT k.Kind,JSON_VALUE(r.value,'$.id') AS ResultId,JSON_VALUE(r.value,'$.materialType') AS Department,JSON_VALUE(r.value,'$.customer') AS Customer,JSON_VALUE(r.value,'$.product') AS Product,JSON_VALUE(r.value,'$.quality') AS Quality,JSON_VALUE(r.value,'$.specificationId') AS SpecificationId,JSON_VALUE(r.value,'$.specificationSnapshot.revision') AS RevisionNo,JSON_QUERY(r.value,'$.specificationSnapshot') AS SpecificationSnapshot,JSON_VALUE(r.value,'$.status') AS Status FROM dbo.IFGLState s CROSS APPLY(VALUES('BD','$.bdRecords'),('AP','$.apRecords'),('CCS','$.ccsRecords'),('Chemical','$.chemicalRecords'),('Sleeve','$.sleeveRecords'),('Mechanical','$.mechanicalRecords'),('Flowability','$.flowabilityRecords'),('WaterFlow','$.waterRecords')) k(Kind,JsonPath) CROSS APPLY OPENJSON(s.Json,k.JsonPath) r WHERE s.Id=1;
GO
GRANT SELECT ON dbo.IFGLRegisterSpecificationEvidence TO ifgl_app;
GO
