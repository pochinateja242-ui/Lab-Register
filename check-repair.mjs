import assert from 'node:assert/strict';
import {SqlServerRepository} from './app/sqlserver-database.mjs';
import {createAuth} from './app/auth.mjs';
const r=new SqlServerRepository({},{});let calls=0;
r.query=async(_,sql)=>{assert.match(sql,/IFGLState/);if(!calls++)throw Object.assign(Error(),{number:40613});return {recordset:[{Revision:0}]}};
assert.equal(await r.health(),true);assert.equal(calls,2);
r.query=async()=>({recordset:[]});await assert.rejects(r.health(),/Missing SQL/);
for(const exists of [true,false]){
 r.query=async(_,sql)=>{assert.match(sql,/SELECT TOP\(1\) 1 AS Present FROM dbo.IFGLUsers/);return {recordset:exists?[{Present:1}]:[]}};
 const auth=createAuth({store:r.accountStore()});
 const response=await auth.handle(new Request('https://example.org/api/auth/status'),'test');
 assert.equal((await response.json()).setupRequired,!exists);
}
calls=0;r.query=async()=>{calls++;throw Object.assign(Error('permission'),{number:229})};await assert.rejects(r.health(),/permission/);assert.equal(calls,1);
console.log('Read recovery, missing state, sign-in status and permission tests passed');
