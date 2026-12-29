const assert=require('node:assert/strict')
const get=(k,q,p)=>moves(you,foe).find(x=>x.k===k&&(!q||x.q===q)&&(!p||x.p===p))
for(const [mode,steps] of [['legs',['single','kneebar']],['legs',['single','ankleLock']],['arms',['cradle','armbar']],['throws',['drag','hip','pin']],[true,['close','grab','bite']]]){
 start(mode)
 for(const k of steps){
 const m=get(k,({cradle:'R arm',grab:'R arm',bite:'R hand'})[k])
 assert(m,k);commit(you,m);advance()
 }
 if(mode==='legs')assert(broken(foe,'R leg'))
 if(mode==='arms')assert(broken(foe,'R arm'))
 if(mode===true)assert(!foe.weap['R arm'])
 if(mode==='throws')assert(pinned(foe))
}
start('arms');rand=()=>0
function force(k,q){const m=get(k,q);assert(m,k);commit(you,m);resolve(you,foe)}
force('cradle','R arm');const baseline=get('armbar').chance
force('reinforce');assert(you.hold.extra);assert(get('armbar').chance>baseline);assert(!get('elbow'))
force('loosen');assert(get('elbow'))
start('legs')
injury(you,'R hand',4,{k:'heavy',site:'right thumb'})
assert(!ok(you,'R arm'));assert(get('elbow','head','R arm'));assert(!get('jab','head','R arm'))
injury(you,'R arm',6,{k:'smash',site:'right forearm'})
injury(you,'L arm',6,{k:'smash',site:'left upper arm'})
assert(!get('shove')&&!get('elbow')&&!get('tackle'))
start('legs');rand=()=>0
injury(foe,'L leg',6,{k:'smash',site:'left shin'})
injury(foe,'R leg',6,{k:'smash',site:'right shin'})
force('rest');assert(topFighter===you&&!out(foe)&&get('disengage'))
assert(moves(foe,you).some(m=>m.k==='jab'))
assert.equal(bloodCost({blood:50}),2)
assert.equal(sites.length,50)
start('arms')
for(const k of ['cut','cut','cut','cut'])contact(foe,{k,weapon:'sabre',q:'ribs'},3)
assert.equal(foe.coat,0)
injury(foe,'L arm',3,{k:'cut',site:'left forearm'})
assert(ability(foe,'L arm').drive<100&&ability(foe,'L arm').feel<100)
start('hand');assert(!ok(you,'R arm')&&get('elbow','head','R arm')&&get('take','sabre','L arm'))
console.log('Drills and combat checks passed')
let count=0,stalls=0,falls=0
for(const style in styles)for(const weapon in weapons)for(let i=1;i<=10;i++){
 selection={style,weapon};requestedSeed=i*553;start(false)
 for(let j=0;j<150&&!out(you)&&!out(foe);j++){
 const opts=picks(you,foe)
 const m=opts[Math.floor(rand()*opts.length)]
 assert(m&&phrase(you,m)&&Number.isFinite(m.power)&&Number.isFinite(m.chance))
 commit(you,m);advance()
 for(const a of [you,foe])assert(Number.isFinite(a.pain+a.blood+a.fat+t))
 }
 count++;if(!out(you)&&!out(foe))stalls++
 if(grounded(foe)||grounded(you))falls++
}
function play(k,q){
 const m=get(k,q);assert(m,k);commit(you,m);advance()
}
start('rush');play('plant');assert.equal(d,2);assert(foe.wounds.length)
start('rush');play('rest');assert.equal(d,1);assert(!get('thrust'))
start('rush');play('thrust','ribs');assert(foe.wounds.length)
start('inside');play('beat');play('rush');assert.equal(d,1);assert(!you.wounds.length)
start('inside');play('rush');assert(you.wounds.length);assert.equal(d,2)
start('inside');play('careful');assert.equal(d,1)
start('inside');play('rest');play('rest');assert(!you.wounds.length)
start('rush');you.fat=100;you.load['R arm']=100
let delayed=get('thrust','ribs');foe.act.at=16;foe.act.mid=8
commit(you,delayed);advance();assert(!foe.wounds.length);assert.equal(d,1)
console.log('Reach trials passed')

console.log({count,stalls,falls})
assert.equal(stalls,0)

start('throws');assert(phrase(you,get('armbar')).includes('standing elbow lock'))
start('arms');rand=()=>0;force('cradle','R arm');assert(phrase(you,get('armbar')).includes('armbar'))
start('blood')
assert(foe.wounds[0].arterial);assert(bloodPanel(foe).includes('Arterial bleeding'))
let left=forecast(foe);assert(Number.isFinite(left));assert(foe.marks.length>0)
t=left-1;tickBody(foe,t);assert(!out(foe));t++;tickBody(foe,1);assert(out(foe))
start('arms');injury(foe,'ribs',4,{k:'smash',site:'abdomen'})
t=100;tickBody(foe,t);assert(!foe.marks);assert(bloodPanel(foe).includes('internal'))
start('arms');injury(foe,'R arm',1,{k:'cut',site:'right forearm'})

