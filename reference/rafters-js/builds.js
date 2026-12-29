// A class changes training. Weapons supply attacks to whoever is holding them.
const styles={
 Duelist:{best:'sabre',tag:'Timing and precision',detail:'Steps start 25% faster. Aiming adds half the usual delay and accuracy penalty. Give yourself room to pick a target.'},
 Wrestler:{best:'dagger',tag:'Throws and control',detail:'Grips, throws and ground maneuvers start 20% faster and cost 25% less effort. Keep a hand free to catch a leg and follow with a kneebar.'},
 Brawler:{best:'',tag:'Fists and dirty tricks',detail:'Punches, kicks, bites and tavern tricks start 15% faster. Punches and kicks hit harder. Keep both hands empty to unlock a double punch.'},
 Vanguard:{best:'mace',tag:'Guard and impact',detail:'Guard lasts 25 ticks longer. Heavy swings cost 25% less effort and stagger on impact. Shoves and heavy swings recover 25% faster.'}
}
const weapons={
 sabre:['Sabre','Balanced cuts and a heavy swing. Use the pommel up close.'],
 dagger:['Dagger','Quick thrusts that still work in a clinch or on the floor. Light wounds at arm’s length.'],
 spear:['Spear','Thrust from beyond normal reach. Step back to keep your distance. Inside sword reach, use the shaft.'],
 hatchet:['Hatchet','Slow, deep cuts. A hooked strike can pull a weapon from a hand.'],
 mace:['Mace','Crushing blows ignore coat padding. Heavy blows take time to recover from.'],
 '':['Bare hands','Two hands available for grabs and a fast double punch. No blade to lose.']
}
let savedChoice,selection={style:'Duelist',weapon:'sabre'},fightSeed,requestedSeed=null,returnable=false
function training(a,k){
 switch(a.style){
 case 'Wrestler':return grappleKinds.includes(k)
 case 'Brawler':return ['jab','double','kick','bite','ash','stool','shove'].includes(k)
 case 'Vanguard':return ['heavy','smash','guard','shove'].includes(k)
 case 'Duelist':return ['close','back'].includes(k)
 default:return false
 }
}
function weaponMoves(a,w,p,q,base,add,free){
 const side=p[0]+' ',offer=(k,time,recovery,effort,accuracy,value,tip)=>add(k,side+w+' '+k+' '+q,p,q,time,recovery,effort,base+accuracy,value,tip)
 if(w==='spear'&&d>=2){if(a.wide<=t)offer('thrust',18,25,15,d===3?-6:0,80,'Keep the point between you.');return}
 if(d>reach[w])return
 if(w==='spear'){offer('jab',18,14,9,-3,48,'Use the shaft.');return}
 if(w==='dagger'){
 offer('stab',d?24:17,15,12,d?-5:5,d?47:66,d?'Light thrust. Stronger in a clinch.':'A close thrust with room to turn the blade.')
 return
 }
 if(w&&d>=1){
 if(w==='mace'){
 offer('blunt',39,30,21,-2,59,'Bypass coat padding.')
 offer('smash',62,46,33,-12,80,'A heavy blow that can fracture bone.')
 }else{
 offer('cut',w==='hatchet'?41:36,w==='hatchet'?31:27,w==='hatchet'?23:20,0,57,'Wound')
 offer('heavy',w==='hatchet'?66:61,42,34,-11,74,'Deep wound')
 if(w==='hatchet'&&q.includes('hand')&&bearsWeapon(a,q))offer('hook',29,21,15,5,83,'Pull the weapon free without closing distance.')
 }
 }else{
 add('jab',side+(w?'pommel':'punch')+' at '+q,p,q,21,17,14,base,41,'Bruise')
 if(!w&&p===arms[0]&&free.length===2&&!a.weap[arms[1]])offer('double',29,22,14,-3,59,'Use both arms for a stronger attack.')
 }
}
function bearsWeapon(a,q){return (a===you?foe:you).weap[q[0]+' arm']}
function weaponPhrase(k,target,own,fist,w){
 switch(k){
 case 'thrust':return 'thrust '+own+' spear at '+target
 case 'stab':return 'stab at '+target+' with '+own+' dagger'
 case 'blunt':return 'strike '+target+' with '+own+' mace'
 case 'smash':return 'bring '+own+' mace down hard on '+target
 case 'hook':return 'hook the weapon in '+target+' with '+own+' hatchet'
 case 'double':return 'throw two punches at '+target
 case 'jab':return w?'strike '+target+' with the '+(w==='spear'?'shaft':w==='sabre'?'pommel':'handle')+' of '+own+' '+w:'punch '+target+' with '+fist
 }
}
const special=['thrust','stab','blunt','smash','hook','double']
function loadout(resume=false){
 savedChoice={...selection};returnable=resume
 $('modal').close();$('bout').hidden=true;$('setup').hidden=false;$('newFight').hidden=true
 $('backBtn').hidden=!resume
 $('randomize').checked=requestedSeed===null
 drawChoices();window.scrollTo(0,0)
}
function drawChoices(){
 drawBodies()
 let {style,weapon}=selection
 const info=styles[style]
 $('classList').innerHTML=Object.entries(styles).map(([s,v],i)=>'<button aria-pressed="'+(s===style)+'" onclick="selectClass('+i+')"><b>'+s+'</b><span>'+v.tag+'</span></button>').join('')
 $('classInfo').textContent=info.detail
 $('weaponList').innerHTML=Object.entries(weapons).map(([w,v],i)=>'<button aria-pressed="'+(w===weapon)+'" onclick="selectWeapon('+i+')"><canvas width="26" height="26" aria-hidden="true"></canvas>'+v[0]+'</button>').join('')
 $('weaponList').querySelectorAll('canvas').forEach((el,i)=>icon(el,Object.keys(weapons)[i]))
 $('weaponInfo').textContent=weapons[weapon][1]+' Reach · '+ranges[reach[weapon]]+'.'
 $('kit').textContent='Try '+(info.best?'the '+info.best:'bare hands')
 $('kit').hidden=weapon===info.best
 $('enter').textContent='Fight as a '+style.toLowerCase()+' '+(weapon?'with a '+weapon:'with bare hands')
}
function selectClass(i){selection.style=Object.keys(styles)[i];drawChoices()}
function selectWeapon(i){selection.weapon=Object.keys(weapons)[i];drawChoices()}
function icon(el,w){
 const c=el.getContext('2d'),rect=(x,y,width,h,color)=>{c.fillStyle=color;c.fillRect(x,y,width,h)}
 if(!w){
 for(let j=0;j<4;j++){rect(4+j*4,6+(j%3===0?2:0),3,8,'#d99a6d');rect(4+j*4,6+(j%3===0?2:0),3,2,'#f8c893')}
 rect(4,14,15,5,'#b26d4e');rect(13,12,9,4,'#f1ac78');rect(7,19,11,4,'#8ecfc3');return
 }
 c.translate(13,13);c.rotate(Math.PI/4)
 rect(-1,-10,3,23,'#a8663b')
 if(w==='hatchet'){rect(-3,-11,11,6,'#a9b9b7');rect(5,-12,3,9,'#e6eee6')}
 if(w==='mace'){rect(-4,-11,9,8,'#899b9c');rect(-2,-13,5,12,'#c1d2cc');rect(-5,-8,11,2,'#e7c081')}
 if(w==='spear'){rect(-2,-11,5,6,'#bed1d2');rect(-1,-14,3,6,'#edf1dc');rect(-2,-5,5,2,'#c78a43')}
 if(w==='sabre'||w==='dagger'){
 let y=w==='sabre'?-13:-7
 if(w==='dagger')c.clearRect(-2,-13,5,7)
 rect(-2,y,5,5-y,'#829a9e');rect(-2,y,2,5-y,'#e4ebdd');rect(-1,y-2,3,2,'#d8e7e3');rect(-5,4,11,2,'#eec06f')
 }
}
function enterDuel(){
 ambush=$('crowd').checked
 kit=$('opponent').value
 requestedSeed=$('randomize').checked?null:42
 reset(false)
}
function resumeFight(cancel=false){
 if(cancel)selection={...savedChoice}
 $('setup').hidden=true;$('bout').hidden=false;$('newFight').hidden=false
}
