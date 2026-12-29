extends RefCounted
## Every picture in the game, drawn from rectangles on small canvases.
## c is a PixelView.Pen.

const INK := "1b151c"
const SHADOW := "130f16a0"


static func _dice(start: int) -> Callable:
	var state := [start]
	return func(n: int) -> int:
		state[0] = state[0] * 16807 % 2147483647
		return int(state[0] / 2147483647.0 * n)


## The top-down view of a bout, 200 by 108.
static func scene(c, g) -> void:
	var random := _dice(81)
	if g.arena:
		_sand(c, random)
	else:
		_tavern(c, random)
	if g.ash:
		for i in 20:
			c.box(169 + random.call(7), 44 + random.call(7), 1, 1, "b5aba1")
	if g.stool:
		c.disk(48, 63, 7, SHADOW); c.disk(47, 61, 7, INK); c.disk(47, 61, 6, "b27346"); c.box(42, 60, 11, 1, "905332"); c.box(43, 57, 8, 1, "e39e61")
	for y in [16, 92]:
		c.box(47, y - 6, 15, 16, SHADOW); c.box(46, y - 7, 14, 14, INK); c.box(47, y - 6, 12, 12, "695343"); c.box(49, y - 4, 8, 8, "a77046"); c.box(51, y - 2, 4, 4, "704329")
	var at: Dictionary = g.floor_layout()
	_stains(c, g.you)
	_stains(c, g.foe)
	if g.flank != null:
		_fighter(c, g, g.flank, at.cx + 42, at.cy + at.gap, -PI / 2, "734672", "df9ede")
	_fighter(c, g, g.foe, at.cx, at.cy - at.gap, PI, "a33828", "ff9564")
	_fighter(c, g, g.you, at.cx, at.cy + at.gap, 0, "176363", "88edda")
	for i in g.floor_items.size():
		c.push()
		c.move(at.cx + (-22 if i else 22), at.cy + 4)
		c.turn(-1 if i else 1)
		_weapon(c, g.floor_items[i])
		c.pop()
	c.glow(100, 54, 34, 114, "130c1600", "110b18a6", Rect2(0, 0, 200, 108))


static func _tavern(c, random: Callable) -> void:
	c.box(0, 0, 200, 108, "301d20")
	for y in range(0, 108, 6):
		var x: int = -random.call(42)
		while x < 200:
			c.box(x, y, 42, 5, ["754633", "815139", "6c412f", "794937"][random.call(4)])
			c.box(x, y, 42, 1, "945d404f")
			for i in 6:
				c.box(x + random.call(32), y + random.call(4), random.call(10), 1, "3e222531")
			c.box(x + 1, y + 2, 1, 1, "48272a")
			c.box(x + 40, y + 2, 1, 1, "48272a")
			x += 43
	# A faded woven runner, seen straight down.
	c.box(64, 0, 72, 108, "39272b")
	c.box(66, 0, 68, 108, "653233")
	for x in [67, 71, 128, 132]:
		c.box(x, 0, 1, 108, "b6784e")
		for j in range(0, 108, 6):
			c.box(x - 1, j, 3, 2, "95523c")
	for i in 300:
		c.box(73 + random.call(51), random.call(108), random.call(5), 1, "482a2f45")
	for r in [14, 17, 25]:
		for j in range(-r, r + 1):
			for s in [-1, 1]:
				c.box(100 + s * (r - absi(j)), 54 + j, 1, 1, "995145")
	_table(c, 4, 10, 34, 80)
	_mug(c, 14, 24); _mug(c, 27, 59); _mug(c, 10, 65)
	_candle(c, 28, 31); _candle(c, 14, 80)
	c.disk(19, 45, 7, "bd9f77"); c.disk(19, 45, 5, "896c50"); c.box(16, 43, 5, 4, "d38a45")
	_barrel(c, 169, 10); _barrel(c, 188, 17); _barrel(c, 182, 97)
	_table(c, 149, 70, 22, 30)
	_mug(c, 156, 89)
	_candle(c, 163, 78)
	c.box(176, 29, 24, 37, INK)
	for i in 4:
		c.box(177, 30 + i * 9, 5, 8, "78655b"); c.box(183 + i * 5, 30, 4, 5, "95705a"); c.box(183 + i * 5, 60, 4, 5, "95705a")
	for i in 36:
		c.disk(186 + random.call(13), 38 + random.call(19), random.call(3), ["ad4124", "df5626", "ffb439"][random.call(3)])
	_candle(c, 189, 48)


