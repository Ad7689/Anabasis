## Chooses the moves suggested to the player. It only reads the duel: opponents
## still choose from Duel.picks(), and every legal move stays under More moves.
##
## Duel.picks() is a sound, varied list, so it stays the base. A move that uses an
## opening goes first, moves just played step back, and the last place goes to an
## answer to the opponent's move or else a heavy gamble.
##
## When the player has set a style or a goal, directed() puts the next step of a
## plan first, then other moves that serve it, and keeps the last place open.

const D = preload("res://scripts/data.gd")
const Tactics = preload("res://scripts/tactics.gd")
const DEFENSE := ["parry", "evade", "shield", "guard", "back"]
const ESCAPES := ["escape", "bridge", "shrimp", "roll"]


## Returns {"moves": up to count moves, "why": move id -> the opening it uses}.
static func choose(g, count: int) -> Dictionary:
	var you = g.you
	var foe = g.foe
	var all: Array = g.moves(you, foe).filter(func(m): return m.k != "rest")
	var worth := {}
	for m in all:
		worth[m.id] = _worth(g, m)
	var last: String = you.recent[0] if you.recent else ""
	var chosen := []
	var why := {}
	var fresh := func(m) -> bool:
		return not chosen.any(func(x): return x.k == m.k)
	var best := func(fits: Callable, extra: Callable):
		var found := all.filter(func(m): return fresh.call(m) and fits.call(m))
		return D.sorted_by(found, func(m): return worth[m.id] + extra.call(m), true)[0] if found else null

	# What only a trained hand can do with this moment.
	var trained := all.filter(func(m): return m.get("form", "") in ["stop", "renew", "glide", "disengage"] and m.chance >= 40)
	if trained:
		var m: Dictionary = D.sorted_by(trained, func(m): return m.score, true)[0]
		chosen.append(m)
		why[m.id] = g.Fencing.FORMS[m.form].name
	for o in _openings(g):
		if chosen:
			break
		var m = best.call(func(m): return m.chance >= 35 and m.k != last and o.fits.call(m), func(m): return _force(m) * 5)
		if m != null:
			chosen.append(m)
			why[m.id] = o.why
			break
	var base: Array = g.picks(you, foe).filter(func(m): return m.k != "rest")
	base = base.filter(func(m): return m.k not in you.recent.slice(0, 2)) + base.filter(func(m): return m.k in you.recent.slice(0, 2))
	for m in base:
		if chosen.size() < count - 1 and fresh.call(m):
			chosen.append(m)
	# A card that does its job badly is worse than a plain good move.
	var least: float = 0.4 * all.reduce(func(top, m): return maxf(top, m.score), 0.0)
	var special = null
	if not chosen.any(func(m): return _answers(m, g)):
		special = best.call(func(m): return m.score >= least and _answers(m, g), func(m): return m.chance * 0.2)
	if special == null:
		special = best.call(func(m): return m.score >= least and m.chance <= 65 and _force(m) >= 3, func(m): return _force(m) * 6)
	if special != null:
		chosen.append(special)
	for m in base:
		if chosen.size() < count and fresh.call(m):
			chosen.append(m)
	return {"moves": chosen, "why": why}


static func plain(order: Dictionary) -> bool:
	return order.style == "Balanced" and order.goal == "adapt"


## As choose(), for a style and a goal. "mind" is what the plan should remember
## if the player acts on this turn.
static func directed(g, count: int, order: Dictionary, mind: Dictionary) -> Dictionary:
	var free := choose(g, count)
	if plain(order):
		free.mind = mind
		return free
	var chosen := []
	var why := {}
	var take := func(m) -> void:
		if m != null and m.k != "rest" and chosen.size() < count and not chosen.any(func(x): return x.k == m.k):
			chosen.append(m)
	var plan: Dictionary = Tactics.think(g, order, mind)
	take.call(plan.move)
	if chosen:
		why[plan.move.id] = plan.why if plan.aside or plan.steps.is_empty() else plan.title + ": " + plan.steps[mini(plan.at, plan.steps.size() - 1)].to_lower()
	# An opening is worth seeing whatever the plan.
	for m in free.moves:
		if free.why.has(m.id):
			take.call(m)
			if chosen[-1].id == m.id and not why.has(m.id):
				why[m.id] = free.why[m.id]
	for m in Tactics.serving(g, order):
		if chosen.size() < count - 1:
			take.call(m)
	for m in free.moves:
		take.call(m)
	return {"moves": chosen, "why": why, "mind": plan.mind}


static func _worth(g, m: Dictionary) -> float:
	var value: float = g._appeal(g.you, g.foe, m)
	# Recent moves step back so the choice keeps changing.
	var i: int = g.you.recent.find(m.k)
	if i >= 0:
		value -= [24, 14, 7][i]
	# A spent arm drops what it holds.
	if m.p in D.ARMS and g.you.load[m.p] + m.use >= 96:
		value -= 40
	return value


static func _force(m: Dictionary) -> float:
	return (5.0 if m.k in D.LOCKS else 3.5 if m.k in D.ENTRIES else D.BASE_FORCE.get(m.k, 0.0)) * m.power / 100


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
	if g.advancing(z) and m.k in ["plant", "thrust"]:
		return true
	if z.k in D.ENTRIES:
		return m.k in ["brace", "back"]
	if z.k == "plant":
		return m.k == "beat"
	return z.group == "Strike" and (m.k in DEFENSE or (m.k == "grab" and m.q == z.p))
