## Chooses the moves suggested to the player. It only reads the duel: opponents
## think for themselves, and every legal move stays under More moves.
##
## Each card has a different job. The first uses an opening, or is the next step of
## the plan. Then come an answer to what the opponent is doing, the best other
## blow, a hold or throw and a heavy gamble, as far as each is any good. Plain steps
## and slips to the side are never offered: the movement keys are for going places.
## A move that would achieve nothing right now is left out, even if that
## leaves fewer cards. A style fills the cards with its own kinds of move, and a
## chosen body part keeps them to moves that go for it.

const D = preload("res://scripts/data.gd")
const Tactics = preload("res://scripts/tactics.gd")
const DEFENSE := ["parry", "evade", "shield", "guard", "back"]
const COVER := ["parry", "evade", "shield", "guard", "brace"]
const ESCAPES := ["escape", "bridge", "shrimp", "roll", "rise", "stand"]
const HOLDS := ["grab", "cradle", "single", "pin", "reinforce", "drag", "duck", "hip", "shoulder", "sacrifice", "trip", "tackle", "strip", "beat", "bind", "wrench", "press", "feint", "ash", "shove"]
## What each style reaches for, and how strongly. Trained forms have their own names,
## and "pommel" is a blow with the other end of a weapon. Styles share as little as they can.
const WAYS := {
	"Press": {"heavy": 60, "smash": 60, "double": 60, "pick": 60, "second": 60, "half": 55, "gap": 60, "run": 60, "renew": 60, "beat": 50, "tackle": 45, "thrust": 35, "stab": 35, "blunt": 35, "cut": 30, "jab": 25},
	"Counter": {"wrist": 70, "trap": 65, "rising": 65, "stop": 65, "glide": 65, "disengage": 60, "feint": 55, "draw": 55, "false": 55, "parry": 50, "evade": 50, "shield": 50, "bind": 50, "wrench": 50, "plant": 50, "point": 45, "guard": 40, "brace": 40},
	"Grapple": {"grab": 55, "single": 55, "trip": 50, "drag": 55, "hip": 60, "shoulder": 60, "sacrifice": 60, "pin": 50, "cradle": 50, "strip": 50, "reinforce": 50,
		"armbar": 65, "shoulderLock": 65, "kneebar": 65, "ankleLock": 65, "tackle": 45, "roll": 50, "bridge": 40},
	"Dirty": {"hidden": 60, "wound": 65, "throw": 55, "bite": 60, "ash": 60, "stool": 60, "kick": 55, "elbow": 55, "shove": 55, "hook": 55, "hilt": 50, "pommel": 50},
}
## Exact spots a style picks when it is going for one part.
const SPOTS := {
	"Counter": ["neck", "right wrist", "left wrist", "right elbow", "left elbow", "right knee", "left knee", "right thumb", "left thumb", "right flank", "left flank"],
	"Dirty": ["right eye", "left eye", "nose", "pelvis", "right foot", "left foot", "right shin", "left shin", "right elbow", "left elbow", "right index finger", "left index finger"],
}
const SHED := ["drop", "discard", "swap", "release", "loosen", "unwind"]