static func _table(c, x: int, y: int, w: int, h: int) -> void:
	c.box(x - 2, y + 1, w + 5, h + 4, SHADOW)
	c.box(x - 1, y - 1, w + 2, h + 2, INK)
	for j in range(0, h, 5):
		c.box(x, y + j, w, 4, "a66034"); c.box(x, y + j, w, 1, "cf8651"); c.box(x + 3, y + j + 2, w - 8, 1, "92522e")


static func _mug(c, x: int, y: int) -> void:
	c.disk(x + 1, y + 2, 3, SHADOW); c.box(x + 2, y, 3, 2, "d3aa70"); c.disk(x, y, 3, "d3ad83"); c.disk(x, y, 2, "542b22"); c.box(x - 1, y - 2, 2, 1, "ffe2a4")


static func _barrel(c, x: int, y: int) -> void:
	c.disk(x + 1, y + 2, 10, SHADOW); c.disk(x, y, 10, INK); c.disk(x, y, 9, "897763"); c.disk(x, y, 8, "583127"); c.disk(x, y, 7, "915633")
	for i in [-4, 0, 4]:
		c.box(x + i, y - 5, 1, 11, "673722")
	c.box(x + 2, y + 3, 2, 2, "332124")


static func _candle(c, x: int, y: int) -> void:
	c.glow(x, y, 1, 32, "ffb349a0", "ff9f2100", Rect2(x - 32, y - 32, 64, 64))
	c.disk(x, y, 3, "a86837"); c.disk(x, y, 2, "fcba48"); c.box(x - 1, y - 1, 2, 3, "fff4ba")


static func _sand(c, random: Callable) -> void:
	c.box(0, 0, 200, 108, "915437")
	for j in 1150:
		c.box(random.call(200), random.call(108), 1 + random.call(4), 1, ["a86440", "724432", "c27b49"][random.call(3)])
	for x in range(-65, 66):
		var y := int(floor(49 * sqrt(1 - x * x / 4225.0) + 0.5))
		for s in [-1, 1]:
			c.box(100 + x, 54 + s * y, 1, 2, "d9a460")
	for side in [-1, 1]:
		for i in 3:
			var x: int = 100 + side * (74 + i * 11)
			c.box(x - 5, 0, 11, 108, "2c2027")
			var y: int = random.call(6)
			while y < 108:
				c.disk(x, y, 4, "15161d"); c.disk(x, y, 3, ["5c3437", "604536", "36444a"][random.call(3)])
				c.box(x - side * 2, y - 2, 3, 4, "b47a55"); c.box(x - side * 2, y - 1, 2, 1, "33202a")
				y += 9
		var rail: int = 100 + side * 66
		c.box(rail, 0, 3, 108, "422425")
		c.box(rail, 0, 1, 108, "d28444")
		for y in [15, 53, 91]:
			c.disk(rail, y, 5, "4e312c"); c.disk(rail, y, 3, "f47723"); c.disk(rail, y, 2, "ffea90")


