// Plays the same scripted fights as tests/parity_trace.gd and prints one line per fight.
// Add ?fight=N to print every step of one fight.
const R=x=>Math.round(x*1000)
const only=new URLSearchParams(location.search).get('fight')
const moveLine=m=>[m.id,m.w,m.r,m.c,m.base,m.chance,m.deduction,m.power,m.spend,m.use,m.support||'',m.functionLoss||0,R(m.score)].join(',')
const body=a=>[a.name,R(a.fat),R(a.blood),a.pain,R(a.coat),a.shield||0,a.open,a.next,a.weap['R arm'],a.weap['L arm'],limbs.map(p=>R(a.load[p])).join('/'),parts.map(p=>R(a.harm[p])).join('/'),a.act?a.act.id+'@'+a.act.at:'-'].join(',')
const words=e=>e.t+'~'+e.name+'~'+e.move+'~'+e.text.trim()
function step(from){
 return ['T '+t+' '+d+' '+(topFighter===you?1:topFighter===foe?2:0)+' '+pinnedUntil+' '+floor.join('+')+' '+position(),
  body(you),body(foe),flank?body(flank):'none',moves(you,foe).map(moveLine).join('\n'),'--',moves(foe,you).map(moveLine).join('\n'),
  '-- '+picks(you,foe).map(m=>m.id).join(' > '),condition(you),condition(foe),gripTip(),...historyLog.slice(from).map(words)].join('\n')
}
function sha256(text){
 const K=sha256.K||=(()=>{const k=[],prime=n=>{for(let i=2;i*i<=n;i++)if(n%i===0)return false;return true};for(let n=2;k.length<64;n++)if(prime(n))k.push(Math.floor((Math.cbrt(n)%1)*2**32)|0);return k})()
 const src=new TextEncoder().encode(text),len=src.length,buf=new Uint8Array(((len+8>>6)+1)*64);buf.set(src);buf[len]=128
 const view=new DataView(buf.buffer);view.setUint32(buf.length-8,Math.floor(len/2**29));view.setUint32(buf.length-4,(len*8)>>>0)
 const h=[0x6a09e667,0xbb67ae85|0,0x3c6ef372,0xa54ff53a|0,0x510e527f,0x9b05688c|0,0x1f83d9ab,0x5be0cd19],w=new Int32Array(64)
 const r=(x,n)=>x>>>n|x<<32-n
 for(let o=0;o<buf.length;o+=64){
  for(let i=0;i<16;i++)w[i]=view.getInt32(o+i*4)
  for(let i=16;i<64;i++){const a=w[i-15],b=w[i-2];w[i]=w[i-16]+(r(a,7)^r(a,18)^a>>>3)+w[i-7]+(r(b,17)^r(b,19)^b>>>10)|0}
  let [a,b,c,d2,e,f,g,z]=h
  for(let i=0;i<64;i++){
   const x=z+(r(e,6)^r(e,11)^r(e,25))+(e&f^~e&g)+K[i]+w[i]|0,y=(r(a,2)^r(a,13)^r(a,22))+(a&b^a&c^b&c)|0
   z=g;g=f;f=e;e=d2+x|0;d2=c;c=b;b=a;a=x+y|0
  }
  ;[a,b,c,d2,e,f,g,z].forEach((v,i)=>h[i]=h[i]+v|0)
 }
 return h.map(v=>(v>>>0).toString(16).padStart(8,'0')).join('')
}
function choice(){
 const r=rand()
 if(r<.5){const o=picks(you,foe);return o[Math.floor(rand()*o.length)]}
 if(r<.9){const o=moves(you,foe);return o[Math.floor(rand()*o.length)]}
 const o=targets();if(!o.length)return picks(you,foe)[0]
 const m=o[Math.floor(rand()*o.length)],z=zones[m.q],x=z[Math.floor(rand()*z.length)]
 return available(foe,{...m,site:x})?targeted(m,x):m
}
const lines=[];let number=0
function fight(label,setup,burn=0){
 const n=number++
 if(only!==null&&+only!==n)return
 setup();for(let i=0;i<burn;i++)rand()
 const text=[step(0)];let count=0
 while(count<150&&!out(you)&&!out(foe)){const from=historyLog.length;commit(you,choice());advance();text.push(step(from));count++}
 lines.push([n,label,count,t,out(you)||'-',out(foe)||'-',sha256(text.join('\n'))].join('|'))
 if(only!==null)lines.push(...text)
}
const S=Object.keys(styles),W=Object.keys(weapons),P=Object.keys(physique)
for(let i=0;i<288;i++){
 fight(S[i%4]+' '+W[(i>>2)%6]+' v '+W[Math.floor(i/24)%6],()=>{
  selection={style:S[i%4],weapon:W[(i>>2)%6]};kit=W[Math.floor(i/24)%6];ambush=i%4===3&&i>=72;requestedSeed=i*553+1
  const plain=i<72
  specs[0]=plain?{body:physique.Average.slice()}:{body:physique[P[i%4]].slice(),armor:i%3,shield:(i>>1)%2,past:i%5,study:i%7,metal:(i>>1)%3,lengthIndex:(i>>2)%3,bulk:(i>>3)%3,balance:(i>>4)%3}
  specs[1]=plain?{body:physique.Average.slice()}:{body:physique[P[(i>>2)%4]].slice(),style:(i>>1)%5,armor:(i>>2)%3,shield:(i>>3)%2,past:(i>>1)%5,study:(i>>1)%7,metal:i%3,lengthIndex:(i>>1)%3,bulk:(i>>2)%3,balance:(i>>3)%3}
  start(false)
 })
}
for(const [name,mode] of [['disarm',true],['throws','throws'],['arms','arms'],['legs','legs'],['hand','hand'],['blood','blood'],['rush','rush'],['inside','inside']])
 for(let i=0;i<6;i++)fight('drill '+name,()=>start(mode),i)
for(let i=0;i<4;i++)for(let n=0;n<13;n++)fight('career '+S[i]+' '+n,()=>{
 const c=newCareer(i);c.wins=n;c.armor=n%3;c.shield=(n>>1)%2;for(let j=3;j<11;j++)c.body[j]=Math.min(95,c.body[j]+n*2)
 // Career bouts are unseeded, so pin the stream through Math.random.
 const old=Math.random;Math.random=()=>(i*100+n+.5)/4294967296;requestedSeed=null;start(false,matchFor(c));Math.random=old
})
document.body.textContent='BEGIN\n'+lines.join('\n')+'\nEND'
