extends RefCounted
## What a fight leaves behind on the road, and how it goes into the next one.
## A wound is {site, kind, shock, layers, damage, days, cost}. Its kind says what happens:
##   flesh  heals by itself in HEALS days
##   bad    has to be mended in a town within SETS days, or it sets badly
##   set    healed wrong. It stays, and has cost a rating
##   lost   gone for good: a finger, an ear
## Anything lighter is forgotten by the next morning.

const D = preload("res://scripts/data.gd")
const HEALS := 2
const SETS := 5
const DEEP := 3.5           ## The least a plain wound has to be worth to last.
const KEPT := {"flesh": 0.35, "bad": 0.5, "set": 0.3, "lost": 1.0}   ## How much of it is carried into a fight.
const MOST := 2.4           ## and the most, so that nothing breaks at the first touch.
const ACHE := 4             ## Pain a fight begins with for each bad wound.
const PRICE := 5            ## Points a wound costs when it sets badly,
const COSTS := {"head": D.COORDINATION, "ribs": D.CARDIO, "R arm": D.STRENGTH, "L arm": D.STRENGTH, "R hand": D.GRIP, "L hand": D.GRIP, "R leg": D.REFLEXES, "L leg": D.REFLEXES}   ## and from which rating.


static func zone(site: String) -> String:
	for q in D.PARTS:
		if site in D.ZONES[q]:
			return q
	return ""


static func _eye(site: String) -> bool:
	return site.ends_with("eye")


## What the fighter walks away with. Old wounds that were not touched stay as they were.
static func after(a, old: Array) -> Array:
	var out := []
	for site in a.tissue:
		var r: Dictionary = a.tissue[site]
		var was: Array = old.filter(func(w): return w.site == site)
		if was and r.shock <= was[0].get("brought", 0.0) + 0.01:
			out.append(was[0])
			continue
		if r.shock <= 0:
			continue
		var broken: bool = r.disabled or r.layers.values().any(func(x): return x in ["fractured", "splintered", "severed", "ruptured", "torn", "punctured", "lacerated", "dislocated"])
		if not broken and r.shock < DEEP:
			if was:
				out.append(was[0])
			continue
		var layers: Dictionary = r.layers.duplicate()
		out.append({"site": site, "kind": "lost" if r.lost else "bad" if broken else "flesh", "shock": r.shock, "layers": layers, "damage": r.damage.duplicate(), "days": 0,
			"cost": 2 if r.disabled else 1, "fresh": true})
	return out


## Puts them on a fighter about to begin. Broken limbs are bound and work, but weakly.
static func put(a, wounds: Array) -> void:
	var ache := 0
	for w in wounds:
		var n: float = KEPT[w.kind]
		var r: Dictionary = a.tissue[w.site]
		r.shock = minf(MOST, w.shock * n)
		w.brought = r.shock
		for key in w.damage:
			r.damage[key] = w.damage[key] * n
		for key in w.layers:
			if key not in ["artery", "lung", "brain", "heart"]:
				r.layers[key] = w.layers[key]
		r.lost = w.kind == "lost"
		# An eye sees again once it is mended, and never if it sets badly.
		r.disabled = r.lost or (_eye(w.site) and w.layers.has("eye"))
		a.harm[zone(w.site)] += r.shock
		ache += ACHE if w.kind == "bad" else 0
	a.pain = mini(24, ache)


## n days go by. Returns what the player should hear, and changes the ratings in body.
static func pass_days(wounds: Array, n: int, body: Array) -> Array:
	var news := []
	for w in wounds.duplicate():
		w.days += n
		if w.kind == "flesh" and w.days >= HEALS:
			wounds.erase(w)
		elif w.kind == "bad" and w.days >= SETS:
			w.kind = "set"
			var k: int = COSTS[zone(w.site)]
			body[k] = maxi(15, body[k] - PRICE)
			news.append([w.site, "Your %s set badly. %s %d" % [w.site, D.FIELDS[k], body[k]]])
	return news


static func worst(wounds: Array):
	var bad := wounds.filter(func(w): return w.kind == "bad")
	return D.sorted_by(bad, func(w): return w.days * 10 + w.cost, true)[0] if bad else null


static func text(w: Dictionary) -> String:
	var states: Array = w.layers.keys().filter(func(k): return k not in ["skin", "fat"]).map(func(k): return k + " " + w.layers[k])
	return ", ".join(states) if states else "deep cut" if w.layers.has("skin") else "deep bruise"


static func fate(w: Dictionary) -> String:
	match w.kind:
		"flesh": return "Heals by itself."
		"bad":
			var left: int = SETS - w.days
			return "Sets badly in %d %s." % [left, "day" if left == 1 else "days"]
		"set": return "Set badly. It will not get better."
	return "Gone for good."
