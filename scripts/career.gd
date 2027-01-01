extends RefCounted
## The purse and owned kit live outside the reversible combat timeline.
## This file holds the arena rules and the save file. It draws nothing.

const D = preload("res://scripts/data.gd")
const Arms = preload("res://scripts/arms.gd")
const Fencing = preload("res://scripts/fencing.gd")
const Rivals = preload("res://scripts/rivals.gd")
const DAYS := [1, 3]        ## Training days after a loss and after a win.
const PRACTICE := 4         ## Lots of skill a new fighter shares out,
const USE := 1.1            ## Skill for each thing done well in a fight,
const TAUGHT := 8          ## and the most one fight can teach about one weapon.
const LOT := 10             ## what one is worth,
const MOST := 30            ## and the most any skill starts with.
const POINTS := 4            ## Points a new fighter spends on ratings.
const POINT := 5             ## What one is worth.

var path := ""             ## Where to keep the run. Nowhere for now: every launch starts a new one.
var data = null            ## null until a fighter is chosen.
var save_failed := false


## A plain fighter with a sabre.
static func new_career() -> Dictionary:
	return create("Average", "sabre", [], {"sabre": 30, "grapple": 10})


## A fighter made from parts. spent holds the points put on each of the eight ratings.
static func create(frame: String, weapon: String, spent: Array, skill: Dictionary, hand := 0) -> Dictionary:
	var c := {"frame": frame, "weapon": weapon, "armor": 0, "shield": 0, "coins": 32, "wins": 0, "losses": 0, "days": 2,
		"owned": D.STOCK.map(func(s): return s[2] == 0 or (s[0] == "weapon" and s[1] == weapon)),
		"body": D.PHYSIQUE[frame].duplicate(), "levels": D.LESSONS.map(func(_l): return 0), "record": [],
		"seed": randi(), "make": {}, "pieces": [], "skill": {}, "hand": hand}
	for id in Fencing.SKILLS:
		c.skill[id] = skill.get(id, 0)
	for j in spent.size():
		c.body[3 + j] = mini(95, c.body[3 + j] + spent[j] * POINT)
	# A dearer weapon leaves less in the purse.
	for s in D.STOCK:
		if s[0] == "weapon" and s[1] == weapon and weapon != "":
			c.coins = clampi(52 - s[2], 12, 40)
	return c


## The next opponent. After eight wins the title is defended against stronger ones.
static func rival(c: Dictionary) -> Dictionary:
	var r := Rivals.generate(c.seed, c.wins)
	return {"name": r.name, "title": r.title, "weapon": r.weapon, "frame": r.frame, "prize": r.prize, "known": Rivals.known(r.character),
		"build": {"body": r.body, "armor": r.armor, "shield": r.shield, "skill": r.skill, "hand": r.hand, "who": r.character, "make": r.make}}


static func match_for(c: Dictionary) -> Dictionary:
	return match_for_enemy(c, rival(c))


static func match_for_enemy(c: Dictionary, enemy: Dictionary) -> Dictionary:
	return {"enemy": enemy, "style": "", "weapon": c.weapon, "build": {"body": c.body.duplicate(), "armor": c.armor, "shield": c.shield,
		"make": c.make.duplicate(), "hand": c.get("hand", 0), "skill": c.skill.duplicate()}}


## One day on a body rating.
static func practice(c: Dictionary, j: int) -> bool:
	var k: int = D.LESSONS[j][1]
	if c.days < 1:
		return false
	c.days -= 1
	c.body[k] += rating_adds(c.body[k])
	c.levels[j] += 1
	return true


## What a day adds to a rating. There is no top, only slower going.
static func rating_adds(now: int) -> int:
	return 6 if now < 60 else 4 if now < 70 else 3 if now < 80 else 2 if now < 90 else 1


## What a fight taught, from what was done in it. Returns [[skill, before, after], ...].
static func learn(c: Dictionary, body) -> Array:
	var out := []
	var taught: Dictionary = body.get("taught", {})
	for id in Fencing.SKILLS:
		var was: int = c.skill[id]
		if taught.get(id, 0.0) >= 0.8 and was < 100:
			c.skill[id] = mini(100, was + clampi(roundi(taught[id] * USE * (1 - was / 140.0)), 1, TAUGHT))
			out.append([id, was, c.skill[id]])
	return out


## The same in words, with whatever it opened.
static func teach(c: Dictionary, body) -> Array:
	var before: Dictionary = c.skill.duplicate()
	return learn(c, body).map(func(x): return "%s skill %d to %d" % [Fencing.title(x[0]), x[1], x[2]]) + Fencing.fresh(before, c.skill).map(func(x): return "New: " + x)


## What a day adds to a skill. The better you are, the slower it goes.
static func day_adds(now: int) -> int:
	return mini(100 - now, 8 if now < 50 else 5 if now < 75 else 3)


static func drill(c: Dictionary, id: String) -> bool:
	if c.days < 1 or c.skill[id] >= 100:
		return false
	c.days -= 1
	c.skill[id] += day_adds(c.skill[id])
	return true


