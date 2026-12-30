extends Control
## One lane of the timing strip: preparation, the moment of action, recovery.

const SPAN := 130.0        ## Ticks across the full width.

var color := Color.WHITE
var act := 0.0             ## Ticks until the action. Zero draws recovery only.
var end := 0.0             ## Ticks until this fighter is free again.
var rival_color := Color("ffab89")
var rival := 0.0           ## The other fighter's moment of action, as a guide line.


func _init(ink: Color) -> void:
	color = ink
	custom_minimum_size = Vector2(120, 16)
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE


func set_times(act_in: float, end_in: float, rival_in := 0.0) -> void:
	act = act_in
	end = end_in
	rival = rival_in
	queue_redraw()


func _x(ticks: float) -> float:
	return minf(1, ticks / SPAN) * size.x


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("1a2022"))
	for i in range(20, int(SPAN), 20):
		draw_rect(Rect2(_x(i), 0, 1, size.y), Color("2f3739"))
	if end > act:
		draw_rect(Rect2(_x(act), 5, _x(end) - _x(act), size.y - 10), Color(color, 0.28))
	if act > 0:
		draw_rect(Rect2(0, 3, _x(act), size.y - 6), Color(color, 0.6))
		draw_rect(Rect2(_x(act) - 3, 0, 4, size.y), color)
	if rival > 0:
		draw_rect(Rect2(_x(rival) - 2, 0, 4, size.y), rival_color)
