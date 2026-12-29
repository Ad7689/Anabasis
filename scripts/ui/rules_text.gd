extends RefCounted

const TEXT := """[b]You wear teal. Your opponent wears red.[/b]
In the arena, collect your purse after each bout to save your result. Shop for gear or train between fights. Win eight bouts to become champion. Practice fights are separate. You start at the bottom. Your class stays with you even if you change weapons. In practice, select New duel to change builds. For a consistent opening, turn off the option to vary Orra’s opening. Tap either fighter’s name to inspect injuries and fatigue. Time only passes when you choose a move. Go back undoes your last move and everything that followed it, even after victory or defeat. Trying the same move again uses a fresh roll. Repeat to undo earlier moves. Starting another duel clears this history.

[b]Read the room[/b]
Openings suggests a handful of moves. Each move shows its odds, timing and fatigue costs. Movement can be interrupted even when the step itself is certain. Tap either fighter for the underlying injuries.

[b]Control distance[/b]
At spear reach only the point can strike. At sword reach a sabre can also cut. In close quarters a spear uses its shaft. Step closer again to grapple. A rush crosses sword reach partway through. A thrust that lands during the rush hits harder. A heavy hit can halt the advance. A late thrust misses.

Brace the spear to hold the point for a short time. You spend effort even if nobody comes. Against a spear, advance carefully to reduce impact and accuracy, or knock the point aside from sword reach. Close while the other fighter recovers.

[b]Choose where to strike[/b]
Quick attacks find a specific spot within a broad region. Choose Aim to target a smaller part, such as the wrist or index finger. Precision costs time and accuracy. A pinned hand is easier to bite. Inspect either fighter to read the tissue damage and lasting effects.

[b]Read the injury[/b]
Tap either name for grip, pushing strength, support and feeling. A hand that cannot hold a blade can still leave you a working elbow in a clinch. Repeated cuts pass through damaged tissue more easily. Maces transmit force to bone. Strikes wear through torso padding.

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
Every class can try all four locks. Wrestlers work faster and tire less. Catch a leg from a clinch to take your opponent down, or trap a leg on the floor. Choose a kneebar or a quicker ankle lock. A ruined leg rules out kicks and standing throws. A lost grip weakens shoves and throws. Without a usable arm you cannot drive someone into the post. In a clinch, grab an arm for a standing elbow lock. On the floor the same joint attack is called an armbar. On top, trap an arm against the floor. Underneath, break the pin first. Look under Grapple for the lock. With at least 72% force a successful lock tears a fresh ligament. A weaker attempt strains it, making another attempt more dangerous.

[b]Wrestling[/b]
Tap Grapple to see the holds and throws possible right now. Keep a hand free. Rush into a clinch, grab an arm and pull your opponent off balance or step to the flank. A hip throw keeps your hold. A shoulder throw hits harder. A failed sacrifice throw puts you underneath. Brace when a takedown is coming.

On top, choose Stand up and disengage. This releases your grips and pin. An opposing grip can stop you. The other fighter stays down until they stand on their own. Neither fighter can stand with both legs disabled. Underneath, bridge out of a pin and slide your hips free before rolling on top. A pin restricts actions until you break it or it expires. The opponent can still fight back.

[b]Fight up close[/b]
Rush inside a swing, pin an arm and bite the hand to force a drop. Break a grip before retreating. Step back from a clinch to give your blade room to swing.

[b]Use the surroundings[/b]
Choose All moves, then Arena or Tavern. Fling ash to blind your opponent or throw the stool to drive her away. Shove her against a post twice to hurt her head. Under Gear, use a free hand to pick up a weapon.

[b]Win the duel[/b]
A fighter can collapse from pain, blood loss, severe head or chest trauma, or losing the ability to breathe. Losing both legs forces the fight to the floor. Wounds persist. All bleeding continues throughout the duel, even during rest. Tired arms slow down and can lose their grip. Rest or change hands. The default view shows exact odds and enemy timing. You can still choose any available move."""
