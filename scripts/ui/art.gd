extends RefCounted
## Every picture in the game, drawn from rectangles on small canvases.
## c is a PixelView.Pen.


static func _dice(start: int) -> Callable:
	var state := [start]
	return func(n: int) -> int:
		state[0] = state[0] * 16807 % 2147483647
		return int(state[0] / 2147483647.0 * n)


# ── The bout ────────────────────────────────────────────────────
# A ring seen from above. Tiles decide where things stand, but the ground does not
# show them. The duel keeps the tile under each fighter, with
# one more tile between you for each range band.
#
# The look: creatures about 16 pixels tall with a dark outline, a few strong
# colors each, highlights that lean pink and shadows that lean violet, bright
# eyes, and a dim plum floor that lets them stand out.

const TILE := 16
const INNER := 7             ## Open tiles along each side.
const SIDE := 8              ## Width of the side walls.
const BACK := 13             ## Height of the back wall. The front wall is only its top.
const SPAN := TILE * INNER + 2 * SIDE
const BESIDE := 7            ## More tiles of ground to the left and right of those.
const PAD := BESIDE * TILE
const WIDE := SPAN + 2 * PAD
const OUTLINE := "1d1a24"

# Four tones each, dark to light.
const TEAL := ["1b4658", "238585", "30b3a7", "8cf1d6"]
const EMBER := ["6a1f3c", "b23636", "e0622e", "ffb45c"]
const PLUM := ["43296a", "7a489e", "a873cc", "e2b6f2"]
const HAIR := [["4a2440", "7a4540", "a8603c", "e09a5e"], ["6a1f3c", "b23a2e", "ec6a2c", "ffb060"], ["8a4f3a", "cf9038", "f6c84e", "fff2a4"], ["2c2644", "464762", "6c6890", "a4a0c8"], ["5e5674", "938ca8", "c8c8de", "f8f0ff"]]
const SKIN := [["8e4f62", "d09088", "f6c8b0", "ffe9e0"], ["74394a", "b06a5e", "de9c76", "fccaa0"], ["482840", "784450", "a86c60", "d89c80"]]
const EYES := ["4a78f0", "46cf8c", "b45cdc", "f0a02c"]

# Sprites are plotted by hand. Each letter is a tone of one material:
# abcd cloth · pqrh skin · wxyz hair · st trim · jkl leather · mno trousers ·
# uvUV wood · g brass · e eye · 1 to 5 metal, dark to bright.
const HEAD := [
	"..yzzyx...",
	".yzzyyxx..",
	".zyyhrrr..",
	".yyxhereq.",
	".xyqrrrrq.",
	"..xqrrrq..",
]
const COIF := [
	"..45543...",
	".4554332..",
	".454hrrr..",
	".443hereq.",
	".343rrrrq.",
	"..33233q..",
]
const HELM := [
	"..45543...",
	".4554332..",
	".45543322.",
	".441111112",
	".4431e1e2.",
	"..3323232.",
]
## Those who are not people: skin, hair, eye and the rows of a head.
const FACES := {
	"jointed": {"skin": ["4a3a5c", "8878a0", "b8a8c8", "e0d4ec"], "hair": ["1c1626", "2a2238", "3c3250", "544870"], "eye": "fff2a4", "rows": ["..yzzyx...", ".yzzyyyx..", ".zyyyyrr..", ".yyyhere..", ".xyyrrrrq.", "..xyrrrq.."]},
	"hollow": {"skin": ["6a4a2c", "b08a48", "d8b868", "f4e0a0"], "hair": ["7a5a2c", "b8923c", "e0c060", "fff0b0"], "eye": "1d1a24", "rows": ["..z.y.z...", ".yzyzyxz..", ".hrrrrrr..", ".rrh1r1rq.", ".qrrrrrrq.", "..q1q1q..."]},
	"listener": {"skin": ["74586c", "c0a0ac", "ead8dc", "ffffff"], "hair": ["74586c", "c0a0ac", "ead8dc", "ffffff"], "eye": "c0a0ac", "rows": ["..hhrrq...", ".hhrrrrq..", ".qhrrrrr..", ".q1hrrrrq.", ".qqrrrrrq.", "..qrr11q.."]},
	"drowned": {"skin": ["1e4450", "3c7478", "62a098", "a4dcc4"], "hair": ["12282c", "1c443c", "2c6450", "4c8c64"], "eye": "e8fff4", "rows": ["..yzzyx...", ".yzzyyyx..", ".zyyhrxr..", ".yyxhereq.", ".xyxrrrrq.", ".x.xqrxq.."]},
}
const TOPKNOT := [".xyz.", ".wyx."]
const TAIL := ["xy.", "wyx", "wyx", ".wy", ".wx", "..w"]
const LONG := ["yy", "yyx", "xyx", "xyx", "wxw", ".w."]
const TUNIC := [
	".dcsttb...",
	"dccctccbb.",
	"dcccccbbb.",
	"accccbbba.",
	".kllgkkj..",
]
const POST := ["VVUv", "VUUu", "VUvu", "4432", "VUUu", "UvUu", "VUUu", "VUvu", "4432", "VUUu", "UvUu", "vvuu"]
const STOOL := ["VVUUUv", "UUvvvu", ".U..u.", ".v..u."]
const BARREL := ["..VUUv..", ".UvvvvU.", "44333221", "VUUvUUvu", "VUUvUUvu", "44333221", "VUUvUUvu", ".vvuvvu."]
const TABLE := ["VVUUU45UUUUUUUUUVUUv", "UUUUv33UUrqUUUvUUUvv", "UvUUUUUUqqqUUUUUUUUv", "VVVVVVVVVVVVVVVVVVVU", "vvvvvvvvvvvvvvvvvvuu", ".Uv..............vu.", ".Uv..............vu."]

