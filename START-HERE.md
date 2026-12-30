# IFGL Lab Register | Microsoft Azure deployment

This folder is for Azure public cloud. It is separate from the local demo. It contains no lab records, account passwords or preconfigured tenant. Use a new, dedicated resource group and an empty database for the first installation.

## Before you run anything

Use Windows with PowerShell 7.2 or newer, Azure CLI and Node.js 24 LTS. Use an interactive Microsoft Entra user with permission to create a resource group, App Service, a managed identity and Azure SQL, and to administer the SQL database. Register Microsoft.Web and Microsoft.Sql in the subscription. Check region availability and your organization’s security and data residency rules.

The create command provisions paid resources. It creates a Linux B1 App Service plan with one worker, an HTTPS web app and a Standard S0 Azure SQL Database on an Entra-only logical server. Review pricing before running. The public web endpoint is protected by application login. SQL uses a public endpoint restricted by IP rules. This is not a private endpoint design. Use an approved network deployment instead if public endpoints are prohibited.

## First installation

Extract the entire deployment kit to a short writable path. Open PowerShell 7 in that folder. Replace every example value below. Use your workstation’s public egress IPv4, not its local address. Use a globally unique lowercase name without a trailing hyphen. Choose a new group.

~~~powershell
az login
az account show --output table
az webapp list-runtimes --os linux --output table
$deploy = @{
 Subscription = 'YOUR-SUBSCRIPTION-ID'
 Group        = 'rg-ifgl-lab-new'
 Name         = 'ifgl-lab-unique123'
 Location     = 'centralindia'
 ClientIPv4   = '203.0.113.10'
}
./Deploy-Azure.ps1 @deploy -Create
~~~

Confirm Node 24 LTS is offered before creating resources. The example IP is documentation-only. The script scopes CLI commands to the subscription you specify. It configures the signed-in user as SQL Entra administrator. It adds the app’s possible outbound IPv4 addresses to the SQL firewall. The installer allows the workstation temporarily and removes its temporary rule in a finally block. If interrupted, check for and remove any setup- rules left behind. Network rules may take several minutes to propagate.

When prompted, enter a new random setup token of at least 32 characters from a password manager. Keep it private. This is separate from the administrator password. The script sets the token as an App Service setting, creates the SQL views and schema, grants the web identity the ifgl_app database role, deploys IFGL-WebApp.zip and checks /healthz.

## Finish setup

1. Open the HTTPS address printed by the script. Confirm the hostname belongs to your subscription.
2. Enter the setup token and create the first Administrator with a unique password. Sign in under Admin using Admin 01.
3. Remove the bootstrap setting once the account is working. This restarts the site. Sign in again.
~~~powershell
./Deploy-Azure.ps1 @deploy -RemoveSetupToken
~~~
4. Create users from the register selection page. Check both registers in each department. Confirm specifications and drawings stay separate where configured. Verify a non-administrator cannot manage users. Test reports and exports before accepting the installation.
5. Review SQL backup retention, restore procedures, monitoring, application access restrictions and any required independent security review before using real data. There is no automatic transfer of browser-local records or passwords.

## Updating and troubleshooting

For an existing installation use the same parameters without -Create. This updates the identified web app and applies the schema to IFGLRefractoryLab on the server named NAME-sql. Use only your dedicated IFGL resources. Back up the database and retain the previous ZIP before upgrading. Leave the token prompt blank for an initialized system. If setup failed partway through, inspect what Azure created first. Complete missing resources before retrying. Failed runs do not delete paid resources.

The deployment uses the actual default hostname, including Azure’s generated suffix. Set APP_ORIGIN to the exact HTTPS origin if moving to a custom domain. Sessions are in memory. Keep one app worker and one Node process. Restarts require another login. A failed health check warrants checking App Service logs, SQL firewall rules, managed identity, database role and the schema version. If a web app identity changes, have the DBA check the existing ifgl_web mapping before changing it.

## Files and rebuild

- IFGL-WebApp.zip is the ready-to-upload runtime archive. It includes dependencies at the ZIP root. Do not upload the outer kit as an App Service ZIP.
- app contains the editable source. After editing, run ./Build.ps1 with npm available before deploying. It installs locked dependencies, validates the app and regenerates the ZIP and SQL. Deploy-Azure.ps1 extracts dependencies for the SQL helper from the ZIP when needed.
- Azure-SQL.sql is a combined, ordered schema and reporting installer for the selected Azure SQL database. It includes 02 and 04 through 22. It excludes master database creation and local SQL Server backup commands. The script uses GO separators. initialize.mjs also binds the managed identity, which running the SQL file alone does not do.
- Configuration uses NODE_ENV=production, IFGL_DB_PROVIDER=sqlserver, IFGL_SQL_AUTH=managed-identity, IFGL_SQL_SERVER, IFGL_SQL_DATABASE and APP_ORIGIN. Startup is node azure.mjs. The runtime port is provided by App Service. Do not enter a SQL password.
- validate.mjs checks configuration, SQL batch shape and HTTP responses using a temporary SQLite database. It is not an Azure integration test.
- Microsoft references: https://learn.microsoft.com/azure/app-service/deploy-run-package and https://learn.microsoft.com/azure/app-service/tutorial-connect-msi-azure-database
