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
const Swings = preload("res://scripts/swings.gd")
const Rivals = preload("res://scripts/rivals.gd")
const Others = preload("res://scripts/others.gd")
const Motion = preload("res://scripts/motion.gd")
const Nerve = preload("res://scripts/nerve.gd")
const Scars = preload("res://scripts/scars.gd")
const Skeleton = preload("res://scripts/skeleton.gd")
const FALL := 340.0          ## Joules of falling body behind one unit of the older rules' force.
const JOINT := 30.0          ## Joules of leverage that do the same to a joint.
const DROPS := {"single": 0.45, "tackle": 0.5, "trip": 0.5, "sacrifice": 0.8, "hip": 0.9, "shoulder": 1.3}    ## Meters fallen.
## What the older rules take off the odds for each part. Here its size does that.
const HANDICAP := {"ribs": 0, "head": 23, "R hand": 27, "L hand": 27}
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
const COAST := 50.0          ## Ticks until a moving body has lost all its pace.
const STEP := 0.6            ## Pace gained by one step. A rush gives RUSH. Two is a full run.
const RUSH := 1.4
const SWUNG := 55            ## Ticks a weapon stays where its last swing left it.
const STUMBLE := 0.85        ## A miss that carries this far past its own balance drags the fighter a square.
# One budget: muscles do work, part of it reaches the weapon, and what the blow
# carries is spent on armor, flesh, moving the target, or dragging the attacker on.
const JOULES := 25.0         ## Energy behind one unit of the older rules' force.
const WORK := 6.0            ## Muscle work behind one unit of their effort.
const WASTE := 0.1           ## The least a body loses on the way to the weapon.
const COUPLED := 0.13        ## The share of a moving body's energy that gets into a blow.
const SPEED := 1.5           ## Meters a second at a pace of one.
const KEEN := 45
const FREAK := 30.0
const THROW := 4            ## Squares a dagger flies.
const PICKED := 60          ## Ticks without a parry after an ice-pick stab.
const SHOVE := 95.0          ## Momentum of a full shove, in kilogram meters a second.
const FOLLOWS := 4.0         ## How much more momentum a blow has than the weapon alone.
const TICKS := 35.0          ## Ticks in a second.
const PULLS := ["drag", "hip", "shoulder", "sacrifice", "trip"]
const PUSHES := ["single", "tackle"]
## What the weaker hand costs: chance, time and force. Skill with a weapon counts half there.
const OFF_ARMED := [-18, 1.3, 0.7]
const OFF_EMPTY := [-9, 1.12, 0.8]    ## A fist or an open hand misses the practice less.
const LEG := "stool leg"     ## What a broken stool leaves to fight with.
const BRACED := 60           ## Ticks a braced spear waits for someone to come.
const BEHIND_POINT := 32     ## The same after stepping back behind the point.
const HELD_OFF := 16         ## Ticks lost by someone the point stops.
const FAR := 1 << 40         ## flank holds this while a fighter really stands at the other's side.

var facing := {}             ## The way "you" and "foe" last turned. A committed fighter cannot turn.
var _only := []              ## Kinds of move worth listing, when not all are.
var _sought := []            ## The same while a committed move is looked up again.
var _memo = null             ## What moves() has worked out so far.
var film := {}               ## The last exchange, for motion.gd to play again.
var dark := false            ## Nobody can see here. Set for the whole bout.
var wits := {}               ## What the opponent's planner remembers.
var whim := 0.3              ## How often the opponent drops the plan for a move off the cuff.
var _fresh := false
var _swung := ""            ## The arm behind the action being resolved.
var _scrape := ""           ## What a parry did to the weapons.
var _quiet := false
var _fooled := ""
var _form_now := ""
var _worked := false        ## Whether the action being resolved came off.
var _flung := false
var _biting := false
var _stray := ""            ## Where a blow went instead of its mark.
var _fallen := 0.0          ## The force of the fall being resolved.
var _met := false            ## The point has just gone in.
var _now := {}               ## The action being resolved.
var _late := 0              ## Chance lost by the action being resolved, because its target moved.
var _poise := {}            ## When each fighter last regains balance, before the action being resolved.


func _init() -> void:
	squares = true
	posts = [Vector2(0, 2), Vector2(6, 4)]


func start(new_mode := "", bout = null) -> void:
	_fresh = true
	dark = bout != null and bout.get("dark", false)
	facing = {"you": Vector2.RIGHT, "foe": Vector2.LEFT}
	wits = Tactics.new_mind()
	super.start(new_mode, bout)


func new_fighter(fighter_name: String, weapon: String) -> Dictionary:
	var a := super.new_fighter(fighter_name, weapon)
	a.gear = {"R arm": Arms.make(weapon, {})} if weapon != "" else {}
	return a


func snapshot() -> Dictionary:
	var s := super.snapshot()
	s.merge({"facing": facing.duplicate(), "wits": wits.duplicate(true), "film": film.duplicate()})
	return s


func restore(s: Dictionary) -> void:
	super.restore(s)
	facing = s.facing.duplicate()
	wits = s.wits.duplicate(true)
	film = s.film.duplicate()


func advance() -> void:
	if _fresh:
		_fresh = false
		# Drills begin at the range they are about.
		var gap: int = {"": 4, "rush": 3, "inside": 2, "disarm": 2}.get(mode, 1)
		feet = {"you": Vector2(4 - gap if gap < 4 else 1, 3), "foe": Vector2(4 if gap < 4 else 5, 3), "way": Vector2.RIGHT}
		if flank != null:
			feet.flank = Vector2(5, 1)
			flank.gear = {"R arm": Arms.make("dagger", {})}
			flank.next = 10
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
	return not solid(p) and p != feet.you and p != feet.foe and not _third(p)


## True where the second opponent stands.
func _third(p: Vector2) -> bool:
	return flank != null and feet.get("flank") == p


## True when a stands beside or behind b, out of the way b is turned.
func beside(a, from = null) -> bool:
	var b = other(a)
	var at: Vector2 = spot(a) if from == null else from
	return facing[_key(b)].normalized().dot((at - spot(b)).normalized()) < 0.2


## Beside or behind b, or anywhere on the side where b cannot see.
func unseen(a, from = null) -> bool:
	var b = other(a)
	if Others.of(b).get("eyeless", false):
		return false
	if beside(a, from):
		return true
	var way: Vector2 = (spot(a) if from == null else from) - spot(b)
	var turn: Vector2 = facing[_key(b)]
	return blind_side(b) != 0 and signf(turn.cross(way)) == blind_side(b) and turn.normalized().dot(way.normalized()) < 0.8


func _sync() -> void:
	d = 0 if locked() else mini(apart(), 3)
	feet.way = (feet.foe - feet.you).sign()
	if locked():
		return
	for a in [you, foe]:
		a.post = false
		if unseen(a) and apart() == 1:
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
	return THROW if m.get("form", "") == "throw" else 2 if a.weap.get(m.p, "") == "spear" and m.get("plain", m.k) in ["thrust", "plant"] else 2 if m.get("lunge", false) or m.k == "stool" else 1


func reaching(a) -> int:
	return 2 if spear_hand(a) != "" else 1


## True when a blow already on its way would miss someone standing at p.
func _clear_of(z, p: Vector2) -> bool:
	var b = foe if is_same(foe.act, z) else you
	return _gap(p, spot(b)) > _carry(b, z) or facing[_key(b)].normalized().dot((p - spot(b)).normalized()) < 0.2


# ── Moves ───────────────────────────────────────────────────────

func moves(a, b, resolving := false) -> Array:
	# Nobody changes while moves are listed, so each body is only read once.
	_memo = {}
	var list := _priced(a, b, resolving)
	_memo = null
	if a.get("spirit", "") == "reckless" and not resolving:
		list = list.filter(func(m): return m.k not in ["guard", "parry", "shield"])
	if a.get("picked", 0) > t and not resolving:
		list = list.filter(func(m): return m.k != "parry")
	if a.get("spirit", "") == "frozen":
		for m in list:
			m.w += 6 if m.k != "accept" else 0
	return list


## Remembers an answer while moves are being listed.
func _once(key: String, make: Callable):
	if _memo == null:
		return make.call()
	if not _memo.has(key):
		_memo[key] = make.call()
	return _memo[key]


func _who(a) -> String:
	return "you" if is_same(a, you) else "foe" if is_same(a, foe) else "flank"


func _priced(a, b, resolving: bool) -> Array:
	var list := _options(a, b, resolving)
	for m in list:
		if _swings(m):
			m.control = m.chance
			var shares := _shares(b, m)
			m.chance = maxi(1, shares.get(m.q, 0))
			var others: int = shares.all - shares.get(m.q, 0)
			m.score *= (m.chance + 0.4 * others) / maxf(1, m.control)
	if is_same(a, you) and not resolving and wits.has("plea"):
		var rest = _find(list, "rest")
		if rest != null:
			var m: Dictionary = rest.duplicate()
			m.merge({"k": "accept", "id": "accept", "title": "Accept the surrender", "w": 0, "r": 0, "c": 0, "spend": 0, "use": 0, "chance": 100, "score": 0.0}, true)
			list.append(m)
	return list


