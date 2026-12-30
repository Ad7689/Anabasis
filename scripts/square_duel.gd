extends "res://scripts/duel.gd"
## The same fight on real squares. Fighters stand on tiles, a step takes one tile,
## and reach, facing, walls and posts decide what can land. Wounds, effort, odds
## and holds come from duel.gd unchanged, which stays the original fight.
##
## d still holds the range band the older rules read: 0 locked together, 1 next to
## each other, 2 two squares apart, 3 farther. _sync() works it out from the tiles.

const Tactics = preload("res://scripts/tactics.gd")
const Arms = preload("res://scripts/arms.gd")
const Fencing = preload("res://scripts/fencing.gd")
const LEVELS := [0, 25, 50, 75, 100]    ## Every skill of a practice fighter, by the level chosen.
const VIOLENCE := 3.0       ## Every wound is this many times worse than under the original rules,
const TEETH := 1.3          ## except bites, which can take a finger but not ruin an arm at once,
const PAIN := 0.5           ## The share of the extra pain that counts.
const REEL := 0.35          ## Ticks lost for each tick the original rules leave a fighter off balance.
const STOPPING := 4.0       ## The wound a stop hit needs to call off the blow.
const EFFORT := 0.5         ## and everything a fighter does tires them this much as fast.
const FLOOR := Rect2(-2, 0, 11, 7)
const AROUND := [Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1)]
const NAMES := {Vector2(1, 0): "right", Vector2(1, 1): "down and right", Vector2(0, 1): "down", Vector2(-1, 1): "down and left",
	Vector2(-1, 0): "left", Vector2(-1, -1): "up and left", Vector2(0, -1): "up", Vector2(1, -1): "up and right"}
const STOOL := Vector2(3, 0)
## Moves that need her next to you but not yet in your grip.
const CLINCH := ["grab", "single", "trip", "duck", "bite", "elbow"]
const REACH_IN := 7          ## Extra wind-up for those, to get past her hands.
const SIDE_BONUS := 10       ## Added chance for a blow from the side or behind.
const FOLLOW := 35           ## Chance lost by a blow whose target has just moved. Full skill saves 10 of it.
const SMALL := {"head": 6, "R hand": 14, "L hand": 14}    ## Extra chance lost against small parts. Skill halves it.
const EXACT := 1.6           ## An exact spot costs this many times what the original rules ask. Skill lowers it too.
const PRY := 30              ## The same for prying a weapon out of a held hand.
const LET_GO := 25           ## Chance in 100 that a bitten hand drops its weapon, before grip.
const FAR := 1 << 40         ## flank holds this while a fighter really stands at the other's side.

var facing := {}             ## The way "you" and "foe" last turned. A committed fighter cannot turn.
var wits := {}               ## What the opponent's planner remembers.
var whim := 0.3              ## How often the opponent drops the plan for a move off the cuff.
var _fresh := false
var _swung := ""            ## The arm behind the action being resolved.
var _scrape := ""           ## What a parry did to the weapons.
var _quiet := false
var _fooled := ""
var _form_now := ""
var _biting := false
var _late := 0              ## Chance lost by the action being resolved, because its target moved.
var _poise := {}            ## When each fighter last regains balance, before the action being resolved.


func _init() -> void:
	squares = true
	posts = [Vector2(0, 2), Vector2(6, 4)]


func start(new_mode := "", bout = null) -> void:
	_fresh = true
	facing = {"you": Vector2.RIGHT, "foe": Vector2.LEFT}
	wits = Tactics.new_mind()
	super.start(new_mode, bout)


func snapshot() -> Dictionary:
	var s := super.snapshot()
	s.merge({"facing": facing.duplicate(), "wits": wits.duplicate(true)})
	return s


func restore(s: Dictionary) -> void:
	super.restore(s)
	facing = s.facing.duplicate()
	wits = s.wits.duplicate(true)


func advance() -> void:
	if _fresh:
		_fresh = false
		feet = {"you": Vector2(1, 3), "foe": Vector2(5, 3), "way": Vector2.RIGHT}
	_sync()
	super.advance()


# ── Where everyone stands ───────────────────────────────────────

func _key(a) -> String:
	return "you" if is_same(a, you) else "foe"


func spot(a) -> Vector2:
	return feet[_key(a)]


func apart() -> int:
	var gap: Vector2 = (feet.foe - feet.you).abs()
	return int(maxf(gap.x, gap.y))


func locked() -> bool:
	return top_fighter != null or you.hold != null or foe.hold != null


func touching() -> bool:
	return locked() or apart() <= 1


func reaches(a, m: Dictionary) -> bool:
	return apart() <= _carry(a, m)


func solid(p: Vector2) -> bool:
	return not FLOOR.has_point(p) or p in posts or (stool and p == STOOL) or (not arena and p in [Vector2(0, 6), Vector2(1, 6), Vector2(6, 6)])


func vacant(p: Vector2) -> bool:
	return not solid(p) and p != feet.you and p != feet.foe


## True when a stands beside or behind b, out of the way b is turned.
func beside(a, from = null) -> bool:
	var b = other(a)
	var at: Vector2 = spot(a) if from == null else from
	return facing[_key(b)].normalized().dot((at - spot(b)).normalized()) < 0.2


func _sync() -> void:
	d = 0 if locked() else mini(apart(), 3)
	feet.way = (feet.foe - feet.you).sign()
	if locked():
		return
	for a in [you, foe]:
		a.post = false
		if beside(a) and apart() == 1:
			a.flank = FAR
		elif a.flank >= FAR:
			a.flank = 0


func _toward(a) -> Vector2:
	return (spot(other(a)) - spot(a)).sign()


## The best free square next to a that brings a closer. Zero when there is none.
func _path(a) -> Vector2:
	var goal: Vector2 = spot(other(a))
	var open := AROUND.filter(func(v): return vacant(spot(a) + v) and _gap(spot(a) + v, goal) <= _gap(spot(a), goal))
	return D.sorted_by(open, func(v): return -(spot(a) + v).distance_to(goal), true)[0] if open else Vector2.ZERO


