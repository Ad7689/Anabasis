extends Control
## Plays the last exchange from the side, at half speed, with the bodies that
## motion.gd moved. It only shows. Nothing here changes a fight.

const K = preload("res://scripts/skeleton.gd")
const LIMBS := [[K.CHEST, K.PELVIS, 5], [K.L_SHOULDER, K.L_ELBOW, 2], [K.L_ELBOW, K.L_HAND, 2], [K.L_HIP, K.L_KNEE, 3], [K.L_KNEE, K.L_FOOT, 2],
	[K.PELVIS, K.R_HIP, 3], [K.R_HIP, K.R_KNEE, 3], [K.R_KNEE, K.R_FOOT, 2], [K.CHEST, K.HEAD, 2], [K.R_SHOULDER, K.R_ELBOW, 2], [K.R_ELBOW, K.R_HAND, 2]]
const CELL := 4.0
const METER := 28.0          ## Cells in a meter.
const SPEED := 20.0          ## Frames a second. The film has forty.
const HOLD := 24             ## Frames the last picture stays before it starts again.

var frames := []
var colors := []             ## One for each body.
var armed := []
var _at := 0.0


func _init(film: Array, inks: Array, weapons: Array) -> void:
	frames = film
	colors = inks
	armed = weapons
	custom_minimum_size = Vector2(600, 270)
	clip_contents = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _process(delta: float) -> void:
	_at += delta * SPEED
	if _at >= frames.size() + HOLD:
		_at = 0
	queue_redraw()


func _draw() -> void:
	if frames.is_empty():
		return
	var ground := size.y - 7 * CELL
	draw_rect(Rect2(Vector2.ZERO, size), Color("241b2c"))
	draw_rect(Rect2(0, ground, size.x, size.y - ground), Color("3b2c40"))
	var p: PackedVector3Array = frames[mini(int(_at), frames.size() - 1)]
	var middle: float = (frames[0][K.PELVIS].x + frames[0][K.N + K.PELVIS].x) / 2
	var put := func(v: Vector3) -> Vector2: return Vector2(roundf((v.x - middle) * METER) + roundf(size.x / 2 / CELL), -roundf(v.y * METER))
	for i in 2:
		var ink: Color = colors[i]
		if armed[i]:
			_line(put.call(p[i * K.N + K.R_HAND]), put.call(p[i * K.N + K.TIP]), 1, Color("d8d4e4"), ground)
		for x in LIMBS:
			var far: bool = x[0] in [K.L_SHOULDER, K.L_ELBOW, K.L_HIP, K.L_KNEE]
			_line(put.call(p[i * K.N + x[0]]), put.call(p[i * K.N + x[1]]), x[2], ink.darkened(0.4) if far else ink, ground)
		_line(put.call(p[i * K.N + K.HEAD]), put.call(p[i * K.N + K.HEAD]), 6, Color("e8b48c"), ground)


## A line of square pixels.
func _line(a: Vector2, b: Vector2, wide: int, ink: Color, ground: float) -> void:
	var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
	for i in n + 1:
		var v := (a.lerp(b, float(i) / maxi(1, n)) - Vector2.ONE * (wide / 2)).round()
		draw_rect(Rect2(v.x * CELL, ground + v.y * CELL, wide * CELL, wide * CELL), ink)
