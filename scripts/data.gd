extends RefCounted
## Static tables shared by the simulation, the career and the interface.

const ARMS := ["R arm", "L arm"]
const LEGS := ["R leg", "L leg"]
const LIMBS := ["R arm", "L arm", "R leg", "L leg", "jaw"]
const DIGITS := ["thumb", "index finger", "middle finger", "ring finger", "little finger"]

## Individual targets belong to broad regions used by quick attacks.
const ZONES := {
	"head": ["skull", "nose", "jaw", "teeth", "right eye", "left eye", "right ear", "left ear", "neck"],
	"ribs": ["breastbone", "right ribs", "left ribs", "abdomen", "right flank", "left flank", "pelvis"],
	"R arm": ["right shoulder", "right upper arm", "right elbow", "right forearm", "right wrist"],
	"R hand": ["right palm", "right thumb", "right index finger", "right middle finger", "right ring finger", "right little finger"],
	"R leg": ["right thigh", "right knee", "right shin", "right calf", "right ankle", "right foot"],
	"L arm": ["left shoulder", "left upper arm", "left elbow", "left forearm", "left wrist"],
	"L hand": ["left palm", "left thumb", "left index finger", "left middle finger", "left ring finger", "left little finger"],
	"L leg": ["left thigh", "left knee", "left shin", "left calf", "left ankle", "left foot"],
}
const PARTS := ["head", "ribs", "R arm", "R hand", "R leg", "L arm", "L hand", "L leg"]

const ENTRIES := ["single", "tackle", "trip", "hip", "shoulder", "sacrifice"]
const WRESTLING := ["stand", "crawl", "drag", "duck", "brace", "single", "tackle", "trip", "hip", "shoulder", "sacrifice",
	"pin", "bridge", "roll", "rise", "disengage", "strip", "cradle", "shrimp"]
const GRAPPLE_KINDS := ["stand", "crawl", "drag", "duck", "brace", "single", "tackle", "trip", "hip", "shoulder", "sacrifice",
	"pin", "bridge", "roll", "rise", "disengage", "strip", "cradle", "shrimp",
	"reinforce", "loosen", "armbar", "shoulderLock", "kneebar", "ankleLock", "grab", "escape", "release"]
const LOCK_SITES := {"armbar": "elbow", "shoulderLock": "shoulder", "kneebar": "knee", "ankleLock": "ankle"}
const LOCKS := ["armbar", "shoulderLock", "kneebar", "ankleLock"]
const IMPACTS := ["plant", "elbow", "cut", "heavy", "kick", "blunt", "smash", "thrust", "stab", "jab", "double", "stool", "bite", "shove",
	"single", "tackle", "trip", "hip", "shoulder", "sacrifice", "armbar", "shoulderLock", "kneebar", "ankleLock"]
const SPECIAL := ["thrust", "stab", "blunt", "smash", "hook", "double"]
const AIMABLE := ["cut", "heavy", "jab", "kick", "bite", "blunt", "smash", "stab", "thrust", "double"]

const RANGES := ["Clinch", "Close quarters", "Sword reach", "Spear reach"]
const REACH := {"spear": 3, "sabre": 2, "hatchet": 1, "mace": 1, "dagger": 1, "": 1}

## Relative units tuned for duels. Motion and contact shape both matter.
const PROFILES := {
	"sabre": {"mass": 1.0, "contact": 1.0, "depth": 5.2}, "hatchet": {"mass": 1.34, "contact": 1.12, "depth": 5.8},
	"mace": {"mass": 1.42, "contact": 1.65, "depth": 7.0}, "dagger": {"mass": 0.68, "contact": 0.36, "depth": 4.5},
	"spear": {"mass": 1.2, "contact": 0.53, "depth": 5.0}, "": {"mass": 1.0, "contact": 1.0, "depth": 6.0},
}
const BASE_FORCE := {"plant": 3.5, "elbow": 2.4, "jab": 1.0, "bite": 2.0, "cut": 3.0, "heavy": 5.0, "stool": 2.0, "kick": 2.0,
	"blunt": 3.0, "smash": 5.0, "thrust": 3.0, "stab": 2.0, "double": 2.0}

