const full=p=>(p||'').replace(/^R /,'right ').replace(/^L /,'left ')
const cap=s=>s.charAt(0).toUpperCase()+s.slice(1)
const ticks=n=>n+(n===1?' tick':' ticks')
function phrase(a,m){
 const {k,p,q}=m,side=full(p).split(' ')[0],own=a===you?'your':'her',
 other=a===you?''+opponentName()+'':'you',target=(a===you?''+opponentName()+'’s ':'your ')+(m.site||(q==='ribs'?'torso':full(q))),
 fist=own+' '+side+' hand',weapon=a.weap[p]
 if(special.includes(k)||k==='jab')return weaponPhrase(k,target,own,fist,weapon)
 if(wrestling.includes(k))return grappleText(k,a,a===you?foe:you,m)
 switch(k){
 case 'reinforce':return 'use both hands to secure '+target
 case 'loosen':return 'free one hand while holding '+target
 case 'elbow':return 'strike '+target+' with '+own+' '+side+' elbow'
 case 'rest':return 'catch '+own+' breath'
 case 'escape':return 'break free of '+(a===you?''+opponentName()+'’s':'your')+' grip'
 case 'release':return 'let go of '+target
 case 'kneebar':return 'use a kneebar on '+target
 case 'ankleLock':return 'lock '+target.replace(' leg',' ankle')
 case 'armbar':return (topFighter?'use an armbar on ':'apply a standing elbow lock to ')+target
 case 'shoulderLock':return 'lock '+target.replace(' arm',' shoulder')
 case 'rush':return 'rush into close quarters'
 case 'careful':return 'advance behind a guard'
 case 'plant':return 'brace '+own+' spear against a rush'
 case 'beat':return 'knock '+(a===you?''+opponentName()+'’s':'your')+' spear aside'
 case 'close':return bDown(a)&&d===1?'drop back into the grapple':d===1?'rush into a clinch':'advance one step'
 case 'back':return d?'step out of reach':'step back from the clinch'
 case 'shove':return (m.title.startsWith('Slam')?'slam ':'drive ')+other+' against the post'
 case 'kick':return 'kick '+target+' with '+own+' '+side+' foot'
 case 'bite':return 'bite '+target
 case 'bind':return 'bind '+(a===you?''+opponentName()+'’s':'your')+' '+full(hand(q))+' weapon with '+own+' '+weapon
 case 'wrench':return 'twist the weapon out of '+(a===you?''+opponentName()+'’s':'your')+' '+full(hand(q))
 case 'press':return 'press through the bind'
 case 'unwind':return 'withdraw '+own+' '+weapon
 case 'pivot':return 'turn to face '+flank.name
 case 'parry':return 'parry with '+own+' '+weapon
 case 'evade':return 'sidestep the incoming blow'
 case 'shield':return 'raise '+own+' shield'
 case 'discard':return 'cast aside '+own+' shield'
 case 'guard':return 'raise '+own+' '+full(p)+' to guard'
 case 'drop':return 'drop '+own+' '+weapon
 case 'swap':return 'pass '+own+' '+weapon+' to '+own+' '+full(hand(q))
 case 'take':return 'pick up the '+q+' with '+fist
 case 'ash':return 'fling ash with '+fist
 case 'stool':return 'throw the stool with '+fist
 case 'grab':return 'grab '+target+' with '+fist
 case 'cut':return 'cut at '+target+' with '+own+' '+weapon
 case 'heavy':return 'swing '+own+' '+weapon+' hard at '+target
 case 'jab':return weapon?'strike '+target+' with the pommel of '+own+' '+weapon:'punch '+target+' with '+fist
 }
}
function report(a,verb,success){
 const split=verb.indexOf(' '),first=verb.slice(0,split)
 if(!success)return (a===you?'You try to ':''+opponentName()+' tries to ')+verb+'.'
 return (a===you?'You '+verb:''+opponentName()+' '+(first.endsWith('ss')||first.endsWith('sh')||first.endsWith('ch')||first.endsWith('x')?first+'es':first==='pry'?'pries':first+'s')+verb.slice(split))+'.'
}
function condition(a,skipGrip=false){
 const subject=a===you?'You are':''+opponentName()+' is',flags=[posture(a)].filter(Boolean)
 const unusable=[...arms.filter(p=>!ok(a,p)),...legs.filter(p=>broken(a,p))]
 if(unusable.length)flags.push((a===you?'You cannot use your ':''+opponentName()+' cannot use her ')+unusable.map(full).join(' or ')+'.')
 if(a.hold&&!skipGrip)flags.push((a===you?'You hold '+opponentName()+'’s ':''+opponentName()+' holds your ')+full(a.hold.q)+' with '+(a===you?'your ':'her ')+full(hand(a.hold.p))+(a.hold.extra?' and a second grip.':'.'))
 const states=[a.blind>t?'blinded':'',a.post?'against the post':'',a.guard>t?'on guard':'',a.open>t?'off balance':''].filter(Boolean)
 if(states.length)flags.push(subject+' '+(states.length>1?states.slice(0,-1).join(', ')+' and ':'')+states.at(-1)+'.')
 return flags.join(' ')
}
function card(a){
 const n=a.wounds.length
 return '<button onclick="inspect('+(a==you?'you':'foe')+')"><div class="row"><strong class="'+(a==you?'blue':'red')+'">'+a.name+' ›</strong>'+cap(Object.values(a.weap).filter(Boolean).join(' and ')||'unarmed')+'</div><div class="bar"><div style="width:'+a.fat+'%"></div></div>Fatigue '+Math.round(a.fat)+'% · '+(n?n+(n===1?' injury':' injuries'):'Unhurt')+defenseGear(a)+conditionLine(a)+bloodPanel(a)+'</button>'
}
function line(e){return '<div class="report"><b class="'+(e.name=='You'?'blue':'red')+'">'+e.move+'</b> '+e.text.trim()+'</div>'}
function help(){modal('How to duel',`<b>You wear teal. Your opponent wears red.</b><p>In the arena, collect your purse after each bout to save your result. Shop for gear or train between fights. Win eight bouts to become champion. Practice fights are separate. You start at the bottom. Your class stays with you even if you change weapons. In practice, select New duel to change builds. For a consistent opening, turn off the option to vary Orra’s opening. Tap either fighter’s name to inspect injuries and fatigue. Time only passes when you choose a move. Go back undoes your last move and everything that followed it, even after victory or defeat. Trying the same move again uses a fresh roll. Repeat to undo earlier moves. Starting another duel clears this history.</p><b>Read the room</b><p>Openings suggests a handful of moves. Each move shows its odds, timing and fatigue costs. Movement can be interrupted even when the step itself is certain. Tap either fighter for the underlying injuries.</p><b>Control distance</b><p>At spear reach only the point can strike. At sword reach a sabre can also cut. In close quarters a spear uses its shaft. Step closer again to grapple. A rush crosses sword reach partway through. A thrust that lands during the rush hits harder. A heavy hit can halt the advance. A late thrust misses.</p><p>Brace the spear to hold the point for a short time. You spend effort even if nobody comes. Against a spear, advance carefully to reduce impact and accuracy, or knock the point aside from sword reach. Close while the other fighter recovers.</p><b>Choose where to strike</b><p>Quick attacks find a specific spot within a broad region. Choose Aim to target a smaller part, such as the wrist or index finger. Precision costs time and accuracy. A pinned hand is easier to bite. Inspect either fighter to read the tissue damage and lasting effects.</p><b>Read the injury</b><p>Tap either name for grip, pushing strength, support and feeling. A hand that cannot hold a blade can still leave you a working elbow in a clinch. Repeated cuts pass through damaged tissue more easily. Maces transmit force to bone. Strikes wear through torso padding.</p><p>Under Grapple, use a second empty hand to improve a hold. Both arms tire until you free a hand or release the hold. If both legs fail you can still fight from the floor.</p><b>Watch the timing</b><p>Each move shows its current chance of success, how long it takes to act and how long you need to recover. A faster move can interrupt a slower one. If two moves land together, the one begun first takes priority. Raising your guard makes your opponent more likely to miss.</p><b>Managing fatigue</b><p>Higher numbers mean more fatigue. Body fatigue affects every attack. Local fatigue affects the limb doing the work. The move card shows current force and odds, plus the fatigue you spend after the attempt. These costs apply even on a miss. The chance already includes the penalty. Force changes the severity of a hit, including whether a joint tears.</p><p>The first 12 points of body fatigue and 15 in a limb have no penalty. After that, tired moves slow down, lose accuracy and strike with less force. A worn arm can lose its grip at 96. An idle limb recovers faster than your body, so switch hands under Gear or attack with another limb. Catch breath restores up to 32 overall and 40 in each limb. It takes 48 ticks and does not stop bleeding.</p><b>Blood loss</b><p>The card names the fastest bleeding wound and shows total loss from all wounds. The blackout estimate uses the current total loss rate. New wounds change the estimate. External bleeding leaves blood on the boards.</p><p>Every ten points of blood lost add twenty percent to body and limb fatigue costs, including the strain of holding on. At half blood, effort costs twice as much. Move costs already include this. Rest will not replace blood.</p><b>Joint locks</b><p>Every class can try all four locks. Wrestlers work faster and tire less. Catch a leg from a clinch to take your opponent down, or trap a leg on the floor. Choose a kneebar or a quicker ankle lock. A ruined leg rules out kicks and standing throws. A lost grip weakens shoves and throws. Without a usable arm you cannot drive someone into the post. In a clinch, grab an arm for a standing elbow lock. On the floor the same joint attack is called an armbar. On top, trap an arm against the floor. Underneath, break the pin first. Look under Grapple for the lock. With at least 72% force a successful lock tears a fresh ligament. A weaker attempt strains it, making another attempt more dangerous.</p><b>Wrestling</b><p>Tap Grapple to see the holds and throws possible right now. Keep a hand free. Rush into a clinch, grab an arm and pull your opponent off balance or step to the flank. A hip throw keeps your hold. A shoulder throw hits harder. A failed sacrifice throw puts you underneath. Brace when a takedown is coming.</p><p>On top, choose Stand up and disengage. This releases your grips and pin. An opposing grip can stop you. The other fighter stays down until they stand on their own. Neither fighter can stand with both legs disabled. Underneath, bridge out of a pin and slide your hips free before rolling on top. A pin restricts actions until you break it or it expires. The opponent can still fight back.</p><b>Fight up close</b><p>Rush inside a swing, pin an arm and bite the hand to force a drop. Break a grip before retreating. Step back from a clinch to give your blade room to swing.</p><b>Use the surroundings</b><p>Choose All moves, then Arena or Tavern. Fling ash to blind your opponent or throw the stool to drive her away. Shove her against a post twice to hurt her head. Under Gear, use a free hand to pick up a weapon.</p><b>Win the duel</b><p>A fighter can collapse from pain, blood loss, severe head or chest trauma, or losing the ability to breathe. Losing both legs forces the fight to the floor. Wounds persist. All bleeding continues throughout the duel, even during rest. Tired arms slow down and can lose their grip. Rest or change hands. The default view shows exact odds and enemy timing. You can still choose any available move.</p>`)}
