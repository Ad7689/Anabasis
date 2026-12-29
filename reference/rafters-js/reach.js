const ranges=['Clinch','Close quarters','Sword reach','Spear reach']
const reach={spear:3,sabre:2,hatchet:1,mace:1,dagger:1,'':1}
const reaching=a=>Math.max(1,...arms.map(p=>ok(a,p)?reach[a.weap[p]]:0))
const advancing=m=>['rush','careful','close','tackle'].includes(m?.k)
const spearHand=a=>arms.find(p=>a.weap[p]==='spear'&&ok(a,p))
const readyPoint=a=>spearHand(a)&&a.wide<=t&&d>=2
let trial='',kit='hatchet'
function travel(a,b,foot,add){
 if(topFighter||a.hold||b.hold)return
 const step=(k,w,r,c,v)=>add(k,k,foot,'',w,r,c,100,v,'','Footwork')
 if(d>=2){
  step('rush',d===3?36:24,10,17,reaching(a)<d?83:31)
  step('careful',d===3?51:38,9,11,readyPoint(b)?78:40)
 }
 if(d)step('close',d===3?21:d===2?32:23,10,9,d>reaching(a)?61:27)
 if(d<3)step('back',20,14,9,reaching(a)>d&&d?66:21)
 if(readyPoint(a))add('plant','Plant',spearHand(a),'ribs',10,27,15,86,advancing(b.act)?96:25,'','Strike')
 if(readyPoint(b)&&d===2){
 const p=arms.find(x=>ok(a,x))
 if(p)add('beat','Beat',p,'',15,8,10,a.weap[p]?82:62,83,'','Footwork')
 }
}
// A brace occupies one ordinary action. Its contact time tracks an incoming step.
function syncPoint(){
 for(const [a,b] of [[you,foe],[foe,you]]){
  const m=a.act,z=b.act
  if(m?.k!=='plant')continue
  let at=m.expires
  if(advancing(z)&&d>=2&&a.wide<=t){
   const contact=Math.max(t,m.ready,z.mid??t)
   if(contact<z.at&&contact<m.expires)at=contact
  }
  m.at=at;a.next=at+m.r
 }
}
function crossing(){
 for(const a of [you,foe]){
  const m=a.act
  if(m?.mid!=null&&m.mid<=t){
   m.mid=null
   if(d>=2){d--;a.post=false;historyLog.push({t,name:a.name,move:a===you?'You cross the gap.':''+opponentName()+' crosses the gap.',text:d===2?'The fighters are within sword reach.':'The distance closes.'})}
  }
 }
}
function momentum(b,m){
 if(!['plant','thrust','cut','heavy','smash','blunt','stab','jab','kick'].includes(m.k))return 1
 if(b.act?.k==='back')return .78
 if(!advancing(b.act))return 1
 if(b.act.k==='careful')return .80
 if(m.k==='plant')return 1.68
 return ['rush','tackle'].includes(b.act.k)?1.38:1.12
}
function interrupt(b,force,m){
 if(!advancing(b.act)||!['plant','thrust','cut','heavy','kick','smash','blunt'].includes(m.k))return ''
 if(!broken(b,m.q)&&force<(m.k==='plant'?3.5:4))return ' The advance continues.'
 b.fat=Math.min(100,b.fat+b.act.spend)
 if(b.act.p)b.load[b.act.p]=Math.min(100,b.load[b.act.p]+b.act.use)
 b.act=null;b.next=t+32;b.open=t+45
 return b===you?' The blow stops you in your tracks.':' '+opponentName()+' stumbles to a halt.'
}