static var _baked := {}
static var _frames := {}     ## Finished fighters by everything that shapes them.


## Where the feet of an icon go on a tile.
static func tile(col: float, row: float) -> Vector2:
	return Vector2(SIDE + (col + 0.5) * TILE, BACK + (row + 1) * TILE - 2)


## Where both fighters stand.
static func spots(g) -> Dictionary:
	var out := {"you": tile(g.feet.you.x, g.feet.you.y), "foe": tile(g.feet.foe.x, g.feet.foe.y)}
	if g.flank != null:
		var third: Vector2 = g._tile(g.flank)
		out.flank = tile(third.x, third.y)
	return out


static func _beat(rate: float) -> int:
	return int(Time.get_ticks_msec() / 1000.0 * rate)


static func _palette(cloth: Array, skin: Array, hair: Array, eye: String) -> Dictionary:
	var out := {}
	for x in [["abcd", cloth], ["pqrh", skin], ["wxyz", hair], ["uvUV", ["54304a", "84504e", "b47850", "e4b47c"]],
			["jklt", ["3c2438", "6e4246", "a0664e", "f8e3a0"]], ["mno", ["3a3450", "5a5274", "8079a0"]],
			["12345", ["2c2840", "565c80", "8496b4", "bccbe0", "ffffff"]], ["g", ["ffc83c"]], ["s", ["d8a84c"]], ["e", [eye]]]:
		for i in x[0].length():
			out[x[0][i]] = Color(x[1][i])
	return out


static func _dot(image: Image, x: float, y: float, color) -> void:
	var i := roundi(x)
	var j := roundi(y)
	if i >= 0 and j >= 0 and i < image.get_width() and j < image.get_height():
		image.set_pixel(i, j, color)


static func _plot(image: Image, rows: Array, tones: Dictionary, x: int, y: int) -> void:
	for j in rows.size():
		for i in rows[j].length():
			if tones.has(rows[j][i]):
				_dot(image, x + i, y + j, tones[rows[j][i]])


## Puts a dark pixel beside every edge.
static func _outline(image: Image) -> void:
	var edge := []
	var used := image.get_used_rect().grow(1).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			if image.get_pixel(x, y).a > 0:
				continue
			for v in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var i: int = x + v[0]
				var j: int = y + v[1]
				if i >= 0 and j >= 0 and i < image.get_width() and j < image.get_height() and image.get_pixel(i, j).a > 0:
					edge.append(Vector2i(x, y))
					break
	for p in edge:
		image.set_pixelv(p, Color(OUTLINE))


## Draws a prop with its foot at a point.
static func _prop(c, rows: Array, x: float, y: float) -> void:
	if not _baked.has(rows):
		var image := Image.create(rows[0].length() + 2, rows.size() + 2, false, Image.FORMAT_RGBA8)
		_plot(image, rows, _palette(TEAL, HAIR[1], HAIR[0], EYES[0]), 1, 1)
		_outline(image)
		_baked[rows] = ImageTexture.create_from_image(image)
	var w: int = rows[0].length()
	_shade(c, x + 1, y, w / 2 + 1)
	c.draw_texture(_baked[rows], Vector2(roundf(x) - w / 2 - 1, roundf(y) - rows.size() - 1))


static func _shade(c, x: float, y: float, half: int) -> void:
	c.box(roundf(x) - half, roundf(y) - 1, 2 * half, 1, "1d1a2470"); c.box(roundf(x) - half + 1, roundf(y), 2 * half - 2, 1, "1d1a2470")


# ── Ground ──────────────────────────────────────────────────────

const DIRT := ["46323f", "563f4c", "5b4350", "674d58", "7d6068"]
const GRASS := ["34473f", "42594a", "4f6c50", "78a35c", "b4d86c"]
const WOOD := ["40283a", "5c3a48", "664150", "71495a"]


