extends RefCounted
## One life on the road, from the first question to the written ending.
## A run is a plain dictionary, and every function here takes it. tales.gd holds the
## stories, this file holds the rules, and nothing in it draws.
##
## run.phase says what the player is looking at:
##   open   a question          road   the map, choosing the next stop
##   event  a stop and options  after  what came of it
##   town   days to spend       fight  a bout in progress
##   mark   harden or open      close  the last choice
##   over   the written life

const D = preload("res://scripts/data.gd")
const T = preload("res://scripts/tales.gd")
const Arms = preload("res://scripts/arms.gd")
const Career = preload("res://scripts/career.gd")
const Rivals = preload("res://scripts/rivals.gd")
const Fencing = preload("res://scripts/fencing.gd")
const Scars = preload("res://scripts/scars.gd")
const Nerve = preload("res://scripts/nerve.gd")
const Others = preload("res://scripts/others.gd")

const STOPS := 8
## What each column can hold. The last entry repeats when there is a third path.
const KINDS := [["fight", "people", "people"], ["fight", "fight", "fight"], ["town", "people", "fight"], ["fight", "fight", "fight"],
	["town", "people", "people"], ["fight", "fight", "fight"], ["town", "people", "people"], ["end"]]
## How likely each column is to hold something that is not a town, a fight or people,
## and how much your motive has to do with it.
const WRONG := [0.0, 0.0, 0.3, 0.4, 0.5, 0.6, 0.7, 0.0]
const PULL := {"truth": 2.0, "save": 1.0, "best": 0.7, "revenge": 0.7}
const DREAD := 14          ## Nerve it takes to fight what is not a person.
const TOUGHER := 5         ## Pain tolerance from hardening, or reflexes from opening.
const LESSONS := 0.2       ## More learned from a fight for each time opened.
const NUMB := 3            ## Hardened this often, you no longer know what you wanted.
const STEP := [0, 0, 1, 2, 2, 3, 3, 4]   ## How good the people are there, as a bout of the arena.
const TOWN_DAYS := 4
const CLUES := 2           ## What you must know for the other way in.
const SLOW := 4            ## Days lost for each step the last opponent gains.
const ROLES := ["teacher", "shadow", "target", "loved", "spared", "grudge"]
const WORN := 7            ## Taken from one rating when you are left for dead.
const LEAST := 25          ## Nobody sets out with less nerve than this.
const CALM := 30           ## Nerve from a day of rest in a town,
const WALK := 5            ## from a day on the road,
const WIN := 10            ## and from a win.
const CLOSER := 8          ## For learning about the one at the end.
## What some things you do to others do to you.
const FELT := {"sold": -20, "looted": -12, "walked": -10, "settled": 20, "loyal": 10, "child": 8, "thanked": 10, "forgiven": 15}


# ── The opening ─────────────────────────────────────────────────

static func begin(seed_ := randi()) -> Dictionary:
	var run := {"seed": seed_, "drawn": 0, "phase": "open", "picks": [], "offers": [], "c": null, "cast": {}, "facts": [], "life": [],
		"map": [], "at": -1, "row": 0, "used": [], "shown": [], "event": "", "foes": {}, "option": {}, "foe": "", "news": [], "after": "",
		"clue": 0, "late": 0, "won": 0, "fights": 0, "down": 0, "names": [], "wounds": [], "nerve": 80, "hard": 0, "open": 0, "mark": false, "end": "", "stayed": false}
	for table in [T.ORIGINS, T.TEACHERS, T.WRONGS, T.MOTIVES]:
		run.offers.append(_deal(run, table.keys(), 3))
	for role in ["you", "teacher", "shadow", "target", "loved"]:
		run.cast[role] = {"name": _name(run), "state": "alive"}
	run.reasons = {}
	for id in T.MOTIVES:
		run.reasons[id] = _pick(run, T.MOTIVES[id].reasons)
	run.hand = int(_roll(run) < 0.15)
	return run


## Every draw has its own generator, so a run can be told again from its seed and choices.
static func _roll(run: Dictionary) -> float:
	var random := RandomNumberGenerator.new()
	random.seed = hash([run.seed, run.drawn])
	run.drawn += 1
	return random.randf()


static func _pick(run: Dictionary, list: Array):
	return list[mini(int(_roll(run) * list.size()), list.size() - 1)]


