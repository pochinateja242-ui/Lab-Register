import {loginProfiles,profilesForRole,assignLegacyProfiles} from './dist/login-profiles.js';
import {laboratoryMaterials} from './dist/laboratory-access.js';
import {randomBytes,randomUUID,scrypt as scryptCallback,timingSafeEqual,createHash} from 'node:crypto';
import {promisify} from 'node:util';
const scrypt=promisify(scryptCallback);
export const USER_ROLES=['Operator','Lab In Charge','Lab Head','Administrator'];
export const ROLE_LIMITS={'Operator':null,'Lab In Charge':15,'Lab Head':2,'Administrator':2};
const safe=u=>Object.fromEntries(['loginProfile','department','laboratory','id','loginId','email','displayName','role','active','mustChangePassword','deletedAt','createdAt','updatedAt'].map(k=>[k,u[k]??null]));
const digest=s=>createHash('sha256').update(s).digest('hex');
class AuthError extends Error{constructor(status,message){super(message);this.status=status;}}
const fail=(s,m)=>{throw new AuthError(s,m);};
function passwordValid(password){if(typeof password!=='string'||password.length<12||password.length>128)fail(400,'Use a password of 12–128 characters.');}
export async function hashPassword(password){passwordValid(password);const salt=randomBytes(16).toString('hex'),hash=await scrypt(password,salt,64,{N:32768,r:8,p:1,maxmem:64*1024*1024});return {salt,hash:hash.toString('hex')};}
export async function verifyPassword(password,stored){if(typeof password!=='string'||password.length>128||!stored?.salt||!stored?.hash)return false;const hash=await scrypt(password,stored.salt,64,{N:32768,r:8,p:1,maxmem:64*1024*1024});const expected=Buffer.from(stored.hash,'hex');return hash.length===expected.length&&timingSafeEqual(hash,expected);}
export function createAuth({store,now=()=>Date.now(),secureCookies=false,bootstrapToken=null}){
 const sessions=new Map(),attempts=new Map();let queue=Promise.resolve();
 const json=(body,status=200,cookie)=>new Response(JSON.stringify(body),{status,headers:{'Content-Type':'application/json','Cache-Control':'no-store','X-Content-Type-Options':'nosniff',...(cookie?{'Set-Cookie':cookie}:{})}});
 const cookie=(token,age=28800)=>`ifgl_session=${token}; HttpOnly; SameSite=Strict; Path=/; Max-Age=${age}${secureCookies?'; Secure':''}`;
 const revoke=id=>{for(const [key,s]of sessions)if(s.userId===id)sessions.delete(key);};
 async function identity(request,data){const token=(request.headers.get('cookie')||'').split(';').map(s=>s.trim()).find(s=>s.startsWith('ifgl_session='))?.slice(13);const key=token?digest(token):null,s=key?sessions.get(key):null;if(!s||s.expires<=now()){if(key)sessions.delete(key);return null;}return data.users.find(u=>u.id===s.userId&&u.active&&!u.deletedAt)||null;}
 const publicIdentity=async request=>{const data=assignLegacyProfiles(await store.read());const user=await identity(request,data);return user?safe(user):null;};
 const handle=(request,client='local')=>{const result=queue.then(()=>dispatch(request,client));queue=result.catch(()=>{});return result;};
 function validateUser(b,data,old){
  const loginId=String(b.loginId??old?.loginId??'').trim(),email=String(b.email??old?.email??'').trim().toLowerCase(),displayName=String(b.displayName??old?.displayName??'').trim(),role=b.role??old?.role,active=b.active??old?.active??true;
  if(!/^[A-Za-z0-9][A-Za-z0-9._ -]{2,63}$/.test(loginId))fail(400,'Login ID must be 3–64 letters, digits, spaces, dots, underscores or hyphens.');
  if(!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)||email.length>254)fail(400,'Enter a valid email address.');
  if(!displayName||displayName.length>100||!USER_ROLES.includes(role)||typeof active!=='boolean')fail(400,'Enter a display name, valid role and account status.');
  if(data.users.some(u=>u.id!==old?.id&&(u.loginId.toLowerCase()===loginId.toLowerCase()||u.email.toLowerCase()===email)))fail(409,'Login ID or email is already registered, including deleted accounts. Restore the existing account if needed.');
  const limit=ROLE_LIMITS[role];if(active&&limit!==null&&data.users.filter(u=>u.id!==old?.id&&u.active&&!u.deletedAt&&u.role===role).length>=limit)fail(409,`The active ${role} limit is ${limit}. Deactivate another account first.`);
  if(old?.role==='Administrator'&&old.active&&!old.deletedAt&&(!active||role!=='Administrator')&&!data.users.some(u=>u.id!==old.id&&u.active&&!u.deletedAt&&u.role==='Administrator'))fail(409,'The last active Administrator cannot be disabled or demoted.');
  const department=b.department??old?.department??(['Brick','Monolithic','Casting Flux'].includes(old?.laboratory)?old.laboratory:null);if(department!==null&&!['Brick','Monolithic','Casting Flux',''].includes(department))fail(400,'Choose Brick, Monolithic or Casting Flux.');let laboratory=['Administrator','Lab Head'].includes(role)?'Both':b.department!==undefined?(department||null):b.laboratory??old?.laboratory??null;if(!['Both','Monolithic','Brick','Casting Flux',null,''].includes(laboratory)||(!['Administrator','Lab Head'].includes(role)&&laboratory==='Both'))fail(400,'Assign Brick, Monolithic or Casting Flux to this account.');const group=['Administrator','Lab Head'].includes(role)?'Admin':department||laboratory;const others=data.users.filter(u=>u.id!==old?.id&&(['Administrator','Lab Head'].includes(u.role)?'Admin':u.department||u.laboratory)===group);const chosen=b.loginProfile!==undefined?(b.loginProfile||null):(old?.role===role?old.loginProfile:null)||profilesForRole(role).find(profile=>!others.some(u=>u.loginProfile===profile))||null;if(chosen&&loginProfiles[chosen]!==role)fail(400,'Choose a login profile matching this role.');if(chosen&&others.some(u=>u.loginProfile===chosen&&!u.deletedAt))fail(409,'This login profile is already assigned in the selected department.');return {loginId,email,displayName,role,active,loginProfile:chosen,department:department||null,laboratory:laboratory||null};
 }
 async function dispatch(request,client){try{
  const path=new URL(request.url).pathname.replace(/\/$/,''),method=request.method;if(path==='/api/auth/status'&&method==='GET'&&store.hasUsers)return json({setupRequired:!(await store.hasUsers()),setupTokenRequired:Boolean(bootstrapToken)});const data=assignLegacyProfiles(await store.read());data.audit||=[];
  if(method!=='GET'&&request.headers.get('x-ifgl-request')!=='1')fail(403,'Same-origin application request required.');
  async function body(allowed){let b;try{const raw=await request.text();if(Buffer.byteLength(raw)>16384)fail(413,'Request too large.');b=JSON.parse(raw);}catch(e){if(e instanceof AuthError)throw e;fail(400,'Invalid JSON.');}if(!b||Array.isArray(b)||typeof b!=='object'||Object.keys(b).some(k=>!allowed.includes(k)))fail(400,'Unexpected input field.');return b;}
  const record=async(action,actor,userId)=>{data.audit.unshift({id:randomUUID(),at:new Date(now()).toISOString(),action,actorId:actor,userId});await store.write(data);};
  if(path==='/api/auth/status'&&method==='GET')return json({setupRequired:data.users.length===0,setupTokenRequired:Boolean(bootstrapToken)});
  if(path==='/api/auth/setup'&&method==='POST'){
   if(data.users.length)fail(409,'Initial Administrator already exists.');const b=await body(['loginId','email','displayName','password','setupToken']);if(bootstrapToken&&(!b.setupToken||!timingSafeEqual(Buffer.from(digest(String(b.setupToken)),'hex'),Buffer.from(digest(bootstrapToken),'hex'))))fail(403,'Invalid initial setup token.');const fields=validateUser({...b,role:'Administrator',active:true},data);const u={...fields,id:randomUUID(),password:await hashPassword(b.password),mustChangePassword:false,createdAt:new Date(now()).toISOString()};data.users.push(u);await record('Initial Administrator created',u.id,u.id);return json({user:safe(u)},201);
  }
  if(path==='/api/auth/login'&&method==='POST'){
   const b=await body(['loginId','password','department','loginProfile']),key=client+':'+String(b.loginId??(String(b.department)+':'+String(b.loginProfile))).toLowerCase().slice(0,254),attempt=attempts.get(key);if(attempt&&attempt.until>now()&&attempt.count>=10)fail(429,'Too many login attempts. Try again in 15 minutes.');
   const u=b.loginId!==undefined?data.users.find(u=>u.loginId.toLowerCase()===String(b.loginId).trim().toLowerCase()):data.users.find(u=>u.active&&!u.deletedAt&&u.loginProfile===b.loginProfile&&(b.department==='Admin'?['Administrator','Lab Head'].includes(u.role):(u.department||u.laboratory)===b.department));const valid=u?await verifyPassword(b.password,u.password):await verifyPassword(b.password,{salt:'0'.repeat(32),hash:'0'.repeat(128)});
   if(!valid||!u?.active||u.deletedAt){const a=attempt&&attempt.until>now()?attempt:{count:0,until:now()+900000};a.count++;attempts.set(key,a);fail(401,'Invalid login ID or password, or account is inactive.');}
   if(b.department!==undefined){if(b.department==='Admin'){if(!['Administrator','Lab Head'].includes(u.role))fail(403,'The Admin workspace is restricted to Lab Head and Administrators.');}else if(!['Monolithic','Brick','Casting Flux'].includes(b.department)||!laboratoryMaterials(u).includes(b.department))fail(403,'This department is not assigned to your account.');}if(b.loginProfile!==undefined&&(!loginProfiles[b.loginProfile]||u.loginProfile!==b.loginProfile||loginProfiles[b.loginProfile]!==u.role))fail(403,'The selected login is not assigned to this account.');attempts.delete(key);for(const [k,s]of sessions)if(s.expires<=now())sessions.delete(k);const token=randomBytes(32).toString('hex');sessions.set(digest(token),{userId:u.id,expires:now()+28800000});return json({user:safe(u)},200,cookie(token));
  }
  const actor=await identity(request,data);if(!actor)fail(401,'Sign in to continue.');
  if(path==='/api/auth/session'&&method==='GET')return json({user:safe(actor)});
  if(path==='/api/auth/logout'&&method==='POST'){const token=(request.headers.get('cookie')||'').split(';').map(v=>v.trim()).find(v=>v.startsWith('ifgl_session='))?.slice(13);if(token)sessions.delete(digest(token));return json({ok:true},200,cookie('',0));}
  if(path==='/api/auth/password'&&method==='POST'){const b=await body(['currentPassword','newPassword']);if(!await verifyPassword(b.currentPassword,actor.password))fail(403,'Current password is incorrect.');if(b.currentPassword===b.newPassword)fail(400,'Choose a different new password.');actor.password=await hashPassword(b.newPassword);actor.mustChangePassword=false;actor.updatedAt=new Date(now()).toISOString();revoke(actor.id);await record('Password changed',actor.id,actor.id);return json({ok:true,signInAgain:true},200,cookie('',0));}
  if(actor.mustChangePassword)fail(403,'Change the temporary password before using the application.');
  if(actor.role!=='Administrator')fail(403,'Only Administrators can manage users.');
  if(path==='/api/users'&&method==='GET')return json({users:data.users.map(safe),limits:ROLE_LIMITS,audit:data.audit.slice(0,100)});
  if(path==='/api/users'&&method==='POST'){const b=await body(['loginId','email','displayName','role','active','password','laboratory','department','loginProfile']);const fields=validateUser(b,data);const u={...fields,id:randomUUID(),password:await hashPassword(b.password),mustChangePassword:true,createdAt:new Date(now()).toISOString()};data.users.push(u);await record('User created',actor.id,u.id);return json({user:safe(u)},201);}
  const match=/^\/api\/users\/([^/]+)(?:\/(reset-password|restore))?$/.exec(path);if(!match)fail(404,'Route not found.');const [,id,action]=match,u=data.users.find(u=>u.id===id);if(!u)fail(404,'User not found.');
  if(action==='reset-password'&&method==='POST'){if(u.deletedAt)fail(409,'Restore the user first.');const b=await body(['password']);u.password=await hashPassword(b.password);u.mustChangePassword=true;u.updatedAt=new Date(now()).toISOString();revoke(id);await record('Password reset by Administrator',actor.id,id);return json({ok:true});}
  if(action==='restore'&&method==='POST'){await body([]);if(!u.deletedAt)fail(409,'Account is not deleted.');u.deletedAt=null;u.active=false;u.updatedAt=new Date(now()).toISOString();await record('User restored as inactive',actor.id,id);return json({user:safe(u)});}
  if(!action&&method==='PATCH'){if(u.deletedAt)fail(409,'Restore the user first.');const b=await body(['loginId','email','displayName','role','active','laboratory','department','loginProfile']);Object.assign(u,validateUser(b,data,u),{updatedAt:new Date(now()).toISOString()});revoke(id);await record('User details or permissions changed',actor.id,id);return json({user:safe(u)});}
  if(!action&&method==='DELETE'){await body([]);validateUser({active:false},data,u);u.active=false;u.deletedAt=new Date(now()).toISOString();revoke(id);await record('User deleted (recoverable)',actor.id,id);return json({ok:true});}
  fail(405,'Method not allowed.');
 }catch(e){return json({error:e instanceof AuthError?e.message:'Account service error.'},e.status||500);}}
 return {handle,identity:publicIdentity};
}

