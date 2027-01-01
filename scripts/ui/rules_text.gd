extends RefCounted

const TEXT := """[b]You wear teal. Your opponent wears red.[/b]
[b]The road.[/b] Answer four questions to make a fighter, then walk from left to right and choose where to stop. Towns give four days to train, mend or settle, and every fight won adds one. Light wounds are gone by the next stop. Serious ones come with you into the next fight, and set badly if nobody mends them within five days, which costs a rating for good. Learn two things about the person at the end and you can reach them another way. For every four days you lose on the way, they get stronger. The first time you are beaten you are left for dead and wake up weaker. The second time ends the life.

[b]The arena.[/b] Collect your purse after each bout. Closing the game ends the run, and the next launch starts a new one. Shop for gear or train between fights. Win eight bouts to become champion. Practice fights are separate. You start at the bottom. In practice, select New duel to change fighters. For a consistent opening, turn off the option to vary Orra’s opening. Select Inspect under either fighter for injuries and fatigue. Time only passes when you choose a move. Go back undoes your last move and everything that followed it, even after victory or defeat. Trying the same move again uses a fresh roll. Repeat to undo earlier moves. Starting another duel clears this history.

[b]Nerve[/b]
Serious wounds, lost blood, losing your weapon and being pinned wear nerve away. Hurting your opponent and resting bring some back. Under 60 your heart races and your grip weakens. At 0 you are tested, once a fight. Most people crack: panicked, reckless or frozen. Some rise to it: cold, furious or stubborn. Pain tolerance decides how likely that is. Your opponent has nerve too, and one who cracks gives up sooner. On the road you start each fight with the nerve you have left. In the arena it is full.

[b]What is not people[/b]
The further along the road, the likelier it is that something is wrong with a place, most of all for someone who wants the truth. What waits there is not a person. It feels no fear, never yields and costs you nerve to face. Each kind breaks the usual rules in its own way, and the stop tells you how. Some fights are in the dark, which makes blows harder to place for anyone who needs to see.

[b]Harden or open[/b]
When your nerve has been put to the test, when you first beat something that is not a person, or when a place leaves a mark, you choose what it makes of you. Hardening raises pain tolerance and makes frights cost less, but nerve comes back slower. Harden three times and you forget what you wanted. Opening raises reflexes, lets you fight in the dark and teaches you more from each fight, but frights cost more.

[b]Moving[/b]
The number pad walks one square in any of eight directions, and 5 rests. Steps are not in the lists of moves. Walking into your opponent takes no time and opens your blows. The arrow keys move between the choices and Enter plays the lit one. The number keys above the letters play one directly. G goes through the lists of moves, and Space rests.

[b]Weapons and armor[/b]
Long, heavy or tip-heavy weapons hit harder but are slower and more tiring. Edges and points skid off metal. Blunt heads work through it. Faces, hands, feet and joints are never covered. Hard blows wear weapons and armor down, and a weapon can break. Everything is repaired after the bout.

[b]Read the room[/b]
Suggested offers a handful of moves. The other tabs list everything your body can do right now. Each move shows its odds, timing and fatigue costs. Movement can be interrupted even when the step itself is certain. Point at a move to compare its timing with your opponent’s. Point at a body diagram to see injuries, or click a region on your opponent to aim there.

[b]Control distance[/b]
At spear reach only the point can strike. At sword reach a sabre can also cut. In close quarters a spear uses its shaft. Step closer again to grapple. A rush crosses sword reach partway through. A thrust that lands during the rush hits harder. A heavy hit can halt the advance. A late thrust misses.

Brace your spear from two squares away or more, and it strikes by itself at whoever comes within two squares in front of you. A hit stops them where they are. It holds for 60 ticks, and you cannot turn or do anything else until then. Someone who gets beside you is past the point.

With 10 spear skill you can push someone off with the shaft when they are next to you. With 20 you can step back behind the point, so that anyone who follows walks onto it. Against a spear, advance carefully to reduce impact and accuracy, or knock the point aside from sword reach. Close while the other fighter recovers.

[b]Choose where to strike[/b]
Quick attacks find a specific spot within a broad region. Open Strike, choose a body part, then a smaller spot on it, such as the wrist or index finger. Precision costs time. A pinned hand is easier to bite. Inspect either fighter to read the tissue damage and lasting effects.

[b]Read the injury[/b]
Inspect either fighter for grip, pushing strength, support and feeling. A hand that cannot hold a blade can still leave you a working elbow in a clinch. Repeated cuts pass through damaged tissue more easily. Maces transmit force to bone. Strikes wear through torso padding.

Under Grapple, use a second empty hand to improve a hold. Both arms tire until you free a hand or release the hold. If both legs fail you can still fight from the floor.

[b]Watch the timing[/b]
Each move shows its current chance of success, how long it takes to act and how long you need to recover. A faster move can interrupt a slower one. If two moves land together, the one begun first takes priority. Raising your guard makes your opponent more likely to miss.

[b]Managing fatigue[/b]
Higher numbers mean more fatigue. Body fatigue affects every attack. Local fatigue affects the limb doing the work. The move card shows current force and odds, plus the fatigue you spend after the attempt. These costs apply even on a miss. The chance already includes the penalty. Force changes the severity of a hit, including whether a joint tears.

The first 12 points of body fatigue and 15 in a limb have no penalty. After that, tired moves slow down, lose accuracy and strike with less force. A worn arm can lose its grip at 96. An idle limb recovers faster than your body, so switch hands under Gear or attack with another limb. Catch breath restores up to 32 overall and 40 in each limb. It takes 48 ticks and does not stop bleeding.

[b]Blood loss[/b]
The card names the fastest bleeding wound and shows total loss from all wounds. The blackout estimate uses the current total loss rate. New wounds change the estimate. External bleeding leaves blood on the boards.

Every ten points of blood lost add twenty percent to body and limb fatigue costs, including the strain of holding on. At half blood, effort costs twice as much. Move costs already include this. Rest will not replace blood.

[b]Joint locks[/b]
There are four locks. They take 45 grappling skill. Catch a leg from a clinch to take your opponent down, or trap a leg on the floor. Choose a kneebar or a quicker ankle lock. A ruined leg rules out kicks and standing throws. A lost grip weakens shoves and throws. Without a usable arm you cannot drive someone into the post. In a clinch, grab an arm for a standing elbow lock. On the floor the same joint attack is called an armbar. On top, trap an arm against the floor. Underneath, break the pin first. Look under Grapple for the lock. With at least 72% force a successful lock tears a fresh ligament. A weaker attempt strains it, making another attempt more dangerous.

[b]Weapon skill and trained attacks[/b]
Skill with a weapon adds up to 20 points of accuracy, 25 percent speed and 25 percent force. It also opens new ways to attack, listed on the Skills page. Most can be aimed like a plain blow. Some appear only at the right moment: a stop hit while a blow is coming, a renewed attack after yours was stopped, a disengage against a raised guard, and a bind and strike after your own parry. A beat gets through a parry. A feint does no harm. If it works, they flinch, lose their guard and lose 42 to 52 ticks, which is time for a slow, heavy blow. It works more often against someone less skilled, and less often each time. A stop hit that does not hurt enough leaves you to take the blow. Leg catches, pins, throws and joint locks take grappling skill.

Training takes days, not silver. A win gives three days and a loss one. The higher a rating or skill is, the less a day adds. Ratings have no maximum, but past 95 each point helps a little less.

Skills also grow from what you do in a fight, by up to 8 for each weapon and for grappling. Blows that land teach more than misses, and so do long shots and better opponents. New attacks open by themselves. A few need skill with two weapons.

[b]Off balance[/b]
Losing balance costs time. Shoves, kicks, mace blows, concussions, feints, beats, a parried attack and a badly missed heavy swing all do it. Whatever the fighter was doing, or was about to do, comes that many ticks later, and the log says how many. Someone already off balance only loses the difference, and someone who has just recovered loses half. Accuracy does not change.

[b]Where a blow lands[/b]
Every blow travels. Skill, fatigue, balance, wounds and light decide how far it may stray from your mark, and it lands on the first thing it meets. Small parts are hard to hit because they are small. A swing comes across from the side your weapon is on, so the near arm can catch a cut meant for the chest, and a raised arm takes blows meant for the face. The card shows the chance of hitting the part you aimed at. Point at it to see what else it may land on. A blow that strays has less force.

[b]Falls and locks[/b]
A throw hurts by the weight that comes down and how far it falls. Heavy fighters and heavy armor fall hardest, and take more effort to lift. A lock is leverage against a joint. A strong, supple limb holds some of it back, and a tired one does not.

[b]Two opponents[/b]
The second one walks on squares of their own and strikes when they reach you. Keep the one you face between you and them. Walk toward the other to turn and face them, when the first is not in the middle of a move.

[b]Moving targets[/b]
An attack does not stop because its target moved. The attacker follows one square, or turns, and the blow still comes, but strays much more and has less force. Weapon skill lowers the cost. Only someone two squares beyond reach is safe. If their step is already on its way, the odds on the card include this and the card says "They move first."

[b]Bodies in motion[/b]
Fighters keep some of their pace after a step or a rush. Pace adds force to a blow, makes turning back slow, and makes it harder to parry. Pull someone the way they are already going and a throw is easier. Every blow, miss, shove and throw is worked out with two jointed bodies that have weight, muscles and feet that grip. Someone pushed too hard steps to stay up, and falls if their feet cannot catch up. Tired, hurt or light fighters fall sooner. So does anyone standing in blood. A heavy miss can drag you past your target, off your feet or into a wall. An arm lifted for a heavy swing leaves that side bare. Press V to watch the last exchange from the side.

[b]Heart and lungs[/b]
The pulse rises with effort, pain and lost blood. A fast heart empties wounds sooner, and falling pressure slows them again. A punctured lung or a racing pulse leaves you short of breath, which weakens every muscle. Inspect a body to see both.

[b]Energy and muscles[/b]
Every blow runs on one budget. Your muscles do the work, part of it reaches the weapon, and the rest is lost in moving your own body. What the blow carries cuts, breaks, dents armor or pushes them back. If it misses, you have to stop it yourself. Pain, blood lost and overall fatigue are the numbers beside each body. Higher is worse. At 100% pain or 65% blood lost a fighter passes out. Arms, legs and the torso also tire on their own, and darken from the top. A swing starts in the legs and turns through the torso, so when those are spent it is weaker and slower, even with a fresh arm.

[b]Where your weapon is[/b]
A swing leaves the weapon on the other side of the body. A blow that starts from there flows on and is quicker. A backswing is slower. The side a weapon has just left is open to attack. A light weapon struggles to parry a heavy one. A swing that misses can bite into a post.

[b]Left and right[/b]
Everyone has a stronger hand. A weapon in the other one is much slower, weaker and less accurate, and only half your skill counts. A fist or a grab from that side suffers less. Ruin the hand someone fights with and they are half the fighter. A shield sits on the weaker arm.

[b]Ground and wounds[/b]
Blood and dropped weapons make bad footing. A bad leg makes steps toward that side slow and leaves you easier to move. Hurt ribs make heavy effort painful. Blood from the brow blinds one eye until you rest, and anyone on a blind side counts as beside you. A broken stool leaves a leg you can fight with.

[b]Style and target[/b]
Click a part of your opponent's body in the corner, or press T, and the suggested moves go for that part. Click it again to clear it. It also clears once that part is ruined. If nothing good reaches it, the cards stay general.
The style sets what kind of moves you are shown. Press brings heavy and running attacks. Counter brings parries, feints and precise cuts. Grapple brings holds, throws and locks. Dirty brings bites, kicks, ash and the post. Balanced mixes everything. When a blow is coming, one card can be a defense, except in Press.

[b]Wrestling an armed fighter[/b]
Getting hold of someone with a weapon is hard. A ready weapon costs you up to 45 points of chance, and an armed fighter who is busy, recovering or off balance up to 25. Grappling skill cancels that. Grip and strength add to it. If you reach for a ready weapon and miss, you are left open. Holding the arm with the weapon removes the danger. Inspect a fighter to see their skill.

[b]Wrestling[/b]
Open Grapple to see the holds and throws possible right now. Keep a hand free. Rush into a clinch, grab an arm and pull your opponent off balance or step to the flank. A hip throw keeps your hold. A shoulder throw hits harder. A failed sacrifice throw puts you underneath. Brace when a takedown is coming.

On top, choose Stand up and disengage. This releases your grips and pin. An opposing grip can stop you. The other fighter stays down until they stand on their own. Neither fighter can stand with both legs disabled. Underneath, bridge out of a pin and slide your hips free before rolling on top. A pin restricts actions until you break it or it expires. The opponent can still fight back.

[b]Fight up close[/b]
Rush inside a swing, pin an arm and bite the hand to force a drop. A bite only sometimes does that, less often against a strong grip, and teeth need bare flesh. Mail covers the torso and upper arms. Plate leaves only the face. Break a grip before retreating. Step back from a clinch to give your blade room to swing.

[b]Use the surroundings[/b]
Open the Arena or Tavern tab. Fling ash to blind your opponent or throw the stool to drive them away. Shove them against a post twice to hurt their head. Under Gear, use a free hand to pick up a weapon.

[b]Know your opponent[/b]
Every career brings different opponents. Each has a favorite target, a habit and a breaking point. The arena page describes them, and so does pointing at their body in a fight. Some yield when badly hurt. Accept, and the bout ends with the full purse. Attack or give no answer, and they fight on with less pain, less fatigue and slower bleeding. Win after that and the crowd adds a quarter to the purse. Not every plea is honest.

[b]Win the duel[/b]
A fighter can collapse from pain, blood loss, severe head or chest trauma, or losing the ability to breathe. Losing both legs forces the fight to the floor. Wounds persist. All bleeding continues throughout the duel, even during rest. Tired arms slow down and can lose their grip. Rest or change hands. The default view shows exact odds and enemy timing. You can still choose any available move."""
