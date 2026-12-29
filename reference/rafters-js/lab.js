function automate(a,b){
 const opts=picks(a,b),weights=opts.map(x=>Math.max(1,x.score)**2*(x.k==='tackle'?.38:x.k==='bite'?.55:1)*(a.recent[0]===x.k?.25:1))
 let r=rand()*weights.reduce((x,y)=>x+y,0)
 return opts.find((m,i)=>(r-=weights[i])<=0)||opts[0]
}
function simulate(seed,enemy){
 const saved={flank,ambush,bloodLesson,handLesson,legLesson,armLesson,t,d,you,foe,floor,loose,ash,stool,historyLog,seq,rand,lesson,turn,topFighter,pinnedUntil,drill,trial,kit,fightSeed,requestedSeed}
 try{
  ambush=false;kit=enemy;requestedSeed=seed;start(false)
  for(let j=0;j<120&&!out(you)&&!out(foe);j++){commit(you,automate(you,foe));advance()}
  return {seed,result:out(you)?'Orra':out(foe)?'You':'Unresolved',ticks:t,end:out(you)||out(foe)||'Decision limit',blood:[you,foe].map(a=>Math.round(a.blood))}
 }finally{
  ;({flank,ambush,bloodLesson,handLesson,legLesson,armLesson,t,d,you,foe,floor,loose,ash,stool,historyLog,seq,rand,lesson,turn,topFighter,pinnedUntil,drill,trial,kit,fightSeed,requestedSeed}=saved)
 }
}
const pairing=()=>JSON.stringify([selection,$('opponent').value,specs])
function managePair(op){
 const status=$('status'),key='rafters-lab-'+$('slot').value
 try{
 if(op==='swap'){
  const style=Object.keys(styles)[(specs[1].style||1)-1]
  specs.reverse();specs[1].style=Object.keys(styles).indexOf(selection.style)+1
  const weapon=$('opponent').value;$('opponent').value=selection.weapon;selection={style,weapon}
 }else if(op==='save'){localStorage.setItem(key,pairing());status.textContent='Saved on this device.';return}
 else{
  const data=localStorage.getItem(key)
  if(!data){status.textContent='This slot is empty.';return}
  const [left,right,bodies]=JSON.parse(data)
  selection=left;$('opponent').value=right;specs.splice(0,2,...bodies)
 }
 drawChoices();status.textContent=op==='swap'?'Sides exchanged. An unclassed opponent becomes a Duelist on your side.':'Matchup restored.'
 }catch{status.textContent='Device storage is unavailable.'}
}
async function runBatch(){
 const results=[],log=$('results'),key=pairing(),count=+$('runs').value
 $('batch').disabled=true
 try{
 for(let i=1;i<=count;i++){
  if(key!==pairing()){log.textContent='Builds changed. Start a fresh test.';return}
  results.push(simulate(i*553,$('opponent').value))
  log.textContent='Completed '+i+' of '+count
  await new Promise(done=>setTimeout(done,10))
 }
 const tally=x=>results.filter(r=>r.result===x).length
 log.textContent='Your wins '+tally('You')+' · Orra’s wins '+tally('Orra')+' · Unresolved '+tally('Unresolved')+' · Mean duration '+Math.round(results.reduce((s,r)=>s+r.ticks,0)/count)+' ticks\n'+results.map(r=>'Seed '+r.seed+' · '+r.result+' · '+r.end+' · '+r.ticks+' ticks · Blood remaining '+r.blood.join('% and ')+'%').join('\n')
 }finally{$('batch').disabled=false}
}
