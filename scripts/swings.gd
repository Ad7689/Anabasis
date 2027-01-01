extends RefCounted
## Where blows go. A target is a flat map of a body, seen from the front in
## centimeters. A blow is aimed at a point, strays by some distance, and lands on
## the first thing in its way. square_duel.gd works out how far it strays.
##
## x runs to the attacker's right, so the target's right side is at negative x.

const D = preload("res://scripts/data.gd")
const WIDE := 61
const TALL := 186
const TRIES := 100           ## Swings behind every percentage. One of them is the one that happens.
const LEAD := 8.0            ## How far a swing travels across the body before its mark, and after.
const RUN := 12.0
const TORSO := Vector2(0, 116)
const AIMS := {"head": Vector2(0, 160), "ribs": TORSO, "R arm": Vector2(-30, 116), "L arm": Vector2(30, 116), "R hand": Vector2(-33, 128), "L hand": Vector2(33, 128),
	"R leg": Vector2(-11, 50), "L leg": Vector2(11, 50)}
## Small marks are swung at with more care, but a head is never still.
const CARE := {"head": 1.2, "R arm": 0.72, "L arm": 0.72, "R hand": 0.62, "L hand": 0.62, "R leg": 0.9, "L leg": 0.9}
const EXACT := 0.6           ## The same for one exact spot, on top of the time it takes.
## Middle parts, then the left half of the body as [from x, y, to x, y, radius].
## Later ones lie in front of earlier ones.
const MIDDLE := {"pelvis": [-9, 91, 9, 91, 8], "abdomen": [0, 101, 0, 112, 10], "breastbone": [0, 122, 0, 137, 5.5], "neck": [0, 142, 0, 147, 5], "skull": [0, 167, 0, 169, 9.5],
	"jaw": [0, 151, 0, 152, 5.5], "teeth": [-1.5, 153.5, 1.5, 153.5, 1.8], "nose": [0, 158, 0, 160, 2.2]}
const HALF := {"flank": [14, 99, 14, 111, 5], "ribs": [9, 118, 10, 133, 9], "ear": [9, 160, 9, 162, 2], "eye": [3.3, 163, 3.7, 163, 1.8],
	"foot": [13, 3, 17, 3, 4.5], "ankle": [12, 10, 12, 12, 4], "calf": [14, 24, 14, 37, 4.5], "shin": [11, 17, 11, 42, 4.5], "knee": [11, 50, 11, 51, 6], "thigh": [10, 60, 10, 82, 8]}
const LIMB := {"shoulder": [22, 136, 23, 136, 7], "upper arm": [26, 130, 29, 114, 5.5], "elbow": [31, 107, 31, 108, 5], "forearm": [31, 111, 32, 118, 4.5], "wrist": [33, 121, 33, 122, 3.5],
	"palm": [33, 126, 33, 127, 4.5], "thumb": [28.5, 126, 28.5, 129, 1.6], "index finger": [30.5, 131, 30.5, 133, 1.4], "middle finger": [32.8, 132, 32.8, 134, 1.4],
	"ring finger": [35, 131.5, 35, 133.5, 1.4], "little finger": [37.2, 130, 37.2, 132, 1.4]}
## A raised arm covers the chest on its side and the face.
const RAISED := {"shoulder": [22, 136, 22, 137, 7], "upper arm": [23, 130, 18, 121, 5.5], "elbow": [16, 118, 16, 119, 5], "forearm": [14, 123, 8, 141, 4.5], "wrist": [7, 145, 7, 146, 3.5],
	"palm": [6, 150, 6, 151, 4.5], "thumb": [1.5, 150, 1.5, 152, 1.6], "index finger": [3, 155, 3, 157, 1.4], "middle finger": [5.2, 156, 5.2, 158, 1.4],
	"ring finger": [7.5, 155.5, 7.5, 157.5, 1.4], "little finger": [9.7, 154, 9.7, 156, 1.4]}

