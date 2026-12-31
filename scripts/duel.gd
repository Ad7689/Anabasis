extends RefCounted
## The combat simulation. No nodes, no drawing. One instance is one bout.
##
## Fighters are dictionaries so a whole turn can be copied for Go back.
## Compare fighters with is_same(), since == compares dictionary contents.
## tests/parity checks this file against the original JavaScript, so any
## deliberate rule change will show up there.

const D = preload("res://scripts/data.gd")
const ARMS := D.ARMS
const LEGS := D.LEGS
const LIMBS := D.LIMBS
const ENTRIES := D.ENTRIES
const LOCKS := D.LOCKS

# Setup, read by start().
var selection := {"style": "Duelist", "weapon": "sabre"}
var specs := [{"body": D.PHYSIQUE.Average.duplicate()}, {"body": D.PHYSIQUE.Average.duplicate()}]
var kit := "hatchet"          ## The sandbox opponent's weapon.
var requested_seed = null     ## null picks a random seed.
var ambush := false           ## Mara joins the sandbox bout.

# The live bout.
var t := 0                    ## Clock in ticks.
var d := 1                    ## Distance, an index into D.RANGES.
var you
var foe
var flank = null              ## The unfocused second opponent.
## The original calls every opponent "her". Only the comparison with it still does.
static var vintage := false
var feet := {}                ## Floor tile of "you" and "foe", and the "way" from you to her. Only for the picture: no rule reads it.
var side := Vector2.ZERO      ## The way the player chose to go around, while their move plays. Only for the picture.
var squares := false          ## True in square_duel.gd, where the tiles are real.
var posts := [Vector2(0, 1), Vector2(6, 1)]
var dropped := []             ## Floor tile of each weapon in floor_items.
var top_fighter = null
var pinned_until := 0
var floor_items := []
var loose := []               ## Construction data parallel to floor_items.
var ash := true
var stool := true
var arena := false
var expert := true            ## Show exact numbers in the narration.
var entries_log := []
var seq := 0
var turn := 0
var mode := ""                ## "" is an ordinary bout. Otherwise a drill name.
var lesson := false           ## The player is still following the guided steps.
var fight_seed := 0
var fixed_rand = null         ## Tests force rolls with this.
var _rng := 0


func rand() -> float:
	if fixed_rand != null:
		return fixed_rand
	_rng = (1664525 * _rng + 1013904223) & 0xFFFFFFFF
	return _rng / 4294967296.0


# ── Setup ───────────────────────────────────────────────────────

func new_fighter(fighter_name: String, weapon: String) -> Dictionary:
	var tissue := {}
	for q in D.PARTS:
		for x in D.ZONES[q]:
			tissue[x] = {"shock": 0.0, "layers": {}, "damage": {}, "lost": false, "disabled": false}
	var harm := {}
	for q in D.PARTS:
		harm[q] = 0.0
	var load_ := {}
	for p in LIMBS:
		load_[p] = 0.0
	return {
		"name": fighter_name, "style": "", "build": null, "gear": {}, "plates": {}, "shield": 0,
		"wounds": [], "tissue": tissue, "harm": harm, "blood": 100.0, "last_loss": 100.0, "marks": [], "pain": 0, "blackout": "",
		"weap": {"R arm": weapon, "L arm": ""}, "load": load_, "fat": 0.0, "coat": 1.0,
		"down": false, "post": false, "hold": null, "tie": null, "counter": null, "act": null, "next": 0,
		"wide": 0, "flank": 0, "space": 0, "brace": 0, "guard": 0, "guard_arm": "", "cover": 0, "blind": 0, "open": 0, "turned": 0,
		"recent": [], "count": 0,
	}


func equip(a, i: int, build: Dictionary) -> void:
	a.shield = 100 if build.get("shield", 0) else 0
	a.plates = {}
	if i:
		var s: int = build.get("style", 0)
		a.style = D.STYLES.keys()[s - 1] if s > 0 else ""
	a.gear = {"R arm": forge(a.weap["R arm"], build)}
	a.build = build.duplicate(true)


static func forge(w: String, x: Dictionary):
	if w == "":
		return null
	var size: Array = D.DIMENSIONS[w]
	var l: float = [1.0, 0.85, 1.14][x.get("length", 0)]
	var balance: float = [1.0, 0.88, 1.19][x.get("balance", 0)]
	var metal: int = x.get("metal", 0)
	var weight: float = l * [1.0, 0.84, 1.24][x.get("bulk", 0)] * [1.0, 0.97, 1.1, 0.6, 0.5][metal]
	return {"cm": D.jround(size[0] * l), "grams": D.jround(size[1] * weight), "inertia": weight * l * l * balance,
		"impact": sqrt(weight * balance), "edge": [1.0, 0.88, 0.94, 1.1, 0.75][metal], "reach": l - 1}


## Modes are "", "disarm", "throws", "arms", "legs", "hand", "blood", "rush" and "inside".
## A match dictionary from the career overrides the sandbox choices.
func start(new_mode := "", bout = null) -> void:
	mode = new_mode
	arena = bout != null
	fixed_rand = null
	flank = null
	top_fighter = null
	pinned_until = 0
	t = 0
	seq = 0
	turn = 0
	d = 1
	floor_items = []
	loose = []
	dropped = []
	feet = {"you": Vector2(2, 3), "foe": Vector2(4, 3), "way": Vector2.RIGHT}
	ash = true
	stool = true
	entries_log = []
	lesson = mode in ["disarm", "throws", "arms", "legs", "hand"]
	if mode == "" and bout == null and ambush:
		flank = new_fighter("Mara", "dagger")
		flank.build = {"body": D.PHYSIQUE.Wiry.duplicate()}
		flank.gear = {"R arm": forge("dagger", {})}
		flank.next = 82
	you = new_fighter("You", "sabre" if mode != "" else selection.weapon)
	you.style = "" if mode != "" else selection.style
	foe = new_fighter("Orra", "hatchet")
	if mode != "":
		fight_seed = 1
	elif bout == null and requested_seed != null:
		fight_seed = requested_seed
	elif bout != null and bout.has("seed"):
		fight_seed = bout.seed
	else:
		fight_seed = randi()
	_rng = fight_seed

	match mode:
		"blood":
			you.style = "Duelist"
			foe.next = 40
			var wound := injury(foe, "L leg", 5.2, _strike("heavy", "left thigh", "sabre"))
			_log("You", "Your sabre catches Orra’s left thigh.", wound)
		"rush", "inside":
			var defend := mode == "rush"
			you = new_fighter("You", "spear" if defend else "dagger")
			you.style = "Vanguard" if defend else "Duelist"
			foe = new_fighter("Orra", "dagger" if defend else "spear")
			d = 3 if defend else 2
			commit(foe, _find(moves(foe, you), "rush" if defend else "plant"))
		"hand":
			you.style = "Brawler"
			d = 0
			foe.next = 58
			var wound := injury(you, "R hand", 3.2, _strike("cut", "right thumb", "hatchet"))
			_log("Orra", "Orra catches your sword hand with " + ("her" if vintage else "their") + " hatchet.", wound)
		"legs":
			you = new_fighter("You", "")
			you.style = "Wrestler"
			d = 0
			foe.next = 45
		"arms":
			you = new_fighter("You", "")
			you.style = "Brawler"
			d = 0
			top_fighter = you
			foe.next = 67
		"throws":
			d = 0
			you.hold = {"p": "L arm", "q": "R arm", "extra": ""}
			commit(foe, _find(moves(foe, you), "escape"))
		_:
			if bout != null:
				you = new_fighter("You", bout.weapon)
				you.style = bout.style
				equip(you, 0, bout.build)
				foe = new_fighter(bout.enemy.name, bout.enemy.weapon)
				equip(foe, 1, bout.enemy.build)
				d = maxi(reaching(you), reaching(foe))
			elif mode == "":
				foe.weap["R arm"] = kit
				equip(you, 0, specs[0])
				equip(foe, 1, specs[1])
				d = maxi(reaching(you), reaching(foe))
			if bout == null and (mode != "" or requested_seed != null):
				var options := moves(foe, you)
				var m = _find(options, "heavy", "ribs")
				if m == null:
					m = _find(options, "thrust", "ribs")
				if m == null:
					m = _find(options, "rush")
				commit(foe, m if m != null else options[0])
	var apart := _apart()
	feet = {"you": Vector2(ceili((6 - apart) / 2.0), 3), "way": Vector2.RIGHT}
	feet.foe = feet.you + Vector2(apart, 0)
	advance()


func _strike(k: String, site: String, weapon := "") -> Dictionary:
	return {"k": k, "site": site, "landed": "", "weapon": weapon}


static func _find(list: Array, k: String, q = null, p = null):
	for m in list:
		if m.k == k and (q == null or m.q == q) and (p == null or m.p == p):
			return m
	return null


## The guided move for the current step of a drill, or null.
func hint():
	var step := []
	if mode in ["rush", "inside"] and turn == 0:
		step = ["plant" if mode == "rush" else "beat"]
	elif mode == "hand" and turn == 0:
		step = ["elbow", "head", "R arm"]
	elif lesson:
		var steps := lesson_steps()
		if turn < steps.size():
			step = steps[turn]
	if step.is_empty():
		return null
	step = step + [null, null]
	return _find(moves(you, foe), step[0], step[1], step[2])


func lesson_steps() -> Array:
	match mode:
		"legs": return [["single", "R leg"], ["kneebar", "R leg"]]
		"arms": return [["cradle", "R arm"], ["armbar", "R arm"]]
		"throws": return [["drag"], ["hip"], ["pin"]]
		"disarm": return [["close"], ["grab", "R arm"], ["bite", "R hand"]]
	return []


## Commits the player's choice and runs the clock to their next decision.
func play(m: Dictionary, aimed := false) -> void:
	var steps := lesson_steps()
	if aimed or turn >= steps.size() or m.k != steps[turn][0] or (mode == "disarm" and turn == 1 and m.q != "R arm"):
		lesson = false
	turn += 1
	commit(you, m)
	advance()


## The random stream is left out on purpose, so retrying a move gets fresh rolls.
func snapshot() -> Dictionary:
	return {"t": t, "d": d, "you": you.duplicate(true), "foe": foe.duplicate(true),
		"flank": flank.duplicate(true) if flank != null else null,
		"floor_items": floor_items.duplicate(), "loose": loose.duplicate(true), "feet": feet.duplicate(), "dropped": dropped.duplicate(), "ash": ash, "stool": stool, "seq": seq,
		"lesson": lesson, "turn": turn, "pinned_until": pinned_until,
		"top": 0 if top_fighter == null else 1 if is_same(top_fighter, you) else 2, "log_size": entries_log.size()}


func restore(s: Dictionary) -> void:
	for key in ["t", "d", "you", "foe", "flank", "floor_items", "loose", "feet", "dropped", "ash", "stool", "seq", "lesson", "turn", "pinned_until"]:
		set(key, s[key])
	top_fighter = [null, you, foe][s.top]
	entries_log.resize(s.log_size)


# ── Body state ──────────────────────────────────────────────────

func stat(a, i: int) -> int:
	return 0 if a.build == null else int(a.build.body[i]) - D.PHYSIQUE.Average[i]


func mass(a) -> float:
	return 78.0 + stat(a, D.WEIGHT)


func muscle(a) -> float:
	return stat(a, D.STRENGTH) + D.bound((mass(a) * (0.8 - stat(a, D.BODY_FAT) / 100.0) - 62.4) * 0.65, 18)


func damaged(a, x: String) -> bool:
	return a.tissue[x].disabled


func sight(a) -> int:
	return int(damaged(a, "right eye")) + int(damaged(a, "left eye"))


func lungs(a) -> int:
	return int(a.tissue["right ribs"].layers.has("lung")) + int(a.tissue["left ribs"].layers.has("lung"))


## Percent of starting blood lost per 100 ticks.
func loss(a) -> int:
	var sum := 0
	for w in a.wounds:
		sum += w.bleed
	return sum


func no_grip(a, p: String) -> bool:
	var z: Array = D.ZONES[D.hand(p)]
	if damaged(a, z[0]) or damaged(a, z[1]):
		return true
	var n := 0
	for i in range(2, z.size()):
		n += int(damaged(a, z[i]))
	return n >= 2


## True when a limb or hand no longer works. Head and torso are never "broken".
func broken(a, p: String) -> bool:
	if p in ARMS or p in LEGS:
		for x in D.ZONES[p]:
			if damaged(a, x):
				return true
		return p in LEGS and damaged(a, "pelvis")
	if p.contains("hand"):
		return no_grip(a, p[0] + " arm")
	return false


func ok(a, p: String) -> bool:
	return not broken(a, p) and not no_grip(a, p)


func grounded(a) -> bool:
	return broken(a, "R leg") and broken(a, "L leg")


## Why a fighter is out of the bout, or "".
func out(a) -> String:
	if a.blackout != "":
		return a.blackout
	if a.blood <= 35:
		return "unconscious from blood loss"
	if a.pain >= 100:
		return "overcome by pain"
	if lungs(a) == 2:
		return "unable to draw another breath"
	return ""


func finished() -> bool:
	return out(you) != "" or out(foe) != ""