## The floor, baked once: worn dirt with grass creeping in from the corners.
static func _field(arena: bool) -> ImageTexture:
	var key := "field%s" % arena
	if _baked.has(key):
		return _baked[key]
	var noise := FastNoiseLite.new()
	noise.seed = 81
	noise.frequency = 0.05
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	var image := Image.create(WIDE, SPAN, false, Image.FORMAT_RGBA8)
	var wide := WIDE - 2 * SIDE
	var high := TILE * INNER
	var grass := {}
	for y in high:
		for x in wide:
			var ink: String
			if arena:
				var rim := minf(x, wide - x) + minf(y, high - y)
				if rim < 34 + noise.get_noise_2d(x * 1.6, y * 1.6) * 26 + noise.get_noise_2d(x * 6, y * 6) * 4:
					grass[Vector2i(x, y)] = true
					ink = GRASS[2] if noise.get_noise_2d(x * 1.3 + 300, y * 1.3) < 0.25 else GRASS[1]
				else:
					ink = DIRT[1] if noise.get_noise_2d(x * 0.9 + 90, y * 1.5) > 0.3 else DIRT[2]
			else:
				var plank := y / 5
				var along := x + plank * 17 % 41
				var id := absi(hash(plank * 53 + along / 30))
				ink = WOOD[0] if y % 5 == 4 or along % 30 == 29 else WOOD[3] if y % 5 == 0 and id % 3 == 0 else WOOD[1 + id % 2]
			image.set_pixel(SIDE + x, BACK + y, Color(ink))
	# Lit blades along the edge of the grass, then a few motifs with room between.
	for p in grass:
		if not grass.has(p + Vector2i.DOWN) and p.y < high - 1:
			image.set_pixel(SIDE + p.x, BACK + p.y, Color(GRASS[3 if absi(hash(p)) % 3 else 4]))
			image.set_pixel(SIDE + p.x, BACK + p.y + 1, Color(DIRT[0]))
	var random := _dice(47)
	for i in 95 if arena else 0:
		var p := Vector2i(3 + random.call(wide - 7), 3 + random.call(high - 6))
		var motif: Array
		if grass.has(p):
			motif = [[0, 0, GRASS[3]], [0, -1, GRASS[4]], [2, 0, GRASS[3]], [1, 1, GRASS[3]]] if i % 5 else [[0, 0, "f6c84e"], [1, 0, "fff2a4"], [0, 1, GRASS[3]]]
		else:
			motif = [[[0, 0, DIRT[4]], [1, 0, DIRT[3]], [0, 1, DIRT[0]], [1, 1, DIRT[0]]], [[0, 0, DIRT[3]], [1, 0, DIRT[3]], [2, 0, DIRT[3]]], [[0, 0, DIRT[0]], [1, 0, DIRT[0]], [2, 1, DIRT[0]], [3, 1, DIRT[0]]], [[0, 0, DIRT[3]]]][i % 4]
		for v in motif:
			_dot(image, SIDE + p.x + v[0], BACK + p.y + v[1], Color(v[2]))
	_baked[key] = ImageTexture.create_from_image(image)
	return _baked[key]


## One block of wall seen from above.
static func _block(c, x: int, y: int, w: int, h: int) -> void:
	var n := absi(hash(x * 31 + y * 17))
	c.box(x, y, w, h, OUTLINE)
	c.box(x, y, w - 1, h - 1, ["8a84a8", "918bb0", "837da0"][n % 3])
	c.box(x, y, w - 1, 1, "c0bad8"); c.box(x, y, 1, h - 1, "aaa4c4")
	c.box(x, y + h - 2, w - 1, 1, "625c80")
	if h > 4:
		c.box(x + 2 + n % 3, y + 3 + n % 4, 2, 1, "6f698e")


## Everything that never moves.
static func scenery(c, g) -> void:
	c.draw_texture(_field(g.arena), Vector2.ZERO)
	c.box(0, 0, WIDE, BACK, OUTLINE)
	for row in 2:
		for i in range(-1, WIDE / 8 + 1):
			var x := i * 8 + row * 4
			c.box(x, 5 + row * 4, 7, 3, ["574f74", "61587e", "504869"][absi(hash(i * 7 + row)) % 3]); c.box(x, 5 + row * 4, 7, 1, "746a94")
	for i in INNER + 2 * BESIDE:
		_block(c, SIDE + i * TILE, 0, TILE, 5)
		_block(c, SIDE + i * TILE, SPAN - 3, TILE, 5)
	for i in INNER:
		for x in [0, WIDE - SIDE]:
			_block(c, x, BACK + i * TILE, SIDE, TILE)
	for x in [0, WIDE - SIDE]:
		_block(c, x, 0, SIDE, BACK)
		_block(c, x, SPAN - 3, SIDE, 5)
	c.box(SIDE, BACK, WIDE - 2 * SIDE, 2, "1d1a2458")
	if g.squares:
		# The wall stands where the rules say it does.
		for col in range(-BESIDE, INNER + BESIDE):
			if not g.FLOOR.has_point(Vector2(col, 3)):
				for row in INNER:
					_block(c, SIDE + (col + BESIDE) * TILE, BACK + row * TILE, TILE, TILE)
	c.move(PAD, 0)
	if g.arena:
		return
	# The hearth fills the middle of the back wall.
	var x := SPAN / 2 - 16
	c.box(x, 0, 32, BACK, OUTLINE)
	for j in 3:
		for i in 6:
			var from := maxi(x + 1, x + i * 6 - j % 2 * 3)
			var to := mini(x + 31, x + i * 6 - j % 2 * 3 + 5)
			if to > from:
				c.box(from, 1 + j * 4, to - from, 3, ["9a6a6a", "a87470", "8a5c62"][(i * 7 + j * 5) % 3]); c.box(from, 1 + j * 4, to - from, 1, "cf9a88")
	c.box(x + 7, 3, 18, 10, OUTLINE)
	var corner := tile(6, 6)
	_prop(c, BARREL, corner.x, corner.y)
	_prop(c, TABLE, SIDE + 12, corner.y)


