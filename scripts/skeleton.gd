extends RefCounted
## Bodies made of weights, bones and muscles, moved in small steps of time.
##
## A body is 16 weights. Bones hold two of them at a fixed distance. A muscle pulls
## two of them toward the distance they have in the pose the fighter wants, but
## never harder than its strength allows, and less when it is already moving fast.
## Nothing holds a body up except its own legs pushing on the ground. So balance,
## falling, knockback and the speed of a swing all come out of the same loop.
##
## Meters, kilograms and seconds. x runs from the attacker to the other fighter, y
## is up, and z runs to the right of someone looking along x.

enum {HEAD, CHEST, PELVIS, R_SHOULDER, L_SHOULDER, R_ELBOW, L_ELBOW, R_HAND, L_HAND, R_HIP, L_HIP, R_KNEE, L_KNEE, R_FOOT, L_FOOT, TIP}
const N := 16
const DT := 1.0 / 240.0
const GRAVITY := 9.8
const SOLE := 0.04
const GRIP := 0.85           ## Boots on dry boards.
## Shares of body weight. The weapon's weight is added at TIP and in the hand.
const SHARE := [0.08, 0.24, 0.20, 0.035, 0.035, 0.025, 0.025, 0.015, 0.015, 0.06, 0.06, 0.055, 0.055, 0.03, 0.03, 0.0]
const BONES := [[0, 1], [1, 3], [1, 4], [3, 4], [1, 2], [2, 9], [2, 10], [9, 10], [3, 5], [5, 7], [4, 6], [6, 8], [9, 11], [11, 13], [10, 12], [12, 14], [7, 15]]
## [from, to, newtons, group]. Groups: 0 torso, 1 right arm, 2 left arm, 3 right leg, 4 left leg.
const MUSCLES := [
	[0, 3, 260, 0], [0, 4, 260, 0], [0, 2, 260, 0],
	[3, 9, 900, 0], [4, 10, 900, 0], [3, 10, 1000, 0], [4, 9, 1000, 0], [1, 9, 700, 0], [1, 10, 700, 0],
	[1, 7, 520, 1], [1, 5, 160, 1], [1, 8, 420, 2], [1, 6, 160, 2], [7, 15, 300, 1],
	[13, 9, 1500, 3], [14, 10, 1500, 4], [13, 1, 500, 3], [14, 1, 500, 4], [13, 10, 500, 3], [14, 9, 500, 4],
	[11, 2, 700, 3], [11, 10, 500, 3], [12, 2, 700, 4], [12, 9, 500, 4], [13, 14, 200, 3]]
## Arms and weapons are steered in a direction, not just to a distance. These are the
## first and last of them in MUSCLES.
const STEER := 9
const STEERED := 14
const FASTEST := 9.0         ## Meters a second at which a muscle can no longer push.

var p := PackedVector3Array()        ## Where every weight is,
var was := PackedVector3Array()      ## and where it was one step ago.
var inv := PackedFloat32Array()      ## One over its mass.
var from := PackedInt32Array()       ## Every bone, muscle and grip:
var to := PackedInt32Array()
var rest := PackedFloat32Array()     ## the distance it wants,
var pull := PackedFloat32Array()     ## the most it can pull in one step, 0 for a bone,
var last := PackedFloat32Array()     ## and its length one step ago.
var group := PackedInt32Array()
var aim := PackedVector3Array()      ## For steered muscles, the way and distance wanted,
var bent := PackedVector3Array()     ## and what it was one step ago.
var mass := PackedFloat32Array()     ## Kilograms of each body.
var friction := PackedFloat32Array()
var time := 0.0
var poise := []              ## How each body keeps its feet: see add().


static func arm(root: Vector3, end: Vector3, first: float, second: float, pole: Vector3) -> Vector3:
	var way := end - root
	var far := clampf(way.length(), 0.01, first + second - 0.002)
	var along := (first * first - second * second + far * far) / (2 * far)
	var axis := way.normalized()
	var out := (pole - axis * pole.dot(axis)).normalized()
	return root + axis * along + out * sqrt(maxf(0, first * first - along * along))