static func _weapon(c, w: String) -> void:
	match w:
		"": pass
		"dagger":
			c.box(-1, -8, 3, 12, INK); c.box(-1, -8, 2, 7, "cfe6e4"); c.box(-2, -2, 5, 1, "e9b960")
		"mace":
			c.box(-1, -11, 3, 15, INK); c.box(0, -10, 1, 14, "b07446"); c.disk(0, -10, 4, "777980"); c.box(-3, -11, 7, 2, "ededdb"); c.box(0, -14, 1, 9, "c9b492")
		"spear":
			c.box(-1, -21, 3, 29, INK); c.box(0, -20, 1, 27, "deb071"); c.box(-1, -23, 3, 6, "bacbcd"); c.box(0, -25, 1, 7, "ffffff")
		"sabre":
			c.box(-1, -14, 3, 18, INK); c.box(-1, -14, 2, 13, "ccdedd"); c.box(0, -15, 1, 13, "fff8e6"); c.box(-3, -2, 7, 2, "e9b960"); c.box(0, 0, 1, 5, "74492b")
		_:
			c.box(-1, -9, 3, 14, INK); c.box(0, -9, 1, 14, "efa565"); c.box(-2, -10, 8, 5, "36313a"); c.box(0, -10, 6, 4, "a6abb1"); c.box(5, -11, 2, 6, "eee1c7")


static func _fighter(c, g, a, x: float, y: float, facing: float, cloth: String, trim: String) -> void:
	c.push()
	c.move(x, y)
	c.turn(facing)
	c.disk(0, 2, 11, SHADOW)
	if g.out(a) != "" or a.down or (g.top_fighter != null and not is_same(g.top_fighter, a)):
		c.turn(PI / 2)
	for i in [-1, 1]:
		var p := "R arm" if i == 1 else "L arm"
		var works: bool = g.ok(a, p)
		var reach := 0 if not works else 10 if a.hold != null and a.hold.p == p else 6
		c.box(i * 5 - 2, i * 4, 5, 7, "aa4536" if g.broken(a, p[0] + " leg") else INK)
		c.box(i * 8 - 3, -reach, 6, 11, INK)
		c.box(i * 8 - 2, -reach, 4, 10, cloth)
		c.push()
		c.move(i * 9, -reach)
		c.turn(i * (0.28 if g.d else 1.2))
		_weapon(c, a.weap[p])
		c.pop()
		c.disk(i * 9, -reach, 2, "eeb98a" if works else "9c4534")
		if p == "L arm" and g.shielded(a):
			c.disk(i * 10, -reach, 7, INK); c.disk(i * 10, -reach, 6, "be854b"); c.disk(i * 10, -reach, 3, "d7d4bf")
	c.box(-9, -3, 19, 10, INK)
	c.box(-8, -3, 17, 8, cloth)
	for s in [-8, 7]:
		c.box(s - 1, -3, 4, 7, trim); c.box(s - 1, 3, 4, 2, cloth)
	c.box(-6, 5, 13, 3, cloth); c.box(-5, 7, 11, 1, trim)
	c.disk(0, 0, 6, INK); c.disk(0, 0, 5, cloth)
	c.box(-3, -5, 7, 3, "e5a57e"); c.box(-1, -6, 3, 2, "f0c097")
	c.box(-4, -2, 9, 2, trim); c.box(-2, 0, 3, 4, trim); c.box(-4, 1, 2, 2, "30272d")
	if a.blind > g.t:
		c.box(-4, -5, 9, 1, "d4c9b2")
	c.pop()


static func _stains(c, a) -> void:
	for m in a.marks:
		var r := mini(10, 1 + int(sqrt(m.size) * 1.6))
		for i in range(-r, r + 1):
			var width := int(floor(sqrt(r * r - i * i) * 1.25))
			c.box(m.x - width, m.y + i, 2 * width + 1, 1, "64151bf2" if i % 3 else "811b20")
		for i in mini(16, int(ceil(m.size))):
			c.box(m.x + i * 7 % 23 - 11, m.y + i * 13 % 19 - 9, 2, 1, "b22225")


