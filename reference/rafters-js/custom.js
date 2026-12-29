const physique={Average:[175,78,20,50,50,50,50,50,50,50,50],Wiry:[183,68,13,43,57,75,59,69,71,68,45],Powerful:[187,108,23,85,80,40,62,47,42,38,65],Compact:[162,72,17,63,68,59,70,60,53,72,51]}
const fields=['Height in centimeters','Weight in kilograms','Body fat percentage','Strength','Grip','Cardiovascular endurance','Muscular endurance','Coordination','Reflexes','Flexibility','Pain tolerance']
const specs=[0,1].map(()=>({body:physique.Average.slice()}))
const stat=(a,i)=>(a.build?.body[i]??physique.Average[i])-physique.Average[i]
function setBody(i,key){
 const values=physique[key]||Object.values(physique)[Math.floor(Math.random()*4)]
 specs[i].body=values.map((x,j)=>x+(key?0:Math.round((Math.random()-.5)*(j<3?10:20))))
 drawBodies(i)
}
function drawBodies(active){
 $('builds').innerHTML=specs.map((x,i)=>'<details class="tune" '+(active===i?'open':'')+'><summary>'+(i?'Orra’s build':'Your build')+' · '+x.body[1]+' kilograms</summary>'+Object.keys(physique).map(key=>'<button onclick="setBody('+i+',this.textContent)">'+key+'</button>').join('')+'<button onclick="setBody('+i+')">Randomize</button>'+extras(x,i)+'<p>Weight helps with pins and tackles. Against a heavier fighter, try a trip. Grip slows hand fatigue while holding. Higher endurance reduces fatigue. Coordination improves accuracy. Reflexes shorten preparation. Ratings center on 50.</p>'+fields.map((f,j)=>'<label>'+f+'<output>'+x.body[j]+'</output><input type="range" min="'+([145,45,6][j]||10)+'" max="'+([210,145,45][j]||90)+'" value="'+x.body[j]+'" oninput="specs['+i+'].body['+j+']=+this.value;this.previousElementSibling.value=this.value" onchange="this.closest(&quot;details&quot;).querySelector(&quot;summary&quot;).textContent=('+i+'?&quot;Orra’s build&quot;:&quot;Your build&quot;)+&quot; · &quot;+specs['+i+'].body[1]+&quot; kilograms&quot;"></label>').join('')+'</details>').join('')
}
function extras(x,i){return (i?picker(x,i,'style','Orra’s class',['None',...Object.keys(styles)]):'')+education(x,i)+workshop(x,i)+protection(x,i)}
function equip(a,i,build=specs[i]){a.shield=build.shield?100:0;a.plates={};if(i)a.style=Object.keys(styles)[build.style-1]||'';a.gear={'R arm':forge(a.weap['R arm'],build)};a.build=JSON.parse(JSON.stringify(build))}
const bound=(n,limit)=>Math.max(-limit,Math.min(limit,n))
const mass=a=>78+stat(a,1)
const muscle=a=>stat(a,3)+bound((mass(a)*(.8-stat(a,2)/100)-62.4)*.65,18)
function contest(a,b,k){
 const load=mass(a)-mass(b),grip=stat(a,4)-stat(b,4),drive=muscle(a)-muscle(b)
 if(['grab','strip','escape','hook','cradle','wrench','bind'].includes(k))return bound(.24*grip+.06*drive,17)
 if(locks.includes(k))return bound(.13*grip+.12*drive,14)
 if(['pin','bridge','roll','rise','tackle','shove','shrimp','press'].includes(k))return bound(.36*load+.14*drive,22)
 if(['hip','shoulder','single','drag'].includes(k))return bound(.19*load+.2*drive+.07*grip,19)
 if(['trip','sacrifice'].includes(k))return bound(.06*load+.08*drive+.07*grip,10)
 return 0
}
function physical(a,b,k,effort){
 const heavy=['hip','shoulder','bridge','rise','roll','drag','single'].includes(k)
 if(heavy)effort.spend=Math.round(effort.spend*(1+bound((mass(b)-mass(a)-muscle(a))*.007,.55)))
 if(impacts.includes(k)&&k!=='bite')effort.power=Math.round(effort.power*(1+bound(.003*muscle(a)+(['kick','jab','double','tackle','shove'].includes(k)?.002*stat(a,1):0),.23)))
}
const dimensions={sabre:[94,1050],dagger:[37,410],hatchet:[52,970],spear:[220,1880],mace:[64,1320]}
function picker(x,i,key,label,values){
 return '<label>'+label+'<select onchange="specs['+i+'][\''+key+'\']=this.selectedIndex;drawBodies('+i+')">'+values.map((v,j)=>'<option '+((x[key]||0)===j?'selected':'')+'>'+v+'</option>').join('')+'</select></label>'
}
function forge(w,x){
 if(!w)return null
 const [cm,g]=dimensions[w],l=[1,.85,1.14][x.lengthIndex||0],balance=[1,.88,1.19][x.balance||0],metal=x.metal||0
 const weight=l*[1,.84,1.24][x.bulk||0]*[1,.97,1.1][metal]
 return {cm:Math.round(cm*l),grams:Math.round(g*weight),inertia:weight*l*l*balance,impact:Math.sqrt(weight*balance),edge:[1,.88,.94][metal],reach:l-1}
}
function workshop(x,i){
 const w=i?$('opponent').value:selection.weapon,g=forge(w,x)
 if(!g)return '<p>Fighting barehanded.</p>'
 return '<h3>'+weapons[w][0]+' · '+g.cm+' centimeters · '+g.grams+' grams</h3>'+picker(x,i,'metal','Working metal',['Steel','Soft iron','Bronze'])+picker(x,i,'lengthIndex','Length',['Standard','Short','Long'])+picker(x,i,'bulk','Thickness',['Standard','Light','Thick'])+picker(x,i,'balance','Balance',['Standard','Toward the hand','Toward the tip'])+'<p>Relative swing inertia '+Math.round(g.inertia*100)+'%. More weight toward the tip increases impact and slows recovery. Steel keeps the keenest edge. Length helps at maximum reach.</p>'
}
let loose=[]
function gearEffect(a,p,k,e){
 const g=a.gear?.[p]
 if(!g||!['thrust','plant','stab','cut','heavy','blunt','smash','hook'].includes(k))return 1
 const swing=bound((g.inertia-1)*(1-stat(a,3)*.01),.92)
 e.use=Math.round(e.use*(1+swing*.55))
 e.power=Math.round(e.power*g.impact*(['thrust','plant','stab','cut','heavy'].includes(k)?g.edge:1))
 return 1+swing*.39
}
const schools=['Blades','Polearms','Impact weapons','Unarmed strikes','Wrestling','Footwork']
const histories={'No prior training':[],Dockworker:[2,4],Caravaner:[1,5],Pitfighter:[3,4],'Court guard':[0,5]}
function education(x,i){
 return '<h3>Experience</h3>'+picker(x,i,'past','Background',Object.keys(histories))+
 picker(x,i,'study','Special practice',['None',...schools])+'<p>Background training covers '+(Object.values(histories)[x.past||0].map(j=>schools[j].toLowerCase()).join(' and ')||'no disciplines')+'. Each level gives 4 points of accuracy in contests and reduces preparation by 6%.</p>'
}
function discipline(a,k,p,group){
 if(grappleKinds.includes(k)||k==='shove')return 4
 if(group==='Footwork')return 5
 if(group!=='Strike')return -1
 if(['kick','elbow','bite','double'].includes(k)||!a.weap[p])return 3
 return a.weap[p]==='spear'?1:['hatchet','mace'].includes(a.weap[p])?2:0
}
function experience(a,k,p,group){
 const j=discipline(a,k,p,group),x=a.build
 return !x||j<0?0:Number(Object.values(histories)[x.past||0].includes(j))+Number(x.study===j+1)
}
const suits=['Padded coat','Mail shirt','Plate harness']
function protection(x,i){
 return '<h3>Protection</h3>'+picker(x,i,'armor','Armor',suits)+picker(x,i,'shield','Left hand',['Free','Round shield'])+'<p>Mail covers the torso and upper arms. Plate also covers thighs and skull. Both add fatigue. A shield occupies the left hand and can guard the upper body at a distance.</p>'
}
function shielded(a){return a.shield>0&&ok(a,'L arm')}
function absorb(a,m,n){
 const level=a.build?.armor
 if(!level||!n)return {n,note:''}
 const zone=m.q,site=m.landed||m.site||''
 const covered=zone==='ribs'||(arms.includes(zone)&&(!site||/upper arm|shoulder/.test(site)))||(level===2&&((zone==='head'&&site==='skull')||(legs.includes(zone)&&(!site||site.includes('thigh')))))
 if(!covered)return {n,note:''}
 const left=a.plates[zone]??1
 if(!left)return {n,note:''}
 const cut=['cut','heavy'].includes(m.k),point=['stab','thrust'].includes(m.k)
 const reduction=level===2?(cut?.78:point?.57:.32):(cut?.57:point?.29:.12)
 a.plates[zone]=Math.max(0,left-n*(level===2?.045:.075))
 return {n:n*(1-reduction*left),note:suits[level]+(a.plates[zone]?' absorbs part of the impact. ':' gives way at the point of impact. ')}
}
function defenseGear(a){
 return (a.build?.armor?' · '+suits[a.build.armor]:'')+(shielded(a)?' · Shield '+a.shield+'%':'')
}