func _options(a, b, resolving: bool) -> Array:
	_sync()
	if d == 0:
		var held_list := _trained(a, super.moves(a, b, resolving), resolving)
		return held_list + _close_forms(a, b, held_list, resolving)
	var gap := apart()
	# The older rules read "post" for whatever stands behind her.
	b.post = gap == 1 and solid(spot(b) + _toward(a))
	var list := super.moves(a, b, resolving)
	b.post = false
	if gap == 1:
		d = 0
		_only = CLINCH
		for m in super.moves(a, b, resolving):
			if m.k in CLINCH:
				m.w += REACH_IN
				m.score -= REACH_IN * 0.095
				list.append(m)
		_only = []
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
		_shift(a, _path(a).normalized() * STEP)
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
	return a.build.get("skill", {}).get("mace" if weapon == LEG else weapon, 0) if a.build != null else 0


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
		"renew": a.get("balked", 0) > t, "false": gap == 1, "glide": parried and gap <= 2, "hilt": gap == 1,
		"rising": a.get("whiffed", 0) > t and gap == 1, "trap": parried and armed and gap == 1, "half": gap == 1 and b.build != null and b.build.get("armor", 0) > 0,
		"wrist": coming and z.p in ARMS and b.weap[z.p] != "", "second": gap == 1, "pick": gap == 1, "hidden": gap == 1, "wound": false, "throw": false,
		"gap": gap == 1 and b.open > t and b.build != null and b.build.get("armor", 0) > 0}
	for m in list:
		if m.group != "Strike" or m.p not in ARMS or m.has("form"):
			continue
		var w: String = a.weap[m.p]
		for id in Fencing.FORMS:
			if id not in ["run", "throw", "wound"] and (fits[id] or resolving):
				_form(a, b, m, id, w, out, resolving)
	if (gap == 2 or gap == 3) and _path(a) != Vector2.ZERO or (resolving and gap == 1):
		var near := list
		if gap > 1:
			d = 1
			_only = D.BASE_FORCE.keys()
			near = super.moves(a, b, resolving)
			_only = []
			d = mini(gap, 3)
		for m in near:
			if m.group == "Strike" and m.p in ARMS and not (gap == 2 and a.weap[m.p] == "sabre" and not resolving):
				_form(a, b, m, "run", a.weap[m.p], out, resolving)
	if ARMS.any(func(p): return a.weap[p] == "dagger") and (gap >= 2 and gap <= THROW or resolving):
		var range_ := list
		if gap > 1:
			var was := d
			d = 1
			_only = ["stab"]
			range_ = super.moves(a, b, resolving)
			_only = []
			d = was
		for m in range_:
			if m.k == "stab" and not m.has("form"):
				_form(a, b, m, "throw", a.weap[m.p], out, resolving)
	return out


## What a trained hand can do from inside a grip.
func _close_forms(a, b, list: Array, resolving: bool) -> Array:
	var out := []
	var mine: bool = a.hold != null or top_fighter != null and is_same(top_fighter, a)
	if not mine:
		return out
	for m in list:
		if m.k != "stab" or m.p not in ARMS or m.has("form"):
			continue
		if b.harm.get(m.q, 0.0) >= 2 or resolving:
			_form(a, b, m, "wound", a.weap[m.p], out, resolving)
		if b.build != null and b.build.get("armor", 0) > 0 or resolving:
			_form(a, b, m, "gap", a.weap[m.p], out, resolving)
	return out


func _form(a, b, m: Dictionary, id: String, w: String, out: Array, resolving: bool) -> void:
	var form: Dictionary = Fencing.FORMS[id]
	var need: Array = form.with.get(w, [])
	if need.is_empty() or m.k not in need[1] or skill(a, w) * _knows(a, m.p) < need[0]:
		return
	if need.size() > 2 and skill(a, need[2][0]) < need[2][1]:
		return
	if id == "wrist" and not resolving and m.q != D.hand(b.act.p):
		return
	if id == "trap":
		return _trap(a, b, m, out)
	if id == "false" and not (m.q.contains("arm") or m.q.contains("hand")):
		return
	if m.get("lunge", false) and id in ["draw", "false", "hilt", "beat", "half", "gap", "rising"]:
		return
	var x := m.duplicate()
	x.form = id
	if id == "feint":
		return _feint(a, b, m, x, out)
	x.id = m.id + "|" + id
	# A long point gets there first.
	x.w = maxi(1, D.jround(m.w * form.w * (0.65 if id == "stop" and w == "spear" else 1.0)))
	x.r = maxi(1, D.jround(m.r * form.r))
	if not resolving and id in ["stop", "wrist"] and t + x.w >= b.act.at:
		return
	x.power = mini(D.jround(m.power * form.power), _limit(m))
	x.chance = clampi(m.chance + form.odds + (20 if b.guard > t and id in ["beat", "feint", "hidden"] else 0) - (6 * maxi(0, apart() - 2) if id == "throw" else 0), 4, 95)
	if id == "hilt":
		x.k = "smash"
		x.through = through(a, b, x)
	if form.has("seek"):
		x.k = "stab"
		x.seek = form.seek
		x.through = through(a, b, x)
	var worth: float = m.score + (m.w + m.r) * 0.095
	x.score = worth * float(x.chance) / m.chance * (0.35 + 0.65 * x.power / maxi(1, m.power)) * (x.get("through", 1.0) + 0.5) / (m.get("through", 1.0) + 0.5) - (x.w + x.r) * 0.095
	x.score += {"stop": 14, "glide": 16, "renew": 10, "disengage": 6, "draw": 3, "beat": 4 if _ready_for(a, b) else 0, "feint": 5 if _ready_for(a, b) else -4,
		"rising": 12, "wrist": 16, "wound": 12, "gap": 8, "hidden": 3, "pick": 2, "second": 3, "throw": -14}.get(id, 0)
	out.append(x)


## One foot on a weapon that has just been turned aside.
func _trap(a, b, m: Dictionary, out: Array) -> void:
	var p := main_arm(b) if b.weap[main_arm(b)] != "" else off_arm(b)
	if b.weap[p] == "" or not ok(b, p) or out.any(func(x): return x.k == "trap"):
		return
	var form: Dictionary = Fencing.FORMS.trap
	var x := m.duplicate()
	x.plain = m.k
	x.merge({"k": "trap", "form": "trap", "group": "Gear", "q": p, "site": "", "id": m.p + "|trap", "w": maxi(4, D.jround(m.w * form.w)), "r": maxi(4, D.jround(m.r * form.r)),
		"power": 100, "through": 1.0, "cramped": false, "title": form.name}, true)
	x.chance = clampi(D.jround(58 + (skill(a, a.weap[m.p]) - _hand_skill(b)) * 0.3 + (stat(a, D.COORDINATION) - stat(b, D.REFLEXES)) * 0.2), 10, 92)
	x.score = x.chance * 0.75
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
		+ (15 if b.guard > t or b.counter != null else 0) + (25 if Rivals.of(b).get("habit", "") == "wait" else 0) - 15 * b.get("wise", 0), 5, 95)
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


## In a throw the bodies settle weight against muscle. Only the grip is still a contest.
func contest(a, b, k: String) -> float:
	return D.bound(0.15 * (stat(a, D.GRIP) - stat(b, D.GRIP)), 8) if k in ENTRIES else super.contest(a, b, k)


func chance_for(a, b, k: String, base: int, cost: float, q: String) -> int:
	# Lost balance costs time here, not accuracy.
	var was := [a.open, b.open]
	a.open = 0
	b.open = 0
	var swung: bool = base < 100 and D.BASE_FORCE.has(k) and k not in ["bite", "stool", "plant"]
	if swung:
		# The size of the part and the raised arm are in the way of the swing itself.
		base += (HANDICAP.get(q, 11) if k not in ["kick", "elbow"] else 12) + (14 if b.guard > t else 0)
		if base == 100:
			base = 99    # Exactly 100 means a move that cannot fail.
	var n := super.chance_for(a, b, k, base, cost, q)
	a.open = was[0]
	b.open = was[1]
	if base < 100 and SMALL.has(q) and k in ["bite", "strip", "hook"]:
		n = maxi(4, n - D.jround((PRY if k == "strip" else SMALL[q]) * _slack(a, k)))
	return mini(95, n + SIDE_BONUS) if base < 100 and a.flank >= FAR and D.BASE_FORCE.has(k) else n


## How much of the penalty for a small target is left: all of it untrained, half for a master.
func _slack(a, k: String) -> float:
	return 1 - (skill(a, "grapple") if k in ["bite", "strip"] else _hand_skill(a)) / 200.0


func targeted(m: Dictionary, site: String) -> Dictionary:
	m = m.duplicate()
	m.precise = false
	var x := super.targeted(m, site)
	if m.has("control"):
		x.chance = maxi(1, _shares(foe if m.get("by", "you") == "you" else you, x).get(site, 0))
		x.deduction = m.deduction
		return x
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
	var resolving: bool = c.get("resolving", false)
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
		elif gap == 1 and unseen(a, to) and not unseen(a) and b.next > t + 24:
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
			_stride(a, m, v)
			if (k == "back" or resolving) and spear_hand(a) != "" and a.wide <= t and skill(a, "spear") * _knows(a, spear_hand(a)) >= Fencing.POLE[1][0]:
				var x := m.duplicate()
				x.point = true
				x.id += "|point"
				x.w += D.jround(5 - 4 * skill(a, "spear") / 100.0)
				x.spend += 3
				x.score += 26 if gap == 1 else 4
				c.list.append(x)
	if gap in [2, 3] and _path(a) != Vector2.ZERO:
		_add(c, "rush", "rush", foot, "", 18 if gap == 2 else 30, 10, 15, 100, 50, "Footwork")
		if c.list and c.list[-1].k == "rush":
			_stride(a, c.list[-1], _path(a))
	if ready_point(a):
		_add(c, "plant", "Plant", spear_hand(a), "ribs", 8, 8, 14, 64, 96 if advancing(b.act) and gap == 3 else 56 if gap == 3 else 40)
	elif gap == 1 and spear_hand(a) != "" and skill(a, "spear") * _knows(a, spear_hand(a)) >= Fencing.POLE[0][0]:
		_add(c, "shove", "Push off", spear_hand(a), "", 15, 5, 13, 78, 70, "Footwork")
		if c.list and c.list[-1].title == "Push off":
			var m: Dictionary = c.list[-1]
			var level := skill(a, "spear") / 100.0
			m.shaft = true
			m.id += "|shaft"
			m.chance = clampi(m.chance + D.jround(24 * level), 4, 95)
			m.w = maxi(1, D.jround(m.w * (1 - Fencing.SPEED * level)))
			m.r = maxi(1, D.jround(m.r * (1 - Fencing.SPEED * level)))
			m.power = D.jround(m.power * (1.15 + 0.4 * level))
	if ready_point(b) and gap == 2:
		for p in ARMS:
			if ok(a, p):
				_add(c, "beat", "Beat", p, "", 15, 8, 10, 82 if a.weap[p] != "" else 62, 83, "Footwork")
				break


