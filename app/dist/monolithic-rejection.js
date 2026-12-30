const columns=[['date','Test Date'],['productionDate','Production Date'],['customer','Customer','customers'],['productType','Product type','productTypes'],['quality','Quality','qualities'],['uom','UOM'],['produced','Production Quantity'],['reason','Rejection reason'],['rejected','Rejection Qty'],['ok','OK Qty'],['remarks','Remarks']];
const inputs=columns.filter(([k])=>k!=='ok');
const esc=v=>String(v??'').replace(/[&<>"']/g,c=>'&#'+c.charCodeAt(0)+';');
const clean=v=>String(v??'').trim().replace(/\s+/g,' ');
const round=n=>Number(n.toPrecision(14));
const fmt=n=>n.toLocaleString('en-IN',{maximumFractionDigits:12});
const unit=v=>({__proto__:null,kgs:'kg',kilograms:'kg',kilogram:'kg',kg:'kg',mt:'MT',tonnes:'MT',tonne:'MT',pcs:'pcs',pieces:'pcs',nos:'pcs',g:'g'})[v.toLowerCase()]??v.toUpperCase();
export function monoRejection(raw,masters,department='Monolithic'){
 if(!['Monolithic','Casting Flux'].includes(department))throw Error('Invalid rejection department.');
 const r={materialType:department};
 for(const [k,label,master] of inputs){
  const x=raw[k];
  if(x!=null&&!['number','string'].includes(typeof x))throw Error('Use a plain value for '+label+'.');
  const v=clean(x);
  if((!v&&!['remarks','reason'].includes(k))||v.length>(k==='remarks'?500:k==='uom'?20:100))throw Error('Check '+label+'.');
  if(master&&!masters[master]?.includes(v))throw Error('Choose '+label+' from Master data.');
  if(['date','productionDate'].includes(k)&&(!/^\d{4}-\d{2}-\d{2}$/.test(v)||!Number.isFinite(Date.parse(v))||new Date(v).toISOString().slice(0,10)!==v))throw Error('Invalid '+label+'.');
  if(['produced','rejected'].includes(k)){
   if(!Number.isFinite(+v)||+v<0||+v>Number.MAX_SAFE_INTEGER)throw Error('Check '+label+'.');
   r[k]=+v;
  }else r[k]=k==='uom'?unit(v):v;
 }
 if(r.productionDate>r.date)throw Error('Production date cannot follow test date.');
 if(!r.produced||r.rejected>r.produced)throw Error('Production must be positive and cover the rejected quantity.');
 if(r.rejected&&!r.reason)throw Error('Enter a rejection reason.');
 r.ok=round(r.produced-r.rejected);
 return r;
}
function table(rows){
 return '<div class="table-wrap" style="overflow:auto"><table><thead><tr>'+columns.map(([,l])=>'<th style="white-space:nowrap">'+l+'</th>').join('')+'</tr></thead><tbody>'+rows.map(r=>'<tr>'+columns.map(([k])=>'<td style="min-width:105px;overflow-wrap:anywhere">'+esc(r[k])+'</td>').join('')+'</tr>').join('')+'</tbody></table></div>';
}
export function monoPareto(state,scope={},department='Monolithic'){
 const units=new Map();
 for(const r of state[department==='Casting Flux'?'fluxRejections':'monoRejections']||[]){
  if(r.materialType!==department)continue;
  if((scope.from&&r.date<scope.from)||(scope.to&&r.date>scope.to)||(scope.customer&&r.customer!==scope.customer)||(scope.quality&&r.quality!==scope.quality)||!r.rejected)continue;
  if(!units.has(r.uom))units.set(r.uom,new Map());
  const map=units.get(r.uom),key=r.reason.toLowerCase(),item=map.get(key)||{name:r.reason,n:0};
  item.n+=r.rejected;map.set(key,item);
 }
 const plots=[...units].map(([uom,map])=>{
  const rows=[...map.values()].sort((a,b)=>b.n-a.n||a.name.localeCompare(b.name)),total=rows.reduce((s,x)=>s+x.n,0);
  let sum=0;
  const w=Math.max(610,rows.length*100),step=(w-106)/rows.length,points=[];
  const bars=rows.map(({n,name},i)=>{
   sum+=n;const x=56+step*(i+.5),h=165*n/rows[0].n,b=Math.min(52,step*.6);
   points.push([x,205-165*sum/total]);
   return `<g><title>${esc(name)} · ${fmt(n)} ${esc(uom)}</title><rect x="${x-b/2}" y="${205-h}" width="${b}" height="${h}" fill="#2957a4" rx="3"/><text x="${x}" y="${195-h}">${fmt(n)}</text><text x="${x}" y="226">${esc(name.length>12?name.slice(0,11)+'…':name)}</text><text x="${x}" y="246" fill="#ad4206">${(100*sum/total).toFixed(1)}%</text></g>`;
  }).join('');
  return `<h3>${fmt(total)} ${esc(uom)} rejected</h3><div style="overflow:auto"><svg role="img" aria-label="Pareto chart by rejected quantity in ${esc(uom)}" viewBox="0 0 ${w} 260" style="min-width:${w}px;width:100%;height:280px" text-anchor="middle" font-size="12" fill="#173b76">${[0,.25,.5,.75,1].map(t=>`<path d="M52 ${205-t*165} H${w-48}" stroke="#dde5ef"/><text x="${w-23}" y="${209-t*165}">${t*100}%</text>`).join('')}${bars}<polyline points="${points.join(' ')}" fill="none" stroke="#ef5a22" stroke-width="3"/>${points.map(([x,y])=>`<circle cx="${x}" cy="${y}" r="4" fill="#ef5a22"/>`).join('')}</svg></div>
  <details><summary>View all reasons and cumulative percentages</summary><table><thead><tr><th>Reason</th><th>Rejected (${esc(uom)})</th><th>Share</th><th>Cumulative</th></tr></thead><tbody>${rows.map(({name,n},i)=>`<tr><td>${esc(name)}</td><td>${fmt(n)}</td><td>${(100*n/total).toFixed(2)}%</td><td>${((205-points[i][1])*100/165).toFixed(2)}%</td></tr>`).join('')}</tbody></table></details>`;
 }).join('');
 return `<section class="card" style="margin:20px 0"><div class="card-head"><h3>Rejection Pareto analysis</h3><a href="#rejection">Rejection Report</a></div><div class="card-body"><p>Blue bars show rejected quantity by reason. The orange line shows cumulative share. Each unit has its own chart.</p><p class="helper">Uses test date, customer and quality filters across all product types.</p>${plots||'<p>No rejected quantity for this selection.</p>'}</div></section>`;
}
export function installMonoRejection({getState,getUser,commit,render,toast,today}){
 const department=()=>getUser().activeDepartment;
 const collection=()=>department()==='Casting Flux'?'fluxRejections':'monoRejections';
 const allowed=()=>['Monolithic','Casting Flux'].includes(department())&&['Operator','Lab In Charge','Administrator'].includes(getUser().role);
 const sheetName=()=>department()+' Rejection';
 const page=()=>{
  const {masters}=getState();
  const monoRejections=(getState()[collection()]||[]).filter(r=>r.materialType===department());
  const fields=columns.map(([k,l,m])=>{
   const opts=m?'<select required name="'+k+'"><option value="">Select…</option>'+(masters[m]||[]).map(v=>'<option>'+esc(v)+'</option>').join('')+'</select>':'';
   const attrs=k==='ok'?'readonly style="background:#edf3fc"':k==='date'||k==='productionDate'?'type="date" required value="'+today()+'"':['produced','rejected'].includes(k)?'type="number" min="0" step="any" required':k==='remarks'?'maxlength="500"':k==='reason'?'maxlength="100"': 'list="mono-units" maxlength="20" required';
   return '<label>'+l+(opts||'<input name="'+k+'" '+attrs+'>')+'</label>';
  }).join('');
  return `<span class="eyebrow">${esc(department().toUpperCase())} LABORATORY</span><h1>Rejection Report</h1>
  ${allowed()?`<section class="card"><div class="card-head"><h3>Manual entry</h3></div><form id="mono-rejection" class="card-body"><p class="helper">Use the same unit for production and rejection. OK Qty = production quantity − rejection quantity.</p><div class="form-grid">${fields}</div><datalist id="mono-units"><option>kg</option><option>MT</option><option>pcs</option></datalist><p role="alert" style="color:#a42626"></p><button class="primary">Save rejection report</button></form></section>
  <section class="card" id="mono-import" style="margin:20px 0"><div class="card-head"><h3>Excel upload</h3><button class="secondary" data-mr="template">Download Excel template</button></div><div class="card-body"><p class="helper">Use YYYY-MM-DD dates and names from Master data. Enter one row per production entry. Leave out OK Qty. Use plain values, up to 1,000 rows and 5 MB.</p><input type="file" accept=".xlsx"><button class="primary" data-mr="preview">Validate and preview</button><div role="status"></div></div></section>`:''}
  <section class="card"><div class="card-head"><h3>Rejection register (${monoRejections.length})</h3><a href="#dashboard">View Pareto analysis</a></div>${table([...monoRejections].sort((a,b)=>b.date.localeCompare(a.date)))}${monoRejections.length?'':'<p class="card-body">No entries in this register.</p>'}</section>`;
 };
 async function save(rows){
  if(!allowed())return;
  const entries=rows.map(r=>({...monoRejection(r,getState().masters,department()),id:crypto.randomUUID(),enteredBy:getUser().id,createdAt:new Date().toISOString()}));
  if(await commit('Added '+department()+' rejection',entries.length+' entries',s=>(s[collection()]??=[]).unshift(...entries))){render();toast('Saved '+entries.length+' rejection entries.')}
 }
 document.addEventListener('input',e=>{
  const f=e.target.closest('#mono-rejection');if(!f)return;
  const {produced:p,rejected:r,ok}=f.elements;
  ok.value=p.value&&r.value&&+p.value>0&&+r.value>=0&&+p.value>=+r.value?round(p.value-r.value):'';
  f.querySelector('[role=alert]').textContent=p.value&&+r.value>+p.value?'Rejection exceeds production.':'';
 });
 document.addEventListener('submit',async e=>{
  const f=e.target;if(f.id!=='mono-rejection')return;e.preventDefault();
  const btn=f.querySelector('button');if(btn.disabled)return;btn.disabled=true;
  try{await save([Object.fromEntries(new FormData(f))])}catch(err){f.querySelector('[role=alert]').textContent=err.message}finally{btn.disabled=false}
 });
 document.addEventListener('change',e=>{if(e.target.matches('#mono-import input'))e.target.closest('section').querySelector('[role=status]').replaceChildren()});
 document.addEventListener('click',async e=>{
  const button=e.target.closest('[data-mr]');if(!button||!allowed())return;
  const holder=button.closest('section'),status=holder.querySelector('[role=status]'),fileBox=holder.querySelector('input');
  button.disabled=true;
  try{
   const book=new ExcelJS.Workbook();
   if(button.dataset.mr==='template'){
    const sheet=book.addWorksheet(sheetName());
    sheet.addRow(inputs.map(([,l])=>l));sheet.views=[{state:'frozen',ySplit:1}];
    sheet.columns.forEach((c,i)=>{c.width=25;c.numFmt=i<2?'yyyy-mm-dd':[6,8].includes(i)?'General':'@'});
    sheet.getRow(1).eachCell(c=>{c.font={bold:true,color:{argb:'FFFFFFFF'}};c.fill={type:'pattern',pattern:'solid',fgColor:{argb:'FF2957A4'}}});
    const ref=book.addWorksheet('Master data'),lists=inputs.filter(x=>x[2]);
    ref.addRow(lists.map(x=>x[1]));ref.columns.forEach(c=>c.width=32);
    const master=getState().masters;
    for(let i=0;i<Math.max(...lists.map(x=>master[x[2]]?.length||0));i++)ref.addRow(lists.map(x=>master[x[2]]?.[i]));
    const a=document.createElement('a');a.href=URL.createObjectURL(new Blob([await book.xlsx.writeBuffer()]));a.download='IFGL-'+department().replaceAll(' ','-')+'-Rejection.xlsx';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),30000);return;
   }
   status.replaceChildren();
   const file=fileBox.files[0];if(!file||!file.name.toLowerCase().endsWith('.xlsx')||file.size>5242880)throw Error('Choose an .xlsx file up to 5 MB.');
   await book.xlsx.load(await file.arrayBuffer());
   const sheet=book.getWorksheet(sheetName());
   if(!sheet||sheet.rowCount>1001)throw Error('Use the '+sheetName()+' template with up to 1,000 entries.');
   const header=sheet.getRow(1).values.slice(1).map(v=>clean(v).toLowerCase());
   const indexes=inputs.map(([,l])=>header.indexOf(l.toLowerCase())+1);
   if(indexes.includes(0)||header.length!==inputs.length)throw Error('Use all original column headings from the template.');
   const rows=[];
   for(let i=2;i<=sheet.rowCount;i++){
    const line=sheet.getRow(i);if(!line.hasValues)continue;
    try{
     const raw={};
     inputs.forEach(([k],j)=>{
      const c=line.getCell(indexes[j]);let v=c.value;
      if(j<2&&v instanceof Date)v=v.toISOString().slice(0,10);
      if(['produced','rejected'].includes(k)&&c.numFmt?.includes('%'))throw Error('Enter a quantity, not a percentage.');
      raw[k]=v;
     });
     rows.push(monoRejection(raw,getState().masters,department()));
    }catch(err){throw Error('Row '+i+' — '+err.message+' Nothing saved.')}
   }
   if(!rows.length)throw Error('Add at least one entry.');
   if(fileBox.files[0]!==file||!holder.isConnected)return;
   status.innerHTML='<p>'+rows.length+' valid entries. Review the calculated quantities before saving.</p>'+table(rows)+'<button class="primary">Confirm import</button>';
   const confirm=status.querySelector('button');
   confirm.onclick=async()=>{if(confirm.disabled||fileBox.files[0]!==file)return;confirm.disabled=true;try{await save(rows)}catch(err){status.textContent=err.message}finally{confirm.disabled=false}};
  }catch(err){status.textContent=err.message}finally{button.disabled=false}
 });
 return page;
}

