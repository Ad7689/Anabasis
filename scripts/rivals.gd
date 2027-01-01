extends RefCounted
## Makes the opponents of a career and gives each a character: a habit a watchful
## player can use, a favorite target, and what they do once badly hurt. Everyone
## follows from the career's seed, so a lost bout is fought again against the same
## person. Fights ask decide() before the ordinary planner. Everything a rival
## remembers lives in the fight's wits, so undo restores it.
##
## To add a habit: a row in HABITS and a case in _habit(). Tempers and aims are only rows.

const D = preload("res://scripts/data.gd")
const Tactics = preload("res://scripts/tactics.gd")
const Nerve = preload("res://scripts/nerve.gd")
const Others = preload("res://scripts/others.gd")
const SPARED := "spared after yielding"
const OFTEN := 0.85         ## How often a habit wins over good sense.
const RALLY := 40           ## Pain and fatigue shaken off by a fighter whose surrender is refused.

const NAMES := ["Iva", "Tavra", "Veska", "Sella", "Orra", "Isel", "Nera", "Sarna", "Brannoc", "Kesh", "Oduin", "Marrow", "Tamsin", "Joss", "Varrick", "Ilse",
	"Corvane", "Dagny", "Ruel", "Petra", "Hask", "Yorun", "Mirel", "Adsila", "Tobren", "Senna", "Gault", "Ottoline", "Rhosyn", "Bask", "Ennis", "Culver",
	"Zefra", "Holt", "Anwen", "Drustan", "Lio", "Maren", "Skarn", "Verity", "Osk", "Perrin", "Thessa", "Wulf", "Quill", "Rasmia", "Eskil", "Nadir"]
const TRADES := ["The Bell Ringer", "The Gravedigger", "The Toll Collector", "The Last Witness", "The Lamplighter", "The Salt Miner", "The Ferry Keeper", "The Tanner",
	"The Ratcatcher", "The Roofer", "The Charcoal Burner", "The Horse Breaker", "The Pilgrim", "The Deserter", "The Orphan", "The Quarry Hand"]
const CHAMPIONS := ["Keeper of the Gate", "The Unbroken", "Warden of the Ring", "The Last Lesson"]

