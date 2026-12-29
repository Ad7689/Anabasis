extends RefCounted
## The purse and owned kit live outside the reversible combat timeline.
## This file holds the arena rules and the save file. It draws nothing.

const D = preload("res://scripts/data.gd")

var path := "user://arena.json"
var data = null            ## null until a fighter is chosen.
var save_failed := false


static func new_career(i: int) -> Dictionary:
	var entrant: Array = D.ENTRANTS[i]
	var weapon: String = entrant[2]
	return {"i": i, "style": entrant[0], "frame": entrant[1], "weapon": weapon, "armor": 0, "shield": 0,
		"coins": 20 if weapon != "" else 32, "wins": 0, "losses": 0,
		"owned": D.STOCK.map(func(s): return s[2] == 0 or (s[0] == "weapon" and s[1] == weapon)),
		"body": D.PHYSIQUE[entrant[1]].duplicate(), "levels": D.LESSONS.map(func(_l): return 0), "record": []}


## The next opponent. After eight wins, title challengers repeat and grow stronger.
static func rival(c: Dictionary) -> Dictionary:
	var n: int = c.wins
	var defense := maxi(0, n - 7)
	var row: Array = D.LADDER[n if n < 8 else 4 + (n - 8) % 4]
	var boost: int = [-20, -12, -8, -4, 4, 8, 12, 24][n] if n < 8 else mini(36, 24 + defense * 3)
	var body: Array = D.PHYSIQUE[row[4]].duplicate()
	for j in range(3, body.size()):
		body[j] = clampi(body[j] + boost, 15, 95)
	return {"name": row[0], "title": row[1], "weapon": row[2], "frame": row[4], "prize": row[8] + defense * 8, "note": row[9],
		"build": {"style": row[3], "body": body, "armor": 2 if defense else row[5], "shield": 1 if defense else row[6], "study": row[7],
			"past": (2 if row[2] == "spear" else 4) if n >= 5 else 0}}


static func match_for(c: Dictionary) -> Dictionary:
	return {"enemy": rival(c), "style": c.style, "weapon": c.weapon, "build": {"body": c.body.duplicate(), "armor": c.armor, "shield": c.shield}}


static func lesson_cost(c: Dictionary, j: int) -> int:
	return 10 + c.levels[j] * 6


static func practice(c: Dictionary, j: int) -> bool:
	var cost := lesson_cost(c, j)
	var k: int = D.LESSONS[j][1]
	if c.coins < cost or c.body[k] >= 95:
		return false
	c.coins -= cost
	c.body[k] = mini(95, c.body[k] + 6)
	c.levels[j] += 1
	return true


static func purchase(c: Dictionary, j: int) -> bool:
	var item: Array = D.STOCK[j]
	if not c.owned[j]:
		if c.coins < item[2]:
			return false
		c.coins -= item[2]
		c.owned[j] = true
	c[item[0]] = item[1]
	return true


static func settle(c: Dictionary, enemy: Dictionary, won: bool, cause: String, duration: int) -> int:
	var pay: int = enemy.prize if won else 6
	c.coins += pay
	c.record.push_front({"name": enemy.name, "won": won, "pay": pay, "cause": cause, "duration": duration, "weapon": c.weapon})
	c["wins" if won else "losses"] += 1
	return pay


static func withdraw(c: Dictionary, enemy_name: String, duration: int) -> void:
	c.losses += 1
	c.record.push_front({"name": enemy_name, "won": false, "pay": 0, "cause": "withdrawn from the ring", "duration": duration, "weapon": c.weapon})


func save() -> void:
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
	if not x is Dictionary or not x.has_all(["i", "style", "frame", "weapon", "armor", "shield", "coins", "wins", "losses", "owned", "body", "levels", "record"]):
		return false
	for key in ["owned", "body", "levels", "record"]:
		if not x[key] is Array:
			return false
	for key in ["armor", "shield", "coins", "wins", "losses"]:
		if not x[key] is int or x[key] < 0:
			return false
	return x.style in D.STYLES and x.weapon in D.WEAPONS and x.armor < D.SUITS.size() and x.body.size() == D.FIELDS.size() \
		and x.owned.size() == D.STOCK.size() and x.levels.size() == D.LESSONS.size()