const rate=loss(foe)
assert(rate>0&&rate<=2)
let due=forecast(foe)
t=500;tickBody(foe,t)
assert.equal(loss(foe),rate);assert.equal(foe.blood,100-5*rate)
assert.equal(forecast(foe),due-500)
assert(!bloodPanel(foe).includes('Bleeding stopped'))
start('arms');rand=()=>0;force('cradle','R arm');force('pin')
assert.equal(get('disengage').chance,100);force('disengage')
assert(!topFighter&&!you.hold&&!pinnedUntil&&foe.down&&!you.down&&d===1)
assert(moves(foe,you).some(m=>m.k==='stand'))
force('close');assert(topFighter===you&&!foe.down)
start('arms');foe.hold={p:'L arm',q:'R arm'}
assert(get('disengage').chance<100)
rand=()=>.999;force('disengage');assert(topFighter===you&&foe.hold)
rand=()=>0;force('disengage');assert(!topFighter&&!foe.hold&&foe.down)
start('arms');rand=()=>0
for(const p of legs)injury(foe,p,6,{k:'smash',site:full(p).replace('leg','shin')})
force('disengage');force('back')
assert(foe.down&&!topFighter&&!moves(foe,you).some(m=>['stand','kick','rush'].includes(m.k)))
assert(moves(foe,you).some(m=>m.k==='crawl'))
start('arms');for(const p of legs)injury(you,p,6,{k:'smash',site:full(p).replace('leg','shin')})
assert(!get('disengage'))
console.log('Persistent blood loss and independent standing checks passed')

specs[0].body=physique.Wiry.slice();start(false);assert.equal(stat(you,5),25);specs[0].body=physique.Average.slice();assert.equal(stat(you,5),25)
assert(contest(you,foe,'pin')<0);assert(contest(you,foe,'trip')>contest(you,foe,'pin'))
assert(forge('sabre',{bulk:2}).inertia>forge('sabre',{}).inertia)
selection.weapon='sabre';start(false);const originalGear=you.gear['R arm'];drop(you,'R arm');assert.equal(loose[0],originalGear)
specs[0].past=4;specs[0].study=1;start(false);assert.equal(experience(you,'cut','R arm','Strike'),2);assert.equal(experience(you,'kick','R leg','Strike'),0)
const liveFighter=you;assert.deepEqual(simulate(77,'mace'),simulate(77,'mace'));assert.equal(you,liveFighter)
specs[0].shield=1;specs[0].armor=2;start(false);assert(get('shield'));assert(!get('guard',null,'L arm'))
assert(absorb(you,{k:'cut',q:'ribs'},4).n<2);assert.equal(absorb(you,{k:'cut',q:'head',site:'nose'},4).n,4)
function incoming(){kit='sabre';start(false);foe.act=null;d=2;commit(foe,moves(foe,you).find(m=>m.k==='heavy'&&m.q==='ribs'));rand=()=>0}
incoming();assert(get('evade'));force('parry');assert(countered(foe,you,foe.act));resolve(foe,you);assert.equal(you.wounds.length,0)
incoming();foe.act.at=2;assert(!get('evade')&&!get('parry'))
incoming();force('parry');force('bind');assert(linked(you,foe));assert(!get('cut'));force('wrench');assert(!foe.weap['R arm']&&!linked(you,foe))
ambush=true;start(false);assert(flank);foe.act=null;foe.next=40;force('pivot');assert.equal(foe.name,'Mara')
assert.equal(flank.name,'Orra');const sideCount=historyLog.length;sideAttack();assert(historyLog.length>sideCount)
foe.pain=120;advance();assert(!flank&&foe.name==='Orra');ambush=false
incoming();const fast=get('parry');foe.act.at=t+fast.w+1;commit(you,fast);t=you.act.at;resolve(you,foe);assert(countered(foe,you,foe.act))

console.log('Version 25 checks passed')
{
 const contestant=newCareer(0)
 assert.equal(contestant.coins,20)
 assert(!purchase(contestant,8))
 assert(purchase(contestant,1))
 assert(purchase(contestant,3))
 assert.equal(contestant.coins,8)
 assert(!practice(contestant,0))
 settle(contestant,rival(contestant),false,'overcome by pain',50)
 assert.equal(contestant.wins,0)
 assert.equal(contestant.coins,14)
 const old=contestant.body[3]
 assert(practice(contestant,0))
 assert.equal(contestant.body[3],old+6)
 assert.equal(contestant.coins,4)
 for(let n=0;n<9;n++){
  const match=matchFor(contestant)
  start(false,match)
  assert.equal(foe.name,match.enemy.name)
  assert.equal(you.build.body[3],old+6)
  assert.equal(you.blood,100)
  assert(!flank)
  assert(!effortText({...moves(you,foe)[0],deduction:9}).includes('points'))
  const balance=contestant.coins
  settle(contestant,match.enemy,true,'overcome by pain',72)
  assert.equal(contestant.coins,balance+match.enemy.prize)
  assert.equal(contestant.wins,n+1)
 }
 assert.equal(contestant.record.length,10)
 assert(purchase(contestant,8)&&purchase(contestant,10))
 start(false,matchFor(contestant))
 assert(shielded(you)&&you.build.armor===2)
 console.log('Arena economy, training, equipment and title defense checks passed')
}