static func _post(c, x: float, y: float) -> void:
	_prop(c, POST, x, y)


static func _flames(c, x: int, y: int, w: int, h: int) -> void:
	var t := _beat(8)
	for i in w:
		var tall: int = h * (4 + (i * 5 + t * 3) % 6) / 10 - absi(i - w / 2) / 2
		if tall >= 1:
			c.box(x + i, y - tall, 1, tall, "d3302c"); c.box(x + i, y - tall * 2 / 3, 1, tall * 2 / 3, "ff8a2a"); c.box(x + i, y - tall / 3, 1, tall / 3, "ffe676")


static func _torch(c, x: int, y: int) -> void:
	c.box(x - 1, y - 4, 4, 5, OUTLINE); c.box(x, y - 4, 2, 4, "b47850"); c.box(x + 1, y - 4, 1, 4, "84504e")
	var f := (_beat(8) + absi(x)) % 3
	c.box(x - 1, y - 6, 4, 3, "d3302c"); c.box(x, y - 7, 2, 4, "ff8a2a"); c.box(x, y - 5, 2, 2, "ffe676"); c.box(x + f - 1, y - 8, 1, 1, "ff8a2a")


## Everything that moves.
## at holds where the fighters are drawn while they walk.
static func scene(c, g, at: Dictionary) -> void:
	c.move(PAD, 0)
	_stains(c, g.you)
	_stains(c, g.foe)
	if g.squares and g.dark:
		# The floor is lost in it. Only those who fight can be made out.
		c.box(-PAD, 0, WIDE, SPAN + 2, "0c0818c8")
	elif g.arena:
		for x in [SIDE + TILE * 1.5, SPAN - SIDE - TILE * 1.5]:
			_torch(c, int(x), 12)
	else:
		_flames(c, SPAN / 2 - 7, BACK, 14, 8)
	if g.ash:
		var random := _dice(81)
		var heap := tile(3, 6)
		for i in 14:
			c.box(heap.x - 4 + random.call(8), heap.y - 3 + random.call(3), 1, 1, ["c5bcd4", "938ca8", "f0eaf8"][i % 3])
	for p in g.posts:
		var foot := tile(p.x, p.y)
		_post(c, foot.x, foot.y)
	if g.stool:
		var s := tile(3, 0)
		_prop(c, STOOL, s.x, s.y)
	var here: Vector2 = at.you
	var there: Vector2 = at.foe
	for i in g.floor_items.size():
		var lies := tile(g.dropped[i].x, g.dropped[i].y)
		_dropped(c, g.floor_items[i], lies.x + 4 * (i % 3), lies.y - 3, i % 2 == 0)
	var left: bool = g.feet.way.x < 0
	var actors := [[g.foe, there, not left, EMBER], [g.you, here, left, TEAL]]
	if g.squares:
		# Each looks where they last turned, so a flank shows.
		for i in 2:
			var looks: float = g.facing["foe" if i == 0 else "you"].x
			if looks != 0:
				actors[i][2] = looks < 0
	if g.top_fighter != null:
		# Whoever is on top straddles the other and is drawn over them.
		var mine := is_same(g.top_fighter, g.you)
		var toward := 1 if mine != left else -1
		if g.squares:
			# On the floor both share the square of whoever is underneath.
			actors[1 if mine else 0][1] = there if mine else here
		actors[1 if mine else 0][1] += Vector2(-5 * toward, -2)
		actors[0 if mine else 1][1] += Vector2(5 * toward, 0)
		if not mine:
			actors.reverse()
	elif here.y < there.y if absf(here.y - there.y) > 1 else g.out(g.you) != "" or g.you.down:
		# Whoever stands nearer the viewer is drawn last.
		actors.reverse()
	if g.flank != null:
		actors.append([g.flank, at.flank, here.x < at.flank.x, PLUM])
		if at.flank.y < maxf(here.y, there.y):
			actors.push_front(actors.pop_back())
	for x in actors:
		_fighter(c, g, x[0], x[1], x[2], x[3])


# ── Fighters ────────────────────────────────────────────────────

const LENGTH := {"dagger": 6, "sabre": 10}   ## Blades only.