func impairment(a, p: String, k: String) -> float:
	var n: int = int(a.pain / 12.0) + sight(a) * 12 + int(floor((100 - a.blood) / 4))
	var extra := 0.0
	if k == "bite":
		extra = a.tissue.teeth.shock * 3
	var lame := int(broken(a, "R leg")) + int(broken(a, "L leg"))
	if top_fighter == null and k in ["close", "back", "brace", "duck", "shove"] and lame:
		n += 23
	if p in LEGS:
		n += lame * 12
	if p in ARMS:
		for x in D.ZONES[D.hand(p)]:
			n += 7 * int(damaged(a, x))
	return minf(65, n + extra)


## Remaining drive, grip and feeling in a limb, each 0 to 100.
func ability(a, p: String) -> Dictionary:
	var arm := p in ARMS
	var drive := 100.0
	var grip := 100.0
	var feel := 100.0
	for x in D.ZONES[p] + (D.ZONES[D.hand(p)] if arm else []):
		var r: Dictionary = a.tissue[x]
		var v: Dictionary = r.damage
		var hand_site: bool = D.is_digit(x) or x.ends_with("palm")
		var worn: float = v.get("muscle", 0.0) * 13 + v.get("bone", 0.0) * 7 + v.get("motor nerve", 0.0) * 21 + v.get("tendon", 0.0) * 17
		if not hand_site:
			drive -= worn + (22 if r.layers.get("ligament", "") == "strained" else 0)
		grip -= worn * (1.0 if hand_site or x.ends_with("forearm") else 0.35) + (23 if r.disabled and hand_site else 0)
		feel -= v.get("sensory nerve", 0.0) * 24
	return {"drive": 0 if broken(a, p) else _percent(drive), "grip": _percent(grip) if arm and ok(a, p) else 0, "feel": _percent(feel)}


func _percent(x: float) -> int:
	return clampi(D.jround(x), 0, 100)


func capacity(a, k: String, p: String, info) -> int:
	if info == null:
		return 100
	if k in ["elbow", "shove", "guard"]:
		return info.drive
	if k == "double":
		return mini(info.drive, ability(a, off_arm(a)).drive)
	if p in ARMS:
		return mini(info.drive, info.grip)
	return info.drive


func pinned(a) -> bool:
	return top_fighter != null and not is_same(a, top_fighter) and pinned_until > t


func reaching(a) -> int:
	var n := 1
	for p in ARMS:
		if ok(a, p):
			n = maxi(n, D.REACH[a.weap[p]])
	return n


func spear_hand(a) -> String:
	for p in ARMS:
		if a.weap[p] == "spear" and ok(a, p):
			return p
	return ""


func ready_point(a) -> bool:
	return spear_hand(a) != "" and a.wide <= t and d >= 2


func advancing(m) -> bool:
	return m != null and m.k in ["rush", "careful", "close", "tackle"]


func shielded(a) -> bool:
	return a.shield > 0 and ok(a, off_arm(a))


## The stronger hand. The original rules only know right-handed fighters.
func main_arm(_a) -> String:
	return "R arm"


func off_arm(a) -> String:
	return "L arm" if main_arm(a) == "R arm" else "R arm"


func other(a):
	return foe if is_same(a, you) else you


static func _act_kind(a) -> String:
	return a.act.k if a.act != null else ""


static func _hold(a, key: String) -> String:
	return a.hold[key] if a.hold != null else ""


# ── Effort, training and equipment ──────────────────────────────

func blood_cost(a) -> float:
	return 1 + (100 - a.blood) / 50.0


## Fatigue is spent after the attempt. Preview and resolution use the same curve.
func exertion(a, k: String, p: String, c: int) -> Dictionary:
	var local: float = maxf(a.load["R arm"], a.load["L arm"]) if k == "double" else a.load.get(p, 0.0)
	var multiplier := blood_cost(a)
	var strain: float = maxf(0, a.fat - 12) * 0.53 + maxf(0, local - 15) * 0.47
	return {"power": maxi(30, 100 - D.jround(strain * 0.85)) if k in D.IMPACTS else 100, "penalty": D.jround(0.53 * strain),
		"multiplier": multiplier, "spend": D.jround(c * (0.73 + 0.22 * lungs(a)) * multiplier), "use": D.jround(c * 1.62 * multiplier),
		"support": "", "function_loss": 0}


func training(a, k: String) -> bool:
	match a.style:
		"Wrestler": return k in D.GRAPPLE_KINDS
		"Brawler": return k in ["jab", "double", "kick", "bite", "ash", "stool", "shove"]
		"Vanguard": return k in ["heavy", "smash", "guard", "shove"]
		"Duelist": return k in ["close", "back"]
	return false


func discipline(a, k: String, p: String, group: String) -> int:
	if k in D.GRAPPLE_KINDS or k == "shove":
		return 4
	if group == "Footwork":
		return 5
	if group != "Strike":
		return -1
	var w: String = a.weap.get(p, "")
	if k in ["kick", "elbow", "bite", "double"] or w == "":
		return 3
	return 1 if w == "spear" else 2 if w in ["hatchet", "mace"] else 0


func experience(a, k: String, p: String, group: String) -> int:
	var j := discipline(a, k, p, group)
	if a.build == null or j < 0:
		return 0
	return int(j in D.HISTORIES[a.build.get("past", 0)][1]) + int(a.build.get("study", 0) == j + 1)


func gear_effect(a, p: String, k: String, e: Dictionary) -> float:
	var g = a.gear.get(p)
	if g == null or k not in ["thrust", "plant", "stab", "cut", "heavy", "blunt", "smash", "hook"]:
		return 1.0
	var swing: float = D.bound((g.inertia - 1) * (1 - stat(a, D.STRENGTH) * 0.01), 0.92)
	e.use = D.jround(e.use * (1 + swing * 0.55))
	e.power = D.jround(e.power * g.impact * (g.edge if k in ["thrust", "plant", "stab", "cut", "heavy"] else 1.0))
	return 1 + swing * 0.39


## How much two bodies favor the acting fighter in a contested move.
func contest(a, b, k: String) -> float:
	var load_ := mass(a) - mass(b)
	var grip: int = stat(a, D.GRIP) - stat(b, D.GRIP)
	var drive := muscle(a) - muscle(b)
	if k in ["grab", "strip", "escape", "hook", "cradle", "wrench", "bind"]:
		return D.bound(0.24 * grip + 0.06 * drive, 17)
	if k in LOCKS:
		return D.bound(0.13 * grip + 0.12 * drive, 14)
	if k in ["pin", "bridge", "roll", "rise", "tackle", "shove", "shrimp", "press"]:
		return D.bound(0.36 * load_ + 0.14 * drive, 22)
	if k in ["hip", "shoulder", "single", "drag"]:
		return D.bound(0.19 * load_ + 0.2 * drive + 0.07 * grip, 19)
	if k in ["trip", "sacrifice"]:
		return D.bound(0.06 * load_ + 0.08 * drive + 0.07 * grip, 10)
	return 0.0


func _physical(a, b, k: String, e: Dictionary) -> void:
	if k in ["hip", "shoulder", "bridge", "rise", "roll", "drag", "single"]:
		e.spend = D.jround(e.spend * (1 + D.bound((mass(b) - mass(a) - muscle(a)) * 0.007, 0.55)))
	if k in D.IMPACTS and k != "bite":
		var weight: float = 0.002 * stat(a, D.WEIGHT) if k in ["kick", "jab", "double", "tackle", "shove"] else 0.0
		e.power = D.jround(e.power * (1 + D.bound(0.003 * muscle(a) + weight, 0.23)))


func chance_for(a, b, k: String, base: int, cost: float, q: String) -> int:
	if base == 100:
		return 100
	var raw: float = base - cost * 0.68 + floorf(b.fat / 11) + 13 * int(b.open > t) + 10 * int(b.blind > t) - 20 * int(a.blind > t) \
		- 11 * int(a.open > t) - 24 * int(b.guard > t) + minf(9, 2 * b.harm.get(q, 0.0))
	raw += stat(a, D.COORDINATION) * 0.22 - stat(b, D.REFLEXES) * 0.1 + (-stat(b, D.FLEXIBILITY) * 0.28 if k in LOCKS else 0.0)
	raw += contest(a, b, k)
	if k in ENTRIES:
		raw += 19 * int(a.flank > t) - 26 * int(b.brace > t) - 10 * int(b.hold != null) + 7 * (int(broken(b, "R leg")) + int(broken(b, "L leg")))
	if top_fighter != null:
		if k in ["bridge", "shrimp", "roll", "rise"]:
			raw += 16 if a.space > t else 0
		elif is_same(top_fighter, a):
			raw += 17 if pinned(b) else 7
		else:
			raw += -18 if pinned(a) else -8
	if k == "escape" and b.hold != null:
		if b.hold.extra != "":
			raw -= 18
		raw -= maxf(0, 12 - floorf(b.load[b.hold.p] / 5))
	return D.jround(clampf(65 + (raw - 65) * 0.84, 14, 95))


# ── Legal moves ─────────────────────────────────────────────────

func moves(a, b, resolving := false) -> Array:
	var c := {"a": a, "b": b, "resolving": resolving, "list": [], "stats": {}, "supports": [], "feet": []}
	for p in ARMS + LEGS:
		c.stats[p] = ability(a, p)
	var free := []
	for p in ARMS:
		if ok(a, p) and not _occupied(a, b, p):
			free.append(p)
		if not broken(a, p) and _hold(b, "q") != p:
			c.supports.append(p)
	for p in LEGS:
		if not broken(a, p):
			c.feet.append(p)
	if c.feet.size() == 2 and a.load["L leg"] < a.load["R leg"]:
		c.feet.reverse()
	var feet: Array = c.feet
	var foot: String = feet[0] if feet else ""

	_grapple_moves(c, free, foot)
	_reactions(c, free)
	if is_same(a, you) and can_turn() and (resolving or foe.next > t + 5):
		_add(c, "pivot", "Turn", foot, "", 5, 9, 5, 100, 49, "Footwork")
	_bind_moves(c, free)
	if shielded(a) and _hold(b, "q") != off_arm(a):
		_add(c, "shield", "Shield", off_arm(a), "", 7, 42, 12, 100, 83 if b.act != null and b.act.group == "Strike" else 22, "Footwork")
		_add(c, "discard", "Discard", off_arm(a), "", 4, 2, 0, 100, 1, "Gear")
	_add(c, "rest", "Catch breath", "", "", 32, 16, 0, 100, 2 + a.fat * 0.65 + a.load.values().max() * 0.24, "Footwork")
	if b.hold != null:
		_add(c, "escape", "Tear free", foot, "", 36, 14, 10, 84, 81, "Grapple")
	if a.hold != null:
		_hold_moves(c, free)
	_travel_moves(c, foot)
	if top_fighter == null and d < 2:
		if _any_ok(a, c.supports):
			_add(c, "shove", "Slam into post" if b.post else "Drive to post", _hold(a, "p") if a.hold != null else (free[0] if free else ""), "",
				31, 23, 17, 72, 75 if b.post else 49, "Tavern")
		for p in feet:
			for q in LEGS + ["ribs"]:
				if not broken(b, q):
					_add(c, "kick", p[0] + " kick at " + q, p, q, 37, 30, 22, 68, 46)
	if d == 0 and not damaged(a, "jaw") and not damaged(a, "teeth"):
		for q in ["head", "R hand", "L hand", "R arm", "L arm"]:
			if broken(b, q):
				continue
			var caught := false
			for x in [_hold(a, "q"), _hold(b, "p")]:
				if x in ARMS and (q == x or q == D.hand(x)):
					caught = true
			_add(c, "bite", "Bite " + q, "jaw", q, 19, 20, 23, 87 if caught else 52, 87 if caught else 37, "Grapple")
	if d == 0:
		for p in ARMS:
			if not broken(a, p) and not _occupied(a, b, p):
				for q in ["head", "ribs"]:
					_add(c, "elbow", "Elbow", p, q, 19, 15, 12, 67, 43 if ok(a, p) else 82)
	for p in free:
		_hand_moves(c, free, p)
	return c.list


func _occupied(a, b, p: String) -> bool:
	return (linked(a, b) and a.tie.p == p) or (shielded(a) and p == off_arm(a)) or _hold(a, "p") == p or _hold(a, "extra") == p or _hold(b, "q") == p


func _any_ok(a, list: Array) -> bool:
	for p in list:
		if ok(a, p):
			return true
	return false