## Turning to face her is part of starting anything.
## Whether move m, about to happen, takes a into the reach of b's braced spear.
func _enters(a, b, m: Dictionary) -> bool:
	var z = b.act
	if z == null or z.k != "plant" or t < z.ready or t >= z.expires or b.wide > t or b.blind > t or locked() or a.down or not ok(b, z.p):
		return false
	var to := spot(a)
	if m.has("to"):
		to += m.to
	elif m.k in ["rush", "careful", "close"] or m.get("lunge", false) or m.get("form", "") == "run" or (_aimed(m) and apart() > _carry(a, m)):
		to += _path(a)
	var gap := _gap(to, spot(b))
	return gap < apart() and gap <= 2 and not beside(a, to)


## The braced spear strikes first. Returns true when a comes no further.
func _run_onto(a, b) -> bool:
	var level := skill(b, "spear") / 100.0
	_met = false
	b.act.at = t
	resolve(b, a)
	b.next = t + D.jround(22 - 12 * level)
	if not _met or out(a) != "":
		return out(a) != ""
	if a.act != null:
		a.act = null
		a.next = t + HELD_OFF
		if entries_log:
			entries_log[-1].text = entries_log[-1].text.replace(" The advance continues.", "") + (" The point holds you off." if is_same(a, you) else " The point holds " + foe_name() + " off.")
	return true


## A braced spear waits its full time, whatever the other fighter does. Coming close sets it off.
func _sync_point() -> void:
	for a in [you, foe]:
		if a.act != null and a.act.k == "plant":
			a.act.at = a.act.expires
			a.next = a.act.at + a.act.r


func _crossing() -> void:
	for a in [you, foe]:
		if a.act != null and a.act.mid != null and a.act.mid <= t and _enters(a, other(a), a.act):
			_run_onto(a, other(a))
	super._crossing()


func _brace_now(a, ticks: int) -> void:
	var m = _find(moves(a, other(a)), "plant")
	if m != null:
		a.act = m.duplicate()
		a.act.merge({"weapon": "spear", "verb": phrase(a, m), "at": t + ticks, "n": seq, "mid": null, "ready": t, "expires": t + ticks})
		seq += 1
		_sync_point()


func commit(a, m: Dictionary) -> void:
	if m.k == "yield":
		return _plead(m.lie)
	if m.k == "accept":
		return _spare()
	if wits.has("plea") and (not is_same(a, you) or m.group in ["Strike", "Grapple"] or m.k in ["feint", "ash", "stool", "shove", "beat", "bind"]):
		_refuse(is_same(a, you))
	super.commit(a, m)
	if m.k == "plant":
		a.act.expires = t + m.w + BRACED
		_sync_point()
	# A feint fools anyone less practiced.
	if m.get("form", "") == "feint" and not is_same(a, you) and _hand_skill(you) < skill(a, a.weap[m.p]):
		var plain := m.duplicate()
		plain.erase("form")
		plain.k = m.plain
		a.act.shown = phrase(a, plain)
	if not locked():
		facing[_key(a)] = _toward(a)


## The opponent gives up, or pretends to. They wait for an answer.
func _plead(lie: bool) -> void:
	wits.plea = "lie" if lie else "true"
	foe.hold = null
	foe.next = maxi(you.next, t) + 40
	if lie:
		wits.lied = true
	_log(foe.name, foe.name + (" begs." if lie else " yields."), Rivals.plea(foe, lie))


func _spare() -> void:
	var lie: bool = wits.plea == "lie"
	wits.erase("plea")
	if not lie:
		foe.blackout = Rivals.SPARED
		_log("You", "You accept.", "The fight is over.")
		return
	_log(foe.name, foe.name + " was lying.", "The attack comes as you lower your guard.")
	you.guard = 0
	you.next = t + 30
	foe.next = t


## A plea ends when you attack, or when nobody answers it.
func _refuse(mine: bool) -> void:
	var lie: bool = wits.plea == "lie"
	wits.erase("plea")
	if lie:
		if mine:
			foe.next = t + 35
		_log(foe.name, foe.name + " was lying.", "You never took your eyes off the weapon. They are caught flat." if mine else "The begging stops.")
		return
	wits.refused = true
	foe.pain = maxi(0, int(foe.pain) - Rivals.RALLY)
	foe.fat = maxf(0, foe.fat - Rivals.RALLY)
	for w in foe.wounds:
		w.bleed = floori(w.bleed / 2.0)
	if mine:
		foe.next = t + 12
	_log(foe.name, "No mercy.", foe.name + " ties a sleeve around the worst of it and gets ready again, with nothing left to lose.")


## What the opponent is asking for, or "".
func plea() -> String:
	return Rivals.plea(foe, wits.plea == "lie") if wits.has("plea") else ""


## The opponent follows plans too, with now and then a move off the cuff.
func automate(a, b) -> Dictionary:
	if is_same(a, foe) and Rivals.of(a):
		var own: Dictionary = Rivals.decide(self, a, b)
		return own if own else super.automate(a, b)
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
	if _enters(a, b, m) and _run_onto(a, b):
		return
	_now = m
	if m.has("to"):
		# They may have moved, so this step no longer counts as back or closer. It still goes where it was going.
		_sought = ["back", "around", "close"]
		for x in moves(a, b, true):
			if x.has("to") and x.to == m.to and x.get("point", false) == m.get("point", false):
				m.k = x.k
				m.id = x.id
				break
	_sought = []
	var had_stool := stool
	_swung = m.p
	_form_now = m.get("form", "")
	_worked = false
	_flung = false
	var lesson_ := _lesson(a, b, m)
	_fooled = ""
	_stray = ""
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
	if m.get("form", "") == "run":
		_shift(a, _toward(a).normalized() * RUSH)
	elif m.get("lunge", false):
		_shift(a, _toward(a).normalized() * STEP)
	# The odds are worked out again, but only for what was chosen.
	_sought = [m.k, m.get("plain", m.k), m.id.get_slice("|", 0)]
	super.resolve(a, b)
	_sought = []
	_settle(a, m)
	_tire(a, m)
	_learn(a, lesson_)
	_aftermath(a, b, m)
	if had_stool and not stool:
		_splinter(b)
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
	if m.k == "rest" and a.has("nerve"):
		a.nerve = minf(100, a.nerve + Nerve.RESTED)
	Nerve.settle(self, [you, foe])
	if m.get("point", false) and apart() >= 2 and not locked() and not a.down and out(a) == "":
		_brace_now(a, BEHIND_POINT)


## What an action has to teach: [skill, how much if it works], or [].
func _lesson(a, b, m: Dictionary) -> Array:
	if a.build == null:
		return []
	var id := ""
	if m.k in D.GRAPPLE_KINDS:
		id = "grapple"
	elif m.group == "Strike" or m.k in ["parry", "trap"]:
		id = a.weap.get(m.p, "") if m.k not in ["elbow", "kick", "double", "bite"] else ""
		id = "mace" if id == LEG else id
		if m.k == "stool" or not Fencing.SKILLS.has(id):
			return []
	else:
		return []
	# Hard things and better opponents teach more.
	var gulf: int = maxi(_hand_skill(b), skill(b, "grapple")) - skill(a, id)
	return [id, (2 - m.chance / 100.0) * clampf(1 + gulf / 80.0, 0.5, 1.6)]


func _learn(a, lesson_: Array) -> void:
	if lesson_:
		if not a.has("taught"):
			a.taught = {}
		a.taught[lesson_[0]] = a.taught.get(lesson_[0], 0.0) + lesson_[1] * (1.0 if _worked else 0.4)


## What a trained attack leaves its owner with, whether or not it landed.
func _aftermath(a, b, m: Dictionary) -> void:
	if m.group == "Strike" and m.p in ARMS and not _worked and a.get("balked", 0) <= t:
		a.whiffed = t + 60
	match m.get("form", ""):
		"second":
			if not _worked:
				a.open = _poise[_key(a)]
				a.next = mini(a.next, t + 4)
		"pick":
			a.picked = t + PICKED
		"throw":
			if _flung and a.weap.get(m.p, "") != "":
				super._drop(a, m.p)
				var by := AROUND.filter(func(v): return vacant(spot(b) + v))
				dropped[-1] = spot(b) + (by[(seq * 5) % by.size()] if by else Vector2.ZERO)
				if a.has("seen"):
					# Letting go on purpose does not shake anyone.
					a.seen.armed = a.weap.values().any(func(w): return w != "")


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
	a.go = Vector2.ZERO
	b.go = Vector2.ZERO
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
	var weapon: String = a.weap["R arm"]
	a.weap = {"R arm": "", "L arm": ""}
	a.weap[main_arm(a)] = weapon
	a.gear = {main_arm(a): Arms.make(weapon, build.get("make", build))}
	Nerve.begin(a, build)
	if build.get("wounds", []):
		Scars.put(a, a.build.wounds)
		# A ruined hand leaves the weapon to the other one.
		if weapon != "" and not ok(a, main_arm(a)):
			a.gear = {off_arm(a): a.gear[main_arm(a)]} if ok(a, off_arm(a)) else {}
			a.weap = {"R arm": "", "L arm": ""}
			if a.gear:
				a.weap[off_arm(a)] = weapon


