import {mountSummary} from './sample-summary.js';
import {installUserManagement} from './user-management.js';
import {accountRequest} from './account-api.js';
import {resolveDepartment} from './department-context.js';
export function registerHome(user){
 const department=resolveDepartment(user),admin=user.role==='Administrator';
 document.title='Select register | IFGL Laboratory';
 document.querySelector('.sidebar').remove();
 const shell=document.querySelector('.shell');
 shell.style.cssText='margin:0;width:100%;min-height:100vh';
 shell.innerHTML=`<header style="padding:12px 5%;height:auto;display:flex;align-items:center;justify-content:space-between;border-top:4px solid #2857a4">
 <img src="ifgl-logo.png" alt="IFGL" width="92"><div style="display:flex;align-items:center;gap:14px"><strong id="who"></strong><button class="secondary" id="leave">Sign out</button></div></header>
 <main id="main" style="max-width:1240px;margin:auto;padding:clamp(18px,4vw,54px)">
 <span class="eyebrow" id="lab-name"></span><h1 style="margin:8px 0">Select a register</h1>
 <p style="margin:0 0 24px">Review sample trends or <a href="#registers" style="color:#2957a4;text-decoration:underline">go to the register buttons ↓</a>.</p>
 <section id="sample-summary" aria-label="Central sample overview"></section><div id="registers" style="scroll-margin-top:100px;display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,310px),1fr));gap:20px;margin-bottom:36px"></div>
 <div id="notice" role="status"></div><section id="accounts"></section></main>`;
 document.querySelector('#who').textContent=user.displayName||user.loginId;
 document.querySelector('#lab-name').textContent=['Administrator','Lab Head'].includes(user.role)?'IFGL LABORATORIES':department.toUpperCase()+' LABORATORY';
 document.querySelector('#leave').onclick=async()=>{await accountRequest('/api/auth/logout','POST',{});location.replace('/')};
 for(const [id,name,detail] of [['inprocess','Inprocess','Samples taken during production'],['finished','Finished Goods','Final checks on completed batches']]){
  const link=document.createElement('a');
  link.href='?department='+encodeURIComponent(department)+'&register='+id+'#dashboard';
  link.style.cssText='display:block;background:white;border:1px solid #dfe3ea;border-radius:12px;padding:24px;text-decoration:none;color:#2957a4;box-shadow:0 4px 14px #15386b0a';
  link.innerHTML='<h2 style="margin:0 0 8px;color:#2957a4">'+name+' Register</h2><p style="margin:0 0 24px;color:#51627a">'+detail+'</p><span style="display:flex;justify-content:space-between;padding:14px 16px;background:#2957a4;color:white;border-left:4px solid #f15922;border-radius:7px;font-weight:600">Open register <span aria-hidden="true">→</span></span>';
  document.querySelector('#registers').append(link);
 }
 mountSummary(shell.querySelector('#sample-summary'),user,async(dept,reg)=>{
  const params=new URLSearchParams({department:dept,register:reg});
  const res=await fetch('/api/lab/state?'+params,{credentials:'same-origin',cache:'no-store',headers:{'X-IFGL-Request':'1'}});
  if(!res.ok)throw Error('Cannot read register.');
  return res.json();
 });
 if(admin){
  const render=()=>{document.querySelector('#accounts').innerHTML=management.page()};
  const management=installUserManagement({request:accountRequest,role:()=>user.role,user:()=>user,render,toast:message=>document.querySelector('#notice').textContent=message});
  render();
 }
}
