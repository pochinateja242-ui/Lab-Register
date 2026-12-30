import {isLimitField,bindSpecification,assessRegisterSpecification,matchingSpecifications,specificationOptions} from './specification-limits.js';
import {laboratoryMaterials,canAccessMaterial} from './laboratory-access.js';
import {calculate} from './engine.js';
export const propertyConfigs={flowability:{title:"Casting Flux Flowability and Basicity",unit:"laboratory units, ratio and M/C (%)",label:"Flowability and Basicity",fields:[["flowabilityUsl","Flowability USL"],["flowabilityLsl","Flowability LSL"],["flowability","Flowability"],["basicityUsl","Basicity USL"],["basicityLsl","Basicity LSL"],["basicity","Basicity"],["mcPercent","M/C %"]]},mechanical:{title:'Mechanical Property',unit:'kg/cm²',label:'MOR',fields:[['usl','MOR USL'],['lsl','MOR LSL'],['value','MOR @110°C, 16 hrs (kg/cm²)'],['plcUsl','PLC % USL'],['plcLsl','PLC % LSL'],['plcValue','PLC @1450°C / 2 hrs (%)']]},sleeve:{title:'Sleeve Analysis',unit:'% retained / passing',label:'Sleeve Analysis',fields:[["plus600micron","+600 micron"],["plus500micron","+500 micron"],["plus400micron","+400 micron"],["plus250micron","+250 micron"],["plus125micron","+125 micron"],["minus125micron","−125 micron"],["plus5","+5.0mm"],["plus3","+3.0mm"],["plus2","+2.0mm"],["sieveSum123","sum(1–3)"],["plus1","+1.0mm"],["plus05","+0.5mm"],["plus025","+0.25mm"],["plus0212","+0.212mm"],["plus02","+0.2mm"],["plus015","+0.15mm"],["plus009","+0.09mm"],["plus0075","+0.075mm"],["minus0075","−0.075mm"],["sieveSum075","sum(+0.075mm, −0.075mm)"],["plus0063","+0.063mm"],["minus0063","−0.063mm"]]},chemical:{title:'Chemical Analysis',unit:'%',label:'Chemical Analysis',fields:[["Na2O","Na2O %"],["MgO","MgO %"],["Al2O3","Al2O3 %"],["SiO2","SiO2 %"],["P2O5","P2O5 %"],["SO3","SO3 %"],["K2O","K2O %"],["CaO","CaO %"],["TiO2","TiO2 %"],["V2O5","V2O5 %"],["Cr2O3","Cr2O3 %"],["NiO","NiO %"],["CuO","CuO %"],["ZnO","ZnO %"],["SrO","SrO %"],["ZrO2","ZrO2 %"],["BaO","BaO %"],["HfO2","HfO2 %"],["PbO","PbO %"],["Mn2O3","Mn2O3 %"],["F","F %"],["totalLoi","Total LOI"]]},bd:{title:'Bulk Density',unit:'g/cm³',label:'BD',fields:[['d','Dry weight (g)'],['w','Suspended weight (g)'],['s','Saturated weight (g)'],['usl','BD USL'],['lsl','BD LSL'],['value','BD'],['waUsl','Water absorption USL (%)'],['waLsl','Water absorption LSL (%)'],['wa','Water absorption (%)']]},ap:{title:'Apparent Porosity',unit:'%',label:'AP',fields:[['d','Dry weight (g)'],['w','Suspended weight (g)'],['s','Saturated weight (g)'],['usl','AP USL'],['lsl','AP LSL'],['value','AP']]},ccs:{title:'CCS',unit:'MPa',label:'CCS',fields:[['length1','Length reading 1 (mm)'],['length2','Length reading 2 (mm)'],['length3','Length reading 3 (mm)'],['lengthAvg','Length AVG (mm)'],['breadth1','Breadth reading 1 (mm)'],['breadth2','Breadth reading 2 (mm)'],['breadth3','Breadth reading 3 (mm)'],['breadthAvg','Breadth AVG (mm)'],['depth1','Depth reading 1 (mm)'],['depth2','Depth reading 2 (mm)'],['depth3','Depth reading 3 (mm)'],['depthAvg','Depth AVG (mm)'],['volumeDm3','Volume (dm³)'],['densityBd','BD (g/cm³)'],['weightKg','Weight (kg)'],['usl','CCS USL'],['value','CCS']]}};
const brickAxes=[['length','Length'],['breadthA','Breadth 1'],['breadthB','Breadth 2'],['depth','Depth']];
const morAxes=[['morBreadth','MOR breadth'],['morHeight','MOR height']];
const plcAxes=[['plcOriginal','PLC original length'],['plcFinal','PLC final length']];
const monoMechanical=(kind,dept)=>kind==='mechanical'&&dept==='Monolithic';
const brickStrength=(kind,dept,register=globalThis.IFGL_REGISTER)=>kind==='ccs'&&dept==='Brick'&&register==='inprocess';
const autoValue=(kind,dept,register)=>brickStrength(kind,dept,register)||['bd','ap'].includes(kind)||(kind==='ccs'&&dept==='Monolithic')||monoMechanical(kind,dept);
const autoField=(k,kind,dept,register)=>(k==='value'&&autoValue(kind,dept,register))||(k==='plcValue'&&monoMechanical(kind,dept));
export function calculateMonoPLC(raw){
 const out={};
 for(const [key] of plcAxes){
  const values=[1,2,3].map(i=>Number(raw[key+i]));
  out[key+'Avg']=values.every(v=>Number.isFinite(v)&&v>0)?(values[0]+values[1]+values[2])/3:null;
 }
 const original=out.plcOriginalAvg,final=out.plcFinalAvg;
 const pct=original&&final?(final-original)/original*100:null;
 out.plcValue=Number.isFinite(pct)?Number(pct.toFixed(12)):null;
 return out;
}
export function calculateMonoMOR(raw){
 const out={};
 for(const [key] of morAxes){
  const v=[1,2,3].map(i=>Number(raw[key+i]));
  out[key+'Avg']=v.every(n=>Number.isFinite(n)&&n>0)?(v[0]+v[1]+v[2])/3:null;
 }
 const water=Number(raw.waterKg),b=out.morBreadthAvg,h=out.morHeightAvg;
 const mor=b&&h&&water>0?(water/100*0.8*0.147)/(b*h*h):null;
 out.value=Number.isFinite(mor)&&mor>0?Number(mor.toPrecision(15)):null;
 return out;
}
const brickBD=(kind,dept,register=globalThis.IFGL_REGISTER)=>kind==='bd'&&dept==='Brick'&&register==='inprocess';
const fluxBD=(kind,dept)=>kind==='bd'&&dept==='Casting Flux';
export function fluxDensity(raw){
 const mass=Number(raw.massG),volume=Number(raw.pycnometerVolumeCm3);
 const value=mass/volume;
 return [mass,volume,value].every(n=>Number.isFinite(n)&&n>0)?value:null;
}
export function taperedDensity(raw){
 const [l,a,b,h,kg]=['lengthMm','breadth1Mm','breadth2Mm','depthMm','brickWeightKg'].map(k=>Number(raw[k]));
 const positive=n=>Number.isFinite(n)&&n>0;
 const volume=l*((a+b)/2)*h/1e6;
 const volumeDm3=[l,a,b,h,volume].every(positive)?volume:null;
 const value=volumeDm3&&positive(kg)&&positive(kg/volumeDm3)?kg/volumeDm3:null;
 return {volumeDm3,value,bd:value};
}
export function registerFields(kind,department,register=globalThis.IFGL_REGISTER){
 if(brickStrength(kind,department,register))return registerFields('ccs','Monolithic').map(([k,label])=>[k,k==='bdBreadthCm'?'Mean BD breadth (cm)':label]);
 if(fluxBD(kind,department))return [['massG','Sample mass (g)'],['pycnometerVolumeCm3','Pycnometer volume (cm³)'],['usl','BD USL'],['lsl','BD LSL'],['value','BD (g/cm³)']];
 if(brickBD(kind,department,register))return [['brickWeightKg','Brick weight (kg)'],['lengthMm','Length (mm)'],['breadth1Mm','Breadth 01 (mm)'],['breadth2Mm','Breadth 02 (mm)'],['depthMm','Depth (mm)'],['volumeDm3','Volume (dm³)'],['usl','BD USL'],['lsl','BD LSL'],['value','BD (g/cm³)']];
 if(department==='Monolithic'){
  if(kind==='mechanical')return [
   ['waterKg','Net water weight (kg)'],
   ...morAxes.flatMap(([key,label])=>[
    ...[1,2,3].map(i=>[key+i,label+' reading '+i+' (cm)']),
    [key+'Avg',label+' average (cm)']
   ]),...propertyConfigs.mechanical.fields.slice(0,3),
   ...plcAxes.flatMap(([key,label])=>[
    ...[1,2,3].map(i=>[key+i,label+' reading '+i+' (cm)']),
    [key+'Avg',label+' average (cm)']
   ]),...propertyConfigs.mechanical.fields.slice(3)];
  const geometry=propertyConfigs.ccs.fields;
  if(kind==='bd')return [['d','Dry mass (g)'],...geometry.slice(0,13),['s','Saturated weight (g, optional for WA)'],...propertyConfigs.bd.fields.slice(3)];
  if(kind==='ccs')return [
   ['peakLoadKn','Peak load displayed (kN)'],
   ...ccsLengths.flatMap(([key,label])=>[
    ...[1,2,3].map(i=>[key+i,label+' reading '+i+' (cm)']),
    [key+'Avg',label+' average (cm)']
   ]),
   ['bdBreadthCm','BD breadth (cm)'],['loadedAreaCm2','Loaded area (cm²)'],
   ['ccsKgCm2','CCS (kg/cm²)'],['usl','CCS USL (MPa)'],['value','CCS (MPa)'],
   ...geometry.slice(12,15)];
 }
 if(kind!=='ccs'||department!=='Brick')return propertyConfigs[kind].fields;
 return [...brickAxes.flatMap(([key,label])=>[
  ...[1,2,3].map(i=>[key+i,label+' reading '+i+' (mm)']),
  [key+'Avg',label+' AVG (mm)']
 ]),['breadthAvg','Mean breadth (mm)'],...propertyConfigs.ccs.fields.filter(([k])=>!/^(length|breadth|depth)/.test(k))];
}
function brickDimensions(r){
 const means={};
 for(const [axis] of brickAxes){
  const values=[1,2,3].map(i=>Number(r[axis+i]));
  means[axis+'Avg']=values.every(v=>Number.isFinite(v)&&v>0)?(values[0]+values[1]+values[2])/3:null;
 }
 const {breadthAAvg:a,breadthBAvg:b}=means;
 return {...means,breadthAvg:a&&b?(a+b)/2:null};
}
export function displayMeasurement(kind,r){
 if(kind!=='ccs'||r.materialType!=='Brick'||r.breadthA1!=null||r.breadth3!=null)return r;
 return {...r,breadthAAvg:r.breadth1,breadthBAvg:r.breadth2};
}
const derivedField=k=>k.startsWith('size')||['wa','status','sieveSum123','sieveSum075'].includes(k)||k.endsWith('Avg')||['volumeDm3','densityBd','weightKg','bdMatchStatus','bdBreadthCm','loadedAreaCm2','ccsKgCm2'].includes(k);
const axes=['length','breadth','depth'];
export function monoDensity(raw){
 const out={};
 for(const axis of axes){
  const v=[1,2,3].map(i=>Number(raw[axis+i]));
  out[axis+'Avg']=v.every(x=>Number.isFinite(x)&&x>0)?(v[0]+v[1]+v[2])/3:null;
 }
 const volume=out.lengthAvg*out.breadthAvg*out.depthAvg/1e6;
 out.volumeDm3=Number.isFinite(volume)&&volume>0?volume:null;
 const mass=Number(raw.d),bd=mass/(volume*1000);
 out.value=out.bd=out.volumeDm3&&Number.isFinite(bd)&&bd>0?bd:null;
 const sat=Number(raw.s);
 out.wa=mass>0&&sat>=mass&&Number.isFinite(sat)?(sat-mass)/mass*100:null;
 return out;
}
function matchingBD(record,bdRecords){
 return bdRecords.filter(r=>['customer','batch','sampleNo'].every(k=>String(r[k]??'').trim().toLowerCase()===String(record[k]??'').trim().toLowerCase())&&r.materialType===record.materialType&&r.productionDate===record.productionDate&&r.date===record.date&&Number.isFinite(r.value)&&r.value>0&&(!record.register||!r.register||record.register===r.register));
}
const ccsLengths=[['ccsOriginal','CCS original length'],['ccsFinal','CCS final length']];
export function monoStrength(raw,breadth){
 const out={};
 for(const [key] of ccsLengths){
  const v=[1,2,3].map(i=>Number(raw[key+i]));
  out[key+'Avg']=v.every(n=>Number.isFinite(n)&&n>0)?(v[0]+v[1]+v[2])/3:null;
 }
 const area=out.ccsOriginalAvg*breadth,load=Number(raw.peakLoadKn);
 out.loadedAreaCm2=Number.isFinite(area)&&area>0?area:null;
 // The lab uses 101.97 for kgf/cm². 1 kN/cm² is exactly 10 MPa.
 const strength=factor=>{
  const v=load*factor/area;
  return out.loadedAreaCm2&&Number.isFinite(v)&&v>0?Number(v.toPrecision(15)):null;
 };
 out.ccsKgCm2=strength(101.97);
 out.value=strength(10);
 return out;
}
function brickCCS(raw,records){
 const matches=matchingBD({...raw,register:'inprocess'},records);
 if(matches.length!==1)throw Error(matches.length?'Multiple matching BD samples. Check the sample number.':'Save a matching Brick Inprocess BD sample first. Check both dates, customer, batch and sample number.');
 const b=matches[0];
 if(!taperedDensity(b).value)throw Error('The matched BD sample needs brick weight and both breadths, length and depth.');
 return {lengthAvg:b.lengthMm,breadthAAvg:b.breadth1Mm,breadthBAvg:b.breadth2Mm,depthAvg:b.depthMm,
 bdBreadthCm:(Number(b.breadth1Mm)+Number(b.breadth2Mm))/20,volumeDm3:b.volumeDm3,densityBd:b.value,weightKg:b.brickWeightKg,
 bdSourceId:b.id,bdSourceTestDate:b.date,bdMatchStatus:'Matched Brick BD sample '+b.sampleNo};
}
function monoCCS(raw,records){
 const matches=matchingBD(raw,records);
 if(matches.length!==1)throw Error(matches.length?'Multiple BD matches. Check the sample number.':'Save a matching Monolithic BD sample first. Check customer, batch, sample number and both dates.');
 const bd=matches[0];
 if(!(Number.isFinite(bd.volumeDm3)&&bd.volumeDm3>0))throw Error('This BD record has no measured dimensions. Use a BD sample with a saved volume.');
 if(!Number.isFinite(bd.breadthAvg)||bd.breadthAvg<=0)throw Error('Choose a BD sample with a saved average breadth.');
 return {bdBreadthCm:bd.breadthAvg/10,volumeDm3:bd.volumeDm3,densityBd:bd.value,weightKg:bd.d/1000,bdSourceId:bd.id,bdSourceTestDate:bd.date,bdMatchStatus:'Matched BD sample '+bd.sampleNo};
}
export function ccsGeometry(record,bdRecords=[]){
 if(record.materialType==='Brick'&&record.ccsOriginalAvg!=null&&record.bdSourceId)return record;
 if(record.materialType==='Monolithic'&&record.length1==null){
  if(record.bdSourceId&&record.volumeDm3>0)return record;
  return monoCCS(record,bdRecords);
 }
 const values=['length','breadth','depth'].map(axis=>record[axis+'Avg']);if(!values.every(v=>Number.isFinite(v)&&v>0))return {volumeDm3:null,densityBd:null,weightKg:null,bdMatchStatus:'Enter complete dimensions'};const volumeDm3=values[0]*values[1]*values[2]/1e6;if(!Number.isFinite(volumeDm3)||volumeDm3<=0)throw Error('Volume is outside the supported calculation range.');const matches=matchingBD(record,bdRecords);if(matches.length!==1)return {volumeDm3,densityBd:null,weightKg:null,bdSourceId:null,bdMatchStatus:matches.length?'Multiple exact BD matches':'No matching BD result'};const bd=matches[0],weightKg=volumeDm3*bd.value;if(!Number.isFinite(weightKg))throw Error('Weight is outside the supported range.');return {volumeDm3,densityBd:bd.value,weightKg,bdSourceId:bd.id,bdSourceTestDate:bd.date,bdMatchStatus:'BD test '+bd.date};}
