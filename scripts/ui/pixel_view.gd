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

	## Drawing only queues a texture, so it has to outlive this call.
	static var _glows := {}

	func glow(x: float, y: float, from: float, to: float, inner: String, outer: String, area: Rect2) -> void:
		var center := (Vector2(x, y) - area.position) / area.size
		var key := [center, from, to, inner, outer, area.size]
		if not _glows.has(key):
			var g := Gradient.new()
			g.set_color(0, Color(inner))
			g.set_color(1, Color(outer))
			g.set_offset(0, from / to)
			var image := GradientTexture2D.new()
			image.gradient = g
			image.width = int(area.size.x)
			image.height = int(area.size.y)
			image.fill = GradientTexture2D.FILL_RADIAL
			image.fill_from = center
			image.fill_to = center + Vector2(to / area.size.x, 0)
			_glows[key] = image
		draw_texture(_glows[key], area.position)

	func push() -> void:
		_stack.append(_at)

	func pop() -> void:
		_at = _stack.pop_back()
		draw_set_transform_matrix(_at)

	func move(x: float, y: float) -> void:
		_at = _at.translated_local(Vector2(x, y))
		draw_set_transform_matrix(_at)

	func turn(angle: float) -> void:
		_at = _at.rotated_local(angle)
		draw_set_transform_matrix(_at)


var _view := SubViewport.new()
var _pen := Pen.new()


## A fixed scale keeps icons small. Zero fills the available width.
func _init(w: int, h: int, paint: Callable, fixed_scale := 0.0) -> void:
	_view.size = Vector2i(w, h)
	_view.transparent_bg = true
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_pen.paint = paint
	_view.add_child(_pen)
	add_child(_view)
	texture = _view.get_texture()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if fixed_scale:
		custom_minimum_size = Vector2(w, h) * fixed_scale
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		resized.connect(func(): custom_minimum_size.y = roundf(size.x * h / w))


func refresh() -> void:
	_pen.queue_redraw()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
