extends RefCounted
## Asks skeleton.gd what bodies would do: how hard a swing arrives, where a miss
## carries someone, whether a push is stepped out of, whether a throw comes off.
## Answers are kept, because the same bodies come up again and again in a fight.
##
## A body here is {"kilos", "s": strength of torso, arms and legs, "grip": of the boots,
## "wits": seconds before it answers a push, "low": how far it is crouched}.

const K = preload("res://scripts/skeleton.gd")
const Stances = preload("res://scripts/stances.gd")
const Arms = preload("res://scripts/arms.gd")
const SAMPLES := 8           ## Ways a throw can go, from badly to well executed.
const SQUARE := 0.8          ## Meters that carry a fighter into the next square.
## Kilograms behind a blow that is pushed rather than swung.
const BEHIND := {"thrust": 2.6, "plant": 2.6, "stab": 2.6, "jab": 2.4, "double": 4.0, "elbow": 3.5, "kick": 5.0}
const FIRST := {"kick": K.R_FOOT, "elbow": K.R_ELBOW, "jab": K.R_HAND, "double": K.R_HAND}

static var alone := false     ## Set when many fights already run side by side.
static var _known := {}
static var _busy := Mutex.new()


static func ordinary() -> Dictionary:
	return {"kilos": 78.0, "s": [1.0, 1.0, 1.0, 1.0, 1.0], "grip": K.GRIP, "wits": 0.16, "low": 0.06}


## Bodies this alike count as the same.
static func rounded(x: Dictionary) -> Dictionary:
	return {"kilos": snappedf(x.kilos, 6.0), "s": x.s.map(func(n): return snappedf(clampf(n, 0.05, 1.6), 0.1)), "grip": snappedf(x.grip, 0.2),
		"wits": snappedf(x.wits, 0.06), "low": snappedf(x.low, 0.06)}


static func recall(key: String, make: Callable):
	_busy.lock()
	var x = _known.get(key)
	_busy.unlock()
	if x != null:
		return x
	x = make.call()
	_busy.lock()
	if _known.size() > 30000:
		_known = {}
	_known[key] = x
	_busy.unlock()
	return x


static func _tool(g) -> Array:
	if g == null:
		return [0.09, 0.03]
	var reach: float = g.cm / 100.0 * (0.62 if g.kind == "spear" else 0.85)
	return [reach, g.turn / (reach * reach)]


## Runs independent experiments side by side when it can.
static func _together(one: Callable, count: int) -> void:
	if OS.get_thread_caller_id() == OS.get_main_thread_id() and not alone:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(one, count, -1, true))
	else:
		for i in count:
			one.call(i)


# ── Swings ──────────────────────────────────────────────────────

## A blow thrown by this body: the joules that arrive, and the seconds it takes.
static func swing(k: String, g, x: Dictionary, from := 1) -> Dictionary:
	# Only the arm that swings and the weight behind it matter much. body() folds the rest into that.
	var arm: float = x.s[3] if k == "kick" else x.s[1]
	x = ordinary().merged({"kilos": snappedf(x.kilos, 12.0), "s": [1.0, arm, arm, x.s[3] if k == "kick" else 1.0, 1.0]}, true)
	x.s = x.s.map(func(n): return snappedf(clampf(n, 0.2, 1.5), 0.1))
	var key := "swing %s %s %s %d" % [k, [g.cm, snappedf(g.turn, 0.004), g.kind] if g != null else "", x, from]
	return recall(key, func(): return _average(k, g, x, from))


## Joules and time against an ordinary body with the plain weapon of the same kind.
static func ratio(k: String, g, x: Dictionary, from := 1) -> Dictionary:
	var own := swing(k, g, x, from)
	var plain := swing(k, Arms.make(g.kind, {}) if g != null else null, ordinary(), from)
	return {"force": clampf(own.joules / maxf(1, plain.joules), 0.3, 1.8), "time": clampf(own.time / maxf(0.01, plain.time), 0.75, 1.5)}


## Where a blow that meets nothing leaves the body behind it.
static func miss(k: String, g, x: Dictionary, pace: float) -> Dictionary:
	x = rounded(x)
	pace = snappedf(pace, 0.4)
	var key := "miss %s %s %s %.1f" % [k, [g.cm, snappedf(g.turn, 0.004), g.kind] if g != null else "", x, pace]
	return recall(key, func(): return _swing(k, g, x, 1, true, null, pace))


## No two swings are quite alike. The middle of five, drawn back a little less or more.
static func _average(k: String, g, x: Dictionary, from: int) -> Dictionary:
	var made := [0.86, 0.94, 1.02, 1.1, 1.18]
	var one := func(i: int) -> void: made[i] = _swing(k, g, x, from, false, null, 0.0, made[i])
	_together(one, 5)
	made.sort_custom(func(a, b): return a.joules < b.joules)
	var out := {"joules": 0.0, "time": 0.0}
	for i in [1, 2, 3]:
		out.joules += made[i].joules / 3
		out.time += made[i].time / 3
	return out