## A class changes training. Weapons supply attacks to whoever is holding them.
const STYLES := {
	"Duelist": {"best": "sabre", "tag": "Timing and precision", "detail": "Steps start 25% faster. Aiming adds half the usual delay and accuracy penalty. Give yourself room to pick a target."},
	"Wrestler": {"best": "dagger", "tag": "Throws and control", "detail": "Grips, throws and ground maneuvers start 20% faster and cost 25% less effort. Keep a hand free to catch a leg and follow with a kneebar."},
	"Brawler": {"best": "", "tag": "Fists and dirty tricks", "detail": "Punches, kicks, bites and tavern tricks start 15% faster. Punches and kicks hit harder. Keep both hands empty to unlock a double punch."},
	"Vanguard": {"best": "mace", "tag": "Guard and impact", "detail": "Guard lasts 25 ticks longer. Heavy swings cost 25% less effort and stagger on impact. Shoves and heavy swings recover 25% faster."},
}
const WEAPONS := {
	"sabre": ["Sabre", "Balanced cuts and a heavy swing. Use the pommel up close."],
	"dagger": ["Dagger", "Quick thrusts that still work in a clinch or on the floor. Light wounds at arm’s length."],
	"spear": ["Spear", "Thrust from beyond normal reach. Step back to keep your distance. Inside sword reach, use the shaft."],
	"hatchet": ["Hatchet", "Slow, deep cuts. A hooked strike can pull a weapon from a hand."],
	"mace": ["Mace", "Crushing blows ignore coat padding. Heavy blows take time to recover from."],
	"": ["Bare hands", "Two hands available for grabs and a fast double punch. No blade to lose."],
}
## Centimeters and grams.
const DIMENSIONS := {"sabre": [94, 1050], "dagger": [37, 410], "hatchet": [52, 970], "spear": [220, 1880], "mace": [64, 1320]}

const PHYSIQUE := {
	"Average": [175, 78, 20, 50, 50, 50, 50, 50, 50, 50, 50],
	"Wiry": [183, 68, 13, 43, 57, 75, 59, 69, 71, 68, 45],
	"Powerful": [187, 108, 23, 85, 80, 40, 62, 47, 42, 38, 65],
	"Compact": [162, 72, 17, 63, 68, 59, 70, 60, 53, 72, 51],
}
## Named indices into a body array.
enum {HEIGHT, WEIGHT, BODY_FAT, STRENGTH, GRIP, CARDIO, MUSCULAR, COORDINATION, REFLEXES, FLEXIBILITY, PAIN_TOLERANCE}
const FIELDS := ["Height in centimeters", "Weight in kilograms", "Body fat percentage", "Strength", "Grip", "Cardiovascular endurance",
	"Muscular endurance", "Coordination", "Reflexes", "Flexibility", "Pain tolerance"]
const FIELD_MIN := [145, 45, 6, 10, 10, 10, 10, 10, 10, 10, 10]
const FIELD_MAX := [210, 145, 45, 90, 90, 90, 90, 90, 90, 90, 90]

const SCHOOLS := ["Blades", "Polearms", "Impact weapons", "Unarmed strikes", "Wrestling", "Footwork"]
const HISTORIES := [["No prior training", []], ["Dockworker", [2, 4]], ["Caravaner", [1, 5]], ["Pitfighter", [3, 4]], ["Court guard", [0, 5]]]
const SUITS := ["Padded coat", "Mail shirt", "Plate harness"]

# ── Arena career ────────────────────────────────────────────────