static func _deal(run: Dictionary, list: Array, n: int) -> Array:
	var left := list.duplicate()
	var out := []
	while out.size() < n and left:
		out.append(_pick(run, left))
		left.erase(out[-1])
	return out


static func _name(run: Dictionary) -> String:
	var found: String = _pick(run, Rivals.NAMES.filter(func(x): return x not in run.names))
	run.names.append(found)
	return found


static func table(q: int) -> Dictionary:
	return [T.ORIGINS, T.TEACHERS, T.WRONGS, T.MOTIVES][q]


static func answer(run: Dictionary, id: String) -> void:
	run.picks.append(id)
	if run.picks.size() < 4:
		return
	var origin: Dictionary = T.ORIGINS[run.picks[0]]
	var teacher: Dictionary = T.TEACHERS[run.picks[1]]
	var c := Career.create(origin.frame, teacher.weapon, [], {}, run.hand)
	c.coins = 20
	c.days = 0
	c.seed = hash([run.seed, "smith"])
	run.c = c
	run.cast.teacher.weapon = teacher.weapon
	run.cast.shadow.weapon = T.WRONGS[run.picks[2]].weapon
	run.cast.target.weapon = _pick(run, ["sabre", "spear", "hatchet", "mace"])
	if run.picks[3] == "truth":
		run.cast.target.kind = _pick(run, Others.KINDS.keys())
		run.cast.target.weapon = _pick(run, Others.KINDS[run.cast.target.kind].with)
	if run.picks[3] != "save":
		run.cast.erase("loved")
	for q in 4:
		apply(run, table(q)[run.picks[q]].gives)
	run.life = ["{you}, " + origin.life + ".", teacher.life, T.WRONGS[run.picks[2]].life, motive(run).life, _pick(run, T.OPENERS) + "."].map(func(x): return say(run, x))
	run.map = _draw_map(run)
	run.news = []
	run.nerve = clampi(80 + roundi((c.body[D.PAIN_TOLERANCE] - 50) * 0.4), 60, 100)
	_reveal(run)
	run.phase = "road"


static func motive(run: Dictionary) -> Dictionary:
	return T.MOTIVES[run.picks[3]]


# ── Words ───────────────────────────────────────────────────────

## Fills in the names. Twice, since some of what goes in has braces of its own.
static func say(run: Dictionary, words: String) -> String:
	var fill := {"foe": run.foe}
	for role in run.cast:
		fill[role] = run.cast[role].name
	if run.picks.size() > 0:
		fill.kin = T.ORIGINS[run.picks[0]].kin
	if run.picks.size() > 2:
		for key in ["meet", "right", "sore"]:
			fill[key] = T.WRONGS[run.picks[2]][key]
	if run.picks.size() > 3:
		fill.reason = run.reasons[run.picks[3]]
	if run.c != null:
		fill.weapon = D.WEAPONS[run.c.weapon][0].to_lower()
	return words.format(fill).format(fill)


## The same while the question is still open, for the motive being read.
static func reason(run: Dictionary, id: String) -> String:
	var why: String = run.reasons[id]
	return say(run, "{target} " + (why.replace("their father", "your father").replace("their village", "your village").replace("a friend", "your friend") if id == "revenge" else why) + ".")


## What a change does, in words, without doing it.
static func gains(run: Dictionary, x: Dictionary) -> Array:
	var out := []
	var sign_ := func(n: int) -> String: return ("+" if n > 0 else "") + str(n)
	for k in x.get("body", {}):
		out.append(D.FIELDS[k] + " " + sign_.call(x.body[k]))
	if x.has("origin"):
		out.append(D.FIELDS[T.ORIGINS[run.picks[0]].gives.body.keys()[0]] + " " + sign_.call(x.origin))
	if x.has("skill"):
		out.append((Fencing.title(run.c.weapon) if run.c != null else "Weapon") + " skill " + sign_.call(x.skill))
	if x.has("grapple"):
		out.append("Grappling skill " + sign_.call(x.grapple))
	if x.has("coins"):
		out.append(sign_.call(x.coins) + " silver")
	if x.has("armor"):
		out.append(D.SUITS[x.armor])
	if x.has("shield"):
		out.append("Round shield")
	if x.has("heirloom"):
		out.append("A finer weapon")
	if x.has("clue"):
		out.append("Learn about " + run.cast.target.name)
	if x.has("late"):
		out.append("Takes " + str(x.late) + (" day" if x.late == 1 else " days"))
	if x.has("mend"):
		var w = Scars.worst(run.wounds)
		out.append("Mends your " + w.site if w != null else "Nothing to mend")
	if felt(x):
		out.append("Nerve " + sign_.call(sway(run, felt(x))))
	if x.has("mark"):
		out.append("Leaves a mark")
	return out