## A shop icon, 26 by 26.
static func icon(c, w: String) -> void:
	if w == "":
		for j in 4:
			var y := 6 + (2 if j % 3 == 0 else 0)
			c.box(4 + j * 4, y, 3, 8, "d99a6d"); c.box(4 + j * 4, y, 3, 2, "f8c893")
		c.box(4, 14, 15, 5, "b26d4e"); c.box(13, 12, 9, 4, "f1ac78"); c.box(7, 19, 11, 4, "8ecfc3")
		return
	c.push()
	c.move(13, 13)
	c.turn(PI / 4)
	var top := -6 if w == "dagger" else -10
	c.box(-1, top, 3, 13 - top, "a8663b")
	match w:
		"hatchet":
			c.box(-3, -11, 11, 6, "a9b9b7"); c.box(5, -12, 3, 9, "e6eee6")
		"mace":
			c.box(-4, -11, 9, 8, "899b9c"); c.box(-2, -13, 5, 12, "c1d2cc"); c.box(-5, -8, 11, 2, "e7c081")
		"spear":
			c.box(-2, -11, 5, 6, "bed1d2"); c.box(-1, -14, 3, 6, "edf1dc"); c.box(-2, -5, 5, 2, "c78a43")
		"sabre", "dagger":
			var y := -13 if w == "sabre" else -7
			c.box(-2, y, 5, 5 - y, "829a9e"); c.box(-2, y, 2, 5 - y, "e4ebdd"); c.box(-1, y - 2, 3, 2, "d8e7e3"); c.box(-5, 4, 11, 2, "eec06f")
	c.pop()


## The arena at dusk above the camp screens, 240 by 52.
static func vista(c) -> void:
	var r := _dice(732)
	for i in 5:
		c.box(0, i * 7, 240, 8, ["493449", "7d4450", "be5e48", "e38954", "ffbf71"][i])
	for i in 40:
		c.box(r.call(240), r.call(28), r.call(34), 1, "ffb27545")
	for y in range(-12, 13):
		var w := int(floor(sqrt(144 - y * y) + 0.5))
		c.box(120 - w, 17 + y, 2 * w + 1, 1, "ffe49e")
	for x in range(0, 240, 3):
		c.box(x, 21 + int(floor(sin(x / 13.0) * 3 + cos(x / 7.0) * 3 + 0.5)) + r.call(4), 4, 30, "834449")
	for x in range(3, 240, 7):
		var y: int = 14 + r.call(15)
		if x > 94 and x < 146:
			continue
		c.box(x, y, 7, 24, "432c39"); c.box(x + 2, y - 4, 3, 5, "432c39"); c.box(x + 3, y - 8, 1, 5, "432c39"); c.box(x + 1, y + 3, 1, 2, "e48752")
	for x in 240:
		var y := 33 - int(floor(pow((x - 120) / 31.0, 2)))
		c.box(x, y, 1, 23, "201d28"); c.box(x, y, 1, 1, "eb9961")
		if x % 6 == 0:
			c.box(x, y - 2 - r.call(3), 3, 5, "2b2028"); c.box(x, y - 2, 1, 1, "e38854")
		c.box(x, y + 5, 1, 2, "78443b"); c.box(x, y + 7, 1, 1, "cb7446")
	for x in [21, 55, 91, 149, 185, 219]:
		var y := 12 - int(absi(120 - x) / 11.0)
		c.box(x, y, 1, 35, "211c28"); c.box(x - 1, y, 3, 2, "ffd67c")
		for j in 8:
			c.box(x - 3 + j, y + 4, 1, 14 - absi(4 - j), "963039" if x < 120 else "1a595d")
		c.box(x, y + 6, 1, 7, "f7b961"); c.box(x - 2, y + 8, 5, 1, "f7b961")
	c.box(103, 27, 35, 25, "372530"); c.box(102, 26, 37, 2, "e69153")
	for j in 7:
		c.box(111 + j, 30 + j, 19 - j * 2, 21 - j, "14141c")
	c.box(111, 36, 19, 16, "14141c")
	for x in [107, 133]:
		c.box(x - 1, 31, 3, 17, "845044"); c.box(x - 2, 35, 5, 4, "d14525"); c.box(x, 32, 1, 6, "ffcb58"); c.box(x - 1, 36, 3, 3, "fff2a1")
	for x in 240:
		var y := 45 + int(absi(x - 120) / 15.0)
		c.box(x, y, 1, 9, "a75738")
		if r.call(3):
			c.box(x, y + r.call(5), 2, 1, "dd914b")