static func purchase(c: Dictionary, j: int) -> bool:
	var item: Array = D.STOCK[j]
	if not c.owned[j]:
		if c.coins < item[2]:
			return false
		c.coins -= item[2]
		c.owned[j] = true
	c[item[0]] = item[1]
	if item[0] == "weapon":
		c.make = {}
	return true


## What the smith has on the rack now. It changes after every bout.
static func rack(c: Dictionary) -> Array:
	return Arms.rack(hash([c.seed, c.wins, c.losses, "smith"]))


static func owns(c: Dictionary, piece: Dictionary) -> bool:
	return c.pieces.any(func(x): return x.w == piece.w and x.make == piece.make)


## Buys a piece if it is not owned yet, and takes it in hand.
static func forge(c: Dictionary, piece: Dictionary) -> bool:
	if not owns(c, piece):
		var cost := Arms.price(piece.w, piece.make)
		if c.coins < cost:
			return false
		c.coins -= cost
		c.pieces.append({"w": piece.w, "make": piece.make.duplicate()})
	c.weapon = piece.w
	c.make = piece.make.duplicate()
	return true


## Silver for a bout. The crowd adds a quarter for winning after refusing a surrender.
static func purse(enemy: Dictionary, won: bool, refused := false) -> int:
	return enemy.prize + (ceili(enemy.prize / 4.0) if refused else 0) if won else 6


static func settle(c: Dictionary, enemy: Dictionary, won: bool, cause: String, duration: int, refused := false) -> int:
	var pay := purse(enemy, won, refused)
	c.coins += pay
	c.record.push_front({"name": enemy.name, "won": won, "pay": pay, "cause": cause, "duration": duration, "weapon": c.weapon})
	c["wins" if won else "losses"] += 1
	c.days += DAYS[int(won)]
	return pay


static func withdraw(c: Dictionary, enemy_name: String, duration: int) -> void:
	c.losses += 1
	c.record.push_front({"name": enemy_name, "won": false, "pay": 0, "cause": "withdrawn from the ring", "duration": duration, "weapon": c.weapon})


func save() -> void:
	if path == "":
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	save_failed = file == null
	if file:
		file.store_string(JSON.stringify(data))


func load_saved() -> void:
	if not FileAccess.file_exists(path):
		return
	var x = _whole_numbers(JSON.parse_string(FileAccess.get_file_as_string(path)))
	if _valid(x):
		data = x
		if not x.get("seed") is int:
			x.seed = randi()
		if not x.get("pieces") is Array:
			x.pieces = []
		x.pieces = x.pieces.filter(func(p): return p is Dictionary and p.get("w") in D.DIMENSIONS and _made(p.get("make")))
		if not _made(x.get("make")):
			x.make = {}
		# Fighters saved before skills existed have practiced along the way.
		if not x.get("skill") is Dictionary:
			x.skill = {x.weapon: mini(70, 20 + x.wins * 7), "grapple": 40 if x.get("style") == "Wrestler" else 0}
		for id in Fencing.SKILLS:
			x.skill[id] = clampi(x.skill[id], 0, 100) if x.skill.get(id) is int else 0
		x.hand = 1 if x.get("hand") is int and x.hand == 1 else 0
		if not x.get("days") is int or x.days < 0:
			x.days = 3
		# Classes, techniques and vows are gone. What was learned comes back as days.
		for key in ["tech", "mastered", "vows"]:
			if x.get(key) is Array:
				x.days += 2 * (x[key].size() - int(key == "tech" and not x[key].is_empty()))
		for key in ["i", "style", "past", "tech", "mastered", "vows"]:
			x.erase(key)


static func _made(x) -> bool:
	if not x is Dictionary:
		return false
	for key in x:
		if key not in ["metal", "length", "bulk", "balance"] or not x[key] is int or x[key] < 0 or x[key] >= (5 if key == "metal" else 3):
			return false
	return true


## JSON has no integers, so every number comes back as a float.
static func _whole_numbers(x):
	if x is float:
		return int(x)
	if x is Array:
		return x.map(_whole_numbers)
	if x is Dictionary:
		for key in x:
			x[key] = _whole_numbers(x[key])
	return x


static func _valid(x) -> bool:
	if not x is Dictionary or not x.has_all(["frame", "weapon", "armor", "shield", "coins", "wins", "losses", "owned", "body", "levels", "record"]):
		return false
	for key in ["owned", "body", "levels", "record"]:
		if not x[key] is Array:
			return false
	for key in ["armor", "shield", "coins", "wins", "losses"]:
		if not x[key] is int or x[key] < 0:
			return false
	return x.frame in D.PHYSIQUE and x.weapon in D.WEAPONS and x.armor < D.SUITS.size() and x.body.size() == D.FIELDS.size() \
		and x.owned.size() == D.STOCK.size() and x.levels.size() == D.LESSONS.size()