## Everything a choice does to your nerve.
static func felt(x: Dictionary) -> int:
	return x.get("nerve", 0) + CLOSER * x.get("clue", 0) + FELT.get(x.get("fact", ""), 0)


static func steady(run: Dictionary, n: int) -> void:
	run.nerve = clampi(run.nerve + sway(run, n), LEAST, 100)


## How much of a change in nerve reaches you. Hardening dulls both ways, opening sharpens frights.
static func sway(run: Dictionary, n: int) -> int:
	return roundi(n * (Nerve.toll(run) if n < 0 else maxf(0.2, 1 - Nerve.MIND * run.hard)))


## Days go by: wounds heal or set, and nerve comes back.
static func rest(run: Dictionary, n: int) -> void:
	steady(run, WALK * n)
	for x in Scars.pass_days(run.wounds, n, run.c.body):
		run.news.append(x[1])
		run.life.append(say(run, "{you}’s " + x[0] + " never healed right."))


static func bad(run: Dictionary) -> Array:
	return run.wounds.filter(func(w): return w.kind == "bad")


## A day or two in town on one wound.
static func mend(run: Dictionary, w: Dictionary) -> bool:
	if run.c.days < w.cost or w.kind != "bad":
		return false
	run.c.days -= w.cost
	run.wounds.erase(w)
	return true


static func calm(run: Dictionary) -> bool:
	if run.c.days < 1 or run.nerve >= 100:
		return false
	run.c.days -= 1
	steady(run, CALM)
	return true


# ── Changes ─────────────────────────────────────────────────────

static func apply(run: Dictionary, x: Dictionary) -> void:
	var c: Dictionary = run.c
	var news: Array = run.news
	var body: Dictionary = x.get("body", {}).duplicate()
	if x.has("origin"):
		body[T.ORIGINS[run.picks[0]].gives.body.keys()[0]] = x.origin
	for k in body:
		var was: int = c.body[k]
		c.body[k] = maxi(15, was + body[k])
		if c.body[k] != was:
			news.append("%s %d to %d" % [D.FIELDS[k], was, c.body[k]])
	var known: Dictionary = c.skill.duplicate()
	for pair in [["skill", c.weapon], ["grapple", "grapple"]]:
		if x.has(pair[0]):
			var was: int = c.skill[pair[1]]
			c.skill[pair[1]] = mini(100, was + x[pair[0]])
			news.append("%s skill %d to %d" % [Fencing.title(pair[1]), was, c.skill[pair[1]]])
	news.append_array(Fencing.fresh(known, c.skill).map(func(x): return "New: " + x))
	if x.has("armor"):
		if c.armor >= x.armor:
			c.coins += 24
			news.append("You sell the spare mail for 24 silver")
		else:
			_own(c, "armor", x.armor)
			news.append("You now wear a " + D.SUITS[x.armor].to_lower())
	if x.has("shield"):
		_own(c, "shield", 1)
		news.append("You now carry a round shield")
	if x.has("heirloom") and c.weapon != "":
		var make := {"metal": 0, "length": 2, "balance": 1, "bulk": 0}
		if Career.owns(c, {"w": c.weapon, "make": make}):
			c.coins += 24
			news.append("You sell your old one for 24 silver")
		c.make = make
		if not Career.owns(c, {"w": c.weapon, "make": make}):
			c.pieces.append({"w": c.weapon, "make": make.duplicate()})
		news.append("You now carry a " + Arms.title(c.weapon, make).to_lower())
	if x.has("coins"):
		c.coins = maxi(0, c.coins + x.coins)
		news.append(("+" if x.coins > 0 else "") + str(x.coins) + " silver")
	if x.has("clue"):
		run.clue += x.clue
		news.append("You know more about " + run.cast.target.name)
	if x.has("late"):
		run.late += x.late
		news.append("%d %s spent" % [x.late, "day" if x.late == 1 else "days"])
		rest(run, x.late)
	if x.has("mend"):
		var w = Scars.worst(run.wounds)
		if w != null:
			run.wounds.erase(w)
			news.append("Your " + w.site + " is mended")
	if felt(x):
		var before: int = run.nerve
		steady(run, felt(x))
		if run.nerve != before:
			news.append("Nerve %d to %d" % [before, run.nerve])
	if x.has("mark"):
		run.mark = true
	if x.has("save"):
		run.cast[x.save] = {"name": _name(run), "state": "alive"}
	for role in x.get("fate", {}):
		if run.cast.has(role):
			run.cast[role].state = x.fate[role]
	if x.has("fact") and x.fact not in run.facts:
		run.facts.append(x.fact)
	if x.has("after"):
		run.after = say(run, x.after)
	if x.has("tells"):
		run.life.append(say(run, x.tells))