static func _gap(p: Vector2, q: Vector2) -> int:
	return int(maxf(absf(p.x - q.x), absf(p.y - q.y)))


## How far a blow of this kind carries, in squares.
func _carry(a, m: Dictionary) -> int:
	return 2 if a.weap.get(m.p, "") == "spear" and m.get("plain", m.k) in ["thrust", "plant"] else 2 if m.get("lunge", false) or m.k == "stool" else 1


func reaching(a) -> int:
	return 2 if spear_hand(a) != "" else 1


## True when a blow already on its way would miss someone standing at p.
func _clear_of(z, p: Vector2) -> bool:
	var b = foe if is_same(foe.act, z) else you
	return _gap(p, spot(b)) > _carry(b, z) or facing[_key(b)].normalized().dot((p - spot(b)).normalized()) < 0.2


# ── Moves ───────────────────────────────────────────────────────

func moves(a, b, resolving := false) -> Array:
	_sync()
	if d == 0:
		return _trained(a, super.moves(a, b, resolving), resolving)
	var gap := apart()
	# The older rules read "post" for whatever stands behind her.
	b.post = gap == 1 and solid(spot(b) + _toward(a))
	var list := super.moves(a, b, resolving)
	b.post = false
	if gap == 1:
		d = 0
		for m in super.moves(a, b, resolving):
			if m.k in CLINCH:
				m.w += REACH_IN
				m.score -= REACH_IN * 0.095
				list.append(m)
		d = 1
	var turned: bool = resolving and beside(b)
	var flanked: bool = not resolving and b.flank >= FAR
	list = _trained(a, list, resolving).filter(func(m): return _possible(a, m, gap, turned, flanked))
	list += _forms(a, b, list, gap, turned, resolving)
	if resolving:
		if _late > 0:
			for m in list:
				_hurry(m, _late)
	elif b.act != null and b.act.has("to") and not b.act.to.is_equal_approx(Vector2.ZERO):
		# A step already on its way will have moved them by the time a slower move lands.
		for m in list:
			if t + m.w > b.act.at and _aimed(m) and _strays(a, m, spot(b) + b.act.to):
				m.late = follow_cost(a, m)
				_hurry(m, m.late)
	return list


## Moves that need the other fighter to be where they were.
func _aimed(m: Dictionary) -> bool:
	return (m.group == "Strike" and m.k != "plant") or m.k in CLINCH or m.k in ["shove", "tackle"]


## True when a blow meant for b would no longer reach someone standing at p.
func _strays(a, m: Dictionary, p: Vector2) -> bool:
	var reach: int = 3 if m.get("form", "") == "run" else _carry(a, m)
	return _gap(p, spot(a)) > reach or facing[_key(a)].normalized().dot((p - spot(a)).normalized()) < 0.2


func follow_cost(a, m: Dictionary) -> int:
	return FOLLOW - D.jround(skill(a, "grapple" if m.k in D.GRAPPLE_KINDS else a.weap.get(m.p, "")) / 10.0)


func _hurry(m: Dictionary, cost: int) -> void:
	if not _aimed(m):
		return
	var old: int = m.chance
	m.chance = maxi(5, old - cost)
	m.power = D.jround(m.power * 0.85)
	m.score *= float(m.chance) / maxi(1, old)


## Goes after a target who has moved since the action began: one square, or a
## turn. Returns the words for it, or "" when nothing moved or it is too far.
func _follow(a, b, m: Dictionary) -> String:
	if locked() or a.down or grounded(a) or not _aimed(m) or not _strays(a, m, spot(b)):
		return ""
	# A sidestep that was timed right has already beaten the blow.
	if b.counter != null and b.counter.number == m.n:
		return ""
	var reach: int = 3 if m.get("form", "") == "run" else _carry(a, m)
	var fled := apart() > reach
	if fled:
		if apart() > reach + 1 or _path(a) == Vector2.ZERO:
			return ""
		feet[_key(a)] += _path(a)
	facing[_key(a)] = _toward(a)
	_late = follow_cost(a, m)
	_sync()
	var mine := is_same(a, you)
	if fled:
		return foe_name() + " gives ground and you follow. " if mine else "You give ground and " + foe_name() + " follows. "
	return foe_name() + " slips to your side and you turn after them. " if mine else "You slip to " + foe_name() + "’s side and they turn after you. "


## Leaves out the holds and throws this fighter has not learned.
func _trained(a, list: Array, resolving: bool) -> Array:
	if resolving or a.build == null:
		return list
	var level := skill(a, "grapple")
	return list.filter(func(m): return level >= Fencing.HOLDS.get(m.k, 0) and (m.k != "bite" or not bare(other(a), m.q).is_empty()))


## Classes and backgrounds belong to the original rules. Here only skill counts.
func training(_a, _k: String) -> bool:
	return false


func experience(_a, _k: String, _p: String, _group: String) -> int:
	return 0


func skill(a, weapon: String) -> int:
	return a.build.get("skill", {}).get(weapon, 0) if a.build != null else 0


## Every trained way of delivering the attacks in the list that makes sense now.
func _forms(a, b, list: Array, gap: int, turned: bool, resolving: bool) -> Array:
	var out := []
	if turned or top_fighter != null or a.down:
		return out
	var z = b.act
	var coming: bool = z != null and z.group == "Strike" and z.k != "plant" and z.at > t
	var armed: bool = ARMS.any(func(p): return b.weap[p] != "" and ok(b, p))
	var parried := _parried(a, b)
	var fits := {"stop": coming, "beat": armed and gap == 1, "disengage": b.guard > t, "draw": gap == 1, "run": false, "feint": b.open <= t and not locked(),
		"renew": a.get("balked", 0) > t, "false": gap == 1, "glide": parried and gap <= 2, "hilt": gap == 1}
	for m in list:
		if m.group != "Strike" or m.p not in ARMS or m.has("form"):
			continue
		var w: String = a.weap[m.p]
		for id in Fencing.FORMS:
			if id != "run" and (fits[id] or resolving):
				_form(a, b, m, id, w, out, resolving)
	if (gap == 2 or gap == 3) and _path(a) != Vector2.ZERO or (resolving and gap == 1):
		var near := list
		if gap > 1:
			d = 1
			near = super.moves(a, b, resolving)
			d = mini(gap, 3)
		for m in near:
			if m.group == "Strike" and m.p in ARMS and not (gap == 2 and a.weap[m.p] == "sabre" and not resolving):
				_form(a, b, m, "run", a.weap[m.p], out, resolving)
	return out


