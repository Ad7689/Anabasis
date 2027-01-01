extends RefCounted
## Turns a bump into an exact move. The player sets a style and a goal, and gives
## a direction. Going forward follows a line of attack, a short chain of moves
## toward one end, until it works, fails or something better opens. bumps() is
## what the screen uses. think() alone plays a whole fight unaided. Both only read
## the duel and answer with legal moves, so the combat rules know nothing of them.
##
## To teach it a new trick, add a line to LINES and its route to _route(). Styles
## only shift how much each line appeals, through TASTE.

const D = preload("res://scripts/data.gd")

const STYLES := {
	"Balanced": "Takes whatever the fight offers.",
	"Press": "Keeps attacking and accepts blows in return.",
	"Counter": "Lets them commit, then punishes it.",
	"Grapple": "Gets hold of them and takes the fight to the floor.",
	"Dirty": "Ash, teeth, boots and the post.",
}
## Goal: [button, the lines that serve it].
const GOALS := {
	"adapt": ["Any way to win", []],
	"disarm": ["Disarm them", ["strip", "bind", "hand", "bite"]],
	"arm": ["Break an arm", ["armlock", "hackarm"]],
	"leg": ["Break a leg", ["leglock", "hackleg"]],
	"ground": ["Take them down", ["throw", "sweep"]],
	"bleed": ["Bleed them", ["bleed"]],
	"eyes": ["Go for the eyes", ["eyes", "blind"]],
	"head": ["Go for the head", ["head", "blind", "post"]],
	"body": ["Break their ribs", ["body"]],
}
## Line: [title, its steps]. %s is the part it goes for.
const LINES := {
	"strip": ["Pry the weapon loose", ["Close in", "Seize the arm", "Pry it loose"]],
	"bind": ["Twist the weapon away", ["Meet their weapon", "Twist it loose"]],
	"hand": ["Ruin their weapon hand", ["Find the range", "Hit the hand"]],
	"bite": ["Bite the weapon loose", ["Close in", "Seize the arm", "Bite the hand"]],
	"armlock": ["Break their %s", ["Close in", "Seize the arm", "Lock it"]],
	"hackarm": ["Ruin their %s", ["Find the range", "Keep hitting it"]],
	"leglock": ["Break their %s", ["Close in", "Catch the leg", "Lock it"]],
	"hackleg": ["Cut their %s from under them", ["Find the range", "Keep hitting it"]],
	"throw": ["Throw them down", ["Close in", "Seize an arm", "Break their balance", "Throw them", "Pin them", "Finish it"]],
	"sweep": ["Slip past and take them down", ["Get past their guard", "Take them down", "Finish it"]],
	"post": ["Drive them into the post", ["Close in", "Drive them back", "Slam them into it"]],
	"blind": ["Blind them", ["Get near", "Throw the ash", "Strike while they cannot see"]],
	"bleed": ["Bleed them out", ["Find the range", "Open wounds", "Let them weaken"]],
	"head": ["Batter their head", ["Find the range", "Hit the head"]],
	"eyes": ["Take their eyes", ["Find the range", "Go for an eye"]],
	"body": ["Break their ribs", ["Find the range", "Hit the body"]],
	"point": ["Hold them on the point", ["Make room", "Meet their rush", "Run them through"]],
	"counter": ["Make them miss", ["Draw them out", "Turn the blow", "Punish it"]],
}
const TASTE := {
	"Press": {"hackarm": 10, "head": 12, "body": 8, "throw": 8, "post": 8, "hackleg": 8, "counter": -40},
	"Counter": {"counter": 34, "bind": 16, "hand": 10, "bleed": 10, "sweep": 12, "point": 8},
	"Grapple": {"throw": 32, "leglock": 32, "armlock": 30, "strip": 18, "sweep": 24, "head": -8, "body": -8},
	"Dirty": {"blind": 34, "post": 28, "bite": 28, "hackleg": 14, "head": 8},
}
## Kinds of move, and trained forms, that belong to each style.
const SUITS := {
	"Press": ["cut", "heavy", "blunt", "smash", "stab", "thrust", "double", "jab", "run", "renew", "beat", "pick", "second", "half", "gap", "rush"],
	"Counter": ["parry", "evade", "shield", "guard", "wrist", "trap", "rising", "stop", "glide", "disengage", "feint", "draw", "back", "bind", "plant"],
	"Grapple": ["grab", "single", "tackle", "trip", "drag", "duck", "hip", "shoulder", "sacrifice", "pin", "cradle", "strip", "reinforce", "armbar", "shoulderLock", "kneebar", "ankleLock", "rush"],
	"Dirty": ["hidden", "wound", "throw", "bite", "ash", "stool", "kick", "elbow", "shove", "hook"],
}
## How hard a coming blow must be, on average, before each style stops to meet it.
const NERVE := {"Balanced": 1.7, "Press": 2.3, "Counter": 0.6, "Grapple": 2.0, "Dirty": 2.0}
const STRIKES := ["cut", "heavy", "jab", "kick", "bite", "blunt", "smash", "stab", "thrust", "double", "elbow", "hook"]
const EDGES := ["cut", "heavy", "stab", "thrust", "hook"]
const DEFENSES := ["parry", "evade", "shield", "guard"]
const ASKED := ["eyes"]     ## Lines used only when the player asks for them.
## Moves that never count as going forward.
const PASSIVE := ["rest", "guard", "shield", "parry", "evade", "brace", "back", "disengage", "rise", "shrimp",
	"unwind", "release", "loosen", "drop", "discard", "swap", "pivot"]
