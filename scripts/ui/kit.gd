extends RefCounted
## Colors, theme and small builders shared by every screen.

const PixelFont = preload("res://scripts/ui/pixel_font.gd")
const INK := Color("111519")
const PAPER := Color("eee4ca")
const MUTED := Color("c8bfa8")
const GOLD := Color("f0c57d")
const TEAL := Color("84d9c9")
const RED := Color("ffab89")
const MINT := Color("90dac5")

## The only font. Text comes in four sizes so every letter keeps square pixels.
static var pixel := PixelFont.build()


static func _step(size: int) -> int:
	return 12 if size < 16 else 16 if size < 20 else 24 if size < 28 else 32


## A frame with stepped corners, a lit top edge and a shaded bottom edge.
static func frame(bg: Color, border: Color, pad: int) -> StyleBoxTexture:
	const N := 12
	const DOT := 2
	var image := Image.create(N, N, false, Image.FORMAT_RGBA8)
	image.fill(bg)
	for i in N:
		image.set_pixel(i, 1, bg.lightened(0.09))
		image.set_pixel(i, N - 2, bg.darkened(0.28))
	for i in N:
		for edge in [Vector2i(i, 0), Vector2i(i, N - 1), Vector2i(0, i), Vector2i(N - 1, i)]:
			image.set_pixelv(edge, border)
	for x in [0, N - 1]:
		for y in [0, N - 1]:
			image.set_pixel(x, y, Color.TRANSPARENT)
			image.set_pixel(1 if x == 0 else N - 2, 1 if y == 0 else N - 2, border)
	image.resize(N * DOT, N * DOT, Image.INTERPOLATE_NEAREST)
	var s := StyleBoxTexture.new()
	s.texture = ImageTexture.create_from_image(image)
	s.set_texture_margin_all(4 * DOT)
	s.set_content_margin_all(pad)
	return s


static func box(bg: Color, border := Color.TRANSPARENT, width := 1, radius := 7, pad := 9) -> StyleBox:
	if radius >= 7 and border.a > 0 and bg.a > 0:
		return frame(bg, border, pad)
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width if border.a > 0 else 0)
	s.set_content_margin_all(pad)
	return s


static func _tick_box(on: bool) -> ImageTexture:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(GOLD if on else MUTED)
	image.fill_rect(Rect2i(1, 1, 14, 14), Color("1a2022"))
	if on:
		image.fill_rect(Rect2i(4, 4, 8, 8), GOLD)
	return ImageTexture.create_from_image(image)


static func make_theme() -> Theme:
	var x := Theme.new()
	x.default_font = pixel
	x.default_font_size = 12
	x.set_constant("line_spacing", "Label", 5)
	x.set_constant("line_separation", "RichTextLabel", 5)
	x.set_color("font_color", "Label", PAPER)
	for type in ["Button", "OptionButton"]:
		x.set_stylebox("normal", type, box(Color("22292b"), Color("3c4342")))
		x.set_stylebox("hover", type, box(Color("2a3235"), Color("59615f")))
		x.set_stylebox("pressed", type, box(Color("3b3024"), Color("f1b965")))
		x.set_stylebox("hover_pressed", type, box(Color("3b3024"), Color("f1b965")))
		x.set_stylebox("disabled", type, box(Color("1a2022"), Color("2c3231")))
		x.set_stylebox("focus", type, box(Color.TRANSPARENT, Color("85ccbb"), 2))
		x.set_color("font_color", type, PAPER)
		x.set_color("font_hover_color", type, PAPER)
		x.set_color("font_focus_color", type, PAPER)
		x.set_color("font_pressed_color", type, Color("ffcc7f"))
		x.set_color("font_hover_pressed_color", type, Color("ffcc7f"))
		x.set_color("font_disabled_color", type, Color("8f918b"))
	x.set_color("font_color", "CheckBox", Color("e8d8b7"))
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		x.set_stylebox(state, "CheckBox", box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 5, 4))
	x.set_stylebox("focus", "CheckBox", box(Color.TRANSPARENT, Color("85ccbb"), 1, 5, 4))
	x.set_color("font_hover_color", "CheckBox", PAPER)
	x.set_icon("unchecked", "CheckBox", _tick_box(false))
	x.set_icon("checked", "CheckBox", _tick_box(true))
	x.set_color("font_pressed_color", "CheckBox", Color("e8d8b7"))
	x.set_color("font_hover_pressed_color", "CheckBox", PAPER)
	x.set_stylebox("panel", "TooltipPanel", box(Color("0c1012"), Color("67533a"), 1, 5, 8))
	x.set_color("font_color", "TooltipLabel", PAPER)
	x.set_constant("v_separation", "PopupMenu", 8)
	x.set_color("default_color", "RichTextLabel", PAPER)
	x.set_constant("separation", "VBoxContainer", 7)
	x.set_constant("separation", "HBoxContainer", 7)
	x.set_stylebox("background", "ProgressBar", box(Color("444748"), Color.TRANSPARENT, 0, 2, 0))
	x.set_stylebox("fill", "ProgressBar", box(Color("d9a354"), Color.TRANSPARENT, 0, 2, 0))
	return x