static func _own(c: Dictionary, kind: String, value) -> void:
	for j in D.STOCK.size():
		if D.STOCK[j][0] == kind and D.STOCK[j][1] == value:
			c.owned[j] = true
	c[kind] = value


# ── The map ─────────────────────────────────────────────────────

static func _draw_map(run: Dictionary) -> Array:
	var out := []
	for i in STOPS:
		var kinds: Array = KINDS[i].duplicate()
		if kinds.size() > 1 and _roll(run) < 0.45:
			kinds.pop_back()
		if _roll(run) < WRONG[i] * PULL[run.picks[3]]:
			kinds[kinds.find("people") if "people" in kinds else 0] = "strange"
		out.append(_deal(run, kinds, 3).map(func(kind): return {"kind": kind, "event": "", "went": false}))
	return out


## The rows of the next column that can be reached from here: the two nearest, or all from the middle.
static func ahead(run: Dictionary, column: int = run.at, row: int = run.row) -> Array:
	if column + 1 >= STOPS:
		return []
	var n: int = run.map[column + 1].size()
	var all := range(n)
	if column < 0 or n < 3:
		return all
	var here: int = run.map[column].size()
	var place := float(row) / maxi(1, here - 1)
	return all.filter(func(j): return absf(place - j / 2.0) <= 0.5)


static func met(run: Dictionary, what: String) -> bool:
	if what.begins_with("!"):
		return not met(run, what.substr(1))
	if what == "won":
		return run.won > 0
	if what in ["hardened", "opened"]:
		return run[{"hardened": "hard", "opened": "open"}[what]] >= 2
	if what in ROLES:
		return run.cast.has(what) and run.cast[what].state == "alive"
	return what in run.facts


static func possible(run: Dictionary, id: String) -> bool:
	return T.EVENTS[id].get("when", []).all(func(x): return met(run, x))


## Decides what waits at the next stops, from what has happened so far.
static func _reveal(run: Dictionary) -> void:
	if run.at + 1 >= STOPS:
		return
	var here := []
	for node in run.map[run.at + 1]:
		if node.kind in ["town", "end"]:
			continue
		var fits: Array = T.EVENTS.keys().filter(func(id): return T.EVENTS[id].kind == node.kind and id not in run.used and id not in here and possible(run, id))
		# The past comes first. After that, something not yet passed by.
		var past := fits.filter(func(id): return T.EVENTS[id].has("when") and id not in run.shown)
		var fresh := fits.filter(func(id): return id not in run.shown)
		var from: Array = past if past and _roll(run) < 0.65 else fresh if fresh else fits
		node.event = _pick(run, from)
		here.append(node.event)
	run.shown.append_array(here)


static func title(run: Dictionary, node: Dictionary) -> String:
	if node.kind == "end":
		return say(run, motive(run).place)
	return town(run, run.map.find(run.map.filter(func(c): return node in c)[0])) if node.kind == "town" else say(run, T.EVENTS[node.event].title) if node.event else ""


static func town(run: Dictionary, column: int) -> String:
	return T.PLACES[absi(hash([run.seed, column])) % T.PLACES.size()]


static func day(run: Dictionary) -> int:
	return maxi(1, run.at + 2 + run.late)