const TRAVEL := ["close", "careful", "rush", "around", "stand", "crawl", "plant"]
## What going around tries, best first: to her side, then for an angle on her weapon, eyes or balance.
const AROUND := [["pivot"], ["evade", "duck"], ["roll", "bridge"], ["drag"], ["beat"], ["wrench"], ["bind"], ["ash"], ["trip"], ["stool"], ["careful"], ["kick"]]
const PATIENT := ["counter", "bleed"]
const STUBBORN := 3         ## Turns without progress before a line is dropped.

var g
var me
var foe
var order: Dictionary
var all: Array
var mercy = null            ## The move that accepts a surrender. Never part of a plan.


## What the player asks for.
static func new_order() -> Dictionary:
	return {"style": "Balanced", "goal": "adapt", "focus": ""}


## What it remembers between turns. The screen keeps it, so undo can restore it.
static func new_mind() -> Dictionary:
	return {"line": "", "turn": 0, "mark": 0.0, "stuck": 0, "cool": {}, "done": ""}


## Sets the current line aside for a while, so the next thought is a different one.
static func skip(mind: Dictionary, line: String) -> Dictionary:
	var next := mind.duplicate(true)
	next.cool[line] = next.turn + 6
	next.line = ""
	next.stuck = 0
	return next


## The goal that goes for one part of their body.
static func goal_for(duel, part: String) -> Dictionary:
	if part.contains("hand") and duel.foe.weap[part[0] + " arm"] != "":
		return {"goal": "disarm", "focus": ""}
	if part in ["head", "ribs"]:
		return {"goal": "head" if part == "head" else "body", "focus": ""}
	part = part.replace("hand", "arm")
	return {"goal": "leg" if part in D.LEGS else "arm", "focus": part}


## What each direction does now. toward is a full plan, as from think(). away,
## around and hold are moves. Any of them is null when there is nothing to do.
static func bumps(duel, wanted: Dictionary, mind: Dictionary) -> Dictionary:
	var x = reader(duel, wanted)
	var every: Array = x.all
	var out := {"away": x._first([["escape"] if x.foe.hold != null else [], ["stand", "crawl"], ["shrimp", "rise"], ["disengage"], ["release"], ["unwind"], ["back"]]),
		"around": x._first(AROUND), "hold": x._hold_ground(), "toward": null}
	x.all = every.filter(func(m): return m.k not in PASSIVE)
	if x.all:
		out.toward = x._think(mind.duplicate(true))
	return out


## Decides the next move. Changes neither the duel nor the mind it is given.
## Returns move, title, steps, at (the current step), why, aside and the new mind.
## who is the fighter to think for, the player unless given.
static func think(duel, wanted: Dictionary, mind: Dictionary, who = null) -> Dictionary:
	return reader(duel, wanted, who)._think(mind.duplicate(true))


## On squares a bump is always a blow or a grip, never a step. Empty when there is none.
static func blow(duel, wanted: Dictionary, mind: Dictionary) -> Dictionary:
	var x = reader(duel, wanted)
	x.all = x.all.filter(func(m): return m.k not in PASSIVE and m.k not in TRAVEL and m.group != "Gear")
	return x._think(mind.duplicate(true)) if x.all else {}