func _form(a, b, m: Dictionary, id: String, w: String, out: Array, resolving: bool) -> void:
	var form: Dictionary = Fencing.FORMS[id]
	var need: Array = form.with.get(w, [])
	if need.is_empty() or m.k not in need[1] or skill(a, w) < need[0]:
		return
	if id == "false" and not (m.q.contains("arm") or m.q.contains("hand")):
		return
	if m.get("lunge", false) and id in ["draw", "false", "hilt", "beat"]:
		return
	var x := m.duplicate()
	x.form = id
	if id == "feint":
		return _feint(a, b, m, x, out)
	x.id = m.id + "|" + id
	# A long point gets there first.
	x.w = maxi(1, D.jround(m.w * form.w * (0.65 if id == "stop" and w == "spear" else 1.0)))
	x.r = maxi(1, D.jround(m.r * form.r))
	if not resolving and id == "stop" and t + x.w >= b.act.at:
		return
	x.power = D.jround(m.power * form.power)
	x.chance = clampi(m.chance + form.odds + (20 if b.guard > t and id in ["beat", "feint"] else 0), 4, 95)
	if id == "hilt":
		x.k = "smash"
		x.through = through(a, b, x)
	var worth: float = m.score + (m.w + m.r) * 0.095
	x.score = worth * float(x.chance) / m.chance * (0.35 + 0.65 * x.power / maxi(1, m.power)) * (x.get("through", 1.0) + 0.5) / (m.get("through", 1.0) + 0.5) - (x.w + x.r) * 0.095
	x.score += {"stop": 14, "glide": 16, "renew": 10, "disengage": 6, "draw": 3, "beat": 4 if _ready_for(a, b) else 0, "feint": 5 if _ready_for(a, b) else -4}.get(id, 0)
	out.append(x)


## A threat, not a blow. Fooling them costs them ticks, which a slow attack can use.
func _feint(a, b, m: Dictionary, x: Dictionary, out: Array) -> void:
	var form: Dictionary = Fencing.FORMS.feint
	x.plain = m.k
	x.k = "feint"
	x.id = m.id + "|feint"
	x.w = maxi(4, D.jround(m.w * form.w))
	x.r = maxi(3, D.jround(m.r * form.r))
	x.spend = D.jround(m.spend * 0.5)
	x.use = D.jround(m.use * 0.5)
	x.power = 100
	x.through = 1.0
	x.cramped = false
	# Skill sells it, and the same trick works less well each time.
	x.chance = clampi(D.jround(62 + (skill(a, a.weap[m.p]) - _hand_skill(b)) * 0.3 + stat(a, D.COORDINATION) * 0.2 - stat(b, D.REFLEXES) * 0.2) \
		+ (15 if b.guard > t or b.counter != null else 0) - 15 * b.get("wise", 0), 5, 95)
	x.costs = D.jround(form.costs + 10 * skill(a, a.weap[m.p]) / 100.0)
	x.score = x.chance * 0.7
	out.append(x)


func _possible(a, m: Dictionary, gap: int, turned: bool, flanked: bool) -> bool:
	if m.k == "take":
		return range(floor_items.size()).any(func(i): return floor_items[i] == m.q and _gap(dropped[i], spot(a)) <= 1)
	if m.k in ["bind", "tackle"]:
		return gap == 1 and not turned
	if m.k in ["parry", "shield"] and flanked:
		return false
	if m.group == "Strike" and m.k != "plant":
		if turned:
			return false
		if gap == 2 and m.k == "cut" and a.weap.get(m.p, "") == "sabre":
			# A lunge carries you into the next square.
			m.lunge = true
			m.w += 6
			m.chance = maxi(4, m.chance - 8)
			m.score -= 8
			return _path(a) != Vector2.ZERO
		return gap <= _carry(a, m)
	return not (turned and (m.k in CLINCH or m.k == "shove"))


func chance_for(a, b, k: String, base: int, cost: float, q: String) -> int:
	# Lost balance costs time here, not accuracy.
	var was := [a.open, b.open]
	a.open = 0
	b.open = 0
	var n := super.chance_for(a, b, k, base, cost, q)
	a.open = was[0]
	b.open = was[1]
	if base < 100 and SMALL.has(q) and (D.BASE_FORCE.has(k) or k in ["strip", "hook"]):
		n = maxi(4, n - D.jround((PRY if k == "strip" else SMALL[q]) * _slack(a, k)))
	return mini(95, n + SIDE_BONUS) if base < 100 and a.flank >= FAR and D.BASE_FORCE.has(k) else n


## How much of the penalty for a small target is left: all of it untrained, half for a master.
func _slack(a, k: String) -> float:
	return 1 - (skill(a, "grapple") if k in ["bite", "strip"] else _hand_skill(a)) / 200.0


func targeted(m: Dictionary, site: String) -> Dictionary:
	m = m.duplicate()
	m.precise = false
	var x := super.targeted(m, site)
	var by = you if m.get("by", "you") == "you" else foe
	var full: int = m.chance - x.chance
	x.chance = maxi(4, m.chance - D.jround(full * EXACT * _slack(by, m.k)))
	x.deduction = m.deduction
	return x


## Where teeth can reach bare flesh. Plate leaves only the face, mail the lower arm and up.
func bare(b, q: String) -> Array:
	var level: int = b.build.get("armor", 0) if b.build != null else 0
	if level == 2 and q != "head" and b.plates.get(q.replace("hand", "arm"), 1.0) > 0:
		return []
	return D.ZONES[q].filter(func(site): return metal_over(b, q, site) == 0)


func available(a, m: Dictionary, site: String) -> bool:
	return super.available(a, m, site) and (m.k != "bite" or site in bare(a, m.q))