## Returns {"moves": up to count moves, "why": move id -> the reason, "mind": what
## the plan should remember if the player acts on this turn}.
static func directed(g, count: int, order: Dictionary, mind: Dictionary, listed = null) -> Dictionary:
	var part: String = order.get("part", "")
	if part != "":
		order = order.merged(Tactics.goal_for(g, part), true)
	# One reading of the legal moves serves everything below.
	var x = Tactics.reader(g, order, null, listed)
	var all: Array = x.all.filter(func(m): return m.k != "rest" and m.k not in SHED and m.k != "duck" and not walks(m))
	var sound: Array = all.filter(func(m): return _sound(g, m))
	var worth := {}
	for m in all:
		worth[m.id] = _worth(g, x, m)
	var chosen := []
	var why := {}
	# Only what goes for the chosen part. With nothing in reach, the cards stay general.
	var missing := false
	if part != "":
		var near := sound.filter(func(m): return concerns(g, m, part))
		missing = near.is_empty()
		if not missing:
			sound = near
			all = all.filter(func(m): return concerns(g, m, part))
	# A style may show one kind of move at two body parts.
	var twice: bool = WAYS.has(order.style)
	var take := func(m, reason := "") -> void:
		if m == null or m.k in ["rest", "duck"] or walks(m) or chosen.size() >= count or chosen.any(func(c): return c.k == m.k and c.get("form", "") == m.get("form", "") and (c.q == m.q or not twice)):
			return
		chosen.append(m)
		if reason != "":
			why[m.id] = reason
	var best := func(fits: Callable, extra := func(_m): return 0.0):
		var found := sound.filter(func(m): return fits.call(m) and not chosen.any(func(c): return c.k == m.k))
		return D.sorted_by(found, func(m): return worth[m.id] + extra.call(m), true)[0] if found else null

	if x.mercy != null:
		take.call(x.mercy, "Lower your guard and take them at their word.")
	var plan: Dictionary = x.plan(mind)
	var reason: String = plan.why if plan.aside or plan.steps.is_empty() else plan.title + ": " + plan.steps[mini(plan.at, plan.steps.size() - 1)].to_lower()
	var opening := _best_opening(g, best)
	if plain(order):
		# The plan leads unless something else is clearly better right now.
		var planned: float = worth.get(plan.move.id, 0.0)
		var top = best.call(func(_m): return true)
		if top != null and worth[top.id] > planned + 12 and (not opening or worth[top.id] > worth[opening[0].id] + 12):
			take.call(top)
		elif opening and worth[opening[0].id] > planned - 8:
			take.call(opening[0], opening[1])
		take.call(plan.move, reason if chosen.size() == int(x.mercy != null) else "")
		if opening:
			take.call(opening[0], opening[1])
	else:
		var style: String = order.style
		var suits := func(m) -> bool: return m != null and (style == "Balanced" or fit(g, m, style) > 0)
		if suits.call(plan.move) and sound.any(func(m): return m.id == plan.move.id):
			take.call(plan.move, reason)
		if opening and suits.call(opening[0]):
			take.call(opening[0], opening[1])
		var threat: bool = style != "Press" and g.foe.act != null and g.foe.act.group == "Strike"
		if style != "Balanced":
			if sound.filter(suits).size() < count:
				# A style would sooner take a longer shot than borrow from another.
				sound = all.filter(func(m): return _sound(g, m) or suits.call(m) and _sound(g, m, 0.7))
			var ranked: Array = D.sorted_by(sound.filter(suits), func(m): return worth[m.id] + fit(g, m, style), true)
			while ranked and chosen.size() < count - int(threat):
				# Spread over the body unless one part was asked for.
				var hit: Array = chosen.map(func(m): return m.q)
				var m: Dictionary = D.sorted_by(ranked, func(m): return worth[m.id] + fit(g, m, style) - (12 if part == "" and m.q != "" and m.q in hit else 0) - 18 * chosen.filter(func(c): return kind(g, c) == kind(g, m)).size(), true)[0]
				ranked.erase(m)
				take.call(m)
		if style in SPOTS and not missing:
			_pick_spots(g, chosen, style)
			if part != "" and chosen.size() < count:
				var spot = _spot(g, sound, chosen, style)
				if spot != null:
					chosen.append(spot)
	if part != "" and not missing and not chosen.any(func(m): return _answers(m, g)):
		# A blow already on its way is worth one card whatever the target.
		var answers: Array = x.all.filter(func(m): return not walks(m) and m.k != "duck" and _sound(g, m) and g.foe.act != null and g.foe.act.group == "Strike" and _answers(m, g))
		if answers and order.style != "Press":
			take.call(D.sorted_by(answers, func(m): return _worth(g, x, m) + fit(g, m, order.style) + m.chance * 0.2, true)[0])
	if not chosen.any(func(m): return _answers(m, g)):
		take.call(best.call(func(m): return _answers(m, g), func(m): return m.chance * 0.2))
	if not WAYS.has(order.style) or chosen.size() < 3:
		# A second target, so the choice is not only how to hit but where.
		var aimed: Array = chosen.filter(func(m): return m.group == "Strike").map(func(m): return m.q)
		take.call(best.call(func(m): return m.group == "Strike", func(m): return -12.0 if m.q in aimed else 0.0))
		take.call(best.call(func(m): return m.k in HOLDS or m.k in D.LOCKS or m.k in ESCAPES))
		take.call(best.call(func(m): return m.chance <= 65 and _force(m) >= 3, func(m): return _force(m) * 6))
	for m in D.sorted_by(sound, func(m): return worth[m.id], true) + D.sorted_by(all, func(m): return worth[m.id], true):
		if WAYS.has(order.style) and chosen.size() >= 3:
			break
		if chosen.is_empty() or _sound(g, m):
			take.call(m)
	return {"moves": chosen, "why": why, "mind": plan.mind, "missing": missing}