## A weapon in a hand. An angle of zero points up and grows clockwise.
static func _weapon(image: Image, w: String, hand: Vector2, angle: float) -> void:
	if w == "":
		return
	var up := Vector2(sin(angle), -cos(angle))
	var side := Vector2(cos(angle), sin(angle))
	var put := func(i: float, across: float, color: String) -> void:
		var p := hand + up * i + side * across
		_dot(image, p.x, p.y, Color(color))
	match w:
		"dagger", "sabre":
			put.call(-1, 0, "84504e")
			for i in range(2, LENGTH[w] + 1):
				put.call(i, 1, "8496b4")
				put.call(i, 0, "ffffff" if i > 3 else "dfe8f4")
			for j in [-1, 0, 1, 2]:
				put.call(1, j, "ffc83c")
		"mace":
			for i in range(-2, 6):
				put.call(i, 0, "b47850" if i % 3 else "e4b47c")
			for i in range(6, 10):
				for j in range(-1, 3):
					put.call(i, j, "ffffff" if i == 8 and j == 0 else "bccbe0" if j < 1 else "8496b4" if i > 6 else "565c80")
			for v in [[10, 0], [7.5, -2], [7.5, 3]]:
				put.call(v[0], v[1], "f4f6ff")
		"stool leg":
			for i in range(-2, 9):
				put.call(i, 0, "b47850" if i % 3 else "84504e")
				if i > 3:
					put.call(i, 1, "84504e")
		"spear":
			for i in range(-5, 11):
				put.call(i, 0, "b47850" if i % 4 else "e4b47c")
			put.call(10, 0, "d3302c")
			for j in [-1, 0, 1]:
				put.call(11, j, "8496b4"); put.call(12, j, "bccbe0")
			put.call(13, 0, "ffffff"); put.call(14, 0, "ffffff")
		_:
			for i in range(-2, 9):
				put.call(i, 0, "b47850" if i % 3 else "e4b47c")
			for i in range(5, 9):
				put.call(i, 1, "565c80"); put.call(i, 2, "bccbe0"); put.call(i, 3, "ffffff")
			put.call(9, 3, "ffffff"); put.call(4, 3, "ffffff")


static func _dropped(c, w: String, x: float, y: float, right: bool) -> void:
	var key := "dropped%s%s" % [w, right]
	if not _baked.has(key):
		var image := Image.create(40, 40, false, Image.FORMAT_RGBA8)
		_weapon(image, w, Vector2(20, 20), 1.25 if right else -1.25)
		_outline(image)
		_baked[key] = ImageTexture.create_from_image(image)
	c.draw_texture(_baked[key], Vector2(roundf(x) - 24, roundf(y) - 20))


static func _limb(image: Image, from: Vector2, to: Vector2, dark: Color, light: Color) -> void:
	var n := maxi(1, int(maxf(absf(to.x - from.x), absf(to.y - from.y))))
	for i in n + 1:
		var p := from.lerp(to, i / float(n)).round()
		_dot(image, p.x, p.y + 1, dark)
		_dot(image, p.x, p.y, light)


## Where a hand is and how its weapon points, in pixels from the top left of the
## body, facing right.
static func _hand(g, a, p: String, near: bool, flat: bool) -> Array:
	var weapon: String = a.weap[p]
	var other: String = a.weap["L arm" if p == "R arm" else "R arm"]
	var shoulder := Vector2(1, 7) if near else Vector2(8, 7)
	if not g.ok(a, p):
		return [shoulder + Vector2(-1 if near else 1, 4), 0.0]
	if a.hold != null and p in [a.hold.p, a.hold.get("extra", "")]:
		return [Vector2(13, 8 if near else 6), 0.6]
	if flat:
		return [shoulder + Vector2(-2 if near else 3, 3), 2.9]
	var hand := Vector2(11, 9)
	var angle := 0.0
	if weapon == "":
		# Fists up, or a free hand at the side.
		hand = (Vector2(9, 9) if near else Vector2(11, 7)) if other == "" else Vector2(0, 11) if near else Vector2(9, 10)
	elif other != "" and near:
		hand = Vector2(-2, 10)
	elif weapon == "spear" and g.ready_point(a):
		angle = 1.2
	elif g.squares and g.lies(a, p) != 0:
		# Drawn back on its own side, or carried across the body by the last swing.
		var own: bool = g.lies(a, p) == (1 if p == "R arm" else -1)
		hand = Vector2(-1, 9) if own else Vector2(13, 10)
		angle = -0.8 if own else 1.3
	return [hand, angle]


## Stands at a point, turned three quarters toward the opponent. Drawn facing
## right, then mirrored. That puts the right arm nearest the viewer when facing
## right and the left arm nearest when facing left, as in life.
static func _fighter(c, g, a, at: Vector2, mirrored: bool, cloth: Array) -> void:
	var beaten: bool = g.out(a) not in ["", "spared after yielding"]
	var above: bool = is_same(g.top_fighter, a)
	var flat: bool = beaten or ((a.down or g.top_fighter != null) and not above)
	var who: int = absi(hash(a.name))
	var mine := is_same(a, g.you)
	var near := "L arm" if mirrored else "R arm"
	var far := "R arm" if mirrored else "L arm"
	# Everything that shapes the picture. The same shape is only drawn once.
	var shape := {
		"cloth": cloth, "mirrored": mirrored, "flat": flat, "beaten": beaten, "above": above, "near": near, "far": far,
		"skin": SKIN[0] if mine else SKIN[who % 3], "hair": HAIR[0] if mine else HAIR[1 + who % 4], "style": 0 if mine else 1 + who / 5 % 2,
		"eye": "2ec8e0" if mine else EYES[who % 4], "suit": a.build.get("armor", 0) if a.build != null else 0,
		"breath": 0 if beaten or flat else (_beat(2.2) + who) % 2,
		"hands": [_hand(g, a, near, true, flat), _hand(g, a, far, false, flat)], "weap": a.weap.duplicate(),
		"works": [g.ok(a, near), g.ok(a, far)], "legs": [g.broken(a, "R leg"), g.broken(a, "L leg")],
		"blood": mini(5, int(a.harm.ribs * 1.5)), "head": a.harm.head >= 1, "blind": a.blind > g.t,
		"shield": g.off_arm(a) if g.shielded(a) else ""}
	if a.build != null and a.build.get("who", {}).has("kind"):
		var face: Dictionary = FACES[a.build.who.kind]
		shape.merge({"kind": a.build.who.kind, "skin": face.skin, "hair": face.hair, "eye": face.eye, "style": 2 if a.build.who.kind in ["jointed", "drowned"] else 0, "cloth": ["1e1a2c", "38304c", "50466c", "7a6c98"]}, true)
	if not _frames.has(shape):
		if _frames.size() > 500:
			_frames.clear()
		_frames[shape] = _draw_fighter(shape)
	_shade(c, at.x, at.y, 8 if flat else 5)
	var corner := Vector2(-28, -37)
	if flat:
		corner = Vector2(-15 if mirrored else -29, -36)
	c.draw_texture(_frames[shape], at + corner)