## An arm lifted for a heavy swing leaves its side bare.
const LIFTED := {"shoulder": [21, 139, 22, 140, 7], "upper arm": [24, 143, 27, 156, 5.5], "elbow": [28, 161, 28, 162, 5], "forearm": [27, 165, 23, 173, 4.5], "wrist": [22, 175, 22, 176, 3.5],
	"palm": [21, 179, 21, 180, 4.5], "thumb": [17, 178, 17, 180, 1.6], "index finger": [18.5, 182, 18.5, 184, 1.4], "middle finger": [20.8, 183, 20.8, 184, 1.4],
	"ring finger": [23, 182.5, 23, 184, 1.4], "little finger": [25.2, 181, 25.2, 183, 1.4]}

const SHOWS := {"jaw": Vector2(0, -3), "pelvis": Vector2(0, -3), "elbow": Vector2(0, -4), "wrist": Vector2(0, -3), "calf": Vector2(3.5, 0)}

static var _maps := {}
static var _sites := []
static var _zones := {}
static var _spreads := []
static var _tables := {}      ## Swings already worked out: [tries, shares, spots].
static var _errors := PackedVector2Array()
static var _busy := Mutex.new()


## The spot numbers start at 1. 0 is empty air.
static func site(i: int) -> String:
	return _sites[i - 1]


static func zone(i: int) -> String:
	return _zones[_sites[i - 1]]


static func part_of(x: String) -> String:
	return _zones[x]


## Where an arm is. guard names a raised arm, or one lifted to swing after a "^".
static func _limb(guard: String, side: String) -> Dictionary:
	if guard == "" or guard.trim_prefix("^")[0].to_lower() != side[0]:
		return LIMB
	return LIFTED if guard[0] == "^" else RAISED


## A picture of the body: which spot is at each square centimeter. guard is the
## raised arm, and thick how far out a blunt thing still touches.
static func body(guard: String, thick: int) -> PackedByteArray:
	var key := guard + str(thick)
	_busy.lock()
	if _sites.is_empty():
		for q in D.PARTS:
			for x in D.ZONES[q]:
				_sites.append(x)
				_zones[x] = q
	if not _maps.has(key):
		_maps[key] = _paint(guard, thick)
	var map: PackedByteArray = _maps[key]
	_busy.unlock()
	return map


static func _paint(guard: String, thick: int) -> PackedByteArray:
	var map := PackedByteArray()
	map.resize(2 * WIDE * TALL)
	var layers := []
	for x in ["foot", "ankle", "calf", "shin", "knee", "thigh"]:
		layers += _pair(x, HALF[x])
	layers += _pair("flank", HALF.flank)
	for x in ["pelvis", "abdomen"]:
		layers.append([x, MIDDLE[x]])
	layers += _pair("ribs", HALF.ribs)
	for x in ["breastbone", "neck", "skull"]:
		layers.append([x, MIDDLE[x]])
	layers += _pair("ear", HALF.ear)
	for x in ["jaw", "teeth", "nose"]:
		layers.append([x, MIDDLE[x]])
	layers += _pair("eye", HALF.eye)
	for side in ["left", "right"]:
		var arm := _limb(guard, side)
		for x in LIMB:
			layers.append([side + " " + x, _mirror(arm[x], side)])
	for x in layers:
		var a := Vector2(x[1][0], x[1][1])
		var b := Vector2(x[1][2], x[1][3])
		# A blunt head spans fingers and features, but does not make them easier to pick out.
		var r: float = x[1][4] + (thick if x[1][4] > 3 else 0)
		var i := _sites.find(x[0]) + 1
		for y in range(maxi(0, int(minf(a.y, b.y) - r)), mini(TALL, int(maxf(a.y, b.y) + r) + 2)):
			for c in range(int(floorf(minf(a.x, b.x) - r)), int(maxf(a.x, b.x) + r) + 2):
				if Geometry2D.get_closest_point_to_segment(Vector2(c, y), a, b).distance_to(Vector2(c, y)) <= r:
					map[y * 2 * WIDE + c + WIDE] = i
	return map


## The middle of one spot.
static func mark(x: String, guard: String) -> Vector2:
	var shape: Array
	if MIDDLE.has(x):
		shape = MIDDLE[x]
	else:
		var side := x.get_slice(" ", 0)
		var part := x.substr(side.length() + 1)
		if HALF.has(part):
			shape = _mirror(HALF[part], side)
		else:
			shape = _mirror(_limb(guard, side)[part], side)
	var middle := Vector2(shape[0] + shape[2], shape[1] + shape[3]) / 2
	# Parts half covered by their neighbors are aimed at where they show.
	for each in SHOWS:
		if x.ends_with(each):
			middle += SHOWS[each] * Vector2(signf(shape[0]), 1)
	return middle