func _impact_site(a, q: String, m: Dictionary) -> String:
	if m.k == "bite" and m.site == "" and m.landed == "" and a.build != null and a.build.get("armor", 0):
		var open := bare(a, q).filter(func(site): return super.available(a, m, site))
		if open:
			return open[int(rand() * open.size())]
	return super._impact_site(a, q, m)


func let_go(b) -> int:
	return clampi(D.jround(LET_GO - stat(b, D.GRIP) * 0.6), 5, 75)


func _travel_moves(c: Dictionary, foot: String) -> void:
	var a = c.a
	var b = c.b
	if d == 0 or a.down or grounded(a):
		return
	var gap := apart()
	if b.down and gap == 1:
		_add(c, "close", "close", foot, "", 23, 10, 9, 100, 55, "Footwork")
	var z = b.act
	var here := spot(a)
	var there := spot(b)
	var danger: bool = z != null and z.group == "Strike" and z.at > t and not _clear_of(z, here)
	var reach := reaching(a)
	for v in AROUND:
		var to: Vector2 = here + v
		if not vacant(to):
			continue
		var now := _gap(to, there)
		var k := "close" if now < gap else "back" if now > gap else "around"
		var value := 14.0
		if k == "close":
			value = 64.0 if gap > reach else 20.0
		elif k == "back":
			value = 62.0 if reach > reaching(b) and gap < reach else 20.0
			value -= 4 * AROUND.filter(func(x): return solid(to + x)).size()
		elif gap == 1 and beside(a, to) and not beside(a) and b.next > t + 24:
			value = 52.0
		value -= 2 * to.distance_to(there) * (-1 if k == "back" else 1)
		var before: int = c.list.size()
		_add(c, k, NAMES[v], foot, "", 14, 5, 5, 100, value, "Footwork")
		if c.list.size() > before:
			var m: Dictionary = c.list[-1]
			m.to = v
			m.w = maxi(1, D.jround(m.w * (1 + burden(a) / 110) * 1.0))
			m.dodge = danger and t + m.w < z.at and _clear_of(z, to)
			if m.dodge:
				m.score += 12
	if gap in [2, 3] and _path(a) != Vector2.ZERO:
		_add(c, "rush", "rush", foot, "", 18 if gap == 2 else 30, 10, 15, 100, 50, "Footwork")
	if ready_point(a) and gap <= 3:
		_add(c, "plant", "Plant", spear_hand(a), "ribs", 10, 27, 15, 86, 96 if advancing(b.act) and gap == 3 else 20)
	if ready_point(b) and gap == 2:
		for p in ARMS:
			if ok(a, p):
				_add(c, "beat", "Beat", p, "", 15, 8, 10, 82 if a.weap[p] != "" else 62, 83, "Footwork")
				break


## Turning to face her is part of starting anything.
func commit(a, m: Dictionary) -> void:
	super.commit(a, m)
	# A feint fools anyone less practiced.
	if m.get("form", "") == "feint" and not is_same(a, you) and _hand_skill(you) < skill(a, a.weap[m.p]):
		var plain := m.duplicate()
		plain.erase("form")
		plain.k = m.plain
		a.act.shown = phrase(a, plain)
	if not locked():
		facing[_key(a)] = _toward(a)


## The opponent follows plans too, with now and then a move off the cuff.
func automate(a, b) -> Dictionary:
	if rand() < whim:
		return super.automate(a, b)
	var order := Tactics.new_order()
	order.style = a.build.get("manner", "Balanced") if a.build != null else "Balanced"
	if is_same(a, you):
		return Tactics.think(self, order, Tactics.new_mind()).move
	var plan := Tactics.think(self, order, wits, a)
	wits = plan.mind
	return plan.move


# ── What happens ────────────────────────────────────────────────

func resolve(a, b) -> void:
	var m: Dictionary = a.act
	_swung = m.p
	_form_now = m.get("form", "")
	_fooled = ""
	_quiet = false
	_poise = {"you": you.open, "foe": foe.open}
	var lines := entries_log.size()
	_late = 0
	var chase := _follow(a, b, m)
	if m.k == "thrust" and not locked() and apart() == 1 and not beside(b) and not a.down and ok(a, m.p):
		# Too close for the point. The shaft still works.
		var shaft := moves(a, b, true).filter(func(x): return x.k == "jab" and x.p == m.p and x.q == m.q and not x.has("form"))
		if shaft:
			m.erase("form")
			_form_now = ""
			m.k = "jab"
			m.site = ""
			m.id = shaft[0].id
			m.power = shaft[0].power
			m.verb = phrase(a, m)
			chase = ("You are" if is_same(b, you) else foe_name() + " is") + " already inside the point. "
	super.resolve(a, b)
	_late = 0
	if chase != "" and entries_log.size() > lines:
		entries_log[lines].text = chase + entries_log[lines].text.strip_edges()
	for x in [a, b]:
		var lost := _reel(x)
		if lost > 0 and out(x) == "" and entries_log.size() > lines and expert:
			entries_log[-1].text = (entries_log[-1].text + " " + ("You lose " if is_same(x, you) else foe_name() + " loses ") + D.ticks(lost) + ".").strip_edges()
	if m.get("lunge", false) and not locked() and apart() == 2:
		feet[_key(a)] += _path(a)
	if m.get("form", "") == "run":
		for i in 2:
			if not locked() and apart() > 1:
				feet[_key(a)] += _path(a)
	if m.get("form", "") == "draw" and not locked() and apart() == 1:
		var out: Vector2 = -_toward(a)
		if vacant(spot(a) + out):
			feet[_key(a)] += out
	_sync()
	_quiet = false


## Turns balance lost in this action into ticks: whatever the fighter was doing or
## about to do comes that much later. Returns the ticks. A fighter already reeling
## only loses what goes past the time they would have recovered.
func _reel(x) -> int:
	var before: int = _poise[_key(x)]
	if x.open == before or x.open <= t:
		return 0
	var ticks: float = (x.open - t) * REEL
	# Someone who has only just found their feet is ready for it.
	if before > 0 and before > t - 15:
		ticks *= 0.5
	x.open = maxi(before, t + D.jround(ticks))
	var lost: int = x.open - maxi(before, t)
	if x.act != null:
		for key in ["at", "mid", "ready", "expires"]:
			if x.act.get(key):
				x.act[key] += lost
	x.next = maxi(x.next, t) + lost
	return lost


