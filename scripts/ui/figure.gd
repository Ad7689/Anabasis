extends Control
## A body diagram that tells a fighter's whole state. Clicking a region reports it.
## Injured parts turn orange, then red, and are crossed out once they stop working.
## Tired limbs drain from the top. The whole body's fatigue is a number beside it. Blood
## loss turns the skin pale and pools at the feet.
## The figure faces the viewer, so its right arm is on the left side.

signal picked(region: String)

const D = preload("res://scripts/data.gd")
const REGIONS := {
	"head": Rect2(8, 0, 6, 7), "ribs": Rect2(6, 8, 10, 14),
	"R arm": Rect2(2, 8, 3, 10), "L arm": Rect2(17, 8, 3, 10),
	"R hand": Rect2(1.5, 19, 4, 4), "L hand": Rect2(16.5, 19, 4, 4),
	"R leg": Rect2(6, 23, 4.5, 16), "L leg": Rect2(11.5, 23, 4.5, 16),
}

## What each region looks like. Every rectangle gets a dark outline.
const SHAPES := {
	"head": [[9, 0, 4, 7], [8, 1, 6, 5]], "ribs": [[7, 8, 8, 14], [6, 8, 10, 5], [6, 19, 10, 3]],
	"R arm": [[2, 9, 3, 9], [3, 8, 2, 1]], "L arm": [[17, 9, 3, 9], [17, 8, 2, 1]],
	"R hand": [[2, 19, 3, 3], [2, 22, 2, 1]], "L hand": [[17, 19, 3, 3], [18, 22, 2, 1]],
	"R leg": [[6, 23, 4, 14], [5, 37, 5, 2]], "L leg": [[12, 23, 4, 14], [12, 37, 5, 2]],
}

var _cell := 4.0
var _duel
var _fighter
var _targets := []       ## Regions that accept a click as a target.
var _selected := ""
var _hover := ""
var summary := ""       ## Ends every tooltip.


func _init(duel, fighter, targets := [], selected := "", cell := 4.0) -> void:
	_cell = cell
	_duel = duel
	_fighter = fighter
	_targets = targets
	_selected = selected
	custom_minimum_size = Vector2(22, 41) * _cell
	size_flags_vertical = SIZE_SHRINK_BEGIN
	mouse_exited.connect(func():
		_hover = ""
		queue_redraw())


func _at(point: Vector2) -> String:
	for q in REGIONS:
		if Rect2((REGIONS[q].position + Vector2.DOWN) * _cell, REGIONS[q].size * _cell).grow(2).has_point(point):
			return q
	return ""


func _block(x: Array, grow: float, color: Color) -> void:
	draw_rect(Rect2((x[0] - grow) * _cell, (x[1] - grow + 1) * _cell, (x[2] + 2 * grow) * _cell, (x[3] + 2 * grow) * _cell), color)


func _draw() -> void:
	var lost: float = clampf((100 - _fighter.blood) / 60.0, 0, 1)
	if lost > 0.03:
		var wide := ceilf(lost * 11)
		_block([11 - wide, 38, 2 * wide, 2], 0, Color("8c1a1c"))
		_block([11 - wide + 1, 37, 2 * wide - 2, 3], 0, Color("a82222"))
	for q in SHAPES:
		for x in SHAPES[q]:
			_block(x, 1, Color("1d1a24"))
	for q in SHAPES:
		var harm: float = clampf(_fighter.harm[q] / 5.0, 0, 1)
		var fill := Color("8f89b4").lerp(Color("f6f0fa"), lost) if harm == 0 else Color("ec7a34").lerp(Color("d3203c"), harm)
		var gone: bool = _duel.broken(_fighter, q)
		if gone:
			fill = Color("55142e")
		if q == _selected or q == _hover:
			for x in SHAPES[q]:
				_block(x, 0.7, Color("f1b965") if q == _selected else Color("eee4ca"))
		for x in SHAPES[q]:
			_block(x, 0, fill)
		var main: Array = SHAPES[q][0]
		_block([main[0], main[1], 1, main[3]], 0, fill.lightened(0.2))
		_block([main[0] + main[2] - 1, main[1], 1, main[3]], 0, fill.darkened(0.22))
		# The drained part of a tired limb goes dark.
		var drained: float = _fighter.load.get(q, 0.0)
		if drained > 0:
			var level: float = main[1] + roundf(main[3] * clampf(drained / 100.0, 0, 1))
			for y in range(main[1], int(level)):
				var from := 99
				var to := 0
				for x in SHAPES[q]:
					if y >= x[1] and y < x[1] + x[3]:
						from = mini(from, x[0])
						to = maxi(to, x[0] + x[2])
				if to > from:
					_block([from, y, to - from, 1], 0, Color("0e121684"))
		if gone:
			for i in mini(main[2], main[3]):
				var y: int = main[1] + main[3] / 2 - main[2] / 2 + i
				_block([main[0] + i, y, 1, 1], 0, Color("ff6a70"))
				_block([main[0] + main[2] - 1 - i, y, 1, 1], 0, Color("ff6a70"))
	# A face, so it reads as a person looking back.
	for x in [9, 12]:
		_block([x, 3, 1, 1], 0, Color("1d1a24"))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var q := _at(event.position)
		if q != _hover:
			_hover = q
			mouse_default_cursor_shape = CURSOR_POINTING_HAND if q != "" and (_targets.is_empty() or q in _targets) else CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var q := _at(event.position)
		if q != "":
			accept_event()
			picked.emit(q)


func _get_tooltip(at: Vector2) -> String:
	var q := _at(at)
	if q == "":
		return summary
	var hurt: Array = D.ZONES[q].filter(func(x): return _fighter.tissue[x].shock > 0)
	var words: String = D.cap(D.region_name(q)) + " · " + ("Disabled" if _duel.broken(_fighter, q) else "Wounded" if hurt else "Unhurt")
	if hurt:
		words += "\n" + D.cap(", ".join(hurt))
	if q in _targets:
		words += "\nClick to go for it"
	if summary != "":
		words += "\n\n" + summary
	return words