static func _mirror(x: Array, side: String) -> Array:
	return x if side == "left" else [-x[0], x[1], -x[2], x[3], x[4]]


static func _pair(x: String, shape: Array) -> Array:
	return ["left", "right"].map(func(side): return [side + " " + x, _mirror(shape, side)])


static func at(map: PackedByteArray, p: Vector2) -> int:
	var x := roundi(p.x) + WIDE
	var y := roundi(p.y)
	return 0 if x < 0 or x >= 2 * WIDE or y < 0 or y >= TALL else map[y * 2 * WIDE + x]


## How far try number i of 100 goes astray, at a spread of 1. The later, the farther.
static func error(i: int) -> Vector2:
	return Vector2.from_angle(i * 2.39996) * sqrt(-2 * log(1 - (i + 0.5) / TRIES))


## The way a swing travels across the body, or nothing for a thrust or a punch.
static func path(k: String, from: int, q: String) -> Vector2:
	match k:
		"cut", "blunt": return Vector2(-from, -0.35).normalized()
		"heavy", "smash": return Vector2(-from, -0.2 if q.contains("leg") else -0.9).normalized()
	return Vector2.ZERO


## Every one of the 100 tries, as the spot each meets. hand is 1 for the right.
static func tries(map: PackedByteArray, mark: Vector2, way: Vector2, spread: float, hand := 1) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(TRIES)
	# The path as whole centimeters. A thrust has only the one point.
	var steps: Array[Vector2i] = [Vector2i.ZERO]
	if way != Vector2.ZERO:
		steps = []
		for i in 11:
			steps.append(Vector2i((way * (-LEAD + i * (LEAD + RUN) / 10)).round()))
	var lean := Vector2(hand, 1) * spread
	if _errors.is_empty():
		var made := PackedVector2Array()
		for i in TRIES:
			made.append(error(i))
		_errors = made
	for i in TRIES:
		var to := Vector2i((mark + _errors[i] * lean).round())
		for v in steps:
			var x := to.x + v.x + WIDE
			var y := to.y + v.y
			if x >= 0 and x < 2 * WIDE and y >= 0 and y < TALL:
				var hit := map[y * 2 * WIDE + x]
				if hit:
					out[i] = hit
					break
	return out


static func recall(key: String):
	_busy.lock()
	var x = _tables.get(key)
	_busy.unlock()
	return x


static func remember(key: String, made: PackedByteArray) -> Array:
	var shares := {"all": 0}
	var spots := []
	for i in made:
		if i:
			var x := site(i)
			if not shares.has(x):
				spots.append(x)
			shares.all += 1
			shares[x] = shares.get(x, 0) + 1
			shares[_zones[x]] = shares.get(_zones[x], 0) + 1
	_busy.lock()
	if _tables.size() > 20000:
		_tables = {}
	_tables[key] = [made, shares, spots]
	_busy.unlock()
	return [made, shares, spots]


## The spread, in centimeters, that puts this many of 100 thrusts somewhere on the torso.
static func spread(control: int) -> float:
	var map := body("", 0)
	_busy.lock()
	if _spreads.is_empty():
		_spreads.resize(101)
		var s := 4.0
		for c in range(100, -1, -1):
			while s < 90 and _on_torso(map, s) > c:
				s += 0.5
			_spreads[c] = s
	var out: float = _spreads[clampi(control, 0, 100)]
	_busy.unlock()
	return out


static func _on_torso(map: PackedByteArray, s: float) -> int:
	var n := 0
	for i in TRIES:
		var hit := at(map, TORSO + error(i) * s)
		n += int(hit > 0 and _zones[_sites[hit - 1]] == "ribs")
	return n


## How a clean miss looks, from where it went.
static func astray(q: String, i: int) -> String:
	var e := error(i)
	if absf(e.y) > absf(e.x):
		if e.y > 0:
			return "passes overhead" if q == "head" else "goes too high"
		return "falls short" if q == "head" else "goes too low"
	return "goes wide"