func opening(b) -> int:
	return 0 if b.open <= t else b.act.at if b.act != null else maxi(b.next, b.open)


func _parried(a, _b) -> bool:
	return a.counter != null and a.counter.kind == "parry" and a.get("riposte", 0) > t


## Being stopped or thrown down already costs its own time. The reel is part of it.
func _interrupt(b, force: float, m: Dictionary) -> String:
	var advancing_ = b.act
	var text := super._interrupt(b, force, m)
	if advancing_ != null and b.act == null:
		_poise[_key(b)] = 0
		b.next -= D.jround((b.open - t) * REEL)
	return text


func _ground(a, b, k: String) -> void:
	super._ground(a, b, k)
	_poise[_key(b)] = 0
	b.next -= D.jround((b.open - t) * REEL)


# ── Weapons, armor and weight ───────────────────────────────────

func equip(a, i: int, build: Dictionary) -> void:
	super.equip(a, i, build)
	if not arena and not a.build.has("skill"):
		a.build = a.build.duplicate()
		a.build.skill = {}
		for x in Fencing.SKILLS:
			a.build.skill[x] = LEVELS[build.get("level", 2)]
	a.gear = {"R arm": Arms.make(a.weap["R arm"], build.get("make", build))}


func held(a, p: String):
	return a.gear.get(p) if a.weap.get(p, "") != "" else null


## Kilograms of armor, shield and weapons.
func burden(a) -> float:
	var sum: float = Arms.LOADS[a.build.get("armor", 0)] if a.build != null else 0.0
	sum += Arms.SHIELD if shielded(a) else 0.0
	for p in ARMS:
		var g = held(a, p)
		if g != null:
			sum += g.grams / 1000.0
	return sum


func mass(a) -> float:
	return super.mass(a) + burden(a)


## Long weapons need a clear square on both sides to swing.
func cramped(a, p: String, k: String) -> bool:
	var g = held(a, p)
	if g == null or g.cm < 80 or k not in Arms.SWINGS or locked():
		return false
	var way := _toward(a)
	return solid(spot(a) + Vector2(-way.y, way.x)) or solid(spot(a) + Vector2(way.y, -way.x))


func gear_effect(a, p: String, k: String, e: Dictionary) -> float:
	var g = held(a, p)
	if g == null or not (k in Arms.SWINGS or k in Arms.POINTS or k == "hook"):
		return 1.0
	var h: Dictionary = Arms.handling(g, k, stat(a, D.STRENGTH))
	e.spend = D.jround(e.spend * h.effort)
	e.use = D.jround(e.use * h.effort)
	e.power = D.jround(e.power * h.force * (0.9 if g.whole < 0.35 else 1.0))
	if cramped(a, p, k):
		e.power = D.jround(e.power * 0.7)
	return h.time


const REACHING := ["grab", "single", "tackle", "catch"]


## How well a fighter grapples, from 0 to 1. Skill is what beats a weapon.
func grappling(a) -> float:
	if a.build == null:
		return 0.0
	return clampf(skill(a, "grapple") / 100.0 + (stat(a, D.GRIP) + stat(a, D.STRENGTH)) / 200.0, 0, 1)


## What getting hold of b costs a in chance. The arm a already holds is no threat.
func danger(a, b) -> int:
	var armed: bool = ARMS.any(func(p): return b.weap.get(p, "") != "" and ok(b, p) and (a.hold == null or a.hold.q != p))
	var full: int = Arms.BARE if not armed else Arms.READY if _ready_for(a, b) else Arms.ARMED
	return D.jround(full * (1 - grappling(a)))


## True while b faces a on their feet, weapon in hand, and is not still recovering.
func _ready_for(a, b) -> bool:
	return not locked() and a.flank < FAR and b.open <= t and ARMS.any(func(p): return b.weap.get(p, "") != "" and ok(b, p)) \
		and (b.act != null or b.next <= t + 12)


## The metal over one spot: 0 none, 1 mail, 2 plate.
func metal_over(a, zone: String, site: String) -> int:
	var level: int = a.build.get("armor", 0) if a.build != null else 0
	if level == 0 or a.plates.get(zone, 1.0) <= 0:
		return 0
	if zone == "ribs" or (zone in ARMS and D.has_any(site, ["upper arm", "shoulder"])):
		return level
	# Plate leaves the face, hands, feet and the insides of the joints open.
	return 2 if level == 2 and ((zone == "head" and site in ["skull", "right ear", "left ear", "neck"]) \
		or D.has_any(site, ["thigh", "forearm", "shin", "calf"])) else 0


## The share of a blow's force that armor should let through, from 0 to 1.
func through(a, b, m: Dictionary) -> float:
	if b.build == null or b.build.get("armor", 0) == 0:
		return 1.0
	var sites: Array = [m.site] if m.site != "" else D.ZONES[m.q]
	var force: float = D.BASE_FORCE.get(m.k, 1.0) * m.power / 100
	var g = held(a, m.p)
	var hard: float = Arms.material(g).hard if g != null else 1.0
	var sum := 0.0
	for site in sites:
		var level := metal_over(b, m.q, site)
		var x: Dictionary = Arms.metal_layer(level, b.plates.get(m.q, 1.0), m.k, force, hard) if level else {"cut": force, "blunt": 0.0}
		if m.get("weapon", "") == "" or m.k == "jab":
			x.blunt *= Arms.BODIES[level]
			x.cut *= Arms.BODIES[level] if level else 1.0
		sum += minf(1, maxf(x.cut, x.blunt) / force)
	return sum / sites.size()


