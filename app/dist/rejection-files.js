import {csvCell} from './engine.js';

function download(blob,name){
 const a=document.createElement('a');
 a.href=URL.createObjectURL(blob);a.download=name;a.click();
 setTimeout(()=>URL.revokeObjectURL(a.href),30000);
}
export function rejectionFiles({reportRows,tag,field,labelText,collection,displayGroups,allowed,getState,getUser,commit,render,toast,esc,validate}){
 const sheetName=tag+' Rejection',name='IFGL-Brick-'+tag+'-Rejection';
 const prefix=tag.toLowerCase()+'-files';
 const base=[['date','Date'],[field,labelText],['quality','Quality'],['shape','Brick shape'],['unitKg','Unit weight (kg)']];
 const inputs=[...base,...displayGroups.slice(0,8).map(([k,l])=>[k,l+' (pcs)'])];
 const columns=[...base,...displayGroups.flatMap(([k,l])=>[[k,l+' (pcs)'],[k+'Mt',l+' (MT)']])];
 const number=v=>Number(v.toFixed(9));
 const sums=(rows,k)=>number(rows.reduce((sum,r)=>sum+r[k],0));
 const stored=()=>getState()[collection]||[];
 const upload=()=>allowed()?`<section id="${prefix}" class="card" style="margin-top:18px">
 <div class="card-head"><h3>Excel upload</h3><button type="button" class="secondary" data-file-action="template">Download Excel template</button></div>
 <div class="card-body"><p class="helper">Use the ${sheetName} worksheet. Enter dates as YYYY-MM-DD and use the ${field==='press'?'press, ':''}quality and brick shape names from Master data. Enter 0 for unused categories. Totals and tonnes are calculated on import.</p>
 <label>Workbook (.xlsx, up to 1,000 rows and 5 MB)<input type="file" accept=".xlsx"></label>
 <button type="button" class="primary" data-file-action="preview">Validate and preview</button>
 <div data-preview role="status" style="margin-top:12px"></div></div></section>`:'';
 const csvButton=()=>`<button type="button" class="secondary" id="${prefix}-csv">Download CSV report</button>`;
 function csv(){
  const rows=reportRows();
  const lines=[columns.map(([,l])=>l),...rows.map(r=>columns.map(([k])=>typeof r[k]==='number'?number(r[k]):r[k])),
   ['Total','','','','',...columns.slice(5).map(([k])=>sums(rows,k))]];
  download(new Blob(['\uFEFF',lines.map(row=>row.map(csvCell).join(',')).join('\r\n')],{type:'text/csv;charset=utf-8'}),name+'-Report.csv');
 }
 async function template(){
  const book=new ExcelJS.Workbook(),sheet=book.addWorksheet(sheetName);
  sheet.addRow(inputs.map(([,l])=>l));sheet.views=[{state:'frozen',ySplit:1}];
  sheet.columns.forEach((c,i)=>{c.width=Math.max(18,inputs[i][1].length+5);c.numFmt=i===0?'yyyy-mm-dd':i<4?'@':i===4?'0.0#####':'0'});
  const header=sheet.getRow(1);header.height=26;
  header.eachCell(c=>{c.font={bold:true,color:{argb:'FFFFFFFF'}};c.fill={type:'pattern',pattern:'solid',fgColor:{argb:'FF2957A4'}}});
  const ref=book.addWorksheet('Master data'),m=getState().masters;
  const presses=field==='press'?m.presses||[]:[];ref.addRow(['Quality','Brick shape',...(field==='press'?['Press']:[])]);ref.columns.forEach(c=>c.width=38);
  for(let i=0;i<Math.max(m.qualities.length,m.products.length,presses.length);i++)ref.addRow([m.qualities[i],m.products[i],presses[i]]);
  if(presses.length){
   book.definedNames.add("'Master data'!$C$2:$C$"+(presses.length+1),'BrickPresses');
   sheet.dataValidations.add('B2:B1001',{type:'list',allowBlank:false,formulae:['BrickPresses'],showErrorMessage:true,error:'Choose a press from Master data.'});
  }
  download(new Blob([await book.xlsx.writeBuffer()],{type:'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'}),name+'-Template.xlsx');
 }
 async function parse(file){
  if(!file||!file.name.toLowerCase().endsWith('.xlsx')||file.size>5*1024*1024)throw Error('Select an .xlsx file up to 5 MB.');
  const book=new ExcelJS.Workbook();await book.xlsx.load(await file.arrayBuffer());
  const sheet=book.getWorksheet(sheetName);
  if(!sheet)throw Error('Use the '+sheetName+' template for this register.');
  if(sheet.rowCount>1001)throw Error('Upload up to 1,000 rows at a time.');
  const hdr=sheet.getRow(1).values.slice(1).map(v=>String(v??'').trim().toLowerCase());
  const cols=inputs.map(([,l])=>hdr.indexOf(l.toLowerCase())+1);
  if(cols.includes(0)||hdr.length!==inputs.length)throw Error('Check the column headings against the downloaded template.');
  const rows=[],errors=[];
  for(let i=2;i<=sheet.rowCount;i++){
   const row=sheet.getRow(i);if(!row.hasValues)continue;
   try{
    const raw={};
    inputs.forEach(([k,l],j)=>{
     const cell=row.getCell(cols[j]);let v=cell.value;
     if(k==='date'&&v instanceof Date)v=v.toISOString().slice(0,10);
     if(!['string','number'].includes(typeof v)||!String(v).trim())throw Error('Enter a plain value for '+l+'.');
     if(j>=4&&cell.numFmt?.includes('%'))throw Error('Use a number instead of a percentage for '+l+'.');
     raw[k]=j<4?String(v).trim():v;
    });
    rows.push(validate(raw,getState().masters));
   }catch(e){errors.push('Row '+i+' — '+e.message)}
  }
  if(errors.length)throw Error(errors.length+' invalid row(s). Nothing saved. '+errors.slice(0,6).join(' '));
  if(!rows.length)throw Error('Add at least one production row.');
  return rows;
 }
 const signature=r=>JSON.stringify(inputs.map(([k])=>r[k]));
 document.addEventListener('change',e=>{
  const card=e.target.closest('#'+prefix);if(card)card.querySelector('[data-preview]').replaceChildren();
 });
 document.addEventListener('click',async e=>{
  if(e.target.closest('#'+prefix+'-csv')){if(getUser().activeDepartment==='Brick'&&window.IFGL_REGISTER===(field==='press'?'inprocess':'finished'))csv();return}
  const card=e.target.closest('#'+prefix),btn=e.target.closest('[data-file-action]');
  if(!card||!btn||btn.disabled||!allowed())return;
  const out=card.querySelector('[data-preview]'),input=card.querySelector('input');
  btn.disabled=true;
  try{
   if(btn.dataset.fileAction==='template'){await template();return}
   out.textContent='Checking workbook…';
   const file=input.files[0],rows=await parse(file);
   if(!card.isConnected||input.files[0]!==file)return;
   const seen=new Set(stored().map(signature));
   let repeats=0;
   for(const row of rows){const key=signature(row);if(seen.has(key))repeats++;seen.add(key)}
   out.innerHTML=`<strong>${rows.length} rows · ${sums(rows,'produced')} produced · ${sums(rows,'rejected')} rejected · ${sums(rows,'ok')} OK</strong>
   ${repeats?'<p class="note-banner warning">'+repeats+' rows match existing or repeated entries. Confirming will add them again.</p>':''}
   <div class="table-wrap" style="overflow:auto;max-height:280px"><table><thead><tr>${columns.map(([,l])=>'<th>'+l+'</th>').join('')}</tr></thead><tbody>${rows.map(r=>'<tr>'+columns.map(([k])=>'<td>'+esc(typeof r[k]==='number'?number(r[k]):r[k])+'</td>').join('')+'</tr>').join('')}</tbody></table></div>
   <button type="button" class="primary" data-import>Confirm import</button> <button type="button" class="secondary" data-cancel>Cancel</button>`;
   out.querySelector('[data-cancel]').onclick=()=>out.replaceChildren();
   out.querySelector('[data-import]').onclick=async ev=>{
    if(!allowed()||input.files[0]!==file||!card.isConnected)return;
    ev.currentTarget.disabled=true;
    try{
     const entries=rows.map(r=>({...validate(r,getState().masters),id:crypto.randomUUID(),enteredBy:getUser().id,createdAt:new Date().toISOString()}));
     if(await commit('Imported '+entries.length+' '+sheetName+' entries','Excel',s=>{(s[collection]??=[]).unshift(...entries)})){render();toast(entries.length+' rows imported.')}
     else out.textContent='Could not save. Check the register and preview again.';
    }catch(err){out.textContent=err.message}
   };
  }catch(err){out.textContent=err.message}
  finally{btn.disabled=false}
 });
 return {upload,csvButton};
}
