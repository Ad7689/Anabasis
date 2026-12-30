extends TextureRect
## A low resolution canvas scaled up with hard pixel edges.

class Pen extends Node2D:
	var paint: Callable
	var _stack: Array[Transform2D] = []
	var _at := Transform2D.IDENTITY

	func _draw() -> void:
		_stack.clear()
		_at = Transform2D.IDENTITY
		if paint.is_valid():
			paint.call(self)

	func box(x: float, y: float, w: float, h: float, color: String) -> void:
		draw_rect(Rect2(x, y, w, h), Color(color))

	func disk(x: float, y: float, r: int, color: String) -> void:
		for j in range(-r, r + 1):
			var dx := int(floor(sqrt(r * r - j * j) + 0.5))
			box(x - dx, y + j, 2 * dx + 1, 1, color)

	func push() -> void:
		_stack.append(_at)

	func pop() -> void:
		_at = _stack.pop_back()
		draw_set_transform_matrix(_at)

	func move(x: float, y: float) -> void:
		_at = _at.translated_local(Vector2(x, y))
		draw_set_transform_matrix(_at)

	## Mirrors left and right.
	func flip() -> void:
		_at = _at.scaled_local(Vector2(-1, 1))
		draw_set_transform_matrix(_at)

	func turn(angle: float) -> void:
		_at = _at.rotated_local(angle)
		draw_set_transform_matrix(_at)


var _view := SubViewport.new()
var _pen := Pen.new()
var _back: Pen = null       ## Scenery that is only drawn when it changes.


## The picture is shown at a fixed scale.
func _init(w: int, h: int, paint: Callable, fixed_scale: float, scenery := Callable()) -> void:
	_view.size = Vector2i(w, h)
	_view.transparent_bg = true
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	if scenery.is_valid():
		_back = Pen.new()
		_back.paint = scenery
		_view.add_child(_back)
	_pen.paint = paint
	_view.add_child(_pen)
	add_child(_view)
	texture = _view.get_texture()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(w, h) * fixed_scale
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Fills the available width at this height and crops what does not fit.
func as_banner(height: float) -> TextureRect:
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	custom_minimum_size = Vector2(0, height)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return self


func refresh() -> void:
	_pen.queue_redraw()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func refresh_scenery() -> void:
	_back.queue_redraw()
	refresh()