## Takes a blow through metal, padding and into flesh. A blade that metal stops
## turns into a blunt knock, so m.k can change.
func contact(a, m: Dictionary, n: float) -> Dictionary:
	var by = other(a)
	var k: String = m.k
	var g = held(by, m.p) if m.get("weapon", "") != "" and k != "jab" else null
	var blade: bool = k in Arms.EDGES or k in Arms.POINTS
	var w: Dictionary = D.PROFILES["" if k == "jab" else m.weapon]
	var speed := 0.94 if k == "heavy" else 1.13 if k == "stab" and d == 0 else 1.0
	var force: float = minf(w.depth * 1.3, n * speed * (w.mass / sqrt(w.contact) if blade else w.mass / pow(w.contact, 0.25)))
	var stuff: Dictionary = Arms.material(g) if g != null else {}
	if g != null and blade:
		force *= 0.5 + 0.5 * stuff.keen * g.sharp
	var site: String = m.landed if m.landed != "" else m.site
	var level := metal_over(a, m.q, site)
	var note := ""
	if level and k in Arms.POINTS and rand() < (0.1 if level == 2 else 0.15) + (0.35 if locked() else 0.2 if by.flank >= FAR else 0.0):
		note = "The point finds a gap in the " + ("plate" if level == 2 else "mail") + ". "
		level = 0
	if level and g == null:
		# Flesh and bone against metal. The striker feels it too.
		force *= Arms.BODIES[level]
		if m.p in by.load:
			by.load[m.p] = minf(100, by.load[m.p] + level * 4)
		by.pain = mini(100, by.pain + level)
		note = "The " + ("plate" if level == 2 else "mail") + " takes most of it. "
	elif level:
		var sound: float = a.plates.get(m.q, 1.0)
		var x: Dictionary = Arms.metal_layer(level, sound, k, force, stuff.get("hard", 1.0))
		var suit := "plate" if level == 2 else "mail"
		if not blade:
			note = "The blow lands through the " + suit + ". " if level == 1 else "The plate rings and dents. "
		elif x.cut > x.blunt * 0.6:
			note = "The " + ("point punches" if k in Arms.POINTS else "edge bites") + " through the " + suit + ". "
		else:
			note = ("The point skids off the plate. " if k in Arms.POINTS else "The edge skids off the plate. ") if level == 2 else "The mail stops the " + ("point" if k in Arms.POINTS else "edge") + ". "
			m.k = "blunt"
		a.plates[m.q] = maxf(0, sound - force * ((0.05 if not blade else 0.022) if level == 2 else 0.05))
		if a.plates[m.q] == 0:
			note += "The " + suit + " there gives way. "
		note += _wear(by, m.p, force, 1.0 if level == 2 else 0.5)
		force = x.cut if m.k == k and blade else x.blunt
	elif g != null:
		note += _wear(by, m.p, force, 0.1)
	if m.q == "ribs" and a.coat > 0 and force > 0:
		var cutting: bool = m.k in Arms.EDGES or m.k in Arms.POINTS
		force -= minf(force * 0.85, a.coat * (1.35 if cutting else 0.55))
		a.coat = maxf(0, a.coat - (0.32 if cutting else 0.08))
		if note == "" or a.coat == 0:
			note += "The last stitching gives way. The coat hangs open. " if a.coat == 0 else "The padding absorbs part of the blow. "
	return {"force": force, "note": note}


## A weapon meets something. hardness is 1 for plate, less for anything softer.
func _wear(a, p: String, force: float, hardness: float) -> String:
	var g = held(a, p)
	if g == null:
		return ""
	var stuff: Dictionary = Arms.material(g)
	var before: String = Arms.state(g)
	g.sharp = maxf(0.25, g.sharp - 0.035 * force * hardness / stuff.hard)
	g.whole -= 0.026 * force * hardness / stuff.tough
	if g.whole <= 0:
		var what: String = a.weap[p]
		a.weap[p] = ""
		a.gear.erase(p)
		if a.tie != null:
			_release_bind(a, other(a))
		return D.cap(owner(a)) + " " + what + (" shatters. " if g.metal == 3 else " snaps at the haft. " if g.kind in Arms.HAFTED else " snaps. ")
	var after: String = Arms.state(g)
	return D.cap(owner(a)) + " " + a.weap[p] + " is " + after + ". " if after != before and after != "" else ""


# ── Pushing, skill and wounds ───────────────────────────────────

## One square back, or into whatever stands there. Returns what happened then.
func _push(a, b, force: float, m: Dictionary) -> String:
	var way := _toward(a)
	var behind: Vector2 = spot(b) + way
	if solid(behind):
		return "The back of the head strikes the " + _thing(behind) + "." + injury(b, "head", force, m)
	feet[_key(b)] = behind
	return ""


func _add(c: Dictionary, k: String, title: String, p: String, q: String, w: int, r: int, cost: int, base: int, v: float, group := "Strike") -> void:
	var before: int = c.list.size()
	super._add(c, k, title, p, q, w, r, cost, base, v, group)
	if c.list.size() > before and k in ["stand", "rise", "roll", "bridge", "shrimp", "crawl"]:
		c.list[-1].w = D.jround(c.list[-1].w * (1 + burden(c.a) / 70))
	if c.list.size() > before and (k in REACHING or k in ENTRIES) and top_fighter == null:
		var m: Dictionary = c.list[-1]
		var old: int = m.chance
		m.danger = danger(c.a, c.b)
		m.chance = maxi(5, old - m.danger)
		m.score *= float(m.chance) / old
	if c.list.size() > before and k == "thrust":
		# The shaft has to come back, and a ready weapon can knock the point aside.
		c.list[-1].r += 22
		if _ready_for(c.a, c.b):
			c.list[-1].chance = maxi(5, c.list[-1].chance - 18)
	if group == "Strike" and c.list.size() > before:
		var m: Dictionary = c.list[-1]
		m.through = through(c.a, c.b, m)
		m.cramped = cramped(c.a, m.p, m.k)
		m.score *= 0.35 + 0.65 * m.through
		# She can step away or catch the arm before a slow blow lands, unless she is busy.
		var free: int = c.b.act.at if c.b.act != null else c.b.next
		if c.b.act == null or c.b.act.group == "Strike":
			free += 12
		var spare: int = m.w - maxi(free - t, 0)
		if spare > 0 and top_fighter == null and not locked():
			m.score *= maxf(0.55, 1 - spare * 0.012)
	var hold: bool = k in D.GRAPPLE_KINDS
	if (group == "Strike" or hold) and c.list.size() > before:
		var m: Dictionary = c.list[-1]
		var level: float = skill(c.a, "grapple" if hold else c.a.weap.get(m.p, "") if k != "elbow" else "") / 100.0
		var old: int = m.chance
		if old < 100:
			m.chance = clampi(old + D.jround(Fencing.ACCURACY * level), 4, 95)
		m.score *= float(m.chance) / maxi(1, old) * (1 + Fencing.IMPACT * level * 0.65)
		m.score += (m.w + m.r) * Fencing.SPEED * level * 0.095
		m.w = maxi(1, D.jround(m.w * (1 - Fencing.SPEED * level)))
		m.r = maxi(1, D.jround(m.r * (1 - Fencing.SPEED * level)))
		m.power = D.jround(m.power * (1 + Fencing.IMPACT * level))
	if c.list.size() > before:
		c.list[-1].by = _key(c.a)
		c.list[-1].spend = D.jround(c.list[-1].spend * EFFORT)
		c.list[-1].use = D.jround(c.list[-1].use * EFFORT)