## Prices one candidate and appends it if the body can attempt it.
## w and r are wind-up and recovery ticks, cost is effort, v is tactical value.
func _add(c: Dictionary, k: String, title: String, p: String, q: String, w: int, r: int, cost: int, base: int, v: float, group := "Strike") -> void:
	var a = c.a
	var b = c.b
	var feet: Array = c.feet
	var supports: Array = c.supports
	var entry := k in ENTRIES
	var drive := entry or k == "shove"
	if grounded(a) and k in ["rise", "disengage", "stand"]:
		return
	if a.down and (entry or k in ["kick", "shove", "stool", "brace", "plant", "rush", "careful", "back", "close", "beat"]):
		return
	if b.down and (entry or k in ["shove", "brace"]):
		return
	if a.down and group == "Strike":
		base -= 14
	if drive and supports.is_empty():
		return
	if grounded(a) and k in ["roll", "bridge", "shrimp", "escape"]:
		base -= 24
		w += 12
	if feet.size() < 2 and (entry or k == "kick"):
		return
	var sound := 0
	for x in supports:
		sound += int(ok(a, x))
	if k == "shoulder" and sound < 2:
		return
	if entry and sound == 0:
		return

	var rank := experience(a, k, p, group)
	if rank and k != "rest":
		w = maxi(1, D.jround(w * (1 - 0.06 * rank)))
		if base < 100:
			base = mini(99, base + rank * 4)
	var trained := training(a, k)
	if trained:
		match a.style:
			"Wrestler":
				w = D.jround(w * 0.8)
				cost = D.jround(cost * 0.75)
			"Duelist":
				w = D.jround(w * 0.75)
			"Brawler":
				w = D.jround(w * 0.85)
			"Vanguard":
				if k == "guard":
					r += 25
				else:
					r = D.jround(r * 0.75)
				if k in ["heavy", "smash"]:
					cost = D.jround(cost * 0.75)

	var e := exertion(a, k, p, cost)
	if a.build != null:
		e.spend = D.jround(e.spend * (1 + a.build.get("armor", 0) * 0.12 + (0.06 if shielded(a) else 0.0)))
	var tempo := gear_effect(a, p, k, e)
	if tempo != 1:
		w = D.jround(w * tempo)
		r = D.jround(r * tempo)
	if a.build != null and k != "rest":
		w = maxi(1, D.jround(w * (1 - stat(a, D.REFLEXES) * 0.004)))
		e.spend = D.jround(e.spend * (1 - stat(a, D.CARDIO) * 0.008))
		e.use = D.jround(e.use * (1 - stat(a, D.MUSCULAR) * 0.008))
	var info = c.stats.get(p)
	var control := capacity(a, k, p, info)
	if control < 100 and cost:
		e.power = D.jround(e.power * (0.25 + 0.75 * control / 100))
		e.function_loss = 100 - control
	if _hold(a, "extra") != "" and (k in LOCKS or entry):
		base += 12
		e.power = mini(100, e.power + 15)
		e.support = "Two hands"
	var leverage := 1.0
	if drive and sound < 2:
		leverage *= 0.62
		e.support = "One arm"
	if k == "shove" and feet.size() < 2:
		leverage *= 0.55
		e.support = "One arm and one leg" if e.support != "" else "One leg"
	if leverage < 1:
		base -= D.jround((1 - leverage) * 52)
		e.power = D.jround(e.power * leverage)

	var strain: float = (100 - control) * 0.38 + (100 - (info.feel if info != null else 100)) * 0.16 + impairment(a, p, k) + minf(14, a.harm.get(p, 0.0) * 3)
	if p in ARMS:
		strain += minf(16, a.harm[D.hand(p)] * 4)
	if p in LEGS:
		strain += minf(18, a.harm["R leg"] * 2 + a.harm["L leg"] * 2)
	if _act_kind(b) == "careful" and group == "Strike":
		base -= 24
	if _act_kind(b) == "rush" and k in ["thrust", "plant"]:
		base += 8
	_physical(a, b, k, e)
	if group == "Strike" and d > 0 and a.weap.has(p) and d == D.REACH[a.weap[p]]:
		var g = a.gear.get(p)
		strain -= D.bound(stat(a, D.HEIGHT) * 0.14 + (g.reach if g != null else 0.0) * 36, 9)
	var chance := chance_for(a, b, k, base, strain, q)
	var deduction: int = 0 if base == 100 else mini(e.penalty, maxi(0, chance - 6))
	chance -= deduction
	if k != "rest":
		w = int(floor(w * (1 + strain / 60 + e.penalty / 95.0)))
	if not c.resolving and k in ["parry", "evade"] and t + w >= b.act.at:
		return

	var armed_hand: bool = q.contains("hand") and b.weap[q[0] + " arm"] != ""
	var score: float = (v + minf(18, 4 * b.harm.get(q, 0.0)) + (14 if armed_hand else 0)) * chance / 100 - (w + r) * 0.095
	var z = b.act
	if z != null and w < z.at - t and z.base < 100:
		if k == "guard" and z.at - t <= w + r:
			score += 31
		if k in ["back", "close"] and z.k in ["cut", "heavy", "grab", "bite"]:
			score += 36
		if k == "grab" and q == z.p:
			score += 50
	score *= 0.35 + 0.65 * e.power / 100
	e.merge({"deduction": deduction, "trained": trained, "precise": a.style == "Duelist", "k": k, "title": title, "p": p, "q": q,
		"w": w, "r": r, "c": cost, "base": base, "chance": chance, "score": score, "group": group, "site": "", "landed": "",
		"id": "|".join([k, p, q, title])})
	c.list.append(e)


func _hold_moves(c: Dictionary, free: Array) -> void:
	var a = c.a
	var hold: Dictionary = a.hold
	var spare := _empty_hand(a, free)
	if spare != "" and hold.extra == "":
		_add(c, "reinforce", "Reinforce", spare, hold.q, 12, 7, 6, 94, 70, "Grapple")
	if hold.extra != "":
		_add(c, "loosen", "Loosen", "", hold.q, 3, 1, 0, 100, 5, "Grapple")
	_add(c, "release", "Release grip", "", hold.q, 4, 2, 0, 100, 5, "Grapple")
	if broken(c.b, hold.q):
		return
	var on_top := is_same(top_fighter, a)
	if hold.q in LEGS:
		var bonus := 7 if on_top else 0
		_add(c, "kneebar", "Kneebar", hold.p, hold.q, 26, 20, 17, 68 + bonus, 96, "Grapple")
		_add(c, "ankleLock", "Ankle lock", hold.p, hold.q, 19, 15, 12, 64 + bonus, 85, "Grapple")
	else:
		var bonus := 7 if on_top else 6 if a.flank > t else 0
		_add(c, "armbar", "Armbar", hold.p, hold.q, 23, 22, 16, 70 + bonus, 91, "Grapple")
		_add(c, "shoulderLock", "Shoulder lock", hold.p, hold.q, 30, 18, 12, 65 + bonus, 85, "Grapple")


func _empty_hand(a, free: Array) -> String:
	for p in free:
		if a.weap[p] == "":
			return p
	return ""


func _hand_moves(c: Dictionary, free: Array, p: String) -> void:
	var a = c.a
	var b = c.b
	var w: String = a.weap[p]
	var side := p[0] + " "
	_add(c, "guard", side + "guard", p, "", 8, 45, 11, 100, 32, "Footwork")
	if w != "":
		_add(c, "drop", "Drop " + w, p, "", 3, 1, 0, 100, 1, "Gear")
		for q in free:
			if a.weap[q] == "":
				_add(c, "swap", "Pass " + w + " to " + q, p, q, 18, 8, 3, 100, 10 + (a.load[p] - a.load[q]) * 0.8, "Gear")
	else:
		if not pinned(a):
			var seen := {}
			for item in floor_items:
				if not seen.has(item):
					seen[item] = true
					_add(c, "take", side + "take " + item, p, item, 32, 18, 8, 100, 15 if a.weap["R arm"] + a.weap["L arm"] != "" else 72, "Gear")
		if top_fighter == null and ash and d < 2:
			_add(c, "ash", side + "fling ash", p, "", 18, 12, 7, 84, 56, "Tavern")
		if stool and d == 1:
			_add(c, "stool", side + "throw stool", p, "ribs", 42, 24, 23, 79, 53, "Tavern")
		if d == 0 and top_fighter == null and a.hold == null:
			for q in ARMS:
				if not broken(b, q) and _hold(b, "p") != q and _hold(b, "extra") != q:
					_add(c, "grab", side + "grab " + q, p, q, 20, 12, 12, 80, 82 if b.weap[q] != "" else 44, "Grapple")
	if d <= D.REACH[w]:
		for q in D.PARTS:
			if not broken(b, q):
				_weapon_moves(c, w, p, q, 86 if q == "ribs" else 63 if q == "head" else 59 if q.contains("hand") else 75, free)


func _weapon_moves(c: Dictionary, w: String, p: String, q: String, base: int, free: Array) -> void:
	var a = c.a
	var side := p[0] + " "
	var offer := func(k: String, time: int, recovery: int, effort: int, accuracy: int, value: float) -> void:
		_add(c, k, side + w + " " + k + " " + q, p, q, time, recovery, effort, base + accuracy, value)
	if w == "spear":
		if d < 2:
			offer.call("jab", 18, 14, 9, -3, 48)
		elif a.wide <= t:
			offer.call("thrust", 18, 25, 15, -6 if d == 3 else 0, 80)
		return
	if w == "dagger":
		offer.call("stab", 24 if d else 17, 15, 12, -5 if d else 5, 47 if d else 66)
		return
	if w != "" and d >= 1:
		if w == "mace":
			offer.call("blunt", 39, 30, 21, -2, 59)
			offer.call("smash", 62, 46, 33, -12, 80)
			return
		var hatchet := w == "hatchet"
		offer.call("cut", 41 if hatchet else 36, 31 if hatchet else 27, 23 if hatchet else 20, 0, 57)
		offer.call("heavy", 66 if hatchet else 61, 42, 34, -11, 74)
		if hatchet and q.contains("hand") and other(a).weap[q[0] + " arm"] != "":
			offer.call("hook", 29, 21, 15, 5, 83)
		return
	_add(c, "jab", side + ("pommel" if w != "" else "punch") + " at " + q, p, q, 21, 17, 14, base, 41)
	if w == "" and p == main_arm(a) and free.size() == 2 and a.weap[off_arm(a)] == "":
		offer.call("double", 29, 22, 14, -3, 59)


func _travel_moves(c: Dictionary, foot: String) -> void:
	var a = c.a
	var b = c.b
	if top_fighter != null or a.hold != null or b.hold != null:
		return
	var step := func(k: String, w: int, r: int, cost: int, v: float) -> void:
		_add(c, k, k, foot, "", w, r, cost, 100, v, "Footwork")
	if d >= 2:
		step.call("rush", 36 if d == 3 else 24, 10, 17, 83 if reaching(a) < d else 31)
		step.call("careful", 51 if d == 3 else 38, 9, 11, 78 if ready_point(b) else 40)
	if d:
		step.call("close", 21 if d == 3 else 32 if d == 2 else 23, 10, 9, 61 if d > reaching(a) else 27)
	if d < 3:
		step.call("back", 20, 14, 9, 66 if reaching(a) > d and d else 21)
	if ready_point(a):
		_add(c, "plant", "Plant", spear_hand(a), "ribs", 10, 27, 15, 86, 96 if advancing(b.act) else 25)
	if ready_point(b) and d == 2:
		for p in ARMS:
			if ok(a, p):
				_add(c, "beat", "Beat", p, "", 15, 8, 10, 82 if a.weap[p] != "" else 62, 83, "Footwork")
				break


func _grapple_moves(c: Dictionary, free: Array, foot: String) -> void:
	var a = c.a
	var b = c.b
	var arm := _empty_hand(a, free)
	var grip := _hold(a, "p")
	var ready := grip if grip != "" else arm
	var offer := func(k: String, p: String, w: int, r: int, load_: int, base: int, value: float, q := "") -> void:
		_add(c, k, k, p, q, w, r, load_, base, value, "Grapple")
	if a.down:
		if not grounded(a):
			offer.call("stand", foot, 20, 10, 7, 100, 112)
		var support: String = free[0] if free else foot
		if support != "":
			offer.call("crawl", support, 35, 15, 12, 78, 52)
		return
	var open_arms := []
	for q in ARMS:
		if not broken(b, q) and _hold(b, "p") != q and _hold(b, "extra") != q:
			open_arms.append(q)
	if arm != "" and grip == "" and not pinned(a):
		for q in LEGS:
			if broken(b, q):
				continue
			if top_fighter != null:
				offer.call("cradle", arm, 18, 9, 10, 78 if is_same(top_fighter, a) else 68, 78, q)
			elif d == 0 and b.hold == null:
				offer.call("single", arm, 30, 15, 17, 62, 81, q)
	if top_fighter != null and not is_same(top_fighter, a) and not pinned(a) and arm != "" and grip == "":
		for q in open_arms:
			offer.call("grab", arm, 19, 9, 10, 72, 79, q)
	if grip != "" and b.weap.get(a.hold.q, "") != "":
		offer.call("strip", grip, 20, 13, 10, 79, 86, D.hand(a.hold.q))
	if top_fighter != null:
		if is_same(top_fighter, a):
			if not pinned(b) and ready != "":
				offer.call("pin", ready, 25, 12, 14, 76, 85)
			if a.hold == null and arm != "":
				for q in open_arms:
					offer.call("cradle", arm, 15, 9, 9, 84, 89 if b.weap[q] != "" else 53, q)
			var held: bool = b.hold != null
			offer.call("disengage", foot, 31 if held else 21, 13, 13 if held else 6, (43 if b.hold.extra != "" else 66) if held else 100, 23)
		elif pinned(a):
			offer.call("bridge", foot, 19, 8, 14, 83, 104)
		else:
			offer.call("shrimp", foot, 18, 8, 9, 83, 71)
			offer.call("roll", foot, 28, 15, 16, 52 + (13 if a.hold != null else 0) - (8 if b.hold != null else 0), 95)
			if b.hold == null:
				offer.call("rise", foot, 31, 17, 16, 69, 80)
		return
	if d >= 2:
		return
	if a.hold == null and b.hold == null and a.brace <= t + 24:
		offer.call("brace", foot, 9, 26, 6, 100, 91 if _act_kind(b) in ENTRIES else 14)
	if arm != "" and grip == "" and b.hold == null:
		offer.call("tackle", ready, 37 if d == 1 else 25, 20, 21, 52 if d == 1 else 61, 56)
	if d:
		return
	if b.hold == null or grip != "":
		offer.call("trip", foot, 26, 17, 12, 52 + (14 if grip != "" else 0), 69)
		if ready != "" and a.flank <= t + 34:
			offer.call("duck", foot, 15, 7, 7, 80, 65)
	if grip != "":
		if b.open <= t + 38:
			offer.call("drag", grip, 14, 7, 9, 83, 73)
		offer.call("hip", grip, 32, 23, 20, 55, 85)
		offer.call("shoulder", grip, 38, 29, 23, 48, 93)
		offer.call("sacrifice", grip, 24, 22, 18, 77 if _act_kind(b) in ["tackle", "jab", "grab", "shove"] else 59, 74)