static func _draw_fighter(s: Dictionary) -> ImageTexture:
	var image := Image.create(56, 44, false, Image.FORMAT_RGBA8)
	var tones := _palette(s.cloth, s.skin, s.hair, s.eye)
	var hurt := [Color("8e1436"), Color("d02a40")]
	var x := 23
	var y: int = 22 + s.breath + (2 if s.above else 0)
	# Legs keep still while the body breathes.
	for i in [1, 0]:
		var leg := ("L leg" if s.mirrored else "R leg") if i == 0 else ("R leg" if s.mirrored else "L leg")
		var bad: bool = s.legs[0 if leg == "R leg" else 1]
		var foot: int = x + (2 if i == 0 else 6)
		var tone: Color = hurt[1] if bad else tones["n" if i == 0 else "m"]
		for j in [33, 34]:
			_dot(image, foot, j, tone); _dot(image, foot + 1, j, hurt[0] if bad else tones.m)
		_dot(image, foot, 35, tones.k); _dot(image, foot + 1, 35, tones.l); _dot(image, foot + 2, 35, tones.k)
	var arm := func(i: int) -> void:
		var hand: Vector2 = s.hands[i][0] + Vector2(x, y)
		var p: String = s.near if i == 0 else s.far
		var works: bool = s.works[i]
		var from := Vector2(x + (1 if i == 0 else 8), y + 7)
		if s.get("kind", "") == "jointed":
			# Out, down and back again before it gets there.
			for v in [Vector2(-5 if i == 0 else 4, -5), Vector2(-7 if i == 0 else 8, 3)]:
				_limb(image, from, Vector2(x + 4, y + 7) + v, tones.q, tones.r)
				from = Vector2(x + 4, y + 7) + v
		_limb(image, from, hand, tones["b" if i == 0 else "a"] if works else hurt[0], tones["d" if i == 0 else "c"] if works else hurt[1])
		_weapon(image, s.weap[p], hand, s.hands[i][1])
		for v in [[0, 0, "h"], [0, 1, "q"], [-1, 0, "r"]]:
			_dot(image, hand.x + v[0], hand.y + v[1], tones[v[2]] if works else hurt[1])
		if p == s.shield:
			_plot(image, [".454.", "45U33", "4UgU3", "43U32", ".332."], tones, int(hand.x) - 2, int(hand.y) - 2)
	arm.call(1)
	if s.style == 0 and s.suit < 2 and not s.has("kind"):
		_plot(image, TAIL, tones, x - 1, y + 3)
	elif s.style == 2 and s.suit < 2:
		_plot(image, LONG, tones, x + 1, y + 3)
	var body := TUNIC.duplicate()
	if s.suit:
		for j in 4:
			for v in [["d", "5"], ["c", "4" if s.suit == 2 else "3"], ["b", "3" if s.suit == 2 else "2"], ["a", "2"]]:
				body[j] = body[j].replace(v[0], v[1])
	_plot(image, body, tones, x, y + 6)
	for i in s.blood:
		_dot(image, x + 2 + i * 3 % 6, y + 7 + i * 2 % 4, hurt[i % 2])
	_plot(image, FACES[s.kind].rows if s.has("kind") and s.suit == 0 else [HEAD, COIF, HELM][s.suit], tones, x, y)
	if s.style == 1 and s.suit == 0:
		_plot(image, TOPKNOT, tones, x + 1, y - 2)
	if s.beaten and s.suit < 2:
		_dot(image, x + 5, y + 3, tones.p); _dot(image, x + 7, y + 3, tones.p)
	if s.head:
		for v in [[7, 1], [7, 2], [8, 3], [6, 1]]:
			_dot(image, x + v[0], y + v[1], hurt[1])
	if s.blind:
		for i in range(1, 9):
			_dot(image, x + i, y + 3, Color("f0eaf8"))
	arm.call(0)
	_outline(image)
	if s.flat:
		# On the back, head away from the opponent.
		image.rotate_90(COUNTERCLOCKWISE)
	if s.mirrored:
		image.flip_x()
	return ImageTexture.create_from_image(image)