static func go(run: Dictionary, row: int) -> void:
	run.at += 1
	run.row = row
	run.foes = {}
	run.foe = ""
	run.news = []
	run.after = ""
	var node: Dictionary = run.map[run.at][row]
	node.went = true
	rest(run, 1)
	if node.kind == "town":
		run.c.days += TOWN_DAYS
		run.phase = "town"
		return
	run.phase = "event"
	if node.kind == "end":
		_meet(run, "target", {"role": "target"})
		return
	run.event = node.event
	run.used.append(node.event)
	var e: Dictionary = T.EVENTS[node.event]
	if e.has("foe"):
		_meet(run, e.foe.get("role", "foe"), e.foe)


## Back to the map, with what comes next decided.
static func onward(run: Dictionary) -> void:
	run.news = []
	if run.mark:
		run.mark = false
		run.phase = "mark"
		return
	run.event = ""
	_reveal(run)
	run.phase = "road"


# ── People to fight ─────────────────────────────────────────────

static func _meet(run: Dictionary, role: String, spec := {}) -> Dictionary:
	if run.foes.has(role):
		run.foe = run.foes[role].name
		return run.foes[role]
	var step: int = STEP[run.at]
	if role == "target":
		step = mini(7, step + run.late / SLOW)
	elif role in ["teacher", "grudge"]:
		step = mini(7, step + 1)
	var wanted = run.cast[role].get("weapon") if run.cast.has(role) else spec.get("weapon")
	var kind: String = spec.get("kind", run.cast[role].get("kind", "") if run.cast.has(role) else "")
	if kind == "any":
		kind = Others.KINDS.keys()[absi(hash([run.seed, run.at])) % Others.KINDS.size()]
	if kind != "" and wanted not in Others.KINDS[kind].with:
		wanted = Others.KINDS[kind].with[absi(hash([run.seed, run.at, role])) % Others.KINDS[kind].with.size()]
	# The first bout only knows a few weapons, so someone with a given one comes from the second.
	var random := RandomNumberGenerator.new()
	var r := {}
	for i in 400:
		random.seed = hash([run.seed, run.at, role, i])
		r = Rivals._make(random, step if wanted == null else maxi(1, step), [])
		if wanted == null or r.weapon == wanted:
			break
	if kind != "":
		_change(r, kind)
		if role == "target":
			r.armor = maxi(1, r.armor)
	r.name = run.cast[role].name if run.cast.has(role) else Others.KINDS[kind].names[absi(hash([run.seed, run.at])) % 4] if kind != "" else _name(run)
	if spec.has("title"):
		r.title = spec.title
	elif kind != "":
		r.title = Others.KINDS[kind].title
	elif role == "grudge":
		r.title = "Back Again"
	elif role in ["teacher", "shadow", "target"]:
		var call_: String = T.TEACHERS[run.picks[1]].call if role == "teacher" else T.WRONGS[run.picks[2]].call if role == "shadow" else motive(run).call
		r.title = call_.left(1).to_upper() + call_.substr(1)
	var foe := {"name": r.name, "title": r.title, "weapon": r.weapon, "frame": r.frame, "prize": 0, "known": Rivals.known(r.character), "step": step,
		"build": {"body": r.body, "armor": r.armor, "shield": r.shield, "skill": r.skill, "hand": r.hand, "who": r.character, "make": r.make}}
	run.foes[role] = foe
	run.foe = foe.name
	return foe


## Makes a generated opponent into something that is not a person.
static func _change(r: Dictionary, kind: String) -> void:
	r.character.merge({"kind": kind, "temper": "grim"}, true)
	r.armor = 0 if r.armor < 2 else 1
	r.shield = 0
	for k in Others.KINDS[kind].body:
		r.body[k] += Others.KINDS[kind].body[k]


static func strange(foe) -> bool:
	return foe != null and foe.build.who.has("kind")


## The person this stop would have you fight, or null.
static func facing(run: Dictionary):
	return run.foes.values()[0] if run.foes else null


static func match_for(run: Dictionary) -> Dictionary:
	var bout := Career.match_for_enemy(run.c, run.foes[run.option.fight])
	bout.road = true
	bout.build.wounds = run.wounds.duplicate(true)
	bout.build.nerve = run.nerve
	bout.build.mind = {"hard": run.hard, "open": run.open}
	bout.dark = run.event != "" and T.EVENTS[run.event].get("dark", false)
	return bout


# ── Choices ─────────────────────────────────────────────────────