func injury(a, q: String, n: float, m: Dictionary) -> String:
	var before: float = a.pain
	var text := super.injury(a, q, n * (TEETH if m.k == "bite" and not q.contains("hand") else VIOLENCE), m)
	# Pain lags behind the damage, so more fights end with a body giving way.
	a.pain = D.jround(before + (a.pain - before) * PAIN)
	return text


## Holding on tires an arm at the same reduced rate.
func _tick_fighter(a, dt: int) -> void:
	var before: Dictionary = a.load.duplicate()
	var held_on = a.hold
	super._tick_fighter(a, dt)
	for p in LIMBS:
		if a.load[p] > before[p] and is_same(a.hold, held_on):
			a.load[p] = lerpf(before[p], a.load[p], EFFORT)


func _countered(a, b, m: Dictionary) -> bool:
	if m.get("form", "") in ["feint", "beat"] and b.counter != null and b.counter.number == m.n and b.counter.kind == "parry":
		b.counter = null
		_fooled = "The parry meets nothing. "
		return false
	var stopped := super._countered(a, b, m)
	if stopped:
		a.balked = t + 60
		if b.counter.kind == "parry":
			a.open = maxi(a.open, t + 37)
			_scrape = (_wear(b, b.counter.limb, 3.0, 0.5) + _wear(a, m.p, 3.0, 0.5)).strip_edges()
	return stopped


func _missed(a, b, k: String) -> String:
	if k in Arms.SWINGS and _swung != "":
		# The weight of the weapon carries on past the target.
		var g = held(a, _swung)
		if g != null and g.turn > g.plain:
			a.next += D.jround((g.turn - g.plain) * 60)
	if D.BASE_FORCE.has(k):
		if b.guard > t:
			a.balked = t + 60
		if a.act == null and _form_now == "run":
			a.open = maxi(a.open, t + 60)
		if _form_now == "beat":
			b.open = maxi(b.open, t + 20)
	if k == "feint":
		return ("You do" if is_same(b, you) else foe_name() + " does") + " not take the bait."
	var text := super._missed(a, b, k)
	if _late > 0:
		text = text.replace("The move misses.", "It comes a moment too late.")
	if (k in REACHING or k in ENTRIES) and top_fighter == null and _ready_for(a, b) and grappling(a) < 0.7:
		a.open = maxi(a.open, t + D.jround(60 * (1 - grappling(a))))
		text += " " + ("You are" if is_same(a, you) else foe_name() + " is") + " left open to the " + str(ARMS.map(func(p): return b.weap.get(p, "")).filter(func(w): return w != "")[0]) + "."
	return text


func _hit(a, b, m: Dictionary) -> String:
	var before: float = b.harm.get(m.q, 0.0)
	var k: String = m.k
	var shield: int = b.shield
	var wounds: int = b.wounds.size()
	_biting = k == "bite"
	var text := _fooled + super._hit(a, b, m)
	_biting = false
	if b.shield < shield:
		text = (text + " " + _wear(a, m.p, 3.0, 0.3)).strip_edges()
		return text
	var hurt: float = b.harm.get(m.q, 0.0) - before
	match m.get("form", ""):
		"draw":
			if b.wounds.size() > wounds:
				b.wounds[-1].bleed *= 2
		"beat":
			b.open = maxi(b.open, t + 34)
		"stop":
			if b.act != null and b.act.group == "Strike":
				if hurt >= STOPPING:
					b.act = null
					b.next = t + 26
					text += " " + ("Your" if is_same(b, you) else foe_name() + "’s") + " blow never comes."
				else:
					b.act.at += 6
					b.next += 6
		"glide":
			if b.act != null and b.act.group == "Strike":
				b.act = null
			b.next = maxi(b.next, t + 24)
	if k in ["smash", "blunt"] and m.get("weapon", "") != "" and hurt > 0:
		# A heavy head shakes the whole body, even through armor.
		b.open = maxi(b.open, t + D.jround(minf(30, hurt * 6) / REEL))
	return text


func _log(who: String, move: String, text: String) -> void:
	# Plain steps are seen, not told.
	if _scrape != "" and text.begins_with("The weapon glances"):
		text += " " + _scrape
		_scrape = ""
	if not _quiet:
		super._log(who, move, text)


func _landed(a, b, m: Dictionary) -> String:
	if m.has("to"):
		feet[_key(a)] += m.to
		_quiet = true
		return ""
	match m.k:
		"feint":
			b.open = t + D.jround(m.costs / REEL)
			b.guard = 0
			b.wise = b.get("wise", 0) + 1
			return ("You flinch" if is_same(b, you) else foe_name() + " flinches") + " from a blow that never comes."
		"parry":
			var was: int = b.open
			var text := super._landed(a, b, m)
			a.riposte = b.open
			b.open = was
			return text
		"rush":
			feet[_key(a)] += _path(a)
			return "The gap closes."
		"shove":
			b.open = t + D.jround(0.55 * m.power)
			var slam := _push(a, b, 3 * m.power / 100.0, m)
			return slam if slam != "" else "Boots skid across the ground."
		"stool":
			return super._landed(a, b, m)
	return super._landed(a, b, m)