## with: the weapons it suits, all when missing. from: the first bout it appears in.
const HABITS := {
	"chase": {"text": "Rushes after anyone who gives ground.", "style": "Press", "titles": ["The Hound", "The Long Stride"]},
	"again": {"text": "Swings again, harder, after every miss.", "style": "Press", "titles": ["The Thresher", "The Woodcutter"], "with": ["sabre", "hatchet", "mace", ""]},
	"cover": {"text": "Raises the shield after every wound.", "style": "Press", "titles": ["The Closed Door", "The Shell"], "shield": true, "from": 2},
	"slip": {"text": "Strikes, then slips away before the answer comes.", "style": "Dirty", "titles": ["The Wasp", "The Cutpurse"], "with": ["dagger", "sabre", ""]},
	"straight": {"text": "Walks straight in and never guards on the way.", "style": "Press", "titles": ["The Plow", "The Ox"], "with": ["", "dagger", "mace", "hatchet"]},
	"wait": {"text": "Waits behind a guard and answers every threat, real or not.", "style": "Counter", "titles": ["The Patient", "The Listener"], "with": ["sabre", "dagger", "spear", "mace", "hatchet"]},
	"retreat": {"text": "Backs away whenever you get close.", "style": "Counter", "titles": ["The Reed", "The Low Tide"], "with": ["spear", "sabre"]},
	"feints": {"text": "Threatens twice, then strikes in earnest.", "style": "Counter", "titles": ["The Juggler", "The Card Player"], "with": ["sabre", "dagger", "spear"], "from": 4},
	"grudge": {"text": "Answers a wound with a blow to the same place.", "style": "Balanced", "titles": ["The Debt Collector", "The Mirror"]},
	"dust": {"text": "Flings ash before the first blow.", "style": "Dirty", "titles": ["The Chimney Sweep", "Cinderhand"]},
	"breath": {"text": "Stops for breath after every miss.", "style": "Balanced", "titles": ["The Bellows", "The Slow Drum"]},
}
## yields: how hurt they must be to give up, where 1 is beaten and 2 means never.
## blood: the same for blood left. sham: how hurt they are when they pretend to.
## turn: how hurt they are when their mood changes, the new style, the mood and its line.
const TEMPERS := {
	"early": {"text": "Has yielded before, and early.", "yields": 0.5},
	"careful": {"text": "Turns careful when hurt, and yields when it is lost.", "yields": 0.65, "turn": [0.4, "Counter", "wary", "%s glances at the gate and starts to keep their distance."]},
	"cornered": {"text": "Loses heart with a wall behind them.", "yields": 0.7, "trapped": 0.3},
	"faint": {"text": "Cannot bear to see their own blood.", "yields": 0.75, "blood": 78},
	"proud": {"text": "Too proud to yield with a weapon in hand.", "yields": 0.35, "proud": true, "armed": true},
	"liar": {"text": "Has begged for mercy before without letting go of the weapon.", "yields": 0.65, "sham": 0.25, "armed": true},
	"wild": {"text": "Pain makes them wilder. Nobody has heard them yield.", "yields": 2.0, "turn": [0.3, "Press", "wild", "%s laughs, spits blood and stops guarding."]},
	"cold": {"text": "Will not yield. Hurt, they only come faster.", "yields": 2.0, "turn": [0.45, "Press", "wild", "%s throws off all caution."]},
	"grim": {"text": "Will not yield.", "yields": 2.0},
}
const AIMS := {
	"legs": {"text": "Goes for the legs.", "taste": {"hackleg": 26, "leglock": 8}},
	"head": {"text": "Goes for the head.", "taste": {"head": 26}},
	"hand": {"text": "Goes for the weapon hand.", "taste": {"hand": 26, "hackarm": 14}},
	"ribs": {"text": "Goes for the ribs.", "taste": {"body": 26}},
	"blood": {"text": "Opens wounds and lets them bleed.", "taste": {"bleed": 26}, "with": ["sabre", "dagger", "hatchet", "spear"]},
	"walls": {"text": "Drives people into the walls.", "taste": {"post": 28}},
	"floor": {"text": "Wants the fight on the floor.", "taste": {"throw": 26, "sweep": 10}, "with": ["", "dagger", "hatchet"], "grapple": 25},
	"joints": {"text": "Breaks joints.", "taste": {"armlock": 24, "leglock": 22}, "with": ["", "dagger"], "grapple": 35, "from": 3},
}

## By bout, from the first to the title fight. Title defenses use the last.
const SKILL := [10, 15, 20, 30, 35, 45, 55, 75]
const GRAPPLING := [10, 10, 12, 18, 25, 28, 32, 40]
const RATING := [-20, -12, -8, -4, 4, 8, 12, 24]
const PURSE := [22, 28, 36, 43, 52, 63, 76, 100]
const ARMOR := [[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 1], [0, 1, 1], [1, 1, 1], [1, 1, 2], [2, 2, 2]]
const PLEAS := ["%s lays the %s on the ground and steps away from it.", "%s turns the %s around and holds out the grip.", "%s goes down on one knee and lets the %s fall."]
const BARE_PLEAS := ["%s opens both hands and says it is enough.", "%s sinks to the ground and raises an empty hand.", "%s turns their face away and waits."]


# ── Who comes next ──────────────────────────────────────────────

## The opponent of bout n, counted from 0. The ones before are made first, so that
## nobody resembles the last few.
static func generate(seed_: int, n: int) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = hash([seed_, "rivals"])
	var past := []
	for i in n + 1:
		past.append(_make(random, i, past))
	return past[n]


