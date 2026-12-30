export function calculate(d, w, s) {
  if (![d,w,s].every(Number.isFinite)) throw new Error('Enter all three measurements in grams.');
  if (d <= 0 || w < 0 || s < d || w >= d || s <= w) throw new Error('Use dry weight > 0, suspended weight ≥ 0 and < dry weight, and saturated weight ≥ dry weight.');
  const result={ap:100*((s-d)/(s-w)),bd:d/(s-w),wa:100*((s-d)/d)};
  if(!Object.values(result).every(Number.isFinite))throw new Error('Measurements are outside the supported calculation range.');
  return result;
}
export function canEditTest(record, role, actor) {
  return Boolean(record && ((role==='Operator'&&record.status==='Draft'&&record.testedBy===actor)||(role==='Lab In Charge'&&record.status==='Pending'&&record.testedBy!==actor)));
}
export function dimensions(length, breadth, depth, bd, breadth2=breadth) {
  if (![length,breadth,depth,bd].every(v=>Number.isFinite(v)&&v>0)) throw new Error('Length, breadth, depth and bulk density must be greater than zero.');
  if(!Number.isFinite(breadth2)||breadth2<=0)throw new Error('Breadth 2 must be greater than zero.');
  const volumeDm3=length*((breadth+breadth2)/2)*depth/1000000;
  const weightKg=volumeDm3*bd;
  if(!Number.isFinite(volumeDm3)||!Number.isFinite(weightKg)||volumeDm3<=0||weightKg<=0)throw new Error('Dimensions are outside the supported range.');
  return {lengthMm:length,breadthMm:breadth,depthMm:depth,...(breadth2!==breadth?{breadth2Mm:breadth2}:{}),volumeDm3,weightKg};
}
export function coldCrushingStrength(radiusMm,peakLoadKn) {
  if(!Number.isFinite(radiusMm)||radiusMm<=0||!Number.isFinite(peakLoadKn)||peakLoadKn<0)throw new Error('Sample radius must be greater than zero and peak load must be zero or greater.');
  const loadedAreaMm2=Math.PI*radiusMm**2,ccsMpa=peakLoadKn*1000/loadedAreaMm2;
  if(!Number.isFinite(loadedAreaMm2)||loadedAreaMm2<=0||!Number.isFinite(ccsMpa))throw new Error('CCS inputs are outside the supported range.');
  return {radiusMm,peakLoadKn,loadedAreaMm2,ccsMpa};
}
export function statistics(values) {
  if (!values.length) return {n:0,mean:null,sd:null};
  const mean=values.reduce((a,b)=>a+b,0)/values.length;
  return {n:values.length,mean,sd:values.length>1?Math.sqrt(values.reduce((a,b)=>a+(b-mean)**2,0)/(values.length-1)):null};
}
export function transition(record, action, role, actor, reason='') {
  const next={submit:'Pending',forward:'PendingHead',approve:'Approved',reject:'Rejected'}[action];
  if (!next) throw new Error('Unknown action.');
  if (action==='submit' && !(role==='Operator' && record.status==='Draft' && record.testedBy===actor)) throw new Error('Only the original operator may submit a draft.');
  if (action==='forward' && !(role==='Lab In Charge' && record.status==='Pending' && record.testedBy!==actor)) throw new Error('Only the Lab In Charge can review and forward an operator submission.');
  if (action==='approve' && !(role==='Lab Head' && record.status==='PendingHead' && record.testedBy!==actor && record.reviewedBy!==actor)) throw new Error('Only a different Lab Head can approve a test reviewed by the Lab In Charge.');
  if (action==='reject' && !((role==='Lab In Charge' && record.status==='Pending') || (role==='Lab Head' && record.status==='PendingHead'))) throw new Error('Only the responsible reviewer can reject a test at its current stage.');
  if (action==='reject' && (record.testedBy===actor || record.reviewedBy===actor)) throw new Error('You cannot review your own entry or prior review.');
  if (action==='reject' && !reason.trim()) throw new Error('A rejection reason is required.');
  const at=new Date().toISOString();
  return {...record,status:next,...(action==='forward'?{reviewedBy:actor,reviewedAt:at,reviewNotes:reason}:{}),...(action==='approve'?{approvedBy:actor,approvedAt:at}:{}),...(action==='reject'?{rejectedBy:actor,rejectedAt:at,reason}:{})};
}
export function csvCell(value) {
  let s=String(value??'');
  if (/^[\s]*[=+@-]/.test(s)) s="'"+s;
  return '"'+s.replaceAll('"','""')+'"';
}
