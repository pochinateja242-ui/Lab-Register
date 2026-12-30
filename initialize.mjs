import sql from './app/node_modules/mssql/index.js';
import {readFile} from 'node:fs/promises';
const [server,database,principal]=process.argv.slice(2);
if(!/^[a-z0-9-]+\.database\.windows\.net$/i.test(server)||!database||database.toLowerCase()==='master'||!/^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(principal))throw Error('Invalid Azure SQL target or identity.');
const token=(await (async()=>{let t='';for await(const chunk of process.stdin)t+=chunk;return t})()).trim();
if(!token)throw Error('Sign in using Azure CLI as the SQL Entra administrator.');
const pool=await new sql.ConnectionPool({server,database,authentication:{type:'azure-active-directory-access-token',options:{token}},options:{encrypt:true,trustServerCertificate:false,abortTransactionOnError:true},pool:{max:1},requestTimeout:120000}).connect();
try{
 const script=await readFile(new URL('Azure-SQL.sql',import.meta.url),'utf8');
 for(const batch of script.split(/^GO\s*$/mi))if(batch.trim())await pool.request().batch(batch);
 await pool.request().input('principal',sql.UniqueIdentifier,principal).query(`
 DECLARE @sid binary(16)=CONVERT(binary(16),@principal);
 IF EXISTS(SELECT 1 FROM sys.database_principals WHERE name=N'ifgl_web' AND sid<>@sid)
 THROW 51001,'Different application identity already mapped. Check the target database.',1;
 IF USER_ID(N'ifgl_web') IS NULL BEGIN
 DECLARE @ddl nvarchar(400)=N'CREATE USER [ifgl_web] WITH SID = '+CONVERT(varchar(34),@sid,1)+N', TYPE = E';
 EXEC sp_executesql @ddl;
 END;
 IF IS_ROLEMEMBER('ifgl_app','ifgl_web')<>1 OR IS_ROLEMEMBER('ifgl_app','ifgl_web') IS NULL
 BEGIN
 IF NOT EXISTS(SELECT 1 FROM sys.database_role_members WHERE role_principal_id=USER_ID('ifgl_app') AND member_principal_id=USER_ID('ifgl_web'))
 ALTER ROLE [ifgl_app] ADD MEMBER [ifgl_web];
 END;`);
 console.log('Azure SQL schema and application identity ready.');
}finally{await pool.close()}
