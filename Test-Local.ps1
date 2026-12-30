$ErrorActionPreference='Stop'
$db='IFGLTest'+[guid]::NewGuid().ToString('N')
$c=New-Object System.Data.SqlClient.SqlConnection 'Server=(localdb)\MSSQLLocalDB;Database=master;Integrated Security=true;Connect Timeout=45'
$c.Open()
function Invoke-TestBatch($sql){$cmd=$c.CreateCommand();$cmd.CommandText=$sql;[void]$cmd.ExecuteNonQuery()}
Invoke-TestBatch "CREATE DATABASE [$db]"
try{
$c.ChangeDatabase($db)
foreach($pass in 1,2){
foreach($b in ((Get-Content Azure-SQL.sql -Raw) -split '(?im)^GO\s*$')){if($b.Trim()){try{Invoke-TestBatch $b}catch{Write-Output $b.Substring(0,[Math]::Min(120,$b.Length));throw}}}
"Schema pass $pass OK"
}
Invoke-TestBatch @'
INSERT dbo.IFGLMasters VALUES('productTypes','Example');
INSERT dbo.IFGLUsers VALUES('U','tester','test@example.invalid','Operator',1,'{}');
INSERT dbo.IFGLTests(Id,OwnerId,Batch,Specimen,Status,TestDate,Version,Json) VALUES
('1','U','B','S','Draft','20261229',1,'{"materialType":"Brick"}'),
('2','U','B','S','Draft','20261229',1,'{"materialType":"Brick","register":"finished"}'),
('3','U','B','S','Draft','20261229',1,'{"materialType":"Monolithic"}');
BEGIN TRY
 INSERT dbo.IFGLTests(Id,OwnerId,Batch,Specimen,Status,TestDate,Version,Json) VALUES('4','U','B','S','Draft','20261229',1,'{"materialType":"Brick","register":"inprocess"}');
 THROW 51000,'Duplicate accepted',1;
END TRY
BEGIN CATCH
 IF ERROR_NUMBER()<>2601 THROW;
END CATCH
'@
'Product type, register isolation and duplicate rejection passed'
Invoke-TestBatch @'
UPDATE dbo.IFGLState SET Json=N'{"bdRecords":[{"id":"b","materialType":"Monolithic","date":"2026-12-29","productionDate":"2026-12-28","customer":"A","batch":"B","sampleNo":"1","length1":99,"length2":100,"length3":101,"breadth1":49,"breadth2":50,"breadth3":51,"depth1":39,"depth2":40,"depth3":41,"volumeDm3":0.2,"d":500,"value":2.5},{"id":"old","materialType":"Monolithic","value":2.4},{"id":"other","materialType":"Brick","value":2}],"ccsRecords":[{"id":"c","bdSourceId":"b","materialType":"Monolithic","date":"2026-12-29","productionDate":"2026-12-28","customer":"A","batch":"B","sampleNo":"1","value":20,"peakLoadKn":100,"ccsOriginal1":9,"ccsOriginal2":10,"ccsOriginal3":11,"ccsFinal1":7,"ccsFinal2":8,"ccsFinal3":9,"ccsKgCm2":203.94},{"id":"legacy","length1":100,"volumeDm3":0.3,"materialType":"Monolithic"},{"id":"f","register":"finished","bdSourceId":"b","materialType":"Monolithic","date":"2026-12-29","productionDate":"2026-12-28","customer":"A","batch":"B","sampleNo":"1"}]}' WHERE Id=1;
IF (SELECT COUNT(*) FROM dbo.IFGLMonolithicBD)<>2 OR NOT EXISTS(SELECT 1 FROM dbo.IFGLMonolithicBD WHERE CalculatedBD=2.5 AND CalculatedVolumeDm3=0.2 AND MeanLengthMm=100 AND MeanBreadthMm=50 AND MeanDepthMm=40) THROW 51100,'BD failed',1;
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLMonolithicBD WHERE Id='old' AND BulkDensityGPerCm3=2.4) THROW 51101,'Legacy BD failed',1;
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLMonolithicCCS WHERE Id='c' AND SampleVolumeDm3=0.2 AND SampleBD=2.5 AND SampleWeightKg=0.5 AND CCSMPa=20 AND PeakLoadKN=100 AND OriginalLengthAvgCm=10 AND FinalLengthAvgCm=8 AND BDBreadthCm=5 AND LoadedAreaCm2=50 AND CalculatedCCSMPa=20 AND ABS(CalculatedCCSKgPerCm2-203.94)<0.000001 AND CCSKgPerCm2=203.94) THROW 51102,'CCS failed',1;
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLMonolithicCCS WHERE Id='legacy' AND SampleVolumeDm3=0.3) THROW 51103,'Legacy failed',1;
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLMonolithicCCS WHERE Id='f' AND SampleVolumeDm3 IS NULL) THROW 51104,'Cross-register match',1;
'@
'Monolithic BD, CCS, legacy data and register isolation passed'