## Moves that suit the style or serve the goal, best first, other than the plan's own.
static func serving(duel, wanted: Dictionary) -> Array:
	return reader(duel, wanted).suited()


func suited() -> Array:
	var out := []
	if _reached(order.goal) == "":
		for id in GOALS[order.goal][1]:
			var route: Dictionary = _route(id)
			if route and route.moves:
				out.append(_best(route.moves))
	var kinds: Array = SUITS.get(order.style, [])
	out.append_array(D.sorted_by(all.filter(func(m): return m.k in kinds or m.get("form", "") in kinds), _merit, true))
	return out


## think(), for a reader already made.
func plan(mind: Dictionary) -> Dictionary:
	return _think(mind.duplicate(true))


static func reader(duel, wanted: Dictionary, who = null, listed = null):
	var x = new()
	x.g = duel
	x.me = duel.you if who == null else who
	x.foe = duel.other(x.me)
	x.order = wanted
	x.all = duel.moves(x.me, x.foe) if listed == null else listed.duplicate()
	x.mercy = duel._find(x.all, "accept")
	if x.mercy != null:
		x.all.erase(x.mercy)
	return x


func _first(groups: Array):
	for kinds in groups:
		var found := _find(kinds)
		if found:
			return _best(found)
	return null


## Meets what is coming, or else recovers.
func _hold_ground():
	var z = foe.act
	if z != null:
		var meet := []
		if z.group == "Strike" and z.at > g.t:
			meet = _find(["parry", "shield", "guard"] if me.guard <= g.t else ["parry", "shield"])
		elif z.k in D.ENTRIES:
			meet = _find(["brace"])
		elif g.advancing(z):
			meet = _find(["plant"])
		meet = meet.filter(func(m): return g.t + m.w < z.at)
		if meet:
			return _best(meet)
	return _first([["rest"]])


func _think(mind: Dictionary) -> Dictionary:
	mind.turn += 1
	var why := ""
	var goal: String = order.goal
	var allowed: Array = GOALS[goal][1]
	var reached := _reached(goal)
	if reached != "":
		allowed = []
		# Said once, when it happens.
		why = reached if mind.done != goal + order.focus else ""
		mind.done = goal + order.focus
	var old: String = mind.line
	if old != "" and mind.stuck >= STUBBORN:
		# Two waiting plans in a row would only be more waiting.
		for id in (PATIENT if old in PATIENT else [old]):
			mind.cool[id] = mind.turn + 6
		why = "That was getting nowhere."
	var line := _best_line(allowed, mind)
	if line.is_empty() and allowed:
		line = _best_line([], mind)
		if why == "":
			why = "No good way to do that yet."
	if line.is_empty():
		var m: Dictionary = _best(all)
		return {"move": m, "title": "Hold on", "steps": [], "at": 0, "why": why, "aside": false, "mind": mind}

	var mark: float = line.at + _harm(foe)
	if line.id != old:
		mind.stuck = 0
		if why == "":
			why = line.because
	else:
		mind.stuck = 0 if mark > mind.mark else mind.stuck + 1
	var result := {"title": _title(line.id), "steps": LINES[line.id][1], "at": line.at, "move": line.move, "why": why, "aside": false}
	var aside := _interrupt(line.move)
	if not aside.is_empty():
		result.move = aside.move
		result.why = aside.why
		result.aside = true
		# A pause is not a failure of the plan.
		mind.stuck = maxi(0, mind.stuck - 1)
	elif g.squares:
		var ruse = _ruse(line.move, mind.turn)
		if ruse != null:
			result.move = ruse
			result.why = "Make them flinch first, then hit hard."
			result.aside = true
	mind.line = line.id
	mind.mark = mark
	result.mind = mind
	return result


# ── Choosing a line ─────────────────────────────────────────────

func _best_line(allowed: Array, mind: Dictionary) -> Dictionary:
	var top := {}
	for id in LINES:
		if (id not in allowed if allowed else id in ASKED) or mind.cool.get(id, 0) > mind.turn:
			continue
		var route := _route(id)
		if route.is_empty() or route.moves.is_empty():
			continue
		var m: Dictionary = _best(route.moves)
		var pull := _pull(id)
		var value: float = pull[0] + _merit(m) * 0.6 + route.at * 7 + TASTE.get(order.style, {}).get(id, 0) + order.get("taste", {}).get(id, 0)
		if id == mind.line:
			value += 20
		# Every fight has its own leanings, so the same matchup does not always go the same way.
		value += float(absi(hash([g.fight_seed, id])) % 19)
		if top.is_empty() or value > top.value:
			top = {"id": id, "at": route.at, "move": m, "value": value, "because": pull[1]}
	return top