## Runs at the end of every action, and when a rush is halfway.
func _step(a, k := "") -> void:
	if a.act != null and a.act.k == "rush" and k == "":
		feet[_key(a)] += _path(a)
	elif k == "crawl" and top_fighter == null and apart() > 1:
		feet[_key(a)] += _path(a)
	elif k == "press" and apart() == 2:
		feet[_key(a)] += _path(a)
	elif k in ["evade", "duck"]:
		_circle(a, 2)
	elif k == "around" and a.tie != null:
		_release_bind(a, other(a))
	_sync()


## Armor makes a fall worse.
func _wrestle(a, b, m: Dictionary) -> String:
	if m.k in ENTRIES:
		m = m.duplicate()
		m.power = D.jround(m.power * (1 + burden(b) * 0.014))
	return super._wrestle(a, b, m)


## Goes around the other fighter, the way the player asked for or the open one.
func _circle(a, count: int) -> void:
	var b = other(a)
	var turn := 0
	for i in count:
		var from: Vector2 = spot(a) - spot(b)
		var open := AROUND.filter(func(v):
			var level: bool = _gap(spot(a) + v, spot(b)) == _gap(spot(a), spot(b))
			return level and vacant(spot(a) + v) and (turn == 0 or int(signf(from.cross(from + v))) == turn))
		if open.is_empty():
			return
		var step: Vector2 = D.sorted_by(open, func(v): return (3.0 if turn == 0 and is_same(a, you) and v.dot(side) > 0 else 0.0) - absf(from.normalized().dot((from + v).normalized())), true)[0]
		turn = int(signf(from.cross(from + step)))
		feet[_key(a)] += step


func _drop(a, p: String) -> String:
	if _biting and ok(a, p) and a.weap[p] != "" and rand() * 100 >= let_go(a):
		return " " + ("You keep" if is_same(a, you) else foe_name() + " keeps") + " hold of the " + a.weap[p] + "."
	var text := super._drop(a, p)
	if text != "":
		var by := AROUND.filter(func(v): return vacant(spot(a) + v))
		dropped[-1] = spot(a) + (by[(seq * 5) % by.size()] if by else Vector2.ZERO)
	return text


func _why_impossible(a, b, m: Dictionary) -> String:
	var both := "You and " + foe_name()
	if m.has("to"):
		return both + " go for the same square." if not locked() and apart() == 1 else "The way is blocked."
	if m.k == "rush" and not locked():
		if apart() <= 1:
			return both + " meet halfway."
		if not a.down and not grounded(a) and _path(a) != Vector2.ZERO:
			feet[_key(a)] += _path(a)
			return (foe_name() + " backs away. You make up" if is_same(a, you) else "You back away. " + foe_name() + " makes up") + " some of the ground."
	if m.k == "escape" and b.hold == null:
		return "The grip is already gone."
	if m.k in ["rise", "shrimp", "roll", "bridge"] and not (top_fighter != null and is_same(top_fighter, b)):
		return "The positions have already changed."
	if m.k in ["rise", "shrimp", "roll"] and pinned(a):
		return ("You are" if is_same(a, you) else foe_name() + " is") + " pinned before it can work."
	if m.k == "bridge" and not pinned(a):
		return "The pin has already loosened."
	if not locked() and (m.group == "Strike" or m.k in CLINCH or m.k in ["shove", "tackle"]) and (m.p == "" or not broken(a, m.p)):
		if apart() > _carry(a, m):
			return ("You are" if is_same(b, you) else foe_name() + " is") + " well out of reach by then."
		if beside(b):
			return ("You are" if is_same(b, you) else foe_name() + " is") + " no longer where it lands."
	return super._why_impossible(a, b, m)


# ── Words ───────────────────────────────────────────────────────

func _hand_skill(a) -> int:
	return ARMS.map(func(p): return skill(a, a.weap[p])).max()


func phrase(a, m: Dictionary) -> String:
	if m.get("form", "") != "":
		var plain := m.duplicate()
		plain.erase("form")
		if m.form == "feint":
			var whose := foe_name() + "’s" if is_same(a, you) else "your"
			return "feint at " + whose + " " + D.region_name(m.q)
		if m.form == "hilt":
			var them_ := foe_name() + "’s" if is_same(a, you) else "your"
			return "swing " + ("your" if is_same(a, you) else "their") + " sabre hilt first at " + them_ + " " + (m.site if m.site != "" else D.region_name(m.q))
		return Fencing.phrase(m.form, phrase(a, plain))
	var mine := is_same(a, you)
	var them := foe_name() if mine else "you"
	if m.has("to"):
		if mine:
			return "step " + NAMES[m.to]
		return {"close": "step toward you", "back": "step back", "around": "step around you"}[m.k]
	match m.k:
		"rush": return "rush at " + them
		"shove": return "slam " + them + " into the " + _behind(a) if m.title.begins_with("Slam") else "shove " + them + " back"
		"cut":
			if m.get("lunge", false):
				return super.phrase(a, m).replace("cut at", "lunge and cut at")
	return super.phrase(a, m)


func _behind(a) -> String:
	return _thing(spot(other(a)) + _toward(a))


func _thing(p: Vector2) -> String:
	return "post" if p in posts else "stool" if stool and p == STOOL else "wall" if not FLOOR.has_point(p) else "table" if p.x < 3 else "barrel"


func position_text() -> String:
	if locked():
		return super.position_text() if top_fighter != null else "Locked together"
	var text := "Face to face" if apart() == 1 else str(apart()) + " squares apart"
	if you.flank >= FAR:
		text = "You are at their side"
	elif foe.flank >= FAR:
		text = foe_name() + " is at your side"
	return text + (" · You are down" if you.down else " · " + foe_name() + " is down" if foe.down else "")


func posture(a) -> String:
	if a.flank < FAR or a.down or top_fighter != null:
		return super.posture(a)
	return ("You are" if is_same(a, you) else foe_name() + " is") + " at " + owner(other(a)) + " side."