## What can be done here: [{label, notes, open, and the option itself}].
static func options(run: Dictionary) -> Array:
	var out := []
	var list: Array
	if run.phase == "mark":
		return T.MARKS.keys().map(func(id): return {"label": T.MARKS[id].title, "notes": leaves(run, id), "open": true, "option": {"leaves": id}})
	if run.phase == "close":
		return (T.FORGOTTEN if run.hard >= NUMB else motive(run).close).map(func(x): return {"label": say(run, x[0]), "notes": [], "open": true, "option": {"end": x[1]}})
	if run.map[run.at][run.row].kind == "end":
		list = [{"label": "Fight {target}", "fight": "target"}, {"label": motive(run).stealth, "fight": "target", "secret": true}]
	else:
		list = T.EVENTS[run.event].options
	for o in list:
		if (o.get("armed", false) and run.c.weapon == "") or (o.get("bare", false) and run.c.weapon != "") or (o.get("hurt", false) and not bad(run)) or run.open < o.get("open", 0) or run.hard < o.get("hard", 0):
			continue
		var notes := []
		var price: int = o.get("price", 0)
		if price:
			notes.append("Costs " + str(price) + " silver")
		if o.has("odds"):
			notes.append("%d%% chance" % odds(run, o))
		if o.has("fight"):
			notes.append("Fight in the dark" if run.event != "" and T.EVENTS[run.event].get("dark", false) else "Fight")
			if strange(run.foes.get(o.fight)):
				notes.append("Nerve %d to face them" % sway(run, -DREAD))
		var open: bool = run.c.coins >= price
		if o.get("secret", false):
			open = run.clue >= CLUES
			notes = ["They fight without armor"] if open else ["You would need to know %d more %s about them" % [CLUES - run.clue, "thing" if CLUES - run.clue == 1 else "things"]]
		notes.append_array(gains(run, o.get("won", {}) if o.has("fight") else o.get("does", {})))
		out.append({"label": say(run, o.label), "notes": notes, "open": open, "option": o})
	# Nobody gets stuck for want of silver.
	if out.all(func(x): return not x.open):
		out.append({"label": "Keep walking", "notes": [], "open": true, "option": {"does": {"after": "You have nothing they want."}}})
	return out


static func odds(run: Dictionary, o: Dictionary) -> int:
	return clampi(roundi(o.odds + (run.c.body[o.by] - 50) * 0.8 if o.has("by") else float(o.odds)), 5, 95)


static func choose(run: Dictionary, o: Dictionary) -> void:
	run.news = []
	run.after = ""
	if o.has("end"):
		run.life.append(say(run, o.end))
		_finish(run)
		return
	if o.has("leaves"):
		_leave(run, o.leaves)
		return
	run.c.coins -= o.get("price", 0)
	if o.get("secret", false):
		run.foes.target.build.armor = 0
		run.life.append(say(run, "{you} had asked the right people about {target}, and came the other way in."))
	var then: Dictionary = o.get("does", {})
	if o.has("odds") and _roll(run) * 100 >= odds(run, o):
		then = o.get("fail", {})
	var fight: Dictionary = o if o.has("fight") else then if then.has("fight") else {}
	if fight:
		run.option = fight
		if strange(_meet(run, fight.fight)):
			steady(run, -DREAD)
		run.after = say(run, then.get("after", ""))
		run.phase = "fight"
		return
	apply(run, then)
	run.phase = "after"


## What closing over or looking on does, in words.
static func leaves(run: Dictionary, id: String) -> Array:
	if id == "hard":
		var out := ["Pain tolerance +%d" % TOUGHER, "Frights cost you less", "But nerve comes back slower"]
		return out + (["You will forget what you wanted"] if run.hard == NUMB - 1 else ["Once more after this and you forget what you wanted"] if run.hard == NUMB - 2 else [])
	return (["You can fight in the dark"] if run.open == 0 else []) + ["Reflexes +%d" % TOUGHER, "You learn more from fights", "But frights cost you more"]


static func _leave(run: Dictionary, id: String) -> void:
	apply(run, {"body": {D.PAIN_TOLERANCE if id == "hard" else D.REFLEXES: TOUGHER}, "after": T.MARKS[id].after, "tells": T.MARKS[id].tells})
	run[id] += 1
	run.phase = "after"