## How much the situation invites a line, and the reason in words.
func _pull(id: String) -> Array:
	var who: String = foe.name
	var armed := _armed_arm() != ""
	match id:
		"strip", "bite", "hand", "bind":
			if me.weap.values().all(func(w): return w == ""):
				return [12.0, "They are armed and you are not."]
			return [4.0, "Without their weapon they are half the threat."]
		"armlock", "hackarm":
			var arm := _arm()
			if foe.harm[arm] > 0:
				return [8.0 + minf(16, foe.harm[arm] * 4), "Their " + D.full(arm) + " is already hurt."]
			return [6.0 if armed else 2.0, "That arm holds their weapon." if armed else "A ruined arm cannot hold you."]
		"leglock", "hackleg":
			var leg := _leg()
			if g.broken(foe, D.LEGS[0]) or g.broken(foe, D.LEGS[1]):
				return [16.0, "One leg is gone. Take the other."]
			if foe.harm[leg] > 0:
				return [6.0 + minf(14, foe.harm[leg] * 4), "Their " + D.full(leg) + " is already hurt."]
			return [4.0, "They cannot chase you on one leg."]
		"throw", "sweep":
			if g.top_fighter != null:
				return [14.0, "You have them on the floor."]
			if me.flank > g.t:
				return [22.0, "You have their flank."]
			if foe.open > g.t:
				return [12.0, who + " is off balance."]
			return [5.0, "They are easier to finish on the floor."]
		"post":
			return [16.0, "They have their back to the post."] if foe.post else [0.0, "The post hits harder than you do."]
		"blind":
			return [20.0, "They cannot see."] if foe.blind > g.t else [4.0, "There is ash within reach."]
		"eyes":
			return [10.0, "They cannot hit what they cannot see."]
		"bleed":
			var rate: int = g.loss(foe)
			return [minf(24, rate * 3.0), "They are already bleeding."] if rate else [6.0, "Your edge will do the work."]
		"head":
			if foe.harm.head > 0:
				return [8.0 + minf(14, foe.harm.head * 3), "Their head is already hurt."]
			return [2.0, "One clean blow to the head can end it."]
		"body":
			return [6.0 + minf(14, foe.harm.ribs * 3), "Their ribs are already hurt."] if foe.harm.ribs > 0 else [1.0, "Their body is the easiest target."]
		"point":
			return [26.0, "Your spear outreaches them."]
		"counter":
			return [16.0, who + " has overreached."] if foe.open > g.t else [0.0, "Let them make the mistake."]
	return [0.0, ""]


## Why the goal needs no more work, or "".
func _reached(goal: String) -> String:
	match goal:
		"disarm":
			if _armed_arm() == "":
				return foe.name + " has no weapon. Now finish it."
		"eyes":
			if g.sight(foe) == 2:
				return foe.name + " has lost both eyes. Now finish it."
		"arm", "leg":
			for p in ([order.focus] if order.focus != "" else D.ARMS if goal == "arm" else D.LEGS):
				if g.broken(foe, p):
					return "Their " + D.full(p) + " is ruined. Now finish it."
	return ""


func _title(id: String) -> String:
	if id in ["throw", "sweep"] and is_same(g.top_fighter, me):
		return "Finish them on the floor"
	var title: String = LINES[id][0]
	return title % D.full(_arm() if id in ["armlock", "hackarm"] else _leg()) if title.contains("%s") else title


# ── Routes ──────────────────────────────────────────────────────
# A route looks at the duel as it stands and says which step the line is on and
# which moves serve that step. An empty answer means the line is not possible.