## Adds a body. x: kilos, right-handed or not, weapon {"cm", "kilos" at the tip}, and
## strength, a share of full for each of the five muscle groups. Returns its number.
func add(kilos: float, tip_kilos: float, strength: Array, pose: PackedVector3Array, grip := GRIP, wits := 0.16) -> int:
	var i := mass.size()
	var base := i * N
	mass.append(kilos + tip_kilos)
	friction.append(grip)
	# wits: seconds before the body answers a push. sole: how far a foot can shift the
	# weight without moving, in meters. foot: the one in the air, or -1. steps: taken so far.
	poise.append({"wits": wits, "sole": 0.11, "foot": -1, "until": 0.0, "goal": Vector3.ZERO, "alarm": -1.0, "steps": 0, "on": true,
		"legs": [strength[3], strength[4]],
		"stance": [(pose[R_FOOT] - pose[PELVIS]) * Vector3(1, 0, 1), (pose[L_FOOT] - pose[PELVIS]) * Vector3(1, 0, 1)]})
	for j in N:
		p.append(pose[j])
		was.append(pose[j])
		inv.append(1.0 / maxf(0.05, SHARE[j] * kilos + (tip_kilos if j == TIP else 0.0)))
	for x in BONES:
		_join(base + x[0], base + x[1], 0.0, -1)
	for k in MUSCLES.size():
		var x: Array = MUSCLES[k]
		_join(base + x[0], base + x[1], maxf(0.02, strength[x[3]]) * x[2] * DT * DT, x[3])
		if k >= STEER and k < STEERED:
			group[-1] = 5
	return i


func _join(a: int, b: int, most: float, which: int) -> void:
	from.append(a)
	to.append(b)
	var far := p[a].distance_to(p[b])
	rest.append(far)
	last.append(far)
	pull.append(most)
	group.append(which)
	aim.append(p[b] - p[a])
	bent.append(p[b] - p[a])


## A hand closes on something. force is what tears it loose again, in newtons.
func hold(a: int, b: int, force: float) -> int:
	_join(a, b, force * DT * DT, 9)
	rest[-1] = 0.03
	return from.size() - 1


## What the muscles of body i want from now on.
func want(i: int, pose: PackedVector3Array) -> void:
	var k := i * (BONES.size() + MUSCLES.size()) + BONES.size()
	for x in MUSCLES:
		aim[k] = pose[x[1]] - pose[x[0]]
		rest[k] = aim[k].length()
		k += 1


func weaken(i: int, by: float) -> void:
	var k := i * (BONES.size() + MUSCLES.size()) + BONES.size()
	for x in MUSCLES:
		pull[k] *= by
		k += 1


## Gives a weight a push, in kilogram meters a second.
func strike(j: int, push: Vector3) -> void:
	was[j] -= push * inv[j] * DT


func drift(i: int, v: Vector3) -> void:
	for j in range(i * N, i * N + N):
		was[j] -= v * DT


func speed(j: int) -> Vector3:
	return (p[j] - was[j]) / DT


func center(i: int) -> Vector3:
	var sum := Vector3.ZERO
	var all := 0.0
	for j in range(i * N, i * N + N):
		sum += p[j] / inv[j]
		all += 1 / inv[j]
	return sum / all


## Where the weight is headed: a body that stops its feet here comes to rest.
func headed(i: int) -> Vector3:
	var c := center(i)
	var v := Vector3.ZERO
	for j in range(i * N, i * N + N):
		v += (p[j] - was[j]) / inv[j]
	v /= mass[i] * DT
	var out := c + v * sqrt(maxf(0.2, c.y) / GRAVITY)
	return Vector3(out.x, 0, out.z)


