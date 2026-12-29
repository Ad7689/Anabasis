// Pixel coordinates on the tavern floor. Both fighters face inward.
function scene(){
 const c=$('scene').getContext('2d'),ink='#1b151c',shadow='#130f16a0'
 const box=(x,y,w,h,color)=>{c.fillStyle=color;c.fillRect(x,y,w,h)}
 const disk=(x,y,r,color)=>{for(let j=-r;j<=r;j++){let dx=Math.round(Math.sqrt(r*r-j*j));box(x-dx,y+j,2*dx+1,1,color)}}
 let seed=81
 const random=n=>Math.floor((seed=seed*16807%2147483647)/2147483647*n)
 if(arenaFight)sand(box,disk,random)
 else{
 box(0,0,200,108,'#301d20')
 for(let y=0;y<108;y+=6)for(let x=-random(42);x<200;x+=43){
  box(x,y,42,5,['#754633','#815139','#6c412f','#794937'][random(4)])
  box(x,y,42,1,'#945d404f')
  for(let i=0;i<6;i++)box(x+random(32),y+random(4),random(10),1,'#3e222531')
  box(x+1,y+2,1,1,'#48272a');box(x+40,y+2,1,1,'#48272a')
 }
 // A faded woven runner, seen straight down.
 box(64,0,72,108,'#39272b');box(66,0,68,108,'#653233')
 for(let x of [67,71,128,132]){
  box(x,0,1,108,'#b6784e')
  for(let j=0;j<108;j+=6)box(x-1,j,3,2,'#95523c')
 }
 for(let i=0;i<300;i++)box(73+random(51),random(108),random(5),1,'#482a2f45')
 for(let r of [14,17,25])for(let j=-r;j<=r;j++)for(let s of [-1,1])box(100+s*(r-Math.abs(j)),54+j,1,1,'#995145')
 function table(x,y,w,h){
  box(x-2,y+1,w+5,h+4,shadow);box(x-1,y-1,w+2,h+2,ink)
  for(let j=0;j<h;j+=5){box(x,y+j,w,4,'#a66034');box(x,y+j,w,1,'#cf8651');box(x+3,y+j+2,w-8,1,'#92522e')}
 }
 function mug(x,y){disk(x+1,y+2,3,shadow);box(x+2,y,3,2,'#d3aa70');disk(x,y,3,'#d3ad83');disk(x,y,2,'#542b22');box(x-1,y-2,2,1,'#ffe2a4')}
 function barrel(x,y){disk(x+1,y+2,10,shadow);disk(x,y,10,ink);disk(x,y,9,'#897763');disk(x,y,8,'#583127');disk(x,y,7,'#915633');for(let i of [-4,0,4])box(x+i,y-5,1,11,'#673722');box(x+2,y+3,2,2,'#332124')}
 function candle(x,y){
  let glow=c.createRadialGradient(x,y,1,x,y,32)
  glow.addColorStop(0,'#ffb349a0');glow.addColorStop(1,'#ff9f2100')
  c.fillStyle=glow;c.fillRect(x-32,y-32,64,64)
  disk(x,y,3,'#a86837');disk(x,y,2,'#fcba48');box(x-1,y-1,2,3,'#fff4ba')
 }
 table(4,10,34,80);mug(14,24);mug(27,59);mug(10,65);candle(28,31);candle(14,80)
 disk(19,45,7,'#bd9f77');disk(19,45,5,'#896c50');box(16,43,5,4,'#d38a45')
 barrel(169,10);barrel(188,17);barrel(182,97)
 table(149,70,22,30);mug(156,89);candle(163,78)
 box(176,29,24,37,ink)
 for(let i=0;i<4;i++){box(177,30+i*9,5,8,'#78655b');box(183+i*5,30,4,5,'#95705a');box(183+i*5,60,4,5,'#95705a')}
 for(let i=0;i<36;i++)disk(186+random(13),38+random(19),random(3),['#ad4124','#df5626','#ffb439'][random(3)])
 candle(189,48)
 }
 if(ash)for(let i=0;i<20;i++)box(169+random(7),44+random(7),1,1,'#b5aba1')
 if(stool){disk(48,63,7,shadow);disk(47,61,7,ink);disk(47,61,6,'#b27346');box(42,60,11,1,'#905332');box(43,57,8,1,'#e39e61')}
 for(let y of [16,92]){
  box(47,y-6,15,16,shadow);box(46,y-7,14,14,ink);box(47,y-6,12,12,'#695343');box(49,y-4,8,8,'#a77046');box(51,y-2,4,4,'#704329')
 }
 function weapon(w){
  if(w==='dagger'){
   box(-1,-8,3,12,ink);box(-1,-8,2,7,'#cfe6e4');box(-2,-2,5,1,'#e9b960')
  }else if(w==='mace'){
   box(-1,-11,3,15,ink);box(0,-10,1,14,'#b07446');disk(0,-10,4,'#777980');box(-3,-11,7,2,'#ededdb');box(0,-14,1,9,'#c9b492')
  }else if(w==='spear'){
   box(-1,-21,3,29,ink);box(0,-20,1,27,'#deb071');box(-1,-23,3,6,'#bacbcd');box(0,-25,1,7,'#ffffff')
  }else if(w=='sabre'){
   box(-1,-14,3,18,ink);box(-1,-14,2,13,'#ccdedd');box(0,-15,1,13,'#fff8e6')
   box(-3,-2,7,2,'#e9b960');box(0,0,1,5,'#74492b')
  }else if(w){box(-1,-9,3,14,ink);box(0,-9,1,14,'#efa565');box(-2,-10,8,5,'#36313a');box(0,-10,6,4,'#a6abb1');box(5,-11,2,6,'#eee1c7')}
 }
 const {gap,cx,cy}=floorLayout()
 stains(you,box);stains(foe,box)
 function draw(a,x,y,rot,cloth,trim){
  c.save();c.translate(x,y);c.rotate(rot)
  disk(0,2,11,shadow)
  if(out(a)||a.down||topFighter&&topFighter!==a)c.rotate(Math.PI/2)
  for(let i of [-1,1]){
   let p=i==1?'R arm':'L arm',reach=!ok(a,p)?0:a.hold?.p==p?10:6
   box(i*5-2,i*4,5,7,broken(a,p[0]+' leg')?'#aa4536':ink)
   box(i*8-3,-reach,6,11,ink);box(i*8-2,-reach,4,10,cloth)
   c.save();c.translate(i*9,-reach);c.rotate(i*(d?0.28:1.2));weapon(a.weap[p]);c.restore()
   disk(i*9,-reach,2,ok(a,p)?'#eeb98a':'#9c4534')
   if(p==='L arm'&&shielded(a)){disk(i*10,-reach,7,ink);disk(i*10,-reach,6,'#be854b');disk(i*10,-reach,3,'#d7d4bf')}
  }
  box(-9,-3,19,10,ink);box(-8,-3,17,8,cloth)
  for(let x of [-8,7]){box(x-1,-3,4,7,trim);box(x-1,3,4,2,cloth)}
  box(-6,5,13,3,cloth);box(-5,7,11,1,trim)
  disk(0,0,6,ink);disk(0,0,5,cloth);box(-3,-5,7,3,'#e5a57e');box(-1,-6,3,2,'#f0c097')
  box(-4,-2,9,2,trim);box(-2,0,3,4,trim);box(-4,1,2,2,'#30272d')
  if(a.blind>t)box(-4,-5,9,1,'#d4c9b2')
  c.restore()
 }
 if(flank)draw(flank,cx+42,cy+gap,-Math.PI/2,'#734672','#df9ede')
 draw(foe,cx,cy-gap,Math.PI,'#a33828','#ff9564')
 draw(you,cx,cy+gap,0,'#176363','#88edda')
 floor.forEach((w,i)=>{c.save();c.translate(cx+(i?-22:22),cy+4);c.rotate(i?-1:1);weapon(w);c.restore()})
 let shade=c.createRadialGradient(100,54,34,100,54,114)
 shade.addColorStop(0,'#130c1600');shade.addColorStop(1,'#110b18a6');c.fillStyle=shade;c.fillRect(0,0,200,108)
}
