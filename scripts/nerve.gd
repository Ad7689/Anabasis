extends RefCounted
## Nerve runs from 100 down to 0. Bad moments wear it away and good ones give some back.
## Below SHAKY a fighter's heart races and their grip weakens. At 0 they are tested, once
## a fight: most crack, and some rise to it. Nothing here ever picks a move.
## Everything is kept on the fighter, so undo restores it.

const D = preload("res://scripts/data.gd")

const SHAKY := 60.0
const PULSE := 35.0         ## Beats a minute added at no nerve at all,
const GRIP := 20.0          ## and points of grip lost.
const GAIN := 0.25          ## What the other fighter gets of each loss.
const RUINED := 32.0        ## A part lost or an eye put out.
const BROKEN := 24.0        ## Bones, tendons, nerves and joints.
const OPENED := 18.0        ## An artery, or bleeding inside.
const WOUND := 8.0
const DISARMED := 18.0
const PINNED := 12.0
const FELLED := 6.0
const BLED := 8.0           ## For every tenth of the blood lost.
const RESTED := 6.0
const MIND := 0.2           ## For each time someone has hardened, or opened.

## after: where nerve stands once the test is over. player, other: what the log says.
const SPIRITS := {
	"panicked": {"good": false, "text": "Their heart races and the air runs out.", "line": "%s cannot slow %s breathing."},
	"reckless": {"good": false, "text": "No guarding and no parrying.", "line": "%s will not hold still long enough to guard %sself."},
	"frozen": {"good": false, "text": "Everything starts 6 ticks later.", "line": "%s cannot make %s hands start."},
	"cold": {"good": true, "text": "New wounds hurt less than half as much.", "line": "%s can no longer feel %s own wounds."},
	"furious": {"good": true, "text": "Stronger in every muscle.", "line": "%s is done being careful with %s strength."},
	"stubborn": {"good": true, "text": "Very hard to put down, and the worst of the pain passes.", "line": "%s has decided to stay on %s feet."},
}
## Where opponents begin, and how likely they are to rise to it.
const HEARTS := {"early": [70, 5], "careful": [85, 20], "cornered": [80, 10], "faint": [65, 5], "proud": [95, 40], "liar": [75, 15], "wild": [90, 45], "cold": [100, 60], "grim": [100, 50]}


static func begin(a, build: Dictionary) -> void:
	var who: Dictionary = build.get("who", {})
	a.nerve = float(build.get("nerve", HEARTS[who.temper][0] if who.has("temper") else 100))
	a.spirit = ""
	a.seen = {"wounds": 0, "armed": true, "pinned": false, "down": false, "bled": 0}


static func fearless(a) -> bool:
	return a.build != null and a.build.get("who", {}).has("kind")


## How much of a fright gets through to someone the road has hardened or opened.
static func toll(mind: Dictionary) -> float:
	return clampf(1 + MIND * (mind.get("open", 0) - mind.get("hard", 0)), 0.2, 2)


## 0 when steady, 1 when nothing is left.
static func shake(a) -> float:
	return clampf((SHAKY - a.get("nerve", 100.0)) / SHAKY, 0, 1)


static func cracked(a) -> bool:
	return a.get("spirit", "") != "" and not SPIRITS[a.spirit].good


## Chance in 100 to rise to it.
static func odds(g, a) -> int:
	var who: Dictionary = a.build.get("who", {}) if a.build != null else {}
	return HEARTS[who.temper][1] if who.has("temper") else clampi(roundi(30 + g.stat(a, D.PAIN_TOLERANCE) * 0.7), 5, 75)


static func weight(w: Dictionary) -> float:
	var n := WOUND if w.pain >= 6 or w.bleed > 1 else 2.0
	for x in w.changes:
		if x in ["digit severed", "ear severed", "eye damaged"]:
			return RUINED
		if D.has_any(x, ["fractured", "splintered", "ruptured", "severed", "ligament torn", "dislocated"]):
			n = maxf(n, BROKEN)
		elif w.arterial or w.internal:
			n = maxf(n, OPENED)
	return n


## Looks at what has changed since the last time and settles what it did to both.
static func settle(g, fighters: Array) -> void:
	var lost := [0.0, 0.0]
	for i in 2:
		var a = fighters[i]
		if not a.has("seen"):
			continue
		var now: Dictionary = a.seen
		for w in a.wounds.slice(now.wounds):
			lost[i] += weight(w)
		now.wounds = a.wounds.size()
		var armed: bool = a.weap.values().any(func(w): return w != "")
		lost[i] += DISARMED if now.armed and not armed else 0.0
		now.armed = armed
		var pinned: bool = g.top_fighter != null and not is_same(g.top_fighter, a)
		lost[i] += PINNED if pinned and not now.pinned else 0.0
		now.pinned = pinned
		lost[i] += FELLED if a.down and not now.down else 0.0
		now.down = a.down
		var bled := int((100 - a.blood) / 10)
		lost[i] += maxi(0, bled - now.bled) * BLED
		now.bled = maxi(now.bled, bled)
		lost[i] *= (1 - g.stat(a, D.PAIN_TOLERANCE) * 0.006) * toll(a.build.get("mind", {}) if a.build != null else {})
	for i in 2:
		var a = fighters[i]
		if a.has("seen") and not fearless(a):
			a.nerve = clampf(a.nerve - lost[i] + lost[1 - i] * GAIN, 0 if a.spirit == "" else 1, 100)
			if a.nerve <= 0 and g.out(a) == "" and g.out(fighters[1 - i]) == "":
				_test(g, a)


static func _test(g, a) -> void:
	var good: bool = g.rand() * 100 < odds(g, a)
	var all: Array = SPIRITS.keys().filter(func(id): return SPIRITS[id].good == good)
	a.spirit = all[mini(int(g.rand() * 3), 2)]
	a.nerve = 75.0 if good else 30.0
	if a.spirit == "stubborn":
		a.pain = maxi(0, int(a.pain) - 30)
	if a.spirit == "reckless":
		a.guard = 0
		if a.act != null and a.act.k in ["guard", "parry", "shield"]:
			a.act = null
			a.next = maxi(a.next, g.t + 6)
	var mine: bool = is_same(a, g.you)
	var line: String = SPIRITS[a.spirit].line % [a.name, "their" if a.spirit != "reckless" else "them"]
	if mine:
		line = line.replace("You cannot", "You cannot").replace("You has", "You have").replace("You is", "You are").replace("themself", "yourself").replace("their", "your")
	g._log(a.name, ("You rise to it." if mine else a.name + " rises to it.") if good else ("Your nerve breaks." if mine else a.name + "’s nerve breaks."), line.replace("themself", "themselves"))


## One line for tooltips and windows.
static func about(g, a) -> String:
	if fearless(a):
		return "They feel no fear."
	if a.spirit != "":
		return SPIRITS[a.spirit].text.replace("Their heart", "Your heart" if is_same(a, g.you) else "Their heart") + " They cannot be tested again in this fight.".replace("They", "You" if is_same(a, g.you) else "They")
	var words := "Wounds, lost blood, losing a weapon and being pinned wear it down. Hurting the other side and resting restore it. "
	if shake(a) > 0:
		words += "Shaken: a faster heart and %d less grip. " % roundi(GRIP * shake(a))
	return words + "At 0 it is tested once: %d%% to rise to it, or else crack." % odds(g, a)