static func _make(random: RandomNumberGenerator, n: int, past: Array) -> Dictionary:
	var step := mini(n, 7)
	var defense := maxi(0, n - 7)
	# Picks one that nobody among the last few had, if that leaves any.
	var pick := func(options: Array, key: String, last: int):
		var taken: Array = past.slice(-last).map(func(r): return r[key])
		var fresh := options.filter(func(x): return x not in taken)
		return (fresh if fresh else options)[random.randi() % (fresh if fresh else options).size()]
	var weapon: String = pick.call(["", "dagger", "hatchet"] if n == 0 else D.WEAPONS.keys(), "weapon", 2)
	var fits := func(table: Dictionary) -> Array:
		return table.keys().filter(func(id): return weapon in table[id].get("with", [weapon]) and step >= table[id].get("from", 0) and (weapon != "" or not table[id].get("armed", false)))
	var habit: String = pick.call(fits.call(HABITS), "habit", 6)
	var tempers: Array = fits.call(TEMPERS)
	if step == 7:
		# A champion does not give up lightly.
		tempers = tempers.filter(func(id): return id in ["proud", "wild", "cold", "grim"])
	var temper: String = pick.call(tempers, "temper", 4)
	var aim: String = pick.call(fits.call(AIMS), "aim", 3)
	var frame: String = pick.call(D.PHYSIQUE.keys(), "frame", 1)
	var titles: Array = CHAMPIONS if step == 7 else HABITS[habit].titles if random.randf() < 0.5 else TRADES
	var body: Array = D.PHYSIQUE[frame].duplicate()
	for j in range(3, body.size()):
		body[j] = clampi(body[j] + (RATING[7] + mini(12, defense * 3) if defense else RATING[step]) + random.randi_range(-4, 4), 15, 95)
	var make := {}
	if weapon != "":
		var metals: Array = [1, 1, 2, 4] if step < 3 else [0, 1, 2, 3, 4] if step < 6 else [0, 0, 2, 3]
		if weapon == "mace":
			metals.erase(3)
		make = {"metal": metals[random.randi() % metals.size()]}
		for key in ["length", "bulk", "balance"]:
			make[key] = random.randi_range(1, 2) if random.randf() < 0.3 else 0
	return {"name": pick.call(NAMES, "name", 40), "title": pick.call(titles, "title", 12), "weapon": weapon, "frame": frame, "body": body, "make": make,
		"habit": habit, "temper": temper, "aim": aim, "prize": PURSE[step] + defense * 8,
		"armor": ARMOR[step][random.randi() % 3], "shield": int(HABITS[habit].get("shield", false) or (step >= 2 and random.randf() < 0.2)),
		"hand": int(random.randf() < 0.15),
		"skill": {weapon: mini(100, SKILL[step] + random.randi_range(0, 6) + defense * 3), "grapple": mini(100, GRAPPLING[step] + AIMS[aim].get("grapple", 0) + defense * 3)},
		"character": {"habit": habit, "temper": temper, "aim": aim, "whim": snappedf(random.randf_range(0.1, 0.35), 0.01), "nerve": snappedf(random.randf_range(-0.07, 0.07), 0.01)}}


## What people say about a fighter: [the target, the habit, the temper].
static func known(who: Dictionary) -> Array:
	if who.has("kind"):
		return Others.known(who.kind) + [HABITS[who.habit].text]
	return [AIMS[who.aim].text, HABITS[who.habit].text, TEMPERS[who.temper].text]


# ── In the fight ────────────────────────────────────────────────

static func of(a) -> Dictionary:
	return {} if a == null or a.build == null else a.build.get("who", {})


static func plea(a, lie: bool) -> String:
	var held: Array = a.weap.values().filter(func(w): return w != "")
	if lie and held:
		return "%s begs for mercy. The %s is still in their hand." % [a.name, held[0]]
	var i := absi(hash(a.name)) % 3
	return PLEAS[i] % [a.name, held[0]] if held else BARE_PLEAS[i] % a.name


## How near a fighter is to being beaten, from 0 to 1.
static func hurt(g, a) -> float:
	var ruined := (D.ARMS + D.LEGS).filter(func(p): return g.broken(a, p)).size()
	return minf(1, maxf(a.pain / 100.0, (100 - a.blood) / 65.0) + ruined * 0.12)