static func column(gap := 7) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


static func row(children: Array, gap := 7) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	for c in children:
		h.add_child(c)
	return h


static func grid(children: Array, columns: int, gap := 6) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", gap)
	g.add_theme_constant_override("v_separation", gap)
	for c in children:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(c)
	return g


static func text(words: String, size := 14, color := PAPER) -> Label:
	var l := Label.new()
	l.text = words
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", _step(size))
	l.add_theme_color_override("font_color", color)
	return l


## A label that keeps its natural width, for the end of a row.
static func tag(words: String, size := 14, color := PAPER) -> Label:
	var l := text(words, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_horizontal = Control.SIZE_SHRINK_END
	return l


static func heading(words: String, size := 24) -> Label:
	return text(words, size, Color("efc07b"))


## Bold words are set in a brighter color, as the font has one weight.
static func rich(bbcode: String, size := 14, color := PAPER) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("normal_font_size", _step(size))
	l.add_theme_color_override("default_color", color)
	l.text = bbcode.replace("[b]", "[color=#ffe9b8]").replace("[/b]", "[/color]")
	return l


static func paint(words: String, color: Color) -> String:
	return "[color=#%s]%s[/color]" % [color.to_html(false), words]


static func button(words: String, action: Callable, size := 14, selected := false) -> Button:
	var b := Button.new()
	b.text = words
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.y = 36
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(action)
	if selected:
		mark(b, Color("3b3024"), Color("f1b965"), Color("ffcc7f"))
	return b


## Smaller lettering for narrow buttons.
static func plain(b: Button) -> Button:
	b.add_theme_font_size_override("font_size", 12)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var s: StyleBox = b.get_theme_stylebox(state).duplicate() if b.has_theme_stylebox_override(state) else box(Color("2a3235") if state == "hover" else Color("22292b"), Color("59615f") if state == "hover" else Color("3c4342"))
		s.content_margin_left = 3
		s.content_margin_right = 3
		b.add_theme_stylebox_override(state, s)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD
	return b


static func small_button(words: String, action: Callable, size := 14) -> Button:
	var b := button(words, action, size)
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


static func mark(b: Button, bg: Color, border: Color, ink: Color) -> void:
	b.add_theme_stylebox_override("normal", box(bg, border))
	b.add_theme_stylebox_override("hover", box(bg.lightened(0.06), border))
	for state in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(state, ink)


static func primary(words: String, action: Callable) -> Button:
	var b := button(words, action, 17)
	b.custom_minimum_size.y = 46
	mark(b, Color("ecc178"), Color("fac785"), Color("231a14"))
	return b


## A button that holds a column of its own controls and grows to fit them.
static func card(content: Control, action: Callable, bg := Color("22292b"), border := Color("3c4342"), pad := 10) -> MarginContainer:
	var outer := MarginContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := button("", action)
	mark(b, bg, border, PAPER)
	outer.add_child(b)
	var inner := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		inner.add_theme_constant_override("margin_" + side, pad)
	inner.add_child(content)
	outer.add_child(inner)
	_ignore_mouse(inner)
	return outer


static func _ignore_mouse(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for x in c.get_children():
		if x is Control:
			_ignore_mouse(x)


static func panel(content: Control, bg := Color("222225"), border := Color("494341"), pad := 13) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", box(bg, border, 1, 8, pad))
	p.add_child(content)
	return p


## A small caption above a value or a group of controls.
static func label(words: String) -> Label:
	return text(words, 16, Color("efc07b"))


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## One line with a name, a value and a bar underneath.
static func meter(title: String, value: String, percent: float, color := Color("d9a354"), ink := MUTED, back := Color("33393b")) -> VBoxContainer:
	var v := column(2)
	v.add_child(row([text(title, 12, ink), tag(value, 12, ink)]))
	v.add_child(bar(percent, color, back))
	return v


## A banner with a colored edge. Warm for danger, cool for a lull.
static func banner(content: Control, calm := false) -> PanelContainer:
	var p := panel(content)
	var s := box(Color("203231") if calm else Color("382725"), Color("8ed8c8") if calm else Color("e68f6b"), 0, 0, 10)
	s.border_width_left = 3
	p.add_theme_stylebox_override("panel", s)
	return p


static func bar(percent: float, color := Color("d9a354"), back := Color("444748"), height := 6) -> Bar:
	var p := Bar.new()
	p.value = percent
	p.color = color
	p.back = back
	p.custom_minimum_size.y = height
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A meter made of blocks.
class Bar extends Control:
	const BLOCK := 6.0
	var value := 0.0
	var color := Color.WHITE
	var back := Color.BLACK

	func _draw() -> void:
		var n := maxi(1, int(size.x / BLOCK))
		var lit := ceili(n * clampf(value, 0, 100) / 100 - 0.001)
		for i in n:
			var r := Rect2(i * BLOCK, 0, BLOCK - 2, size.y)
			draw_rect(r, color if i < lit else back)
			if i < lit:
				draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), color.lightened(0.3))