## Shifts weight over the feet, and takes a step when that is not enough.
func _balance(i: int, span: float) -> void:
	var x: Dictionary = poise[i]
	if not x.on or down(i):
		return
	var b := i * N
	var right := p[b + R_FOOT] * Vector3(1, 0, 1)
	var left := p[b + L_FOOT] * Vector3(1, 0, 1)
	var goal := headed(i)
	if x.foot >= 0:
		var foot: int = b + x.foot
		if time >= x.until:
			_slack(i, x.foot, 1.0)
			x.foot = -1
			x.alarm = -1.0
		else:
			var left_: float = maxf(0.02, x.until - time)
			var side_ := 0 if x.foot == R_FOOT else 1
			var way: Vector3 = goal + x.stance[side_] * 0.9 - p[foot]
			way.y = 0.06 if left_ > 0.05 else SOLE - p[foot].y
			was[foot] = p[foot] - (way / left_).limit_length(5.0 * x.legs[side_]) * DT
			return
	# The nearest point the feet can push from.
	var line := left - right
	var over := right + line * clampf((goal - right).dot(line) / maxf(0.01, line.length_squared()), 0, 1)
	var off := goal - over
	var far := off.length()
	if far < 0.005:
		return
	var firm: float = x.sole * minf(1, minf(x.legs[0], x.legs[1]) * 1.2)
	var push := off / far * minf(far * 1.6, firm) * mass[i] * GRAVITY / 0.95 * span
	for j in [CHEST, PELVIS]:
		was[b + j] += push * 0.5 * inv[b + j] * DT
	if far <= firm * 1.25:
		x.alarm = -1.0
	elif x.alarm < 0:
		x.alarm = time
	elif time - x.alarm >= x.wits:
		# The foot that is farther from where the weight is going has to move.
		x.foot = R_FOOT if right.distance_to(goal + x.stance[0]) * (0.3 + x.legs[1]) > left.distance_to(goal + x.stance[1]) * (0.3 + x.legs[0]) else L_FOOT
		x.until = time + 0.17
		x.steps += 1
		_slack(i, x.foot, 0.08)


func _slack(i: int, foot: int, by: float) -> void:
	var k := i * (BONES.size() + MUSCLES.size()) + BONES.size()
	var side_ := 3 if foot == R_FOOT else 4
	for m in MUSCLES:
		if m[3] == side_:
			pull[k] = maxf(0.02, poise[i].legs[side_ - 3]) * m[2] * DT * DT * by
		k += 1


func run(steps: int) -> void:
	var fall := Vector3(0, -GRAVITY * DT * DT, 0)
	var links := from.size()
	var points := p.size()
	var top := FASTEST * DT
	for step in steps:
		if step % 4 == 0:
			for i in mass.size():
				_balance(i, 4 * DT)
		for j in points:
			var here := p[j]
			p[j] = here + (here - was[j]) * 0.9985 + fall
			was[j] = here
		for k in links:
			var a := from[k]
			var b := to[k]
			var way := p[b] - p[a]
			if group[k] == 5:
				var off := way - aim[k]
				var gone := way - bent[k]
				bent[k] = way
				var wide := off.length()
				if wide > 0.0001:
					var give := pull[k]
					var toward := -off.dot(gone) / wide
					if toward > 0:
						give *= maxf(0.0, 1 - toward / top)
					var shove := off * (minf(wide / (inv[a] + inv[b]), give) / wide)
					p[a] += shove * inv[a]
					p[b] -= shove * inv[b]
				continue
			var far := way.length()
			if far < 0.0001:
				continue
			var need := (far - rest[k]) / (inv[a] + inv[b])
			var most := pull[k]
			if most > 0:
				# A muscle that is already shortening or lengthening fast has less to give.
				var rate := far - last[k]
				last[k] = far
				if (rate > 0) != (need > 0):
					most *= maxf(0.0, 1 - absf(rate) / top)
				need = clampf(need, -most, most)
			var push := way * (need / far)
			p[a] += push * inv[a]
			p[b] -= push * inv[b]
		for j in points:
			var here := p[j]
			if here.y < SOLE:
				var deep := SOLE - here.y
				var slid := Vector2(here.x - was[j].x, here.z - was[j].z)
				var far := slid.length()
				var hold_ := deep * friction[j / N]
				if far <= hold_:
					p[j] = Vector3(was[j].x, SOLE, was[j].z)
				else:
					p[j] = Vector3(here.x - slid.x / far * hold_, SOLE, here.z - slid.y / far * hold_)
		time += DT


func down(i: int) -> bool:
	return p[i * N + PELVIS].y < 0.55 or p[i * N + CHEST].y < 0.75
