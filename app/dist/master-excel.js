export function installMasterExcel({labels,department,canEdit,getState,commit,render,toast,esc}){
 const keys=Object.keys(labels).filter(k=>k!=='presses'||department==='Brick');
 const permitted=k=>keys.includes(k)&&canEdit(k);
 const norm=s=>String(s??'').trim().toLowerCase();
 const selected=k=>keys.filter(x=>(!k||x===k)&&permitted(x));
 function panel(){
  if(!selected('').length)return '';
  return `<section class="card" id="master-excel" style="margin-bottom:22px">
   <div class="card-head"><h3>Excel upload</h3><button type="button" class="secondary" data-template>Download Excel template</button></div>
   <div class="card-body"><div class="form-grid">
   <label>Master category<select name="category"><option value="">All categories</option>${selected('').map(k=>'<option value="'+k+'">'+labels[k]+'</option>').join('')}</select></label>
   <label>Excel workbook (.xlsx)<input type="file" accept=".xlsx"></label></div>
   <p class="helper">Use one worksheet per category and one value per row. Leave unused sheets empty. Up to 1,000 values per sheet and 5 MB per workbook. New entries are shared across both ${esc(department)} registers. Existing values are kept.</p>
   <button type="button" class="primary" data-check>Validate and preview</button>
   <div data-results style="margin-top:12px" role="status"></div></div></section>`;
 }
 async function template(key){
  const book=new ExcelJS.Workbook();
  for(const k of selected(key)){
   const sheet=book.addWorksheet(labels[k]);
   sheet.getColumn(1).width=48;sheet.getColumn(1).numFmt='@';
   const h=sheet.addRow([labels[k]]);h.height=26;
   h.getCell(1).font={bold:true,color:{argb:'FFFFFFFF'}};
   h.getCell(1).fill={type:'pattern',pattern:'solid',fgColor:{argb:'FF2957A4'}};
   sheet.views=[{state:'frozen',ySplit:1}];
  }
  const a=document.createElement('a');
  a.href=URL.createObjectURL(new Blob([await book.xlsx.writeBuffer()],{type:'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'}));
  a.download='IFGL-'+department+'-'+(labels[key]||'Master Data')+'.xlsx';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),30000);
 }
 async function parse(file,key){
  if(!file||!file.name.toLowerCase().endsWith('.xlsx')||file.size>5*1024*1024)throw Error('Choose an .xlsx workbook up to 5 MB.');
  const book=new ExcelJS.Workbook();
  try{await book.xlsx.load(await file.arrayBuffer())}catch{throw Error('Cannot read this workbook. Use the downloaded Excel template.')}
  const candidates=selected(key),items=[],errors=[];
  let skipped=0;
  const {masters,masterTrash=[]}=getState();
  for(const sheet of book.worksheets){
   const header=norm(sheet.getCell('A1').value);
   const k=candidates.find(x=>norm(labels[x])===header);
   if(!k){
    if(key&&keys.some(x=>norm(labels[x])===header))continue;
    throw Error('Check the heading in '+sheet.name+'!A1. Use the template for '+department+'.');
   }
   if(sheet.rowCount>1001||sheet.columnCount>1)throw Error(sheet.name+' requires one column with up to 1,000 values.');
   const seen=new Set([...(masters[k]||[]),...items.filter(x=>x.k===k).map(x=>x.value)].map(norm));
   const deleted=new Set(masterTrash.filter(t=>t.kind==='master'&&t.key===k).map(t=>norm(t.value)));
   for(let i=2;i<=sheet.rowCount;i++){
    const v=sheet.getCell(i,1).value;
    if(v==null||!String(v).trim())continue;
    const value=String(v).trim(),id=norm(value);
    if(!['string','number'].includes(typeof v)||value.length>80){errors.push(sheet.name+' row '+i+' needs plain text or a number of up to 80 characters.');continue}
    if(deleted.has(id)){errors.push(sheet.name+' row '+i+' contains a deleted entry. Restore it in Master Data first.');continue}
    if(seen.has(id)){skipped++;continue}
    seen.add(id);items.push({k,value});
   }
   if(seen.size>10000)errors.push(labels[k]+' would exceed 10,000 entries.');
  }
  if(errors.length)throw Error('Nothing saved. '+errors.slice(0,6).join(' '));
  if(!items.length)throw Error(skipped?'No new entries. '+skipped+' duplicates skipped.':'No values found for the selected categories.');
  return {items,skipped};
 }
 document.addEventListener('change',e=>{
  const card=e.target.closest('#master-excel');if(!card)return;
  card.querySelector('[data-results]').replaceChildren();
 });
 document.addEventListener('click',async e=>{
  const shortcut=e.target.closest('[data-master-excel]');
  const card=document.getElementById('master-excel');if(!card)return;
  const select=card.querySelector('select'),input=card.querySelector('input'),out=card.querySelector('[data-results]');
  if(shortcut){
   select.value=shortcut.dataset.masterExcel;input.value='';out.replaceChildren();
   card.scrollIntoView({block:'center'});input.focus({preventScroll:true});return;
  }
  const btn=e.target.closest('[data-template],[data-check]');
  if(!btn||!card.contains(btn)||btn.disabled)return;
  const key=select.value,file=input.files[0];
  if(!selected(key).length)return;
  btn.disabled=true;
  try{
   if(btn.hasAttribute('data-template')){await template(key);return}
   out.textContent='Checking workbook…';
   const {items,skipped}=await parse(file,key);
   if(!card.isConnected||input.files[0]!==file||select.value!==key)return;
   out.innerHTML=`<p><strong>${items.length} new entries</strong> · ${skipped} duplicates skipped</p>
    <div class="table-wrap" style="max-height:260px;overflow:auto"><table><thead><tr><th>Category</th><th>New value</th></tr></thead><tbody>${items.map(({k,value})=>'<tr><td>'+labels[k]+'</td><td>'+esc(value)+'</td></tr>').join('')}</tbody></table></div>
    <button class="primary" type="button" data-confirm-master>Confirm import</button> <button class="secondary" type="button" data-cancel-master>Cancel</button>`;
   out.querySelector('[data-cancel-master]').onclick=()=>out.replaceChildren();
   out.querySelector('[data-confirm-master]').onclick=async evt=>{
    if(!card.isConnected||input.files[0]!==file||select.value!==key)return;
    evt.currentTarget.disabled=true;
    try{
     const saved=await commit('Imported '+items.length+' master entries from Excel','Master data',s=>{
      for(const {k,value} of items){
       if(!permitted(k))throw Error('Master editing is restricted.');
       const target=s.masters[k]??=[];
       if(target.some(x=>norm(x)===norm(value)))throw Error('Master data changed. Preview the workbook again.');
       target.push(value);
      }
     });
     if(saved){render();toast(items.length+' master entries imported.')}
     else out.textContent='Could not save the import. Check Master data before retrying.';
    }catch(err){out.textContent=err.message}
   };
  }catch(err){out.textContent=err.message}
  finally{btn.disabled=false}
 });
 return panel;
}
