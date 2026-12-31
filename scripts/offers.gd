## Chooses the moves suggested to the player. It only reads the duel: opponents
## think for themselves, and every legal move stays under More moves.
##
## Each card has a different job. The first uses an opening, or is the next step of
## the plan. Then come an answer to what the opponent is doing, the best other
## blow, a way to change position and a heavy gamble, as far as each is any good.
## A move that would achieve nothing right now is left out, even if that
## leaves fewer cards. A style or goal puts the plan first and fills the middle with moves
## that serve it.

const D = preload("res://scripts/data.gd")
const Tactics = preload("res://scripts/tactics.gd")
const DEFENSE := ["parry", "evade", "shield", "guard", "back"]
const COVER := ["parry", "evade", "shield", "guard", "brace"]
const ESCAPES := ["escape", "bridge", "shrimp", "roll", "rise", "stand"]
const HOLDS := ["grab", "cradle", "single", "pin", "reinforce", "drag", "duck", "hip", "shoulder", "sacrifice", "trip", "tackle", "strip", "beat", "bind", "wrench", "press", "feint", "ash", "shove"]
const SHED := ["drop", "discard", "swap", "release", "loosen", "unwind"]


## Returns {"moves": up to count moves, "why": move id -> the reason, "mind": what
## the plan should remember if the player acts on this turn}.
static func directed(g, count: int, order: Dictionary, mind: Dictionary) -> Dictionary:
	# One reading of the legal moves serves everything below.
	var x = Tactics.reader(g, order)
	var all: Array = x.all.filter(func(m): return m.k != "rest")
	var sound: Array = all.filter(func(m): return _sound(g, m))
	var worth := {}
	for m in all:
		worth[m.id] = _worth(g, x, m)
	var chosen := []
	var why := {}
	var take := func(m, reason := "") -> void:
		if m == null or m.k == "rest" or chosen.size() >= count or chosen.any(func(c): return c.k == m.k and c.get("form", "") == m.get("form", "")):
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
		take.call(plan.move, reason)
		if opening:
			take.call(opening[0], opening[1])
		for m in x.suited():
			if chosen.size() < count - 1 and _sound(g, m):
				take.call(m)
	if not chosen.any(func(m): return _answers(m, g)):
		take.call(best.call(func(m): return _answers(m, g), func(m): return m.chance * 0.2))
	# A second target, so the choice is not only how to hit but where.
	var aimed: Array = chosen.filter(func(m): return m.group == "Strike").map(func(m): return m.q)
	take.call(best.call(func(m): return m.group == "Strike", func(m): return -12.0 if m.q in aimed else 0.0))
	take.call(best.call(func(m): return m.k in HOLDS or m.k in D.LOCKS or m.k in ESCAPES or m.has("to")))
	take.call(best.call(func(m): return m.chance <= 65 and _force(m) >= 3, func(m): return _force(m) * 6))
	for m in D.sorted_by(sound, func(m): return worth[m.id], true) + D.sorted_by(all, func(m): return worth[m.id], true):
		if chosen.size() < 2 or _sound(g, m):
			take.call(m)
	return {"moves": chosen, "why": why, "mind": plan.mind}


static func plain(order: Dictionary) -> bool:
	return order.style == "Balanced" and order.goal == "adapt"


static func _worth(g, x, m: Dictionary) -> float:
	var value: float = x._merit(m)
	# Recent moves step back so the choice keeps changing.
	var i: int = g.you.recent.find(m.k)
	if i >= 0 and not m.has("to"):
		value -= [10, 7, 4][i]
	return value


## Whether a move would achieve something right now.
static func _sound(g, m: Dictionary) -> bool:
	var you = g.you
	var foe = g.foe
	var z = foe.act
	if m.k in SHED:
		return false
	if you.load.get(m.p, 0.0) + m.use >= 92:
		return false
	if m.group in ["Strike", "Grapple"] and m.chance < 35:
		return false
	if m.group == "Strike":
		if m.power <= 70 or m.get("through", 1.0) < 0.35:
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
	var m = best.call(func(m): return m.get("form", "") in ["stop", "renew", "glide", "disengage"] and m.chance >= 40)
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