const sizes=[['lengthMm','lengthAvg','Length'],['breadthMm','breadthAAvg','Breadth 1'],['breadth2Mm','breadthBAvg','Breadth 2'],['depthMm','depthAvg','Depth']];
export const drawingColumns=[['dimensionSpecId','Brick drawing ID or reference'],['sizeDrawing','Brick standard'],['sizeDecision','Dimension result'],...sizes.flatMap(([key,,label])=>[['size_'+key,label+' standard ± tolerance (mm)'],['sizeCheck_'+key,label+' check']])];
function availableDrawings(raw,list){
 const norm=v=>String(v??'').trim().toLowerCase();
 return list.filter(p=>p.active!==false&&['customer','product','quality'].every(k=>norm(p[k])&&norm(p[k])===norm(raw[k])));
}
export function checkDrawing(row,spec){
 const result={dimensionSpecId:spec.id,sizeDrawing:spec.name+' · '+spec.reference,sizeSnapshot:structuredClone(spec.limits)};
 const failed=[];let complete=true;
 for(const [key,avg,label] of sizes){
  const limit=spec.limits[key==='breadth2Mm'&&!spec.tapered?'breadthMm':key];
  if(!limit||!Number.isFinite(limit.nominal)||!Number.isFinite(limit.tolerance)||limit.tolerance<0||limit.nominal<=limit.tolerance)throw Error('Invalid brick standard for '+label);
  const {nominal:n,tolerance:t}=limit,v=row[avg],eps=Number.EPSILON*Math.max(1,n)*8;
  const status=!(v>0)?'Pending':v<n-t-eps?'Undersized':v>n+t+eps?'Oversized':'Within limits';
  result['size_'+key]=n+' ± '+t;
  result['sizeCheck_'+key]=status;
  if(status==='Pending')complete=false;
  else if(status!=='Within limits')failed.push(label+' '+status.toLowerCase());
 }
 result.sizeDecision=failed.length?'Reject — '+failed.join(', '):complete?'Pass':'Pending';
 return result;
}
export function validateProperty(kind,raw,bdRecords=[],profiles=null,drawings=null,register=globalThis.IFGL_REGISTER){const bound=profiles?bindSpecification(kind,raw,profiles):raw;const row=assessRegisterSpecification(kind,validatePropertyMeasurement(kind,bound,bdRecords,register),bound);
 if(kind==='ccs'&&row.materialType==='Brick'&&drawings!==null){
  const id=String(raw.dimensionSpecId??'').trim(),list=availableDrawings({...raw,...row},drawings);
  const matches=list.filter(p=>id&&(p.id===id||p.reference===id));
  if(matches.length!==1)throw Error('Choose one active brick drawing matching customer, product and quality. Use its ID for duplicate references.');
  Object.assign(row,checkDrawing(row,matches[0]));
 }
 return row;
}
function validatePropertyMeasurement(kind,raw,bdRecords=[],register){const config=propertyConfigs[kind];if(!config)throw Error('Unknown property register.');raw={...raw,sampleNo:typeof raw.sampleNo==='number'&&Number.isFinite(raw.sampleNo)?String(raw.sampleNo):raw.sampleNo};const materialType=raw.materialType||'Monolithic';if(!['Monolithic','Brick','Casting Flux'].includes(materialType))throw Error('Choose Monolithic or Brick.');if(kind==='flowability'&&materialType!=='Casting Flux')throw Error('Flowability and Basicity is restricted to Casting Flux.');const result={materialType};if(kind!=='flowability'){if(typeof raw.quality!=='string'||!raw.quality.trim()||raw.quality.length>100)throw Error('Choose a quality.');result.quality=raw.quality.trim();}for(const k of ['date','productionDate']){const v=String(raw[k]||'');if(!/^\d{4}-\d{2}-\d{2}$/.test(v)||!Number.isFinite(Date.parse(v))||new Date(v+'T00:00:00Z').toISOString().slice(0,10)!==v)throw Error('Enter valid test and production dates.');result[k]=v;}if(result.productionDate>result.date)throw Error('Production date cannot follow test date.');for(const k of ['customer','batch','sampleNo']){if(typeof raw[k]!=='string'||!raw[k].trim()||raw[k].length>100)throw Error('Enter customer, batch number and sample number (up to 100 characters).');result[k]=raw[k].trim();}if(kind==='flowability'){if(typeof raw.productType!=='string'||!raw.productType.trim()||raw.productType.length>100)throw Error('Enter product type (up to 100 characters).');result.productType=raw.productType.trim();
 const mc=raw.mcPercent;
 if(!['number','string'].includes(typeof mc)||!String(mc).trim()||!Number.isFinite(Number(mc))||Number(mc)<0||Number(mc)>100)throw Error('Enter M/C % between 0 and 100.');
 result.mcPercent=Number(mc);
 for(const key of ['flowabilityUsl','flowabilityLsl','flowability','basicityUsl','basicityLsl','basicity']){if(isLimitField(key)&&raw[key]==null){result[key]=null;continue;}if(raw[key]==null||String(raw[key]).trim()===''||!Number.isFinite(Number(raw[key]))||Number(raw[key])<0)throw Error('Enter a non-negative '+key+'.');result[key]=Number(raw[key]);}for(const key of ['flowability','basicity'])if(result[key+'Usl']!=null&&result[key+'Lsl']!=null&&result[key+'Usl']<result[key+'Lsl'])throw Error(key+' USL must be greater than or equal to LSL.');Object.assign(result,flowabilityAssessment(result));return result;}if(kind==='chemical'||kind==='sleeve'||kind==='mechanical'){for(const [key,label]of registerFields(kind,materialType)){if(derivedField(key)||autoField(key,kind,materialType,register))continue;const value=raw[key];
if(monoMechanical(kind,materialType)&&(key==='waterKg'||key.startsWith('mor')||/^plc(Original|Final)/.test(key))&&!(Number(value)>0))throw Error('Enter a positive value for '+label+'.');
if(isLimitField(key)&&value==null){result[key]=null;continue;}if(value==null||String(value).trim()===''||!Number.isFinite(Number(value))||(kind!=='mechanical'&&Number(value)>100)||Number(value)<(key==='totalLoi'||(kind==='mechanical'&&key.startsWith('plc'))?-100:0)||(kind==='mechanical'&&key.startsWith('plc')&&Number(value)>100))throw Error('Enter a valid '+(kind==='mechanical'?'non-negative MOR measurement or limit for ':'percentage for ')+label+'.');result[key]=Number(value);}if(kind==='sleeve'){result.sieveSum123=result.plus5+result.plus3+result.plus2;result.sieveSum075=result.plus0075+result.minus0075;}if(monoMechanical(kind,materialType)){
 Object.assign(result,calculateMonoMOR(result),calculateMonoPLC(result));
 if(result.plcValue==null)throw Error('Enter three positive original and final lengths in cm.');
 if(result.value==null)throw Error('Check the net water weight and all six MOR dimensions.');
}
if(kind==='mechanical'&&result.plcUsl!=null&&result.plcLsl!=null&&result.plcUsl<result.plcLsl)throw Error('PLC USL must be greater than or equal to LSL.');if(kind==='mechanical'){
 const assess=(v,l,u)=>u!=null&&v>u?'Above USL':l!=null&&v<l?'Below LSL':'Within limits';
 result.morStatus=assess(result.value,result.lsl,result.usl);
 result.plcStatus=assess(result.plcValue,result.plcLsl,result.plcUsl);
}if(kind==='mechanical'&&result.usl!=null&&result.lsl!=null&&result.usl<result.lsl)throw Error('MOR USL must be greater than or equal to LSL.');result.status=kind==='mechanical'?(result.morStatus==='Within limits'&&result.plcStatus==='Within limits'?'Within limits':'Out of specification'):'Within limits';return result;}for(const [key,label]of registerFields(kind,materialType,register)){if(kind==='bd'&&materialType==='Monolithic'&&key==='s'&&!String(raw.s??'').trim()){result.s=null;continue;}if(derivedField(key)||autoField(key,kind,materialType,register))continue;const value=raw[key];if(isLimitField(key)&&value==null){result[key]=null;continue;}if(value==null||String(value).trim()===''||!Number.isFinite(Number(value))||Number(value)<0||(['length','breadth','depth'].some(axis=>key.startsWith(axis))&&Number(value)===0))throw Error('Enter a valid '+label+'.');result[key]=Number(value);}if(fluxBD(kind,materialType)){
 result.value=result.bd=fluxDensity(result);
 if(!result.value)throw Error('Enter positive values for sample mass and pycnometer volume.');
}else if(brickBD(kind,materialType,register)){
 Object.assign(result,taperedDensity(result));
 if(!result.value)throw Error('Enter a positive brick weight and four positive dimensions.');
}else if(kind==='bd'&&materialType==='Monolithic'){
 Object.assign(result,monoDensity(result));
 if(!result.value)throw Error('Enter a positive dry mass and three positive readings for each dimension.');
 if(result.s!=null&&(!Number.isFinite(result.wa)||result.s<result.d))throw Error('Saturated weight must be at least the dry mass.');
}else if(kind!=='ccs'){const calculated=calculate(result.d,result.w,result.s);result.bd=calculated.bd;result.ap=calculated.ap;result.wa=calculated.wa;result.value=calculated[kind];}if(kind==='bd'&&result.waUsl!=null&&result.waLsl!=null&&result.waUsl<result.waLsl)throw Error('Water absorption USL must be greater than or equal to LSL.');if(kind==='ap'&&['usl','lsl','value'].some(k=>result[k]>100))throw Error('AP and its limits must be between 0 and 100%.');if(kind!=='ccs'&&result.usl!=null&&result.lsl!=null&&result.usl<result.lsl)throw Error('USL must be greater than or equal to LSL.');if(brickStrength(kind,materialType,register))Object.assign(result,brickCCS(result,bdRecords));else if(kind==='ccs'&&materialType==='Brick')Object.assign(result,brickDimensions(result));else if(kind==='ccs'&&materialType!=='Monolithic')for(const axis of ['length','breadth','depth'])result[axis+'Avg']=result[axis+'1']/3+result[axis+'2']/3+result[axis+'3']/3;if(kind==='ccs'&&!brickStrength(kind,materialType,register))Object.assign(result,ccsGeometry(result,bdRecords));
if(kind==='ccs'&&(materialType==='Monolithic'||brickStrength(kind,materialType,register))){
 Object.assign(result,monoStrength(result,result.bdBreadthCm));
 if(!result.ccsOriginalAvg||!result.ccsFinalAvg||!result.value||!result.ccsKgCm2)throw Error('Enter a positive peak load and three positive readings for each CCS length.');
}
result.status=result.value>result.usl?'Above USL':kind!=='ccs'&&result.value<result.lsl?'Below LSL':'Within limits';if(kind==='bd')Object.assign(result,bdAssessment(result));return result;}
export function bdAssessment(row){const assess=(v,l,u)=>[v,l,u].some(x=>x==null||String(x).trim()===''||!Number.isFinite(Number(x)))?'Not evaluated':Number(v)<Number(l)?'Below LSL':Number(v)>Number(u)?'Above USL':'Within limits';const bdStatus=assess(row.value,row.lsl,row.usl),waStatus=assess(row.wa,row.waLsl,row.waUsl);if(row.brickWeightKg!=null||row.pycnometerVolumeCm3!=null)return {bdStatus,status:bdStatus==='Within limits'||bdStatus==='Not evaluated'?bdStatus:'Out of specification'};return {bdStatus,waStatus,status:[bdStatus,waStatus].some(s=>s==='Below LSL'||s==='Above USL')?'Out of specification':[bdStatus,waStatus].includes('Not evaluated')?'Not evaluated':'Within limits'};}
export function flowabilityAssessment(row){const result={};for(const key of ['flowability','basicity']){const values=[row[key],row[key+'Lsl'],row[key+'Usl']];result[key+'Status']=values.some(v=>v==null||String(v).trim()===''||!Number.isFinite(Number(v)))?'Not evaluated':Number(row[key])<Number(row[key+'Lsl'])?'Below LSL':Number(row[key])>Number(row[key+'Usl'])?'Above USL':'Within limits';}result.status=Object.values(result).some(v=>v==='Below LSL'||v==='Above USL')?'Out of specification':Object.values(result).includes('Not evaluated')?'Not evaluated':'Within limits';return result;}
export function installPropertyRegisters({getState,getUser,commit,render,toast}){let pending=null;const selected={bd:'Monolithic',ap:'Monolithic',ccs:'Monolithic',chemical:'Monolithic',sleeve:'Monolithic',mechanical:'Monolithic'};const esc=v=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c])),allowed=()=>['Operator','Lab In Charge','Administrator'].includes(getUser().role),base=[['date','Test date'],['productionDate','Production Date'],['customer','Customer'],['batch','Batch no.'],['sampleNo','Sample no.']];
const headers=kind=>[...base.slice(0,3),['product','Product'],['quality','Quality'],...(kind==='flowability'?[['productType','Product type']]:[]),...base.slice(3),['specificationId','Specification revision ID'],...(kind==='ccs'&&getUser().activeDepartment==='Brick'?drawingColumns:[]),...registerFields(kind,getUser().activeDepartment),...(['flowability','bd'].includes(kind)?[['status','Status']]:[])];const cells=(kind,data)=>data.map(original=>{const r=kind==='bd'&&!original.specificationSnapshot?{...original,...bdAssessment(original)}:kind==='flowability'&&!original.specificationSnapshot?{...original,...flowabilityAssessment(original)}:kind==='ccs'&&original.materialType!=='Monolithic'?{...original,...ccsGeometry(original,getState().bdRecords||[])}:original;const row=displayMeasurement(kind,r);
 const brick=kind==='ccs'&&getUser().activeDepartment==='Brick';
 function registerCell([key]){
  const axis=brick&&sizes.find(([,avg])=>avg===key)?.[0];
  const check=axis&&r['sizeCheck_'+axis];
  const failed=check==='Undersized'||check==='Oversized';
  const attr=failed?' style="background-color:rgba(220,38,38,.20);color:#991b1b;font-weight:700" title="'+esc(check+' · '+r['size_'+axis]+' mm')+'"':'';
  return '<td'+attr+'>'+esc(row[key]??'')+'</td>';
 }
 return '<tr style="'+(['Within limits','Recorded','Not evaluated'].includes(r.status)?'':'background:rgba(220,38,38,.1)')+'">'+headers(kind).map(registerCell).join('')+'</tr>';}).join('');const head=kind=>'<tr>'+headers(kind).map(([,label])=>'<th>'+esc(label)+'</th>').join('')+'</tr>';