## Shaking hands hold less.
## Ratings have no top, but past KEEN above average each further point helps less.
func stat(a, i: int) -> int:
	var n := super.stat(a, i)
	if n > KEEN and i >= D.STRENGTH:
		n = KEEN + roundi(FREAK * (1 - exp(-(n - KEEN) / FREAK)))
	return n - (roundi(Nerve.GRIP * Nerve.shake(a)) if i == D.GRIP else 0)


func condition(a, skip_grip := false) -> String:
	var words := super.condition(a, skip_grip)
	if a.get("spirit", "") == "":
		return words
	return (words + (" You are " if is_same(a, you) else " " + foe_name() + " is ") + a.spirit + ".").strip_edges()


func main_arm(a) -> String:
	return "L arm" if a.build != null and a.build.get("hand", 0) else "R arm"


## True when a move leans on the weaker hand alone.
func off_hand(a, m: Dictionary) -> bool:
	return m.p == off_arm(a) and (m.group == "Strike" and m.k != "double" or m.k in ["grab", "strip", "parry", "beat", "bind", "wrench", "ash", "stool", "hook"])


## The share of a weapon skill that a hand can use.
func _knows(a, p: String) -> float:
	return 0.5 if p == off_arm(a) and a.weap.get(p, "") != "" else 1.0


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


## Strength and weight already moved the limb. Only holds still use the older sum.
func _physical(a, b, k: String, e: Dictionary) -> void:
	var power: int = e.power
	super._physical(a, b, k, e)
	if D.BASE_FORCE.has(k):
		e.power = power


## The force and time of a blow from these muscles, against an ordinary fighter's.
func _made(a, k: String, g, p: String) -> Dictionary:
	return _once("made " + _who(a) + k + p + ("" if g != null else "-"), func(): return Motion.ratio(k, g, body(a, p)))


## This fighter as skeleton.gd sees them. p is the limb about to act: its wounds are
## counted elsewhere, but a spent torso and legs leave it less to work with.
func body(a, p := "") -> Dictionary:
	return _once("body " + _who(a) + p, _body.bind(a, p))


func _body(a, p: String) -> Dictionary:
	var strong: float = 1 + stat(a, D.STRENGTH) * 0.008
	var fresh: float = (1.15 if a.get("spirit", "") == "furious" else 1.0) * (1 - 0.25 * clampf((a.fat - 12) / 88, 0, 1)) * (0.55 + 0.45 * a.get("air", 100.0) / 100)
	var s := []
	for q in ["ribs", "R arm", "L arm", "R leg", "L leg"]:
		var n: float = strong * fresh * (1 - 0.5 * clampf((a.load.get(q, 0.0) - 15) / 85, 0, 1))
		if q == "ribs":
			n *= 1 - minf(0.4, a.harm.ribs * 0.02)
		elif q != p:
			n *= 0.1 if broken(a, q) else 0.3 + 0.7 * clampf(ability(a, q).drive / 100.0, 0, 1)
		s.append(n)
	if p in LEGS:
		# Kicks are worked out for the right leg.
		s[3] = s[4] if p == "L leg" else s[3]
	elif p in ARMS:
		s[1] = s[2] if p == "L arm" else s[1]
		s[1] *= 1 - 0.45 * _worn(a, "ribs") - 0.25 * _worn(a, "legs")
	return {"kilos": mass(a), "s": s, "grip": 0.3 if slick(spot(a)) else 0.85, "low": 0.24 if a.brace > t else 0.06,
		"wits": clampf(0.16 - stat(a, D.REFLEXES) * 0.0015 + (0.09 if a.open > t else 0.0) + (0.09 if a.blind > t else 0.0) + a.fat * 0.0006, 0.08, 0.36)}


func gear_effect(a, p: String, k: String, e: Dictionary) -> float:
	var g = held(a, p)
	if k in ["jab", "kick", "elbow", "double"]:
		e.power = D.jround(100 * _made(a, k, null, p).force)
	if g == null or not (k in Arms.SWINGS or k in Arms.POINTS or k == "hook"):
		return 1.0
	var h: Dictionary = Arms.handling(g, k, stat(a, D.STRENGTH))
	e.spend = D.jround(e.spend * h.effort)
	e.use = D.jround(e.use * h.effort)
	e.effort = h.effort
	var time := 1.0
	if k == "hook":
		e.power = D.jround(e.power * h.force)
	else:
		# The muscles swing this very weapon. What arrives is the force of the blow.
		var made := _made(a, k, g, p)
		e.power = D.jround(100 * Arms.WEIGHTY[g.kind] * made.force)
		time = made.time * (1.7 if k == "thrust" else 1.0)
	e.power = D.jround(e.power * (0.9 if g.whole < 0.35 else 1.0))
	if cramped(a, p, k):
		e.power = D.jround(e.power * 0.7)
	return h.time if k == "hook" else time


const REACHING := ["grab", "single", "tackle", "catch"]


## How well a fighter grapples, from 0 to 1. Skill is what beats a weapon.
func grappling(a) -> float:
	if a.build == null:
		return 0.0
	return clampf(skill(a, "grapple") / 100.0 + (stat(a, D.GRIP) + stat(a, D.STRENGTH)) / 200.0, 0, 1)


## What getting hold of b costs a in chance. The arm a already holds is no threat.
func danger(a, b) -> int:
	if a.build == null:
		return 0    # Drills teach the hold, not the approach.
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
		sum += lerpf(minf(1, maxf(x.cut, x.blunt) / force), 1, m.get("seek", 0.0) if level else 0.0)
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
	if level and k in Arms.POINTS and rand() < (0.1 if level == 2 else 0.15) + (0.35 if locked() else 0.2 if by.flank >= FAR else 0.0) + m.get("seek", 0.0):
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
	if _third(behind):
		return _collide(b)
	if solid(behind):
		return "The back of the head strikes the " + _thing(behind) + "." + injury(b, "head", force, m)
	feet[_key(b)] = behind
	return ""


func _add(c: Dictionary, k: String, title: String, p: String, q: String, w: int, r: int, cost: int, base: int, v: float, group := "Strike") -> void:
	if (_only and k not in _only) or (_sought and c.resolving and k not in _sought):
		return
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
		var level: float = skill(c.a, "grapple" if hold else c.a.weap.get(m.p, "") if k != "elbow" else "") / 100.0 * (1.0 if hold else _knows(c.a, m.p))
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
		_feel(c, c.list[-1])
		c.list[-1].spend = D.jround(c.list[-1].spend * EFFORT)
		c.list[-1].use = D.jround(c.list[-1].use * EFFORT)


func injury(a, q: String, n: float, m: Dictionary) -> String:
	if m.k == "fall" and _fallen > 0:
		n = _fallen
	var before: float = a.pain
	var kind := Others.of(a)
	if kind.has("brittle") and m.k in ["smash", "blunt", "kick", "jab", "double", "elbow", "heavy", "stool", "fall"]:
		n *= kind.brittle
	var text := super.injury(a, q, n * (TEETH if m.k == "bite" and not q.contains("hand") else VIOLENCE), m)
	if q == "head" and m.k in D.IMPACTS and m.k in ["cut", "heavy", "stab", "thrust"] and a.wounds and a.wounds[-1].site == "skull" and a.get("brow", 0) == 0:
		a.brow = 1 if seq % 2 else -1
		text += " Blood runs into " + owner(a) + (" right" if a.brow > 0 else " left") + " eye."
	# Pain lags behind the damage, so more fights end with a body giving way.
	a.pain = D.jround(before + (a.pain - before) * PAIN * (0.4 if a.get("spirit", "") == "cold" else 1.0) * kind.get("pain", 1.0))
	return text


## Heart and lungs. The pulse climbs with effort, pain and lost blood, and a fast heart
## empties an open wound sooner. Air runs down through a punctured lung or at a
## racing pulse, and muscles short of it are weaker.
func _breathe(a, dt: int) -> void:
	var busy: bool = a.act != null and a.act.k not in ["rest", "guard", "plant"]
	var goal: float = 72 + a.fat * 0.75 + minf(100, a.pain) * 0.25 + (100 - a.blood) * 1.1 + (18 if busy else 0) + Nerve.PULSE * Nerve.shake(a) + (30 if a.get("spirit", "") == "panicked" else 0)
	a.pulse = lerpf(a.get("pulse", 80.0), minf(195, goal), 1 - exp(-dt / 60.0))
	var spent: float = lungs(a) * 0.045 + maxf(0, a.pulse - 150) * 0.0008 + (0.03 if a.tissue.neck.shock >= 3 else 0.0) + (0.04 if a.get("spirit", "") == "panicked" else 0.0)
	a.air = clampf(a.get("air", 100.0) + dt * (0.05 - spent), 15, 100)


## How fast wounds run, against an ordinary fighting pulse. Falling pressure slows them again.
func flow_of_blood(a) -> float:
	return clampf(a.get("pulse", 80.0) / 115 * (0.4 + 0.6 * a.blood / 100), 0.6, 1.4)


func loss(a) -> int:
	var sum := super.loss(a)
	return maxi(1, D.jround(sum * flow_of_blood(a) * Others.of(a).get("bleed", 1.0))) if sum > 0 else 0


