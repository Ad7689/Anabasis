extends RefCounted
## What weapons and armor are made of, for fights on squares. Everything here is
## worked out from length, weight, balance and material. square_duel.gd uses it.
##
## A swing turns two things: the arm and the weapon. The work your muscles do is
## shared between them by how hard each is to turn. So a heavier, longer weapon is
## slower and tires you more, but carries more of the work into the blow.

const D = preload("res://scripts/data.gd")

## weight against steel, hardness, toughness, edge, price against plain steel.
const MATERIALS := [
	{"name": "Steel", "weight": 1.0, "hard": 1.0, "tough": 1.0, "keen": 1.0, "price": 1.25, "text": "Keen, hard and springy."},
	{"name": "Iron", "weight": 0.98, "hard": 0.8, "tough": 0.75, "keen": 0.86, "price": 0.55, "text": "Cheap. Dulls and bends sooner."},
	{"name": "Bronze", "weight": 1.12, "hard": 0.74, "tough": 1.7, "keen": 0.92, "price": 0.85, "text": "Heavy. Soft against armor, but hardly ever breaks."},
	{"name": "Obsidian", "weight": 0.6, "hard": 0.9, "tough": 0.07, "keen": 1.45, "price": 1.0, "text": "The sharpest edge there is. Shatters on metal."},
	{"name": "Bone", "weight": 0.5, "hard": 0.5, "tough": 0.3, "keen": 0.72, "price": 0.4, "text": "Very light and quick. Chips and cracks."},
]
const LENGTHS := ["", "short", "long"]
const BULKS := ["", "light", "thick"]
const BALANCES := ["", "hand-weighted", "tip-heavy"]
## How far out the weight sits, as a share of a point mass at the tip.
const SPREAD := {"sabre": 0.33, "dagger": 0.33, "hatchet": 0.6, "mace": 0.6, "spear": 0.12}
const ARM := 0.35            ## What the arm itself takes to turn, in kilogram square meters.
## Force of a square hit against the original rules. Slow heads are worth landing.
const WEIGHTY := {"sabre": 1.1, "hatchet": 1.2, "mace": 1.35, "dagger": 1.0, "spear": 0.78}
const HAFTED := ["hatchet", "mace", "spear"]
const SWINGS := ["cut", "heavy", "smash", "blunt"]
const POINTS := ["stab", "thrust", "plant"]
const EDGES := ["cut", "heavy"]
const LOADS := [0.0, 9.0, 22.0]   ## Kilograms of padded coat, mail and plate over ordinary clothes.
const SHIELD := 5.0
const BODIES := [1.0, 0.65, 0.25]   ## What a fist, elbow or foot gets through no metal, mail and plate.
## How much harder it is to get hold of someone, for a fighter with no grappling skill.
const READY := 45                   ## Their weapon is ready.
const ARMED := 25                   ## They are armed but busy or off balance.
const BARE := 10
const OPPONENTS := {
	"Tavra": {"metal": 1, "length": 0, "bulk": 0, "balance": 2}, "Veska": {"metal": 2, "length": 0, "bulk": 0, "balance": 0},
	"Sella": {"metal": 3, "length": 0, "bulk": 0, "balance": 0}, "Orra": {"metal": 1, "length": 2, "bulk": 2, "balance": 0},
	"Isel": {"metal": 0, "length": 0, "bulk": 1, "balance": 1}, "Nera": {"metal": 4, "length": 2, "bulk": 0, "balance": 0},
	"Sarna": {"metal": 0, "length": 0, "bulk": 2, "balance": 0},
}


## The weapon object a fighter carries. The first six keys are the ones duel.gd reads.
static func make(w: String, x: Dictionary):
	if w == "":
		return null
	var size: Array = D.DIMENSIONS[w]
	var length: float = [1.0, 0.85, 1.14][x.get("length", 0)]
	var balance: float = [1.0, 0.85, 1.22][x.get("balance", 0)]
	var metal: int = x.get("metal", 0)
	var weight: float = length * [1.0, 0.82, 1.26][x.get("bulk", 0)] * MATERIALS[metal].weight
	var turning := func(l: float, g: float, b: float) -> float: return g / 1000 * pow(l / 100, 2) * SPREAD[w] * b
	var plain: float = turning.call(size[0], size[1], 1.0)
	var own: float = turning.call(size[0] * length, size[1] * weight, balance)
	return {"cm": D.jround(size[0] * length), "grams": D.jround(size[1] * weight), "inertia": own / plain, "impact": 1.0,
		"edge": MATERIALS[metal].keen, "reach": length - 1,
		"kind": w, "metal": metal, "make": x.duplicate(), "turn": own, "plain": plain, "sharp": 1.0, "whole": 1.0}


