import {defects} from './green-rejection.js';
const fmt=n=>n.toLocaleString('en-IN',{maximumFractionDigits:9});
const pct=n=>n==null?'—':Number(n.toFixed(2))+'%';
export function greenStats(entries,scope={},unit='pcs',register='inprocess'){
 const buckets=new Map(),causes=defects.map(([key,label])=>({key,label,n:0}));
 let produced=0,rejected=0;
 for(const r of entries){
  if(r.materialType!=='Brick'||(r.register&&r.register!==register)||(scope.from&&r.date<scope.from)||(scope.to&&r.date>scope.to)||(scope.product&&scope.product!==r.shape)||(scope.quality&&scope.quality!==r.quality))continue;
  const date=r.date.slice(0,({daily:10,monthly:7,yearly:4})[scope.period]||10);
  const factor=unit==='MT'?r.unitKg/1000:1;
  const b=buckets.get(date)||{label:date,n:0,production:0};
  const p=r.produced*factor;b.production+=p;produced+=p;
  for(const c of causes){const v=r[c.key]*factor;c.n+=v;b.n+=v;rejected+=v}
  buckets.set(date,b);
 }
 const trend=[...buckets.values()].sort((a,b)=>a.label.localeCompare(b.label));
 for(const b of trend)b.percent=b.production?100*b.n/b.production:null;
 let running=0;
 causes.sort((a,b)=>b.n-a.n);
 for(const c of causes){running+=c.n;c.percent=rejected?Math.min(100,100*running/rejected):null}
 return {produced,rejected,rate:produced?100*rejected/produced:null,trend,causes};
}
function graph(data,pareto,unit,label){
 const caption=pareto?'Cumulative share':'Rejection rate';
 const n=Math.max(1,data.length),w=Math.max(680,122+n*(pareto?81:100)),dx=(w-122)/n;
 const max=data.reduce((a,d)=>Math.max(a,d.n),0),tick=unit==='pcs'?Math.max(1,Math.ceil(max/4)):max?max/4:0.25;
 const ceiling=pareto?100:Math.max(1,Math.ceil(data.reduce((a,d)=>Math.max(a,d.percent||0),0)/4))*4;
 const x=i=>68+dx*(i+.5),y=v=>260-212*v/ceiling;
 const text=(a,b,t,color='#425676',anchor='middle')=>`<text x="${a}" y="${b}" text-anchor="${anchor}" fill="${color}" font-size="14">${t}</text>`;
 let art='';
 for(let i=0;i<=4;i++){
  const h=260-i*53;
  art+=`<path d="M68 ${h}H${w-54}" stroke="#dce5f1"/>`+text(60,h+5,fmt(tick*i),'#2957a4','end')+text(w-47,h+5,pct(ceiling*i/4),'#a9440c','start');
 }
 const bars=data.map((d,i)=>{
  const h=212*d.n/(4*tick),a=x(i),words=d.label.split(' ');
  return `<g><title>${d.label} · ${fmt(d.n)} ${unit} · ${caption} ${pct(d.percent)}</title><rect x="${a-21}" y="${260-h}" width="42" height="${h}" rx="3" fill="#2957a4"/>${text(a,282,words[0])}${words[1]?text(a,300,words[1]):''}${text(a,324,fmt(d.n),'#2957a4')}${text(a,346,pct(d.percent),'#a9440c')}</g>`;
 }).join('');
 if(pareto)art+=`<path d="M68 ${y(80)}H${w-54}" stroke="#7c899e" stroke-dasharray="6 5" stroke-width="1.5"/>`;
 const line=data.map((d,i)=>d.percent==null?'':(i&&data[i-1].percent!=null?'L':'M')+x(i)+' '+y(d.percent)).join(' ');
 const dots=data.map((d,i)=>d.percent==null?'':`<circle cx="${x(i)}" cy="${y(d.percent)}" r="5" fill="#e95513" stroke="white" stroke-width="2"><title>${d.label} · ${pct(d.percent)}</title></circle>`).join('');
 return `<div style="overflow-x:auto"><svg role="img" aria-label="${pareto?'Pareto analysis':label+' rejection trend'}" style="display:block;width:100%;min-width:${w}px;height:auto;max-width:none" viewBox="0 0 ${w} 360">${text(68,22,'■  Rejected ('+unit+')','#2957a4','start')}${text(w-54,22,'●  '+caption+' (%)','#a9440c','end')}${art}${bars}<path d="${line}" fill="none" stroke="#e95513" stroke-width="3"/>${dots}</svg></div>`;
}
export function greenOverview(state,scope,register='inprocess'){
 const finished=register==='finished',key=finished?'tempered':'green',label=finished?'Tempered':'Green';
 const entries=state[key+'Entries']||[];

 const unit=scope[key+'Unit']||'pcs',s=greenStats(entries,scope,unit,register);
 const cutoff=s.causes.findIndex(c=>c.percent>=80-1e-9);
 const summary=cutoff<0?'No rejected pieces to rank.':s.causes.slice(0,cutoff+1).map(c=>c.label).join(', ')+' account'+(cutoff===0?'s':'')+' for '+pct(s.causes[cutoff].percent)+' of '+key+' rejections.';
 const empty=!s.trend.length;
 const message=empty?(entries.length?'No entries match these filters. Clear the date, product or quality filters.':'No production entries yet. Save a '+label+' Rejection entry to populate the chart.'):summary;
 return `<section class="card" id="${key}-overview" style="margin-top:22px"><div class="card-head" style="flex-wrap:wrap;gap:10px"><h3>${label} Rejection · Pareto analysis</h3><label>Measure <select data-insight-scope="${key}Unit"><option value="pcs">Pieces</option><option value="MT" ${unit==='MT'?'selected':''}>Metric tonnes</option></select></label></div>
 <div class="card-body">
 <div style="display:flex;gap:12px 34px;flex-wrap:wrap;color:#173b76"><strong>Produced · ${fmt(s.produced)} ${unit}</strong><strong>Rejected · ${fmt(s.rejected)} ${unit}</strong><strong>Rejection rate · ${pct(s.rate)}</strong></div>
 <p>${message} ${empty?`<a href="#${key}">Open ${label} Rejection</a>`:''}</p>
 ${graph(s.causes,true,unit,label)}
 <p class="helper">Bars rank the seven rejection categories. The dashed line marks 80%. ${s.rejected?'The orange line shows cumulative share.':'The cumulative line appears after at least one rejection is recorded.'}</p>
 <h3 style="margin-top:24px">${label} rejection trend</h3>${graph(s.trend,false,unit,label)}
 <p class="helper">Brick ${finished?'Finished Goods':'Inprocess'} · Filter by date, product (brick shape) and quality. Production entries cover all customers.</p></div></section>`;
}
