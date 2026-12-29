// Only the focused pair shares the grapple state and range band.
let flank=null,ambush=false
const opponentName=()=>foe?.name||'Orra'
function spawnSide(){
 flank=fighter('Mara','dagger')
 flank.build={body:physique.Wiry.slice()};flank.gear={'R arm':forge('dagger',{})}
 flank.next=82
}
function canTurn(){
 return flank&&!out(flank)&&!topFighter&&!you.hold&&!foe.hold&&!you.down&&!linked(you,foe)&&!foe.act&&foe.next>t&&!(you.turned>t)
}
function faceSide(forced){
 const leaving=foe
 releaseBind(you,leaving);you.hold=leaving.hold=null;topFighter=null;pinnedUntil=0
 if(forced){
  historyLog.push({t,name:leaving.name,move:leaving.name+' is '+out(leaving)+'.',text:'You turn to face '+flank.name+'.'})
  if(you.act){you.act=null;you.next=t+12}
 }
 foe=flank;foe.next=t+Math.min(22,Math.max(0,foe.next-t));d=1
 if(forced)flank=null
 else{you.turned=t+45;flank=leaving;flank.next=Math.max(t+58,leaving.next)}
}
function sideAttack(){
 const a=flank,p=arms.find(x=>ok(a,x)&&a.weap[x])||arms.find(x=>ok(a,x))
 a.next=t+82
 if(!p||grounded(a)||a.down){a.down=false;return}
 const q=rand()<.6?'ribs':'R arm',weapon=a.weap[p]
 const k=!weapon?'jab':weapon==='dagger'?'stab':weapon==='mace'?'blunt':weapon==='spear'?'jab':'cut'
 const m={p,q,k,weapon},power=exertion(a,k,p,14)
 a.fat=Math.min(100,a.fat+power.spend);a.load[p]=Math.min(100,a.load[p]+power.use)
 let text='The attack misses.'
 if(you.cover>t&&shielded(you)){you.shield=Math.max(0,you.shield-16);text='Your shield catches the blow.'}
 else if(rand()*100<58-power.penalty-(you.guard>t?30:0)-(a.blind>t?20:0)){
  if(you.build?.armor)m.landed=impactSite(you,q,m)
  const hit=contact(you,m,(weapon?2:1)*power.power/100)
  text=hit.note+injury(you,q,hit.force,m)
 }
 historyLog.push({t,name:a.name,move:a.name+' attacks your '+(q==='ribs'?'torso':'right arm')+' from the side.',text})
}
function sideTick(dt){
 if(!flank)return
 tickBody(flank,dt)
 for(const p of limbs)flank.load[p]=Math.max(0,flank.load[p]-dt*.15)
 if(out(flank)){
 historyLog.push({t,name:flank.name,move:flank.name+' is '+out(flank)+'.',text:'Only '+foe.name+' remains.'})
 flank=null
 }
}