## The move of a generated opponent: a real one, or {"k": "yield"} to give up.
static func decide(g, a, b) -> Dictionary:
	var who := of(a)
	var temper: Dictionary = TEMPERS[who.temper]
	var mind: Dictionary = g.wits
	var pain := hurt(g, a)
	var armed: bool = a.weap.values().any(func(w): return w != "")
	var order := Tactics.new_order()
	order.style = HABITS[who.habit].style
	if who.aim in ["floor", "joints"] and order.style != "Counter":
		order.style = "Grapple"
	order.taste = AIMS[who.aim].taste.duplicate()
	if armed and a.weap.values().has("spear"):
		order.taste.point = 26
	if temper.has("turn") and pain >= temper.turn[0]:
		order.style = temper.turn[1]
		if not mind.has("mood"):
			mind.mood = temper.turn[2]
			g._log(a.name, a.name + " changes.", temper.turn[3] % a.name)
	if mind.get("refused", false):
		order.style = "Press"
	elif not mind.has("plea"):
		if temper.has("sham") and not mind.get("lied", false) and pain >= temper.sham and armed and not g.locked():
			return {"k": "yield", "lie": true}
		var trapped: bool = pain >= temper.get("trapped", 2) and g.apart() == 1 and _behind(g, a)
		if (pain >= temper.yields + who.nerve - (0.25 if Nerve.cracked(a) else 0.0) and not (temper.get("proud", false) and armed)) or trapped or a.blood <= temper.get("blood", 0):
			return {"k": "yield", "lie": false}
	var x = Tactics.reader(g, order, a)
	if g.rand() < OFTEN:
		var m = _habit(g, a, b, x, mind)
		if m != null:
			return m
	if g.rand() < who.whim:
		return {}
	var plan: Dictionary = x.plan(mind)
	g.wits = plan.mind
	return plan.move


## Nothing but wall or post behind them.
static func _behind(g, a) -> bool:
	return not g.AROUND.any(func(v): return g._gap(g.spot(a) + v, g.spot(g.other(a))) > g.apart() and g.vacant(g.spot(a) + v))


static func _habit(g, a, b, x, mind: Dictionary):
	var free: bool = not g.locked() and not a.down and g.top_fighter == null
	# The part hurt most since their last move.
	var sore := ""
	var worst := 0.5
	for q in a.harm:
		var fresh: float = a.harm[q] - mind.get("harm", {}).get(q, 0.0)
		if fresh > worst:
			sore = q
			worst = fresh
	mind.harm = a.harm.duplicate()
	var missed: bool = mind.get("missed", false)
	mind.missed = false
	var last: String = a.recent[0] if a.recent else ""
	if mind.get("refused", false):
		# Nothing left to lose. Old habits go.
		return null
	match mind.get("mood", ""):
		"wild":
			return _hardest(x)
		"wary":
			if free and g.apart() == 1 and last != "back":
				return _of(x, [["back"]])
	match of(a).habit:
		"chase":
			if free and b.recent and b.recent[0] in ["back", "disengage"]:
				return _of(x, [["rush"], ["close"]])
		"again":
			if missed:
				return _hardest(x)
		"cover":
			if sore != "" and free:
				return _of(x, [["shield"], ["guard"]])
		"slip":
			if free and last in Tactics.STRIKES and g.apart() == 1:
				return _of(x, [["back"]])
		"straight":
			if free and g.apart() > 1:
				return _of(x, [["close"]])
		"wait":
			# For the first move, but not forever.
			if free and g.apart() > 1 and last != "plant" and x._find(["plant"]):
				return _of(x, [["plant"]])
			if free and g.apart() <= 2 and x._threat() == 0 and a.guard <= g.t and last not in ["guard", "rest"]:
				return _of(x, [["guard"]])
		"retreat":
			mind.ran = mind.get("ran", 0) + 1 if last == "back" else 0
			if free and g.apart() == 1 and mind.ran < 3:
				return _of(x, [["back"]])
		"feints":
			var feints: Array = x._find(["feint"]).filter(func(m): return m.chance >= 25)
			if mind.get("beat", 0) < 2 and feints:
				mind.beat = mind.get("beat", 0) + 1
				return x._best(feints)
			if mind.get("beat", 0) >= 2:
				var m = _hardest(x)
				if m != null:
					mind.beat = 0
				return m
		"grudge":
			if sore != "":
				return _hardest(x, sore)
		"dust":
			if g.ash and free:
				return _of(x, [["ash"], ["close"]])
		"breath":
			if missed:
				return _of(x, [["rest"]])
	return null


static func _of(x, groups: Array):
	for kinds in groups:
		var found: Array = x._find(kinds)
		if found:
			return x._best(found)
	return null


static func _hardest(x, part := ""):
	var blows: Array = x.all.filter(func(m): return m.group == "Strike" and m.k != "plant" and m.chance >= 30 and x._force(m) >= 1 and (part == "" or m.q == part))
	return D.sorted_by(blows, func(m): return x._force(m) * (0.4 + m.chance / 100.0), true)[0] if blows else null
