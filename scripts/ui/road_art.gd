extends RefCounted
## The road from left to right, 400 by 104 pixels, in the colors of the arena.

const Art = preload("res://scripts/ui/art.gd")
const Journey = preload("res://scripts/journey.gd")
const WIDE := 400
const HIGH := 104
const LAND := 34           ## Where the sky ends.


static func spot(run: Dictionary, column: int, row: int) -> Vector2:
	if column < 0:
		return Vector2(13, 74)
	var n: int = run.map[column].size()
	return Vector2(50 + column * 46, 74 if n == 1 else [65, 92][row] if n == 2 else [58, 79, 100][row])


static func paint(c, run) -> void:
	var r := Art._dice(732 if run == null else absi(run.seed) % 9000 + 1)
	for i in 5:
		c.box(0, i * 7, WIDE, 8, ["33264c", "4a2f5e", "76406e", "b2546e", "ee8a72"][i])
	for i in 30:
		c.box(r.call(WIDE), r.call(26), 6 + r.call(26), 1, "ffb8a03c")
	for y in range(-11, 12):
		var w := int(sqrt(130 - y * y))
		c.box(352 - w, 22 + y, 2 * w, 1, "ffd89a" if absi(y) > 8 else "fff0c8")
	# Hills, far and near.
	for layer in 2:
		var high := 12.0 - layer * 5
		var phase: float = r.call(60)
		for x in range(0, WIDE, 2):
			var y := int(LAND - high / 2 - high / 2 * sin((x + phase * 7) / (31.0 - layer * 9)) * cos(x / 53.0 + phase))
			c.box(x, y, 2, LAND - y + 1, ["6a3f70", "463058"][layer])
			c.box(x, y, 2, 1, ["8f5a86", "654672"][layer])
	# The land.
	c.box(0, LAND, WIDE, HIGH - LAND, Art.GRASS[1])
	c.box(0, LAND, WIDE, 1, Art.GRASS[4])
	c.box(0, LAND + 1, WIDE, 1, Art.GRASS[3])
	for i in 120:
		var x: int = r.call(WIDE)
		var y: int = LAND + 3 + r.call(HIGH - LAND - 4)
		if i % 3:
			c.box(x, y, 3 + r.call(8), 1, Art.GRASS[i % 2 * 2])
		else:
			c.box(x, y, 1, 1, Art.GRASS[3]); c.box(x + 1, y - 1, 1, 1, Art.GRASS[4]); c.box(x + 2, y, 1, 1, Art.GRASS[3])
	if run == null or run.map.is_empty():
		_track(c, Vector2(0, 78), Vector2(WIDE, 74), 2)
		_tree(c, 96, 60); _tree(c, 262, 97); _town(c, 322, 72)
		Art._extra(c, 150, 79, false, Art.TEAL, 0, "sabre" if run == null or run.c == null else run.c.weapon)
		return
	# Roads are worn where you walked and bright where you can go next.
	var on := Journey.ahead(run) if run.phase == "road" else []
	for i in range(-1, run.map.size() - 1):
		for row in (1 if i < 0 else run.map[i].size()):
			for j in Journey.ahead(run, i, row):
				var walked: bool = (i < 0 or run.map[i][row].went) and run.map[i + 1][j].went
				_track(c, spot(run, i, row), spot(run, i + 1, j), 2 if walked else 1 if i == run.at and row == run.row and j in on else 0)
	for i in run.map.size():
		for row in run.map[i].size():
			var at := spot(run, i, row)
			var open: bool = i == run.at + 1 and row in on
			if open:
				c.box(at.x - 13, at.y - 2, 26, 4, "ffe08a"); c.box(at.x - 11, at.y - 3, 22, 6, "ffe08a")
				c.box(at.x - 11, at.y - 1, 22, 3, Art.DIRT[3])
			var node: Dictionary = run.map[i][row]
			match node.kind:
				"town": _town(c, at.x, at.y)
				"people": _camp(c, at.x, at.y)
				"strange": _stones(c, at.x, at.y)
				"fight": _flag(c, at.x, at.y)
				"end": _tower(c, at.x, at.y)
	var you := spot(run, run.at, run.row)
	Art._extra(c, you.x + (0 if run.at < 0 else -12), you.y + 3, false, Art.TEAL, 0, run.c.weapon, run.c.armor)


static func _track(c, from: Vector2, to: Vector2, kind: int) -> void:
	var n := int(from.distance_to(to) / 2)
	for i in n + 1:
		var p := from.lerp(to, float(i) / maxi(1, n)).round()
		p.y += roundi(sin(p.x / 9.0))
		if kind == 2:
			c.box(p.x - 1, p.y, 4, 3, Art.DIRT[3]); c.box(p.x - 1, p.y + 2, 4, 1, Art.DIRT[0])
		elif i % 4 < 2:
			c.box(p.x, p.y, 2, 2, "ffe08a" if kind == 1 else Art.DIRT[1])