## What a style would call this move.
static func kind(g, m: Dictionary) -> String:
	if m.has("form"):
		return m.form
	return "point" if m.get("point", false) else "pommel" if m.k == "jab" and g.you.weap.get(m.p, "") != "" else m.k


static func fit(g, m: Dictionary, style: String) -> int:
	var own: int = WAYS.get(style, {}).get(kind(g, m), 0)
	# Cheap shots: low, or at the face and fingers.
	if own == 0 and style == "Dirty" and m.group == "Strike" and not m.has("form") and (m.q in D.LEGS or m.q == "head" or m.q.contains("hand")):
		return 40
	# Answers to the arm that holds the weapon.
	if own == 0 and style == "Counter" and m.group == "Strike" and not m.has("form") and m.k not in ["heavy", "smash", "bite"] and (m.q in D.ARMS or m.q.contains("hand")) and g.foe.weap[m.q[0] + " arm"] != "":
		return 35
	return own


## Whether a move goes for this part of the opponent.
static func concerns(g, m: Dictionary, part: String) -> bool:
	if m.group == "Strike" and m.k != "plant" or m.k in ["bite", "stool"]:
		return m.q == part
	if m.k in ["grab", "strip", "bind", "wrench", "press", "cradle", "single", "reinforce"] or m.k in D.LOCKS:
		return m.q == part or part.contains("hand") and m.q == part[0] + " arm"
	match m.k:
		"ash":
			return part == "head"
		"trip":
			return part in D.LEGS
		"tackle", "shove", "pin", "hip", "sacrifice":
			return part == "ribs"
		"drag", "shoulder":
			return part == g._hold(g.you, "q")
	return false


## Aims a blow already chosen at a spot the style likes, where that is still a fair chance.
static func _pick_spots(g, chosen: Array, style: String) -> void:
	for i in range(chosen.size() - 1, 0, -1):
		var aimed = _aimed(g, chosen[i], style)
		if aimed != null:
			chosen[i] = aimed
			return


static func _spot(g, sound: Array, chosen: Array, style: String):
	for m in sound:
		if chosen.any(func(c): return c.k == m.k and c.site != "") or fit(g, m, style) == 0 and m.group != "Strike":
			continue
		var aimed = _aimed(g, m, style)
		if aimed != null:
			return aimed
	return null


static func _aimed(g, m: Dictionary, style: String):
	if m.k not in D.AIMABLE or m.site != "" or m.get("form", "") == "feint" or not D.ZONES.has(m.q):
		return null
	var best = null
	for site in D.ZONES[m.q]:
		if site in SPOTS.get(style, []) and g.available(g.foe, m, site):
			var x: Dictionary = g.targeted(m, site)
			if x.chance >= 30 and (best == null or x.chance > best.chance):
				best = x
	return best


## A step and nothing more.
static func walks(m: Dictionary) -> bool:
	return m.has("to") and not m.get("point", false)


static func plain(order: Dictionary) -> bool:
	return order.style == "Balanced" and order.get("part", "") == ""


static func _worth(g, x, m: Dictionary) -> float:
	var value: float = x._merit(m)
	# Recent moves step back so the choice keeps changing.
	var i: int = g.you.recent.find(m.k)
	if i >= 0 and not m.has("to"):
		value -= [10, 7, 4][i]
	return value


