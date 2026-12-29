const arms=['R arm','L arm'],legs=['R leg','L leg'],hand=p=>p[0]+' hand',
parts=Object.keys(zones), limbs=[...arms,...legs,'jaw'], zero=list=>Object.fromEntries(list.map(p=>[p,0]))
function fighter(name,w){return {...newBody(),down:false,wide:0,coat:1,recent:[],count:0,flank:0,space:0,brace:0,name,weap:{'R arm':w,'L arm':''},harm:zero(parts),load:zero(limbs),fat:0,hold:null,guard:0,blind:0,open:0,post:false,next:0,act:null}}
let bloodLesson=false,handLesson=false,legLesson=false,armLesson=false,t,d,you,foe,floor,ash,stool,historyLog,seq,rand,lesson,turn,expert=true
const broken=disabled,ok=(a,p)=>!disabled(a,p)&&!noGrip(a,p)
const out=incapacity
function start(guided=true,match=null){
 flank=null;if(!guided&&!match&&ambush)spawnSide()
 bloodLesson=guided==='blood';trial=['rush','inside'].includes(guided)?guided:'';handLesson=guided==='hand';legLesson=guided==='legs';armLesson=guided==='arms';topFighter=null;pinnedUntil=0;drill=guided==='throws';t=seq=turn=0;d=1;floor=[];loose=[];ash=stool=true;lesson=guided
 you=fighter('You',guided?'sabre':selection.weapon);you.style=guided?'':selection.style;foe=fighter('Orra','hatchet');historyLog=[]
 let s=guided?1:((match?null:requestedSeed)??(Math.random()*4294967296>>>0));fightSeed=s
 rand=()=>((s=(Math.imul(1664525,s)+1013904223)>>>0)/4294967296)
 if(bloodLesson){
 you.style='Duelist';lesson=false;foe.next=40
 const wound=injury(foe,'L leg',5.2,{k:'heavy',site:'left thigh',weapon:'sabre'})
 historyLog.push({t,name:'You',move:'Your sabre catches Orra’s left thigh.',text:wound})
 }else if(trial){
 const defend=trial==='rush'
 you=fighter('You',defend?'spear':'dagger');you.style=defend?'Vanguard':'Duelist'
 foe=fighter('Orra',defend?'dagger':'spear');d=defend?3:2;lesson=false
 commit(foe,moves(foe,you).find(m=>m.k===(defend?'rush':'plant')))
 }else if(handLesson){
 you=fighter('You','sabre');you.style='Brawler';d=0;foe.next=58
 const wound=injury(you,'R hand',3.2,{k:'cut',site:'right thumb',weapon:'hatchet'})
 historyLog.push({t,name:'Orra',move:'Orra catches your sword hand with her hatchet.',text:wound})
 }else if(legLesson){
 you=fighter('You','');you.style='Wrestler';d=0;foe.next=45
 }else if(armLesson){
 you=fighter('You','');you.style='Brawler';d=0;topFighter=you;foe.next=67
 }else if(drill){
 d=0;you.hold={p:'L arm',q:'R arm'}
 commit(foe,moves(foe,you).find(m=>m.k==='escape'))
 }else{
 if(match){
  you=fighter('You',match.weapon);you.style=match.style;equip(you,0,match.build)
  foe=fighter(match.enemy.name,match.enemy.weapon);equip(foe,1,match.enemy.build)
  d=Math.max(reaching(you),reaching(foe))
 }else if(!guided){foe.weap['R arm']=kit;equip(you,0);equip(foe,1);d=Math.max(reaching(you),reaching(foe))}
 if(!match&&(guided||requestedSeed!==null)){
 const options=moves(foe,you)
 commit(foe,options.find(m=>m.k==='heavy'&&m.q==='ribs')||options.find(m=>m.k==='thrust'&&m.q==='ribs')||options.find(m=>m.k==='rush')||options[0])
 }
 }
 advance()
}
function moves(a,b,resolving=false){
 const stats=Object.fromEntries([...arms,...legs].map(p=>[p,ability(a,p)]))
 const occupied=p=>linked(a,b)&&a.tie.p===p||shielded(a)&&p==='L arm'||a.hold?.p===p||a.hold?.extra===p||b.hold?.q===p
 let list=[],free=arms.filter(p=>ok(a,p)&&!occupied(p))
 let feet=legs.filter(p=>!broken(a,p)).sort((x,y)=>a.load[x]-a.load[y]),foot=feet[0]||''
 const supports=arms.filter(p=>!broken(a,p)&&b.hold?.q!==p)
 function add(k,title,p,q,w,r,c,base,v,tip,group='Strike'){
 const drive=entries.includes(k)||k==='shove'
 if(grounded(a)&&['rise','disengage','stand'].includes(k))return
 if(a.down&&['kick','shove','stool','brace','plant','rush','careful','back','close','beat',...entries].includes(k))return
 if(b.down&&['shove','brace',...entries].includes(k))return
 if(a.down&&group==='Strike')base-=14
 if(drive&&!supports.length)return
 if(grounded(a)&&['roll','bridge','shrimp','escape'].includes(k)){base-=24;w+=12}
 if(feet.length<2&&(entries.includes(k)||k==='kick'))return
 if(k==='shoulder'&&supports.filter(x=>ok(a,x)).length<2)return
 if(drive&&k!=='shove'&&!supports.some(x=>ok(a,x)))return
 const trained=training(a,k)
 const rank=experience(a,k,p,group);if(rank&&k!=="rest"){w=Math.max(1,Math.round(w*(1-.06*rank)));if(base<100)base=Math.min(99,base+rank*4);tip+=" "+schools[discipline(a,k,p,group)]+" training level "+rank+"."}
 if(trained){
  if(a.style==='Wrestler'){w=Math.round(w*.8);c=Math.round(c*.75)}
  if(a.style==='Duelist')w=Math.round(w*.75)
  if(a.style==='Brawler')w=Math.round(w*.85)
  if(a.style==='Vanguard'){
   if(k==='guard')r+=25
   else r=Math.round(r*.75)
   if(k==='heavy'||k==='smash')c=Math.round(c*.75)
  }
 }
 const effort=exertion(a,k,p,c)
 if(a.build)effort.spend=Math.round(effort.spend*(1+(a.build.armor||0)*.12+(shielded(a)?.06:0)))
 const tempo=gearEffect(a,p,k,effort);if(tempo!==1){w=Math.round(w*tempo);r=Math.round(r*tempo)}
 if(a.build&&k!=='rest'){w=Math.max(1,Math.round(w*(1-stat(a,8)*.004)));effort.spend=Math.round(effort.spend*(1-stat(a,5)*.008));effort.use=Math.round(effort.use*(1-stat(a,6)*.008))}
 const control=capacity(a,k,p,stats[p])
 if(control<100&&c){
  effort.power=Math.round(effort.power*(.25+.75*control/100))
  effort.functionLoss=100-control
 }
 if(a.hold?.extra&&(locks.includes(k)||entries.includes(k))){
  base+=12;effort.power=Math.min(100,effort.power+15);effort.support='Two hands'
 }
 let leverage=1
 if(drive&&supports.filter(x=>ok(a,x)).length<2){leverage*=.62;effort.support='One arm'}
 if(k==='shove'&&feet.length<2){leverage*=.55;effort.support=effort.support?'One arm and one leg':'One leg'}
 if(leverage<1){base-=Math.round((1-leverage)*52);effort.power=Math.round(effort.power*leverage)}
 let cost=(100-control)*.38+(100-(stats[p]?.feel??100))*.16+impairment(a,p,k)+Math.min(14,(a.harm[p]||0)*3)
 if(arms.includes(p))cost+=Math.min(16,a.harm[hand(p)]*4)
 if(legs.includes(p))cost+=Math.min(18,legs.reduce((n,x)=>n+a.harm[x]*2,0))
 if(b.act?.k==='careful'&&group==='Strike')base-=24
 if(b.act?.k==='rush'&&['thrust','plant'].includes(k))base+=8
 physical(a,b,k,effort)
 const edge=Math.round(contest(a,b,k));if(Math.abs(edge)>=5)tip+=(edge>0?" Your build helps with this contest.":" Their build makes this harder.")
 if(group==="Strike"&&d>0&&d===reach[a.weap[p]])cost-=bound(stat(a,0)*.14+(a.gear?.[p]?.reach||0)*36,9)
 let chance=chanceFor(a,b,k,base,cost,q)
 const deduction=base===100?0:Math.min(effort.penalty,Math.max(0,chance-6))
 chance-=deduction
 w=k==='rest'?w:Math.floor(w*(1+cost/60+effort.penalty/95))
 if(!resolving&&["parry","evade"].includes(k)&&t+w>=b.act.at)return
 let score=(v+Math.min(18,4*(b.harm[q]||0))+(q?.includes('hand')&&b.weap[q[0]+' arm']?14:0))*chance/100-(w+r)*.095
 let z=b.act,left=z?.at-t
 if(z&&w<left&&z.base<100){
 if(k=='guard'&&left<=w+r)score+=31
 if(['back','close'].includes(k)&&['cut','heavy','grab','bite'].includes(z.k))score+=36
 if(k=='grab'&&q==z.p)score+=50
 }
 score*=.35+.65*effort.power/100
 list.push({...effort,deduction,trained,precise:a.style==='Duelist',k,title,p,q,w,r,c,base,chance,score,tip,group,id:[k,p,q,title].join('|')})
 }
 grappleMoves(a,b,free,foot,add)
 reactions(a,b,free,feet,add)
 if(a===you&&canTurn()&&(resolving||foe.next>t+5))add("pivot","Turn",foot,"",5,9,5,100,49,"Turn during recovery to fight the other opponent.","Footwork")
 bindActions(a,b,free,add)
 if(shielded(a)&&b.hold?.q!=='L arm'){add('shield','Shield','L arm','',7,42,12,100,b.act?.group==='Strike'?83:22,'Cover head, torso and arms outside a clinch.','Footwork');add('discard','Discard','L arm','',4,2,0,100,1,'Free the left hand for the rest of this fight.','Gear')}
 add('rest','Catch breath','','',32,16,0,100,2+a.fat*.65+Math.max(...Object.values(a.load))*.24,'Ease all fatigue','Footwork')
 if(b.hold)add('escape','Tear free',foot,'',36,14,10,84,81,'Escape grip','Grapple')
 if(a.hold){
 const spare=free.find(x=>!a.weap[x])
 if(spare&&!a.hold.extra)add('reinforce','Reinforce',spare,a.hold.q,12,7,6,94,70,'Use both hands','Grapple')
 if(a.hold.extra)add('loosen','Loosen','',a.hold.q,3,1,0,100,5,'Free one hand','Grapple')
 add('release','Release grip','',a.hold.q,4,2,0,100,5,'Free your hand','Grapple')
 if(legs.includes(a.hold.q)&&!broken(b,a.hold.q)){
 const bonus=topFighter===a?7:0
 add('kneebar','Kneebar',a.hold.p,a.hold.q,26,20,17,68+bonus,96,'Tear the knee ligament and take away the ability to kick or throw.','Grapple')
 add('ankleLock','Ankle lock',a.hold.p,a.hold.q,19,15,12,64+bonus,85,'Quicker and less tiring. A torn ligament leaves the foot unable to bear weight.','Grapple')
 }else if(!broken(b,a.hold.q)){
 const leverage=topFighter===a?7:a.flank>t?6:0
 add('armbar','Armbar',a.hold.p,a.hold.q,23,22,16,70+leverage,91,'Attack the elbow ligament. A weak attempt may only strain it.','Grapple')
 add('shoulderLock','Shoulder lock',a.hold.p,a.hold.q,30,18,12,65+leverage,85,'Attack the shoulder joint. Takes less effort than an armbar.','Grapple')
 }
 }
 travel(a,b,foot,add)
 if(!topFighter&&d<2){
 if(supports.some(x=>ok(a,x)))add('shove',b.post?'Slam into post':'Drive to post',a.hold?.p||free[0],'',31,23,17,72,b.post?75:49,b.post?'Head impact':'Unbalance','Tavern')
 for(let p of feet)for(let q of [...legs,'ribs'])if(!broken(b,q))add('kick',p[0]+' kick at '+q,p,q,37,30,22,68,46,'Stagger')
 }
 if(!d&&!damaged(a,'jaw')&&!damaged(a,'teeth'))for(let q of ['head',...arms.map(hand),...arms]){
 if(broken(b,q))continue
 let caught=[a.hold?.q,b.hold?.p].some(x=>arms.includes(x)&&(q==x||q==hand(x)))
 add('bite','Bite '+q,'jaw',q,19,20,23,caught?87:52,caught?87:37,q.includes('hand')?'Force a drop':'Wound','Grapple')
 }
 if(!d)for(const p of arms)if(!broken(a,p)&&!occupied(p)){
 for(const q of ['head','ribs'])add('elbow','Elbow',p,q,19,15,12,67,ok(a,p)?43:82,'Strike without gripping','Strike')
 }
 for(let p of free){
 let w=a.weap[p],side=p[0]+' '
 add('guard',side+'guard',p,'',8,45,11,100,32,'Reduce hit odds','Footwork')
 if(w){
 add('drop','Drop '+w,p,'',3,1,0,100,1,'Free hand','Gear')
 for(let q of free)if(!a.weap[q])add('swap','Pass '+w+' to '+q,p,q,18,8,3,100,10+(a.load[p]-a.load[q])*.8,'Rest arm','Gear')
 }else{
 if(!pinned(a))for(let item of new Set(floor))add('take',side+'take '+item,p,item,32,18,8,100,Object.values(a.weap).some(Boolean)?15:72,'Pick up','Gear')
 if(!topFighter&&ash&&d<2)add('ash',side+'fling ash',p,'',18,12,7,84,56,'Blind','Tavern')
 if(stool&&d==1)add('stool',side+'throw stool',p,'ribs',42,24,23,79,53,'Push back','Tavern')
 if(!d&&!topFighter&&!a.hold)for(let q of arms)if(!broken(b,q)&&b.hold?.p!=q&&b.hold?.extra!==q)add('grab',side+'grab '+q,p,q,20,12,12,80,b.weap[q]?82:44,'Pin arm','Grapple')
 }
 if(d<=reach[w])for(let q of parts)if(!broken(b,q)){
 let base=q=='ribs'?86:q=='head'?63:q.includes('hand')?59:75
 weaponMoves(a,w,p,q,base,add,free)
 }
 }
 return list
}
function picks(a,b,pro=true){
 return suggestions(a,b,pro)
}
function commit(a,m){
 a.count++;a.recent=[m.k,...a.recent].slice(0,3)
 a.act={...m,weapon:a.weap[m.p],verb:phrase(a,m),at:t+m.w,n:seq++};a.next=t+m.w+m.r
 if(d===3&&['rush','careful'].includes(m.k))a.act.mid=t+Math.ceil(m.w*.45)
 if(m.k==='plant'){a.act.ready=t+m.w;a.act.expires=t+m.w+42}
 syncPoint()
}
function drop(a,p){
 let w=a.weap[p];if(!w)return ''
 loose.push(a.gear?.[p]||null);if(a.gear)delete a.gear[p];floor.push(w);a.weap[p]='';return ' The '+w+' falls to the floor.'
}
function resolve(a,b){
 let m=a.act,{k,p,q}=m;a.act=null
 let valid=moves(a,b,true).find(x=>x.id==m.id)
 if(m.site&&valid)valid=available(b,m)?targeted(valid,m.site):null
 // Never increase force while winding up. Extra strain from holding can reduce it.
 m.power=Math.min(m.power,valid?.power??100)
 a.fat=Math.min(100,a.fat+m.spend)
 if(k==='double')a.load[arms[1]]=Math.min(100,a.load[arms[1]]+m.use)
 if(p)a.load[p]=Math.min(100,a.load[p]+m.use)
 let msg='',success=false,record=x=>historyLog.push({t,name:a.name,move:report(a,m.verb,success),text:x})
 if(k==='plant'&&valid&&t>=m.expires)msg='No one steps onto the point. The spear lowers.'
 else if(!valid&&['thrust','plant'].includes(k))msg=a.wide>t?'The point has been knocked aside.':d<2?'The opponent slips inside the spear point.':'The spear is no longer ready.'
 else if(!valid)msg=(arms.includes(p)&&!ok(a,p))?'The injured '+full(p)+' cannot finish the move.':(entries.includes(k)||k==='kick')&&legs.some(x=>broken(a,x))?'The injured leg gives way before the move can land.':b.hold?.q==p?'The pinned arm cannot move.':!d&&['cut','heavy','smash','blunt','thrust'].includes(k)?'There is no room to swing.':'The opening is gone.'
 else{
 if(countered(a,b,m)){record(b.counter.kind==='parry'?'The weapon glances aside.':'The blow passes through empty air.');return}
 if(k=='ash')ash=false
 if(k=='stool')stool=false
 if(rand()*100>=valid.chance){
 msg=k==='disengage'?'The grip holds. '+(a===you?'You stay':''+opponentName()+' stays')+' on top.':b.guard>t?'The guard turns the blow aside.':'The move misses.'
 if(['parry','evade'].includes(k)){a.open=t+30;msg='The defense fails. The incoming blow still threatens.'}
 if(entries.includes(k)){
 a.open=t+62
 msg=b.brace>t?'The braced stance holds.':'The attempt leaves '+nameOf(a)+' off balance.'
 if(k==='sacrifice'){ground(b,a,k);msg='The roll stalls. '+(a===you?'You end':''+opponentName()+' ends')+' up underneath.'}
 }
 if(['heavy','smash','kick','shove'].includes(k)){a.open=t+65;msg+=' The miss leaves '+(a==you?'you':''+opponentName()+'')+' off balance.'}
 }else {success=true;if(wrestling.includes(k))msg=grappleResult(a,b,m);else switch(k){
 case 'kneebar':case 'ankleLock':case 'armbar':case 'shoulderLock':msg=jointInjury(a,b,m);break
 case 'hook':msg=drop(b,q[0]+' arm');break
 case 'rest':a.fat=Math.max(0,a.fat-32);for(let l of limbs)a.load[l]=Math.max(0,a.load[l]-40);msg='Breathing steadies. Tired muscles begin to recover.';break
 case 'bind':case 'wrench':case 'press':case 'unwind':msg=clash(a,b,m);break
 case "pivot":faceSide(false);msg="You now face "+foe.name+".";break
 case 'parry':case 'evade':a.counter={kind:k,number:b.act.n,limb:p};if(k==='parry'){b.open=b.act.at+37;msg='The attacking weapon turns aside.'}else{a.flank=b.act.at+50;msg='A step to the side opens a path to the flank.'}break
 case 'shield':a.cover=a.next;msg='The shield rises into place.';break
 case 'discard':a.shield=0;msg='The left hand is free.';break
 case 'guard':a.guardArm=p;a.guard=a.next;msg='';break
 case 'reinforce':a.hold.extra=p;msg='Both hands close around the limb. Escape is harder.';break
 case 'loosen':delete a.hold.extra;msg='One hand stays in place.';break
 case 'release':a.hold=null;msg='';break
 case 'escape':b.hold=null;msg='';break
 case 'grab':if(b.guardArm===q)b.guard=0;a.hold={p,q};msg='The hand is close enough to bite.';break
 case 'take':(a.gear??={})[p]=loose.splice(floor.indexOf(q),1)[0];floor.splice(floor.indexOf(q),1);a.weap[p]=q;msg='';break
 case 'drop':msg=drop(a,p);break
 case 'swap':if(a.gear){a.gear[q]=a.gear[p];delete a.gear[p]}a.weap[q]=a.weap[p];a.weap[p]='';msg='';break
 case 'beat':b.wide=t+49;msg='The point flies wide. There is time to get inside.';break
 case 'rush':case 'careful':a.post=false;d--;msg=d===1?'The gap closes to arm’s length.':'One step remains to reach close quarters.';break
 case 'close':a.post=false;if(b.down&&d===1){ground(a,b,'return');msg=subjectOnTop(a);break}d--;msg=d?'':'There is no room to swing a weapon.';break
 case 'back':a.flank=b.flank=0;a.post=b.post=false;d++;msg='A gap opens.';break
 case 'ash':b.blind=t+102;msg='Grey ash fills the air. Eyes sting and water.';break
 case 'shove':a.flank=b.flank=0;msg=b.post?'The back of the head strikes the oak.'+injury(b,'head',3*m.power/100,m):'Boots skid until the post breaks the fall.';b.open=t+Math.round(.9*m.power);b.post=true;a.post=false;b.hold=a.hold=null;d=1;break
 default:
 let n={plant:3.5,elbow:2.4,jab:1,bite:2,cut:3,heavy:5,stool:2,kick:2,blunt:3,smash:5,thrust:3,stab:d===0?3:2,double:2}[k]
 if(a.style==='Brawler'&&(k==='kick'||k==='double'||k==='jab'&&!m.weapon))n++

 if(a.style==='Vanguard'&&['heavy','smash'].includes(k)){b.open=Math.max(b.open,t+Math.round(.78*m.power));msg='The impact knocks '+nameOf(b)+' off balance. '}
 if(k=='stool'){d=2;msg='The stool splinters on impact.'}
 const factor=momentum(b,m),strike=k==='plant'?{...m,k:'thrust'}:m
 if(b.cover>t&&d>0&&shielded(b)&&a.hold?.q!=='L arm'&&!legs.includes(q)){b.shield=Math.max(0,b.shield-Math.ceil(n*5*m.power/100));b.load['L arm']=Math.min(100,b.load['L arm']+12);msg+=b.shield?'The shield catches the blow.':'The shield splits under the blow.';break}
 if(b.build?.armor)strike.landed=impactSite(b,q,strike)
 const hit=contact(b,strike,n*m.power/100*factor)
 if(factor>1)msg+='Forward momentum drives the blow deeper. '
 if(factor<1)msg+='The movement takes some force out of the blow. '
 msg+=hit.note+injury(b,q,hit.force,strike)+interrupt(b,hit.force,m)
 if(k==='bite'){
 if(b.hold?.extra&&(q===b.hold.extra||q===hand(b.hold.extra))){delete b.hold.extra;msg+=' The second hand lets go.'}
 if(b.hold&&(q==b.hold.p||q==hand(b.hold.p))){b.hold=null;msg+=' The grip breaks.'}
 if(q.includes('hand')&&m.power>=60)msg+=drop(b,q[0]+' arm')
 }

 if(['kick','stool'].includes(k))b.open=Math.max(b.open,t+Math.round(.62*m.power))
 }}
 }
 if((grounded(b)&&!b.down||grounded(a)&&!a.down)&&!topFighter){
 const down=grounded(b)&&!b.down?b:a,other=down===b?a:b
 ground(other,down,'collapse')
 msg+=' '+(down===you?'You fall':''+opponentName()+' falls')+' to the floor. The fight continues on the boards.'
 }
 if(topFighter&&grounded(topFighter)&&!grounded(topFighter===a?b:a)){
 const upper=topFighter===a?b:a
 if(['kneebar','ankleLock','cut','heavy','jab','stab','smash','blunt','elbow','double'].includes(k)&&success&&upper===a&&legs.includes(q)&&broken(b,q)){
 topFighter=upper;pinnedUntil=0;msg+=' The loss of support lets '+nameOf(upper)+' roll on top.'
 }
 }
 if(a.tie&&(!linked(a,b)||a.hold||b.hold||success&&['close','rush','careful','back'].includes(k)))releaseBind(a,b)
 if(a.hold&&broken(b,a.hold.q))a.hold=null
 if(b.hold&&broken(a,b.hold.q))b.hold=null
 if(arms.includes(p)&&a.load[p]>=96){msg+=drop(a,p);if(a.hold?.extra===p)delete a.hold.extra;if(a.hold?.p==p){a.hold=null;msg+=' Exhausted fingers let go.'}}
 if(expert&&success&&m.power<=75)msg+=(valid.support?' Limited leverage left only ':' The move lands at ')+m.power+'%'+(valid.support?' force.':'.')
 record(msg)
}
function advance(){
 while(!out(you)){
 if(out(foe)){if(!flank)return;faceSide(true)}
 if(flank&&flank.next<=t){sideAttack();continue}
 crossing()
 syncPoint()
 let f=[you,foe].filter(a=>a.act&&a.act.at<=t).sort((a,b)=>a.act.n-b.act.n)[0]
 if(f){resolve(f,f==you?foe:you);continue}
 if(foe.next<=t){
 commit(foe,automate(foe,you))
 }
 if(you.next<=t)return
 let until=Math.min(...[you,foe].map(a=>Math.min(a.act?.at??a.next,a.act?.mid??Infinity)))
 for(let a of [you,foe])until=Math.min(until,collapseTime(a))
 if(flank)until=Math.min(until,flank.next,collapseTime(flank))
 let dt=until-t;t=until
 sideTick(dt)
 for(let a of [you,foe]){
 tickBody(a,dt)
 a.fat=Math.max(0,a.fat-dt*.018)
 for(let p of limbs){
 if(linked(a,a===you?foe:you)&&a.tie.p===p)a.load[p]=Math.min(100,a.load[p]+Math.min(dt,Math.max(0,a.tie.until-t+dt))*.17*bloodCost(a))
 if(a.act?.k==='plant'&&a.act.p===p){a.load[p]=Math.min(100,a.load[p]+Math.max(0,Math.min(dt,t-a.act.ready))*.13*bloodCost(a))}
 else if(a.hold?.p==p||a.hold?.extra===p){
 a.load[p]=Math.min(100,a.load[p]+dt*.13*bloodCost(a)*(1-stat(a,4)*.008))
 if(a.load[p]>=96){a.hold=null;historyLog.push({t,name:a.name,move:a==you?'You lose your grip.':''+opponentName()+' loses her grip.',text:'The strain is too much.'})}
 }else if(a.act?.p!=p&&!(a.act?.k==='double'&&arms.includes(p)))a.load[p]=Math.max(0,a.load[p]-dt*.18)
 }
 }
 }
}