## Holding on tires an arm at the same reduced rate.
func _tick_fighter(a, dt: int) -> void:
	var before: Dictionary = a.load.duplicate()
	var held_on = a.hold
	super._tick_fighter(a, dt)
	_breathe(a, dt)
	_endure(a)
	if a.act == null or a.act.group != "Strike" and a.act.group != "Grapple":
		a.load.ribs = maxf(0, a.load.get("ribs", 0.0) - dt * 0.12)
	for p in LIMBS:
		if a.load[p] > before[p] and is_same(a.hold, held_on):
			a.load[p] = lerpf(before[p], a.load[p], EFFORT)
		elif a.load[p] < before[p]:
			# Muscles recover at the same reduced rate, so a tired arm or leg stays tired.
			a.load[p] = lerpf(before[p], a.load[p], EFFORT)


## What time does not do to those who are not people.
func _endure(a) -> void:
	var kind := Others.of(a)
	if kind.get("tireless", false):
		a.fat = minf(a.fat, 5)
		a.air = 100.0
		a.pulse = 70.0
		for p in a.load:
			a.load[p] = minf(a.load[p], 10)
	if kind.get("eyeless", false):
		a.blind = 0


func sight(a) -> int:
	return 0 if Others.of(a).get("eyeless", false) else super.sight(a)


func out(a) -> String:
	var falls: int = Others.of(a).get("falls", 0)
	if falls and a.blackout == "" and (D.ARMS + D.LEGS).filter(func(p): return broken(a, p)).size() >= falls:
		return "in pieces"
	return super.out(a)


func _countered(a, b, m: Dictionary) -> bool:
	_flung = m.get("form", "") == "throw"
	if m.get("form", "") == "hidden" and b.counter != null and b.counter.number == m.n:
		b.counter = null
		_fooled = "The blade was not where it seemed. "
		return false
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
	if is_same(a, foe) and D.BASE_FORCE.has(k):
		wits.missed = true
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
	if _now.has("to") or k == "rush":
		return _slip(a)
	if D.BASE_FORCE.has(k) and k not in ["bite", "stool", "hook"] and k not in ENTRIES or k == "shove":
		_filmed(a, b, "shove" if k == "shove" else "swing", _now if _now.get("k", "") == k else {"k": k, "p": _swung}, false)
	elif k in ENTRIES:
		_filmed(a, b, "throw", {"k": k}, false)
	if k == "feint":
		return ("You do" if is_same(b, you) else foe_name() + " does") + " not take the bait."
	var text := super._missed(a, b, k)
	if _stray != "":
		text = text.replace("The move misses.", _stray).replace("The guard turns the blow aside.", _stray)
	text = _carried(a, b, k, text)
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
	var text := _fooled + _stray + super._hit(a, b, m)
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
		"wound":
			if b.wounds.size() > wounds:
				b.wounds[-1].bleed += 2
		"wrist":
			if hurt > 0 and b.act != null and b.act.group == "Strike":
				b.act = null
				b.next = t + 20
				text += " " + ("Your" if is_same(b, you) else foe_name() + "’s") + " blow never comes."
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
	text += _drive(a, b, m, k)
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
	_worked = true
	_met = _met or m.k == "plant"
	if m.has("to"):
		feet[_key(a)] += m.to
		_shift(a, m.to.normalized() * STEP)
		_quiet = true
		return ""
	match m.k:
		"trap":
			if rand() * 100 < let_go(b) + 20:
				return "The boot comes down." + _drop(b, m.q)
			b.open = t + D.jround(40 / REEL)
			return ("You are" if is_same(b, you) else foe_name() + " is") + " bent over a weapon that will not come up."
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
			_shift(a, _toward(a).normalized() * RUSH)
			feet[_key(a)] += _path(a)
			return "The gap closes."
		"rest":
			var wiped: bool = a.get("brow", 0) != 0
			a.brow = 0
			a.load.ribs = maxf(0, a.load.get("ribs", 0.0) - 40)
			return super._landed(a, b, m) + (" The blood is wiped away." if wiped else "")
		"shove":
			return _heave(a, b, m)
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
	_fallen = plunge(a, b, m) / FALL if m.k in ENTRIES else 0.0
	if m.k in ENTRIES:
		_filmed(a, b, "throw", m, true)
	var text := super._wrestle(a, b, m)
	_fallen = 0.0
	return text


## Joules a body has to lose when this throw puts it on the ground: its weight,
## how far it drops, and the pace of the two of them.
func plunge(a, b, m: Dictionary) -> float:
	var way := _toward(a).normalized() if not locked() else Vector2.ZERO
	var usual: float = Motion.throw(m.k, Motion.ordinary(), Motion.ordinary()).joules
	var made: float = thrown(a, b, m.k).joules
	var full: float = 78.0 * 9.8 * DROPS[m.k] * (clampf(made / usual, 0.6, 1.6) if usual > 0 and made > 0 else 1.0)
	return (full * sqrt(mass(b) / 78) + 0.5 * mass(a) * pow(SPEED * maxf(0, pace(a).dot(way)), 2)) * m.power / 100


## Joules of leverage on a joint. A strong, fresh limb holds some of it back.
func leverage(b, m: Dictionary) -> float:
	var fights: float = (1 + stat(b, D.STRENGTH) * 0.006 + stat(b, D.FLEXIBILITY) * 0.006) * (1 - 0.35 * b.load.get(m.q, 0.0) / 100)
	return work(m) * m.power / 100 / maxf(0.5, fights)


func _joint_injury(a, b, m: Dictionary) -> String:
	var x := m.duplicate()
	x.power = 100 * leverage(b, m) / JOINT / 3
	if Others.of(b).get("jointed", false):
		x.power = 1
		super._joint_injury(a, b, x)
		return "The joint keeps turning, all the way around, and nothing gives."
	return super._joint_injury(a, b, x)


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


# ── The second opponent ─────────────────────────────────────────
# They stand on a square of their own, walk around the others and strike when
# they reach you. Only the fighter you face can be hit or held.

func _tile(a) -> Vector2:
	return feet.flank if flank != null and is_same(a, flank) and feet.has("flank") else spot(a)


## Someone is knocked into the second opponent. It costs both of them time.
func _collide(x) -> String:
	flank.next += 25
	x.open = maxi(x.open, t + 40)
	return ("You run" if is_same(x, you) else foe_name() + " runs") + " into " + flank.name + "."


func _face_side(forced: bool) -> void:
	var here: Vector2 = feet.you
	var next: Vector2 = feet.get("flank", feet.foe)
	var left: Vector2 = feet.foe
	super._face_side(forced)
	feet = {"you": here, "foe": next, "way": (next - here).sign()}
	if not forced:
		feet.flank = left
	facing.you = (next - here).sign()
	facing.foe = -facing.you
	wits = Tactics.new_mind()
	_sync()


## Their turn: a step closer, or a blow if you are within reach.
func side_attack() -> void:
	var a = flank
	var at: Vector2 = feet.flank
	if grounded(a) or a.down:
		a.down = false
		a.next = t + 60
		return
	if _gap(at, feet.you) > 1:
		var open := AROUND.filter(func(v): return vacant(at + v) and _gap(at + v, feet.you) <= _gap(at, feet.you))
		if open:
			feet.flank = at + D.sorted_by(open, func(v): return (at + v).distance_to(feet.you), false)[0]
		a.next = t + (28 if a.harm["R leg"] + a.harm["L leg"] < 5 else 42)
		return
	var arms: Array = ARMS.filter(func(p): return ok(a, p))
	arms = arms.filter(func(p): return a.weap[p] != "") + arms.filter(func(p): return a.weap[p] == "")
	a.next = t + 82
	if arms.is_empty():
		return
	var p: String = arms[0]
	var weapon: String = a.weap[p]
	var m := _strike({"": "jab", "dagger": "stab", "mace": "blunt", "spear": "jab"}.get(weapon, "cut"), "", weapon)
	m.p = p
	m.q = "ribs" if rand() < 0.6 else "R arm"
	var e := exertion(a, m.k, p, 14)
	a.fat = minf(100, a.fat + e.spend * EFFORT)
	a.load[p] = minf(100, a.load[p] + e.use * EFFORT)
	m.power = e.power
	m.chance = 70
	m.control = clampi(72 - e.penalty - (14 if you.guard > t else 0) - (20 if a.blind > t else 0), 5, 95)
	var i := mini(int(rand() * 100), 99)
	var met: int = _tries(you, m)[0][i]
	var from: String = "from behind" if facing.you.normalized().dot((at - feet.you).normalized()) < -0.3 else "from the side"
	var text := "It " + Swings.astray(m.q, i) + "."
	if met and not you.tissue[Swings.site(met)].lost:
		if you.cover > t and shielded(you):
			you.shield = maxi(0, you.shield - 16)
			text = "Your shield catches the blow."
		else:
			var q := Swings.zone(met)
			m.landed = Swings.site(met)
			var way: String = "" if q == m.q else "It lands on your " + m.landed + ". "
			m.q = q
			# contact() asks who struck, and the focused opponent did not.
			var was = foe
			foe = flank
			var hit := contact(you, m, D.BASE_FORCE[m.k] * m.power / 100.0)
			foe = was
			text = way + hit.note + injury(you, q, hit.force, m)
	_log(a.name, a.name + " attacks you " + from + ".", text)


# ── The path of a blow ──────────────────────────────────────────
# Everything that used to change the odds now changes how well a blow is
# controlled, which is how far it strays from its mark. swings.gd then follows it
# across the target's body, and it lands on whatever it meets first.

## True for blows that travel. Bites and thrown stools still work on odds alone.
func _swings(m: Dictionary) -> bool:
	return m.group == "Strike" and D.BASE_FORCE.has(m.k) and m.k not in ["bite", "stool", "plant"] and m.chance < 100


## The arm someone has lifted for a heavy swing, after a "^", or nothing.
func lifted(b) -> String:
	return "^" + b.act.p if b.act != null and b.act.k in ["heavy", "smash"] and b.act.p in ARMS and not locked() and not b.down else ""


