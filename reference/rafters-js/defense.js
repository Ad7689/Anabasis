// Defenses attach to one committed attack. Resolving the defense never
// cancels the attacker's effort or the time already committed to recovery.
function reactions(a,b,free,feet,add){
 const z=b.act
 if(!a.build||!z||z.group!=='Strike'||!d||topFighter||a.hold||b.hold||z.k==='plant'||z.at<=t||a.counter?.number===z.n)return
 if(z.weapon)for(const p of free)if(a.weap[p])add('parry','Parry',p,z.p,7,14,10,77,105,'Turn the weapon aside and expose the attacker.','Footwork')
 if(feet.length===2&&!a.down&&!grounded(a))add('evade','Evade',feet[0],z.p,11,18,15,72,96,'Slip the attack and take the flank.','Footwork')
}
function countered(a,b,m){
 const c=b.counter
 if(!c||c.number!==m.n)return false
 if(c.kind==='parry')return ok(b,c.limb)&&!!b.weap[c.limb]
 return !grounded(b)&&!b.down
}
function linked(a,b){
 return d>0&&!topFighter&&a.tie&&b.tie&&a.tie.until>t&&ok(a,a.tie.p)&&ok(b,b.tie.p)&&a.weap[a.tie.p]&&b.weap[b.tie.p]
}
function releaseBind(a,b){a.tie=b.tie=null}
function bindActions(a,b,free,add){
 if(!a.build||topFighter||!d||d>2||a.hold||b.hold)return
 if(linked(a,b)){
  const p=a.tie.p,q=b.tie.p
  add('unwind','Withdraw',p,q,5,6,3,100,43,'Release both weapons.','Gear')
  add('wrench','Disarm',p,q,22,24,19,58,96,'Contest grip and twist the weapon free.','Gear')
  add('press','Press',p,q,15,14,12,76,89,'Push past the weapon and close a step.','Gear')
  return
 }
 for(const p of free)if(a.weap[p]&&reach[a.weap[p]]>=d)for(const q of arms)if(ok(b,q)&&b.weap[q]&&reach[b.weap[q]]>=d){
  const advantage=a.counter?.kind==='parry'&&b.open>t
  add('bind','Bind',p,q,advantage?6:15,9,11,advantage?86:61,advantage?113:56,'Trap both weapons for up to 70 ticks.','Gear')
 }
}
function clash(a,b,m){
 if(m.k==='bind'){
  a.tie={p:m.p,until:t+70};b.tie={p:m.q,until:t+70}
  return 'The weapons lock together. Press forward, wrench the other weapon free or withdraw.'
 }
 releaseBind(a,b)
 if(m.k==='wrench')return 'The grip breaks.'+drop(b,m.q)
 if(m.k==='press'){d--;b.open=t+45;return 'The weapons slide apart. The gap closes by one step.'}
 return 'The weapons separate.'
}
