export const isLimitField=key=>/usl|lsl/i.test(key);
export const limitMappings={bd:{lsl:['bd','min'],usl:['bd','max'],waLsl:['wa','min'],waUsl:['wa','max']},ap:{lsl:['ap','min'],usl:['ap','max']},ccs:{usl:['ccsMpa','max']},mechanical:{lsl:['mor','min'],usl:['mor','max'],plcLsl:['plc','min'],plcUsl:['plc','max']},flowability:{flowabilityLsl:['flowability','min'],flowabilityUsl:['flowability','max'],basicityLsl:['basicity','min'],basicityUsl:['basicity','max']},water:{flowLslMm:['flowDiameterMm','min'],flowUslMm:['flowDiameterMm','max'],waterLslPercent:['waterPercent','min'],waterUslPercent:['waterPercent','max']}};
export function matchingSpecifications(raw,profiles){return profiles.filter(p=>['customer','product','quality'].every(k=>p[k]===raw[k]));}
export function bindSpecification(kind,raw,profiles){
 const matches=matchingSpecifications(raw,profiles),profile=raw.specificationId?matches.find(p=>p.id===raw.specificationId):matches.length===1?matches[0]:null;
 if(!profile)throw Error(matches.length>1?'Select the standard specification revision.':'No matching standard specification. Select Customer, Product and Quality and configure its limits first.');
 const out={...raw,specificationId:profile.id,specificationSnapshot:structuredClone(profile)};
 for(const [field,[property,side]]of Object.entries(limitMappings[kind]||{})){if(kind==='water'&&field.startsWith('water')&&raw.waterPercent===undefined)continue;out[field]=profile.limits[property]?.[side]??null;}
 return out;
}
export function assessRegisterSpecification(kind,result,bound){
 const profile=bound.specificationSnapshot;if(!profile)return result;
 const values={...result,...(kind==='bd'?{bd:result.value}:kind==='ap'?{ap:result.value}:kind==='ccs'?{ccsMpa:result.value}:kind==='mechanical'?{mor:result.value,plc:result.plcValue}:{})};
 const failures=[],missing=[];let applicable=0;
 for(const [key,range]of Object.entries(profile.limits||{})){if(!Object.hasOwn(values,key)||key==='value'||(range.min==null&&range.max==null))continue;applicable++;const value=values[key];if(typeof value!=='number'||!Number.isFinite(value)){missing.push(key);continue;}if((range.min!=null&&value<range.min)||(range.max!=null&&value>range.max))failures.push(key);}
 if(!applicable)throw Error('The selected standard specification has no limits for this section.');
 return {...result,product:bound.product,quality:bound.quality,specificationId:profile.id,specificationSnapshot:profile,status:failures.length?'Out of specification':missing.length?'Not evaluated':'Within limits',specificationFailures:failures};
}
export function specificationOptions(raw,profiles,escape){const matches=matchingSpecifications(raw,profiles);return '<option value="">Select revision…</option>'+matches.map(p=>'<option value="'+escape(p.id)+'">'+escape(p.revision)+' · '+escape(p.revisionDate||'date not recorded')+'</option>').join('');}