const ENTRANTS := [
	["Duelist", "Wiry", "sabre", "Quick footwork and precise cuts."],
	["Wrestler", "Compact", "dagger", "Efficient takedowns and locks."],
	["Brawler", "Powerful", "", "Hard punches and two free hands."],
	["Vanguard", "Average", "mace", "Staggering blows and a lasting guard."],
]
## Name, epithet, weapon, class index, frame, armor, shield, specialist training, purse, scouting note.
const LADDER := [
	["Iva", "The Bell Ringer", "", 0, "Average", 0, 0, 0, 22, "She fights barehanded. Watch for a clinch."],
	["Tavra", "The Hook", "hatchet", 0, "Compact", 0, 0, 0, 28, "Her hatchet can pull a weapon out of your hand."],
	["Veska", "The Iron Bride", "sabre", 4, "Average", 0, 1, 0, 36, "She carries a shield. Watch her legs when she raises it."],
	["Sella", "The Toll Collector", "dagger", 3, "Average", 0, 0, 4, 43, "Her knife is quickest when there is no room to swing."],
	["Orra", "The Gravedigger", "dagger", 2, "Powerful", 1, 0, 5, 52, "She wears mail and knows how to keep you on the floor."],
	["Isel", "The Last Witness", "sabre", 1, "Wiry", 1, 1, 1, 63, "Her sword hand is quick. A long swing gives her time to parry."],
	["Nera", "The Reed", "spear", 1, "Wiry", 1, 0, 2, 76, "She guards the long approach with a spear."],
	["Sarna", "Keeper of the Gate", "spear", 1, "Powerful", 2, 1, 2, 100, "The champion wears plate. Her hands and face are exposed."],
]
## Slot, value, price, name, description. Saves refer to these by index, so only append.
const STOCK := [
	["weapon", "", 0, "Bare hands", "Two hands for wrestling or punching."],
	["weapon", "dagger", 12, "Dagger", "Thrust inside a clinch."],
	["weapon", "hatchet", 22, "Hatchet", "Deep cuts and a disarming hook."],
	["weapon", "sabre", 32, "Sabre", "Cut from sword reach."],
	["weapon", "mace", 34, "Mace", "Blunt impact through padding."],
	["weapon", "spear", 40, "Spear", "Long reach and a braced thrust."],
	["armor", 0, 0, "Padded coat", "Light protection for the torso."],
	["armor", 1, 49, "Mail shirt", "Guards torso and upper arms. Adds 12% effort."],
	["armor", 2, 106, "Plate harness", "Also covers the thighs and skull. Adds 24% effort."],
	["shield", 0, 0, "Free hand", "Leave your left hand free to grapple."],
	["shield", 1, 30, "Round shield", "Raise it to block. Occupies your left hand."],
]
## Name, body index, description. Saves refer to these by index, so only append.
const LESSONS := [
	["Stone lifts", 3, "Increase striking force and leverage."],
	["Rope climbs", 4, "Hold grips longer and resist disarms."],
	["Road work", 5, "Spend less body fatigue."],
	["Weighted drills", 6, "Spend less limb fatigue."],
	["Target practice", 7, "Improve accuracy."],
	["Reaction drills", 8, "Act sooner and evade more often."],
	["Joint mobility", 9, "Resist joint locks."],
	["Pain conditioning", 10, "Take less pain from wounds."],
]


static func hand(p: String) -> String:
	return p[0] + " hand"


static func is_digit(site: String) -> bool:
	for x in DIGITS:
		if site.ends_with(x):
			return true
	return false


## "R arm" becomes "right arm". Player-facing text never shows initials.
static func full(p: String) -> String:
	if p.begins_with("R "):
		return "right " + p.substr(2)
	if p.begins_with("L "):
		return "left " + p.substr(2)
	return p


static func region_name(q: String) -> String:
	return "torso" if q == "ribs" else full(q)


static func cap(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)


static func ticks(n) -> String:
	return str(int(n)) + (" tick" if int(n) == 1 else " ticks")


## Rounds halves upward, matching the original JavaScript tuning.
static func jround(x: float) -> int:
	return int(floor(x + 0.5))


static func bound(n: float, limit: float) -> float:
	return clampf(n, -limit, limit)


static func has_any(s: String, words: Array) -> bool:
	for w in words:
		if s.contains(w):
			return true
	return false


## Array.sort_custom is unstable. Move ranking depends on ties keeping their order.
static func sorted_by(items: Array, key: Callable, descending := false) -> Array:
	var rows := []
	for i in items.size():
		rows.append([key.call(items[i]), i, items[i]])
	rows.sort_custom(func(x, y):
		if x[0] == y[0]:
			return x[1] < y[1]
		return x[0] > y[0] if descending else x[0] < y[0])
	return rows.map(func(x): return x[2])
