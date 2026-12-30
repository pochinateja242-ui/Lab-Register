export const brickAxes=[['lengthMm','Length'],['breadthMm','Breadth 1'],['breadth2Mm','Breadth 2'],['depthMm','Depth']];
export function findBrickSpecifications(profiles,product,search=''){
 const norm=s=>String(s||'').trim().toLowerCase().replace(/\s+/g,' ');
 return profiles.filter(p=>p.active!==false&&norm(p.product)===norm(product)&&(!norm(search)||norm([p.name,p.reference,p.customer,p.quality,p.tapered?'tapered':'rectangular'].join(' ')).includes(norm(search))));
}
export function validateBrickSpec(input){
 const p={};for(const k of ['name','reference','customer','product','quality']){if(typeof input[k]!=='string'||!input[k].trim())throw Error('Size name, document reference, customer, product and grade are required.');p[k]=input[k].trim();}
 p.tapered=input.tapered===true;p.limits={};
 for(const [k,label]of brickAxes){if(k==='breadth2Mm'&&!p.tapered)continue;const raw=input.limits?.[k],nominal=Number(raw?.nominal),tolerance=Number(raw?.tolerance);if(raw?.nominal==null||raw.nominal===''||raw?.tolerance==null||raw.tolerance===''||!Number.isFinite(nominal)||!Number.isFinite(tolerance)||nominal<=0||tolerance<0||tolerance>=nominal)throw Error(label+': enter a positive nominal and a nonnegative tolerance smaller than nominal.');p.limits[k]={nominal,tolerance,min:nominal-tolerance,max:nominal+tolerance};}
 if(Object.values(p.limits).some(l=>!Number.isFinite(l.min)||!Number.isFinite(l.max)))throw Error('Dimension tolerances exceed the supported range.');
 return p;
}
export function assessBrickDimensions(values,spec){
 if(!spec)return {status:'No size specification',checks:[]};
 const checks=Object.entries(spec.limits).map(([key,l])=>{const raw=values[key],v=raw===''||raw==null?NaN:Number(raw);return {key,label:brickAxes.find(a=>a[0]===key)?.[1]||key,value:v,min:l.min,max:l.max,status:!Number.isFinite(v)||v<=0?'Not entered':v<l.min?'Under sized':v>l.max?'Over sized':'Within size'};});
 const under=checks.some(c=>c.status==='Under sized'),over=checks.some(c=>c.status==='Over sized');
 return {status:under&&over?'Under / over sized':under?'Under sized':over?'Over sized':checks.some(c=>c.status==='Not entered')?'Incomplete dimensions':'Within size',checks};
}
