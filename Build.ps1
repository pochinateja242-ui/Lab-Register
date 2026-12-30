#requires -Version 7.2
param([switch]$ReuseDependencies)
$ErrorActionPreference='Stop'
Push-Location $PSScriptRoot
try{
 $scripts=Get-ChildItem sqlserver -Filter '*.sql' | Where-Object {$_.Name -match '^(02|0[4-9]|1[0-9]|2[0-9]|3[0-2])-' } | Sort-Object Name
 if($scripts.Count -ne 30){throw 'Expected schema 02 and reporting scripts 04 through 32.'}
 $batches=foreach($script in $scripts){
  $s=[IO.File]::ReadAllText($script.FullName).Trim()
  if($s -match '(?im)^\s*(USE |CREATE DATABASE |BACKUP |RESTORE )'){throw "Non-Azure command in $script"}
  "-- $($script.Name)" + [Environment]::NewLine + $s
  if($s -notmatch '(?i)\nGO$'){'GO'}
 }
 $batches | Set-Content Azure-SQL.sql -Encoding utf8NoBOM
 Push-Location app
 try{
  if(!$ReuseDependencies){
   & npm.cmd ci --omit=dev --ignore-scripts --no-audit --no-fund
   if($LASTEXITCODE){throw 'npm ci failed'}
  }
 }finally{Pop-Location}
 & node validate.mjs
 if($LASTEXITCODE){throw 'Validation failed'}
 $file=Join-Path $PSScriptRoot 'IFGL-WebApp.zip'
 $stream=[IO.File]::Open($file,'Create')
 try{
  $archive=[IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Create)
  try{
   $base=(Resolve-Path app).Path
   foreach($item in Get-ChildItem app -File -Recurse -Force){
    $name=[IO.Path]::GetRelativePath($base,$item.FullName).Replace('\','/')
    if($name -match '^node_modules/(\.bin/|node-win-x64/|\.package-lock.json$)'){continue}
    if($name -notmatch '^(dist/|node_modules/|[a-z-]+\.mjs$|package(-lock)?\.json$)' -or $name -match '(^|/)\.env($|\.)|\.sqlite|\.node$'){throw "Unexpected file $name"}
    [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,$item.FullName,$name) | Out-Null
   }
  }finally{$archive.Dispose()}
 }finally{$stream.Dispose()}
 Get-FileHash $file,Azure-SQL.sql | Format-Table -AutoSize
}finally{Pop-Location}