## Defenses attach to one committed attack. Resolving the defense never
## cancels the attacker's effort or the time already committed to recovery.
func _reactions(c: Dictionary, free: Array) -> void:
	var a = c.a
	var b = c.b
	var z = b.act
	if a.build == null or z == null or z.group != "Strike" or d == 0 or top_fighter != null or a.hold != null or b.hold != null \
			or z.k == "plant" or z.at <= t or (a.counter != null and a.counter.number == z.n):
		return
	if z.weapon != "":
		for p in free:
			if a.weap[p] != "":
				_add(c, "parry", "Parry", p, z.p, 7, 14, 10, 77, 105, "Footwork")
	if c.feet.size() == 2 and not a.down:
		_add(c, "evade", "Evade", c.feet[0], z.p, 11, 18, 15, 72, 96, "Footwork")


func _bind_moves(c: Dictionary, free: Array) -> void:
	var a = c.a
	var b = c.b
	if a.build == null or top_fighter != null or d == 0 or d > 2 or a.hold != null or b.hold != null:
		return
	if linked(a, b):
		_add(c, "unwind", "Withdraw", a.tie.p, b.tie.p, 5, 6, 3, 100, 43, "Gear")
		_add(c, "wrench", "Disarm", a.tie.p, b.tie.p, 22, 24, 19, 58, 96, "Gear")
		_add(c, "press", "Press", a.tie.p, b.tie.p, 15, 14, 12, 76, 89, "Gear")
		return
	var advantage: bool = _parried(a, b)
	for p in free:
		if a.weap[p] == "" or D.REACH[a.weap[p]] < d:
			continue
		for q in ARMS:
			if ok(b, q) and b.weap[q] != "" and D.REACH[b.weap[q]] >= d:
				_add(c, "bind", "Bind", p, q, 6 if advantage else 15, 9, 11, 86 if advantage else 61, 113 if advantage else 56, "Gear")


# ── Suggestions and the opponent ────────────────────────────────

## Up to six varied moves, best first.
func picks(a, b) -> Array:
	var ordered: Array = D.sorted_by(moves(a, b), func(m): return _appeal(a, b, m), true)
	var selected := []
	var used := {}
	var take := func(matches: Callable) -> void:
		for m in ordered:
			if not used.has(m.k) and matches.call(m):
				selected.append(m)
				used[m.k] = true
				return
	var has := func(kinds: Array) -> bool:
		for m in selected:
			if m.k in kinds:
				return true
		return false
	var throws := ["hip", "shoulder", "sacrifice"]
	take.call(func(_m): return true)
	if linked(a, b):
		take.call(func(m): return m.k in ["wrench", "press"])
	if a.build != null and b.act != null and b.act.group == "Strike":
		take.call(func(m): return m.k in ["parry", "evade", "shield"])
	if d >= 2:
		if ready_point(a):
			take.call(func(m): return m.k == "thrust")
		if advancing(b.act):
			take.call(func(m): return m.k == "plant")
		if ready_point(b):
			take.call(func(m): return m.k == "beat")
		if reaching(a) < d or ready_point(b):
			take.call(func(m): return m.k == "careful")
			take.call(func(m): return m.k == "rush")
	if a.hold != null and not has.call(LOCKS):
		take.call(func(m): return m.k in LOCKS)
	if a.style == "Wrestler" and a.hold == null:
		take.call(func(m): return m.k == "single" or (m.k == "cradle" and m.q in LEGS))
	if b.wide > t and d == 2:
		take.call(func(m): return m.k == "rush")
	if is_same(top_fighter, a) and a.hold == null:
		take.call(func(m): return m.k == "cradle")
	if pinned(a):
		take.call(func(m): return m.k == "bridge")
	if a.hold != null and top_fighter == null:
		take.call(func(m): return m.k in throws)
	elif not has.call(ENTRIES) and (d == 0 or a.count % 3 != 2 or b.open > t):
		take.call(func(m): return m.k in ENTRIES)
	if not selected.any(func(m): return m.group == "Strike"):
		take.call(func(m): return m.group == "Strike")
	take.call(func(m): return m.k in ["drag", "duck", "grab", "shrimp", "roll", "pin", "cradle", "escape", "close"])
	take.call(func(m): return m.group in ["Footwork", "Tavern"] or m.k == "take")
	if a.hold != null and top_fighter == null:
		take.call(func(m): return m.k in throws or m.k == "trip")
	for m in ordered:
		if not used.has(m.k):
			selected.append(m)
			used[m.k] = true
	return selected.slice(0, 6)


func _appeal(a, b, m: Dictionary) -> float:
	var k: String = m.k
	var value: float = m.score
	if k == "back" and loss(b) > loss(a) + 2:
		value += 26
	if k == "rest" and loss(a) >= 5:
		value -= 18
	if m.q in LEGS and (broken(b, "R leg") or broken(b, "L leg")) and not broken(b, m.q):
		value += 24
	if k == "reinforce" and a.load[a.hold.p] > 40:
		value += 22
	var i: int = a.recent.find(k)
	if i >= 0:
		value -= [18, 10, 5][i]
	if m.trained:
		value += 16
	if k in D.SPECIAL:
		value += 11
	if advancing(b.act) and k in ["plant", "thrust"]:
		value += 45
	if k == "beat" and _act_kind(b) == "plant":
		value += 40
	if k == "close" and d == 1:
		value += 14
	if k in ["hip", "shoulder", "sacrifice"]:
		value += 11
	if k == "strip" and b.weap[m.q[0] + " arm"] == "":
		value -= 32
	if a.hold != null and k in ["duck", "drag"]:
		value += 12
	if k == "bite" and i >= 0:
		value -= 16
	if k == "grab" and b.weap.get(m.q, "") != "":
		value += 9
	if k in ENTRIES and a.flank > t:
		value += 15
	if k == "roll" and a.space > t:
		value += 25
	if k == "brace" and _act_kind(b) in ENTRIES:
		value += 15
	if a.fat > 48 and k == "rest":
		value += 25
	# Stable within a turn. A different angle or target gets a chance next turn.
	var h: int = ((a.count + 1) * 17239) & 0xFFFFFFFF
	for ch in m.id.to_utf32_buffer().to_int32_array():
		h = ((h ^ ch) * 16777619) & 0xFFFFFFFF
	return value + (h ^ (h >> 16)) % 15


## Picks among the suggestions, weighted by how good they look.
func automate(a, b) -> Dictionary:
	var options := picks(a, b)
	var weights := []
	var total := 0.0
	for m in options:
		var w: float = maxf(1, m.score)
		w = w * w * (0.38 if m.k == "tackle" else 0.55 if m.k == "bite" else 1.0) * (0.25 if a.recent and a.recent[0] == m.k else 1.0)
		weights.append(w)
		total += w
	var r := rand() * total
	for i in options.size():
		r -= weights[i]
		if r <= 0:
			return options[i]
	return options[0]


## Runs one automatic sandbox duel on a separate instance.
func simulate(seed_: int, enemy: String) -> Dictionary:
	var x = get_script().new()
	x.selection = selection.duplicate()
	x.specs = specs.duplicate(true)
	x.kit = enemy
	x.requested_seed = seed_
	x.start()
	for j in 120:
		if x.finished():
			break
		x.commit(x.you, x.automate(x.you, x.foe))
		x.advance()
	var lost: String = x.out(x.you)
	var won: String = x.out(x.foe)
	return {"seed": seed_, "result": "Orra" if lost != "" else "You" if won != "" else "Unresolved", "ticks": x.t,
		"end": lost if lost != "" else won if won != "" else "Decision limit", "blood": [D.jround(x.you.blood), D.jround(x.foe.blood)]}


# ── Committing and resolving ────────────────────────────────────

func commit(a, m: Dictionary) -> void:
	a.count += 1
	a.recent = ([m.k] + a.recent).slice(0, 3)
	a.act = m.duplicate()
	a.act.merge({"weapon": a.weap.get(m.p, ""), "verb": phrase(a, m), "at": t + m.w, "n": seq, "mid": null, "ready": 0, "expires": 0})
	seq += 1
	a.next = t + m.w + m.r
	if d == 3 and m.k in ["rush", "careful"]:
		a.act.mid = t + int(ceil(m.w * 0.45))
	if m.k == "plant":
		a.act.ready = t + m.w
		a.act.expires = t + m.w + 42
	_sync_point()


## A brace occupies one ordinary action. Its contact time tracks an incoming step.
func _sync_point() -> void:
	for a in [you, foe]:
		var m = a.act
		var z = other(a).act
		if m == null or m.k != "plant":
			continue
		var at: int = m.expires
		if advancing(z) and d >= 2 and a.wide <= t:
			var meet: int = maxi(maxi(t, m.ready), z.mid if z.mid != null else t)
			if meet < z.at and meet < m.expires:
				at = meet
		m.at = at
		a.next = at + m.r


func _crossing() -> void:
	for a in [you, foe]:
		var m = a.act
		if m != null and m.mid != null and m.mid <= t:
			m.mid = null
			if d >= 2:
				d -= 1
				a.post = false
				_step(a)
				_log(a.name, "You cross the gap." if is_same(a, you) else foe_name() + " crosses the gap.",
					"The fighters are within sword reach." if d == 2 else "The distance closes.")


func _drop(a, p: String) -> String:
	var w: String = a.weap[p]
	if w == "":
		return ""
	loose.append(a.gear.get(p))
	dropped.append(_tile(a) + feet.way * (1 if is_same(a, you) else -1) + _across())
	a.gear.erase(p)
	floor_items.append(w)
	a.weap[p] = ""
	return " The " + w + " falls to the floor."


func resolve(a, b) -> void:
	var m: Dictionary = a.act
	var k: String = m.k
	var p: String = m.p
	var q: String = m.q
	a.act = null
	var valid = null
	for x in moves(a, b, true):
		if x.id == m.id:
			valid = x
			break
	if m.site != "" and valid != null:
		valid = targeted(valid, m.site) if available(b, m, m.site) else null
	# Never increase force while winding up. Extra strain from holding can reduce it.
	m.power = mini(m.power, valid.power if valid != null else 100)
	a.fat = minf(100, a.fat + m.spend)
	if k == "double":
		a.load[off_arm(a)] = minf(100, a.load[off_arm(a)] + m.use)
	if p != "":
		a.load[p] = minf(100, a.load[p] + m.use)
	var msg := ""
	var success := false
	if k == "plant" and valid != null and t >= m.expires:
		msg = "No one steps onto the point. The spear lowers."
	elif valid == null:
		msg = _why_impossible(a, b, m)
	elif _countered(a, b, m):
		_log(a.name, report(a, m.verb, false), "The weapon glances aside." if b.counter.kind == "parry" else "The blow passes through empty air.")
		return
	else:
		if k == "ash":
			ash = false
		if k == "stool":
			stool = false
		if not _lands(a, b, m, valid):
			msg = _missed(a, b, k)
		else:
			success = true
			msg = _landed(a, b, m)

	if top_fighter == null and ((grounded(b) and not b.down) or (grounded(a) and not a.down)):
		var fallen = b if grounded(b) and not b.down else a
		_ground(a if is_same(fallen, b) else b, fallen, "collapse")
		msg += " " + ("You fall" if is_same(fallen, you) else foe_name() + " falls") + " to the floor. The fight continues on the boards."
	if top_fighter != null and grounded(top_fighter):
		var upper = b if is_same(top_fighter, a) else a
		if not grounded(upper) and success and is_same(upper, a) and q in LEGS and broken(b, q) \
				and k in ["kneebar", "ankleLock", "cut", "heavy", "jab", "stab", "smash", "blunt", "elbow", "double"]:
			top_fighter = upper
			pinned_until = 0
			msg += " The loss of support lets " + name_of(upper) + " roll on top."
	if a.tie != null and (not linked(a, b) or a.hold != null or b.hold != null or (success and k in ["close", "rush", "careful", "back"])):
		_release_bind(a, b)
	if a.hold != null and broken(b, a.hold.q):
		a.hold = null
	if b.hold != null and broken(a, b.hold.q):
		b.hold = null
	if p in ARMS and a.load[p] >= 96:
		msg += _drop(a, p)
		if _hold(a, "extra") == p:
			a.hold.extra = ""
		if _hold(a, "p") == p:
			a.hold = null
			msg += " Exhausted fingers let go."
	if expert and success and m.power <= 75:
		msg += (" Limited leverage left only " if valid.support != "" else " The move lands at ") + str(m.power) + "%" + (" force." if valid.support != "" else ".")
	_step(a, k if success else "")
	_log(a.name, report(a, m.verb, success), msg)


