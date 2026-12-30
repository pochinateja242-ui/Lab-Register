import {greenResult} from './dist/green-rejection.js';
import {laboratoryMaterials,canAccessMaterial} from './dist/laboratory-access.js';
import {monoRejection} from './dist/monolithic-rejection.js';
import {validateProperty} from './dist/property-registers.js';
import {validateWater} from './dist/water.js';
import {averageDimension} from './dist/dimension-readings.js';
import {randomUUID} from 'node:crypto';
import {calculate,dimensions,coldCrushingStrength,canEditTest,transition} from './dist/engine.js';
import {validateSpecification,canManageMaster,assessSpecification} from './dist/specifications.js';
import {validateBrickSpec,assessBrickDimensions} from './dist/brick-dimensions.js';
const same=(a,b)=>JSON.stringify(a)===JSON.stringify(b),fail=(message,status=403)=>{const e=Error(message);e.status=status;throw e;};
const text=(v,name,max=100,optional=false)=>{if(optional&&(v==null||v===''))return '';if(typeof v!=='string'||!v.trim()||v.length>max)fail('Invalid '+name,400);return v.trim();};
const inputs=['batch','specimen','customer','product','quality','date','method','d','w','s','lengthMm','breadthMm','breadth2Mm','depthMm','radiusMm','peakLoadKn','notes','materialType','dimensionSpecId','specificationId','dimensionReadings','radiusReadings','plant','productGroup','kiln','productionLot'];
export function visibleState(data,user){const scoped=['Administrator','Lab Head'].includes(user.role)?data:{...data,...Object.fromEntries(['bdRecords','apRecords','ccsRecords','chemicalRecords','sleeveRecords','mechanicalRecords','flowabilityRecords','fluxRejections','monoRejections','greenEntries','temperedEntries'].map(k=>[k,(data[k]||[]).filter(r=>canAccessMaterial(user,r.materialType))])),audit:data.audit.filter(e=>e.actor===user.id||canAccessMaterial(user,e.after?.materialType))};data=scoped;const records=data.records.filter(r=>user.role==='Operator'?r.testedBy===user.id:user.role==='Administrator'||(r.status!=='Draft'&&(user.role!=='Lab In Charge'||canAccessMaterial(user,r.materialType))));const ids=new Set(records.map(r=>r.id));return {...data,records,audit:user.role==='Operator'?data.audit.filter(e=>e.actor===user.id||ids.has(e.testId)):data.audit};}
export function normalizeMeasurement(raw,config,old=null){
 const r={materialType:['Brick','Monolithic','Casting Flux'].includes(raw.materialType)?raw.materialType:null};for(const k of ['plant','productGroup','kiln','productionLot'])r[k]=text(raw[k],k,100,true);for(const k of ['batch','specimen','customer','product','quality','date','method'])r[k]=text(raw[k],k);
 if(!/^\d{4}-\d{2}-\d{2}$/.test(r.date)||!Number.isFinite(Date.parse(r.date+'T00:00:00Z'))||new Date(r.date+'T00:00:00Z').toISOString().slice(0,10)!==r.date||r.date>new Date().toLocaleDateString('en-CA',{timeZone:'Asia/Kolkata'}))fail('Invalid or future test date.',400);
 if(!['ASTM C20','ISO 5017'].includes(r.method))fail('Unknown physical-property method.',400);
 for(const [field,key]of [['customer','customers'],['product','products'],['quality','qualities']])if(!config.masters[key].includes(r[field])&&r[field]!==old?.[field])fail('Choose a registered '+field+'.',400);
 for(const k of ['d','w','s']){if(typeof raw[k]!=='number')fail(k+' must be a number.',400);r[k]=raw[k];}Object.assign(r,calculate(r.d,r.w,r.s));r.notes=text(raw.notes,'notes',1000,true);
 raw={...raw};const dimensionReadings=raw.dimensionReadings??null,radiusReadings=raw.radiusReadings??null;
 if(dimensionReadings!==null){if(typeof dimensionReadings!=='object'||Array.isArray(dimensionReadings)||Object.keys(dimensionReadings).some(k=>!['lengthMm','breadthMm','breadth2Mm','depthMm'].includes(k)))fail('Invalid dimension readings.',400);for(const [key,values]of Object.entries(dimensionReadings))raw[key]=averageDimension(values);}
 if(radiusReadings!==null)raw.radiusMm=averageDimension(radiusReadings);
 r.dimensionReadings=dimensionReadings?structuredClone(dimensionReadings):null;r.radiusReadings=radiusReadings?structuredClone(radiusReadings):null;
 const dims=['lengthMm','breadthMm','depthMm'],present=dims.filter(k=>raw[k]!=null&&raw[k]!=='');
 for(const k of [...dims,'breadth2Mm','radiusMm','peakLoadKn'])r[k]=raw[k]===''||raw[k]==null?null:raw[k];
 if(present.length&&present.length!==3)fail('Enter length, breadth and depth together.',400);
 r.volumeDm3=null;r.weightKg=null;if(present.length)Object.assign(r,dimensions(r.lengthMm,r.breadthMm,r.depthMm,r.bd,r.breadth2Mm??r.breadthMm));else if(r.breadth2Mm!=null)fail('Breadth 2 requires the other dimensions.',400);
 r.loadedAreaMm2=null;r.ccsMpa=null;if(r.radiusMm!=null||r.peakLoadKn!=null){if(r.radiusMm==null||r.peakLoadKn==null)fail('Enter radius and peak load together.',400);Object.assign(r,coldCrushingStrength(r.radiusMm,r.peakLoadKn));}
 r.dimensionSpecId=raw.dimensionSpecId||null;let size=null;if(r.dimensionSpecId){size=config.brickSpecifications.find(p=>p.id===r.dimensionSpecId&&p.active!==false);if(!size&&old?.dimensionSpecSnapshot?.id===r.dimensionSpecId)size=old.dimensionSpecSnapshot;if(!size||!['customer','product','quality'].every(k=>size[k]===r[k]))fail('Brick drawing does not match this customer/product/grade.',400);}
 const sizeCheck=assessBrickDimensions(r,size);if(size&&sizeCheck.checks.some(c=>c.status==='Not entered'))fail('Enter all dimensions required by the drawing.',400);r.dimensionSpecSnapshot=size?structuredClone(size):null;r.sizeStatus=sizeCheck.status;r.sizeChecks=sizeCheck.checks;
 const matches=config.specifications.filter(p=>['customer','product','quality'].every(k=>p[k]===r[k]));r.specificationId=raw.specificationId||null;if(!r.specificationId&&matches.length===1)r.specificationId=matches[0].id;const specification=matches.find(p=>p.id===r.specificationId);if(r.specificationId&&!specification)fail('Choose an applicable acceptance specification revision.',400);r.specificationSnapshot=specification?structuredClone(specification):null;return r;
}
function validateMasters(next,current,user){
 if(next.masters&&!Object.hasOwn(next.masters,'productTypes'))next.masters.productTypes=current.masters.productTypes||[];const masterKeys=['customers','products','qualities','productTypes'];
 if(current.department==='Brick'){
  masterKeys.push('presses');
  if(next.masters&&!Object.hasOwn(next.masters,'presses'))next.masters.presses=current.masters.presses||[];
 }
 if(!next.masters||Object.keys(next.masters).sort().join(',')!==[...masterKeys].sort().join(','))fail('Invalid master collection.',400);
 for(const key of masterKeys){const values=next.masters[key];if(!Array.isArray(values)||values.length>10000||values.some(v=>typeof v!=='string'||!v.trim()||v.length>80)||new Set(values.map(v=>v.toLowerCase())).size!==values.length)fail('Invalid or duplicate '+key+'.',400);if(!same(values,current.masters[key]||[])&&!canManageMaster(user.role,'master',key))fail('You cannot modify '+key+'.');}
 for(const [key,kind,validate]of [['specifications','specification',validateSpecification],['brickSpecifications','brick',validateBrickSpec]]){
  if(!Array.isArray(next[key])||next[key].length>10000)fail('Invalid '+key,400);const changed=!same(next[key],current[key]);if(!changed)continue;
  if(kind==='specification'&&user.role==='Lab In Charge'){
   if(current[key].some(old=>!next[key].some(item=>same(item,old))))fail('Only new specification revisions may be added.');
   for(const item of next[key])if(!current[key].some(old=>old.id===item.id)){
    if(!item.revisionDate||!item.revisionReason||!next.masters.customers.includes(item.customer)||!next.masters.products.includes(item.product)||!next.masters.qualities.includes(item.quality))fail('Select registered values and supply revision details.',400);
   }
  }else if(kind==='specification'?!canManageMaster(user.role,kind):!['Lab In Charge','Lab Head','Administrator'].includes(user.role))fail('You cannot modify '+key+'.');
  const ids=new Set(),scopes=new Set();next[key]=next[key].map(p=>{const id=text(p.id,'specification ID',100);if(ids.has(id))fail('Duplicate specification ID.',400);ids.add(id);const normalized={...validate(p),id,...(kind==='brick'?{active:p.active!==false}:{})};const scope=JSON.stringify([normalized.customer,normalized.product,normalized.quality,kind==='brick'?normalized.name:normalized.revision]);if((kind!=='brick'||normalized.active)&&scopes.has(scope))fail('Duplicate specification scope/revision.',400);if(kind!=='brick'||normalized.active)scopes.add(scope);return normalized;});
 }
 if(!Array.isArray(next.masterTrash)||next.masterTrash.length>10000)fail('Invalid deleted-master collection.',400);
 const trashIds=new Set();for(const entry of next.masterTrash){const id=text(entry.id,'deleted-entry ID',100);if(trashIds.has(id))fail('Duplicate deleted-entry ID.',400);trashIds.add(id);if(entry.kind==='master'){if(!masterKeys.includes(entry.key))fail('Unknown deleted master type.',400);text(entry.value,'deleted master value',80);}else if(entry.kind==='specification')validateSpecification(entry.value);else fail('Unknown deleted-entry type.',400);}
 if(!same(next.masterTrash,current.masterTrash))for(const e of [...next.masterTrash,...current.masterTrash]){const other=(next.masterTrash===current.masterTrash?[]:next.masterTrash).find(t=>t.id===e.id),before=current.masterTrash.find(t=>t.id===e.id);if(same(other,before))continue;if(!canManageMaster(user.role,e.kind,e.key))fail('You cannot delete or restore this master type.');}
}
export function applyLaboratoryState(current,candidate,user,users){
 if(!candidate||!Array.isArray(candidate.records)||candidate.records.length>100000)fail('Invalid laboratory payload.',400);
 const next={...structuredClone(current),masters:structuredClone(candidate.masters),specifications:structuredClone(candidate.specifications||[]),brickSpecifications:structuredClone(candidate.brickSpecifications||[]),masterTrash:structuredClone(candidate.masterTrash||[])};
 validateMasters(next,current,user);const events=[],now=new Date().toISOString();
 for(const key of ['fluxRejections','monoRejections','greenEntries','temperedEntries'])if(candidate[key]!==undefined){
  const mono=['fluxRejections','monoRejections'].includes(key),dept=key==='fluxRejections'?'Casting Flux':mono?'Monolithic':'Brick',tempered=key==='temperedEntries',label=mono?dept+' rejection':tempered?'tempered rejection':'green rejection';
  const before=current[key]||[],incoming=candidate[key];
  if(!Array.isArray(incoming)||incoming.length>100000)fail('Invalid '+label+' register.',400);
  const known=new Map(before.map(r=>[r.id,r])),seen=new Set();
  for(const raw of incoming){
   const id=text(raw.id,label+' ID',100);
   if(seen.has(id))fail('Duplicate '+label+' ID.',409);
   seen.add(id);
   if(known.has(id)){if(JSON.stringify(raw)!==JSON.stringify(known.get(id)))fail('Saved production entries cannot be changed.',403);continue;}
   if(current.department!==dept||raw.materialType!==dept||!canAccessMaterial(user,dept)||!['Operator','Lab In Charge','Administrator'].includes(user.role))fail(dept+' production entry denied.',403);
   let value;try{value=mono?monoRejection(raw,next.masters,dept):greenResult(raw,next.masters,tempered)}catch(e){fail(e.message,400)}
   const record={...value,id,enteredBy:user.id,createdAt:now};
   (next[key]??=[]).unshift(record);
   events.push({id:randomUUID(),at:now,actor:user.id,role:user.role,batch:mono?value.productionDate:tempered?value.carNo:value.press,action:'Added '+label,after:record});
  }
  if(before.some(r=>!seen.has(r.id)))fail('Cannot remove production entries.',403);
 }
 for(const kind of ['bd','ap','ccs','chemical','sleeve','mechanical','flowability']){const key=kind+'Records',allBefore=current[key]||[],before=allBefore.filter(r=>canAccessMaterial(user,r.materialType)),incoming=candidate[key]??before;if(!Array.isArray(incoming)||incoming.length>100000)fail('Invalid property register.',400);if(before.some(r=>!incoming.some(n=>same(n,r))))fail('Existing property results cannot be changed or deleted.');const ids=new Set(before.map(r=>r.id)),duplicates=new Set(before.map(r=>(r.materialType||'Earlier entries')+'\n'+r.date+'\n'+r.customer.toLowerCase()+'\n'+r.batch.toLowerCase()+'\n'+String(r.sampleNo||'').toLowerCase()));next[key]=structuredClone(allBefore);for(const raw of incoming){if(ids.has(raw.id))continue;if(allBefore.some(r=>r.id===raw.id))fail('Laboratory access denied.');if(!['Operator','Lab In Charge','Administrator'].includes(user.role))fail('Role cannot enter property results.');if(!canAccessMaterial(user,raw.materialType||'Monolithic'))fail('Laboratory access denied.');const value=validateProperty(kind,raw,next.bdRecords||[],current.department?next.specifications:null,next.brickSpecifications||[],current.register),id=text(raw.id,'property result ID',100),unique=value.materialType+'\n'+value.date+'\n'+value.customer.toLowerCase()+'\n'+value.batch.toLowerCase()+'\n'+value.sampleNo.toLowerCase();if(duplicates.has(unique))fail('Duplicate test date / customer / batch.',409);duplicates.add(unique);ids.add(id);const record={...value,id,enteredBy:user.id,createdAt:now};next[key].unshift(record);events.push({id:randomUUID(),at:now,actor:user.id,role:user.role,batch:value.batch,action:'Added '+kind+' result',after:record});}}
 const water=candidate.waterRecords??current.waterRecords??[],beforeWater=current.waterRecords||[];
 if(!Array.isArray(water)||water.length>100000)fail('Invalid water collection.',400);
 if(beforeWater.some(r=>!water.some(n=>same(n,r))))fail('Existing water results cannot be edited or deleted.');
 const waterIds=new Set(beforeWater.map(r=>r.id)),waterKeys=new Set(beforeWater.map(r=>r.date+'\n'+r.sample.toLowerCase()));next.waterRecords=structuredClone(beforeWater);
 for(const raw of water){if(waterIds.has(raw.id))continue;if(!['Operator','Lab In Charge','Administrator'].includes(user.role))fail('This role cannot enter water results.');const id=text(raw.id,'water result ID',100),value=validateWater(raw,current.department?next.specifications:null),key=value.date+'\n'+value.sample.toLowerCase();if(waterKeys.has(key))fail('Duplicate water date / sample.',409);waterKeys.add(key);waterIds.add(id);const record={...value,id,enteredBy:user.id,createdAt:now};next.waterRecords.unshift(record);events.push({id:randomUUID(),at:now,actor:user.id,role:user.role,batch:value.sample,action:'Added water result',after:record});}

 for(const key of ['masters','specifications','brickSpecifications','masterTrash'])if(!same(next[key],current[key]))events.push({id:randomUUID(),at:now,actor:user.id,role:user.role,batch:'Master data',action:'Updated '+key,before:current[key],after:next[key]});
 const visible=visibleState(current,user).records;if(visible.some(r=>!candidate.records.some(c=>c.id===r.id)))fail('Test deletion is not permitted.');
 const ids=new Set();for(const raw of candidate.records){const id=text(raw.id,'test ID',100);if(ids.has(id))fail('Duplicate test ID.',400);ids.add(id);const old=current.records.find(r=>r.id===id);
  if(old&&!visible.some(r=>r.id===id))fail('Test is not accessible.');
  if(old&&same(raw,old))continue;
  if(old&&raw.version!==old.version)fail('Record version conflict. Refresh and retry.',409);
  const measurementChanged=!old||inputs.some(k=>!same(raw[k]??null,old[k]??null));const statusChanged=!old||raw.status!==old.status;
  if(old&&(!same(raw.testedBy,old.testedBy)||!same(raw.createdAt,old.createdAt)))fail('Author and creation timestamp cannot be changed.');
  if(!old&&user.role!=='Operator')fail('Only Operators can create tests.');
  if(old&&measurementChanged&&!canEditTest(old,user.role,user.id))fail('Measurements are locked at this review stage.');
  if(!old&&!['Draft','Pending'].includes(raw.status))fail('New tests must be drafts or operator submissions.');
  let r=old?{...old}:{};if(measurementChanged){if(!['Administrator','Lab Head'].includes(user.role)&&!canAccessMaterial(user,raw.materialType||old?.materialType||user.laboratory))fail('Laboratory access denied.');const values=normalizeMeasurement({...raw,materialType:raw.materialType||old?.materialType||user.laboratory},next,old);r={...r,...values};}
  if(!old)r={...r,id,testedBy:user.id,createdAt:now,status:'Draft',demo:false};
  let action=old?'edit':'create';if(statusChanged){const target=raw.status;let command;if((old?.status||'Draft')==='Draft'&&target==='Pending')command='submit';else if(old?.status==='Pending'&&target==='PendingHead')command='forward';else if(old?.status==='PendingHead'&&target==='Approved')command='approve';else if(target==='Rejected')command='reject';else if(!old&&target==='Draft')command=null;else fail('Invalid workflow transition.',409);
   if(command){if(command==='approve'){const check=assessSpecification(r,next.specifications);if(!r.specificationSnapshot||check.status!=='Within spec')fail('Final approval requires a selected specification, complete required results and no out-of-spec values.',409);if(/Under|Over|over/.test(r.sizeStatus||''))fail('Final approval requires dimensions within tolerance.',409);}
    r=transition(r,command,user.role,user.id,text(raw.reason||raw.reviewNotes,'review notes',1000,true));action=command;}
  }
  if(old&&!measurementChanged&&!statusChanged)continue;
  if(measurementChanged&&old){const changes=Object.fromEntries(inputs.filter(k=>!same(old[k]??null,r[k]??null)).map(k=>[k,{before:old[k]??null,after:r[k]??null}]));r.editHistory=[...(old.editHistory||[]),{actorId:user.id,role:user.role,at:now,changes}];r.editedBy=user.id;}
  r.version=(old?.version||0)+1;r.updatedAt=now;const index=next.records.findIndex(x=>x.id===id);if(index<0)next.records.push(r);else next.records[index]=r;events.push({id:randomUUID(),at:now,actor:user.id,role:user.role,testId:id,batch:r.batch,action,status:r.status,version:r.version,before:old||null,after:r});
 }
 const unique=new Set();for(const r of next.records){if(!users.some(u=>u.id===r.testedBy))fail('Test operator account does not exist.',400);const key=JSON.stringify([r.batch.toLowerCase(),r.specimen.toLowerCase()]);if(unique.has(key))fail('Batch/specimen already exists.',409);unique.add(key);}
 return {state:next,events};
}