static func _tree(c, x: int, y: int) -> void:
	Art._shade(c, x, y, 5)
	c.box(x - 1, y - 6, 3, 7, Art.OUTLINE); c.box(x, y - 6, 1, 6, "b47850")
	c.disk(x, y - 11, 7, Art.OUTLINE); c.disk(x, y - 11, 6, Art.GRASS[2]); c.disk(x - 1, y - 13, 3, Art.GRASS[3]); c.box(x - 3, y - 16, 3, 1, Art.GRASS[4])


static func _house(c, x: int, y: int, roof: Array) -> void:
	c.box(x - 6, y - 9, 13, 10, Art.OUTLINE); c.box(x - 5, y - 8, 11, 8, "d8b48c"); c.box(x - 5, y - 2, 11, 2, "a87858")
	for i in 6:
		c.box(x - 2 - i, y - 15 + i, 5 + 2 * i, 2, Art.OUTLINE)
	for i in 5:
		c.box(x - 1 - i, y - 14 + i, 3 + 2 * i, 1, roof[2 if i % 2 else 1])
	c.box(x - 1, y - 14, 3, 1, roof[3])
	c.box(x - 1, y - 5, 3, 5, Art.OUTLINE); c.box(x + 3, y - 6, 2, 2, "ffe08a")


static func _town(c, x: int, y: int) -> void:
	Art._shade(c, x, y, 11)
	_house(c, x + 7, y - 3, Art.PLUM)
	_house(c, x - 4, y, Art.EMBER)


static func _camp(c, x: int, y: int) -> void:
	Art._shade(c, x, y, 9)
	for i in 11:
		c.box(x - 1 - i * 0.6, y - 12 + i, 3 + int(i * 1.2), 2, Art.OUTLINE)
	for i in 9:
		c.box(x - int(i * 0.6), y - 10 + i, 1 + int(i * 1.2), 1, Art.TEAL[1]); c.box(x - int(i * 0.6), y - 10 + i, 1 + int(i * 0.5), 1, Art.TEAL[2])
	c.box(x, y - 5, 2, 5, Art.OUTLINE)
	c.box(x + 9, y - 3, 3, 3, "d3302c"); c.box(x + 10, y - 5, 1, 4, "ff8a2a"); c.box(x + 10, y - 2, 1, 1, "ffe676"); c.box(x + 8, y, 5, 1, Art.OUTLINE)


## Three standing stones with nothing good between them.
static func _stones(c, x: int, y: int) -> void:
	c.disk(x, y - 1, 10, "2a1838"); c.disk(x, y - 1, 7, "180c26")
	for s in [[-9, 14], [5, 17], [-2, 20]]:
		c.box(x + s[0], y - s[1], 6, s[1] + (2 if s[0] else -3), Art.OUTLINE)
		c.box(x + s[0] + 1, y - s[1] + 1, 4, s[1] - (0 if s[0] else 5), "6c6488"); c.box(x + s[0] + 1, y - s[1] + 1, 1, s[1] - (0 if s[0] else 5), "9a90b8")
	c.box(x - 2, y - 4, 2, 2, "d48cff"); c.box(x + 3, y - 4, 2, 2, "d48cff")


static func _flag(c, x: int, y: int) -> void:
	Art._shade(c, x, y, 5)
	c.box(x - 2, y - 17, 3, 18, Art.OUTLINE); c.box(x - 1, y - 16, 1, 16, "b47850")
	c.box(x + 1, y - 17, 11, 9, Art.OUTLINE); c.box(x + 1, y - 16, 10, 7, Art.EMBER[1]); c.box(x + 1, y - 16, 10, 1, Art.EMBER[3]); c.box(x + 9, y - 13, 3, 2, Art.GRASS[1])
	c.box(x + 4, y - 14, 3, 3, "ffe08a"); c.box(x + 5, y - 15, 1, 5, "ffe08a")


static func _tower(c, x: int, y: int) -> void:
	Art._shade(c, x, y, 12)
	c.box(x - 9, y - 28, 19, 29, Art.OUTLINE)
	for j in 7:
		for i in 3:
			c.box(x - 8 + i * 6 - j % 2 * 2 * int(i > 0), y - 27 + j * 4, 5, 3, ["8a84a8", "918bb0", "837da0"][(i + j) % 3])
	for i in 3:
		c.box(x - 10 + i * 8, y - 33, 5, 6, Art.OUTLINE); c.box(x - 9 + i * 8, y - 32, 3, 4, "a8a2c4")
	c.box(x - 3, y - 11, 7, 12, Art.OUTLINE); c.box(x - 2, y - 21, 5, 4, "ffc86a")
	Art._torch(c, x - 7, y - 6); Art._torch(c, x + 6, y - 6)