static func check(words: String, on: bool, action: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = words
	c.button_pressed = on
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.toggled.connect(action)
	return c


static func options(items: Array, selected: int, action: Callable) -> OptionButton:
	var o := OptionButton.new()
	for x in items:
		o.add_item(x)
	o.selected = selected
	o.custom_minimum_size.y = 34
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.mouse_filter = Control.MOUSE_FILTER_PASS
	o.item_selected.connect(action)
	return o


## A titled section that opens on click. fill runs the first time it opens.
static func fold(title: String, fill: Callable, open := false, toggled := Callable()) -> VBoxContainer:
	var v := column(6)
	var body := column(8)
	var state := {"filled": false}
	var b := button("", func(): pass)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.toggle_mode = true
	b.add_theme_stylebox_override("pressed", box(Color("22292b"), Color("3c4342")))
	b.add_theme_stylebox_override("hover_pressed", box(Color("2a3235"), Color("59615f")))
	b.add_theme_color_override("font_pressed_color", PAPER)
	b.add_theme_color_override("font_hover_pressed_color", PAPER)
	var show := func(on: bool) -> void:
		b.text = ("▾ " if on else "▸ ") + title
		body.visible = on
		if on and not state.filled:
			state.filled = true
			fill.call(body)
	b.toggled.connect(show)
	if toggled.is_valid():
		b.toggled.connect(toggled)
	b.set_pressed_no_signal(open)
	show.call(open)
	v.add_child(b)
	v.add_child(body)
	return v


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