## The 100 ways this blow could go, and how many of them land on each part and spot.
func _tries(b, m: Dictionary) -> Array:
	var thick := 0 if m.k in Arms.EDGES or m.k in Arms.POINTS else 2 if m.k in Arms.SWINGS else 3
	var hand := 1 if m.p.begins_with("R") else -1
	var from := hand
	if m.k in Arms.SWINGS:
		var a = other(b)
		from = lies(a, m.p)
		if from == 0:
			from = hand
		if m.get("form", "") in ["disengage", "false"]:
			from = -from
	var guard: String = b.guard_arm if b.guard > t and not broken(b, b.guard_arm) else lifted(b)
	var kind: String = m.k if m.k in Arms.SWINGS else ""
	var stray: float = Swings.spread(m.control) * Swings.CARE.get(m.q, 1.0) * (Swings.EXACT if m.site != "" else 1.0)
	# A point goes where it looks, and nobody dodges much from inside a grip.
	stray *= (0.85 if m.k in Arms.POINTS else 1.0) * (0.75 if locked() else 1.0)
	stray = snappedf(stray, 0.5)
	var key := "%s %s %s %d %s %d %d %.1f" % [guard, m.q, m.site, thick, kind, from, hand, stray]
	var known = Swings.recall(key)
	if known == null:
		var map := Swings.body(guard, thick)
		var mark: Vector2 = Swings.AIMS[m.q] if m.site == "" else Swings.mark(m.site, guard)
		if guard != "" and m.site == "" and m.q in [guard.trim_prefix("^"), D.hand(guard.trim_prefix("^"))]:
			mark = Swings.mark(D.full(guard.trim_prefix("^")).get_slice(" ", 0) + (" palm" if m.q.contains("hand") else " forearm"), guard)
		known = Swings.remember(key, Swings.tries(map, mark, Swings.path(kind, from, m.q), stray, hand))
	return known


## How many of 100 land on each part and each spot, and on anything at all.
func _shares(b, m: Dictionary) -> Dictionary:
	var known := _tries(b, m)
	var out: Dictionary = known[1]
	for x in known[2]:
		if b.tissue[x].lost:
			if is_same(out, known[1]):
				out = out.duplicate()
			out.all -= known[1][x]
			out[Swings.part_of(x)] -= known[1][x]
	return out


## Other parts this blow may land on, most likely first: [[name, chance], ...].
func elsewhere(m: Dictionary) -> Array:
	if not m.has("control"):
		return []
	var shares := _shares(foe if m.get("by", "you") == "you" else you, m)
	var out := []
	for q in D.PARTS:
		var n: int = shares.get(q, 0) - (m.chance if q == m.q and m.site != "" else 0)
		if n > 0 and (q != m.q or m.site != ""):
			out.append([D.region_name(q), n])
	return D.sorted_by(out, func(x): return x[1], true)


func _lands(a, b, m: Dictionary, valid: Dictionary) -> bool:
	if not valid.has("control"):
		return super._lands(a, b, m, valid)
	var i := mini(int(rand() * 100), 99)
	var tries: PackedByteArray = _tries(b, valid)[0]
	var met := tries[i]
	var mine := is_same(a, you)
	if met == 0 or b.tissue[Swings.site(met)].lost:
		_stray = "It " + Swings.astray(m.q, i) + "."
		return false
	var spot_: String = Swings.site(met)
	var q := Swings.zone(met)
	m.landed = spot_
	if q == m.q and (m.site == "" or m.site == spot_):
		return true
	# Off the mark, only part of the weapon follows it in.
	m.power = D.jround(m.power * (0.7 if q != m.q else 0.85))
	if q in ARMS or q.contains("hand"):
		_stray = D.cap(owner(b)) + " " + spot_ + " is in the way. " if q != m.q else "It lands on the " + spot_ + ". "
	else:
		_stray = "It lands on " + owner(b) + " " + spot_ + " instead. "
	m.q = q
	m.site = ""
	return true


# ── Bodies in motion ────────────────────────────────────────────
# A fighter carries pace from one action to the next. It adds to blows, resists
# turning back, and carries a miss on past its target. steady() is what holds
# them up against it: strength, weight, two good legs and dry ground.

## Which way a's weight is still going, and how fast, at a given tick.
func pace(a, at := -1) -> Vector2:
	var since: int = (t if at < 0 else at) - a.get("go_at", 0)
	return a.get("go", Vector2.ZERO) * clampf(1 - since / COAST, 0, 1)


func _shift(a, v: Vector2) -> void:
	a.go = (pace(a) + v).limit_length(2)
	a.go_at = t


func steady(a) -> float:
	var n: float = 1 + (stat(a, D.STRENGTH) + stat(a, D.COORDINATION)) * 0.004 + (mass(a) - 78) * 0.005
	n *= 0.72 if limp(a) != 0 else 1.0
	n *= 0.75 if slick(spot(a)) else 1.0
	n *= 1 - 0.25 * (_worn(a, "ribs") + _worn(a, "legs")) / 2
	return maxf(0.35, n * (1.3 if a.brace > t else 1.0) * (1.6 if a.get("spirit", "") == "stubborn" else 1.0))


## The side of the worse leg: 1 right, -1 left, 0 when both still carry weight.
func limp(a) -> int:
	var right: float = a.harm["R leg"] + 20 * int(broken(a, "R leg"))
	var left: float = a.harm["L leg"] + 20 * int(broken(a, "L leg"))
	return 0 if maxf(right, left) < 5 else 1 if right >= left else -1


## The side where a sees nothing: a lost eye, or blood running into one.
func blind_side(a) -> int:
	if Others.of(a).get("eyeless", false):
		return 0
	var right := damaged(a, "right eye")
	var left := damaged(a, "left eye")
	return 1 if right and not left else -1 if left and not right else a.get("brow", 0)


func slick(p: Vector2) -> bool:
	var pool := 0.0
	for a in [you, foe]:
		for x in a.marks:
			if x.x == p.x and x.y == p.y:
				pool += x.size
	return pool >= 0.9


## Pace, a bad leg and what is underfoot, for one step in direction v.
func _stride(a, m: Dictionary, v: Vector2) -> void:
	var with: float = pace(a).dot(v.normalized())
	var w: float = m.w * clampf(1 - 0.15 * with, 0.8, 1.35)
	var bad := limp(a)
	if bad != 0 and signf(facing[_key(a)].cross(v)) == bad:
		w *= 1.35
		m.lame = true
	m.score -= (w - m.w) * 0.095
	m.w = maxi(1, D.jround(w))
	var to: Vector2 = spot(a) + v
	var risk := 0.0
	if slick(to):
		m.under = "blood"
		risk = 14
	elif dropped.has(to):
		m.under = floor_items[dropped.find(to)]
		risk = 7
	if risk > 0:
		m.chance = 100 - clampi(D.jround((risk + 9 * pace(a).length() + (8 if m.k == "rush" else 0)) / steady(a)), 3, 45)
		m.score -= (100 - m.chance) * 0.4


## The foot goes anyway, but not under control.
func _slip(a) -> String:
	var fast: bool = pace(a).length() > 0.8 or _now.k == "rush"
	feet[_key(a)] += _now.to if _now.has("to") else _path(a)
	var mine := is_same(a, you)
	var under: String = _now.get("under", "blood")
	var text := ("Your boot slides in the blood." if mine else foe_name() + "’s boot slides in the blood.") if under == "blood" \
		else ("Your foot turns on the " if mine else foe_name() + "’s foot turns on the ") + under + "."
	a.go = Vector2.ZERO
	if fast or rand() < 0.3:
		a.down = true
		a.guard = 0
		return text + (" You go down." if mine else " " + foe_name() + " goes down.")
	a.open = maxi(a.open, t + 50)
	return text


## Where a miss leaves a: squares carried past the target, and what it took to stop.
func overreach(a, k: String, p: String) -> Dictionary:
	var along: float = SPEED * maxf(0, pace(a).dot(facing[_key(a)].normalized()))
	if not (k in Arms.SWINGS or k in Arms.POINTS or Motion.BEHIND.has(k)):
		var x := Motion.knock(body(a), 0.45 * mass(a) * along + 35, Skeleton.CHEST)
		return {"moved": x.moved, "steps": x.steps, "down": x.down, "settle": x.settle}
	return Motion.miss(k, held(a, p) if p in ARMS else null, body(a, p), along)


func carry(a, k: String, p: String) -> float:
	return maxf(0, overreach(a, k, p).moved) / Motion.SQUARE


## Where a blow that missed goes instead.
func _carried(a, b, k: String, text: String) -> String:
	if not (D.BASE_FORCE.has(k) or k in ENTRIES or k == "shove") or k == "plant" or k == "sacrifice":
		return text
	var mine := is_same(a, you)
	var g = held(a, _swung) if _swung in ARMS else null
	if g != null and k in Arms.SWINGS and not locked():
		var way := _toward(a)
		for v in [Vector2(-way.y, way.x), Vector2(way.y, -way.x), way * 2]:
			var at: Vector2 = spot(a) + v
			if solid(at) and rand() < 0.6:
				a.open = 0
				var what: String = a.weap[_swung]
				if at in posts and k in Arms.EDGES:
					a.next += 24
					return D.cap(owner(a)) + " " + what + " misses and bites into the post. It has to be pulled free."
				a.next += 8
				return D.cap(owner(a)) + " " + what + " misses and rings off the " + _thing(at) + ". " + _wear(a, _swung, 3.0, 0.6).strip_edges()
	var went := overreach(a, k, _swung)
	var far := maxf(0, went.moved) / Motion.SQUARE
	if k in ["heavy", "smash", "shove", "kick"]:
		# The original rules always cost the same. Here it is the weight that decides.
		a.open = t + D.jround(TICKS * clampf(went.settle, 0.2, 1.6)) if went.steps else 0
		if not went.steps:
			text = text.get_slice(" The miss leaves", 0)
	if (far < STUMBLE and not went.down) or locked() or a.down or grounded(a) or top_fighter != null:
		return text
	if went.down:
		text = text.get_slice(" The miss leaves", 0) + " " + _stumble(a, facing[_key(a)])
		return text + " " + _floored(a)
	return text.get_slice(" The miss leaves", 0) + " " + _stumble(a, facing[_key(a)])