function page(kind,forcedMaterial=null){if(kind==='flowability'&&getUser().activeDepartment!=='Casting Flux')return '<div class="note-banner warning">This register is restricted to Casting Flux.</div>';const materials=laboratoryMaterials(getUser()).filter(m=>m===getUser().activeDepartment);if(!materials.length)return '<div class="note-banner warning">This laboratory is not assigned to your account. Casting Flux users should open the Casting Flux section.</div>';if(!materials.includes(selected[kind]))selected[kind]=materials[0];const c=propertyConfigs[kind],all=getState()[kind+'Records']||[],materialType=selected[kind],data=all.filter(r=>materialType==='Earlier entries'?!r.materialType:r.materialType===materialType);return '<div class="title-row"><div><span class="eyebrow">LABORATORY REGISTER</span><h1>'+c.title+'</h1><p>Results and limits in '+(kind==='ccs'&&(materialType==='Monolithic'||brickStrength(kind,materialType))?'kg/cm² and MPa. Specification limits use MPa':kind==='mechanical'?'MOR: kg/cm²; PLC: %':c.unit)+'.</p></div></div>'+(kind==='sleeve'?'<p class="helper">Enter each sieve fraction as a percentage (0–100). Sum(1–3) = +5.0mm + +3.0mm + +2.0mm. The 0.075mm sum uses the + and − fractions. Calculated sums are not entered in the Excel template; fractions are not forced to total 100% because alternate sieve series may overlap.</p>':'')+'<div class="button-row">'+materials.map(type=>'<button class="'+(type===materialType?'primary':'secondary')+'" data-property-material="'+type+'" data-property-kind="'+kind+'">'+type+'</button>').join('')+'</div>'+(allowed()&&materialType!=='Earlier entries'?'<section class="card"><div class="card-head"><h3>Manual entry</h3></div><form class="card-body" data-property-form="'+kind+'"><input type="hidden" name="materialType" value="'+materialType+'"><div class="form-grid">'+headers(kind).map(([k,label])=>k==='dimensionSpecId'?'<label>Brick standard<select name="dimensionSpecId" required><option value="">Select customer, product and quality first</option></select><strong data-size-summary aria-live="polite"></strong></label>':k==='specificationId'?'<label>Standard specification revision<select name="specificationId" required><option value="">Select Customer, Product and Quality first</option></select></label>':['customer','product','quality','productType'].includes(k)?'<label>'+label+'<select name="'+k+'" required><option value="">Select '+label+'…</option>'+(getState().masters?.[({customer:'customers',product:'products',quality:'qualities',productType:'productTypes'})[k]]||[]).map(v=>'<option value="'+esc(v)+'">'+esc(v)+'</option>').join('')+'</select></label>':'<label>'+label+'<input name="'+k+'" '+((isLimitField(k)||derivedField(k)||autoField(k,kind,getUser().activeDepartment))?'readonly placeholder="Calculated automatically"':k==='date'||k==='productionDate'?'type="date" required':k==='customer'||k==='batch'||k==='sampleNo'||k==='productType'?'required maxlength="100"':'type="number" min="'+(k==='totalLoi'||k==='plcValue'?'-100':'0')+'" '+(kind==='chemical'||k==='mcPercent'?'max="100" ':'')+'step="any" '+(materialType==='Monolithic'&&kind==='bd'&&k==='s'?'':'required'))+'></label>').join('')+'</div>'+(monoMechanical(kind,materialType)?'<p class="helper">Net water weight (kg) = filled bucket weight − empty bucket weight. Enter three breadth and three height readings in cm. MOR (kg/cm²) = (net water weight ÷ 100 × 0.8 × 0.147) ÷ (average breadth × average height²).</p><p class="helper">PLC (%) = (average final length − average original length) ÷ average original length × 100. Enter all six lengths in cm. Negative values indicate shrinkage and positive values indicate expansion.</p>':'')+(brickBD(kind,materialType)?'<p class="helper">Volume (dm³) = length × average of both breadths × depth ÷ 1,000,000. BD (g/cm³) = weight (kg) ÷ volume (dm³). For straight bricks, enter the same breadth twice.</p>':'')+(fluxBD(kind,materialType)?'<p class="helper">BD (g/cm³) = sample mass (g) ÷ pycnometer volume (cm³). Enter the net sample mass. One mL equals one cm³.</p>':materialType==='Monolithic'&&kind==='bd'?'<p class="helper">Enter dry mass in grams and three readings per dimension in mm. Volume (dm³) = average length × average breadth × average depth ÷ 1,000,000. BD (g/cm³) = dry mass ÷ (volume × 1,000). Saturated weight is only used for water absorption.</p>':kind!=='flowability'&&kind!=='ccs'&&kind!=='chemical'&&kind!=='sleeve'&&kind!=='mechanical'?'<p class="helper">Weights are in grams. BD = D / (S − W); AP = (S − D) / (S − W) × 100; water absorption (%) = (S − D) / D × 100. Soaked weight uses the dry-weight field, as previously defined. Assumes water density of 1 g/cm³. The result is calculated from weights and cannot be entered manually.</p>':'')+(kind==='ccs'&&(materialType==='Monolithic'||brickStrength(kind,materialType))?'<p class="helper" data-bd-match role="status">Save BD first. Match the customer, batch, sample number and both dates to load volume, BD and weight. Enter the displayed peak load in kN.</p><p class="helper">CCS (kg/cm²) = peak load × 101.97 ÷ (average original length × BD breadth). Both dimensions use cm. Final length is recorded separately and does not affect CCS.</p>':kind==='ccs'?'<p class="helper">'+(materialType==='Brick'?'Enter three readings each for length, breadth at each end and depth. Older records retain their original measurements.':'Length, breadth and depth averages are calculated from three readings each (mm).')+' Enter the independently measured CCS result in MPa; limits come from the selected standard specification; the dimensions alone cannot calculate strength. Volume (dm³) = '+(materialType==='Brick'?'average length × (average breadth 1 + average breadth 2) ÷ 2 × average depth':'average length × average breadth × average depth')+' ÷ 1,000,000. Weight (kg) = volume × BD (g/cm³). BD requires exactly one match on customer, batch, sample number, test date and production date. Missing/ambiguous BD leaves weight blank.</p>':'')+'<button class="primary">Save '+c.label+' result</button></form></section><section class="card" style="margin-top:18px"><div class="card-head"><h3>Excel upload</h3></div><div class="card-body"><button class="secondary" data-property-template="'+kind+'">Download Excel template</button><form data-property-upload="'+kind+'"><label>Workbook (.xlsx)<input name="workbook" type="file" accept=".xlsx" required></label><p>Upload the worksheet named '+materialType+'. Up to 1,000 rows / 5 MB. Formula cells are refused. '+(kind==='ccs'&&(materialType==='Monolithic'||brickStrength(kind,materialType))?'Volume is taken from the matching BD entry.':kind==='ccs'||(kind==='bd'&&materialType==='Monolithic')?'Dimension averages are calculated from readings; omit average columns from the upload.':'')+'</p><button class="primary">Validate and preview</button></form><div id="property-preview-'+kind+'"></div></div></section>':'')+'<section class="card" style="margin-top:18px"><div class="card-head"><h3>'+c.label+' register</h3><span>'+data.length+' results</span></div><div class="table-wrap"><table><thead>'+head(kind)+'</thead><tbody>'+cells(kind,data)+'</tbody></table></div></section>';}
async function save(kind,data){if(!allowed())return;if(data.some(r=>!canAccessMaterial(getUser(),r.materialType)))throw Error('This laboratory is not assigned to your account.');const keys=new Set((getState()[kind+'Records']||[]).map(r=>(r.materialType||'Earlier entries')+'\n'+r.date+'\n'+r.customer.toLowerCase()+'\n'+r.batch.toLowerCase()+'\n'+String(r.sampleNo||'').toLowerCase()));for(const r of data){const key=r.materialType+'\n'+r.date+'\n'+r.customer.toLowerCase()+'\n'+r.batch.toLowerCase()+'\n'+String(r.sampleNo||'').toLowerCase();if(keys.has(key))throw Error('Duplicate test date / customer / batch / sample: '+r.batch);keys.add(key);}const now=new Date().toISOString();if(await commit('Added '+kind.toUpperCase()+' register results',kind.toUpperCase(),s=>{s[kind+'Records']=[...data.map(r=>({...r,id:crypto.randomUUID(),enteredBy:getUser().id,createdAt:now})),...(s[kind+'Records']||[])];})){pending=null;render();toast('Results saved.');}}
function syncDrawing(form){
 const select=form.elements.dimensionSpecId;if(!select)return;
 const raw=Object.fromEntries(new FormData(form)),list=availableDrawings(raw,getState().brickSpecifications||[]);
 select.innerHTML='<option value="">'+(list.length?'Select a brick drawing':'No matching drawing — check Brick dimensions')+'</option>'+list.map(p=>'<option value="'+esc(p.id)+'">'+esc(p.name+' · '+p.reference+' · '+p.id)+'</option>').join('');
 select.value=raw.dimensionSpecId||'';
 const spec=list.find(p=>p.id===select.value),values=spec?checkDrawing(brickDimensions(raw),spec):{};
 showDrawing(form,values);
}
function showDrawing(form,values){
 for(const [key] of drawingColumns.slice(1)){
  const input=form.elements[key];input.value=values[key]??'';
  input.style.background=/^(Reject|Undersized|Oversized)/.test(input.value)?'rgba(220,38,38,.14)':'';
  input.title=input.value;
 }
 form.querySelector('[data-size-summary]').textContent=values.sizeDecision||'Choose a matching brick standard to compare dimensions.';
}
function syncSpecification(form){const raw=Object.fromEntries(new FormData(form)),profiles=getState().specifications||[],select=form.elements.specificationId,previous=select.value;select.innerHTML=specificationOptions(raw,profiles,esc);const matches=matchingSpecifications(raw,profiles);if(matches.some(p=>p.id===previous))select.value=previous;else if(matches.length===1)select.value=matches[0].id;try{const bound=bindSpecification(form.dataset.propertyForm,{...raw,specificationId:select.value},profiles);for(const element of form.elements)if(isLimitField(element.name))element.value=bound[element.name]??'';select.setCustomValidity('');}catch(error){for(const element of form.elements)if(isLimitField(element.name))element.value='';select.setCustomValidity(error.message);}}
document.addEventListener('change',e=>{const form=e.target.closest('[data-property-form]');if(form&&['customer','product','quality','specificationId'].includes(e.target.name))syncSpecification(form);if(form){syncDrawing(form);syncMono(form);}});
function syncMono(form){
 const kind=form.dataset.propertyForm;
 if(monoMechanical(kind,form.elements.materialType.value)){
 const raw=Object.fromEntries(new FormData(form));
 const result={...calculateMonoMOR(raw),...calculateMonoPLC(raw)};
 for(const [key,v] of Object.entries(result))form.elements[key].value=v==null?'':Number(v.toPrecision(12));
 for(const k of ['waterKg',...[...morAxes,...plcAxes].flatMap(([key])=>[1,2,3].map(i=>key+i))]){
  const el=form.elements[k];el.setCustomValidity(el.value!==''&&Number(el.value)<=0?'Enter a positive measurement.':'');
 }
 return true;
}
if(fluxBD(kind,form.elements.materialType.value)){
 const value=fluxDensity(Object.fromEntries(new FormData(form)));
 form.elements.value.value=value==null?'':Number(value.toPrecision(12));
 for(const k of ['massG','pycnometerVolumeCm3']){
  const el=form.elements[k];
  el.setCustomValidity(el.value!==''&&Number(el.value)<=0?'Enter a positive measurement.':'');
 }
 return true;
}
if(brickBD(kind,form.elements.materialType.value)){
 const result=taperedDensity(Object.fromEntries(new FormData(form)));
 for(const key of ['volumeDm3','value'])form.elements[key].value=result[key]==null?'':Number(result[key].toPrecision(10));
 return true;
}
const tapered=brickStrength(kind,form.elements.materialType.value);if(!tapered&&form.elements.materialType.value!=='Monolithic'||!['bd','ccs'].includes(kind))return false;
 const raw=Object.fromEntries(new FormData(form));
 if(kind==='bd'){
  const values=monoDensity(raw);
  for(const k of ['lengthAvg','breadthAvg','depthAvg','volumeDm3','value','wa'])form.elements[k].value=values[k]??'';
  form.elements.s.setCustomValidity(raw.s&&Number(raw.s)<Number(raw.d)?'Saturated weight must be at least the dry mass.':'');
 }else{
  const note=form.querySelector('[data-bd-match]');
  let geo={};
  try{geo=(tapered?brickCCS:monoCCS)(raw,getState().bdRecords||[]);note.textContent=geo.bdMatchStatus+' · Volume and breadth from BD. Enter peak load in kN.';}
  catch(e){note.textContent=e.message;}
  if(tapered){
   note.textContent+=' Width = (Breadth 01 + Breadth 02) ÷ 20 in cm. Drawing checks use the BD dimensions.';
   const spec=availableDrawings(raw,getState().brickSpecifications||[]).find(p=>p.id===raw.dimensionSpecId);
   showDrawing(form,spec?checkDrawing(geo,spec):{});
  }
  Object.assign(geo,monoStrength(raw,geo.bdBreadthCm));
  for(const k of ['volumeDm3','densityBd','weightKg','bdBreadthCm','ccsOriginalAvg','ccsFinalAvg','loadedAreaCm2','ccsKgCm2','value']){
   form.elements[k].value=geo[k]==null?'':Number(geo[k].toPrecision(12));
  }
  for(const k of ['peakLoadKn',...ccsLengths.flatMap(([key])=>[1,2,3].map(i=>key+i))]){
   const el=form.elements[k];el.setCustomValidity(el.value!==''&&Number(el.value)<=0?'Enter a positive measurement.':'');
  }
 }
 return true;
}
document.addEventListener('input',e=>{const form=e.target.closest('[data-property-form]');if(!form||syncMono(form))return;const kind=form.dataset.propertyForm;if(kind==='sleeve'){for(const [target,keys]of [['sieveSum123',['plus5','plus3','plus2']],['sieveSum075',['plus0075','minus0075']]]){const values=keys.map(k=>form.elements[k].value);form.elements[target].value=values.every(v=>v!==''&&Number.isFinite(Number(v))&&Number(v)>=0&&Number(v)<=100)?values.reduce((sum,v)=>sum+Number(v),0):'';}return;}if(kind==='flowability'||kind==='chemical'||kind==='mechanical')return;if(kind!=='ccs'){form.elements.value.value='';if(kind==='bd')form.elements.wa.value='';try{const values=['d','w','s'].map(k=>form.elements[k].value);if(values.some(v=>v===''))return;const calculated=calculate(...values.map(Number));form.elements.value.value=calculated[kind];if(kind==='bd')form.elements.wa.value=calculated.wa;form.elements.value.setCustomValidity('');}catch(error){form.elements.value.setCustomValidity(error.message);}return;}const brick=form.elements.materialType.value==='Brick';if(!brick)for(const axis of ['length','breadth','depth']){const values=[1,2,3].map(i=>form.elements[axis+i].value);form.elements[axis+'Avg'].value=values.every(v=>v!==''&&Number(v)>0)?values.reduce((sum,v)=>sum+Number(v)/3,0):'';}const raw=Object.fromEntries(new FormData(form));if(brick){syncDrawing(form);const means=brickDimensions(raw);Object.assign(raw,means);for(const [key,value] of Object.entries(means))form.elements[key].value=value??'';}else for(const axis of ['length','breadth','depth'])raw[axis+'Avg']=raw[axis+'Avg']===''?null:Number(raw[axis+'Avg']);try{const geo=ccsGeometry(raw,getState().bdRecords||[]);for(const k of ['volumeDm3','densityBd','weightKg'])form.elements[k].value=geo[k]??'';}catch(error){toast(error.message);}});
document.addEventListener('submit',async e=>{const manual=e.target.dataset.propertyForm,upload=e.target.dataset.propertyUpload;if(!manual&&!upload)return;e.preventDefault();if(!allowed())return;try{if(manual){await save(manual,[validateProperty(manual,Object.fromEntries(new FormData(e.target)),getState().bdRecords||[],getState().specifications||[],getState().brickSpecifications||[])]);return;}pending=null;const file=e.target.elements.workbook.files[0];if(!file||file.size>5*1024*1024||!/\.xlsx$/i.test(file.name))throw Error('Choose an .xlsx file up to 5 MB.');const workbook=new window.ExcelJS.Workbook();await workbook.xlsx.load(await file.arrayBuffer());const sheet=workbook.getWorksheet(selected[upload]);if(!sheet||sheet.rowCount>1001)throw Error('Choose a workbook with the selected Monolithic or Brick worksheet and at most 1,000 data rows.');const fields=headers(upload).filter(([k])=>!isLimitField(k)&&!derivedField(k)&&!autoField(k,upload,getUser().activeDepartment)),h=sheet.getRow(1).values.slice(1).map(v=>String(v||'').trim().toLowerCase()),cols=fields.map(([,label])=>h.indexOf(label.toLowerCase())+1);if(cols.some(v=>!v))throw Error('Missing headers. Use the current template.');const data=[],errors=[];for(let n=2;n<=sheet.rowCount;n++){const row=sheet.getRow(n);if(!row.hasValues)continue;try{const raw={materialType:selected[upload]};for(let i=0;i<fields.length;i++){const [key]=fields[i],cell=row.getCell(cols[i]);let value=cell.value;if(value instanceof Date)value=value.toISOString().slice(0,10);else if(value&&typeof value==='object')throw Error('Paste plain values, not formulas or links.');if(cell.numFmt.includes('%')){if(((upload==='ap'&&['value','lsl','usl'].includes(key))||(upload==='bd'&&['waLsl','waUsl'].includes(key))||upload==='chemical'||upload==='sleeve'||(upload==='mechanical'&&key.startsWith('plc')))&&typeof value==='number')value*=100;else throw Error('Unexpected percentage-formatted cell.');}raw[key]=value;}data.push(validateProperty(upload,raw,getState().bdRecords||[],getState().specifications||[],getState().brickSpecifications||[]));}catch(error){errors.push('Row '+n+': '+error.message);}}if(errors.length)throw Error(errors.slice(0,12).join('\n'));if(!data.length)throw Error('No data rows found.');pending={kind:upload,materialType:selected[upload],data};document.querySelector('#property-preview-'+upload).innerHTML='<p>'+data.length+' valid results. Review and confirm.</p><div class="table-wrap"><table><thead>'+head(upload)+'</thead><tbody>'+cells(upload,data)+'</tbody></table></div><button class="primary" data-property-confirm="'+upload+'">Confirm import</button>';}catch(error){toast(error.message);}});
document.addEventListener('click',async e=>{try{const materialButton=e.target.closest('[data-property-material]');if(materialButton){if(!canAccessMaterial(getUser(),materialButton.dataset.propertyMaterial))throw Error('Laboratory access denied.');selected[materialButton.dataset.propertyKind]=materialButton.dataset.propertyMaterial;pending=null;render();return;}const kind=e.target.closest('[data-property-template]')?.dataset.propertyTemplate,confirm=e.target.closest('[data-property-confirm]')?.dataset.propertyConfirm;if(confirm&&pending?.kind===confirm&&pending.materialType===selected[confirm])await save(confirm,pending.data);if(kind&&allowed()){const workbook=new window.ExcelJS.Workbook();for(const materialType of laboratoryMaterials(getUser()).filter(m=>m===getUser().activeDepartment)){const sheet=workbook.addWorksheet(materialType);sheet.addRow(headers(kind).filter(([k])=>!derivedField(k)&&!autoField(k,kind,getUser().activeDepartment)).map(([,label])=>label));sheet.columns.forEach(c=>c.width=25);}const url=URL.createObjectURL(new Blob([await workbook.xlsx.writeBuffer()],{type:'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'})),a=document.createElement('a');a.href=url;a.download='IFGL-'+kind.toUpperCase()+'-Template.xlsx';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);}}catch(error){toast(error.message);}});return {page};}
