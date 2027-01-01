# Rafters • The Cinder Ring · Development handoff

29 December 2026 · Version 25 · [Play the private demo](https://rafters-duel-7nb2.paperyzinnia64.chatgpt.site) · [Project Space](https://chatgpt.com/space/page_6b3367a0d98c819195bae300703a7c7e)

## Resume here

### The road · the roguelike

The title offers two modes: **the road** and **the arena**. A run on the road is one life. Four questions (origin, teacher, what went wrong, what you want) with three random answers each make the fighter and a cast of people who can turn up later. Eight stops run left to right with two or three paths at each. Fights, people and towns fill them, and the motive decides who stands at the end. Every life ends in a short written account of what happened.

- `scripts/tales.gd` holds the stories as tables: answers, events, endings. Add an event there and nothing else has to change. The header lists what an option may do.
- `scripts/journey.gd` holds the rules. A run is one dictionary, and `run.phase` says what the player is looking at. It draws nothing.
- `scripts/ui/road_screen.gd` shows it and `scripts/ui/road_art.gd` draws the map. Towns borrow the shop, school and smith pages of `camp_screen.gd`.
- Events that depend on the past (`when`) are preferred, so that a run refers back to itself.
- Losing once leaves you for dead with one rating 7 lower, half the silver, less nerve and every wound but the worst. Losing twice ends the life. Nothing carries over between lives.
- There is no twist halfway. Stories stay straightforward.
- `scripts/scars.gd` decides which wounds last. A serious one goes into the next fight at part strength, has to be mended in a town within five days, or sets badly for good and costs a rating.
- `scripts/nerve.gd` holds nerve for every fight on squares. Both fighters have it. At 0 a fighter is tested once and cracks or rises. It never picks a move. The road carries it between fights. The arena starts full.
- Town days are shared between training, mending and settling.
- Growth: `_lesson` in `scripts/square_duel.gd` counts what each action teaches, and `Career.learn` turns it into skill after the fight, in the arena and on the road. Ratings have no cap, a day adds less the higher they are, and `stat` flattens anything past 95. Sabre and dagger have ten more trained attacks in `scripts/fencing.gd`, one of which needs both. Nobody picks attacks: they open with skill.
- Strangeness: `scripts/others.gd` has four kinds that are not people (too many elbows, hollow, no eyes, drowned). Each is a generated opponent with a few physical facts changed through hooks in `square_duel.gd`. They feel no fear, never yield, and only the road brings them. Column odds are `WRONG` and the motive scales them with `PULL`. Most opponents stay people, as the creator asked.
- Harden or open: `run.mark` leads to the phase "mark" after a nerve test, a first inhuman win or an event with "mark". Hardening dulls nerve both ways and at `NUMB` loses the motive. Opening sharpens frights, teaches more and lets you fight in the dark (`bout.dark`). Some options need it.
- The fourth motive, the truth, ends at a door kept by something that is not a person. Nothing explains what is behind it.
- All four planned stages of the roguelike are built.

### Godot port

The Godot port plays version 25 and is checked against the JavaScript with tests/run_all.sh.

- Fight screen: the creator found earlier versions far too busy, so keep it spare. The arena is at the top left, with natural ground and no visible grid or markers. A small body in each top corner shows the state without bars: injured parts turn orange, then red, and are crossed out once ruined, tired limbs darken from the top, whole-body fatigue is a number beside the body, and blood loss turns the body pale with a pool at its feet. Pointing at a body gives the numbers. Moves sit under the arena (four suggestions, More moves (E) opens every legal move). The combat log takes the whole right side, which the creator is trying out. The full log (L), inspecting bodies, exact numbers, rules and withdrawing are in the menu (Esc). Show the creator a screenshot before large visual changes. Each range band is one 16 pixel tile between the fighters. The duel keeps each fighter’s tile in feet and moves only whoever acted. No rule reads it, so results still match the JavaScript.

The player’s suggestions come from scripts/offers.gd, not directly from picks(), which opponents still use. It keeps picks() as the base, puts a move that uses a current opening first (with the reason on the card), sets recently used moves back, and gives the last card to an answer or a heavy gamble. Forcing a fixed job on every card was tried and made simulated players lose more often.
- Real squares (scripts/square_duel.gd, on by default, with a check box on the arena and practice pages): bumping over the original rules did not feel solid, because the same key could step, swing over empty ground or throw ash. Here fighters stand on real tiles. One key is one square: into her opens the blows (it attacked in the bump version), into an open square steps, into anything solid does nothing and takes no time. Reach is one square, two for a spear or a sabre lunge. A blow misses if its target has left the square or got to the attacker's side. Fighters turn when they commit, so position gives the flank. Shoves push a square, or into the wall, posts and stool. Opponents use the same planner as the player. Wounds, effort and holds still come from duel.gd, which is unchanged and still matches the original. Drills and two opponents stay on the original rules for now.
- Growth is weapon skill. Classes, backgrounds, the 20 automatic techniques, picks, vows and retraining were tried and removed at the creator’s request (copy in reference/old_builds.zip). A new fighter is a weapon, a body with 4 points of 5, and 4 points of 10 to share among seven skills, at most 30 in one. The Skills page shows what each skill has opened and what comes next, and the Body page trains ratings. Both cost days. Older saves are converted and get two days back for every extra pick or vow. The original rules in duel.gd still contain classes for the parity tests, but nothing in the game offers them. Opponents have their own weapon and grappling skill and a manner of fighting (career.gd).
- Sound: none for now, at the user's request. A first version with effects from their Lich's Lair project is kept in reference/sounds.zip. Its bone_crunch.mp3 came from an online video clip, so check its rights before any release.
- Weapon and armor physics (scripts/arms.gd, used by square_duel.gd): fights on squares only. A swing shares its work between arm and weapon by how hard each is to turn, so length, weight and balance set time, effort and force. Five materials (steel, iron, bronze, obsidian, bone) differ in density, hardness, toughness and edge. A blow meets metal, padding, then flesh: edges skid off plate and arrive as a knock, points may find a gap (more often in a hold or from her side), blunt heads pass their shock through and delay her. Plate covers skull, neck, torso, upper arms, forearms, thighs and lower legs, never face, hands, feet or joints. A bare elbow or fist does little to it. Armor, shield and weapon weight count toward body mass: harder to throw, worse falls, slower steps and rising. Long weapons need clear squares either side. Edges dull, weapons chip and break, plates dent, and everything is repaired after the bout. The smith's rack changes after each bout. Measured against an equal opponent with a sabre, 60 to 77 fights each: spear 62% (70% against plate), mace 50% (40%), sabre 36% (51%), hatchet 38%.
- Weapon skill and fencing (scripts/fencing.gd, squares only): skill 0 to 100 per weapon, bare hands and grappling. At 100 a strike has +20 accuracy, 25% fewer ticks and 25% more force. Ten forms (stop hit, beat, disengage, draw cut, running attack, feint, renewed attack, back edge, bind and strike, hilt first) open by weapon and skill. A form is a variant of a plain attack (m.form), so aiming, wounds and armor work unchanged. Situational forms are only listed when they apply. Leg catches, pins, throws and locks need grappling skill. Opponents have skill 10 to 75 up the ladder and use the same forms. Practice fighters choose one of five levels for everything. Grappling skill also adds the same accuracy, speed and force to holds and throws, and gates count only trained skill.
- Training costs days, not silver: three after a win, one after a loss, two to begin with. A day adds 6 down to 1 to a body rating, or 8, 5 or 3 to a skill. Skill trees, keystones and handedness are designed in outline only and on hold.
- The Strike and Aim tabs are one: choose a part, optionally an exact spot, then the blow by name.
- Full control only: after trying bump attacks (one key closes in or attacks, a planner picks the blow), the creator chose to have every move picked by hand, for now. The number pad walks (the creator asked for plain steps to be on movement keys only, so they are in no list or card); walking into her opens the Strike list and costs nothing. The bump screen is kept in reference/bump_controls.zip. scripts/tactics.gd stays, because opponents on squares use it; its bumps(), goal_for() and skip() are only used by the old screen and tests.
- Opponents are "they", never "she": the creator wants gender open. duel.gd keeps the old wording behind Duel.vintage, which only the parity check sets.
- Off balance (squares only): the creator wants lost balance to cost ticks and feints to set up big attacks. square_duel.gd turns every change of "open" into time in _reel(): 35% of the original window is added to whatever the fighter is doing or about to do, the log says how much, and accuracy is untouched. Overlapping losses do not add up, and someone who has just recovered loses half, so nobody is locked in place. A feint (m.k "feint") does no harm, drops the guard and costs 42 to 52 ticks, 15 points less likely each time it has worked.
- Moving targets (squares only): the creator found it unsatisfying when a committed move simply fizzled because the target had left. The attacker now follows one square or turns (_follow in square_duel.gd) and rolls with FOLLOW points less chance and 85% force, for both fighters. A known step is counted in the card's odds. Rushes make up ground, and other stale moves say what changed.
- Bodies in motion (squares only, square_duel.gd "Bodies in motion" and "Where the weapon is"): fighters keep pace() between actions (STEP, RUSH, COAST) and resist it with steady(). _feel() applies all of it to a move's time and chance, so cards stay honest. _carried() sends misses on: clipped parts, posts, stumbles. _drive() and _heave() move people. lies() and flow() track which side a swing ended on. slick() and dropped items make steps risky, limp() and blind_side() come from wounds. A broken stool leaves a "stool leg", which uses mace skill.
- The switch between rule sets is gone. Everything playable uses squares, drills and two opponents included. duel.gd alone is only run by the reference tests.
- Simulated bodies (squares only): scripts/skeleton.gd moves 16 weights per body with rigid bones, muscles that tire and are slower the faster they shorten, a sense of balance that takes recovery steps, and boots that grip or slip. scripts/stances.gd holds the poses the muscles aim for. scripts/motion.gd runs the experiments and keeps the answers: swing()/ratio() for the force and time of a blow against an ordinary fighter with the plain weapon, miss(), knock(), give() for parries, throw() over 8 tries from badly to well executed, and play() for the side view (scripts/ui/replay.gd, V or Menu). body() in square_duel.gd turns a fighter into one of these bodies. Answers are deterministic, so cards and undo stay honest. Set Motion.alone when running many fights side by side. Still plain rules: grips, holds and locks (leverage()), bites, thrown stools, whether a blow meets its mark (swings.gd), and wounds.
- Heart and lungs (squares only): _breathe() keeps a.pulse and a.air. flow_of_blood() scales loss(), and air scales muscle strength in body().
- One energy budget (square_duel.gd "One energy budget"): work() is what the muscles spend and fatigue follows it, blow() is what the weapon carries, in joules. Damage, _drive(), carry(), outweighed() and _momentum() all read blow(). Overall fatigue is a.fat. Muscle fatigue is a.load, with "ribs" as the torso; _tire() shares it out and body() weakens the muscles by it.
- Paths (scripts/swings.gd, square_duel.gd "The path of a blow"): the old odds are now m.control. spread() turns control into centimeters of stray, so that control% of plain thrusts at the torso would land. 100 fixed tries per aim are followed over a painted body map. m.chance is how many meet the target, and _lands() picks one of the same 100, so cards are exact. Zone and site come from where it lands. SMALL and PRY now only apply to bites, hooks and prying. Bites, thrown stools and a braced spear still roll on odds.
- Falls and locks: plunge() is weight times drop plus pace, over FALL joules per unit. leverage() is muscle work less what the limb resists, over JOINT.
- Mara (feet.flank) walks and strikes on squares through side_attack(). Turning swaps places, not positions.
- Suggestions (scripts/offers.gd): an opening or the plan first, then an answer to the opponent, another blow, a hold or throw and a gamble. Up to four cards, two across (six was tried and took too much room). Moves that would achieve nothing now are left out, so there can be fewer than four.
- Opponents (scripts/rivals.gd) are generated, not fixed, at the creator’s request. generate(seed, bout) makes name, title, frame, ratings, weapon, make, armor, shield, hand and skill, plus a habit (11), a temper (9) and an aim (8) that must suit the weapon and the bout. The career seed decides everyone, so a lost bout is retried against the same person and a new career brings new people. Difficulty follows the old ladder by bout (SKILL, RATING, PURSE, ARMOR). decide() runs before the usual planner: the habit wins 85% of the time, and memory lives in wits, so undo covers it. Moves "yield" and "accept" are handled in square_duel.gd commit(). A liar’s first plea is told apart by the weapon still in hand. Refusing restores 40 pain and fatigue, halves bleeding, ends old habits and adds a quarter to the purse. D.LADDER remains only for the reference tests.
- Braced spears (squares only): the creator found bracing never worked and distance impossible to regain. "plant" now waits BRACED ticks and _run_onto() strikes anyone whose move _enters() its reach (steps, rushes, lunges, running attacks, following), before that move happens. A hit always stops them. Fencing.POLE adds Push off (shaft shove, skill 10) and Back behind the point (a back step that ends braced, skill 20).
- Handedness (squares only): build.hand is 0 right or 1 left. main_arm() and off_arm() replace fixed arms, and the shield follows off_arm(). OFF_ARMED and OFF_EMPTY set what the weaker hand costs. Tavra and Isel are left-handed (Career.LEFT_HANDED).
- Small targets (squares only): the creator found disarms too easy and bites through armor senseless. Hands cost 14 more points and the head 6 (SMALL), exact spots 1.6 times the original penalty (EXACT), and skill halves both. Prying a weapon loose costs 30 (PRY). A bitten hand drops its weapon about 25% of the time (LET_GO, less grip) instead of always. Bites anywhere but the hand do 1.3 times the original harm, not 3 (TEETH), because one bite used to ruin an arm and drop the weapon. Bites need bare flesh: bare() in square_duel.gd.
- Runs are not kept (creator’s request): Career.path is empty, so save() does nothing and main.gd never loads. The code stays for a bigger game. The area under the ring has a fixed height (BELOW), so the ring never changes size. Arrow keys light a card and Enter plays it; the number pad walks, told apart by physical key when Num Lock is off.
- Suggestion settings: a style (saved in play_style.cfg) and a body part picked by clicking the opponent's body or T. The creator had the goal menu replaced by this. offers.gd WAYS lists each style's own kinds of move, so styles share as few cards as possible; SPOTS are the exact spots Counter and Dirty pick when a part is chosen. concerns() says which moves go for a part. GOALS in tactics.gd remain for the planner and opponents.
- Grappling the armed (squares only): grappling() is a value from 0 to 1, from grappling skill, grip and strength. danger() takes up to 45 points off grabs and takedowns against a ready weapon, 25 against an armed fighter who is busy, 10 against bare hands, scaled by missing skill. Missing a ready weapon leaves you open. The creator wants an unarmed novice to struggle against a weapon.
- Pace: the creator wants fights fast, violent and idiosyncratic. On squares, VIOLENCE triples every wound, EFFORT halves tiredness and PAIN (0.5) makes pain lag behind damage so that fights end in varied ways and not mostly by pain. Simulated fights fell from about 30 turns to about 18. Four times the damage saved nothing more; the rest is misses, footwork and grappling. The original rules are unchanged.
- Art: 16 pixel sprites with dark outlines, in the style of the creator's own game Lich's Lair. All text uses the built-in pixel font at four sizes. Menus and fights fill the same area of the window.
- Tired grips: a hand at 96 fatigue lets go at once, so the card shows Slips when a grip would not hold. The creator has asked for a reduced chance instead, never zero, shown honestly in the odds. That existed only in the Living ring.
- Living ring: a second version with animated turns, mid-move reactions, jolts, a rail and opponent temperaments. The creator tried both, preferred the original and had it removed on 29 December 2026. reference/living_ring.zip holds the whole project code from just before.

### 25 · The Cinder Ring

This is now an arena career game. Start with one of four fixed classes, physiques and loadouts. The Brawler starts unarmed with 32 silver. Others start with 20 silver and a class weapon. The career screens are Arena, Shop, Train and Record. The previous freeform duel, drills and matchup laboratory live under Practice and sandbox. Keep those separate from progression.

Defeat eight generated opponents to win the crown. Each preview shows the opponent, weight, gear, purse and a scouting note. Later bouts add training, armor and stronger physical ratings. Champions face repeating title challengers with improved attributes up to a cap. Individual matchups can still be easier or harder for a given build. Full health and equipment reset at each start. There is no persistent wound care or gear damage yet.

Collecting the purse commits a result and clears undo. A win advances one place and pays 22 to 100 silver during the initial climb. A loss pays 6 and retries the same place. A confirmed withdrawal counts as a loss without pay. Shop purchases are permanent and auto-equipped. Equip owned items for free. Eight training options raise physical ratings, by less the higher they are.

The green chance already accounts for fatigue. Keep numerical costs, recovery time and force visible by default. The user removed the separate fatigue deduction line and yellow tips. Combat and wound narration remain detailed. The Go back button can still reroll a turn before collection.

Career data saves after choosing a fighter, buying gear, training, withdrawing or collecting. Browser storage key rafters.arena.1 is local to the current browser and origin. Refreshing during combat returns to the last saved camp. There is one slot, no cloud sync and no mid-bout checkpoint. Retire fighter under Record resets it with confirmation. Keep stock and lesson indices stable or migrate old saves. For offline play use --export and open the same HTML path again. Local file storage support varies by browser.

The arenaFight value is separate from sandbox selection. start(false, matchFor(career)) copies equipment and body data into the existing combat engine. No new outcome calculation. The arena drawing uses the same top-down geometry. The record tracks results and causes, while detailed fight logs last only for the current bout.

Next test the economy after the first three wins. Compare spending early on a shield, saving for mail or improving reflexes. Check champion difficulty manually and watch for excessive grinding.

Each checkpoint includes earlier changes. The live link tracks the latest deployment. Run the matching Python file for this exact snapshot. Use --test for the full suite. Packaging checks use one seed per class and weapon pair plus focused regressions. Values are game tuning assumptions. Earlier playtest notes below describe the version 13 baseline where superseded.

### 14 · Physical builds

Open either build in setup. custom.js stores eleven measurements and ratings with four presets and randomized variations. Normal bouts copy settings so editing a later build cannot change a resumed fight. Reflexes, coordination, flexibility against locks, pain tolerance on wounds and both kinds of endurance enter the combat calculations. Size, strength and grip are inputs for the next checkpoint. Practice scenarios keep baseline bodies.

### 15 · Weight and leverage

Compare a wiry fighter and a powerful fighter. Inspect pin versus trip chances. In custom.js, contest uses bounded differences in grip, body mass and strength adjusted by lean mass. Trips and sacrifice throws depend less on size. Lifting a larger opponent costs more stamina. Grip reduces strain during sustained holds and spear bracing. Physical power can exceed 100 percent before contact limits. Existing support and injury requirements still apply.

### 16 · Weapon construction

Open a build with a weapon selected. Compare long thick and short light versions of the same weapon. custom.js derives centimeters, grams, relative inertia, impact and edge from the template, thickness, balance and metal. Inertia affects limb strain and timing. Height and length modify accuracy at the outer edge of existing distance bands. Material values are illustrative. No edge wear yet. loose parallels floor so a dropped weapon keeps construction on pickup and undo. Identical weapon types are picked up in drop order.

### 17 · Backgrounds and practice

Choose a background and one independent practice discipline per fighter. A court guard with blade practice has two levels with a sabre but receives neither bonus when kicking. The move uses the current weapon. Each level shortens preparation by six percent and adds four to contested base accuracy up to 99. The old class perks remain separate. No persistent experience gain in this prototype.

### 18 · Matchup laboratory

Orra has every weapon and an optional class. Save three pairs in local browser storage. Swap exchanges bodies, gear settings, experience and classes. A player requires a class so unclassed Orra defaults to Duelist on exchange. The laboratory in lab.js uses the combat engine with fixed seeds and restores the live duel including its random stream. Compare 5, 20 or 50 trials by winner, ticks, ending and blood remaining. The seeded opening favors a specific first action for Orra. Treat results as comparisons under that policy, not player win probabilities.

### 19 · Armor and shields

Select protection under each build. Mail or plate over the coat reduces impact and wears by region. Broad arm and leg attacks use upper limb coverage. Aimed strikes use explicit sites. Only an aimed skull hit receives helmet protection in this pass. A raised shield intercepts upper body strikes outside the clinch, takes wear and tires the left arm. Look under Footwork to raise it or Gear to discard it permanently. Armor and shields add effort. Test gaps and repeated hits. Armor models attenuation, without deflection angles or separate broken pieces.

### 20 · Active defenses

With a sabre against another sabre, watch Footwork during a heavy swing. defense.js offers a parry with a free weapon or a sidestep on two sound legs only when it can finish before impact. Success counters that attack number and opens the attacker or grants the flank. Failure briefly exposes the defender. Both moves spend effort. Guided drills stay fixed. Check very short windows, ties, and interaction with shields.

### 21 · Weapon binds

At shared weapon reach within two bands, use Gear to bind. A parry gives a short advantage. The involved weapons become unavailable for ordinary strikes. Withdraw, contest grip to disarm, press inside or use the free side. Holding adds strain. Separation, a grapple, loss of function or the 70 tick limit ends the connection. One weapon pair per duel. Watch the status line and compare the same sequence after undo.

### 22 · Two opponents

Select Fight two opponents before entering. Mara starts in purple at the side. While facing either fighter, watch the other attack timer. Turn during a recovery window outside holds and binds. The focused fighter uses the full duel system. The other uses a simplified 82 tick flank attack, with independent wounds, blood and fatigue. A switch puts the new target at close quarters. Defeating one shifts focus to the survivor. Go back restores both opponents and leaves the random stream running. The laboratory still simulates pairs only.

The side attack uses the normal contact and wound model but simplifies positioning, weapon handling and defense. No free movement, simultaneous multi-person grappling or team commands yet. In crowd.js test focus changes during bleeding, hold release, shield wear and the last opponent falling. Protect guided drills when changing ordinary bouts. Source modules load in index.html order. Python packages the browser code and tests.

Version 22 also applies armor to the actual anatomical site rolled on a broad attack, including the skull. Timed defenses check their preparation window once. A regression exercises a parry arriving one tick before impact. Turning carries a 45 tick cooldown. For an exact replay use a specific Python checkpoint. For continued development start from version 25, which includes the fixes to earlier stages.

### 23 · Compact actions (display defaults superseded by version 24)

The standard move card shows the action, numerical chance and ticks to act. The Move details checkbox beside Hide odds reveals tactical suggestions, training, recovery time and fatigue information. It redraws only the cards and spends no time. Keep the incoming threat and the complete fight narration intact. In index.html, drawActions renders the current move list. Standing and disengagement use the ordinary Grapple cards when legal. Keep the normal ranking and avoid a permanent shortcut.

### 24 · Numerical move details (penalty display superseded in version 25)

Move details starts checked. Show the action, chance, time to act, recovery, fatigue costs, force and relevant numerical modifiers. Remove the yellow tactical tips, training badges and explanatory captions from both card modes. Keep class effects, incoming threats, fight log and wound narration unchanged. Unchecking Move details still gives a compact view.

The green chance already includes the fatigue penalty. For example, fatigue takes 89% down to 80% on a double punch. The 9 points come from current body and limb strain. Body fatigue +9 is a separate cost paid on the attempt. For two punches, use the more tired arm. In anatomy.js the aimed chance floor now limits the displayed deduction as well. This changes the explanation only. At resolution combat still checks current conditions.

Next playtest — Check the numerical layout on a phone while fatigued and grappled.

## What to preserve

Rafters is the working title of an original dark fantasy game. The arena career and tavern practice mode test whether an intricate simulation can feel like reading a vivid fight and deciding what happens next. The player wants the pleasure of discovering a peculiar opportunity, acting on it, and seeing a lasting consequence.

The combat direction has been playtested by the creator over several iterations. Preserve the pixel art (in Godot the creator wants the Dwarf Fortress view: textured ground from above, with small shaded sprites that stand upright and face the viewer), phone-friendly vertical flow, readable fight log, full anatomical names and plain language. Never reduce left and right to initials in player-facing text. Descriptions may be graphic. Favor a concrete physical event followed by its practical effect. Avoid repeating the same sentence three ways. Keep individual fingers because they change grips. Each foot is one target.

Keep the complete legal move list accessible. Rank a small selection by likely success, timing and consequence. Include unusual setups alongside obvious attacks. Let players inspect the situation without spending time. A class should change efficiency and available opportunities while leaving basic human actions widely available.

## Design principle • Develop judgment

The player should be able to read a complicated situation and make a good decision by intuition. When someone rushes a spear, the thought should be “I can hold my ground.” When a bleeding opponent struggles to stand, giving ground should make sense. The model needs to reward these expectations reliably enough for players to develop judgment. Unexpected results should have discoverable causes.

Three layers guide the interface.

1. **Perception.** Use the concise version 8 combat wording, including the exact incoming action and countdown. Keep the detailed wound narration. The creator reverted the descriptive version 9 interface after playtesting.
2. **Choices.** Recommend four to six legal actions in plain language. Preserve unusual maneuvers and the full lists. Do not demand input for every small adjustment. Pause when a player decision matters.
3. **Inspection.** Show odds, action and recovery time, fatigue and force by default. Keep yellow tip text off the cards. Tap a name for detailed anatomy. Hiding odds is optional and costs no time.

Use the same philosophy for a future company. A split between two groups around the campfire can reveal changing loyalties or a disputed funeral custom without requiring the player to tend a relationship matrix.

## Where this is going

- **Dwarf Fortress** inspired local anatomy, surprising consequences and stories that the player discovers in the simulation.
- **Mount & Blade** inspired a future career as a wandering fighter, a recruitable company, equipment, factions, travel, war and a changing balance of power.
- **Kenshi** inspired a harsh world where the player starts as nobody special, losing a fight is part of the story, and injuries and hard-won skill shape who a fighter becomes.
- Path of Achra and Caves of Qud, for controls: very simple input, with the depth in the build and in what the engine makes of it. Player builds should be a large part of choice.
- **Caves of Qud** inspired exploration, unusual combinations and a world with its own history. Keep the setting original.
- For now everyone is human. Build strangeness through landscapes, ecologies, taboos, customs and institutions. The tone reference was unsettling guild advice for travelers between worlds. Specific cosmology, factions and world travel are open. Keep human motives and political structures legible enough to sustain a mercenary campaign.
- Combat comes first. A veteran who changes sword hands after a particular battle is the long-term narrative goal. No campaign systems are running in this demo.

## Quick start

On a phone use the private play link. Rafters_v25.html is a self-contained offline copy for a browser that runs local JavaScript. A file viewer may show source or disable scripts. On a computer with Python 3, place Rafters_v25.py in a folder and run one command at a time.

~~~sh
python3 Rafters_v25.py
python3 Rafters_v25.py --export
python3 Rafters_v25.py --source rafters-source
python3 Rafters_v25.py --test
~~~

The first opens a temporary offline page. Export writes a sibling HTML file and refuses to overwrite an existing one. Use a separate folder if you already downloaded the HTML. Source extraction requires a new directory. Tests require Node.js, tested with version 24. Playing has no Node.js requirement. The launcher uses the Python standard library. JavaScript runs the simulation and draws the game. No server, external art, network calls, telemetry, saves or accounts are needed for offline play.

The private site and offline bundle contain the same game at this revision. The site can change later. The Python file includes editable source and a test suite. If a download adds a suffix to its filename, rename the file or substitute its actual name in the commands.

## Go back and reroll

Tap Go back beside the fight information to undo one committed action and all intervening events, including the opponent’s responses, injuries, time, equipment changes, holds and fight log. This also works after victory or defeat. Repeat to revisit earlier choices in the same fight. New duels, rematches and reloads clear the history.

Keep the random stream advancing when undoing. A retry gets fresh rolls, so the same choice can succeed or fail. An action already underway at the restored moment remains committed. Inspecting a wound, switching tabs or changing odds visibility does not create a turn. To repeat a fixed starting sequence from its original seed, restart the drill or fixed opening.

## Reach playtests • Version 13

- **Hold the spear.** Orra rushes with a dagger. Compare bracing, thrusting at the torso, and waiting. With the seeded opening, bracing stops her, a quick torso thrust wounds her but leaves her close, and waiting gives her a clean approach.
- **Face the spear.** You have the dagger at sword reach. Compare a direct rush with a guarded advance or knocking the spear aside and then rushing. The drills isolate different moments of the engagement. They are not identical starting positions.
- **Free play.** Choose Orra’s weapon before a normal duel. Test losing distance while a spear wielder recovers. Compare the time to contact with the incoming attack countdown.

## Version 13 • Blood loss and joint locks

More practice fights → Fight a bleeding opponent starts with Orra losing 11 percent of her starting blood per 100 ticks from an arterial wound in the left thigh. Her hatchet still works. The card names the highest-rate wound and reports the combined rate. The blackout forecast assumes no further injury, uses the combined loss rate and assumes bleeding continues throughout the fight. A pool on the floor marks external bleeding at the fighter’s position. The fight log records worsening symptoms at 85, 65, 45 and 35 percent blood. This update preserves the existing bleeding rates, fatigue penalties and numeric display.

A standing elbow lock in the clinch and a ground armbar share the original armbar action. Their labels reflect position. The existing bonuses for leverage, grip and position still apply. The automated checks cover both names, ongoing minor blood loss, internal bleeding and blackout timing.

## Standing up independently

Start Practice an armbar as a Brawler. While on top open Grapple and choose Stand up and disengage. With a supporting leg and no opposing grip, the move is certain if uninterrupted. If held, it takes longer and the escape is contested. Failure leaves the fighter on top. Success breaks both grips and ends the pin at close quarters. The other fighter remains down and can act independently. A fighter with neither leg functional cannot stand, but can crawl with an available arm. Closing from standing over a downed opponent returns to a ground grapple.

## Playtest routes

1. Choose **More practice fights → Fight with a ruined sword hand**. The right thumb is lost. Inspect the right hand, elbow with that arm, or choose Gear to recover the sabre with the left hand. The fight starts in a clinch.
2. **Practice an armbar as a Brawler** starts on top. Trap the right arm. Compare a direct armbar with spending time to secure the hold using both hands. One hand must be empty for the second grip.
3. **Practice a leg lock as a Wrestler** starts in a clinch. Catch the right leg, then choose a kneebar or an ankle lock. A disabled leg blocks standing kicks and throws. If both legs fail, fight from the floor.
4. The throw practice teaches an arm drag, hip throw and pin. Guided disarm teaches closing distance, grabbing the weapon arm and biting the hand. Gold choices demonstrate one route. Other actions are legal.
5. Turn off opening variation to repeat a normal fight with seed 42. Compare sabre against mace on the same region, then try a dagger inside a clinch. Inspect tissue changes after each hit. Repeating the same seed only reproduces the same outcome when decisions and random draws match.

## Combat rules

**Time and position.** Every action has a wind-up and recovery measured in ticks. Both fighters can have actions in progress. Earlier commitment breaks ties at the same tick. The engine checks legality again at impact. The original move can miss, be interrupted or become impossible. Displayed chances reflect the present state. The arena tracks clinch, close quarters, sword reach, spear reach, the post and paired ground positions. The picture represents those states. There is no continuous free movement.

**Interception on the existing clock.** A spear thrust works at sword and spear reach. The sabre can cut at sword reach or in close quarters. Daggers work inside, including a clinch. A spear uses its shaft inside sword reach. A long rush or covered advance crosses a range boundary at 45 percent of its wind-up. Ordinary strikes check reach again at impact. A defender already committed to a slow move has no free counterattack.

Planting the spear takes 10 base ticks, can hold for up to 42 more and has 27 ticks of recovery. The point meets an advance once it is ready and the attacker has entered its path. Missing or waiting in vain costs effort. At sword reach, beating the point aside opens a 49-tick window. Guarded movement reduces incoming strike accuracy and scales eligible impact to 0.80. Direct rushes and tackles scale eligible incoming force to 1.38, a planted spear against an uncovered advance to 1.68 and retreat to 0.78. Armor and weapon depth still apply. A disabling hit or sufficient impact can interrupt the step. Wounding an attacker does not guarantee stopping them.

**Scope.** The first pass uses four discrete bands and timed movement events. Readiness comes from the current action, recovery, held point and displacement. Future experiments include continuous trajectories, distinct contact windows, directional guards, feints, canceling or redirecting attacks at a cost that rises with commitment, and simultaneous compatible actions such as retreating while thrusting. Add these only if they create legible decisions. No separate reaction menu is planned.

**Fighters.** Orra normally carries a hatchet. In setup you can also give her a dagger, sabre or spear. Duelists favor footwork and aimed strikes. Wrestlers act faster and spend less effort grappling. Brawlers have quicker close attacks and stronger punches and kicks. Vanguards favor guarding, heavy attacks and shoves. Any class can start with sabre, dagger, spear, hatchet, mace or bare hands. Weapons can fall, change hands or be picked up. The tavern includes ash, a stool and a post.

**Fifty sites per fighter.** Nine head and neck sites, seven torso sites, five sites on each arm, six on each hand and six on each leg. Quick strikes resolve a region to a particular site. Aim trades time and chance for precision. Organs are consequences within regions. They are not all individually selectable.

**Impact.** Base move force, fatigue and limb function feed relative weapon mass, contact area, depth limits and selected speed modifiers. Torso padding starts at full strength and degrades on direct strikes. On non-digit limbs, cuts and bites expend force through skin, fat and muscle. Existing damage reduces resistance. Deeper hits can affect tendons, nerves, vessels and bone. Blunt trauma builds bone stress under intact skin. Splinters can pierce muscle. Fingers, head, torso organs, falls and joint locks retain specialized rules. This is an intentionally abstract game model with tuned units. It has no physical trajectories, material deformation or medical accuracy claim.

**Function.** Inspect either fighter to see grip, pushing strength, leg support, sensation, coat, pain, blood, wounds and local fatigue. Injuries reduce force, speed or accuracy. Local sensory damage reduces pain on subsequent hits there. A ruined grip drops a weapon and breaks dependent holds. A functional arm can still elbow from a clinch. A post drive needs a usable hand. Reduced support costs force and accuracy. A shoulder throw needs two functional hands. With both legs disabled, standing up is unavailable. Reversals and escapes become harder. A fighter can still win from below.

**Grappling.** Each fighter can maintain one primary grip and reinforce it with a second hand on the same limb. Both fighters may hold each other. Maintaining contact tires the hands. Reinforcement improves locks and throws and hinders escape. It occupies the second hand until released or lost. An arm hold opens elbow and shoulder attacks. Leg control opens knee and ankle attacks. The fresh ligament threshold is 2.15 accumulated local shock, while a full-force lock contributes 3. Strains set up later tears. Hip throws and trips can preserve grips. A single-leg takedown establishes a leg hold. Pins expire or can be bridged. This is a limited contact model.

**Fatigue.** Higher is worse. Body fatigue above 12 and local fatigue above 15 contribute to strain with weights of 0.53 and 0.47. Each point of strain removes roughly 0.53 percentage points of accuracy and 0.85 percentage points of force before other modifiers. Exertion also slows attacks. Costs apply on misses. Idle limbs recover. At 96 local fatigue the hand risks losing its grip. Catching breath spends 48 ticks, recovering up to 32 body fatigue and 40 per limb. It cannot replace blood.

**Blood and survival.** Fatigue costs multiply by 1 + (100 − blood remaining) / 50 before rounding, including ongoing grip strain. At 75 percent blood that means 1.5 times the cost. At 50 percent it doubles. All bleeding continues throughout the duel. A wound that bleeds keeps its full rate during rest. Blood at or below 35, pain at or above 100, two punctured lungs or catastrophic head or chest trauma can end the fight. Wounds reset with the next fight.

**Decision support.** Openings scores legal actions using current chances, timing, force, training, recent repetition and tactical bonuses. Ranking considers opportunities including interrupting an incoming swing, exploiting the last supporting leg, switching tired hands and waiting out heavier bleeding. Orra chooses among weighted suggestions. Neither side searches complete future move sequences.

## Code map and continuation

The version 13 baseline was 9af1d898493a384da916ab7a008987d3dc1323a0. Its static site directory is dist. The Python source export places equivalent files at the root of the chosen directory.

| File | Responsibility |
| --- | --- |
| index.html | Phone layout, setup, action cards, modal views, practice guidance and rendering |
| room.js | Top-down pixel scene and equipment |
| words.js | Move phrasing, condition cards, combat log and rules |
| blood.js | Wound severity, constant-rate blackout projection, floor stains and blood-loss narration |
| anatomy.js | Body sites, wounds, bleeding, disability, precision and inspection |
| grapple.js | Holds, ground transitions, throw odds and ranked choices |
| builds.js | Class training, weapon move sets and loadout |
| effort.js | Fatigue, grip strain, blood multiplier and joint attacks |
| mechanics.js | Weapon contact, padding, limb layers, functional ability and tactical notes |
| reach.js | Range, movement boundaries, sustained spear contact, momentum and interruption |
| arena.js | Career, rivals, shop, training, record, payouts, local save and arena art |
| custom.js | Physiques, training specialties, weapon handling, leverage and armor |
| lab.js | Sandbox simulations, saved matchups and opponent decisions |
| defense.js | Active defenses and binds |
| crowd.js | Optional second opponent in the sandbox |
| game.js | Fighter creation, legal moves, action commitment, resolution, opponent and time |
| tests.cjs | Test body for the shared engine scope, included with the Python export |

Open the extracted index.html after edits. These are ordinary browser scripts sharing one scope. Keep the script order. To test edited source from the extracted folder in a Unix shell, run the following.

~~~sh
cat room.js words.js anatomy.js grapple.js builds.js effort.js mechanics.js reach.js blood.js custom.js lab.js defense.js crowd.js arena.js game.js tests.cjs | node
~~~

The Python test flag exercises its own embedded snapshot. To rebuild that snapshot after editing, replace each external script in the edited index with an inline script beginning with a newline, two slashes, a space, the filename and a newline. Follow it with the exact file text and another newline before the closing script tag. Update GAME and TESTS in a new copy of the launcher. Recheck source extraction against the edited files. Keep tests outside the live site. Do not put credentials in the bundle.

## Version 13 validation and known limits

The embedded checks cover the two spear trials, waiting out a brace, a late thrust, guarded movement, spear displacement, all guided routes, grip loss with preserved elbow use, two-hand control, no-arm restrictions, continued combat on the floor, blood cost, padding wear and limb damage. In 240 seeded simulations across 24 class and weapon combinations, all fights ended within 150 player choices. At least one fighter lost both supporting legs in 38 runs. Random selection among suggestions is a regression check. It cannot establish good balance. Rendering handlers were smoke-tested with simulated browser elements. The latest layout still needs actual phone playtesting.

Known simplifications include one opponent, one room, abstract positions, one torso garment, a score-based opponent and several hard disability thresholds. The demo has no free-form chain of contacts, general limb amputation, universal layered anatomy, wound treatment, persistent saves, death sequence, surrender or strategic map. A collapsed fighter currently brings both fighters into the ground encounter. Temporary blindness, stagger and pain exist. A complete breathing, panic and consciousness model remains open.

## Suggested next work

Check whether the timing and contact numbers make it easy to judge a rush. Watch for repetitive prompts and attacks that appear safe after their window has closed. Check all four opponent choices and the first few moves at phone width.

1. Playtest whether the player understands why a move disappeared. Log the exact limb, timing or distance that prevented it. Compare the elbow and off-hand recovery choices.
2. Test standing over a fallen opponent and crawling. Consider kneeling, withdrawal and surrender. Ensure disabled fighters retain plausible actions without endless rest loops.
3. Extend the limb model to directional torso wounds and separate armor coverage. Test repeated hits, nerve versus tendon damage, and side-specific functional loss. Look for double counting between local harm and function.
4. Add independent hand and leg contacts, contested leverage and a clear way to release each connection. Test both fighters holding each other, lost limbs during wind-up and exhausted grips.
5. Build a short persistent sequence of duels with wound care and recovery, a named companion and an injury history. Then explore multiple combatants and company command. Keep worldbuilding flexible until these systems create memorable stories.

## Starting a new development conversation

Give the next collaborator this document and Rafters_v25.py. Ask them to extract the source, run the baseline tests, explain the proposed gameplay change, and preserve the phone interface, current drills and full legal move access. Treat the roadmap as options. The creator values tactical experimentation and concrete emergent stories more than extra anatomical labels.

## Checkpoint checks

The full version 22 test run completed 240 seeded duels with no stalls at the decision limit. A separate Node smoke test with a simulated interface exercised 42 two-opponent starts across 1,211 turns, including undo and legality checks. These checks did not test touch layout on a real device. Extracted browser files matched the site source.

Version 23 passed all 240 seeded duels with no stalls. A simulated interface check covered the detail toggle across drills and standard combat, unchanged fight log and state, standing, disengagement and undo. Extracted source matched the site files. Physical phone layout remains unverified.

Version 24 passed 240 seeded duels with no stalls. Simulated interface checks verified full and compact cards, both fatigue examples, odds hiding, standing and undo. Extracted source matched the site. Phone layout remains unverified.

Version 25 passed the 240 standard simulations, drills and new career checks. Browser testing covered choosing a Duelist, buying training, reloading with the reduced balance, and opening the first fight. Simulated interface checks included collecting once, loss and retry, equipment, title defense, undo and practice isolation. Visual verification on a physical phone is still pending.

A separate balance check ran 32 bouts per opponent with untrained starting kits across all four classes and the automated decision policy. Wins by position were 30, 23, 20, 14, 10, 6, 4 and 3. All 256 resolved within 140 player decisions. This estimates relative opponent strength before spending silver. Human success rates and progression with training remain open questions.