static func _swing(k: String, g, x: Dictionary, from: int, on: bool, film, pace := 0.0, drawn := 1.0) -> Dictionary:
	var tool_ := _tool(g)
	var pushed: bool = BEHIND.has(k)
	var mark := Vector3(0.3 if k == "elbow" else 0.75 if k == "kick" else (0.72 if pushed else 0.5) + tool_[0] * 0.9, 0.8 if k == "kick" else 1.2, 0)
	var b := Stances.blow(k, mark, tool_[0], from)
	var w = K.new()
	w.add(x.kilos, tool_[1], x.s, Stances.pose({"blade": tool_[0], "low": x.low}), x.grip, x.wits)
	w.poise[0].on = k != "kick" or on
	if pace > 0:
		w.drift(0, Vector3(pace, 0, 0))
	w.want(0, b.wind)
	_roll(w, int(b.draw * drawn / K.DT), film)
	w.want(0, b.hit)
	var j: int = FIRST.get(k, K.TIP)
	var out := {"joules": 1.0, "time": b.draw + 0.3, "speed": 0.0}
	var past := false
	var top := 0.0
	for i in 80:
		if not past and (w.p[j].x > mark.x * 0.72 and w.p[j].z * from < 0.22 or i > 44):
			past = true
			w.want(0, b.go)
		_roll(w, 1, film)
		var at: Vector3 = w.p[j]
		# Anywhere a target could be.
		if at.x < (0.1 if k in ["kick", "elbow"] else mark.x * 0.5 if pushed else 0.25) or absf(at.z) > 1.0 or (pushed and past and i > 40):
			continue
		var v: Vector3 = w.speed(j)
		var fast: float = maxf(0, v.x) if pushed else v.length()
		if fast > top:
			top = fast
			var kilos: float = BEHIND[k] + tool_[1] if pushed else tool_[1]
			out = {"joules": 0.5 * kilos * fast * fast, "time": b.draw + i * K.DT, "speed": fast}
	if on:
		w.want(0, Stances.pose({"blade": tool_[0]}))
		_rest(w, 0, 200, film)
		out.merge({"moved": w.p[K.PELVIS].x, "steps": w.poise[0].steps, "down": w.down(0), "settle": w.time - out.time})
	return out


# ── Pushes ──────────────────────────────────────────────────────

## A push of so many kilogram meters a second at height at (a weight of the body), against
## someone already drifting. Returns meters moved along it, steps, a fall and seconds lost.
static func knock(x: Dictionary, push: float, at: int, drift := 0.0) -> Dictionary:
	x = rounded(x)
	push = snappedf(push, 6.0)
	drift = snappedf(drift, 0.4)
	return recall("knock %s %.0f %d %.1f" % [x, push, at, drift], func(): return _knock(x, push, at, drift, null))


static func _knock(x: Dictionary, push: float, at: int, drift: float, film) -> Dictionary:
	var w = K.new()
	w.add(x.kilos, 0.3, x.s, Stances.mirror(Stances.opposite(Stances.pose({"blade": 0.6, "low": x.low}), 0.0)), x.grip, x.wits)
	if drift != 0:
		w.drift(0, Vector3(drift, 0, 0))
	# A shove lasts about a tenth of a second.
	for i in 6:
		w.strike(at, Vector3(push / 6, 0, 0))
		_roll(w, 4, film)
	_rest(w, 0, 250, film)
	return {"moved": w.p[K.PELVIS].x, "steps": w.poise[0].steps, "down": w.down(0), "settle": w.time}


## Runs until body i has come to rest or fallen, or the steps run out.
static func _rest(w, i: int, steps: int, film) -> void:
	for n in steps / 10:
		_roll(w, 10, film)
		if w.down(i) or (w.poise[i].foot < 0 and w.poise[i].alarm < 0 and n > 3 and (w.speed(i * K.N + K.PELVIS) * Vector3(1, 0, 1)).length() < 0.08):
			return


# ── Weapon against weapon ───────────────────────────────────────

## How far, in meters, a parrying weapon is driven back by a blow this heavy.
static func give(x: Dictionary, g, impulse: float) -> float:
	x = rounded(x)
	impulse = snappedf(impulse, 1.0)
	return recall("give %s %s %.0f" % [x, [g.cm, snappedf(g.turn, 0.004)] if g != null else "", impulse], func(): return _give(x, g, impulse, null))