func _route(id: String) -> Dictionary:
	var on_top: bool = is_same(g.top_fighter, me)
	var under: bool = g.top_fighter != null and not on_top
	var hold: String = g._hold(me, "q")
	match id:
		"strip", "bite":
			var arm := _armed_arm()
			if arm == "" or under:
				return {}
			if hold == arm:
				return _step(2, _find(["strip"]) if id == "strip" else _find(["bite"], [arm, D.hand(arm)]))
			return _seize(arm, hold)
		"bind":
			if g.top_fighter != null or _armed_arm() == "" or me.build == null:
				return {}
			if g.linked(me, foe):
				return _step(1, _find(["wrench", "press"]))
			return _step(0, _find(["bind"]) if _find(["bind"]) else _find(["parry"]))
		"hand":
			var arm := _armed_arm()
			return {} if arm == "" else _strike([D.hand(arm)])
		"armlock":
			var arm := _arm()
			if g.broken(foe, arm):
				return {}
			if hold == arm:
				return _step(2, _lock())
			return _seize(arm, hold)
		"leglock":
			var leg := _leg()
			if g.broken(foe, leg):
				return {}
			if hold == leg:
				return _step(2, _lock())
			if hold != "" or not _free_hand():
				return {}
			if g.top_fighter != null or g.touching():
				return _step(1, _find(["single", "cradle"], [leg]))
			return _step(0, _closer(0))
		"hackarm":
			return {} if g.broken(foe, _arm()) else _strike([_arm()])
		"hackleg":
			return {} if g.broken(foe, _leg()) else _strike([_leg()])
		"throw":
			if under:
				return {}
			if on_top:
				return _floor(4, hold)
			if hold in D.ARMS:
				var drag := _find(["drag"])
				if drag and foe.open <= g.t + 20:
					return _step(2, drag)
				return _step(3, _find(["hip", "shoulder", "sacrifice", "trip"]))
			return _seize(_arm(), hold)
		"sweep":
			if under or hold != "":
				return {}
			if on_top:
				return _floor(2, hold)
			if me.flank > g.t or foe.open > g.t:
				var entries := _find(D.ENTRIES)
				return _step(1, entries if entries else _closer(0))
			var slip := _find(["evade", "duck"])
			return _step(0, slip if slip else _closer(0) if _free_hand() else [])
		"post":
			if g.top_fighter != null:
				return {}
			return _step(2 if foe.post else 1, _find(["shove"])) if g.d < 2 else _step(0, _closer(1))
		"blind":
			if foe.blind > g.t:
				var hits := _strike(["head", "ribs"])
				return {} if hits.is_empty() else _step(2, hits.moves)
			if not g.ash or g.top_fighter != null:
				return {}
			return _step(1, _find(["ash"])) if g.d < 2 else _step(0, _closer(1) if _free_hand() else [])
		"bleed":
			if g.loss(foe) >= 6 and g.loss(foe) > 2 * g.loss(me) and g.top_fighter == null:
				var wait := _find(DEFENSES + ["back"])
				if wait:
					return _step(2, wait)
			var cuts := _strike(["ribs", _arm(), _leg(), "head"], EDGES)
			return cuts
		"head":
			return _strike(["head"])
		"eyes":
			var route := _strike(["head"], D.AIMABLE)
			if route.is_empty() or route.at == 0:
				return route
			var aimed := []
			for site in ["right eye", "left eye"]:
				if not g.damaged(foe, site):
					for m in route.moves:
						if g.available(foe, m, site):
							aimed.append(g.targeted(m, site))
			return _step(1, aimed)
		"body":
			return _strike(["ribs"])
		"point":
			if g.spear_hand(me) == "":
				return {}
			if g.d < 2:
				return _step(0, _find(["back", "disengage"]) + _find(["shove"]).filter(func(m): return m.get("shaft", false)))
			if (g.advancing(foe.act) or (g.squares and g.apart() > 2 and (not me.recent or me.recent[0] != "plant"))) and _find(["plant"]):
				return _step(1, _find(["plant"]))
			return _step(2, _find(["thrust"]))
		"counter":
			if g.top_fighter != null or hold != "":
				return {}
			if foe.open > g.t or me.flank > g.t:
				return _step(2, _find(STRIKES) + _find(D.ENTRIES))
			if _threat() > 0:
				return _step(1, _find(DEFENSES))
			return _step(0, _find(["guard", "back", "rest"]) if me.guard <= g.t else _find(["rest", "back"]))
	return {}


static func _step(at: int, moves: Array) -> Dictionary:
	return {"at": at, "moves": moves}


## The way to a grip on one arm.
func _seize(arm: String, hold: String) -> Dictionary:
	if hold != "" or not _free_hand():
		return {}
	if g.top_fighter != null or g.touching():
		return _step(1, _find(["grab", "cradle"], [arm]))
	return _step(0, _closer(0))


