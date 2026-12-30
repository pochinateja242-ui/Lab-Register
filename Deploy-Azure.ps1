#requires -Version 7.2
[CmdletBinding()]
param(
 [Parameter(Mandatory)][string]$Subscription,
 [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z0-9._-]+$')][string]$Group,
 [Parameter(Mandatory)][ValidatePattern('^[a-z][a-z0-9-]{3,38}[a-z0-9]$')][string]$Name,
 [Parameter(Mandatory)][ValidatePattern('^[a-z0-9]+$')][string]$Location,
 [Parameter(Mandatory)][ipaddress]$ClientIPv4,
 [switch]$Create,
 [switch]$RemoveSetupToken
)
$ErrorActionPreference='Stop'
function Invoke-CloudCommand {
 $lines=& az @args --subscription $Subscription --only-show-errors
 if($LASTEXITCODE -ne 0){throw 'Azure CLI command failed. Check the preceding message.'}
 return $lines
}
if($ClientIPv4.AddressFamily -ne 'InterNetwork' -or $ClientIPv4.ToString() -eq '0.0.0.0'){throw 'Use the public IPv4 of this workstation.'}
$server="$Name-sql"
$db='IFGLRefractoryLab'
$web=@('-g',$Group,'-n',$Name)
if($RemoveSetupToken){
 Invoke-CloudCommand webapp config appsettings delete @web --setting-names IFGL_SETUP_TOKEN -o none
 return
}
$null=Get-Command az,node
if([int](& node -p "process.versions.node.split('.')[0]") -lt 24){throw 'Install Node.js 24 or later.'}
$zip=Join-Path $PSScriptRoot 'IFGL-WebApp.zip'
if(!(Test-Path $zip)){throw 'Run Build.ps1 first.'}
if(!(Test-Path (Join-Path $PSScriptRoot 'app/node_modules/mssql/index.js'))){
 $runtime=Join-Path $PSScriptRoot 'app'
 $reader=[IO.Compression.ZipFile]::OpenRead($zip)
 try{
  foreach($entry in $reader.Entries){
   if(!$entry.FullName.StartsWith('node_modules/') -or !$entry.Name){continue}
   $target=[IO.Path]::GetFullPath((Join-Path $runtime $entry.FullName))
   if(!$target.StartsWith((Join-Path $runtime 'node_modules')+[IO.Path]::DirectorySeparatorChar)){throw 'Invalid archive path.'}
   [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target)) | Out-Null
   [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$target,$false)
  }
 }finally{$reader.Dispose()}
}
if($Create){
 if((Invoke-CloudCommand group exists -n $Group -o tsv) -eq 'true'){throw 'Use a new dedicated resource group for -Create. Omit -Create for prepared resources.'}
 $me=(Invoke-CloudCommand ad signed-in-user show -o json | Out-String | ConvertFrom-Json)
 if(!$me.id -or !$me.userPrincipalName){throw 'Sign in interactively as an Entra user.'}
 Invoke-CloudCommand group create -n $Group -l $Location -o none
 Invoke-CloudCommand sql server create -g $Group -n $server -l $Location --enable-ad-only-auth --external-admin-principal-type User --external-admin-name $me.userPrincipalName --external-admin-sid $me.id --minimal-tls-version 1.2 -o none
 Invoke-CloudCommand sql db create -g $Group -s $server -n $db --service-objective S0 -o none
 Invoke-CloudCommand appservice plan create -g $Group -n "$Name-plan" -l $Location --is-linux --sku B1 --number-of-workers 1 -o none
 Invoke-CloudCommand webapp create @web --plan "$Name-plan" --runtime 'NODE:24-lts' -o none
}
$site=Invoke-CloudCommand webapp show @web -o json | Out-String | ConvertFrom-Json
if(!$site.reserved -or !$site.defaultHostName){throw 'Expected a Linux web app.'}
$hostName=$site.defaultHostName
$principal=Invoke-CloudCommand webapp identity assign @web --query principalId -o tsv
if(!$principal){throw 'Could not assign system identity.'}
$ips=$site.possibleOutboundIpAddresses.Split(',') | Sort-Object -Unique
if(!$ips -or $ips.Count -gt 240){throw 'Review outbound addresses before continuing.'}
foreach($ip in $ips){
 if(!$ip -or $ip -eq '0.0.0.0'){throw 'Invalid outbound IP.'}
 Invoke-CloudCommand sql server firewall-rule create -g $Group -s $server -n ("ifgl-"+$ip.Replace('.','-')) --start-ip-address $ip --end-ip-address $ip -o none
}
$rule='setup-'+[guid]::NewGuid().ToString('N')
try{
 Invoke-CloudCommand sql server firewall-rule create -g $Group -s $server -n $rule --start-ip-address $ClientIPv4.ToString() --end-ip-address $ClientIPv4.ToString() -o none
 for($i=1;$i -le 6;$i++){
  Invoke-CloudCommand account get-access-token --resource https://database.windows.net/ --query accessToken -o tsv | & node (Join-Path $PSScriptRoot 'initialize.mjs') "$server.database.windows.net" $db $principal
  if($LASTEXITCODE -eq 0){break}
  if($i -eq 6){throw 'SQL initialization failed.'}
  Start-Sleep -Seconds 20
 }
}finally{
 Invoke-CloudCommand sql server firewall-rule delete -g $Group -s $server -n $rule -o none
}
Invoke-CloudCommand webapp update @web --https-only true -o none
Invoke-CloudCommand webapp config set @web --linux-fx-version 'NODE|24-lts' --startup-file 'node azure.mjs' --always-on true --min-tls-version 1.2 --ftps-state Disabled -o none
$settingsFile=[IO.Path]::GetTempFileName()
try{
 '{"healthCheckPath":"/healthz"}' | Set-Content -LiteralPath $settingsFile -Encoding utf8NoBOM
 Invoke-CloudCommand webapp config set @web --generic-configurations "@$settingsFile" -o none
}finally{Remove-Item -LiteralPath $settingsFile -Force}
$cfg=@{NODE_ENV='production';APP_ORIGIN="https://$hostName";IFGL_DB_PROVIDER='sqlserver';IFGL_SQL_AUTH='managed-identity';IFGL_SQL_SERVER="$server.database.windows.net";IFGL_SQL_DATABASE=$db;WEBSITE_RUN_FROM_PACKAGE='1';SCM_DO_BUILD_DURING_DEPLOYMENT='false'}
$secret=Read-Host 'First install: enter a random setup token (32+ characters). Existing configured database: press Enter' -MaskInput
if($secret.Length -gt 0 -and $secret.Length -lt 32){throw 'Token too short.'}
if(!$secret -and $Create){throw 'A new installation needs a setup token.'}
if($secret){$cfg.IFGL_SETUP_TOKEN=$secret}
$tmp=[IO.Path]::GetTempFileName()
try{
 $cfg | ConvertTo-Json | Set-Content -LiteralPath $tmp -Encoding utf8NoBOM
 Invoke-CloudCommand webapp config appsettings set @web --settings "@$tmp" -o none
}finally{Remove-Item -LiteralPath $tmp -Force}
Invoke-CloudCommand webapp deploy @web --src-path $zip --type zip --timeout 600000 -o none
for($i=1;$i -le 24;$i++){
 try{
  $health=Invoke-RestMethod "https://$hostName/healthz" -TimeoutSec 15
  if($health.status -eq 'ok'){Write-Host "Ready: https://$hostName/";return}
 }catch{if($i -eq 24){throw}}
 Start-Sleep -Seconds 10
}
throw 'Health check failed. Review App Service logs.'