## Flat ragged pools with loose drops around them.
static func _stains(c, a) -> void:
	for m in a.marks:
		var at := tile(m.x, m.y)
		var r := mini(5, int(sqrt(m.size) * 0.9))
		for i in range(-r, r + 1):
			var width := int(sqrt(r * r - i * i) * 1.5) + (absi(hash(i * 13 + int(at.x))) % 2 if r > 1 else 0)
			c.box(at.x - width, at.y + i, 2 * width + 1, 1, "8e1436")
			if width > 1 and i < r - 1:
				c.box(at.x - width + 1, at.y + i, 2 * width - 2, 1, "b81c3c")
		for i in mini(9, 1 + int(m.size)):
			var h := absi(hash(i * 71 + int(at.x) * 3))
			c.box(at.x + h % 21 - 10, at.y + h / 21 % 11 - 5, 1 + int(i % 4 == 0), 1, "b81c3c" if i % 2 else "8e1436")


# ── Menus ───────────────────────────────────────────────────────

const ICONS := {
	"": [
		"..............",
		"..hh.hh.hh....",
		".hrrhrrhrrhh..",
		".hrrhrrhrrhrr.",
		".rrqrrqrrqrrq.",
		".rrqrrqrrqrrq.",
		".qqpqqpqqprrq.",
		".hhrrrrrrqrqq.",
		".hrrrrrrrqqq..",
		"..qqqqqqrrq...",
		"...rrrrrrq....",
		"...ttstts.....",
		"...dcccbb.....",
		"...dcccba....."],
	"dagger": [
		"..............",
		"..........55..",
		".........554..",
		"........5543..",
		".......5543...",
		"..g...5543....",
		"..gg.5543.....",
		"...gg543......",
		"....gg3.......",
		"...UVgg.......",
		"..UVu.gg......",
		".gUu..........",
		".gg...........",
		".............."],
	"sabre": [
		"...........555",
		"..........5554",
		".........55543",
		"........55543.",
		".......55543..",
		"......55543...",
		".....55543....",
		".g..55543.....",
		".gg55543......",
		"..gg543.......",
		"..Ugg3........",
		".UVugg........",
		"gUu..gg.......",
		"gg............"],
	"hatchet": [
		"......44......",
		".....4433..UV.",
		"....44333.UVU.",
		"...5443332VUu.",
		"...554333VUu..",
		"...55443VUu2..",
		"....554VUu22..",
		".....5VUu.....",
		".....VUu......",
		"....VUu.......",
		"...VUu........",
		"..VUu.........",
		".VUu..........",
		".Uu..........."],
	"mace": [
		"........5.....",
		".......444.4..",
		".....5455433..",
		"......554433.4",
		".....45444332.",
		"......4433322.",
		".....gg33222..",
		".....VggU2.2..",
		"....VUugg.....",
		"...VUu........",
		"..VUu.........",
		".VUu..........",
		"gUu...........",
		"gg............"],
	"spear": [
		"..........4555",
		".........45554",
		".........55543",
		".........g543.",
		"........Vgg...",
		".......VUug...",
		"......VUu.....",
		".....VUu......",
		"....VUu.......",
		"...VUu........",
		"..VUu.........",
		".VUu..........",
		"VUu...........",
		"Uu............"],
}


## A shop icon, 16 by 16.
static func icon(c, w: String) -> void:
	var key := "icon" + w
	if not _baked.has(key):
		var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		_plot(image, ICONS[w], _palette(TEAL, SKIN[0], HAIR[0], EYES[0]), 1, 1)
		_outline(image)
		_baked[key] = ImageTexture.create_from_image(image)
	c.draw_texture(_baked[key], Vector2.ZERO)


## A fighter at rest, for pictures outside a bout.
static func _extra(c, x: float, y: float, mirrored: bool, cloth: Array, look: int, weapon: String, suit := 0) -> void:
	var key := "extra%d%s%d" % [look, weapon, suit]
	if not _baked.has(key):
		_baked[key] = _pose_extra(mirrored, cloth, look, weapon, suit)
	_shade(c, x, y, 5)
	c.draw_texture(_baked[key], Vector2(x - 28, y - 37))


static func _pose_extra(mirrored: bool, cloth: Array, look: int, weapon: String, suit: int) -> ImageTexture:
	var near := "L arm" if mirrored else "R arm"
	var far := "R arm" if mirrored else "L arm"
	var held := {near: "", far: ""}
	held["R arm"] = weapon
	var armed := [Vector2(11, 9), 0.0]
	return _draw_fighter({
		"cloth": cloth, "mirrored": mirrored, "flat": false, "beaten": false, "above": false, "near": near, "far": far,
		"skin": SKIN[look % 3], "hair": HAIR[look], "style": look % 3, "eye": "2ec8e0" if look == 0 else EYES[look - 1], "suit": suit,
		"breath": 0, "hands": [[Vector2(0, 11), 0.0] if mirrored else armed, armed if mirrored else [Vector2(9, 10), 0.0]],
		"weap": held, "works": [true, true], "legs": [false, false], "blood": 0, "head": false, "blind": false,
		"shield": ""})