# ── After a fight ───────────────────────────────────────────────

## body is the fighter as they left the ring, or null to leave wounds and nerve alone.
static func settle(run: Dictionary, won: bool, cause: String, duration := 0, body = null) -> void:
	var c: Dictionary = run.c
	var role: String = run.option.fight
	var foe: Dictionary = run.foes[role]
	run.foe = foe.name
	run.fights += 1
	run.news = []
	run.after = ""
	c.record.push_front({"name": foe.name, "won": won, "pay": 0, "cause": cause, "duration": duration, "weapon": c.weapon})
	if body != null:
		var taught: Dictionary = body.get("taught", {}).duplicate()
		for id in taught:
			taught[id] *= 1 + LESSONS * run.open
		run.news.append_array(Career.teach(c, {"taught": taught}))
		_carry(run, body)
	if strange(foe) and "strange" not in run.facts:
		run.facts.append("strange")
	# Beating something that is not a person leaves a mark the first time. So does a nerve put to the test.
	if role != "target" and ((body != null and body.spirit != "") or (strange(foe) and won and run.hard + run.open == 0)):
		run.mark = true
	if not won:
		_fall(run, foe)
		return
	run.won += 1
	c.wins += 1
	c.days += 1
	steady(run, WIN)
	run.news.append("One more day to spend in the next town")
	if role == "target":
		run.life.append(say(run, "{you} beat {target} in the end."))
		run.phase = "close"
		return
	var spared := false
	if cause == Rivals.SPARED:
		if not run.cast.has(role):
			run.cast.spared = {"name": foe.name, "state": "alive", "weapon": foe.weapon}
			spared = true
	elif run.cast.has(role):
		run.cast[role].state = "gone"
	elif cause == "overcome by pain" and not strange(foe) and not met(run, "grudge"):
		run.cast.grudge = {"name": foe.name, "state": "alive", "weapon": foe.weapon}
	apply(run, run.option.get("won", {}))
	if spared:
		run.life.append(say(run, "{spared} yielded, and was let go."))
	run.phase = "after"


## Takes wounds and nerve from the ring onto the road.
static func _carry(run: Dictionary, a) -> void:
	# The bout had its own copies, so what it was given goes by site.
	run.wounds = Scars.after(a, a.build.get("wounds", []))
	for w in run.wounds:
		if w.get("fresh", false):
			w.erase("fresh")
			run.news.append("%s: %s. %s" % [D.cap(w.site), Scars.text(w), Scars.fate(w)])
			if w.kind == "lost":
				run.life.append(say(run, "{foe} took {you}’s " + w.site + "."))
	run.nerve = clampi(roundi(a.nerve), LEAST, 100)
	if a.spirit != "":
		var good: bool = Nerve.SPIRITS[a.spirit].good
		run.life.append(say(run, ("Against {foe}, {you} went " + a.spirit + ".") if good else "{you}’s nerve broke in front of {foe}."))


static func _fall(run: Dictionary, foe: Dictionary) -> void:
	run.down += 1
	if run.down > 1:
		run.life.append(say(run, _pick(run, T.DEATHS)))
		run.end = "fell"
		_finish(run)
		return
	var c: Dictionary = run.c
	var lost := {}
	for k in _deal(run, range(3, 11), 1):
		lost[k] = -WORN
	apply(run, {"body": lost, "coins": -(c.coins / 2), "late": 2, "mend": 1, "nerve": -15, "after": "{foe} leaves you for dead. You wake up two days later in somebody’s barn. They have seen to the worst of it. Nobody gets up twice.",
		"tells": "{foe} beat {you} and left them for dead."})
	run.news.erase("0 silver")
	run.phase = "after"


## True when the last opponent is still standing and the stop has to be faced again.
static func again(run: Dictionary) -> bool:
	return run.phase == "after" and run.map[run.at][run.row].kind == "end"


static func back_to_them(run: Dictionary) -> void:
	run.foes = {}
	run.news = []
	run.after = ""
	_meet(run, "target", {"role": "target"})
	run.phase = "event"


static func _finish(run: Dictionary) -> void:
	if run.end == "":
		run.end = "done"
	for x in T.LAST:
		if x[0].all(func(w): return met(run, w)):
			run.life.append(say(run, x[1]))
	run.phase = "over"
