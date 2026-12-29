// Fatigue is spent after the attempt. Preview and resolution use the same curve.
const lockSites={armbar:'elbow',shoulderLock:'shoulder',kneebar:'knee',ankleLock:'ankle'}
const locks=Object.keys(lockSites)
const bloodCost=a=>1+(100-a.blood)/50
const impacts=['plant','elbow','cut','heavy','kick','blunt','smash','thrust','stab','jab','double','stool','bite','shove',...entries,...locks]
function exertion(a,k,p,c){
 const local=k==='double'?Math.max(...arms.map(x=>a.load[x])):a.load[p]||0
 const multiplier=bloodCost(a)
 const strain=Math.max(0,a.fat-12)*.53+Math.max(0,local-15)*.47
 const penalty=Math.round(.53*strain)
 const power=impacts.includes(k)?Math.max(30,100-Math.round(strain*.85)):100
 return {power,penalty,local,multiplier,spend:Math.round(c*(.73+.22*lungs(a))*multiplier),use:Math.round(c*1.62*multiplier)}
}
function conditionLine(a){
 const p=limbs.reduce((x,y)=>a.load[x]>=a.load[y]?x:y)
 if(a.load[p]<20)return ''
 return '<div class="'+(a.load[p]>=65?'red':'')+'">'+cap(full(p))+' fatigue '+Math.round(a.load[p])+'%</div>'
}
function effortText(m){
 if(m.k==='rest')return 'Recover up to 32 body fatigue and 40 from each limb.'
 if(!m.c)return ''
 let details=['Body fatigue +'+m.spend]
 if(m.p)details.push((m.k==='double'?'Both arms':cap(full(m.p)))+' +'+m.use)
 if(m.multiplier>=1.005)details.push('Blood loss ×'+m.multiplier.toFixed(2))
 if(m.functionLoss)details.push('Limb function '+(100-m.functionLoss)+'%')
 if(m.support)details.push(m.support)
 if(impacts.includes(m.k))details.push('Force '+m.power+'%')
 return details.join(' · ')
}
function fatiguePrompt(){
 const rest=moves(you,foe).find(m=>m.k==='rest')
 const worn=limbs.filter(x=>you.load[x]>=50).sort((x,y)=>you.load[y]-you.load[x])
 const note=worn.length?'Your '+full(worn[0])+' is tired. Use another limb or rest.':'You are winded. Rest to recover force and accuracy.'
 $('manage').innerHTML=out(you)||out(foe)||(!worn.length&&you.fat<35)?'':'<div>'+note+'</div><button onclick="recoverNow()">Catch breath'+(expert?' · '+ticks(rest.w+rest.r):'')+'</button>'
}
function recoverNow(){shown=[moves(you,foe).find(m=>m.k==='rest')];choose(0)}
function jointInjury(a,b,m){
 const side=full(m.q).split(' ')[0],joint=lockSites[m.k]
 const site=side+' '+joint,record=b.tissue[site]
 const n=m.power/100*3
 const tear=record.shock+n>=2.15
 const injuryText=injury(b,m.q,n,{...m,site,tear})
 if(tear){
  if(b.act?.p===m.q)b.guard=0
  a.hold=null
  return injuryText+' The hold comes loose.'
 }
 return injuryText+' The joint is still vulnerable to another attempt.'
}
