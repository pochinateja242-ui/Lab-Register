import {laboratoryMaterials} from './laboratory-access.js';
import {filterDepartmentSections,registerCollections} from './department-permissions.js';
const labels=['Analyzed','Submitted for approval','Rejected','Approved'];
const colors=['#2957a4','#c8540b','#bc334a','#087565'];
const registers={inprocess:'Inprocess',finished:'Finished Goods'};
const norm=v=>String(v??'').trim().toLowerCase();
export function samples(state,dept,reg,user){
 if(!laboratoryMaterials(user).includes(dept))return [];
 const allowed=filterDepartmentSections(state,user,dept),map=new Map();
 for(const k of ['records',...Object.keys(registerCollections).filter(x=>x.endsWith('Records'))]){
  for(const r of allowed[k]||[]){
   if((r.materialType&&r.materialType!==dept)||r.deletedAt||!/^\d{4}-\d{2}-\d{2}$/.test(r.date))continue;
   const number=r.sampleNo||r.specimen;
   const key=JSON.stringify([r.date,r.customer,r.batch||r.sample,number||r.id||k].map(norm));
   const item=map.get(key)||{dept,reg,date:r.date,counts:[1,0,0,0]};
   if(k==='records'){
    if(['Pending','PendingHead','Approved','Rejected'].includes(r.status))item.counts[1]=1;
    if(r.status==='Rejected')item.counts[2]=1;
    if(r.status==='Approved')item.counts[3]=1;
   }
   map.set(key,item);
  }
 }
 return [...map.values()];
}
export function totals(data,period){
 const map=new Map();
 for(const r of data){
  const date=r.date.slice(0,{Daily:10,Monthly:7,Yearly:4}[period]);
  const a=map.get(date)||[0,0,0,0];
  r.counts.forEach((n,i)=>a[i]+=n);map.set(date,a);
 }
 return [...map].sort(([a],[b])=>a.localeCompare(b)).map(([date,v])=>[date,...v]);
}
function trendCharts(canvas,rows,title){
 const narrow=window.innerWidth<800;
 canvas.width=narrow?812:1600;canvas.height=narrow?1344:704;
 const c=canvas.getContext('2d');
 c.fillStyle='white';c.fillRect(0,0,canvas.width,canvas.height);
 c.fillStyle='#173b76';c.font='bold 27px Manrope, Arial';c.fillText(title,28,38,canvas.width-56);
 labels.forEach((label,i)=>{
  const left=narrow?24:24+(i%2)*786,top=63+(narrow?i:Math.floor(i/2))*320;
  const values=rows.map(r=>r[i+1]),tick=Math.max(1,Math.ceil(Math.max(...values)/3));
  const x=j=>left+74+(rows.length===1?322:644*j/(rows.length-1));
  const y=n=>top+240-165*n/(3*tick),color=colors[i];
  c.fillStyle='#f6f9fe';c.fillRect(left,top,765,302);
  c.fillStyle=color;c.fillRect(left,top,6,51);
  c.textAlign='left';c.font='bold 25px Manrope, Arial';c.fillText(label,left+24,34+top);
  c.font='19px Manrope, Arial';c.textAlign='right';
  for(let j=0;j<=3;j++){
   c.fillStyle='#d5deec';c.fillRect(left+60,y(j*tick),678,1.5);
   c.fillStyle='#51627a';c.fillText(j*tick,left+50,y(j*tick)+6,46);
  }
  if(!rows.length){
   c.fillStyle='#51627a';c.textAlign='center';c.font='22px Manrope, Arial';
   c.fillText('No samples recorded',left+390,top+159);return;
  }
  if(rows.length===1){c.fillStyle=color+'35';c.fillRect(x(0)-29,y(values[0]),58,y(0)-y(values[0]));}
  c.beginPath();values.forEach((v,j)=>j?c.lineTo(x(j),y(v)):c.moveTo(x(j),y(v)));
  c.strokeStyle=color;c.lineWidth=4;c.stroke();
  c.lineTo(x(rows.length-1),y(0));c.lineTo(x(0),y(0));c.closePath();c.fillStyle=color+'16';c.fill();
  c.textAlign='center';
  const stride=Math.ceil(rows.length/5);
  values.forEach((v,j)=>{
   c.beginPath();c.arc(x(j),y(v),6,0,Math.PI*2);c.fillStyle=color;c.fill();c.strokeStyle='white';c.lineWidth=2;c.stroke();
   c.font='bold 18px Manrope, Arial';c.fillText(v,x(j),y(v)-12,54);
   if(j===rows.length-1||(j%stride===0&&rows.length-1-j>=stride)){
    c.font='18px Manrope, Arial';c.fillStyle='#405777';c.fillText(rows[j][0],x(j),top+278,94);
   }
  });
 });
}
function chart(canvas,rows,title){
 const c=canvas.getContext('2d'),w=1600,h=470;
 canvas.width=w;canvas.height=h;c.fillStyle='white';c.fillRect(0,0,w,h);
 c.fillStyle='#173b76';c.font='bold 27px Manrope, Arial';c.fillText(title,32,42);
 const top=118,base=408,step=1480/Math.max(rows.length,1),bw=Math.min(56,step/5);
 labels.forEach((v,i)=>{let x=[32,335,850,1170][i];c.fillStyle=colors[i];c.fillRect(x,69,19,19);c.fillStyle='#203b61';c.font='23px Manrope, Arial';c.fillText(v,x+30,87)});
 const peak=rows.reduce((m,r)=>Math.max(m,...r.slice(1)),1),tick=Math.ceil(peak/4);
 c.textAlign='right';c.font='21px Manrope, Arial';
 for(let i=0;i<=4;i++){let y=base-(base-top)*i/4;c.fillStyle='#dfe6ef';c.fillRect(70,y,1490,2);c.fillStyle='#51627a';c.fillText(i*tick,58,y+6)}
 c.textAlign='center';
 if(!rows.length){c.fillStyle='#51627a';c.fillText('No samples recorded',800,256)}
 rows.forEach(([date,...v],j)=>{
  const center=70+(j+.5)*step;
  v.forEach((n,i)=>{let height=(base-top)*n/(tick*4),x=center+(i-2)*bw;c.fillStyle=colors[i];c.fillRect(x,base-height,bw*.87,height);if(n&&bw>25)c.fillText(n,x+bw*.43,base-height-6,bw)});
  c.fillStyle='#405777';c.fillText(date,center,448,step-6);
 });
}
const note='Only periods with recorded samples are shown. Counts use test dates. Submitted includes pending, approved and rejected samples. Direct property entries count as analyzed only.';
function download(blob,name){
 const a=document.createElement('a');a.download=name;a.href=URL.createObjectURL(blob);a.click();setTimeout(()=>URL.revokeObjectURL(a.href),20000);
}
export function mountSummary(root,user,read){
 const departments=laboratoryMaterials(user);
 root.innerHTML=`<style>
 #sample-summary{background:white;border:1px solid #dfe3ea;border-radius:12px;margin:0 0 22px;padding:clamp(14px,2vw,24px);color:#173b76}
 #sample-summary .summary-line{display:flex;gap:12px;align-items:center;flex-wrap:wrap}
 #sample-summary h2{margin:0 auto 0 0;color:#2957a4}
 #sample-summary select{width:auto;max-width:100%;min-width:95px}
 #sample-summary .summary-stats{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;margin:15px 0}
 #sample-summary .summary-stats div{background:#f4f7fc;padding:10px 14px;border-left:4px solid;font-size:14px}
 #sample-summary strong{font-size:26px;display:block}
 #sample-summary .scroll{overflow:auto;max-height:210px}
 #sample-summary table{min-width:620px;width:100%;border-collapse:collapse}
 #sample-summary th{position:sticky;top:0;background:#edf3fc;color:#173b76}
 #sample-summary td,#sample-summary th{padding:9px 12px;text-align:right}
 #sample-summary tr>:first-child{text-align:left}
 #sample-summary p{font-size:14px;margin:10px 0}
 #sample-summary canvas{display:block;width:100%;min-width:800px}
 #sample-summary [hidden]{display:none}
 @media(max-width:680px){#sample-summary .summary-stats{grid-template-columns:1fr 1fr}}
 </style><div class="summary-line"><h2>Sample overview</h2><button class="secondary" id="sum-refresh">Refresh</button><button class="primary" id="sum-jpg">Download JPEG</button><button class="primary" id="sum-xlsx">Download Excel</button></div>
 <div class="summary-line" style="margin-top:14px"><select aria-label="Department" id="sum-dept"></select><select aria-label="Register" id="sum-reg"><option value="">Both registers</option><option value="inprocess">Inprocess</option><option value="finished">Finished Goods</option></select><select aria-label="Period" id="sum-period"><option selected>Daily</option><option>Monthly</option><option>Yearly</option></select><select id="sum-chart" aria-label="Chart type"><option value="trends">Line trends</option><option value="bars">Grouped bars</option></select></div>
 <div role="status" id="sum-message"></div><div id="sum-content"><div class="summary-stats"></div>
 <div id="sum-hint" role="status" style="margin:10px 0;font-size:14px;color:#2957a4"></div><div style="overflow:auto"><canvas aria-label="Sample trends by test date" role="img"></canvas></div>
 <div class="summary-line" id="sum-pages"><button class="secondary" id="sum-back">Earlier</button><span></span><button class="secondary" id="sum-next">Later</button></div>
 <p></p><div class="scroll"><table></table></div></div>`;
 const q=id=>root.querySelector(id),dep=q('#sum-dept'),reg=q('#sum-reg'),period=q('#sum-period'),msg=q('#sum-message'),canvas=q('canvas'),jpg=q('#sum-jpg'),excel=q('#sum-xlsx');
 if(departments.length>1)dep.add(new Option('All departments',''));
 departments.forEach(d=>dep.add(new Option(d,d)));
 let data=[],rows=[],start=0,title='',busy=false;
 function render(reset=true){
  const filtered=data.filter(r=>(!dep.value||r.dept===dep.value)&&(!reg.value||r.reg===reg.value));
  rows=totals(filtered,period.value);
  if(reset)start=Math.max(0,rows.length-12);
  const visible=rows.slice(start,start+12);
  title=(dep.value||'All departments')+'  /  '+(registers[reg.value]||'Both registers')+'  /  '+period.value+' samples by test date';
  const sums=labels.map((_,i)=>filtered.reduce((n,r)=>n+r.counts[i],0));
  q('.summary-stats').innerHTML=labels.map((l,i)=>'<div style="border-color:'+colors[i]+'">'+l+'<strong>'+sums[i]+'</strong></div>').join('');
  jpg.title='Download the displayed chart (up to 12 periods)';excel.title='Download all filtered periods';q('#sum-pages').hidden=rows.length<=12;q('#sum-back').disabled=!start;q('#sum-next').disabled=start+12>=rows.length;
  q('#sum-pages span').textContent='Chart periods '+(start+1)+'–'+(start+visible.length)+' of '+rows.length;
  q('p').textContent=note+' Each sample counts once per customer, batch, test date, department and register. Entries without a sample number count separately.';
  canvas.hidden=false;excel.disabled=jpg.disabled=!rows.length;
  q('#sum-hint').textContent=!rows.length?'No samples in this selection. Check the department and register filters, or save a test result and refresh.':rows.length===1?'One '+({Daily:'day',Monthly:'month',Yearly:'year'}[period.value])+' has results. A trend line appears when two or more periods have data.':'';
  const lines=q('#sum-chart').value==='trends';
  canvas.setAttribute('aria-label',lines?'Four sample trend graphs by test date':'Grouped sample counts by test date');
  canvas.style.minWidth=lines?'0':'800px';
  (lines?trendCharts:chart)(canvas,visible,title);

  q('table').innerHTML='<thead><tr>'+['Test period',...labels].map(x=>'<th>'+x+'</th>').join('')+'</tr></thead><tbody>'+([...rows].reverse().map(row=>'<tr>'+row.map(x=>'<td>'+x+'</td>').join('')+'</tr>').join('')||'<tr><td colspan="5">No samples recorded for this selection.</td></tr>')+'</tbody>';
  document.querySelectorAll('#registers a').forEach(a=>{const url=new URL(a.href);url.searchParams.set('department',dep.value||departments[0]);a.href=url});
 }
 async function load(){
  if(busy)return;busy=true;msg.textContent='Loading sample counts…';q('#sum-content').hidden=true;excel.disabled=jpg.disabled=true;
  try{
   const next=[];
   for(const d of departments)for(const r of Object.keys(registers))next.push(...samples(await read(d,r),d,r,user));
   data=next;render();q('#sum-content').hidden=false;msg.textContent='';
  }catch{msg.textContent='Could not load all authorized registers. Refresh to retry.'}
  finally{busy=false}
 }
 for(const el of [dep,reg,period])el.onchange=()=>{if(!q('#sum-content').hidden)render()};
 q('#sum-chart').onchange=()=>{if(!q('#sum-content').hidden)render(false)};
 q('#sum-back').onclick=()=>{start=Math.max(0,start-12);render(false)};
 q('#sum-next').onclick=()=>{start=Math.min(rows.length-12,start+12);render(false)};
 window.matchMedia('(max-width: 799px)').addEventListener('change',()=>{if(!busy&&!q('#sum-content').hidden)render(false)});
 q('#sum-refresh').onclick=load;
 jpg.onclick=()=>canvas.toBlob(blob=>blob?download(blob,'IFGL-samples-'+q('#sum-chart').value+'-'+period.value+'.jpg'):msg.textContent='JPEG export failed.','image/jpeg',.96);
 excel.onclick=async()=>{try{
  const book=new window.ExcelJS.Workbook(),sheet=book.addWorksheet('Sample trends');
  sheet.addRow([title]);sheet.mergeCells('A1:E1');sheet.addRow(['Test period',...labels]);rows.forEach(r=>sheet.addRow(r));
  sheet.addRow(['Total',...labels.map((_,i)=>rows.reduce((n,r)=>n+r[i+1],0))]);
  sheet.columns.forEach(c=>c.width=26);sheet.views=[{state:'frozen',ySplit:2}];
  for(const i of [1,2]){const r=sheet.getRow(i);r.font={bold:true,color:{argb:'FFFFFFFF'}};r.fill={type:'pattern',pattern:'solid',fgColor:{argb:'FF2957A4'}}}
  sheet.addRow([q('p').textContent]);sheet.mergeCells(sheet.rowCount,1,sheet.rowCount,5);sheet.lastRow.alignment={wrapText:true};sheet.lastRow.height=52;
  download(new Blob([await book.xlsx.writeBuffer()],{type:'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'}),'IFGL-samples-'+period.value+'.xlsx');
 }catch{msg.textContent='Excel export failed. Please refresh and retry.'}};
 load();
}