func _stumble(a, way: Vector2) -> String:
	var mine := is_same(a, you)
	var i := AROUND.find(way.sign())
	a.open = maxi(a.open, t + 70)
	a.go = Vector2.ZERO
	var ahead: Vector2 = spot(a) + way
	if _third(ahead):
		return _collide(a)
	if solid(ahead):
		return ("Your weight carries you into the " if mine else foe_name() + "’s weight carries them into the ") + _thing(ahead) + ". " \
			+ injury(a, ["R arm", "L arm"][seq % 2], 0.5, _strike("fall", ["right", "left"][seq % 2] + " shoulder"))
	for j in [0, 1, 7] if seq % 2 else [0, 7, 1]:
		var to: Vector2 = spot(a) + AROUND[(i + j) % 8]
		if vacant(to):
			feet[_key(a)] = to
			return ("Your own weight drags you" if mine else foe_name() + "’s own weight drags them") + (" forward." if j == 0 else " past " + ("them." if mine else "you."))
	return ("You stumble" if mine else foe_name() + " stumbles") + " to a stop."


## What a throw does to these two bodies as they stand and move at a given tick.
func thrown(a, b, k: String, at := -1) -> Dictionary:
	var way := _toward(a).normalized()
	var y := body(b).duplicate()
	y.low = 0.06    # What bracing does for the odds is counted with the hold.
	return Motion.throw(k, body(a), y, -SPEED * pace(b, at).dot(way), maxf(0, SPEED * pace(a, at).dot(way)))


## Keeps the last exchange, so it can be watched from the side.
func _filmed(a, b, how: String, m: Dictionary, hit: bool, push := 0.0, where := Skeleton.CHEST) -> void:
	var p: String = m.get("p", "")
	film = {"how": how, "k": m.k, "tool": held(a, p) if p in ARMS and m.k not in ["jab", "elbow", "double"] else null, "a": body(a, p), "b": body(b), "push": push, "where": where, "hit": hit,
		"mine": is_same(a, you), "other": held(b, main_arm(b)) != null, "t": t}


## What a push does to b, in kilogram meters a second along the way a faces.
func pushed(a, b, push: float, at := Skeleton.CHEST) -> Dictionary:
	return Motion.knock(body(b), push, at, SPEED * pace(b).dot(_toward(a).normalized()))


func _shoving(a, power: float) -> float:
	return SHOVE * power / 100 + 0.35 * mass(a) * SPEED * maxf(0, pace(a).dot(_toward(a).normalized()))


## How many squares a shove moves them.
func shove_force(a, b, power: float) -> float:
	var x := pushed(a, b, _shoving(a, power))
	return maxf(x.moved / Motion.SQUARE, 1.0 if x.down else 0.0)


func _heave(a, b, m: Dictionary) -> String:
	_filmed(a, b, "shove", m, true, _shoving(a, m.power))
	var x := pushed(a, b, _shoving(a, m.power))
	b.open = t + D.jround(clampf(x.settle, 0.2, 1.4) * TICKS)
	var far := roundi(x.moved / Motion.SQUARE)
	if far < 1 and not x.down:
		return ("You barely give" if is_same(b, you) else foe_name() + " barely gives") + " ground."
	var way := _toward(a)
	var slam := _push(a, b, 3 * mini(m.power, 100) / 100.0, m)
	if slam != "":
		return slam
	_shift(b, way.normalized() * 0.8)
	if _third(spot(b)):
		return ""
	if x.down:
		return _floored(b)
	if far >= 2 and vacant(spot(b) + way):
		feet[_key(b)] += way
		return ("You are" if is_same(b, you) else foe_name() + " is") + " thrown back two squares."
	return ("You take " if is_same(b, you) else foe_name() + " takes ") + (["a step", "two steps"][x.steps - 1] if x.steps in [1, 2] else "several steps") + " back to stay up." if x.steps else "Boots skid across the ground."


## Their feet could not keep up with their weight.
func _floored(b) -> String:
	if out(b) != "" or b.down or grounded(b):
		return ""
	b.down = true
	b.guard = 0
	b.go = Vector2.ZERO
	return ("Your feet cannot catch up with your weight. You go" if is_same(b, you) else foe_name() + "’s feet cannot catch up with their weight. They go") + " down."


## Heavy blows move whoever they land on.
func _drive(a, b, m: Dictionary, k: String) -> String:
	if k in ["stool", "bite", "elbow"] or locked() or b.down or top_fighter != null or apart() > 2 or out(b) != "":
		return ""
	var energy: float = blow({"k": k, "power": m.power}) * _momentum(b, k)
	var g = held(a, m.p) if m.get("weapon", "") != "" else null
	# The arm and body behind a weapon come in with it. An edge spends some of that cutting.
	var push: float = FOLLOWS * impulse(energy, g) * (0.7 if m.k in Arms.EDGES or m.k in Arms.POINTS else 1.0) if g != null else sqrt(2 * energy * (30 if k == "kick" else 14))
	var where: int = Skeleton.HEAD if m.q == "head" else Skeleton.R_KNEE if m.q == "R leg" else Skeleton.L_KNEE if m.q == "L leg" else Skeleton.CHEST
	_filmed(a, b, "swing", m, true, push, where)
	var x := pushed(a, b, push, where)
	if roundi(x.moved / Motion.SQUARE) < 1 and not x.down:
		if x.steps:
			b.open = maxi(b.open, t + D.jround(x.settle * TICKS * 0.5))
		return ""
	var way := _toward(a)
	var behind: Vector2 = spot(b) + way
	if solid(behind):
		return (" You are" if is_same(b, you) else " " + foe_name() + " is") + " driven against the " + _thing(behind) + ". " + injury(b, "ribs", push / 220, _strike("fall", "right ribs"))
	if x.down:
		return " " + _floored(b)
	if behind == spot(a):
		return ""
	if _third(behind):
		return " " + _collide(b)
	feet[_key(b)] = behind
	_shift(b, way.normalized() * STEP)
	return (" The blow drives you" if is_same(b, you) else " The blow drives " + foe_name()) + " back."


## Two moving bodies meet harder than two still ones.
func _momentum(b, k: String) -> float:
	var n := super._momentum(b, k)
	if k not in ["plant", "thrust", "cut", "heavy", "smash", "blunt", "stab", "jab", "kick"]:
		return n
	var a = other(b)
	var way := _toward(a).normalized()
	var closing: float = pace(a).dot(way) - (0.0 if n != 1 else pace(b).dot(way))
	if absf(closing) < 0.4:
		return n
	var body: float = signf(closing) * COUPLED * 0.5 * mass(a) * pow(SPEED * closing, 2)
	return n * clampf(1 + body / blow({"k": k, "power": 100}), 0.75, 1.5)


func _splinter(b) -> void:
	var by := AROUND.filter(func(v): return vacant(spot(b) + v))
	floor_items.append(LEG)
	loose.append(Arms.make(LEG, {"metal": 4}))
	dropped.append(spot(b) + (by[seq % by.size()] if by else Vector2.ZERO))


# ── One energy budget ───────────────────────────────────────────

## Joules a blow carries when it lands, before the pace of the body behind it.
static func blow(m: Dictionary) -> float:
	return JOULES * D.BASE_FORCE.get(m.get("plain", m.k), 0.0) * m.power / 100


## Joules the whole body spends on a move. Fatigue follows this.
static func work(m: Dictionary) -> float:
	return WORK * m.c * m.get("effort", 1.0)


## The most power a blow can have on the work that went into it.
static func _limit(m: Dictionary) -> int:
	return int(100 * work(m) * (1 - WASTE) / (JOULES * D.BASE_FORCE.get(m.k, 1.0)))


## Momentum of a weapon carrying this much energy. Heavy heads carry more of it.
static func impulse(energy: float, g: Dictionary) -> float:
	return sqrt(2 * energy * g.turn / pow(g.cm / 100.0, 2))


## What the torso and each leg do for every unit of work the striking limb does.
static func muscles(m: Dictionary) -> Array:
	if m.k in Arms.SWINGS:
		return [0.9, 0.35]
	if m.k in ENTRIES or m.k in ["shove", "escape", "roll", "bridge", "rise", "shrimp"]:
		return [0.9, 0.5]
	if m.k == "kick" or m.k == "elbow":
		return [0.6, 0.3]
	if m.group == "Strike" and m.k != "bite":
		return [0.5, 0.3]
	return [0.4, 0.0] if m.group == "Grapple" else [0.1, 0.4] if m.k == "rush" else [0.0, 0.0]


## How worn out the torso or the legs are, from 0 to 1. A little tiredness costs nothing.
func _worn(a, part: String) -> float:
	var n: float = a.load.get("ribs", 0.0) if part == "ribs" else (a.load["R leg"] + a.load["L leg"]) / 2
	return clampf((n - 25) / 75, 0, 1)


## A swing starts in the legs and turns through the torso. When those are spent
## there is less to put into it, however fresh the arm.
func _labor(a, m: Dictionary) -> void:
	if m.group != "Strike" or m.k in ["feint", "bite"]:
		return
	var share := muscles(m)
	m.worn = 0.35 * (share[0] / 0.9 * _worn(a, "ribs") + share[1] / 0.35 * _worn(a, "legs"))
	m.power = mini(maxi(10, m.power), _limit(m))


