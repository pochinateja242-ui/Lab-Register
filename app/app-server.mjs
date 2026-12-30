import {createDepartmentService} from './department-service.mjs';
import http from 'node:http';
import {readFile} from 'node:fs/promises';
import path from 'node:path';
import {createAuth} from './auth.mjs';
import {DatabaseRepository} from './database.mjs';
import {createLabService} from './lab-service.mjs';
import {SqlServerRepository} from './sqlserver-database.mjs';
import {readConfig} from './config.mjs';
export async function createApplication(config=readConfig()){
const repo=(config.provider==='sqlserver'?await SqlServerRepository.connect(config.sql):new DatabaseRepository(config.dbFile));try{await repo.verify();if(config.production&&!(await repo.users()).length&&(!config.bootstrapToken||config.bootstrapToken.length<32))throw Error('Set a random IFGL_SETUP_TOKEN of at least 32 characters before first production startup.');}catch(error){await repo.close();throw error;}
const auth=createAuth({store:repo.accountStore(),secureCookies:config.production,bootstrapToken:config.bootstrapToken}),lab=createDepartmentService({repo,identity:auth.identity}),root=path.resolve(import.meta.dirname,'dist');
const security={'X-Content-Type-Options':'nosniff','Referrer-Policy':'same-origin','X-Frame-Options':'SAMEORIGIN','Permissions-Policy':'camera=(), microphone=(), geolocation=()','Content-Security-Policy':"default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; font-src 'self' https://fonts.gstatic.com; img-src 'self' data: blob:; frame-src 'self' blob:; connect-src 'self'; object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'self'"};if(config.production)security['Strict-Transport-Security']='max-age=31536000';
const server=http.createServer(async(req,res)=>{try{
 res.setHeader('X-Request-ID',crypto.randomUUID());for(const [k,v]of Object.entries(security))res.setHeader(k,v);
 if(!req.url.startsWith('/')||req.url.startsWith('//')){res.writeHead(400).end();return;}const url=new URL(req.url,config.origin);
 if(url.pathname==='/healthz'){await repo.health();res.writeHead(200,{'Content-Type':'application/json','Cache-Control':'no-store'}).end('{"status":"ok"}');return;}
 if(url.pathname.startsWith('/api/')){
  if(!['GET','HEAD'].includes(req.method)&&req.headers.origin!==undefined&&req.headers.origin!==config.origin){res.writeHead(403,{'Content-Type':'application/json'}).end('{"error":"Origin not permitted."}');return;}
  let length=0;const chunks=[];for await(const chunk of req){length+=chunk.length;if(length>8*1024*1024){res.writeHead(413,{'Content-Type':'application/json'}).end('{"error":"Request exceeds 8 MB."}');return;}chunks.push(chunk);}
  const request=new Request(url,{method:req.method,headers:req.headers,...(!['GET','HEAD'].includes(req.method)?{body:Buffer.concat(chunks)}:{})}),response=await(url.pathname.startsWith('/api/lab/')?lab(request):auth.handle(request,req.socket.remoteAddress||'local'));res.writeHead(response.status,Object.fromEntries(response.headers));res.end(await response.text());return;
 }
 if(!['GET','HEAD'].includes(req.method)){res.writeHead(405).end();return;}const file=path.resolve(root,'.'+decodeURIComponent(url.pathname==='/'?'/index.html':url.pathname));if(!file.startsWith(root+path.sep)){res.writeHead(403).end();return;}const body=await readFile(file);res.writeHead(200,{'Content-Type':({'.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8','.svg':'image/svg+xml','.png':'image/png','.ttf':'font/ttf'})[path.extname(file)]||'application/octet-stream','Cache-Control':'no-cache'});res.end(req.method==='HEAD'?undefined:body);
 }catch(e){const missing=e.code==='ENOENT';res.writeHead(missing?404:500,{'Content-Type':'application/json'}).end(JSON.stringify({error:missing?'Not found.':'Server error.'}));if(!missing)console.error(JSON.stringify({level:'error',message:e.message}));}});
server.requestTimeout=30000;server.headersTimeout=15000;server.maxRequestsPerSocket=1000;return {server,repo,auth};
}