## A second hand first when the lock would be a gamble.
func _lock() -> Array:
	var locks := _find(D.LOCKS)
	var more := _find(["reinforce"])
	if more and order.style != "Press" and locks.all(func(m): return m.chance < 68):
		return more
	return locks


func _floor(at: int, hold: String) -> Dictionary:
	if hold != "":
		return _step(at + (1 if at == 4 else 0), _lock())
	if at == 4 and not g.pinned(foe):
		return _step(4, _find(["pin"]))
	# While she is pinned, hit her. Otherwise work for a lock.
	var finish := _find(STRIKES).filter(func(m): return _force(m) >= 1.5 and m.chance >= 60) if g.pinned(foe) else []
	return _step(at + (1 if at == 4 else 0), finish if finish else _find(["cradle"]) + _find(STRIKES))


## Blows at these parts, or the step that brings them into reach.
func _strike(parts: Array, kinds := STRIKES) -> Dictionary:
	var hits := _find(kinds, parts)
	var long: bool = me.weap.values().any(func(w): return w in ["sabre", "hatchet", "mace", "spear"])
	if g.d == 0 and long and not foe.down and hits.all(func(m): return _force(m) < 2.2):
		# There is no room to swing. The pommel is a poor use of a blade.
		var room := _find(["back", "disengage"])
		if room:
			return _step(0, room)
	if hits:
		return _step(1, hits)
	return _step(0, _closer(g.reaching(me))) if g.top_fighter == null else {}


## Steps toward her, past a levelled spear if there is one.
func _closer(want: int) -> Array:
	if g.d <= want or g.touching():
		return []
	if g.squares and foe.act != null and foe.act.k == "plant" and g.apart() == 3 and absi(hash([g.fight_seed, g.t])) % 5:
		# Someone sensible lets the point drop first.
		var wait := _find(["around", "rest"])
		if wait:
			return wait
	if g.ready_point(foe) and g.d == 2:
		return _find(["beat", "careful"] if foe.act == null or foe.act.k != "plant" else ["beat"])
	return _find(["close", "careful", "rush"])


# ── Interruptions ───────────────────────────────────────────────

## Something more urgent than the plan, or {}.
func _interrupt(m: Dictionary) -> Dictionary:
	var t: int = g.t
	var under: bool = g.top_fighter != null and not is_same(g.top_fighter, me)
	if under or me.down:
		var up := _find(["bridge", "roll", "rise", "stand", "shrimp", "escape", "crawl"])
		if up and not (m.k in D.LOCKS and m.chance >= 60):
			return _aside(up, "Get out from under them first." if under else "Back on your feet first.")
	if foe.hold != null and m.k not in D.LOCKS:
		var tear := _find(["escape"])
		if tear and _merit(tear[0]) + 8 > _merit(m):
			return _aside(tear, "Their grip comes off first.")
	if g.flank != null and g.flank.next - t < 40:
		var turn := _find(["pivot"])
		if turn and g.flank.next - t < g.foe.next - t:
			return _aside(turn, g.flank.name + " is about to strike from the side.")

	var z = foe.act
	var threat := _threat()
	var first: bool = z != null and t + m.w < z.at
	if threat > NERVE[order.style] and m.k not in DEFENSES and not (first and _force(m) >= 2.4) and me.guard <= t:
		var meet := all.filter(func(x): return x.k in DEFENSES or x.get("dodge", false)).filter(func(x): return t + x.w < z.at and x.chance >= 55)
		if meet:
			return _aside(meet, "That blow is worth stopping. Then back to the plan.")

	var worn: float = me.load.get(m.p, 0.0) + m.use
	var safe: bool = z == null or t + 32 < z.at or threat == 0
	var rest := _find(["rest"])
	if rest and m.k != "rest" and safe and (me.fat >= (80 if order.style == "Press" else 72) or (m.p in D.ARMS and worn >= 90)) and (not me.recent or me.recent[0] != "rest"):
		return _aside(rest, "Too tired to do it well. Breathe first.")

	if me.weap.values().all(func(w): return w == "") and not (g.squares and g.skill(me, "") >= 30) and order.style != "Grapple" and me.hold == null and threat == 0:
		var take := _find(["take"])
		if take:
			return _aside(take, "A weapon first.")

	if _force(m) == 0 and me.hold == null and m.k not in ["pin", "cradle", "ash", "beat"]:
		var until: int = maxi(g.opening(foe), foe.blind)
		var hits := _find(STRIKES).filter(func(x): return t + x.w <= until and x.power > 70 and x.chance >= 55 and _force(x) >= 2)
		if hits:
			return _aside(hits, foe.name + (" is off balance" if foe.open > t else " cannot see") + ". Take the free blow.")
	return {}


