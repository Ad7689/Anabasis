extends RefCounted
## Weapon skill, and the ways of delivering a blow that it opens. A form is a
## plain attack done differently, so it keeps the attack's kind, can be aimed at
## the same spots and goes through the same wounds and armor.

const D = preload("res://scripts/data.gd")
const ACCURACY := 20.0      ## Added chance at 100 skill.
const SPEED := 0.25         ## Share of the time saved at 100.
const IMPACT := 0.25        ## Force added at 100.
## What can be trained. "" is bare hands.
const SKILLS := ["sabre", "dagger", "spear", "hatchet", "mace", "", "grapple"]
## Grappling moves that take training. Grabs, shoves, tackles, trips and escapes do not.
const HOLDS := {"single": 10, "pin": 10, "hip": 25, "drag": 25, "armbar": 45, "shoulderLock": 45, "kneebar": 45, "ankleLock": 45, "shoulder": 70, "sacrifice": 70}
const HOLD_NAMES := {10: "Leg catches and pins", 25: "Hip throws and off-balancing", 45: "Joint locks", 70: "Shoulder and sacrifice throws"}
## Form: name, what it is for, wind-up, recovery, force and chance, and for each
## weapon the skill it takes and the plain attacks it grows from.
const FORMS := {
	"stop": {"name": "Stop hit", "text": "A quick strike into their attack. If it hurts them enough, their blow never comes.", "w": 0.7, "r": 1.0, "power": 0.6, "odds": 0,
		"with": {"sabre": [10, ["cut"]], "dagger": [15, ["stab"]], "spear": [10, ["thrust"]], "hatchet": [35, ["cut"]], "": [15, ["jab"]]}},
	"beat": {"name": "Beat and strike", "text": "Knock the weapon aside first. Guards and parries do not help them, and they are left open.", "w": 1.3, "r": 1.0, "power": 1.0, "odds": 0,
		"with": {"sabre": [15, ["cut"]], "hatchet": [10, ["cut", "heavy"]], "mace": [10, ["blunt", "smash"]]}},
	"disengage": {"name": "Disengage", "text": "Slip under a raised guard and hit the other side.", "w": 1.12, "r": 1.0, "power": 0.95, "odds": 20,
		"with": {"sabre": [15, ["cut"]], "dagger": [15, ["stab"]], "spear": [15, ["thrust"]], "": [20, ["jab"]]}},
	"draw": {"name": "Draw cut", "text": "Slice and step back a square. Little force, but it bleeds twice as much.", "w": 0.95, "r": 0.9, "power": 0.6, "odds": 4,
		"with": {"sabre": [20, ["cut"]], "dagger": [20, ["stab"]]}},
	"run": {"name": "Running attack", "text": "Cover up to two squares and strike. A miss leaves you open.", "w": 1.35, "r": 1.25, "power": 1.2, "odds": -10,
		"with": {"sabre": [20, ["cut"]], "dagger": [15, ["stab"]], "hatchet": [15, ["cut"]], "mace": [20, ["blunt"]], "": [15, ["jab"]]}},
	"feint": {"name": "Feint", "text": "A threat, not a blow. If it works they drop their guard and lose 42 to 52 ticks.", "w": 0.5, "r": 0.3, "power": 1.0, "odds": 0, "costs": 42,
		"with": {"sabre": [25, ["cut"]], "dagger": [25, ["stab"]], "spear": [30, ["thrust"]], "hatchet": [35, ["cut"]], "mace": [40, ["blunt"]], "": [25, ["jab"]]}},
	"renew": {"name": "Renewed attack", "text": "Your attack was just stopped. Go again before they answer.", "w": 0.55, "r": 1.0, "power": 0.85, "odds": 6,
		"with": {"sabre": [25, ["cut"]], "dagger": [25, ["stab"]], "spear": [35, ["thrust"]], "mace": [35, ["blunt"]], "hatchet": [30, ["cut"]], "": [20, ["jab"]]}},
	"false": {"name": "Back edge", "text": "A quick flick at the arm or hand.", "w": 0.65, "r": 0.8, "power": 0.55, "odds": 8,
		"with": {"sabre": [30, ["cut"]]}},
	"glide": {"name": "Bind and strike", "text": "After your parry, hold their weapon aside as you hit. They lose whatever they were starting.", "w": 0.8, "r": 1.0, "power": 1.0, "odds": 10,
		"with": {"sabre": [40, ["cut"]], "dagger": [45, ["stab"]], "spear": [45, ["thrust"]]}},
	"hilt": {"name": "Hilt first", "text": "Grip the blade and swing the hilt like a mace. Made for armor.", "w": 1.1, "r": 1.1, "power": 0.85, "odds": -6,
		"with": {"sabre": [50, ["heavy"]]}},
}


## Other things a spear teaches: pushing off with the shaft, and giving ground without lowering the point.
const POLE := [[10, "Push off", "Shove them back with both hands on the shaft."],
	[20, "Back behind the point", "Step back with the spear already braced. Anyone who follows walks onto it."]]


static func title(skill: String) -> String:
	return "Grappling" if skill == "grapple" else D.WEAPONS[skill][0]


## What this much skill does to every attack with the weapon.
static func gain(now: int) -> String:
	return "+%d accuracy, %d%% faster, %d%% more force" % [D.jround(ACCURACY * now / 100), D.jround(SPEED * now), D.jround(IMPACT * now)]


## Everything a skill teaches, in order: [level, name, what it is].
static func ladder(skill: String) -> Array:
	if skill == "grapple":
		return [[0, "Grab, shove, tackle, trip", "Anyone can do these."], [10, "Leg catches and pins", "Take a leg from a clinch, or hold someone down."],
			[25, "Hip throw, off-balancing", "Pull them off balance and put them on the floor."], [45, "Joint locks", "Break an elbow, shoulder, knee or ankle."],
			[70, "Shoulder and sacrifice throws", "The hardest falls."]]
	var out := []
	for id in FORMS:
		if FORMS[id].with.has(skill):
			out.append([FORMS[id].with[skill][0], FORMS[id].name, FORMS[id].text])
	return D.sorted_by(out + (POLE if skill == "spear" else []), func(x): return x[0], false)


## Names of what a skill opens, by the level it takes.
static func opens(skill: String) -> Dictionary:
	if skill == "grapple":
		return HOLD_NAMES
	var out := {}
	for id in FORMS:
		if FORMS[id].with.has(skill):
			var at: int = FORMS[id].with[skill][0]
			out[at] = (out[at] + ", " if out.has(at) else "") + FORMS[id].name
	for x in POLE if skill == "spear" else []:
		out[x[0]] = (out[x[0]] + ", " if out.has(x[0]) else "") + x[1]
	return out


## The next level that opens something, or 0.
static func next(skill: String, now: int) -> int:
	var ahead: Array = opens(skill).keys().filter(func(n): return n > now)
	return ahead.min() if ahead else 0


## How the move reads in the log and on its card. plain is the attack it grew from.
static func phrase(form: String, plain: String) -> String:
	match form:
		"stop": return plain + " before the blow lands"
		"beat": return "knock the weapon aside to " + plain
		"disengage": return plain + ", slipping under the guard"
		"draw": return "slice" + plain.substr(plain.find(" at ") + 3) + ", stepping away"
		"run": return "charge in to " + plain
		"renew": return plain + " again without a pause"
		"false": return plain.replace("cut at", "flick the back edge at")
		"glide": return plain + ", holding their weapon aside"
		"hilt": return plain
	return plain