## The arena at dusk above the camp screens, 240 by 52. Wide windows crop the
## top and bottom, so everything that matters is near the middle.
static func vista(c) -> void:
	var r := _dice(732)
	for i in 5:
		c.box(0, i * 6, 240, 7, ["33264c", "4a2f5e", "76406e", "b2546e", "ee8a72"][i])
	for i in 26:
		c.box(r.call(240), r.call(28), 6 + r.call(22), 1, "ffb8a03c")
	for y in range(-13, 14):
		var w := int(sqrt(182 - y * y))
		c.box(120 - w, 17 + y, 2 * w, 1, "ffd89a")
		if absi(y) < 11:
			w = int(sqrt(122 - y * y))
			c.box(120 - w, 17 + y, 2 * w, 1, "fff0c8")
	# The town, two layers deep.
	for x in range(0, 240, 5):
		c.box(x, 19 + r.call(5), 5, 20, "7c456e")
	for x in range(1, 240, 9):
		var y: int = 13 + r.call(9)
		if x > 88 and x < 146:
			continue
		c.box(x, y, 8, 26, "4a2f5e"); c.box(x, y, 8, 1, "8a5688")
		if r.call(3) == 0:
			c.box(x + 2, y - 3, 4, 3, "4a2f5e"); c.box(x + 3, y - 5, 2, 2, "4a2f5e")
		c.box(x + 2 + r.call(3), y + 3, 1, 2, "ffc86a")
	# Spectators leaning on the wall.
	for x in range(2, 238, 6):
		if x > 98 and x < 138:
			continue
		var y: int = 21 + r.call(2)
		var hair: Array = HAIR[r.call(5)]
		var skin: Array = SKIN[r.call(3)]
		var coat: Array = [TEAL, EMBER, PLUM][r.call(3)]
		c.box(x - 1, y - 1, 6, 8, OUTLINE)
		c.box(x, y, 4, 2, hair[2]); c.box(x, y, 2, 1, hair[3]); c.box(x, y + 2, 4, 2, skin[2])
		c.box(x + r.call(2), y + 2, 1, 1, OUTLINE); c.box(x + 3, y + 2, 1, 1, OUTLINE)
		c.box(x, y + 4, 4, 3, coat[1]); c.box(x, y + 4, 4, 1, coat[2])
	# The ring wall, in the same stone as the bout.
	c.box(0, 26, 240, 14, OUTLINE)
	for row in 2:
		for i in range(-1, 31):
			var x := i * 8 + row * 4
			c.box(x, 32 + row * 4, 7, 3, ["574f74", "61587e", "504869"][absi(hash(i * 7 + row)) % 3]); c.box(x, 32 + row * 4, 7, 1, "746a94")
	for i in 15:
		_block(c, i * 16, 26, 16, 6)
	for x in [16, 48, 80, 160, 192, 224]:
		var tones: Array = EMBER if x < 120 else TEAL
		c.box(x - 5, 26, 10, 11, OUTLINE); c.box(x - 3, 37, 6, 2, OUTLINE); c.box(x - 1, 39, 2, 1, OUTLINE)
		c.box(x - 4, 27, 8, 10, tones[1]); c.box(x - 2, 37, 4, 1, tones[1]); c.box(x - 4, 27, 2, 10, tones[2]); c.box(x - 4, 27, 8, 1, tones[3])
		c.box(x - 1, 29, 2, 6, "ffc83c"); c.box(x - 2, 31, 4, 1, "ffc83c")
	# The gate.
	c.box(102, 16, 36, 24, OUTLINE)
	for j in 6:
		for i in 6:
			var from := maxi(103, 100 + i * 8 - j % 2 * 4)
			var to := mini(137, 107 + i * 8 - j % 2 * 4)
			if to > from:
				c.box(from, 17 + j * 4, to - from, 3, ["8a84a8", "918bb0", "837da0"][(i * 7 + j * 5) % 3]); c.box(from, 17 + j * 4, to - from, 1, "c0bad8")
	c.box(100, 13, 40, 4, OUTLINE); c.box(101, 14, 38, 2, "a8a2c4"); c.box(101, 14, 38, 1, "dcd6ee")
	for y in 18:
		var w := mini(9, 5 + y * 2)
		c.box(120 - w, 22 + y, 2 * w, 1, OUTLINE)
	for x in [114, 119, 124]:
		c.box(x, 24, 2, 16, "464762"); c.box(x, 24, 1, 16, "5e718e")
	for y in [28, 34]:
		c.box(111, y, 18, 1, "5e718e")
	for x in [105, 133]:
		_torch(c, x, 31)
	# The ground, with the bout about to start.
	c.box(0, 40, 240, 12, DIRT[2]); c.box(0, 40, 240, 1, DIRT[0])
	for i in 34:
		c.box(r.call(240), 42 + r.call(9), 2 + r.call(7), 1, DIRT[1] if i % 3 else DIRT[3])
	for i in 22:
		var x: int = r.call(66) + (0 if i % 2 else 174)
		c.box(x, 42, 3, 1, GRASS[2]); c.box(x, 41, 1, 1, GRASS[3]); c.box(x + 2, 41, 1, 1, GRASS[4])
	_extra(c, 90, 43, false, TEAL, 0, "sabre")
	_extra(c, 150, 43, true, EMBER, 2, "hatchet")
	_extra(c, 34, 43, false, PLUM, 4, "spear", 1)
	_extra(c, 206, 43, true, PLUM, 3, "mace", 2)
