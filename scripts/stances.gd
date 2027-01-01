extends RefCounted
## The shapes a fighter's muscles aim for. A pose is where all 16 weights of a body
## would be if nothing got in the way. skeleton.gd does the moving.

const Skeleton = preload("res://scripts/skeleton.gd")


## x may give: lean (meters the chest is ahead), low (meters dropped), twist (radians,
## positive turns the right shoulder forward), hand and off (hands), point (the way the
## weapon points), front and back (feet), blade (weapon length).
## Everything is for a right-handed fighter looking along x.
static func pose(x := {}) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(16)
	var low: float = x.get("low", 0.06)
	var lean: float = x.get("lean", 0.05)
	var twist: float = x.get("twist", -0.35)
	var at: float = x.get("at", 0.0)
	var pelvis := Vector3(at, 0.95 - low, 0)
	var chest := pelvis + Vector3(lean, sqrt(maxf(0.01, 0.16 - lean * lean)), 0)
	var turn := Vector3(sin(twist), 0, cos(twist))
	out[0] = chest + Vector3(lean * 0.5, 0.3, 0)
	out[1] = chest
	out[2] = pelvis
	out[3] = chest + turn * 0.2 + Vector3(0, 0.07, 0)
	out[4] = chest - turn * 0.2 + Vector3(0, 0.07, 0)
	var hips := Vector3(sin(twist * 0.5), 0, cos(twist * 0.5)) * 0.1
	out[9] = pelvis + hips - Vector3(0, 0.03, 0)
	out[10] = pelvis - hips - Vector3(0, 0.03, 0)
	out[13] = x.get("back", Vector3(-0.27, 0.04, 0.17))
	out[14] = x.get("front", Vector3(0.27, 0.04, -0.13))
	out[11] = Skeleton.arm(out[9], out[13], 0.45, 0.45, Vector3(1, 0, 0.2))
	out[12] = Skeleton.arm(out[10], out[14], 0.45, 0.45, Vector3(1, 0, -0.2))
	out[7] = _reach(out[3], x.get("hand", Vector3(0.42, 1.12, 0.12)) + Vector3(at, 0, 0))
	out[8] = _reach(out[4], x.get("off", Vector3(0.35, 1.15, -0.2)) + Vector3(at, 0, 0))
	out[5] = Skeleton.arm(out[3], out[7], 0.3, 0.28, Vector3(-0.3, -1, 0.5))
	out[6] = Skeleton.arm(out[4], out[8], 0.3, 0.28, Vector3(-0.3, -1, -0.5))
	out[15] = out[7] + x.get("point", Vector3(0.7, 0.6, 0)).normalized() * x.get("blade", 0.1)
	return out


static func _reach(from: Vector3, to: Vector3) -> Vector3:
	var way := to - from
	return from + way.limit_length(0.57)


## The same pose for a left-handed fighter, or one facing the other way.
static func mirror(x: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in 16:
		var j: int = i if i in [0, 1, 2, 15] else i + 1 if i % 2 == 1 else i - 1
		out.append(x[j] * Vector3(1, 1, -1))
	return out


static func opposite(x: PackedVector3Array, apart: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for v in x:
		out.append(Vector3(apart - v.x, v.y, -v.z))
	return out


## How a blow is made: drawn back for some seconds, driven at the mark, then on past it.
## mark is where it should land, from the attacker's feet. from is 1 when a swing
## comes from the weapon's own side.
static func blow(k: String, mark: Vector3, blade: float, from := 1) -> Dictionary:
	var side := float(from)
	var far := {"blade": blade, "lean": 0.16, "at": 0.12, "front": Vector3(0.45, 0.04, -0.13), "back": Vector3(-0.3, 0.04, 0.17)}
	var near := {"blade": blade, "lean": -0.04, "low": 0.08}
	var make := func(draw: float, wind: Dictionary, hit: Dictionary, go: Dictionary) -> Dictionary:
		return {"draw": draw, "wind": pose(near.merged(wind, true)), "hit": pose(far.merged(hit, true)), "go": pose(far.merged(go, true))}
	match k:
		"cut", "blunt", "hook":
			return make.call(0.2, {"twist": -0.75 * side, "hand": Vector3(0.0, 1.45, 0.4 * side), "point": Vector3(-0.35, 0.6, 0.75 * side)},
				{"twist": 0.3 * side, "hand": Vector3(0.55, mark.y, 0.05 * side), "point": Vector3(1, 0, 0.25 * side)},
				{"twist": 0.8 * side, "hand": Vector3(0.4, mark.y - 0.05, -0.4 * side), "point": Vector3(0.4, -0.1, -1 * side)})
		"heavy", "smash":
			return make.call(0.34, {"twist": -0.9 * side, "hand": Vector3(-0.05, 1.8, 0.3 * side), "off": Vector3(0.05, 1.65, 0.05), "point": Vector3(-0.75, 0.55, 0.35 * side)},
				{"twist": 0.3 * side, "low": 0.1, "lean": 0.24, "hand": Vector3(0.55, mark.y + 0.2, 0.05 * side), "off": Vector3(0.4, mark.y + 0.15, 0), "point": Vector3(0.95, 0.1, 0.1 * side)},
				{"twist": 0.8 * side, "low": 0.16, "lean": 0.3, "hand": Vector3(0.4, mark.y - 0.35, -0.3 * side), "off": Vector3(0.3, mark.y - 0.3, -0.3), "point": Vector3(0.6, -0.7, -0.5 * side)})
		"thrust", "stab", "plant":
			var out := {"twist": 0.6, "lean": 0.24, "hand": Vector3(0.8, mark.y, 0), "point": Vector3(1, 0, 0)}
			return make.call(0.16, {"twist": -0.75, "hand": Vector3(0.0, mark.y, 0.28), "point": Vector3(1, 0, -0.1)}, out, out)
		"kick":
			var out := {"lean": -0.12, "at": 0.0, "front": Vector3(0.1, 0.04, -0.08), "back": Vector3(0.95, clampf(mark.y, 0.3, 1.0), 0.0), "low": 0.04}
			return make.call(0.16, {"lean": -0.05, "back": Vector3(-0.1, 0.35, 0.12), "low": 0.04}, out, out)
		"elbow":
			var out := {"twist": 0.95, "hand": Vector3(0.2, 1.35, -0.25)}
			return make.call(0.12, {"twist": -0.8, "hand": Vector3(0.05, 1.3, 0.3)}, out, out)
	# A punch.
	var out := {"twist": 0.75, "hand": Vector3(0.8, mark.y, 0)}
	return make.call(0.12, {"twist": -0.65, "hand": Vector3(0.05, 1.3, 0.25)}, out, out)