## The roll. A blow that lands can still end up somewhere else.
func _lands(_a, _b, _m: Dictionary, valid: Dictionary) -> bool:
	return rand() * 100 < valid.chance


func _why_impossible(a, b, m: Dictionary) -> String:
	var k: String = m.k
	if k in ["thrust", "plant"]:
		return "The point has been knocked aside." if a.wide > t else "The opponent slips inside the spear point." if d < 2 else "The spear is no longer ready."
	if m.p in ARMS and not ok(a, m.p):
		return "The injured " + D.full(m.p) + " cannot finish the move."
	if (k in ENTRIES or k == "kick") and (broken(a, "R leg") or broken(a, "L leg")):
		return "The injured leg gives way before the move can land."
	# The original also says this when a shove has no free hand behind it.
	if (b.hold != null and b.hold.q == m.p) or (k == "shove" and m.p == ""):
		return "The pinned arm cannot move."
	if d == 0 and k in ["cut", "heavy", "smash", "blunt", "thrust"]:
		return "There is no room to swing."
	return "The opening is gone."


func _missed(a, b, k: String) -> String:
	var mine := is_same(a, you)
	var msg := "The guard turns the blow aside." if b.guard > t else "The move misses."
	if k == "disengage":
		msg = "The grip holds. " + ("You stay" if mine else foe_name() + " stays") + " on top."
	if k in ["parry", "evade"]:
		a.open = t + 30
		msg = "The defense fails. The incoming blow still threatens."
	if k in ENTRIES:
		a.open = t + 62
		msg = "The braced stance holds." if b.brace > t else "The attempt leaves " + name_of(a) + " off balance."
		if k == "sacrifice":
			_ground(b, a, k)
			msg = "The roll stalls. " + ("You end" if mine else foe_name() + " ends") + " up underneath."
	if k in ["heavy", "smash", "kick", "shove"]:
		a.open = t + 65
		msg += " The miss leaves " + name_of(a) + " off balance."
	return msg


func _landed(a, b, m: Dictionary) -> String:
	var k: String = m.k
	var p: String = m.p
	var q: String = m.q
	if k in D.WRESTLING:
		return _wrestle(a, b, m)
	if k in LOCKS:
		return _joint_injury(a, b, m)
	match k:
		"hook":
			return _drop(b, q[0] + " arm")
		"rest":
			a.fat = maxf(0, a.fat - 32)
			for l in LIMBS:
				a.load[l] = maxf(0, a.load[l] - 40)
			return "Breathing steadies. Tired muscles begin to recover."
		"bind", "wrench", "press", "unwind":
			return _clash(a, b, m)
		"pivot":
			_face_side(false)
			return "You now face " + foe.name + "."
		"parry", "evade":
			a.counter = {"kind": k, "number": b.act.n, "limb": p}
			if k == "parry":
				b.open = b.act.at + 37
				return "The attacking weapon turns aside."
			a.flank = b.act.at + 50
			return "A step to the side opens a path to the flank."
		"shield":
			a.cover = a.next
			return "The shield rises into place."
		"discard":
			a.shield = 0
			return "The " + D.full(D.hand(off_arm(a))) + " is free."
		"guard":
			a.guard_arm = p
			a.guard = a.next
		"reinforce":
			a.hold.extra = p
			return "Both hands close around the limb. Escape is harder."
		"loosen":
			a.hold.extra = ""
			return "One hand stays in place."
		"release":
			a.hold = null
		"escape":
			b.hold = null
		"grab":
			if b.guard_arm == q:
				b.guard = 0
			a.hold = {"p": p, "q": q, "extra": ""}
			return "The hand is close enough to bite."
		"take":
			var i := floor_items.find(q)
			a.gear[p] = loose.pop_at(i)
			dropped.remove_at(i)
			floor_items.remove_at(i)
			a.weap[p] = q
		"drop":
			return _drop(a, p)
		"swap":
			a.gear[q] = a.gear.get(p)
			a.gear.erase(p)
			a.weap[q] = a.weap[p]
			a.weap[p] = ""
		"beat":
			b.wide = t + 49
			return "The point flies wide. There is time to get inside."
		"rush", "careful":
			a.post = false
			d -= 1
			return "The gap closes to arm’s length." if d == 1 else "One step remains to reach close quarters."
		"close":
			a.post = false
			if b.down and d == 1:
				_ground(a, b, "return")
				return _back_on_top(a)
			d -= 1
			return "" if d else "There is no room to swing a weapon."
		"back":
			a.flank = 0
			b.flank = 0
			a.post = false
			b.post = false
			d += 1
			return "A gap opens."
		"ash":
			b.blind = t + 102
			return "Grey ash fills the air. Eyes sting and water."
		"shove":
			a.flank = 0
			b.flank = 0
			var msg := "Boots skid until the post breaks the fall."
			if b.post:
				msg = "The back of the head strikes the oak." + injury(b, "head", 3 * m.power / 100.0, m)
			b.open = t + D.jround(0.9 * m.power)
			b.post = true
			a.post = false
			b.hold = null
			a.hold = null
			d = 1
			return msg
		_:
			return _hit(a, b, m)
	return ""


func _hit(a, b, m: Dictionary) -> String:
	var k: String = m.k
	var q: String = m.q
	var msg := ""
	var n: float = D.BASE_FORCE[k]
	if k == "stab" and d == 0:
		n = 3
	if a.style == "Brawler" and (k in ["kick", "double"] or (k == "jab" and m.weapon == "")):
		n += 1
	if a.style == "Vanguard" and k in ["heavy", "smash"]:
		b.open = maxi(b.open, t + D.jround(0.78 * m.power))
		msg = "The impact knocks " + name_of(b) + " off balance. "
	if k == "stool":
		d = 2
		msg = "The stool splinters on impact."
	var factor := _momentum(b, k)
	var strike := m
	if k == "plant":
		strike = m.duplicate()
		strike.k = "thrust"
	if b.cover > t and d > 0 and shielded(b) and _hold(a, "q") != off_arm(b) and q not in LEGS:
		b.shield = maxi(0, b.shield - int(ceil(n * 5 * m.power / 100)))
		b.load[off_arm(b)] = minf(100, b.load[off_arm(b)] + 12)
		return msg + ("The shield catches the blow." if b.shield else "The shield splits under the blow.")
	if b.build != null and b.build.get("armor", 0):
		strike.landed = _impact_site(b, q, strike)
	var hit := contact(b, strike, n * m.power / 100 * factor)
	if factor > 1:
		msg += "Forward momentum drives the blow deeper. "
	if factor < 1:
		msg += "The movement takes some force out of the blow. "
	msg += hit.note + injury(b, q, hit.force, strike)
	msg += _interrupt(b, hit.force, m)
	if k == "bite":
		if _hold(b, "extra") != "" and (q == b.hold.extra or q == D.hand(b.hold.extra)):
			b.hold.extra = ""
			msg += " The second hand lets go."
		if b.hold != null and (q == b.hold.p or q == D.hand(b.hold.p)):
			b.hold = null
			msg += " The grip breaks."
		if q.contains("hand") and m.power >= 60:
			msg += _drop(b, q[0] + " arm")
	if k in ["kick", "stool"]:
		b.open = maxi(b.open, t + D.jround(0.62 * m.power))
	return msg


func _momentum(b, k: String) -> float:
	if k not in ["plant", "thrust", "cut", "heavy", "smash", "blunt", "stab", "jab", "kick"]:
		return 1.0
	if _act_kind(b) == "back":
		return 0.78
	if not advancing(b.act):
		return 1.0
	if b.act.k == "careful":
		return 0.80
	if k == "plant":
		return 1.68
	return 1.38 if b.act.k in ["rush", "tackle"] else 1.12


func _interrupt(b, force: float, m: Dictionary) -> String:
	if not advancing(b.act) or m.k not in ["plant", "thrust", "cut", "heavy", "kick", "smash", "blunt"]:
		return ""
	if not broken(b, m.q) and force < (3.5 if m.k == "plant" else 4.0):
		return " The advance continues."
	b.fat = minf(100, b.fat + b.act.spend)
	if b.act.p != "":
		b.load[b.act.p] = minf(100, b.load[b.act.p] + b.act.use)
	b.act = null
	b.next = t + 32
	b.open = t + 45
	return " The blow stops you in your tracks." if is_same(b, you) else " " + foe_name() + " stumbles to a halt."


func _joint_injury(a, b, m: Dictionary) -> String:
	var site: String = D.full(m.q).get_slice(" ", 0) + " " + D.LOCK_SITES[m.k]
	var n: float = m.power / 100.0 * 3
	var tear: bool = b.tissue[site].shock + n >= 2.15
	var strike := m.duplicate()
	strike.site = site
	strike.tear = tear
	var text := injury(b, m.q, n, strike)
	if not tear:
		return text + " The joint is still vulnerable to another attempt."
	if b.act != null and b.act.p == m.q:
		b.guard = 0
	a.hold = null
	return text + " The hold comes loose."


# Defense and binds.

## True just after a turned b's blow aside.
func _parried(a, b) -> bool:
	return a.counter != null and a.counter.kind == "parry" and b.open > t


## When b can next answer, for someone who wants to use a lost balance.
func opening(b) -> int:
	return b.open


func _countered(_a, b, m: Dictionary) -> bool:
	var c = b.counter
	if c == null or c.number != m.n:
		return false
	if c.kind == "parry":
		return ok(b, c.limb) and b.weap[c.limb] != ""
	return not grounded(b) and not b.down


func linked(a, b) -> bool:
	return d > 0 and top_fighter == null and a.tie != null and b.tie != null and a.tie.until > t \
		and ok(a, a.tie.p) and ok(b, b.tie.p) and a.weap[a.tie.p] != "" and b.weap[b.tie.p] != ""


func _release_bind(a, b) -> void:
	a.tie = null
	b.tie = null


func _clash(a, b, m: Dictionary) -> String:
	if m.k == "bind":
		a.tie = {"p": m.p, "until": t + 70}
		b.tie = {"p": m.q, "until": t + 70}
		return "The weapons lock together. Press forward, wrench the other weapon free or withdraw."
	_release_bind(a, b)
	if m.k == "wrench":
		return "The grip breaks." + _drop(b, m.q)
	if m.k == "press":
		d -= 1
		b.open = t + 45
		return "The weapons slide apart. The gap closes by one step."
	return "The weapons separate."


# Wrestling. Ground position belongs to the pair.

func _unset(a, b) -> void:
	for f in [a, b]:
		f.down = false
		f.hold = null
		f.post = false
		f.flank = 0
		f.brace = 0
		f.space = 0
	top_fighter = null
	pinned_until = 0


func _ground(a, b, k: String) -> void:
	var hold = a.hold
	_unset(a, b)
	d = 0
	top_fighter = a
	if k in ["hip", "trip"]:
		a.hold = hold
	b.open = t + 65
	b.guard = 0
	# The fall interrupts an unfinished action. The attacker gets a follow-up.
	b.act = null
	b.next = t + (83 if k == "shoulder" else 60)


func _wrestle(a, b, m: Dictionary) -> String:
	var k: String = m.k
	var subject := "You are" if is_same(b, you) else foe_name() + " is"
	match k:
		"brace":
			a.brace = t + 75
			return "A low stance makes a throw harder."
		"duck":
			a.flank = t + 90
			return "The flank is open for a throw."
		"drag":
			b.open = t + 95
			if _act_kind(b) == "escape":
				b.act.at += 36
				b.next += 36
			return subject + " a step behind. There is an opening for a throw."
		"strip":
			return _drop(b, a.hold.q)
		"pin":
			pinned_until = t + 106
			b.guard = 0
			return "The pin lasts until the shoulders break free or the hold expires."
		"cradle":
			if b.guard_arm == m.q:
				b.guard = 0
			a.hold = {"p": m.p, "q": m.q, "extra": ""}
			return "The heel is caught. The knee and ankle are exposed." if m.q in LEGS else "The floor holds the arm in place."
		"bridge":
			pinned_until = 0
			b.open = t + 57
			a.space = t + 74
			return "The shoulders come free. A reversal is easier now."
		"shrimp":
			b.hold = null
			a.space = t + 80
			return "There is space to roll or stand."
		"roll":
			_ground(a, b, k)
			return subject + " underneath now."
		"disengage", "rise":
			var held: bool = b.hold != null
			_unset(a, b)
			d = 1
			b.down = true
			return ("The grip breaks. " if held else "") + "A gap opens between the fighters."
		"stand":
			a.down = false
			return "The distance stays the same."
		"crawl":
			if d > 1:
				d -= 1
				return "The gap narrows."
			_unset(a, b)
			d = 0
			top_fighter = b
			return _back_on_top(b)
	var limb: String = a.hold.q if a.hold != null else m.q
	var side := "left" if limb.begins_with("L") else "right"
	_ground(a, b, k)
	if k == "single":
		a.hold = {"p": m.p, "q": m.q, "extra": ""}
	var site := side + (" shoulder" if k == "shoulder" else " thigh" if k == "trip" else " ribs")
	var initial := side[0].to_upper()
	var q := initial + " arm" if k == "shoulder" else initial + " leg" if k == "trip" else "ribs"
	var hurt := injury(b, q, (3 if k == "shoulder" else 2 if k == "hip" else 1) * m.power / 100.0, _strike("fall", site))
	var dropped := _drop(b, q) if k == "shoulder" and rand() < 0.65 else ""
	return ("You land" if is_same(a, you) else foe_name() + " lands") + " on top. The fall interrupts " + owner(b) + " next move." + hurt + dropped


