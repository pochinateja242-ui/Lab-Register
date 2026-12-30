import {specProperties,validateSpecification} from './specifications.js';
const meta=['Customer','Product','Quality','Revision date','Revision no.','Reason for revision','Source / document reference'];
export const specHeaders=[...meta,...specProperties.flatMap(p=>['LSL','USL'].map(side=>p.label+' ('+p.unit+') '+side))];
const identity=p=>JSON.stringify([p.customer,p.product,p.quality,p.revision]);
export function readProfiles(sheet,state,department){
 if(!sheet||sheet.name!==department||sheet.rowCount>1001)throw Error('Use the '+department+' worksheet with up to 1,000 data rows.');
 const header=sheet.getRow(1);
 if(header.cellCount!==specHeaders.length||specHeaders.some((h,i)=>header.getCell(i+1).value!==h))throw Error('Use the current template without changing the headings or column order.');
 const seen=new Set((state.specifications||[]).map(identity)),profiles=[];
 for(let n=2;n<=sheet.rowCount;n++){
  const row=sheet.getRow(n);if(!row.hasValues)continue;
  try{
   const values=specHeaders.map((label,i)=>{
    const cell=row.getCell(i+1),v=cell.value;
    if(i===3&&v instanceof Date)return v.toISOString().slice(0,10);
    if(v==null||String(v).trim()==='')return '';
    if(!['string','number'].includes(typeof v))throw Error('Use plain values for '+label+'.');
    if(i<7)return String(v).trim();
    if(cell.numFmt?.includes('%')){if(typeof v!=='number'||specProperties[Math.floor((i-7)/2)].unit!=='%')throw Error('Unexpected percentage for '+label);return Number((100*v).toPrecision(14));}
    return v;
   });
   const [customer,product,quality,revisionDate,revision,revisionReason,reference]=values;
   for(const [field,value] of [['customers',customer],['products',product],['qualities',quality]])if(!state.masters[field].includes(value))throw Error('Choose a registered value from '+field+' in Master Data.');
   const limits=Object.fromEntries(specProperties.map((p,i)=>[p.key,{min:values[7+i*2],max:values[8+i*2]}]));
   const profile=validateSpecification({customer,product,quality,revisionDate,revision,revisionReason,reference,limits});
   if(seen.has(identity(profile)))throw Error('This revision already exists for the customer, product and quality.');
   seen.add(identity(profile));profiles.push({...profile,id:crypto.randomUUID()});
  }catch(error){throw Error('Row '+n+' — '+error.message);}
 }
 if(!profiles.length)throw Error('No specification rows found.');
 return profiles;
}
export const uploadCard='<section class="card" style="margin-top:22px"><div class="card-head"><h3>Excel upload</h3><button class="secondary" id="spec-template">Download Excel template</button></div><form id="spec-upload" class="card-body"><p>Enter one revision per row. Use the names in Master Data and YYYY-MM-DD for revision dates. Leave unused limits blank.</p><label>Excel workbook (.xlsx, up to 5 MB)<input type="file" required accept=".xlsx" name="workbook"></label><button class="primary">Validate and preview</button><div id="spec-preview" aria-live="polite"></div></form></section>';
export function installSpecUpload({getState,department,role,commit,render,toast}){
 if(!['Administrator','Lab Head','Lab In Charge'].includes(role))return;
 document.addEventListener('click',async e=>{
  if(e.target.id!=='spec-template')return;
  try{const book=new window.ExcelJS.Workbook(),sheet=book.addWorksheet(department);
   sheet.addRow(specHeaders);sheet.getRow(1).font={bold:true,color:{argb:'FFFFFFFF'}};
   sheet.getRow(1).fill={type:'pattern',pattern:'solid',fgColor:{argb:'FF2957A4'}};
   sheet.columns.forEach((c,i)=>c.width=Math.max(19,specHeaders[i].length+4));sheet.views=[{state:'frozen',xSplit:3,ySplit:1}];
   const url=URL.createObjectURL(new Blob([await book.xlsx.writeBuffer()])),a=document.createElement('a');a.href=url;a.download=department+'-Standard-Specifications.xlsx';a.click();setTimeout(()=>URL.revokeObjectURL(url),3000);
  }catch(error){toast(error.message);}
 });
 document.addEventListener('change',e=>{if(e.target.form?.id==='spec-upload')document.querySelector('#spec-preview').replaceChildren();});
 document.addEventListener('submit',async e=>{
  if(e.target.id!=='spec-upload')return;e.preventDefault();
  const preview=e.target.querySelector('#spec-preview'),file=e.target.elements.workbook.files[0];preview.textContent='Checking workbook…';
  try{if(!file||file.size>5242880||!file.name.toLowerCase().endsWith('.xlsx'))throw Error('Choose an .xlsx file up to 5 MB.');
   const book=new window.ExcelJS.Workbook();await book.xlsx.load(await file.arrayBuffer());
   if(file!==e.target.elements.workbook.files[0])return;
   const sheet=book.getWorksheet(department),profiles=readProfiles(sheet,getState(),department);
   preview.textContent=profiles.length+' revisions ready for review.';
   const wrap=document.createElement('div'),table=document.createElement('table');wrap.className='table-wrap';wrap.append(table);preview.append(wrap);
   for(const values of [[...meta,'Limits'],...profiles.map(p=>[p.customer,p.product,p.quality,p.revisionDate,p.revision,p.revisionReason,p.reference,specProperties.filter(k=>p.limits[k.key].min!=null||p.limits[k.key].max!=null).map(k=>k.label+' LSL '+(p.limits[k.key].min??'—')+' / USL '+(p.limits[k.key].max??'—')).join(' · ')])]){
    const tr=table.insertRow();for(const v of values)tr.insertCell().textContent=v;
   }
   const button=document.createElement('button');button.type='button';button.className='primary';button.textContent='Confirm import';preview.append(button);
   button.onclick=async()=>{button.disabled=true;try{const rows=readProfiles(sheet,getState(),department);if(await commit('Imported '+rows.length+' standard specifications',department,n=>{n.specifications.push(...rows);})){render();toast('Specifications imported.');}}catch(err){preview.textContent=err.message;}finally{button.disabled=false;}};
  }catch(error){preview.textContent=error.message;}
 });
}
