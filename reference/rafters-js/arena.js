// The purse and owned kit live outside the reversible combat timeline.
const careerKey='rafters.arena.1'
const entrants=[
 ['Duelist','Wiry','sabre','Quick footwork and precise cuts.'],
 ['Wrestler','Compact','dagger','Efficient takedowns and locks.'],
 ['Brawler','Powerful','','Hard punches and two free hands.'],
 ['Vanguard','Average','mace','Staggering blows and a lasting guard.']
]
// Name, epithet, weapon, class index, frame, armor, shield, specialist training, purse, scouting note.
const ladder=[
 ['Iva','The Bell Ringer','',0,'Average',0,0,0,22,'She fights barehanded. Watch for a clinch.'],
 ['Tavra','The Hook','hatchet',0,'Compact',0,0,0,28,'Her hatchet can pull a weapon out of your hand.'],
 ['Veska','The Iron Bride','sabre',4,'Average',0,1,0,36,'She carries a shield. Watch her legs when she raises it.'],
 ['Sella','The Toll Collector','dagger',3,'Average',0,0,4,43,'Her knife is quickest when there is no room to swing.'],
 ['Orra','The Gravedigger','dagger',2,'Powerful',1,0,5,52,'She wears mail and knows how to keep you on the floor.'],
 ['Isel','The Last Witness','sabre',1,'Wiry',1,1,1,63,'Her sword hand is quick. A long swing gives her time to parry.'],
 ['Nera','The Reed','spear',1,'Wiry',1,0,2,76,'She guards the long approach with a spear.'],
 ['Sarna','Keeper of the Gate','spear',1,'Powerful',2,1,2,100,'The champion wears plate. Her hands and face are exposed.']
]
const stock=[
 ['weapon','',0,'Bare hands','Two hands for wrestling or punching.'],
 ['weapon','dagger',12,'Dagger','Thrust inside a clinch.'],
 ['weapon','hatchet',22,'Hatchet','Deep cuts and a disarming hook.'],
 ['weapon','sabre',32,'Sabre','Cut from sword reach.'],
 ['weapon','mace',34,'Mace','Blunt impact through padding.'],
 ['weapon','spear',40,'Spear','Long reach and a braced thrust.'],
 ['armor',0,0,'Padded coat','Light protection for the torso.'],
 ['armor',1,49,'Mail shirt','Guards torso and upper arms. Adds 12% effort.'],
 ['armor',2,106,'Plate harness','Also covers the thighs and skull. Adds 24% effort.'],
 ['shield',0,0,'Free hand','Leave your left hand free to grapple.'],
 ['shield',1,30,'Round shield','Raise it to block. Occupies your left hand.']
]
const lessons=[
 ['Stone lifts',3,'Increase striking force and leverage.'],
 ['Rope climbs',4,'Hold grips longer and resist disarms.'],
 ['Road work',5,'Spend less body fatigue.'],
 ['Weighted drills',6,'Spend less limb fatigue.'],
 ['Target practice',7,'Improve accuracy.'],
 ['Reaction drills',8,'Act sooner and evade more often.'],
 ['Joint mobility',9,'Resist joint locks.'],
 ['Pain conditioning',10,'Take less pain from wounds.']
]
let career=null,arenaFight=null,campPage=0,saveWarning=false
function newCareer(i){
 const [style,frame,weapon]=entrants[i]
 return {i,style,frame,weapon,armor:0,shield:0,coins:20+(weapon?0:12),wins:0,losses:0,owned:stock.map(([key,value])=>!value||key==='weapon'&&value===weapon),body:physique[frame].slice(),levels:lessons.map(()=>0),record:[]}
}
function saveCareer(){
 try{localStorage.setItem(careerKey,JSON.stringify(career));saveWarning=false}catch{saveWarning=true}
}
function readCareer(){
 try{
  const x=JSON.parse(localStorage.getItem(careerKey))
  if(x&&entrants[x.i]&&Array.isArray(x.record)&&x.body?.length===11&&x.owned?.length===stock.length&&x.levels?.length===lessons.length&&Number.isSafeInteger(x.wins)&&x.wins>=0&&Object.hasOwn(weapons,x.weapon))career=x
 }catch{saveWarning=true}
}
function rival(c){
 const n=c.wins,defense=Math.max(0,n-7)
 const [name,title,weapon,style,frame,armor,shield,study,prize,note]=ladder[n<8?n:4+(n-8)%4]
 const boost=Math.min(36,[-20,-12,-8,-4,4,8,12,24][n]??24+defense*3)
 const body=physique[frame].map((v,j)=>j<3?v:Math.min(95,Math.max(15,v+boost)))
 return {name,title,weapon,prize:prize+defense*8,note,frame,build:{style,body,armor:defense?2:armor,shield:defense?1:shield,study,past:n>=5?(weapon==="spear"?2:4):0}}
}
function matchFor(c){
 return {enemy:rival(c),style:c.style,weapon:c.weapon,build:{body:c.body.slice(),armor:c.armor,shield:c.shield}}
}
function costOf(c,j){return 10+c.levels[j]*6}
function practice(c,j){
 const cost=costOf(c,j),k=lessons[j][1]
 if(c.coins<cost||c.body[k]>=95)return false
 c.coins-=cost;c.body[k]=Math.min(95,c.body[k]+6);c.levels[j]++;return true
}
function purchase(c,j){
 const [key,value,cost]=stock[j]
 if(!c.owned[j]){
  if(c.coins<cost)return false
  c.coins-=cost;c.owned[j]=true
 }
 c[key]=value;return true
}
function settle(c,enemy,won,cause,duration){
 const pay=won?enemy.prize:6
 c.coins+=pay;c.record.unshift({name:enemy.name,won,pay,cause,duration,weapon:c.weapon})
 if(won)c.wins++;else c.losses++
}
function arenaStart(){
 if(arenaFight||!career)return
 arenaFight=matchFor(career)
 $('camp').hidden=true
 reset(false)
}
function cashOut(){
 if(!arenaFight||!(out(you)||out(foe)))return
 const won=!out(you),enemy=arenaFight.enemy
 settle(career,enemy,won,out(you)||out(foe),t)
 arenaFight=null;undoStack.length=0;saveCareer()
 showCamp(0,(won?'Victory over ':'Defeat against ')+enemy.name+' · Earned '+career.record[0].pay+' silver. You are fully healed.')
}
function finishPanel(end){
 const won=!out(you)
 return '<h2>'+(won?(career.wins===7?'Arena champion':'Victory'):'Defeat')+'</h2><p>'+(won?foe.name+' is':'You are')+' '+end+'. '+(won?'The purse is yours.':'You keep your rank and earn an appearance fee.')+'</p><button onclick="logbook()">Review fight</button><button class="on" onclick="cashOut()">Collect '+(won?arenaFight.enemy.prize:6)+' silver</button>'
}
function enlist(i){
 if(career)return
 career=newCareer(i);saveCareer();showCamp()
}
function spend(j){
 if(arenaFight||!career)return
 if(campPage===1&&purchase(career,j)){saveCareer();showCamp(1,stock[j][3]+' equipped.',false)}
 if(campPage===2&&practice(career,j)){saveCareer();showCamp(2,fields[lessons[j][1]]+' is now '+career.body[lessons[j][1]]+'.',false)}
}
function freshStart(){
 if(arenaFight||!career||!confirm('Retire this fighter? This clears your arena record, training and equipment.'))return
 career=null;saveCareer();showCamp()
}
function freePlay(){
 if(arenaFight)return
 $('camp').hidden=true;loadout(false)
}
function roster(){
 return '<h2>Choose your fighter</h2><p>Win eight bouts to take the crown. Your first weapon and padded coat are yours to keep.</p>'+entrants.map(([style,frame,w,detail],i)=>'<button class="recruit" onclick="enlist('+i+')"><canvas width="26" height="26"></canvas><div><strong>'+style+'</strong> · '+frame+'<small>'+weapons[w][0]+' · '+(w?20:32)+' silver</small><span>'+detail+'</span></div></button>').join('')
}
function contestPanel(c){
 const e=rival(c),rank=c.wins>=8?'Title defense '+(c.wins-7):'Bout '+(c.wins+1)+' of 8'
 return '<div class="steps">'+ladder.map((_,i)=>'<i class="'+(i<c.wins?'won':i===c.wins?'due':'')+'"></i>').join('')+'</div><article><div class="row"><small>'+rank+'</small><b>'+e.prize+' silver</b></div><h2>'+e.name+' <em>'+e.title+'</em></h2><p>'+e.frame+' · '+e.build.body[1]+' kilograms · '+weapons[e.weapon][0]+' · '+suits[e.build.armor]+(e.build.shield?' · Shield':'')+'</p><p>'+e.note+'</p><button class="fight" onclick="arenaStart()">Fight '+e.name+'</button></article><p>Defeat pays 6 silver. You keep your gear and retry the same opponent. Health and equipment recover between bouts.</p>'
}
function shopPanel(c){
 return '<p>Buying an item equips it. Switch owned gear for free.</p>'+stock.map(([key,value,cost,name,desc],j)=>{
 const active=c[key]===value,owned=c.owned[j]
 return '<div class="sale"><div><strong>'+name+'</strong><span>'+desc+'</span></div><button '+(active||!owned&&cost>c.coins?'disabled':'')+' onclick="spend('+j+')">'+(active?'Equipped':owned?'Equip':cost+' silver')+'</button></div>'
 }).join('')
}
function schoolPanel(c){
 return '<p>Pay for a permanent increase. Each lesson raises a rating by up to 6, to a maximum of 95.</p>'+lessons.map(([name,k,desc],j)=>{
 const val=c.body[k],cost=costOf(c,j)
 return '<div class="sale"><div><strong>'+name+'</strong><small>'+fields[k]+' '+val+(val<95?' to '+Math.min(95,val+6):'')+'</small><span>'+desc+'</span></div><button '+(val>=95||cost>c.coins?'disabled':'')+' onclick="spend('+j+')">'+(val>=95?'Mastered':cost+' silver')+'</button></div>'
 }).join('')
}
function recordPanel(c){
 return '<h2>'+c.wins+' wins · '+c.losses+' losses</h2>'+c.record.map(x=>'<article><div class="row"><strong>'+(x.won?'Victory':'Defeat')+' · '+x.name+'</strong><b>+'+x.pay+' silver</b></div><p>'+weapons[x.weapon][0]+' · '+ticks(x.duration)+'</p><span>'+(x.won?x.name+' was ':'You were ')+x.cause+'.</span></article>').join('')+'<button onclick="freshStart()">Retire fighter</button>'
}
function showCamp(page=0,note='',scroll=true){
 if(arenaFight)return
 campPage=page
 $('modal').close();$('setup').hidden=$('bout').hidden=$('newFight').hidden=true
 $('camp').hidden=false
 const c=career
 $('camp').innerHTML='<canvas id="vista" width="240" height="52" aria-label="The Cinder Ring at dusk"></canvas><div class="row"><h2>The Cinder Ring</h2>'+(c?'<b>'+c.coins+' silver</b>':'')+'</div>'+
 (!c?roster():'<div class="kit">'+(c.wins>=8?'Champion · ':'')+c.style+' · '+c.frame+' · '+c.wins+(c.wins===1?' win<br>':' wins<br>')+weapons[c.weapon][0]+' · '+suits[c.armor]+(c.shield?' · Shield':'')+'</div><div class="pages">'+['Arena','Shop','Train','Record'].map((v,i)=>'<button class="'+(page===i?'on':'')+'" onclick="showCamp('+i+')">'+v+'</button>').join('')+'</div><div role="status">'+note+'</div>'+[contestPanel,shopPanel,schoolPanel,recordPanel][page](c))+
 '<div class="campfoot"><button onclick="freePlay()">Practice and sandbox</button><small>'+(saveWarning?'Storage unavailable. This session only.':'Saved on this device between bouts.')+'</small></div>'
 panorama()
 $('camp').querySelectorAll('.recruit canvas').forEach((el,i)=>icon(el,entrants[i][2]))
 if(scroll)window.scrollTo(0,0)
}
// A narrow pixel panorama above the camp and the spectator tiers on each side of the ring.
function panorama(){
 const c=$('vista').getContext('2d')
 const rect=(x,y,w,h,color)=>{c.fillStyle=color;c.fillRect(x,y,w,h)}
 let seed=732
 const r=n=>Math.floor((seed=seed*16807%2147483647)*n/2147483647)
 ;['#493449','#7d4450','#be5e48','#e38954','#ffbf71'].forEach((v,i)=>rect(0,i*7,240,8,v))
 for(let i=0;i<40;i++)rect(r(240),r(28),r(34),1,'#ffb27545')
 for(let y=-12;y<=12;y++){const w=Math.round(Math.sqrt(144-y*y));rect(120-w,17+y,2*w+1,1,'#ffe49e')}
 for(let x=0;x<240;x+=3){
  let y=21+Math.round(Math.sin(x/13)*3+Math.cos(x/7)*3)+r(4)
  rect(x,y,4,30,'#834449')
 }
 for(let x=3;x<240;x+=7){
  let y=14+r(15)
  if(x>94&&x<146)continue
  rect(x,y,7,24,'#432c39');rect(x+2,y-4,3,5,'#432c39');rect(x+3,y-8,1,5,'#432c39')
  rect(x+1,y+3,1,2,'#e48752')
 }
 for(let x=0;x<240;x++){
  const y=33-Math.floor(Math.pow((x-120)/31,2))
  rect(x,y,1,23,'#201d28');rect(x,y,1,1,'#eb9961')
  if(x%6===0){rect(x,y-2-r(3),3,5,'#2b2028');rect(x,y-2,1,1,'#e38854')}
  rect(x,y+5,1,2,'#78443b');rect(x,y+7,1,1,'#cb7446')
 }
 for(const x of [21,55,91,149,185,219]){
  const y=12-Math.floor(Math.abs(120-x)/11)
  rect(x,y,1,35,'#211c28');rect(x-1,y,3,2,'#ffd67c')
  for(let j=0;j<8;j++)rect(x-3+j,y+4,1,14-Math.abs(4-j),x<120?'#963039':'#1a595d')
  rect(x,y+6,1,7,'#f7b961');rect(x-2,y+8,5,1,'#f7b961')
 }
 rect(103,27,35,25,'#372530');rect(102,26,37,2,'#e69153')
 for(let j=0;j<7;j++)rect(111+j,30+j,19-j*2,21-j,'#14141c')
 rect(111,36,19,16,'#14141c')
 for(let x of [107,133]){
  rect(x-1,31,3,17,'#845044');rect(x-2,35,5,4,'#d14525');rect(x,32,1,6,'#ffcb58');rect(x-1,36,3,3,'#fff2a1')
 }
 for(let x=0;x<240;x++){let y=45+Math.floor(Math.abs(x-120)/15);rect(x,y,1,9,'#a75738');if(r(3))rect(x,y+r(5),2,1,'#dd914b')}
}
function sand(box,disk,random){
 box(0,0,200,108,'#915437')
 for(let j=0;j<1150;j++)box(random(200),random(108),1+random(4),1,['#a86440','#724432','#c27b49'][random(3)])
 for(let x=-65;x<=65;x++){
  const y=Math.round(49*Math.sqrt(1-x*x/4225))
  for(const s of [-1,1])box(100+x,54+s*y,1,2,'#d9a460')
 }
 for(const side of [-1,1]){
  for(let i=0;i<3;i++){
   const x=100+side*(74+i*11)
   box(x-5,0,11,108,'#2c2027')
   for(let y=random(6);y<108;y+=9){
    disk(x,y,4,'#15161d');disk(x,y,3,['#5c3437','#604536','#36444a'][random(3)])
    box(x-side*2,y-2,3,4,'#b47a55');box(x-side*2,y-1,2,1,'#33202a')
   }
  }
  const rail=100+side*66
  box(rail,0,3,108,'#422425');box(rail,0,1,108,'#d28444')
  for(let y of [15,53,91]){disk(rail,y,5,'#4e312c');disk(rail,y,3,'#f47723');disk(rail,y,2,'#ffea90')}
 }
}
function leaveRing(){
 if(!arenaFight||out(you)||out(foe)||!confirm('Leave this bout? You keep your rank and gear, but earn no silver.'))return
 career.losses++;career.record.unshift({name:foe.name,won:false,pay:0,cause:'withdrawn from the ring',duration:t,weapon:career.weapon})
 arenaFight=null;undoStack.length=0;saveCareer();showCamp(0,'You withdrew. No silver earned.')
}