# ── Wounds ──────────────────────────────────────────────────────

func _impact_site(a, q: String, m: Dictionary) -> String:
	if m.landed != "":
		return m.landed
	if m.site != "":
		return m.site
	if m.k == "shove":
		return "skull"
	if m.k == "bite" and q.contains("hand") and a.weap[q[0] + " arm"] != "":
		var index: String = D.full(q).get_slice(" ", 0) + " index finger"
		if not a.tissue[index].lost:
			return index
	var exposed: Array = D.ZONES[q].filter(func(x): return not a.tissue[x].lost)
	var common := exposed.filter(func(x): return not x.ends_with("ear") and x != "neck" and not x.ends_with("eye"))
	if (q == "ribs" and rand() < 0.75) or q.contains("hand"):
		common = common.slice(0, 3)
	var i := int(rand() * common.size())
	return common[i] if common else exposed[0]


## Force left after weapon shape, coat padding and armor.
func contact(a, m: Dictionary, n: float) -> Dictionary:
	var k: String = m.k
	var blade := k in ["cut", "heavy", "thrust", "stab"]
	var w: Dictionary = D.PROFILES["" if k == "jab" else m.weapon]
	var speed := 0.94 if k == "heavy" else 1.13 if k == "stab" and d == 0 else 1.0
	var scale: float = w.mass / sqrt(w.contact) if blade else w.mass / pow(w.contact, 0.25)
	var force: float = minf(w.depth, n * speed * scale)
	var note := ""
	if m.q == "ribs" and a.coat > 0 and force > 0:
		force -= minf(force * 0.85, a.coat * (1.35 if blade else 0.55))
		a.coat = maxf(0, a.coat - (0.32 if blade else 0.08))
		note = "The last stitching gives way. The coat hangs open. " if a.coat == 0 else "The padding absorbs part of the blow. "
	var shell := absorb(a, m, force)
	return {"force": shell.n, "note": note + shell.note}


func absorb(a, m: Dictionary, n: float) -> Dictionary:
	var level: int = a.build.get("armor", 0) if a.build != null else 0
	if level == 0 or n == 0:
		return {"n": n, "note": ""}
	var zone: String = m.q
	var site: String = m.landed if m.landed != "" else m.site
	var covered := zone == "ribs" or (zone in ARMS and (site == "" or D.has_any(site, ["upper arm", "shoulder"])))
	if level == 2:
		covered = covered or (zone == "head" and site == "skull") or (zone in LEGS and (site == "" or site.contains("thigh")))
	var left: float = a.plates.get(zone, 1.0)
	if not covered or left == 0:
		return {"n": n, "note": ""}
	var kind := 0 if m.k in ["cut", "heavy"] else 1 if m.k in ["stab", "thrust"] else 2
	var reduction: float = [0.78, 0.57, 0.32][kind] if level == 2 else [0.57, 0.29, 0.12][kind]
	a.plates[zone] = maxf(0, left - n * (0.045 if level == 2 else 0.075))
	return {"n": n * (1 - reduction * left), "note": D.SUITS[level] + (" absorbs part of the impact. " if a.plates[zone] else " gives way at the point of impact. ")}


## A cut spends energy crossing layers. A blow transmits force through intact skin.
func _limb_wound(r: Dictionary, site: String, n: float, cutting: bool, kind: String, layer: Callable, text: Array) -> Dictionary:
	var track: Dictionary = r.damage
	var joint := D.has_any(site, ["elbow", "knee", "shoulder", "ankle", "wrist"])
	var distal := D.has_any(site, ["forearm", "wrist", "palm", "ankle", "foot", "calf"])
	var thrust := kind in ["stab", "thrust"]
	var hit := func(key: String, x: float) -> float:
		track[key] = track.get(key, 0.0) + x
		return track[key]
	var bleed := 0
	var pain := 0
	if not cutting:
		hit.call("muscle", n * 0.23)
		var stress: float = hit.call("bone", n * (0.94 if joint else 1.0))
		if stress >= 4.7:
			r.disabled = true
			pain = 13
			if joint:
				layer.call("ligament", "ruptured")
				text.append("The joint buckles. A ligament tears with a pop.")
			else:
				var splintered := stress > 5.7
				layer.call("bone", "splintered" if splintered else "fractured")
				text.append("The bone splinters. A shard punches through the muscle." if splintered else "The bone cracks beneath the skin.")
				if splintered:
					hit.call("muscle", 2.0)
					layer.call("muscle", "pierced")
					bleed = 3
		elif stress >= 2.5:
			layer.call("bone", "bruised")
			text.append("A deep ache spreads along the bone.")
		return {"bleed": bleed, "pain": pain}

	var energy := n
	for row in [["skin", 0.48], ["fat", 0.65], ["muscle", 1.15 if distal else 1.95]]:
		if energy <= 0:
			break
		var key: String = row[0]
		var left: float = maxf(0.12, row[1] - track.get(key, 0.0) * 0.6)
		var damage: float = hit.call(key, minf(energy, left))
		energy -= left
		if key == "fat":
			layer.call(key, "divided" if damage >= 0.65 else "scored")
		if key == "muscle":
			var through: bool = damage >= row[1]
			layer.call(key, "divided" if through else "partly torn")
			text.append("The wound gapes through the muscle." if through else "A strip of muscle pulls loose beneath the skin.")
	if energy > 0:
		var tendon := not thrust and (distal or joint)
		var structure := "tendon" if tendon else "motor nerve"
		var amount: float = hit.call(structure, energy)
		var cut := amount >= (1.65 if thrust else 1.95)
		layer.call(structure, "severed" if cut else "partly torn")
		if tendon:
			text.append("A pale tendon snaps back into the wound." if cut else "The edge frays a tendon.")
		else:
			text.append("The nerve parts. The muscles below the cut go slack." if cut else "The wound grazes a nerve. The limb jerks.")
		if cut:
			r.disabled = true
		if energy > 0.7:
			hit.call("sensory nerve", energy)
			layer.call("sensory nerve", "damaged")
			text.append("The skin around the wound goes numb.")
		if energy > 1.35 and D.has_any(site, ["thigh", "upper arm", "calf"]):
			layer.call("artery", "opened")
			bleed = 8
			text.append("Blood spurts across the boards with each heartbeat.")
		if not thrust and energy > 2.1:
			hit.call("bone", energy)
			layer.call("bone", "notched")
			text.append("The edge bites into bone.")
	return {"bleed": bleed, "pain": pain}


## Applies force to one anatomical site and returns the narration.
func injury(a, q: String, n: float, m: Dictionary) -> String:
	var site := _impact_site(a, q, m)
	var part: Dictionary = a.tissue[site]
	var kind: String = m.k
	var aimed: bool = m.site != ""
	var sharp := kind in ["cut", "heavy", "thrust", "stab"]
	var bite := kind == "bite"
	var twist := kind in LOCKS
	var digit := D.is_digit(site)
	var mine := is_same(a, you)
	var who := foe_name()
	var own := "Your " if mine else who + "’s "
	var actor := "You" if mine else who
	var can := "You can" if mine else who + " can"
	var side := site.get_slice(" ", 0)
	var old_disabled := broken(a, q)
	var old_shock: float = part.shock
	var numb: bool = part.damage.get("sensory nerve", 0.0) > 0
	var changes := []
	var text := []
	var effect := ""
	var bleed := 0
	var pain := maxi(1, D.jround(4 * n))
	var layer := func(key: String, state: String) -> void:
		part.layers[key] = state
		changes.append(key + " " + state)
	part.shock += n
	a.harm[q] += n
	var severe: bool = part.shock >= (3 if digit else 5)
	var deep := sharp and n >= 3

	if sharp:
		layer.call("skin", "split")
		bleed = 3 if n >= 4 else 2
		var blade: String = m.weapon if m.weapon != "" else "sabre"
		if aimed and digit and severe:
			text.append("The edge shears through skin and bone.")
		elif aimed:
			text.append("The edge parts the lips of the old wound." if old_shock else "The skin draws apart under the edge.")
		elif site.ends_with("ribs"):
			text.append("The " + blade + " cuts across the " + side + " side of the chest.")
		else:
			text.append("The " + blade + (" strikes the injured " if old_shock else " opens a cut along the ") + site + ".")
	elif bite:
		layer.call("skin", "punctured")
		bleed = 1
		text.append("Teeth break the skin." if aimed else (who + "’s teeth sink into your " if mine else "Your teeth sink into " + who + "’s ") + site + ".")
	elif not twist:
		layer.call("soft tissue", "bruised")
		text.append("The impact bruises the " + site + ".")

	if digit:
		var finger := "thumb" if site.ends_with("thumb") else "finger"
		if (sharp and severe) or (bite and part.shock >= 4):
			part.lost = true
			part.disabled = true
			layer.call("digit", "severed")
			bleed = 3
			pain += 12
			text.append(("The " + finger if aimed else own + site) + " comes away at the joint.")
		elif (bite or sharp) and part.shock >= 1.45:
			layer.call("tendon", "severed" if severe else "partly torn")
			part.disabled = true
			text.append("A tendon tears, leaving the " + finger + " curled and useless.")
		elif severe:
			part.disabled = true
			layer.call("bone", "fractured")
			pain += 9
			text.append(own + site + " breaks.")
		effect = "The grip on that side weakens." if part.disabled else "The finger throbs."
	elif site.ends_with("eye"):
		if n >= 2 or severe:
			layer.call("eye", "damaged")
			part.disabled = true
			text.append("Sight fades in the " + site + ".")
			effect = "Both eyes are blind. Attacks are harder to place." if sight(a) == 2 else "Judging distance becomes harder."
		else:
			a.blind = t + 55
			effect = "Tears briefly blur both eyes."
	elif site.ends_with("ear") or site == "nose":
		if site == "nose" and part.shock >= 3:
			layer.call("cartilage", "broken")
			bleed += 1
			text.append("The bridge of the nose breaks.")
		if site.ends_with("ear") and sharp and severe:
			part.lost = true
			part.disabled = true
			layer.call("ear", "severed")
			text.append("The ear falls to the boards.")
		a.open = t + 62
		effect = actor + (" reel" if mine else " reels") + " off balance."
	elif site == "jaw":
		if part.shock >= 3:
			part.disabled = true
			layer.call("jawbone", "fractured")
			pain += 14
			text.append("The lower jaw cracks.")
			effect = can + " no longer bite."
		else:
			a.open = t + 55
			effect = "The impact leaves " + name_of(a) + " off balance."
	elif site == "teeth":
		layer.call("teeth", "broken" if severe else "loosened")
		part.disabled = severe
		text.append("Broken teeth scatter across the boards in a spray of blood." if severe else "The front teeth shift in their sockets.")
		effect = can + " no longer bite." if severe else "Biting becomes harder."
	elif site == "skull":
		if severe:
			layer.call("skull", "fractured")
			layer.call("brain", "injured")
			a.blackout = "unconscious after a skull fracture"
			text.append("The skull fractures. " + actor + (" collapse." if mine else " collapses."))
		else:
			layer.call("brain", "concussed")
			a.open = t + 90
			effect = "The room spins. " + actor + (" stumble." if mine else " stumbles.")
	elif site == "neck":
		if deep:
			layer.call("artery", "opened")
			bleed += 12
			text.append("An artery opens. Blood pulses through the wound.")
		else:
			a.fat = minf(100, a.fat + 20)
			effect = "Breathing grows labored."
	elif q == "ribs":
		if site.ends_with("ribs") or site == "breastbone":
			var rib := site.ends_with("ribs")
			if part.shock >= 4 and not part.layers.has("bone"):
				layer.call("bone", "fractured")
				pain += 12
				text.append("A rib snaps." if rib else "The breastbone cracks.")
			if rib and part.shock >= 6 and not part.layers.has("lung"):
				layer.call("lung", "punctured")
				bleed += 4
				text.append("A splinter of rib punctures the " + side + " lung. Pink froth bubbles between " + owner(a) + " lips.")
				effect = "Even small movements now cost more stamina."
			elif not rib and part.shock >= 8:
				layer.call("heart", "injured")
				a.blackout = "unconscious after a crushing blow to the chest"
				text.append("The chest gives way.")
			else:
				a.fat = minf(100, a.fat + 10)
				effect = "The blow knocks the breath out of " + name_of(a) + "."
		elif site == "pelvis":
			if part.shock >= 6:
				layer.call("pelvis", "fractured")
				part.disabled = true
				text.append("The pelvis fractures. Neither leg will bear weight.")
			else:
				a.open = t + 70
				effect = "The blow spoils the stance."
		else:
			var organ := "bowel" if site == "abdomen" else "liver" if side == "right" else "spleen"
			if part.shock >= 4:
				layer.call(organ, "lacerated" if deep else "bruised")
				bleed += 5
				pain += 10
				text.append("The " + organ + " begins to bleed internally.")
			else:
				layer.call("muscle", "strained")
				a.fat = minf(100, a.fat + 13)
				effect = "The stomach tightens. Breathing costs effort."
	else:
		if twist:
			var joint: String = site.get_slice(" ", 1)
			if m.tear:
				layer.call("ligament", "torn")
				part.disabled = true
				text.append({
					"elbow": "The elbow bows backward. A ligament snaps with a sound like a splitting twig.",
					"shoulder": "The shoulder comes out of its socket with a wet clunk. A ligament tears.",
					"knee": "The knee folds backward with a sharp crack. A ligament tears and the lower leg goes slack.",
					"ankle": "The ankle rolls sideways. A ligament tears with a ragged pop. The foot hangs at an angle.",
				}[joint])
				if joint == "shoulder":
					layer.call("joint", "dislocated")
				pain += 12
			else:
				layer.call("ligament", "strained")
				text.append("The " + joint + " ligament stretches but holds.")
		else:
			var extra := _limb_wound(part, site, n, sharp or bite, kind, layer, text)
			bleed += extra.bleed
			pain += extra.pain
		if not part.disabled:
			effect = "The injured leg slows each step." if q in LEGS else "The injured palm weakens the grip." if q.contains("hand") else "Moving that arm takes more effort."

	if not old_disabled and broken(a, q):
		if q in LEGS:
			effect = own + side + " leg can no longer bear weight. " \
				+ ("Neither leg will hold." if grounded(a) else "Kicking or throwing from a standing position is now impossible.")
			a.open = t + 92
		elif q.contains("hand"):
			effect = can + " no longer grip anything in that hand."
		else:
			effect = own + D.full(q) + " hangs limp."
	if q == "head" or q in LEGS:
		a.open = maxi(a.open, t + 54)
	if bleed and bleed < 5 and not bite and not digit:
		text.append("Blood runs in a dark ribbon down the " + ("face" if q == "head" else "chest" if q == "ribs" else D.full(q)) + "." if bleed >= 3 \
			else "Beads of blood gather along the cut.")
	if bleed >= 5 and not text.any(func(x): return D.has_any(x, ["artery", "bleed", "lung", "spurts"])):
		text.append("Blood runs freely from the wound.")
	if numb:
		pain = int(ceil(pain * 0.55))
	pain = D.jround(pain * (1 - stat(a, D.PAIN_TOLERANCE) * 0.008))
	a.pain += pain
	var internal := changes.any(func(x): return x.get_slice(" ", 0) in ["lung", "liver", "spleen", "bowel"])
	if bleed and not internal:
		_mark_floor(a, bleed * 0.22)
	a.wounds.append({"site": site, "t": t, "changes": changes, "bleed": bleed, "pain": pain, "effect": effect,
		"internal": internal, "arterial": "artery opened" in changes})
	text.append(effect)
	for p in ARMS:
		if ok(a, p):
			continue
		text.append(_drop(a, p))
		if a.guard_arm == p and a.guard > t:
			a.guard = 0
			text.append("The guard falls away.")
		if _hold(a, "extra") == p:
			a.hold.extra = ""
			text.append("The second hand slips free.")
		if _hold(a, "p") == p:
			a.hold = null
			text.append("The grip breaks.")
	return " " + " ".join(text.filter(func(x): return x != "").map(func(x): return x.strip_edges()))


