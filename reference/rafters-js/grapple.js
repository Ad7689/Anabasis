// Ground position belongs to the pair. A grip still occupies the same two arms.
let topFighter=null, pinnedUntil=0, drill=false
const pinned=a=>topFighter&&a!==topFighter&&pinnedUntil>t
const nameOf=a=>a===you?'you':''+opponentName()+''
const owner=a=>a===you?'your':''+opponentName()+'’s'
const entries=['single','tackle','trip','hip','shoulder','sacrifice']
const bDown=a=>(a===you?foe:you).down
const subjectOnTop=a=>(a===you?'You are':''+opponentName()+' is')+' back on top.'
const wrestling=['stand','crawl','drag','duck','brace',...entries,'pin','bridge','roll','rise','disengage','strip','cradle','shrimp']
const grappleKinds=[...wrestling,'reinforce','loosen','armbar','shoulderLock','kneebar','ankleLock','grab','escape','release']
function grappleText(k,a,b,m){
 const person=nameOf(b),their=owner(b),own=a===you?'your':'her'
 return {
 single:'catch '+their+' '+full(m.q)+' and take '+(b===you?'you':'her')+' down',
 tackle:'tackle '+person+' and follow through to the floor',
 trip:'hook '+their+' leg for an outside trip',
 drag:'pull '+person+' off balance by the arm',
 duck:'step around '+their+' guard to take the flank',
 brace:'lower '+own+' weight and brace against a throw',
 hip:'throw '+person+' over '+own+' hip',
 shoulder:'turn under '+their+' arm for a shoulder throw',
 sacrifice:'drop backward and roll '+person+' over the top',
 strip:'pry the weapon from '+their+' '+full(m.q),
 pin:'press '+their+' shoulders against the floor',
 bridge:'bridge up and break the pin',
 roll:'roll '+person+' over and take the top position',
 rise:'scramble to '+own+' feet',
 disengage:'stand up and disengage',
 stand:'get back to '+own+' feet',
 crawl:'crawl toward '+person,
 cradle:'trap '+their+' '+full(m.q)+' against the floor',
 shrimp:'slide '+own+' hips free and make space'
 }[k]
}
function position(){
 if(topFighter)return (topFighter===you?'You on top':''+opponentName()+' on top')+(pinnedUntil>t?(expert?' · Pin for '+ticks(pinnedUntil-t):' · Pinned'):' · On the floor')
 return ranges[d]+(you.down?' · You are down':foe.down?' · '+opponentName()+' is down':'')
}
function posture(a){
 const subject=a===you?'You are':''+opponentName()+' is'
 if(topFighter)return subject+(a===topFighter?' on top.':pinned(a)?' pinned beneath '+nameOf(topFighter)+'.':' underneath.')
 if(a.down)return subject+' on the floor.'
 if(a.flank>t)return subject+' on '+owner(a===you?foe:you)+' flank'+(expert?' for '+ticks(a.flank-t):'')+'.'
 if(a.brace>t)return subject+' braced against a takedown.'
 return ''
}
function grappleMoves(a,b,free,foot,add){
 const arm=free.find(p=>!a.weap[p]),grip=a.hold?.p,ready=grip||arm
 const offer=(k,p,w,r,load,base,value,tip,q='')=>add(k,k,p,q,w,r,load,base,value,tip,'Grapple')
 if(a.down){
  if(!grounded(a))offer('stand',foot,20,10,7,100,112,'Stand without closing the gap.')
  const support=free[0]||foot
  if(support)offer('crawl',support,35,15,12,78,52,d===1?'Pull into a grapple from below.':'Close one step along the floor.')
  return
 }
 if(arm&&!grip&&!pinned(a))for(const q of legs)if(!broken(b,q)){
  if(topFighter)offer('cradle',arm,18,9,10,topFighter===a?78:68,78,'Control the leg for a kneebar or ankle lock.',q)
  else if(!d&&!b.hold)offer('single',arm,30,15,17,62,81,'Land on top with the leg trapped for a lock.',q)
 }
 if(topFighter&&topFighter!==a&&!pinned(a)&&arm&&!grip){
 for(let q of arms)if(!broken(b,q)&&b.hold?.p!==q&&b.hold?.extra!==q)offer('grab',arm,19,9,10,72,79,'Secure the arm from underneath to set up a lock.',q)
 }
 if(grip&&b.weap[a.hold.q])offer('strip',grip,20,13,10,79,86,'Disarm without letting go.',hand(a.hold.q))
 if(topFighter){
 if(topFighter===a){
 if(!pinned(b)&&ready)offer('pin',ready,25,12,14,76,85,'Limit resistance for 106 ticks.')
 if(!a.hold&&arm)for(let q of arms)if(!broken(b,q)&&b.hold?.p!==q&&b.hold?.extra!==q)
 offer('cradle',arm,15,9,9,84,b.weap[q]?89:53,'Control this arm and open a joint lock.',q)
 offer('disengage',foot,b.hold?31:21,13,b.hold?13:6,b.hold?(b.hold.extra?43:66):100,23,b.hold?'Break the opposing grip as you stand. Failure leaves you on top.':'Release your holds and pin. Your opponent stays down.')
 }else{
 if(pinned(a))offer('bridge',foot,19,8,14,83,104,'Break the pin and set up a reversal.')
 else{
 offer('shrimp',foot,18,8,9,83,71,'Break their grip and make a reversal easier.')
 offer('roll',foot,28,15,16,52+(a.hold?13:0)-(b.hold?8:0),95,'Reverse positions. A grip helps.')
 if(!b.hold)offer('rise',foot,31,17,16,69,80,'Escape and stand. Your opponent stays down.')
 }
 }
 return
 }
 if(d>=2)return
 if(!a.hold&&!b.hold&&a.brace<=t+24)offer('brace',foot,9,26,6,100,entries.includes(b.act?.k)?91:14,'Resist takedowns for 75 ticks.')
 if(arm&&!grip&&!b.hold)offer('tackle',ready,d===1?37:25,20,21,d===1?52:61,56,'Land on top. Easier after a stagger.')
 if(d)return
 if(!b.hold||grip){
 offer('trip',foot,26,17,12,52+(grip?14:0),69,'Stay on top. A grip improves your chances.')
 if(ready&&a.flank<=t+34)offer('duck',foot,15,7,7,80,65,'Gain leverage for a throw for 90 ticks.')
 }
 if(grip){
 if(b.open<=t+38)offer('drag',grip,14,7,9,83,73,'Delay an escape and upset balance for 95 ticks.')
 offer('hip',grip,32,23,20,55,85,'Land on top and keep your grip.')
 offer('shoulder',grip,38,29,23,48,93,'A hard landing can knock a weapon loose.')
 offer('sacrifice',grip,24,22,18,b.act&&['tackle','jab','grab','shove'].includes(b.act.k)?77:59,74,'Use forward pressure. A miss puts you underneath.')
 }
}
function chanceFor(a,b,k,base,cost,q){
 if(base===100)return 100
 const ground=topFighter!==null
 const throwMove=entries.includes(k)
 let raw=base-cost*.68+Math.floor(b.fat/11)+13*(b.open>t)+10*(b.blind>t)-20*(a.blind>t)-11*(a.open>t)-24*(b.guard>t)+Math.min(9,2*(b.harm[q]||0))
 raw+=stat(a,7)*.22-stat(b,8)*.1+(locks.includes(k)?-stat(b,9)*.28:0)
 raw+=contest(a,b,k)
 if(throwMove)raw+=19*(a.flank>t)-26*(b.brace>t)-10*!!b.hold+7*legs.filter(p=>broken(b,p)).length
 if(ground){
 if(['bridge','shrimp','roll','rise'].includes(k))raw+=a.space>t?16:0
 else raw+=topFighter===a?(pinned(b)?17:7):(pinned(a)?-18:-8)
 }
 if(k==='escape'&&b.hold?.extra)raw-=18
 if(k==='escape'&&b.hold)raw-=Math.max(0,12-Math.floor(b.load[b.hold.p]/5))
 return Math.round(Math.max(14,Math.min(95,65+(raw-65)*.84)))
}
function unset(a,b){
 for(const f of [a,b]){f.down=false;f.hold=null;f.post=false;f.flank=f.brace=f.space=0}
 topFighter=null;pinnedUntil=0
}
function ground(a,b,k){
 const hold=a.hold
 unset(a,b);d=0;topFighter=a
 if(['hip','trip'].includes(k)&&hold)a.hold=hold
 b.open=t+65;b.guard=0
 // The fall interrupts an unfinished action. The attacker gets a follow-up.
 b.act=null;b.next=t+(k==='shoulder'?83:60)
}
function grappleResult(a,b,m){
 const k=m.k,subject=b===you?'You':''+opponentName()+'',is=b===you?' are':' is'
 switch(k){
 case 'brace':a.brace=t+75;return 'A low stance makes a throw harder.'
 case 'duck':a.flank=t+90;return 'The flank is open for a throw.'
 case 'drag':
 b.open=t+95
 if(b.act?.k==='escape'){b.act.at+=36;b.next+=36}
 return subject+is+' a step behind. There is an opening for a throw.'
 case 'strip':return drop(b,a.hold.q)
 case 'pin':pinnedUntil=t+106;b.guard=0;return 'The pin lasts until the shoulders break free or the hold expires.'
 case 'cradle':if(b.guardArm===m.q)b.guard=0;a.hold={p:m.p,q:m.q};return legs.includes(m.q)?'The heel is caught. The knee and ankle are exposed.':'The floor holds the arm in place.'
 case 'bridge':pinnedUntil=0;b.open=t+57;a.space=t+74;return 'The shoulders come free. A reversal is easier now.'
 case 'shrimp':b.hold=null;a.space=t+80;return 'There is space to roll or stand.'
 case 'roll':ground(a,b,k);return subject+is+' underneath now.'
 case 'disengage':case 'rise':{
 const held=!!b.hold
 unset(a,b);d=1;b.down=true
 return (held?'The grip breaks. ':'')+'A gap opens between the fighters.'
 }
 case 'stand':a.down=false;return 'The distance stays the same.'
 case 'crawl':
 if(d>1){d--;return 'The gap narrows.'}
 unset(a,b);d=0;topFighter=b;return subjectOnTop(b)
 default:{
 const side=(a.hold?.q||m.q)?.[0]==='L'?'left':'right'
 ground(a,b,k)
 if(k==='single')a.hold={p:m.p,q:m.q}
 const site=k==='shoulder'?side+' shoulder':k==='trip'?side+' thigh':side+' ribs'
 const q=k==='shoulder'?side[0].toUpperCase()+' arm':k==='trip'?side[0].toUpperCase()+' leg':'ribs'
 const hurt=injury(b,q,(k==='shoulder'?3:k==='hip'?2:1)*m.power/100,{k:'fall',site})
 const loose=k==='shoulder'&&rand()<.65?drop(b,q):''
 return (a===you?'You land':''+opponentName()+' lands')+' on top. The fall interrupts '+owner(b)+' next move.'+hurt+loose
 }}
}
function suggestions(a,b,pro){
 const all=moves(a,b),selected=[],used=new Set()
 const score=m=>{
 let value=pro?m.score:m.chance*.4+m.score*.45
 if(m.k==='back'&&loss(b)>loss(a)+2)value+=26
 if(m.k==='rest'&&loss(a)>=5)value-=18
 if(legs.includes(m.q)&&legs.some(p=>broken(b,p))&&!broken(b,m.q))value+=24
 if(m.k==='reinforce'&&a.load[a.hold.p]>40)value+=22
 const i=a.recent.indexOf(m.k)
 if(i>=0)value-=[18,10,5][i]||0
 if(m.trained)value+=16
 if(special.includes(m.k))value+=11
 if(advancing(b.act)&&['plant','thrust'].includes(m.k))value+=45
 if(m.k==='beat'&&b.act?.k==='plant')value+=40
 if(m.k==='close'&&d===1)value+=14
 if(['hip','shoulder','sacrifice'].includes(m.k))value+=11
 if(m.k==='strip'&&!b.weap[m.q[0]+' arm'])value-=32
 if(a.hold&&['duck','drag'].includes(m.k))value+=12
 if(m.k==='bite'&&a.recent.includes('bite'))value-=16
 if(m.k==='grab'&&b.weap[m.q])value+=9
 if(entries.includes(m.k)&&a.flank>t)value+=15
 if(m.k==='roll'&&a.space>t)value+=25
 if(m.k==='brace'&&entries.includes(b.act?.k))value+=15
 if(a.fat>48&&m.k==='rest')value+=25
 // Stable within a turn. A different angle or target gets a chance next turn.
 let h=((a.count+1)*17239)>>>0
 for(let c of m.id)h=Math.imul(h^c.charCodeAt(0),16777619)>>>0
 return value+((h^(h>>>16))>>>0)%15
 }
 const ordered=all.map(m=>[m,score(m)]).sort((x,y)=>y[1]-x[1]).map(x=>x[0])
 function take(matches){const m=ordered.find(x=>!used.has(x.k)&&matches(x));if(m){selected.push(m);used.add(m.k)}}
 take(()=>true)
 if(linked(a,b))take(m=>m.k==='wrench'||m.k==='press')
 if(a.build&&b.act?.group==='Strike')take(m=>['parry','evade','shield'].includes(m.k))
 if(d>=2){
  if(readyPoint(a))take(m=>m.k==='thrust')
  if(advancing(b.act))take(m=>m.k==='plant')
  if(readyPoint(b))take(m=>m.k==='beat')
  if(reaching(a)<d||readyPoint(b))for(const k of ['careful','rush'])take(m=>m.k===k)
 }
 if(a.hold&&!selected.some(m=>locks.includes(m.k)))take(m=>locks.includes(m.k))
 if(a.style==='Wrestler'&&!a.hold)take(m=>m.k==='single'||m.k==='cradle'&&legs.includes(m.q))
 if(b.wide>t&&d===2)take(m=>m.k==='rush')
 if(topFighter===a&&!a.hold)take(m=>m.k==='cradle')
 if(!used.has('bridge')&&pinned(a))take(m=>m.k==='bridge')
 if(a.hold&&!topFighter)take(m=>['hip','shoulder','sacrifice'].includes(m.k))
 else if(!selected.some(m=>entries.includes(m.k))&&(d===0||a.count%3!==2||b.open>t))take(m=>entries.includes(m.k))
 if(!selected.some(m=>m.group==='Strike'))take(m=>m.group==='Strike')
 take(m=>['drag','duck','grab','shrimp','roll','pin','cradle','escape','close'].includes(m.k))
 take(m=>m.group==='Footwork'||m.group==='Tavern'||m.k==='take')
 if(a.hold&&!topFighter)take(m=>['hip','shoulder','sacrifice','trip'].includes(m.k))
 for(let m of ordered)if(!used.has(m.k)){selected.push(m);used.add(m.k)}
 return selected.slice(0,pro?6:4)
}
function gripTip(){
 if(you.down)return grounded(you)?'Neither leg can support you. You can fight from the floor.':'Stand up or fight from the floor.'
 if(foe.down)return ''+opponentName()+' is down. Move into a clinch to grapple again.'
 if(grounded(you))return 'You cannot stand. Fight from the floor. Hip escapes and reversals are harder.'
 if(you.hold&&legs.includes(you.hold.q))return 'You control '+opponentName()+'’s '+full(you.hold.q)+'. A kneebar attacks the knee. An ankle lock takes less effort.'
 if(you.hold?.extra)return 'You have two hands on the hold. Free one hand to strike or use the extra leverage for a lock.'
 if(you.hold&&!broken(foe,you.hold.q))return 'You control '+opponentName()+'’s '+full(you.hold.q)+'. '+(topFighter?'Use an armbar':'Use a standing elbow lock')+' or try a shoulder lock. A tired arm may only strain the joint.'
 if(pinned(foe))return ''+opponentName()+' is pinned. You can attack, work a hold or stand up.'
 if(grounded(foe))return ''+opponentName()+' cannot stand. Expect a fight on the floor.'
 if(topFighter===you)return 'You have the top position. Trap an arm or leg to set up a joint lock, or pin '+opponentName()+' to make a strike easier.'
 if(topFighter)return pinned(you)?'Bridge to break the pin. You can still fight with a free hand.':'Slide your hips free before trying a reversal.'
 if(d>=2)return 'Advance to get within reach.'
 if(!arms.some(p=>ok(you,p)&&!you.weap[p])&&!you.hold)return 'A free hand lets you grab an arm. Check your equipment and injuries.'
 if(d===1)return 'Tackle now, or rush into a clinch and grab an arm to set up a throw.'
 if(you.hold)return 'Pull '+opponentName()+' off balance or step to her flank to improve your throws.'
 return 'Catch a leg for a takedown and leg lock, or grab an arm for a lock or throw.'
}