## Whether a move would achieve something right now.
## A lower bar lets through longer shots and weaker blows.
static func _sound(g, m: Dictionary, bar := 1.0) -> bool:
	var you = g.you
	var foe = g.foe
	var z = foe.act
	if m.k in SHED:
		return false
	if you.load.get(m.p, 0.0) + m.use >= 92:
		return false
	if m.group in ["Strike", "Grapple"] and m.chance < 35 * bar:
		return false
	if m.group == "Strike":
		if m.power <= 70 * bar or m.get("through", 1.0) < 0.35 * bar:
			return false
		# The weaker hand only when it is the one that is free.
		if m.get("off", false) and g.ok(you, g.main_arm(you)):
			return false
	var gap: int = g._gap(g.feet.you, g.feet.foe)
	if m.k in COVER:
		# A guard needs something to stop, and has to be up in time.
		if z == null:
			return m.k == "guard" and gap <= 2 and you.guard <= g.t and foe.next - g.t <= 30
		return g.t + m.w < z.at and (z.group == "Strike" or z.k in D.ENTRIES and m.k == "brace" or g.advancing(z) and gap <= 2)
	if m.get("shaft", false):
		return g.shove_force(you, foe, m.power) >= 0.5
	if m.get("point", false):
		return gap == 1
	if m.k == "plant":
		return gap > 2 or g.advancing(z)
	if m.has("to"):
		var after: int = g._gap(g.feet.you + m.to, g.feet.foe)
		if gap > 1 and after >= gap:
			# Giving ground pays when they are bleeding faster, or a rush is coming.
			return after > gap and (g.loss(foe) > g.loss(you) + 2 or z != null and z.group == "Strike")
		if after > gap:
			return z != null or g.loss(foe) > g.loss(you) + 2 or you.fat > foe.fat + 25
	return true


static func _force(m: Dictionary) -> float:
	return (5.0 if m.k in D.LOCKS else 3.5 if m.k in D.ENTRIES else D.BASE_FORCE.get(m.k, 0.0)) * m.power / 100


## The best move for the best opening there is, with its reason, or [].
static func _best_opening(g, best: Callable) -> Array:
	# What only a trained hand can do with this moment.
	var m = best.call(func(m): return m.get("form", "") in ["stop", "renew", "glide", "disengage", "rising", "trap", "wrist", "gap", "wound"] and m.chance >= 40)
	if m != null:
		return [m, g.Fencing.FORMS[m.form].name]
	for o in _openings(g):
		m = best.call(o.fits, func(m): return _force(m) * 5)
		if m != null:
			return [m, o.why]
	return []


## Openings that exist right now, best first, with the moves that land in time.
static func _openings(g) -> Array:
	var you = g.you
	var foe = g.foe
	var t: int = g.t
	var list := []
	var add := func(why: String, until: float, fits: Callable) -> void:
		if until > t:
			list.append({"why": why, "fits": func(m): return t + m.w <= until and fits.call(m)})
	# A weak blow wastes an opening.
	var harms := func(m): return _force(m) > 0 and m.power > 70
	if g.top_fighter == null:
		add.call("You have their flank", you.flank, func(m): return m.k in D.ENTRIES)
	if g.d >= 2:
		add.call("Their spear is knocked aside", foe.wide, func(m): return m.k == "rush")
	if g.pinned(foe):
		add.call(foe.name + " is pinned", g.pinned_until, func(m): return m.k in D.LOCKS or m.k == "cradle")
	add.call(foe.name + " is off balance", g.opening(foe), harms)
	if you.hold != null:
		add.call("You hold their " + D.full(you.hold.q), INF, func(m): return m.k in D.LOCKS or m.k in ["hip", "shoulder", "sacrifice", "trip", "strip"])
	add.call(foe.name + " cannot see", foe.blind, harms)
	if g.floor_items and you.weap.values().all(func(w): return w == ""):
		add.call("A weapon is in reach", INF, func(m): return m.k == "take")
	return list


## Moves that meet the opponent's action before it lands, or break her hold.
static func _answers(m: Dictionary, g) -> bool:
	var z = g.foe.act
	if m.k in ESCAPES and (g.foe.hold != null or g.pinned(g.you)):
		return true
	if z == null or g.t + m.w >= z.at:
		return false
	if g.advancing(z) and (m.k in ["plant", "thrust"] or m.get("point", false)):
		return true
	if z.k in D.ENTRIES:
		return m.k in ["brace", "back"]
	if z.k == "plant":
		return m.k == "beat"
	return z.group == "Strike" and (m.k in DEFENSE or (m.k == "grab" and m.q == z.p))