func _tire(a, m: Dictionary) -> void:
	var share := muscles(m)
	a.load.ribs = minf(100, a.load.get("ribs", 0.0) + m.use * share[0])
	for p in LEGS:
		if p != m.p:
			a.load[p] = minf(100, a.load[p] + m.use * share[1])


func effort_text(m: Dictionary) -> String:
	if m.k == "rest":
		return "Recover up to 32 body fatigue and 40 from each limb and the torso"
	var text := super.effort_text(m)
	var share := muscles(m)
	if text == "" or m.p == "":
		return text
	if share[0] > 0:
		text += " · Torso +%d" % D.jround(m.use * share[0])
	if share[1] > 0:
		text += (" · Other leg +%d" if m.p in LEGS else " · Each leg +%d") % D.jround(m.use * share[1])
	if DROPS.has(m.k):
		return text + "\nThey come down with about %d joules" % D.jround(plunge(you, foe, m))
	if m.k in LOCKS:
		return text + "\nAbout %d joules on the joint. It takes %d to tear a fresh one" % [D.jround(leverage(foe, m)), D.jround(2.15 * JOINT)]
	if m.group == "Strike" and m.k not in ["feint", "bite"]:
		text += "\nYou put in %d joules and %d go into the blow" % [D.jround(work(m)), D.jround(blow(m))]
		if m.get("worn", 0.0) >= 0.05:
			text += ". A tired torso and legs hold it back"
	return text


# ── Where the weapon is ─────────────────────────────────────────
# A swing ends on the other side from where it began. The next one is quick from
# there and slow if the weapon has to come back first. 1 is the holder's right.

func lies(a, p: String) -> int:
	var x: Dictionary = a.get("line", {})
	return x.at if x.get("p", "") == p and a.weap.get(p, "") != "" and t - x.t <= SWUNG else 0


## The side of the attacker a target is on. Opponents face each other, so it flips.
static func _side_of(q: String) -> int:
	return -1 if q.begins_with("R ") else 1 if q.begins_with("L ") else 0


## Time a swing takes from where the weapon is now, against a swing from rest.
func flow(a, p: String, q: String) -> float:
	var at := lies(a, p)
	var to := _side_of(q)
	if at == 0:
		return 1 - 0.07 * to * (1 if p == "R arm" else -1)
	return 0.9 if to == 0 else 0.8 if to == at else 1.2


## Chance for or against a blow at q, from where b's weapon has ended up.
func open_side(b, q: String) -> int:
	for p in ARMS:
		var at := lies(b, p)
		if at != 0 and _side_of(q) != 0 and ok(b, p):
			return 8 if at == _side_of(q) else -6
	return 0


## After an action: the weapon ends somewhere, and sore ribs complain.
func _settle(a, m: Dictionary) -> void:
	if m.k in Arms.SWINGS and m.p in ARMS:
		var from := lies(a, m.p)
		if from == 0:
			from = _side_of(m.q)
		if from == 0:
			from = 1 if m.p == "R arm" else -1
		a.line = {"p": m.p, "at": -from, "t": maxi(t, a.next - 12)}
	elif m.k in ["guard", "parry", "rest", "stab", "thrust", "plant"]:
		a.line = {}
	if sore(a, m) and out(a) == "":
		a.pain = mini(100, int(a.pain) + 3)
		if entries_log:
			entries_log[-1].text += (" Your" if is_same(a, you) else " " + foe_name() + "’s") + " hurt ribs catch with the effort."


func sore(a, m: Dictionary) -> bool:
	return a.harm.ribs >= 5 and (m.k in ["heavy", "smash", "shove"] or m.k in ENTRIES)


## How hard a blow is to stop, against what is there to stop it.
func outweighed(a, p: String, z: Dictionary) -> int:
	var own = held(a, p)
	var theirs = held(other(a), z.p)
	if own == null or theirs == null or z.k not in Arms.SWINGS:
		return 0
	# The arm behind a swing comes in with it. How far that drives the parry back is what counts.
	var back := Motion.give(body(a, p) if p == "R arm" else _flipped(body(a, p)), own, impulse(blow(z), theirs) * 1.5)
	return clampi(D.jround((back - 0.2) * 90), 0, 40)


## The left arm does the work of the right.
static func _flipped(x: Dictionary) -> Dictionary:
	return x.merged({"s": [x.s[0], x.s[1], x.s[1], x.s[3], x.s[4]]}, true)


## Everything above, applied to one move.
func _feel(c: Dictionary, m: Dictionary) -> void:
	var a = c.a
	var b = c.b
	var own := Others.of(a)
	if own.has("slow"):
		m.w = D.jround(m.w * own.slow)
		m.r = D.jround(m.r * own.slow)
	var lands: int = t if c.resolving else t + m.w
	var change := 0
	if dark and m.chance < 100 and m.group in ["Strike", "Grapple"] and not locked() and not Others.hears(a):
		m.dark = Others.DARK
		change -= m.dark
	if m.k in LOCKS and Others.of(b).get("jointed", false):
		m.score *= 0.1
	if m.group == "Strike" and m.k in Arms.SWINGS and m.p in ARMS:
		m.flow = flow(a, m.p, m.q)
		var w: int = maxi(1, D.jround(m.w * m.flow))
		m.score -= (w - m.w) * 0.095 + (m.flow - 1) * 25
		m.w = w
	_labor(a, m)
	if off_hand(a, m):
		m.off = true
		var cost: Array = OFF_ARMED if a.weap.get(m.p, "") != "" else OFF_EMPTY
		var w: int = maxi(1, D.jround(m.w * cost[1]))
		var r: int = D.jround(m.r * cost[1])
		m.score -= (w - m.w + r - m.r) * 0.095
		m.w = w
		m.r = r
		m.power = D.jround(m.power * cost[2])
		m.score *= 0.35 + 0.65 * cost[2]
		change += cost[0]
	elif m.k == "swap":
		# Only worth it toward the good hand, or when that hand is spent.
		m.score += 30 if m.q == main_arm(a) else -30 if a.load[main_arm(a)] < 85 else 0
	elif m.k == "take" and m.p == off_arm(a) and ok(a, main_arm(a)):
		m.score *= 0.5
	if m.group == "Strike" and m.chance < 100:
		m.side = open_side(b, m.q)
		change += m.side - (5 if a.get("brow", 0) != 0 else 0)
	if m.k in PULLS or m.k in PUSHES:
		var toward: float = pace(b, lands).dot(_toward(a).normalized())
		if m.k in ENTRIES:
			var tried := thrown(a, b, m.k, lands)
			m.share = tried.share
			m.tilt = clampi(D.jround((m.chance + change) * (clampf((tried.share + 0.2) / (Motion.throw(m.k, Motion.ordinary(), Motion.ordinary()).share + 0.2), 0.3, 1.5) - 1)), -45, 30)
		else:
			m.tilt = clampi(D.jround(14 * (toward if m.k in PUSHES else -toward)), -14, 14)
		change += m.tilt
	if m.k in ["hip", "shoulder", "sacrifice"]:
		# Their whole weight has to come off the ground.
		var lift: float = mass(b) / 78
		m.spend = D.jround(m.spend * lift)
		m.use = D.jround(m.use * lift)
	if m.k in ["parry", "evade"]:
		m.rushed = D.jround(10 * pace(a, lands).length())
		change -= m.rushed
		if m.k == "parry" and Others.of(b).get("jointed", false):
			m.odd = Others.ODD
			change -= m.odd
		if m.k == "parry" and b.act != null:
			m.outweighed = outweighed(a, m.p, b.act)
			change -= m.outweighed
	if change != 0 and m.chance < 100:
		var old: int = m.chance
		m.chance = clampi(old + change, mini(old, 5), 95)
		m.score *= float(m.chance) / maxi(1, old)


func _weapon_moves(c: Dictionary, w: String, p: String, q: String, base: int, free: Array) -> void:
	if w != LEG or d < 1:
		super._weapon_moves(c, w, p, q, base, free)
		return
	for x in [["blunt", 32, 24, 17, -2, 50], ["smash", 52, 36, 27, -12, 68]]:
		_add(c, x[0], p[0] + " " + w + " " + x[0] + " " + q, p, q, x[1], x[2], x[3], base + x[4], x[5])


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
		if m.form == "trap":
			return "step on " + (foe_name() + "’s" if is_same(a, you) else "your") + " lowered weapon"
		if m.form == "hilt":
			var them_ := foe_name() + "’s" if is_same(a, you) else "your"
			return "swing " + ("your" if is_same(a, you) else "their") + " sabre hilt first at " + them_ + " " + (m.site if m.site != "" else D.region_name(m.q))
		var words := Fencing.phrase(m.form, phrase(a, plain))
		return words.replace(" dagger", " sabre") if m.form in ["half", "gap"] and a.weap.get(m.p, "") == "sabre" else words
	var mine := is_same(a, you)
	var them := foe_name() if mine else "you"
	if m.has("to"):
		if m.get("point", false):
			return "step " + (NAMES[m.to] if mine else "back") + " behind the point"
		if mine:
			return "step " + NAMES[m.to]
		return {"close": "step toward you", "back": "step back", "around": "step around you"}[m.k]
	if a.weap.get(m.p, "") == LEG and m.k in ["blunt", "smash"]:
		return super.phrase(a, m).replace(" mace", " " + LEG)
	match m.k:
		"rush": return "rush at " + them
		"plant": return "brace " + ("your" if mine else "their") + " spear"
		"shove": return "push " + them + " off with the shaft" if m.get("shaft", false) else "slam " + them + " into the " + _behind(a) if m.title.begins_with("Slam") else "shove " + them + " back"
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