static func _give(x: Dictionary, g, impulse: float, film) -> float:
	var tool_ := _tool(g)
	var guard := Stances.pose({"blade": tool_[0], "hand": Vector3(0.38, 1.2, 0.18), "point": Vector3(0.25, 0.9, -0.3), "low": 0.1})
	var w = K.new()
	w.add(x.kilos, tool_[1], x.s, guard, x.grip, x.wits)
	_roll(w, 12, film)
	var before: Vector3 = w.p[K.TIP]
	# It lands out on the weapon, so a light one is thrown back before the hand can hold it.
	w.strike(K.R_HAND, Vector3(-impulse * 0.45, 0, 0))
	w.strike(K.TIP, Vector3(-impulse * 0.55, 0, 0))
	var most := 0.0
	for i in 12:
		_roll(w, 2, film)
		most = maxf(most, before.distance_to(w.p[K.TIP]))
	return most


# ── Throws ──────────────────────────────────────────────────────

## A throw by body x on body y. share is how many of the SAMPLES put them down, from
## badly to well executed. joules is what they land with. drift is how fast the
## other one is already moving toward the thrower.
static func throw(k: String, x: Dictionary, y: Dictionary, drift := 0.0, pace := 0.0) -> Dictionary:
	x = _broad(x)
	y = _broad(y)
	drift = snappedf(drift, 0.6)
	pace = snappedf(pace, 0.6)
	return recall("throw %s %s %s %.1f %.1f" % [k, x, y, drift, pace], func(): return _throws(k, x, y, drift, pace))


## Throws take the most work, so they tell bodies apart less finely.
static func _broad(x: Dictionary) -> Dictionary:
	var legs: float = (x.s[3] + x.s[4]) / 2
	var above: float = (x.s[0] + x.s[1] + x.s[2]) / 3
	return {"kilos": snappedf(x.kilos, 12.0), "s": [above, above, above, legs, legs].map(func(n): return snappedf(clampf(n, 0.2, 1.4), 0.2)),
		"grip": 0.3 if x.grip < 0.5 else 0.85, "wits": snappedf(clampf(x.wits, 0.12, 0.36), 0.12), "low": 0.06}


static func _throws(k: String, x: Dictionary, y: Dictionary, drift: float, pace: float) -> Dictionary:
	var tried := []
	tried.resize(SAMPLES)
	var one := func(i: int) -> void: tried[i] = _throw(k, x, y, drift, pace, 0.45 + 1.1 * i / (SAMPLES - 1), null)
	_together(one, SAMPLES)
	var done := tried.filter(func(r): return r.down)
	return {"share": float(done.size()) / SAMPLES, "joules": done.map(func(r): return r.joules).max() if done else 0.0}


static func _throw(k: String, x: Dictionary, y: Dictionary, drift: float, pace: float, well: float, film) -> Dictionary:
	var w = K.new()
	var gap := 0.7 if k in ["single", "tackle"] else 0.5
	w.add(x.kilos, 0.03, x.s, Stances.pose({"low": 0.14}), x.grip, 0.12)
	w.add(y.kilos, 0.3, y.s, Stances.opposite(Stances.pose({"blade": 0.4, "low": y.low}), gap), y.grip, y.wits)
	w.drift(0, Vector3(pace, 0, 0))
	w.drift(1, Vector3(-drift, 0, 0))
	var arms: float = (x.s[1] + x.s[2]) / 2 * well
	var body: float = (x.s[0] + x.s[3] + x.s[4]) / 3 * well
	var b: int = K.N
	match k:
		"single":
			_haul(w, K.CHEST, b + K.L_FOOT, Vector3(0.25, -0.65, 0), 430 * arms)
			_haul(w, K.CHEST, b + K.CHEST, Vector3(1.0, -0.1, 0), 330 * body)
			w.want(0, Stances.pose({"low": 0.25, "lean": 0.2, "at": 0.3, "front": Vector3(0.6, 0.04, -0.13)}))
		"tackle":
			w.drift(0, Vector3(2.4 * well, 0, 0))
			_haul(w, K.CHEST, b + K.PELVIS, Vector3(0.7, 0.05, 0), 950 * body)
			_haul(w, K.PELVIS, b + K.L_KNEE, Vector3(0.1, -0.1, -0.1), 330 * arms)
			_haul(w, K.PELVIS, b + K.R_KNEE, Vector3(0.1, -0.1, 0.1), 330 * arms)
			w.want(0, Stances.pose({"low": 0.3, "lean": 0.25, "at": 0.3, "front": Vector3(0.7, 0.04, -0.13)}))
		"trip":
			_haul(w, K.PELVIS, b + K.L_FOOT, Vector3(0.2, -0.7, -0.6), 380 * body)
			_haul(w, K.CHEST, b + K.CHEST, Vector3(0.7, -0.15, 0.7), 260 * arms)
		"hip", "shoulder":
			var high := k == "shoulder"
			_haul(w, K.PELVIS, b + K.PELVIS, Vector3(0.05, 0.42 if high else 0.28, 0), (1500 if high else 1250) * body)
			_haul(w, K.CHEST, b + K.CHEST, Vector3(0.1, -0.35, -0.7 if not high else -0.5), (760 if high else 480) * arms)
			w.want(0, Stances.pose({"low": 0.12, "lean": 0.15, "twist": 0.6}))
		"sacrifice":
			w.poise[0].on = false
			_haul(w, K.R_FOOT, b + K.PELVIS, Vector3(-0.2, 0.75, 0), 900 * body)
			_haul(w, K.CHEST, b + K.CHEST, Vector3(-0.35, 0.25, 0.1), 520 * arms)
			w.want(0, Stances.pose({"low": 0.6, "lean": -0.2}))
	var joules := 0.0
	for i in 22:
		_roll(w, 10, film)
		var v := Vector3.ZERO
		for j in [K.HEAD, K.CHEST, K.PELVIS]:
			v += w.speed(b + j) / 3
		joules = maxf(joules, 0.5 * y.kilos * v.length_squared())
		if w.p[b + K.PELVIS].y < 0.3 or (w.down(1) and film == null and i > 14):
			break
	return {"down": w.down(1), "joules": joules, "with": w.down(0)}


