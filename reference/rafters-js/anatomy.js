// Individual targets belong to broad regions used by quick attacks.
const zones={head:['skull','nose','jaw','teeth','right eye','left eye','right ear','left ear','neck'],
 ribs:['breastbone','right ribs','left ribs','abdomen','right flank','left flank','pelvis']}
const digits=['thumb','index finger','middle finger','ring finger','little finger']
for(const s of ['R','L']){
 const side=s=='R'?'right ':'left '
 zones[s+' arm']=['shoulder','upper arm','elbow','forearm','wrist'].map(x=>side+x)
 zones[s+' hand']=['palm',...digits].map(x=>side+x)
 zones[s+' leg']=['thigh','knee','shin','calf','ankle','foot'].map(x=>side+x)
}
const sites=Object.values(zones).flat(),digit=x=>digits.some(z=>x.endsWith(z))
function newBody(){return {wounds:[],tissue:Object.fromEntries(sites.map(x=>[x,{shock:0,layers:{},lost:false,disabled:false}])),blood:100,pain:0,blackout:'',legFall:false}}
const damaged=(a,x)=>a.tissue[x].disabled
function sight(a){return ['right eye','left eye'].filter(x=>damaged(a,x)).length}
function lungs(a){return ['right ribs','left ribs'].filter(x=>a.tissue[x].layers.lung).length}
function loss(a){return a.wounds.reduce((sum,w)=>sum+w.bleed,0)}
function noGrip(a,p){
 const [palm,thumb,...fingers]=zones[hand(p)]
 return damaged(a,palm)||damaged(a,thumb)||fingers.filter(x=>damaged(a,x)).length>=2
}
function disabled(a,p){
 if(arms.includes(p))return zones[p].some(x=>damaged(a,x))
 if(legs.includes(p))return zones[p].some(x=>damaged(a,x))||damaged(a,'pelvis')
 if(p?.includes('hand'))return noGrip(a,p[0]+' arm')
 return false
}
function incapacity(a){
 if(a.blackout)return a.blackout
 if(a.blood<=35)return 'unconscious from blood loss'
 if(a.pain>=100)return 'overcome by pain'
 if(lungs(a)===2)return 'unable to draw another breath'

 return ''
}
function impairment(a,p,k){
 let n=Math.floor(a.pain/12)+sight(a)*12+Math.floor((100-a.blood)/4)
 if(k==='bite')n+=a.tissue.teeth.shock*3
 if(!topFighter&&['close','back','brace','duck','shove'].includes(k)&&legs.some(x=>disabled(a,x)))n+=23
 if(legs.includes(p))n+=legs.filter(x=>disabled(a,x)).length*12
 if(arms.includes(p))n+=zones[hand(p)].filter(x=>damaged(a,x)).length*7
 return Math.min(65,n)
}
function collapseTime(a){return t+Math.max(1,forecast(a))}
function tickBody(a,dt){
 const old=a.blood
 const external=a.wounds.reduce((n,w)=>n+(w.internal?0:w.bleed),0)
 a.blood=Math.max(0,old-loss(a)*dt/100)
 if(Math.abs(a.blood-35)<1e-9)a.blood=35
 markFloor(a,external*dt/100)
 bleedReport(a,old)
}
const exposed=(a,q)=>zones[q].filter(x=>!a.tissue[x].lost)
function impactSite(a,q,m){
 if(m.landed)return m.landed
 if(m.site)return m.site
 if(m.k==='shove')return 'skull'

 if(m.k==='bite'&&q.includes('hand')&&a.weap[q[0]+' arm']){
 const index=full(q).split(' ')[0]+' index finger'
 if(!a.tissue[index].lost)return index
 }
 let common=exposed(a,q).filter(x=>!x.endsWith('ear')&&x!=='neck'&&!x.endsWith('eye'))
 if(q==='ribs'&&rand()<.75)common=common.slice(0,3)
 if(q.includes('hand'))common=common.slice(0,3)
 return common[Math.floor(rand()*common.length)]||exposed(a,q)[0]
}
function targeted(m,x){
 const small=digit(x)||/eye|ear|teeth/.test(x)
 const penalty=small?19:/wrist|ankle|neck|nose/.test(x)?14:8
 const aimCost=Math.ceil(penalty/(m.precise?2:1))
 const chance=Math.max(4,m.chance-aimCost)
 // Aimed attacks have a floor. Show only the fatigue cost above it.
 const deduction=Math.max(4,m.chance+(m.deduction||0)-aimCost)-chance
 return {...m,site:x,w:m.w+Math.ceil((small?13:7)/(m.precise?2:1)),chance,deduction}
}
function available(a,m){
 if(!m.site)return true
 if(a.tissue[m.site].lost)return false
 if(m.k==='bite'&&m.q==='head'&&['neck','skull','teeth'].includes(m.site))return false
 return true
}
function injury(a,q,n,m){
 const site=impactSite(a,q,m),part=a.tissue[site],kind=m.k,sharp=['cut','heavy','thrust','stab'].includes(kind),
 bite=kind==='bite',twist=locks.includes(kind),isDigit=digit(site),own=a===you?'Your ':''+opponentName()+'’s ',
 actor=a===you?'You':''+opponentName()+'',can=a===you?'You can':''+opponentName()+' can',side=site.split(' ')[0],body=own+site
 const oldDisabled=disabled(a,q),oldShock=part.shock
 const numb=part.damage?.['sensory nerve']
 const layer=(key,state)=>{part.layers[key]=state;changes.push(key+' '+state)}
 let changes=[],text=[],effect='',bleed=0,pain=Math.max(1,Math.round(4*n))
 part.shock+=n
 a.harm[q]+=n
 const severe=part.shock>= (isDigit?3:5),deep=sharp&&n>=3
 if(sharp){
 layer('skin','split')
 bleed=n>=4?3:2
 const blade=m.weapon||'sabre'
 if(m.site&&isDigit&&severe)text.push('The edge shears through skin and bone.')
 else if(m.site)text.push(oldShock?'The edge parts the lips of the old wound.':'The skin draws apart under the edge.')
 else if(site.endsWith('ribs'))text.push('The '+blade+' cuts across the '+side+' side of the chest.')
 else text.push('The '+blade+(oldShock?' strikes the injured ':' opens a cut along the ')+site+'.')
 }else if(bite){
 layer('skin','punctured');bleed=1
 text.push(m.site?'Teeth break the skin.':(a===foe?'Your teeth sink into '+opponentName()+'’s ':''+opponentName()+'’s teeth sink into your ')+site+'.')
 }else if(!twist){
 layer('soft tissue','bruised')
 text.push('The impact bruises the '+site+'.')
 }
 if(isDigit){
 if((sharp&&severe)||(bite&&part.shock>=4)){
 part.lost=part.disabled=true;layer('digit','severed');bleed=3;pain+=12
 text.push((m.site?'The '+(site.endsWith('thumb')?'thumb':'finger'):body)+' comes away at the joint.')
 }else if((bite||sharp)&&part.shock>=1.45){
 layer('tendon',severe?'severed':'partly torn');part.disabled=true
 text.push('A tendon tears, leaving the '+(site.endsWith('thumb')?'thumb':'finger')+' curled and useless.')
 }else if(severe){part.disabled=true;layer('bone','fractured');pain+=9;text.push(body+' breaks.')}
 effect=part.disabled?'The grip on that side weakens.':'The finger throbs.'
 }else if(site.endsWith('eye')){
 if(n>=2||severe){layer('eye','damaged');part.disabled=true;text.push('Sight fades in the '+site+'.');effect=sight(a)===2?'Both eyes are blind. Attacks are harder to place.':'Judging distance becomes harder.'}
 else {a.blind=t+55;effect='Tears briefly blur both eyes.'}
 }else if(site.endsWith('ear')||site==='nose'){
 if(site==='nose'&&part.shock>=3){layer('cartilage','broken');bleed+=1;text.push('The bridge of the nose breaks.')}
 if(site.endsWith('ear')&&sharp&&severe){part.lost=part.disabled=true;layer('ear','severed');text.push('The ear falls to the boards.')}
 a.open=t+62;effect=actor+(a===you?' reel':' reels')+' off balance.'
 }else if(site==='jaw'||site==='teeth'){
 if(site==='jaw'&&part.shock>=3){part.disabled=true;layer('jawbone','fractured');pain+=14;text.push('The lower jaw cracks.');effect=can+' no longer bite.'}
 if(site==='teeth'){layer('teeth',severe?'broken':'loosened');part.disabled=severe;text.push(severe?'Broken teeth scatter across the boards in a spray of blood.':'The front teeth shift in their sockets.');effect=severe?can+' no longer bite.':'Biting becomes harder.'}
 }else if(site==='skull'){
 if(severe){layer('skull','fractured');layer('brain','injured');a.blackout='unconscious after a skull fracture';text.push('The skull fractures. '+actor+(a===you?' collapse.':' collapses.'))}
 else{layer('brain','concussed');a.open=t+90;effect='The room spins. '+actor+(a===you?' stumble.':' stumbles.')}
 }else if(site==='neck'){
 if(deep){layer('artery','opened');bleed+=12;text.push('An artery opens. Blood pulses through the wound.')}
 else {a.fat=Math.min(100,a.fat+20);effect='Breathing grows labored.'}
 }else if(q==='ribs'){
 if(site.endsWith('ribs')||site==='breastbone'){
 if(part.shock>=4&&!part.layers.bone){layer('bone','fractured');pain+=12;text.push(site==='breastbone'?'The breastbone cracks.':'A rib snaps.')}
 if(site.endsWith('ribs')&&part.shock>=6&&!part.layers.lung){layer('lung','punctured');bleed+=4;text.push('A splinter of rib punctures the '+side+' lung. Pink froth bubbles between '+(a===you?'your':''+opponentName()+'’s')+' lips.');effect='Even small movements now cost more stamina.'}
 else if(site==='breastbone'&&part.shock>=8){layer('heart','injured');a.blackout='unconscious after a crushing blow to the chest';text.push('The chest gives way.')}
 else{a.fat=Math.min(100,a.fat+10);effect='The blow knocks the breath out of '+(a===you?'you.':''+opponentName()+'.')}
 }else if(site==='pelvis'){
 if(part.shock>=6){layer('pelvis','fractured');part.disabled=true;text.push('The pelvis fractures. Neither leg will bear weight.')}
 else{a.open=t+70;effect='The blow spoils the stance.'}
 }else{
 let organ=site==='abdomen'?'bowel':side==='right'?'liver':'spleen'
 if(part.shock>=4){layer(organ,deep?'lacerated':'bruised');bleed+=5;pain+=10;text.push('The '+organ+' begins to bleed internally.')}
 else{layer('muscle','strained');a.fat=Math.min(100,a.fat+13);effect='The stomach tightens. Breathing costs effort.'}
 }
 }else{
 const joint=/elbow|shoulder|wrist|ankle|knee/.test(site)
 if(twist){
 const jointName=site.split(' ').at(-1)
 if(m.tear){
  layer('ligament','torn');part.disabled=true
  text.push({
   elbow:'The elbow bows backward. A ligament snaps with a sound like a splitting twig.',
   shoulder:'The shoulder comes out of its socket with a wet clunk. A ligament tears.',
   knee:'The knee folds backward with a sharp crack. A ligament tears and the lower leg goes slack.',
   ankle:'The ankle rolls sideways. A ligament tears with a ragged pop. The foot hangs at an angle.'
  }[jointName])
  if(jointName==='shoulder')layer('joint','dislocated')
  pain+=12
 }else{
  layer('ligament','strained')
  text.push('The '+jointName+' ligament stretches but holds.')
 }
 }
 else{
 const extra=limbWound(part,site,n,sharp,bite,kind,layer,text)
 bleed+=extra.bleed;pain+=extra.pain
 }
 if(!part.disabled)effect=legs.includes(q)?'The injured leg slows each step.':q.includes('hand')?'The injured palm weakens the grip.':'Moving that arm takes more effort.'
 }
 if(site==='jaw'&&!effect){a.open=t+55;effect='The impact leaves '+(a===you?'you':''+opponentName()+'')+' off balance.'}
 if(!oldDisabled&&disabled(a,q)){
 if(legs.includes(q)){effect=own+side+' leg can no longer bear weight. '+(legs.every(p=>disabled(a,p))?'Neither leg will hold.':'Kicking or throwing from a standing position is now impossible.');a.open=t+92}
 else if(q.includes('hand'))effect=can+' no longer grip anything in that hand.'
 else effect=own+full(q)+' hangs limp.'
 }
 if(q==='head'||legs.includes(q))a.open=Math.max(a.open,t+54)
 if(bleed&&bleed<5&&!bite&&!isDigit)text.push(bleed>=3?'Blood runs in a dark ribbon down the '+(q==='head'?'face':full(q==='ribs'?'chest':q))+'.':'Beads of blood gather along the cut.')
 if(bleed>=5&&!text.some(x=>/artery|bleed|lung|spurts/.test(x)))text.push('Blood runs freely from the wound.')
 if(numb)pain=Math.ceil(pain*.55)
 pain=Math.round(pain*(1-stat(a,10)*.008));a.pain+=pain
 const arterial=changes.includes('artery opened')
 const internal=changes.some(x=>/^(lung|liver|spleen|bowel) /.test(x))
 if(bleed&&!internal)markFloor(a,bleed*.22)
 a.wounds.push({site,t,changes,bleed,pain,effect,internal,arterial})
 if(effect)text.push(effect)
 for(let p of arms)if(!ok(a,p)){
 text.push(drop(a,p))
 if(a.guardArm===p&&a.guard>t){a.guard=0;text.push('The guard falls away.')}
 if(a.hold?.extra===p){delete a.hold.extra;text.push('The second hand slips free.')}
 if(a.hold?.p===p){a.hold=null;text.push('The grip breaks.')}
 }
 return ' '+text.filter(Boolean).map(x=>x.trim()).join(' ')
}
function targets(){
 return moves(you,foe).filter(m=>['cut','heavy','jab','kick','bite','blunt','smash','stab','thrust','double'].includes(m.k))
}
function aim(){
 const choices=targets()
 if(!choices.length){modal('Aim','<p>No aimed strike is possible from here. Move into reach or free a limb.</p>');return}
 modal('Aim a strike','<p>Choose a region. You can look through the options without spending time.</p><div class="targetgrid">'+parts.map((q,i)=>choices.some(m=>m.q===q)?'<button onclick="region('+i+')">'+cap(full(q==='ribs'?'torso':q))+'<small>'+(zones[q].some(x=>foe.tissue[x].shock)?'Wounded':'Unhurt')+'</small></button>':'').join('')+'</div>')
}
function region(i){
 const q=parts[i],opts=targets().filter(m=>m.q===q)
 modal(cap(full(q==='ribs'?'torso':q)), '<button onclick="aim()">All regions</button><p>Choose an exact target.</p><div class="targetgrid">'+zones[q].map((x,j)=>opts.some(m=>available(foe,{...m,site:x}))?'<button onclick="precision('+i+','+j+')">'+cap(x)+(foe.tissue[x].shock?'<small>Wounded</small>':'')+'</button>':'').join('')+'</div>')
}
let precise=[]
function precision(i,j){
 const q=parts[i],x=zones[q][j]
 precise=targets().filter(m=>m.q===q&&available(foe,{...m,site:x})).map(m=>targeted(m,x))
 modal(cap(x),'<button onclick="region('+i+')">Change target</button><p>Tap a move to commit.</p><div class="aimlist">'+precise.map((m,n)=>'<button onclick="commitAim('+n+')">'+cap(phrase(you,m))+'.<small>'+(expert?m.chance+'% chance':m.chance>=70?'Likely':'Risky')+' · '+ticks(m.w)+' to act · '+ticks(m.r)+' to recover</small><small>'+effortText(m)+'</small></button>').join('')+'</div>')
}
function commitAim(n){$('modal').close();shown=precise;choose(n,true)}
function inspect(a){
 const rows=arms.map(p=>cap(full(hand(p)))+' · '+(ok(a,p)?cap(a.weap[p]||'empty'):'Unable to grip')).join('<br>')
 const fatigue=['Overall',...limbs].map(p=>'<div class="row">'+cap(full(p))+'<b>'+Math.round(p=='Overall'?a.fat:a.load[p])+'%</b></div>').join('')
 const wounds=a.wounds.slice().reverse().map(w=>'<div class="wound"><b class="red">'+cap(w.site)+'</b> · Tick '+w.t+'<br>'+cap(w.changes.join(', '))+'. '+w.effect+(w.bleed?' '+(w.arterial?'Arterial bleeding':w.internal?'Internal bleeding':'Blood loss')+' · '+w.bleed+'% per 100 ticks.':'')+'</div>').join('')
 const anatomy=parts.map(q=>{
 let n=zones[q].filter(x=>a.tissue[x].shock).length
 return '<details><summary>'+cap(full(q==='ribs'?'torso':q))+' · '+(disabled(a,q)?'Disabled':n?n+' wounded':'Unhurt')+'</summary>'+zones[q].map(x=>{
 let r=a.tissue[x]
 return '<p><b class="'+(r.shock?'red':'')+'">'+cap(x)+'</b> · '+(r.lost?'Severed':Object.entries(r.layers).map(([l,v])=>l+' '+v).join(', ')||'Unhurt')+'</p>'
 }).join('')+'</details>'
 }).join('')
 modal(a==you?'Your condition':''+opponentName()+'’s condition','<p>'+rows+'</p><p>'+condition(a)+'</p><div class="row">Blood remaining <b>'+Math.ceil(a.blood)+'%</b></div><div class="row">Blood loss per 100 ticks <b>'+loss(a)+'%</b></div><div class="row">Fatigue cost from blood loss <b>×'+bloodCost(a).toFixed(2)+'</b></div><div class="row">Pain <b>'+Math.min(100,a.pain)+' of 100</b></div><h3>Wounds</h3>'+(wounds||'No injuries yet.') +functionsPanel(a)+'<h3>Anatomy</h3>'+anatomy+'<h3>Fatigue</h3>'+fatigue)
}
