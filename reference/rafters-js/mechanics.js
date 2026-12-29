// Relative units tuned for tavern duels. Motion and contact shape both matter.
const profiles={
 sabre:{mass:1,contact:1,depth:5.2},hatchet:{mass:1.34,contact:1.12,depth:5.8},
 mace:{mass:1.42,contact:1.65,depth:7},dagger:{mass:.68,contact:.36,depth:4.5},
 spear:{mass:1.2,contact:.53,depth:5},fist:{mass:1,contact:1,depth:6}
}
function contact(a,m,n){
 const blade=['cut','heavy','thrust','stab'].includes(m.k)
 const weapon=profiles[m.weapon]||profiles.fist
 const w=m.k==='jab'?profiles.fist:weapon
 const speed=m.k==='heavy'?.94:m.k==='stab'&&d===0?1.13:1
 const scale=blade?w.mass/Math.sqrt(w.contact):w.mass/Math.pow(w.contact,.25)
 let force=Math.min(w.depth,n*speed*scale),note=''
 if(m.q==='ribs'&&a.coat>0&&force>0){
  const stop=Math.min(force*.85,a.coat*(blade?1.35:.55))
  force-=stop
  a.coat=Math.max(0,a.coat-(blade?.32:.08))
  note=a.coat===0?'The last stitching gives way. The coat hangs open. ':'The padding absorbs part of the blow. '
 }
 const shell=absorb(a,m,force);return {force:shell.n,note:note+shell.note}
}
// A cut spends energy crossing layers. A blow transmits force through intact skin.
function limbWound(r,site,n,sharp,bite,kind,layer,text){
 const track=r.damage??={}
 const joint=/elbow|knee|shoulder|ankle|wrist/.test(site)
 const distal=/forearm|wrist|palm|ankle|foot|calf/.test(site)
 const thrust=['stab','thrust'].includes(kind)
 function hit(key,x){
  track[key]=(track[key]||0)+x
  return track[key]
 }
 let bleed=0,pain=0
 if(sharp||bite){
  let energy=n
  for(const [key,resistance] of [['skin',.48],['fat',.65],['muscle',distal?1.15:1.95]]){
   if(energy<=0)break
   const left=Math.max(.12,resistance-(track[key]||0)*.6)
   const damage=hit(key,Math.min(energy,left))
   energy-=left
   if(key==='fat')layer(key,damage>=.65?'divided':'scored')
   if(key==='muscle'){
    layer(key,damage>=resistance?'divided':'partly torn')
    text.push(damage>=resistance?'The wound gapes through the muscle.':'A strip of muscle pulls loose beneath the skin.')
   }
  }
  if(energy>0){
   const structure=thrust?'motor nerve':distal||joint?'tendon':'motor nerve'
   const amount=hit(structure,energy)
   const cut=amount>=(thrust?1.65:1.95)
   layer(structure,cut?'severed':'partly torn')
   text.push(structure==='tendon'?(cut?'A pale tendon snaps back into the wound.':'The edge frays a tendon.'):(cut?'The nerve parts. The muscles below the cut go slack.':'The wound grazes a nerve. The limb jerks.'))
   if(cut)r.disabled=true
   if(energy>.7){
    hit('sensory nerve',energy);layer('sensory nerve','damaged')
    text.push('The skin around the wound goes numb.')
   }
   if(energy>1.35&&/thigh|upper arm|calf/.test(site)){
    layer('artery','opened');bleed=8;text.push('Blood spurts across the boards with each heartbeat.')
   }
   if(!thrust&&energy>2.1){
    hit('bone',energy);layer('bone','notched');text.push('The edge bites into bone.')
   }
  }
 }else{
  hit('muscle',n*.23)
  const stress=hit('bone',n*(joint?.94:1))
  if(stress>=4.7){
   r.disabled=true;pain=13
   if(joint){layer('ligament','ruptured');text.push('The joint buckles. A ligament tears with a pop.')}
   else{
    layer('bone',stress>5.7?'splintered':'fractured')
    text.push(stress>5.7?'The bone splinters. A shard punches through the muscle.':'The bone cracks beneath the skin.')
    if(stress>5.7){hit('muscle',2);layer('muscle','pierced');bleed=3}
   }
  }else if(stress>=2.5){layer('bone','bruised');text.push('A deep ache spreads along the bone.')}
 }
 return {bleed,pain}
}
const grounded=a=>legs.every(p=>disabled(a,p))
function ability(a,p){
 const arm=arms.includes(p),loc=zones[p]
 let drive=100,grip=100,feel=100
 for(const x of loc.concat(arm?zones[hand(p)]:[])){
  const r=a.tissue[x],v=r.damage||{}
  const handSite=digit(x)||x.endsWith('palm')
  const loss=(v.muscle||0)*13+(v.bone||0)*7+(v['motor nerve']||0)*21+(v.tendon||0)*17
  if(!handSite)drive-=loss+(r.layers.ligament==='strained'?22:0)
  grip-=loss*(handSite||x.endsWith('forearm')?1:.35)+(r.disabled&&handSite?23:0)
  feel-=(v['sensory nerve']||0)*24
 }
 const clamp=x=>Math.max(0,Math.min(100,Math.round(x)))
 return {drive:disabled(a,p)?0:clamp(drive),grip:arm&&ok(a,p)?clamp(grip):0,feel:clamp(feel)}
}
function capacity(a,m,p,info){
 if(!info)return 100
 if(m==='elbow'||m==='shove'||m==='guard')return info.drive
 if(m==='double')return Math.min(info.drive,ability(a,arms[1]).drive)
 if(arms.includes(p))return Math.min(info.drive,info.grip)
 return info.drive
}
function functionsPanel(a){
 return '<h3>What still works</h3>'+[...arms,...legs].map(p=>{
  const f=ability(a,p)
  return '<p><b>'+cap(full(p))+'</b><br>'+(arms.includes(p)?'Grip '+f.grip+'% · Push '+f.drive:'Support '+f.drive)+'% · Feeling '+f.feel+'%</p>'
 }).join('')+'<p>Coat padding left · '+Math.round(a.coat*100)+'%</p>'
}
function opening(a,b,m){
 if(['parry','evade'].includes(m.k))return 'Finish '+ticks(b.act.at-t-m.w)+' before contact.'
 if(m.k==='shield')return 'Cover the upper body outside a clinch.'
 if(m.q==='ribs'&&b.build?.armor&&b.plates.ribs!==0)return suits[b.build.armor]+' protects the torso.'
 if(m.k==='elbow'&&!ok(a,m.p))return 'Your hand cannot grip. The elbow still works.'
 if(m.k==='rest'&&loss(a)>=5)return 'Bleeding continues while you rest.'
 if(m.k==='rest'&&a.fat>45)return 'Recover force before committing again.'
 if(m.k==='back'&&loss(b)>loss(a)+2)return 'Make time work against the heavier bleeding.'
 if(legs.includes(m.q)&&legs.some(p=>broken(b,p))&&!broken(b,m.q))return 'This is the last leg that can bear weight.'
 if(m.k==='reinforce')return 'Commit both hands for leverage. You lose your free hand.'
 if(m.k==='brace'&&entries.includes(b.act?.k))return 'Get low before the takedown lands.'
 if(m.k==='grab'&&b.act?.p===m.q&&m.w<b.act.at-t)return 'Catch the attacking arm before the blow lands.'
 if(m.k==='swap'&&a.load[m.p]>40)return 'Give the tired arm time to recover.'
 if(m.q==='ribs'&&['cut','heavy','stab','thrust'].includes(m.k))return b.coat?'Padding still covers the torso.':'The torso is exposed.'
 return ''
}