## Narrows a strike to one site, trading time and accuracy for precision.
func targeted(m: Dictionary, site: String) -> Dictionary:
	# "ear" also matches "forearm" here, as in the original tuning.
	var small := D.is_digit(site) or D.has_any(site, ["eye", "ear", "teeth"])
	var penalty := 19 if small else 14 if D.has_any(site, ["wrist", "ankle", "neck", "nose"]) else 8
	var divisor := 2.0 if m.precise else 1.0
	var aim_cost := int(ceil(penalty / divisor))
	var x := m.duplicate()
	x.site = site
	x.w = m.w + int(ceil((13 if small else 7) / divisor))
	x.chance = maxi(4, m.chance - aim_cost)
	# Aimed attacks have a floor. Show only the fatigue cost above it.
	x.deduction = maxi(4, m.chance + m.deduction - aim_cost) - x.chance
	return x


func available(a, m: Dictionary, site: String) -> bool:
	if a.tissue[site].lost:
		return false
	return not (m.k == "bite" and m.q == "head" and site in ["neck", "skull", "teeth"])


# ── Time ────────────────────────────────────────────────────────

## Runs the clock until the player can act or the bout ends.
func advance() -> void:
	while out(you) == "":
		if out(foe) != "":
			if flank == null:
				return
			_face_side(true)
		if flank != null and flank.next <= t:
			side_attack()
			continue
		_crossing()
		_sync_point()
		var due = null
		for a in [you, foe]:
			if a.act != null and a.act.at <= t and (due == null or a.act.n < due.act.n):
				due = a
		if due != null:
			resolve(due, other(due))
			continue
		if foe.next <= t:
			commit(foe, automate(foe, you))
		if you.next <= t:
			return
		var until := INF
		for a in [you, foe]:
			until = minf(until, minf(a.act.at if a.act != null else a.next, collapse_time(a)))
			if a.act != null and a.act.mid != null:
				until = minf(until, a.act.mid)
		if flank != null:
			until = minf(until, minf(flank.next, collapse_time(flank)))
		var dt := int(until) - t
		t = int(until)
		_side_tick(dt)
		for a in [you, foe]:
			_tick_fighter(a, dt)


func _tick_fighter(a, dt: int) -> void:
	tick_body(a, dt)
	a.fat = maxf(0, a.fat - dt * 0.018)
	for p in LIMBS:
		if linked(a, other(a)) and a.tie.p == p:
			a.load[p] = minf(100, a.load[p] + mini(dt, maxi(0, a.tie.until - t + dt)) * 0.17 * blood_cost(a))
		if a.act != null and a.act.k == "plant" and a.act.p == p:
			a.load[p] = minf(100, a.load[p] + maxi(0, mini(dt, t - a.act.ready)) * 0.13 * blood_cost(a))
		elif a.hold != null and (a.hold.p == p or a.hold.extra == p):
			a.load[p] = minf(100, a.load[p] + dt * 0.13 * blood_cost(a) * (1 - stat(a, D.GRIP) * 0.008))
			if a.load[p] >= 96:
				a.hold = null
				_log(a.name, "You lose your grip." if is_same(a, you) else foe_name() + " loses " + ("her" if vintage else "their") + " grip.", "The strain is too much.")
		elif a.act == null or (a.act.p != p and not (a.act.k == "double" and p in ARMS)):
			a.load[p] = maxf(0, a.load[p] - dt * 0.18)


func tick_body(a, dt: int) -> void:
	var old: float = a.blood
	var external := 0
	for w in a.wounds:
		external += 0 if w.internal else w.bleed
	a.blood = maxf(0, old - loss(a) * dt / 100.0)
	if absf(a.blood - 35) < 1e-9:
		a.blood = 35.0
	_mark_floor(a, external * dt / 100.0)
	_bleed_report(a, old)


## Ticks until blackout at the current rate. INF when nothing bleeds.
func forecast(a) -> float:
	var rate := loss(a)
	if a.blood <= 35:
		return 0.0
	return ceilf((a.blood - 35) * 100 / rate - 1e-9) if rate else INF


func collapse_time(a) -> float:
	return t + maxf(1, forecast(a))


func worst_wound(a):
	var worst = null
	for w in a.wounds:
		if worst == null or w.bleed > worst.bleed:
			worst = w
	return worst


func _bleed_report(a, old: float) -> void:
	var mine := is_same(a, you)
	var who: String = a.name
	for mark in [35, 45, 65, 85]:
		if old > mark and a.blood <= mark:
			var line: String = {
				85: "Your heart pounds in your ears. Your hands are slick with sweat." if mine else "The colour drains from " + who + "’s face. Sweat shines on " + ("her" if vintage else "their") + " upper lip.",
				65: "Your breath comes in short gulps. Even lifting your arms takes effort." if mine else who + " draws a ragged breath. " + ("Her" if vintage else "Their") + " shoulders tremble with the effort.",
				45: "The edges of the room turn black. You can barely hear the fight over your pulse." if mine else who + "’s eyes lose focus. " + ("Her" if vintage else "Their") + " lips move, but no sound comes out.",
				35: "The boards rush up. Everything goes black." if mine else who + " goes limp. " + ("Her" if vintage else "Their") + " cheek strikes the floorboards.",
			}[mark]
			if mark != 35:
				line += " Fatigue cost ×%.2f." % blood_cost(a)
			_log(who, "You grow faint." if mine else who + " grows faint.", line)
			a.last_loss = a.blood
			return
	var w = worst_wound(a)
	if w != null and w.bleed and a.last_loss - a.blood >= 8:
		var site: String = ("your " if mine else who + "’s ") + w.site
		var line := "Blood from " + site + " falls in thick drops between the boards."
		if w.arterial:
			line = "Another pulse of blood spatters the boards beneath " + site + "."
		elif w.internal:
			line = "Blood continues to collect inside " + site + "."
		elif D.has_any(w.site, ["leg", "thigh", "knee", "calf", "ankle", "foot", "shin"]):
			line = "Blood from " + site + " soaks into the leather of the boot."
		_log(who, "You are losing blood." if mine else who + " is losing blood.", line + " " + str(int(ceil(a.blood))) + "% remains.")
		a.last_loss = a.blood


## Close enough to take hold of her.
func touching() -> bool:
	return d == 0


## Tiles between the fighters. Each range band is one more.
func _apart() -> int:
	return 0 if top_fighter != null else d + 1


func _tile(a) -> Vector2:
	return feet.you if is_same(a, you) else feet.foe if is_same(a, foe) else feet.you + _across()


## One tile to the side of the line between the fighters.
func _across() -> Vector2:
	return Vector2(absf(feet.way.y), absf(feet.way.x))


## Moves the fighter who acted so the picture matches the range. k is the action
## when it worked. feet.way points from you to her, and going around turns it.
func _step(a, k := "") -> void:
	var mine := is_same(a, you)
	var apart := _apart()
	if you.post or foe.post:
		# The posts stand at either end of the second row, one behind whoever is driven back.
		var x := -1 if feet.way.x < 0 else 1
		feet.way = Vector2(x, 0)
		var back: int = 3 - 2 * x if you.post else 3 + 2 * x
		feet.you = Vector2(back if you.post else back - x * apart, 1)
		feet.foe = feet.you + feet.way * apart
		return
	var asked: bool = mine and side != Vector2.ZERO and side.dot(feet.way) == 0
	if top_fighter == null and (k in ["evade", "duck"] or (asked and k in ["careful", "ash", "beat", "kick", "stool"])):
		# Going around ends a quarter turn away, on the side asked for or the one with more room.
		var still: Vector2 = feet.foe if mine else feet.you
		var to: Vector2 = side if asked else _across() * (-1 if still.dot(_across()) > 3 else 1)
		feet.way = -to if mine else to
	if mine != (k == "stool" and apart > absf((feet.foe - feet.you).dot(feet.way))):
		feet.you = feet.foe - feet.way * apart
	else:
		feet.foe = feet.you + feet.way * apart
	# At the edge of the floor the other fighter gives or takes the ground.
	var low: Vector2 = feet.you.min(feet.foe)
	var high: Vector2 = feet.you.max(feet.foe)
	var shift := (Vector2(-2, 1) - low).max(Vector2.ZERO) - (high - Vector2(8, 5)).max(Vector2.ZERO)
	# Nobody stands inside a post.
	if low.y + shift.y == 1 and (low.x + shift.x in [0.0, 6.0] or high.x + shift.x in [0.0, 6.0]):
		shift += Vector2(0, 1) if feet.way.y == 0 else Vector2(1, 0)
	feet.you += shift
	feet.foe += shift


func _mark_floor(a, volume: float) -> void:
	if volume <= 0:
		return
	var at := _tile(a)
	if a.marks and a.marks[-1].x == at.x and a.marks[-1].y == at.y:
		a.marks[-1].size += volume
	else:
		a.marks.append({"x": at.x, "y": at.y, "size": volume})


# ── The second opponent ─────────────────────────────────────────
# Only the focused pair shares the grapple state and range band.

