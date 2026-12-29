// Rates are percentages of starting blood per 100 game ticks.
function forecast(a){
 const rate=loss(a)
 return a.blood<=35?0:rate?Math.ceil((a.blood-35)*100/rate-1e-9):Infinity
}
function bloodPanel(a){
 const rate=loss(a)
 if(!rate&&a.blood>=100)return ''
 const w=a.wounds.slice().sort((x,y)=>y.bleed-x.bleed)[0]
 const level=rate>=9?'Severe':rate>=5?'Heavy':rate>=3?'Steady':'Light'
 const label=!rate?'Blood loss':(w.arterial?'Arterial bleeding':level+(w.internal?' internal':'')+' bleeding')+' · '+w.site
 const left=forecast(a)
 return '<div class="blood'+(rate>=5||left<=100?' urgent':'')+'"><strong>'+label+'</strong><div class="pool"><i style="width:'+a.blood+'%"></i></div>Blood '+Number(a.blood.toFixed(1))+'%'+(rate?' · −'+rate+'% per 100 ticks':'')+'<br>Fatigue cost ×'+bloodCost(a).toFixed(2)+(left>0&&isFinite(left)&&!out(a)?'<br><b>Blackout in about '+ticks(left)+'</b>':'')+'</div>'
}
function bleedReport(a,old){
 const mine=a===you,own=mine?'your':''+a.name+'’s'
 const record=(move,text)=>historyLog.push({t,name:a.name,move,text})
 const w=a.wounds.slice().sort((x,y)=>y.bleed-x.bleed)[0]
 const mark=[35,45,65,85].find(n=>old>n&&a.blood<=n)
 if(mark){
 const lines={
  85:mine?'Your heart pounds in your ears. Your hands are slick with sweat.':'The colour drains from '+a.name+'’s face. Sweat shines on her upper lip.',
  65:mine?'Your breath comes in short gulps. Even lifting your arms takes effort.':''+a.name+' draws a ragged breath. Her shoulders tremble with the effort.',
  45:mine?'The edges of the room turn black. You can barely hear the fight over your pulse.':''+a.name+'’s eyes lose focus. Her lips move, but no sound comes out.',
  35:mine?'The boards rush up. Everything goes black.':''+a.name+' goes limp. Her cheek strikes the floorboards.'}
 record(mine?'You grow faint.':''+a.name+' grows faint.',lines[mark]+(mark===35?'':' Fatigue cost ×'+bloodCost(a).toFixed(2)+'.'))
 a.lastLoss=a.blood
 }else if(w?.bleed&&(a.lastLoss??100)-a.blood>=8){
 const site=own+' '+w.site
 const line=w.arterial?'Another pulse of blood spatters the boards beneath '+site+'.':w.internal?'Blood continues to collect inside '+site+'.':/leg|thigh|knee|calf|ankle|foot|shin/.test(w.site)?'Blood from '+site+' soaks into the leather of the boot.':'Blood from '+site+' falls in thick drops between the boards.'
 record(mine?'You are losing blood.':''+a.name+' is losing blood.',line+' '+Math.ceil(a.blood)+'% remains.')
 a.lastLoss=a.blood
 }
}
function markFloor(a,volume){
 if(volume<=0)return
 const {cx,cy,gap}=floorLayout(),dir=a===you?1:-1
 const x=cx+dir*9,y=cy+dir*gap
 const marks=a.marks??=[]
 const last=marks.at(-1)
 if(last&&last.x===x&&last.y===y)last.size+=volume
 else marks.push({x,y,size:volume})
}
function floorLayout(){
 const gap=topFighter?8:[9,17,25,34][d],cx=you.post||foe.post?53:100
 return {gap,cx,cy:you.post?92-gap-16:foe.post?16+gap+16:54}
}
function stains(a,box){
 for(const {x,y,size} of a.marks||[]){
  const r=Math.min(10,1+Math.floor(Math.sqrt(size)*1.6))
  for(let i=-r;i<=r;i++){
   const width=Math.floor(Math.sqrt(r*r-i*i)*1.25)
   box(x-width,y+i,2*width+1,1,i%3?'#64151bf2':'#811b20')
  }
  for(let i=0;i<Math.min(16,Math.ceil(size));i++)box(x+(i*7%23)-11,y+(i*13%19)-9,2,1,'#b22225')
 }
}