## A feint to make room for a blow that would otherwise be met, or null.
func _ruse(m: Dictionary, turn: int):
	var free: int = foe.act.at if foe.act != null else foe.next
	if _force(m) < 1.5 or foe.open > g.t or free - g.t >= m.w or _threat() > 0 or (me.recent and me.recent[0] == "feint"):
		return null
	var ruses := _find(["feint"], [m.q]).filter(func(x): return x.chance >= 55)
	return _best(ruses) if ruses and absi(hash([g.fight_seed, turn, me.name])) % 5 < {"Press": 1, "Counter": 3}.get(order.style, 2) else null


func _aside(moves: Array, why: String) -> Dictionary:
	return {"move": _best(moves), "why": why}


# ── Judging moves ───────────────────────────────────────────────

func _find(kinds: Array, parts := []) -> Array:
	return all.filter(func(m): return m.k in kinds and (parts.is_empty() or m.q in parts))


func _best(moves: Array) -> Dictionary:
	return D.sorted_by(moves, _merit, true)[0]


func _merit(m: Dictionary) -> float:
	var t: int = g.t
	var hard := _force(m)
	var value: float = m.score + hard * m.chance * 0.06
	if m.p in D.ARMS and me.load[m.p] + m.use >= 96:
		value -= 40
	if hard > 0 and t + m.w <= maxi(g.opening(foe), foe.blind):
		value += 6 + hard * 2
	var z = foe.act
	if z != null and z.group == "Strike" and hard > 0 and t + m.w < z.at:
		value += 8
	# A slow blow that she can step away from or catch is worth less.
	if g.squares and m.group == "Strike" and not g.locked() and g.top_fighter == null:
		var free: int = z.at if z != null else foe.next
		value -= clampf((m.w - maxi(free - t, 0) - 12) * 0.3, 0, 14)
	# Tired of the same trick. A plan may still need it twice.
	var again: int = me.recent.find(m.k)
	if again >= 0:
		value -= [14, 6, 3][again]
	match order.style:
		"Press": value += hard * 3 + (10 if m.k == "rush" else 0)
		"Counter": value -= (m.w + m.r) * 0.12
		"Dirty": value += 14 if m.k in ["bite", "ash", "stool", "kick", "elbow", "shove"] else 0
	return value


func _force(m: Dictionary) -> float:
	return (5.0 if m.k in D.LOCKS else 3.5 if m.k in D.ENTRIES else D.BASE_FORCE.get(m.k, 0.0) * m.get("through", 1.0)) * m.power / 100


## The force of the blow she has started, weighed by its chance.
func _threat() -> float:
	var z = foe.act
	return _force(z) * z.chance / 100.0 if z != null and z.group == "Strike" and z.at > g.t else 0.0


static func _harm(a) -> float:
	return a.harm.values().reduce(func(n, x): return n + x, 0.0)


func _free_hand() -> bool:
	return D.ARMS.any(func(p): return me.weap[p] == "" and g.ok(me, p) and not g._occupied(me, foe, p))


func _armed_arm() -> String:
	for p in D.ARMS:
		if foe.weap[p] != "":
			return p
	return ""


func _arm() -> String:
	return _part(D.ARMS, _armed_arm())


func _leg() -> String:
	return _part(D.LEGS, "")


## The limb to go for: the player's choice, the one already held, then the best sound one.
func _part(limbs: Array, first: String) -> String:
	if order.focus in limbs and not g.broken(foe, order.focus):
		return order.focus
	if me.hold != null and me.hold.q in limbs:
		return me.hold.q
	var sound := limbs.filter(func(p): return not g.broken(foe, p))
	if sound.is_empty():
		return limbs[0]
	if first in sound and foe.harm[first] >= foe.harm[sound[-1]] - 1:
		return first
	return D.sorted_by(sound, func(p): return foe.harm[p], true)[0]