## Changes to time, effort and force against the plain weapon of its kind.
static func handling(g: Dictionary, k: String, strength: float) -> Dictionary:
	var load_: float = (ARM + g.turn) / (ARM + g.plain)
	var share: float = (g.turn / (ARM + g.turn)) / (g.plain / (ARM + g.plain))
	var time := sqrt(load_)
	if time > 1:
		time = 1 + (time - 1) * (1 - strength * 0.01)
	if k in ["thrust", "plant"]:
		# A long shaft has to be drawn back before it can drive forward.
		return {"time": sqrt(time) * (1.7 if k == "thrust" else 1.0), "effort": sqrt(load_) * 1.25, "force": pow(share, 0.25) * WEIGHTY[g.kind]}
	if k in POINTS:
		# A thrust follows a straight line, so length and balance matter less.
		return {"time": sqrt(time), "effort": sqrt(load_), "force": pow(share, 0.25) * WEIGHTY[g.kind]}
	return {"time": time, "effort": load_, "force": pow(share, 0.55) * WEIGHTY[g.kind]}


static func material(g: Dictionary) -> Dictionary:
	return MATERIALS[g.metal]


static func title(w: String, x: Dictionary) -> String:
	if w == "":
		return D.WEAPONS[w][0]
	var words := [MATERIALS[x.get("metal", 0)].name + " " + w]
	for y in [LENGTHS[x.get("length", 0)], BULKS[x.get("bulk", 0)], BALANCES[x.get("balance", 0)]]:
		if y != "":
			words.append(y)
	return ", ".join(words)


## The weapon's state in a word or two, or "".
static func state(g: Dictionary) -> String:
	var words := []
	if g.whole < 0.35:
		words.append("cracked" if g.kind in HAFTED or g.metal >= 3 else "badly bent")
	elif g.whole < 0.7:
		words.append("chipped")
	if g.kind != "mace" and g.sharp < 0.75:
		words.append("blunt" if g.sharp < 0.45 else "dull")
	return " and ".join(words)


## What one layer of metal lets through. cut is what still cuts or pierces, blunt
## is the shock behind it. sound is how whole the layer is, from 0 to 1.
static func metal_layer(level: int, sound: float, k: String, force: float, hard: float) -> Dictionary:
	if k in EDGES:
		return {"cut": maxf(0, force * hard - (4.6 if level == 2 else 2.4) * sound), "blunt": force * (1 - (0.8 if level == 2 else 0.56) * sound)}
	if k in POINTS:
		return {"cut": maxf(0, force * hard - (3.9 if level == 2 else 1.4) * sound), "blunt": force * (1 - (0.88 if level == 2 else 0.74) * sound)}
	return {"cut": 0.0, "blunt": force * (1 - (0.27 if level == 2 else 0.1) * sound)}


static func price(w: String, x: Dictionary) -> int:
	var base := 0
	for s in D.STOCK:
		if s[0] == "weapon" and s[1] == w:
			base = s[2]
	var shaped := int(x.get("length", 0) > 0) + int(x.get("bulk", 0) > 0) + int(x.get("balance", 0) > 0)
	return maxi(6, D.jround(base * MATERIALS[x.get("metal", 0)].price + shaped * 4))


## What a weapon does against the plain steel one, in words for the smith.
static func compare(w: String, x: Dictionary) -> String:
	var g = make(w, x)
	var h := handling(g, "thrust" if w == "spear" else "stab" if w == "dagger" else "smash" if w == "mace" else "cut", 50)
	var plain := handling(make(w, {}), "thrust" if w == "spear" else "stab" if w == "dagger" else "smash" if w == "mace" else "cut", 50)
	var force: float = h.force / plain.force * (1.0 if w == "mace" else 0.5 + 0.5 * g.edge)
	var words := []
	for y in [[force, "force"], [plain.time / h.time, "speed"], [h.effort / plain.effort, "effort"]]:
		var n := D.jround((y[0] - 1) * 100)
		if n:
			words.append(("+" if n > 0 else "−") + str(absi(n)) + "% " + y[1])
	return ", ".join(words) if words else "Like the plain steel one"


## Four weapons on the smith's rack. The rack changes after every bout.
static func rack(seed_: int) -> Array:
	var random := RandomNumberGenerator.new()
	random.seed = seed_
	var out := []
	var kinds: Array = D.DIMENSIONS.keys()
	for i in 4:
		var w: String = kinds.pop_at(random.randi_range(0, kinds.size() - 1))
		var metal := random.randi_range(0, 4)
		if w == "mace" and metal == 3:
			metal = 2
		var x := {"metal": metal, "length": random.randi_range(0, 2), "bulk": random.randi_range(0, 2), "balance": random.randi_range(0, 2)}
		# Something about each has to be different from the plain steel in the shop.
		if x.values().all(func(v): return v == 0):
			x.balance = 2
		out.append({"w": w, "make": x})
	return out
