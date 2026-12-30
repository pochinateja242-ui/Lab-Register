import {rejectionFiles} from './rejection-files.js';
export const defects=[['corner','Corner break'],['segmented','Segmented'],['crack','Crack'],['lamination','Lamination'],['laboratory','Laboratory'],['rag','Rag'],['others','Others']];
const groups=[['produced','Production'],...defects,['rejected','Green rejection'],['ok','OK green pieces']];

const fmt=n=>n.toLocaleString('en-IN',{maximumFractionDigits:9});
export function greenResult(raw,masters,tempered=false){
 const row={materialType:'Brick'};
 for(const key of ['date',tempered?'carNo':'press','quality','shape']){
  const v=raw[key];
  if(typeof v!=='string'||!v.trim()||v.length>100)throw Error('Complete date, '+(tempered?'car number':'press')+', quality and brick shape.');
  row[key]=v.trim();
 }
 if(!/^\d{4}-\d{2}-\d{2}$/.test(row.date)||!Number.isFinite(Date.parse(row.date))||new Date(row.date).toISOString().slice(0,10)!==row.date)throw Error('Enter a valid production date.');
 if(!tempered&&!masters.presses?.includes(row.press))throw Error('Select an active press from Brick Master data.');
 if(!masters.qualities?.includes(row.quality)||!masters.products?.includes(row.shape))throw Error('Choose an existing quality and brick shape from Master data.');
 row.unitKg=Number(raw.unitKg);
 if(!Number.isFinite(row.unitKg)||row.unitKg<=0)throw Error('Unit weight must be positive.');
 row.rejected=0;
 for(const [key,label] of groups.slice(0,8)){
  const n=Number(raw[key]);
  if(!String(raw[key]??'').trim()||!Number.isSafeInteger(n)||n<0)throw Error(label+' requires a whole number of pieces.');
  row[key]=n;
  if(key!=='produced')row.rejected+=n;
 }
 row.ok=row.produced-row.rejected;
 if(row.ok<0)throw Error('Rejected pieces exceed production by '+fmt(-row.ok)+'. Check the category counts.');
 for(const [key]of groups){
  row[key+'Mt']=row[key]*row.unitKg/1000;
  if(!Number.isFinite(row[key+'Mt']))throw Error('Check the unit weight.');
 }
 return row;
}
export function installGreen({getState,getUser,commit,render,toast,esc,today},tempered=false){
 const register=tempered?'finished':'inprocess',collection=tempered?'temperedEntries':'greenEntries';
 const tag=tempered?'Tempered':'Green',field=tempered?'carNo':'press',labelText=tempered?'Car No.':'Press';
 const formId=tag.toLowerCase()+'-form';
 const displayGroups=groups.map(([k,l])=>[k,l.replace('Green',tag).replace('green',tag.toLowerCase())]);
 const displayTotals=[displayGroups[0],...displayGroups.slice(-2)];
 const allowed=()=>window.IFGL_REGISTER===register&&getUser().activeDepartment==='Brick'&&['Administrator','Lab In Charge','Operator'].includes(getUser().role);
 let selectedPress='';
 const reportRows=()=>[...(getState()[collection]||[])].filter(r=>tempered||!selectedPress||r.press===selectedPress).sort((a,b)=>b.date.localeCompare(a.date));
 const files=rejectionFiles({reportRows,tag,field,labelText,collection,displayGroups,allowed,getState,getUser,commit,render,toast,esc,validate:(row,masters)=>greenResult(row,masters,tempered)});
 const options=list=>(list||[]).map(v=>'<option>'+esc(v)+'</option>').join('');
 const pair=([key,label])=>`<div class="green-pair"><label>${label} (pcs)<input name="${key}" type="number" min="0" step="1" ${['ok','rejected'].includes(key)?'readonly':key==='produced'?'required':'required value="0"'}></label><label>Metric tonnes<input name="${key}Mt" readonly></label></div>`;
 function page(){
  if(window.IFGL_REGISTER!==register||getUser().activeDepartment!=='Brick')return '';
  const {masters,[collection]:greenEntries=[]}=getState();
  const presses=[...new Set([...(masters.presses||[]),...greenEntries.map(r=>r.press).filter(Boolean)])];
  if(!presses.includes(selectedPress))selectedPress='';
  const rows=reportRows();
  const sum=k=>fmt(rows.reduce((a,r)=>a+r[k],0));
  return `<style>
  .green-grid,.green-totals{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,265px),1fr));gap:16px}
  .green-pair{display:grid;grid-template-columns:1.25fr 1fr;gap:8px;align-items:end}
  #${formId} input,#${formId} select{width:100%;min-width:0}
  #${formId} input[readonly]{background:#edf3fc;color:#173b76}
  .green-totals{margin:22px 0 14px}.green-totals article{background:white;border:1px solid #dae2ed;border-left:4px solid #2957a4;padding:18px;border-radius:9px;color:#173b76}
  .green-totals strong{display:block;font-size:23px;margin:8px 0}
  .green-table th,.green-table td{white-space:nowrap;text-align:right}.green-table th:first-child,.green-table td:first-child{position:sticky;left:0;background:#edf3fc;color:#173b76}
  </style><span class="eyebrow">BRICK LABORATORY</span><h1>${tag} Rejection</h1>
  ${allowed()?`<section class="card"><div class="card-head"><h3>Production entry</h3></div><form id="${formId}" class="card-body">
  <div class="form-grid"><label>Date<input type="date" name="date" value="${today()}" required></label><label>${labelText}${tempered?'<input name="carNo" maxlength="100" required>':'<select name="press" required><option value="">Select press</option>'+options(masters.presses)+'</select>'}</label>
  <label>Quality<select name="quality" required><option value="">Select quality</option>${options(masters.qualities)}</select></label>
  <label>Brick shape<select name="shape" required><option value="">Select brick shape</option>${options(masters.products)}</select></label>
  <label>Unit weight (kg)<input name="unitKg" type="number" min="0" step="any" required></label>${pair(groups[0])}</div>
  ${!tempered&&!masters.presses?.length?'<p class="helper">No presses available. Ask a lab in-charge to create a press in Brick Master data.</p>':''}
  ${!masters.qualities?.length||!masters.products?.length?'<p class="helper">Add quality and product shape in Brick Master data before saving. Ask your lab in-charge if you need access.</p>':''}
  <h3>Rejection categories</h3><p class="helper">Count each rejected brick once. Metric tonnes = pieces × unit weight (kg) ÷ 1,000.</p>
  <div class="green-grid">${defects.map(pair).join('')}</div>
  <h3>Entry totals</h3><div class="green-grid">${displayTotals.slice(1).map(pair).join('')}</div>
  <p role="alert" style="color:#ae2525"></p><button class="primary">Save ${tag.toLowerCase()} rejection</button></form></section>`:''}
  ${files.upload()}
  ${tempered?'':`<label style="display:block;margin:20px 0 0;max-width:330px">Filter report by press<select id="green-press-filter"><option value="">All presses</option>${presses.map(v=>'<option'+(v===selectedPress?' selected':'')+'>'+esc(v)+'</option>').join('')}</select></label>`}
  <div class="green-totals">${displayTotals.map(([k,label],i)=>`<article style="border-left-color:${['#2957a4','#c53b47','#087565'][i]}">Total ${label.toLowerCase()}<strong>${sum(k)} pcs</strong>${sum(k+'Mt')} MT</article>`).join('')}</div>
  <section class="card"><div class="card-head"><h3>${tag} rejection register</h3><span>${rows.length} entries</span>${files.csvButton()}</div>
  <div class="table-wrap" style="overflow:auto"><table class="green-table"><thead><tr><th>Date</th><th>${labelText}</th><th>Quality</th><th>Brick shape</th><th>Unit weight (kg)</th>${displayGroups.map(([,l])=>'<th>'+l+' (pcs)</th><th>'+l+' (MT)</th>').join('')}</tr></thead>
  <tbody>${rows.map(r=>'<tr>'+[r.date,r[field],r.quality,r.shape,fmt(r.unitKg),...groups.flatMap(([k])=>[fmt(r[k]),fmt(r[k+'Mt'])])].map(v=>'<td>'+esc(v)+'</td>').join('')+'</tr>').join('')||'<tr><td colspan="25">No entries in this register yet.</td></tr>'}</tbody></table></div></section>`;
 }
 if(!tempered)document.addEventListener('change',e=>{
  if(e.target.id!=='green-press-filter')return;
  selectedPress=e.target.value;
  const holder=document.createElement('div');holder.innerHTML=page();
  for(const cls of ['.green-totals','.green-table'])document.querySelector(cls).replaceWith(holder.querySelector(cls));
  document.querySelector('.green-table').closest('section').querySelector('.card-head span').textContent=reportRows().length+' entries';
 });
 document.addEventListener('input',e=>{
  const form=e.target.closest('#'+formId);if(!form)return;
  const f=form.elements,kg=Number(f.unitKg.value);
  const count=k=>f[k].value!==''&&Number.isSafeInteger(+f[k].value)&&+f[k].value>=0?+f[k].value:NaN;
  const rejected=defects.reduce((a,[k])=>a+count(k),0),ok=count('produced')-rejected;
  f.rejected.value=Number.isFinite(rejected)?rejected:'';
  f.ok.value=ok>=0?ok:'';
  for(const [k]of groups)f[k+'Mt'].value=kg>0&&Number.isFinite(count(k)*kg)?fmt(count(k)*kg/1000):'';
  form.querySelector('[role=alert]').textContent=ok<0?'Rejected pieces exceed production by '+fmt(-ok)+'.':'';
 });
 document.addEventListener('submit',async e=>{
  const form=e.target;if(form.id!==formId)return;e.preventDefault();
  const button=form.querySelector('button');if(!allowed()||button.disabled)return;
  try{
   const row=greenResult(Object.fromEntries(new FormData(form)),getState().masters,tempered);
   button.disabled=true;
   const entry={...row,id:crypto.randomUUID(),enteredBy:getUser().id,createdAt:new Date().toISOString()};
   if(await commit('Added '+tag.toLowerCase()+' rejection',row[field],s=>{(s[collection]??=[]).unshift(entry)})){render();toast(tag+' rejection saved.');}
  }catch(err){form.querySelector('[role=alert]').textContent=err.message}
  finally{button.disabled=false}
 });
 return page;
}