func can_turn() -> bool:
	return flank != null and out(flank) == "" and top_fighter == null and you.hold == null and foe.hold == null and not you.down \
		and not linked(you, foe) and foe.act == null and foe.next > t and you.turned <= t


func _face_side(forced: bool) -> void:
	var leaving = foe
	_release_bind(you, leaving)
	you.hold = null
	leaving.hold = null
	top_fighter = null
	pinned_until = 0
	if forced:
		_log(leaving.name, leaving.name + " is " + out(leaving) + ".", "You turn to face " + flank.name + ".")
		if you.act != null:
			you.act = null
			you.next = t + 12
	foe = flank
	foe.next = t + mini(22, maxi(0, foe.next - t))
	d = 1
	if forced:
		flank = null
	else:
		you.turned = t + 45
		flank = leaving
		flank.next = maxi(t + 58, leaving.next)
	feet.foe = feet.you + Vector2(_apart(), 0)


func side_attack() -> void:
	var a = flank
	var p := ""
	for x in ARMS:
		if ok(a, x) and a.weap[x] != "":
			p = x
			break
	if p == "":
		for x in ARMS:
			if ok(a, x):
				p = x
				break
	a.next = t + 82
	if p == "" or grounded(a) or a.down:
		a.down = false
		return
	var q := "ribs" if rand() < 0.6 else "R arm"
	var weapon: String = a.weap[p]
	var k: String = {"": "jab", "dagger": "stab", "mace": "blunt", "spear": "jab"}.get(weapon, "cut")
	var m := _strike(k, "", weapon)
	m.q = q
	var e := exertion(a, k, p, 14)
	a.fat = minf(100, a.fat + e.spend)
	a.load[p] = minf(100, a.load[p] + e.use)
	var text := "The attack misses."
	if you.cover > t and shielded(you):
		you.shield = maxi(0, you.shield - 16)
		text = "Your shield catches the blow."
	elif rand() * 100 < 58 - e.penalty - (30 if you.guard > t else 0) - (20 if a.blind > t else 0):
		if you.build != null and you.build.get("armor", 0):
			m.landed = _impact_site(you, q, m)
		var hit := contact(you, m, (2 if weapon != "" else 1) * e.power / 100.0)
		text = hit.note + injury(you, q, hit.force, m)
	_log(a.name, a.name + " attacks your " + ("torso" if q == "ribs" else "right arm") + " from the side.", text)


func _side_tick(dt: int) -> void:
	if flank == null:
		return
	tick_body(flank, dt)
	for p in LIMBS:
		flank.load[p] = maxf(0, flank.load[p] - dt * 0.15)
	if out(flank) != "":
		_log(flank.name, flank.name + " is " + out(flank) + ".", "Only " + foe.name + " remains.")
		flank = null


# ── Words ───────────────────────────────────────────────────────

func _log(who: String, move: String, text: String) -> void:
	entries_log.append({"t": t, "name": who, "move": move, "text": text})


func foe_name() -> String:
	return foe.name if foe != null else "Orra"


func name_of(a) -> String:
	return "you" if is_same(a, you) else foe_name()


func owner(a) -> String:
	return "your" if is_same(a, you) else foe_name() + "’s"


func _back_on_top(a) -> String:
	return ("You are" if is_same(a, you) else foe_name() + " is") + " back on top."


func phrase(a, m: Dictionary) -> String:
	var k: String = m.k
	var p: String = m.p
	var q: String = m.q
	var mine := is_same(a, you)
	var side: String = D.full(p).get_slice(" ", 0)
	var own := "your" if mine else "her" if vintage else "their"
	var them := foe_name() if mine else "you"
	var their := foe_name() + "’s" if mine else "your"
	var target: String = their + " " + (m.site if m.site != "" else D.region_name(q))
	var fist := own + " " + side + " hand"
	var weapon: String = a.weap.get(p, "")
	match k:
		# Strikes
		"thrust": return "thrust " + own + " spear at " + target
		"stab": return "stab at " + target + " with " + own + " dagger"
		"blunt": return "strike " + target + " with " + own + " mace"
		"smash": return "bring " + own + " mace down hard on " + target
		"hook": return "hook the weapon in " + target + " with " + own + " hatchet"
		"double": return "throw two punches at " + target
		"jab":
			if weapon == "":
				return "punch " + target + " with " + fist
			return "strike " + target + " with the " + ("shaft" if weapon == "spear" else "pommel" if weapon == "sabre" else "handle") + " of " + own + " " + weapon
		"cut": return "cut at " + target + " with " + own + " " + weapon
		"heavy": return "swing " + own + " " + weapon + " hard at " + target
		"elbow": return "strike " + target + " with " + own + " " + side + " elbow"
		"kick": return "kick " + target + " with " + own + " " + side + " foot"
		"bite": return "bite " + target
		# Wrestling
		"single": return "catch " + their + " " + D.full(q) + " and take " + (("her" if vintage else "them") if mine else "you") + " down"
		"tackle": return "tackle " + them + " and follow through to the floor"
		"trip": return "hook " + their + " leg for an outside trip"
		"drag": return "pull " + them + " off balance by the arm"
		"duck": return "step around " + their + " guard to take the flank"
		"brace": return "lower " + own + " weight and brace against a throw"
		"hip": return "throw " + them + " over " + own + " hip"
		"shoulder": return "turn under " + their + " arm for a shoulder throw"
		"sacrifice": return "drop backward and roll " + them + " over the top"
		"strip": return "pry the weapon from " + their + " " + D.full(q)
		"pin": return "press " + their + " shoulders against the floor"
		"bridge": return "bridge up and break the pin"
		"roll": return "roll " + them + " over and take the top position"
		"rise": return "scramble to " + own + " feet"
		"disengage": return "stand up and disengage"
		"stand": return "get back to " + own + " feet"
		"crawl": return "crawl toward " + them
		"cradle": return "trap " + their + " " + D.full(q) + " against the floor"
		"shrimp": return "slide " + own + " hips free and make space"
		"reinforce": return "use both hands to secure " + target
		"loosen": return "free one hand while holding " + target
		"release": return "let go of " + target
		"grab": return "grab " + target + " with " + fist
		"escape": return "break free of " + their + " grip"
		"kneebar": return "use a kneebar on " + target
		"ankleLock": return "lock " + target.replace(" leg", " ankle")
		"armbar": return ("use an armbar on " if top_fighter != null else "apply a standing elbow lock to ") + target
		"shoulderLock": return "lock " + target.replace(" arm", " shoulder")
		# Movement and defense
		"rest": return "catch " + own + " breath"
		"rush": return "rush into close quarters"
		"careful": return "advance behind a guard"
		"plant": return "brace " + own + " spear against a rush"
		"beat": return "knock " + their + " spear aside"
		"close": return "drop back into the grapple" if other(a).down and d == 1 else "rush into a clinch" if d == 1 else "advance one step"
		"back": return "step out of reach" if d else "step back from the clinch"
		"pivot": return "turn to face " + flank.name
		"parry": return "parry with " + own + " " + weapon
		"evade": return "sidestep the incoming blow"
		"shield": return "raise " + own + " shield"
		"guard": return "raise " + own + " " + D.full(p) + " to guard"
		# Equipment and surroundings
		"bind": return "bind " + their + " " + D.full(D.hand(q)) + " weapon with " + own + " " + weapon
		"wrench": return "twist the weapon out of " + their + " " + D.full(D.hand(q))
		"press": return "press through the bind"
		"unwind": return "withdraw " + own + " " + weapon
		"discard": return "cast aside " + own + " shield"
		"drop": return "drop " + own + " " + weapon
		"swap": return "pass " + own + " " + weapon + " to " + own + " " + D.full(D.hand(q))
		"take": return "pick up the " + q + " with " + fist
		"shove": return ("slam " if m.title.begins_with("Slam") else "drive ") + them + " against the post"
		"ash": return "fling ash with " + fist
		"stool": return "throw the stool with " + fist
	return k


func report(a, verb: String, success: bool) -> String:
	if is_same(a, you):
		return ("You " if success else "You try to ") + verb + "."
	if not success:
		return foe_name() + " tries to " + verb + "."
	var first := verb.get_slice(" ", 0)
	var ending := "s"
	for x in ["ss", "sh", "ch", "x"]:
		if first.ends_with(x):
			ending = "es"
	return foe_name() + " " + ("pries" if first == "pry" else first + ending) + verb.substr(first.length()) + "."


func position_text() -> String:
	if top_fighter != null:
		return ("You" if is_same(top_fighter, you) else foe_name()) + " on top" \
			+ ((" · Pin for " + D.ticks(pinned_until - t) if expert else " · Pinned") if pinned_until > t else " · On the floor")
	return D.RANGES[d] + (" · You are down" if you.down else " · " + foe_name() + " is down" if foe.down else "")


func posture(a) -> String:
	var subject := "You are" if is_same(a, you) else foe_name() + " is"
	if top_fighter != null:
		return subject + (" on top." if is_same(a, top_fighter) else " pinned beneath " + name_of(top_fighter) + "." if pinned(a) else " underneath.")
	if a.down:
		return subject + " on the floor."
	if a.flank > t:
		return subject + " on " + owner(other(a)) + " flank" + (" for " + D.ticks(a.flank - t) if expert else "") + "."
	if a.brace > t:
		return subject + " braced against a takedown."
	return ""


func condition(a, skip_grip := false) -> String:
	var mine := is_same(a, you)
	var who := foe_name()
	var flags := []
	if posture(a) != "":
		flags.append(posture(a))
	var unusable := []
	for p in ARMS:
		if not ok(a, p):
			unusable.append(D.full(p))
	for p in LEGS:
		if broken(a, p):
			unusable.append(D.full(p))
	if unusable:
		flags.append(("You cannot use your " if mine else who + " cannot use " + ("her " if vintage else "their ")) + " or ".join(unusable) + ".")
	if a.hold != null and not skip_grip:
		flags.append(("You hold " + who + "’s " if mine else who + " holds your ") + D.full(a.hold.q) + " with " + ("your " if mine else "her " if vintage else "their ")
			+ D.full(D.hand(a.hold.p)) + (" and a second grip." if a.hold.extra != "" else "."))
	var states := []
	if a.blind > t:
		states.append("blinded")
	if a.post:
		states.append("against the post")
	if a.guard > t:
		states.append("on guard")
	if a.open > t:
		states.append("off balance")
	if states:
		var last: String = states.pop_back()
		flags.append(("You are " if mine else who + " is ") + (", ".join(states) + " and " if states else "") + last + ".")
	return " ".join(flags)


func effort_text(m: Dictionary) -> String:
	if m.k == "rest":
		return "Recover up to 32 body fatigue and 40 from each limb."
	if m.c == 0:
		return ""
	var details := ["Body fatigue +" + str(m.spend)]
	if m.p != "":
		details.append(("Both arms" if m.k == "double" else D.cap(D.full(m.p))) + " +" + str(m.use))
	if m.multiplier >= 1.005:
		details.append("Blood loss ×%.2f" % m.multiplier)
	if m.function_loss:
		details.append("Limb function " + str(100 - m.function_loss) + "%")
	if m.support != "":
		details.append(m.support)
	if m.k in D.IMPACTS:
		details.append("Force " + str(m.power) + "%")
	return " · ".join(details)


func grip_tip() -> String:
	var who := foe_name()
	if you.down:
		return "Neither leg can support you. You can fight from the floor." if grounded(you) else "Stand up or fight from the floor."
	if foe.down:
		return who + " is down. Move into a clinch to grapple again."
	if grounded(you):
		return "You cannot stand. Fight from the floor. Hip escapes and reversals are harder."
	if you.hold != null and you.hold.q in LEGS:
		return "You control " + who + "’s " + D.full(you.hold.q) + ". A kneebar attacks the knee. An ankle lock takes less effort."
	if you.hold != null and you.hold.extra != "":
		return "You have two hands on the hold. Free one hand to strike or use the extra leverage for a lock."
	if you.hold != null and not broken(foe, you.hold.q):
		return "You control " + who + "’s " + D.full(you.hold.q) + ". " + ("Use an armbar" if top_fighter != null else "Use a standing elbow lock") \
			+ " or try a shoulder lock. A tired arm may only strain the joint."
	if pinned(foe):
		return who + " is pinned. You can attack, work a hold or stand up."
	if grounded(foe):
		return who + " cannot stand. Expect a fight on the floor."
	if is_same(top_fighter, you):
		return "You have the top position. Trap an arm or leg to set up a joint lock, or pin " + who + " to make a strike easier."
	if top_fighter != null:
		return "Bridge to break the pin. You can still fight with a free hand." if pinned(you) else "Slide your hips free before trying a reversal."
	if d >= 2:
		return "Advance to get within reach."
	if you.hold == null and _empty_hand(you, ARMS.filter(func(p): return ok(you, p))) == "":
		return "A free hand lets you grab an arm. Check your equipment and injuries."
	if d == 1:
		return "Tackle now, or rush into a clinch and grab an arm to set up a throw."
	if you.hold != null:
		return "Pull " + who + " off balance or step to their flank to improve your throws."
	return "Catch a leg for a takedown and leg lock, or grab an arm for a lock or throw."