## A steady pull between two bodies. Whatever one feels, the other feels too.
static func _haul(w, a: int, b: int, way: Vector3, newtons: float) -> void:
	w._join(a, b, newtons * K.DT * K.DT, 5)
	w.aim[-1] = way


static func _roll(w, steps: int, film) -> void:
	if film == null:
		w.run(steps)
		return
	for i in steps:
		w.run(1)
		film.n = film.get("n", 0) + 1
		if film.n % 6 == 0:
			film.frames.append(w.p.duplicate())


# ── Watching it ─────────────────────────────────────────────────

## The last exchange as pictures: each is where all the weights of both bodies are.
## x holds how (swing, shove or throw), k, tool, a and b (bodies), push, where and hit.
static func play(x: Dictionary) -> Array:
	var film := {"frames": []}
	if x.how == "throw":
		var made := []
		for i in SAMPLES:
			film = {"frames": []}
			made = [_throw(x.k, x.a, x.b, 0.0, 0.0, 0.45 + 1.1 * ((SAMPLES - 1 - i) if x.hit else i) / (SAMPLES - 1), film)]
			if made[0].down == x.hit:
				break
		return film.frames
	var tool_ := _tool(x.tool)
	var w = K.new()
	var pushing: bool = x.how == "shove"
	var mark := Vector3(0.62 if pushing else 0.3 if x.k == "elbow" else 0.75 if x.k == "kick" or x.tool == null else 0.5 + tool_[0] * 0.9, 1.2, 0)
	var low: bool = x.where in [K.R_KNEE, K.L_KNEE]
	if not pushing:
		mark.y = 1.5 if x.where == K.HEAD else 0.6 if low else 1.2
	var b := Stances.blow("jab" if pushing else x.k, mark, tool_[0])
	if pushing:
		for pose in [b.wind, b.hit, b.go]:
			pose[K.L_HAND] = pose[K.R_HAND] * Vector3(1, 1, -1)
			pose[K.L_ELBOW] = pose[K.R_ELBOW] * Vector3(1, 1, -1)
	w.add(x.a.kilos, tool_[1], x.a.s, Stances.pose({"blade": tool_[0]}), x.a.grip, x.a.wits)
	w.add(x.b.kilos, 0.3, x.b.s, Stances.opposite(Stances.pose({"blade": 0.6 if x.other else 0.09}), mark.x + 0.12), x.b.grip, x.b.wits)
	w.poise[0].on = x.k != "kick"
	w.want(0, b.wind)
	_roll(w, int(b.draw / K.DT), film)
	w.want(0, b.hit)
	var first: int = K.R_HAND if pushing else FIRST.get(x.k, K.TIP)
	for i in 60:
		_roll(w, 1, film)
		if w.p[first].x > mark.x - 0.15 and i > 5:
			break
	w.want(0, b.go)
	if x.hit:
		if not pushing:
			w.strike(first, -w.speed(first) * 0.8 / w.inv[first] * (K.DT * K.DT if w.inv[first] < 0.0001 else 1.0))
		for i in 6:
			w.strike(K.N + x.where, Vector3(x.push / 6, 0, 0))
			_roll(w, 4, film)
	_roll(w, 60, film)
	w.poise[0].on = true
	w.want(0, Stances.pose({"blade": tool_[0], "at": 0.1}))
	_roll(w, 180, film)
	return film.frames
