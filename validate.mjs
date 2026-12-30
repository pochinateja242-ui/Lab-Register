import assert from 'node:assert/strict';
import {readConfig} from './app/config.mjs';
import {createApplication} from './app/app-server.mjs';
import sql from './app/node_modules/mssql/index.js';
import {readFile} from 'node:fs/promises';
const cfg=readConfig({NODE_ENV:'production',APP_ORIGIN:'https://training.azurewebsites.net',PORT:'8080',IFGL_DB_PROVIDER:'sqlserver',IFGL_SQL_AUTH:'managed-identity',IFGL_SQL_SERVER:'training.database.windows.net',IFGL_SQL_DATABASE:'IFGLRefractoryLab'});
assert.equal(cfg.sql.authentication.type,'azure-active-directory-msi-app-service');
assert.equal(cfg.sql.options.trustServerCertificate,false);
assert.equal(cfg.port,8080);
assert.ok(new sql.ConnectionPool(cfg.sql));
const script=await readFile(new URL('./Azure-SQL.sql',import.meta.url),'utf8');
assert.match(script,/finishedBrickSpecifications/);
assert.match(script,/finishedSpecifications/);
assert.match(script,/IFGLRegisterAudit/);
assert.doesNotMatch(script,/^\s*(USE |CREATE DATABASE |BACKUP |RESTORE )/im);
for(const batch of script.split(/^GO\s*$/mi)){
 const clean=batch.replace(/^\s*--.*$/gm,'').trim();
 if(/CREATE OR ALTER (VIEW|TRIGGER)/i.test(clean))assert.match(clean,/^CREATE OR ALTER (VIEW|TRIGGER)/i);
}
import {mkdtemp,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import path from 'node:path';
const temp=await mkdtemp(path.join(tmpdir(),'ifgl-smoke-'));
const app=await createApplication({production:false,provider:'sqlite',dbFile:path.join(temp,'check.sqlite'),origin:'http://127.0.0.1',bootstrapToken:null});
try{
 await new Promise(resolve=>app.server.listen(0,'127.0.0.1',resolve));
 for(const path of ['/','/healthz','/api/auth/status','/register-home.js','/Manrope.ttf']){
 const res=await fetch('http://127.0.0.1:'+app.server.address().port+path);assert.equal(res.status,200,path);await res.arrayBuffer();
 }
}finally{app.server.close();await app.repo.close();await rm(temp,{recursive:true,force:true})}
console.log('Configuration, SQL batch structure and local HTTP checks passed.')