Invoke-TestBatch @'
UPDATE dbo.IFGLState SET Json=JSON_MODIFY(Json,'$.greenEntries',JSON_QUERY(N'[{"materialType":"Brick","register":"inprocess","date":"2026-12-29","press":"P1","quality":"Q1","shape":"Taper","unitKg":2.5,"produced":1000,"corner":10,"segmented":2,"crack":3,"lamination":1,"laboratory":1,"rag":2,"others":1,"rejected":999},{"materialType":"Brick","register":"inprocess","date":"2026-12-29","press":"P1","quality":"Q1","shape":"Taper","unitKg":5,"produced":200,"corner":10,"segmented":2,"crack":3,"lamination":1,"laboratory":1,"rag":2,"others":1,"rejected":999},{"materialType":"Brick","register":"finished","date":"2026-12-29","press":"P1","quality":"Q1","shape":"Taper","unitKg":2.5,"produced":1000,"corner":10,"segmented":2,"crack":3,"lamination":1,"laboratory":1,"rag":2,"others":1,"rejected":999},{"materialType":"Monolithic","register":"inprocess","date":"2026-12-29","press":"P1","quality":"Q1","shape":"Taper","unitKg":2.5,"produced":1000,"corner":10,"segmented":2,"crack":3,"lamination":1,"laboratory":1,"rag":2,"others":1,"rejected":999}]')) WHERE Id=1;
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLBrickGreenTotals WHERE EntryCount=2 AND TotalProductionPieces=1200 AND TotalProductionMT=3.5 AND TotalRejectedPieces=40 AND TotalRejectedMT=0.15 AND TotalOKPieces=1160 AND TotalOKMT=3.35) THROW 51106,'Incorrect green totals or scope',1;
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLBrickGreenRejection WHERE CornerBreakMT=0.025 AND LaboratoryMT=0.0025 AND OKPieces=980) THROW 51107,'Incorrect category result',1;
IF (SELECT COUNT(*) FROM dbo.IFGLRegisterSectionPermissions WHERE SectionName='green')<>1 THROW 51108,'Incorrect permission',1;
'@
'Brick Inprocess totals, category weights and exclusions passed'
Invoke-TestBatch @'
UPDATE dbo.IFGLState SET Json=JSON_MODIFY(JSON_MODIFY(Json,'$.temperedEntries',JSON_QUERY(N'[{"materialType":"Brick","register":"finished","date":"2026-12-29","carNo":"002","unitKg":5,"produced":100,"corner":1,"segmented":0,"crack":4,"lamination":0,"laboratory":0,"rag":0,"others":0},{"materialType":"Brick","register":"inprocess","date":"2026-12-29","carNo":"002","unitKg":5,"produced":100,"corner":1,"segmented":0,"crack":4,"lamination":0,"laboratory":0,"rag":0,"others":0},{"materialType":"Monolithic","register":"finished","date":"2026-12-29","carNo":"002","unitKg":5,"produced":100,"corner":1,"segmented":0,"crack":4,"lamination":0,"laboratory":0,"rag":0,"others":0}]')),'$.departmentConfigs',JSON_QUERY(N'{"Brick":{"masters":{"presses":["P1"],"qualities":["Q1"]}},"Monolithic":{"masters":{"presses":["INVALID"]}}}')) WHERE Id=1;
IF (SELECT COUNT(*) FROM dbo.IFGLDepartmentMasters WHERE MasterKind='presses')<>1 THROW 51109,'Press scope failed',1;
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLBrickTemperedTotals WHERE EntryCount=1 AND TotalOKPieces=95 AND TotalRejectedMT=0.025) THROW 51110,'Tempered totals failed',1;
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLBrickRejectionDaily WHERE RegisterCode='finished' AND Equipment='002' AND RejectionPctPieces=5 AND RejectionPctMT=5) THROW 51111,'Trend failed',1;
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLBrickRejectionPareto WHERE RegisterCode='finished' AND PieceRank=1 AND Cause='Crack' AND CumulativePiecePct=80 AND CumulativeMTPct=80) THROW 51112,'Pareto failed',1;
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLBrickRejectionPareto WHERE RegisterCode='inprocess' AND PieceRank=1 AND Cause='Corner break' AND CumulativePiecePct=50) THROW 51113,'Green Pareto failed',1;
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLRegisterSectionPermissions WHERE Department='Brick' AND RegisterCode='finished' AND SectionName='tempered') THROW 51114,'Tempered permission failed',1;
'@
'Release 27 master, isolation, trends and Pareto checks passed'
Invoke-TestBatch @'
UPDATE dbo.IFGLState SET Json=JSON_MODIFY(Json,'$.bdRecords',JSON_QUERY(N'[{"id":"t","materialType":"Brick","register":"inprocess","brickWeightKg":5,"lengthMm":200,"breadth1Mm":110,"breadth2Mm":90,"depthMm":100,"value":999},{"id":"old","materialType":"Brick","value":2.3},{"materialType":"Brick","register":"finished"},{"materialType":"Monolithic"}]')) WHERE Id=1;
IF (SELECT COUNT(*) FROM dbo.IFGLBrickInprocessBD)<>2 OR NOT EXISTS(SELECT 1 FROM dbo.IFGLBrickInprocessBD WHERE Id='t' AND VolumeDm3=2 AND BulkDensityGPerCm3=2.5) THROW 51115,'Tapered volume and density failed',1;
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLBrickInprocessBD WHERE Id='old' AND BulkDensityGPerCm3=2.3) THROW 51116,'Legacy Brick BD failed',1;
IF EXISTS(SELECT 1 FROM dbo.IFGLRegisterSectionPermissions WHERE Department='Brick' AND RegisterCode='inprocess' AND SectionName IN ('ap','wa')) OR (SELECT COUNT(*) FROM dbo.IFGLRegisterSectionPermissions WHERE Department='Brick' AND RegisterCode='finished' AND SectionName IN ('ap','wa'))<>2 THROW 51117,'Brick section isolation failed',1;
'@
'Release 28 Brick density and permissions passed'
Invoke-TestBatch @'
UPDATE dbo.IFGLState SET Json=JSON_MODIFY(JSON_MODIFY(Json,'$.bdRecords',JSON_QUERY(N'[{"id":"b","materialType":"Brick","date":"2026-12-29","productionDate":"2026-12-28","customer":"C","batch":"A","sampleNo":"1","lengthMm":200,"breadth1Mm":110,"breadth2Mm":90,"depthMm":100,"brickWeightKg":5},{"materialType":"Casting Flux","register":"inprocess","massG":125,"pycnometerVolumeCm3":100},{"materialType":"Casting Flux","register":"finished","massG":225,"pycnometerVolumeCm3":100},{"materialType":"Casting Flux","id":"zero","massG":125,"pycnometerVolumeCm3":0},{"materialType":"Casting Flux","id":"old","value":1.3}]')),'$.ccsRecords',JSON_QUERY(N'[{"materialType":"Brick","register":"finished","id":"fg"},{"materialType":"Brick","id":"cc","bdSourceId":"b","date":"2026-12-29","productionDate":"2026-12-28","customer":"C","batch":"A","sampleNo":"1","peakLoadKn":100,"ccsOriginal1":9,"ccsOriginal2":10,"ccsOriginal3":11,"ccsFinal1":7,"ccsFinal2":8,"ccsFinal3":9}]')) WHERE Id=1;
IF (SELECT COUNT(*) FROM dbo.IFGLBrickInprocessCCS)<>1 OR NOT EXISTS(SELECT 1 FROM dbo.IFGLBrickInprocessCCS WHERE Id='cc' AND OriginalLengthAvgCm=10 AND FinalLengthAvgCm=8 AND BDBreadthCm=10 AND LoadedAreaCm2=100 AND ABS(CalculatedCCSKgPerCm2-101.97)<0.000001 AND CalculatedCCSMPa=10) THROW 51118,'Brick CCS failure',1;
IF NOT EXISTS (SELECT 1 FROM dbo.IFGLCastingFluxBD WHERE RegisterCode='finished' AND CalculatedBD=2.25) OR NOT EXISTS (SELECT 1 FROM dbo.IFGLCastingFluxBD WHERE RegisterCode='inprocess' AND CalculatedBD=1.25) OR NOT EXISTS (SELECT 1 FROM dbo.IFGLCastingFluxBD WHERE Id='zero' AND CalculatedBD IS NULL) OR NOT EXISTS (SELECT 1 FROM dbo.IFGLCastingFluxBD WHERE Id='old' AND BulkDensityGPerCm3=1.3) THROW 51119,'Flux BD failure',1;
'@
'Release 29 Brick CCS and Casting Flux BD passed'
Invoke-TestBatch @'
UPDATE dbo.IFGLState SET Json=JSON_MODIFY(Json,'$.flowabilityRecords',JSON_QUERY(N'[{"materialType":"Casting Flux","register":"inprocess","mcPercent":0.35},{"materialType":"Casting Flux","register":"finished","mcPercent":0.75},{"materialType":"Casting Flux","id":"legacy"}]')) WHERE Id=1;
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLFluxFlowability WHERE RegisterCode='inprocess' AND MCPercent=0.35) OR NOT EXISTS(SELECT 1 FROM dbo.IFGLFluxFlowability WHERE RegisterCode='finished' AND MCPercent=0.75) OR NOT EXISTS(SELECT 1 FROM dbo.IFGLFluxFlowability WHERE Id='legacy' AND MCPercent IS NULL) THROW 51120,'Casting Flux MC failed',1;
'@
'Casting Flux M/C passed'
Invoke-TestBatch @'
UPDATE dbo.IFGLState SET Json=JSON_MODIFY(Json,'$.monoRejections',JSON_QUERY(N'[{"materialType":"Monolithic","register":"inprocess","produced":100,"rejected":8,"reason":"Moisture","uom":"kg"},{"materialType":"Monolithic","register":"inprocess","produced":50,"rejected":2,"reason":"Packing","uom":"kg"},{"materialType":"Monolithic","register":"finished","produced":50,"rejected":10,"reason":"Packing","uom":"kg"},{"materialType":"Monolithic","register":"inprocess","produced":50,"rejected":1,"reason":"Packing","uom":"MT"}]')) WHERE Id=1;
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLMonolithicRejection WHERE OKQty=92) OR NOT EXISTS(SELECT 1 FROM dbo.IFGLMonolithicRejectionPareto WHERE RegisterCode='inprocess' AND UOM='kg' AND CauseRank=1 AND CumulativePct=80) OR (SELECT COUNT(*) FROM dbo.IFGLRegisterSectionPermissions WHERE SectionName='rejection' AND Department='Monolithic')<>2 THROW 51121,'Monolithic rejection failed',1;
'@
'Monolithic rejection and Pareto passed'
Invoke-TestBatch @'
UPDATE dbo.IFGLState SET Json=JSON_MODIFY(Json,'$.fluxRejections',JSON_QUERY(N'[{"materialType":"Casting Flux","register":"inprocess","produced":100,"rejected":8,"reason":"Moisture","uom":"kg"},{"materialType":"Casting Flux","register":"inprocess","produced":50,"rejected":2,"reason":"Packing","uom":"kg"},{"materialType":"Casting Flux","register":"finished","produced":50,"rejected":10,"reason":"Packing","uom":"kg"},{"materialType":"Casting Flux","register":"inprocess","produced":50,"rejected":1,"reason":"Packing","uom":"MT"}]')) WHERE Id=1;
IF NOT EXISTS(SELECT 1 FROM dbo.IFGLCastingFluxRejection WHERE OKQty=92 AND RegisterCode='inprocess') OR NOT EXISTS(SELECT 1 FROM dbo.IFGLCastingFluxRejectionPareto WHERE RegisterCode='inprocess' AND UOM='kg' AND CauseRank=1 AND CumulativePct=80) OR (SELECT COUNT(*) FROM dbo.IFGLRegisterSectionPermissions WHERE SectionName='rejection' AND Department='Casting Flux')<>2 OR (SELECT COUNT(*) FROM dbo.IFGLMonolithicRejection)<>4 OR (SELECT COUNT(*) FROM dbo.IFGLCastingFluxRejection)<>4 THROW 51122,'Casting Flux rejection failed',1;
'@
'Casting Flux rejection and Pareto passed'
}finally{$c.ChangeDatabase('master');Invoke-TestBatch "DROP DATABASE [$db]";$c.Close()}







