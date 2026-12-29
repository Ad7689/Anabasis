extends RefCounted
## Colors, theme and small builders shared by every screen.

const INK := Color("111519")
const PAPER := Color("eee4ca")
const MUTED := Color("c8bfa8")
const GOLD := Color("f0c57d")
const TEAL := Color("84d9c9")
const RED := Color("ffab89")
const MINT := Color("90dac5")

static var sans := _font(["Segoe UI", "Roboto", "Helvetica Neue", "sans-serif"], 400)
static var sans_bold := _font(["Segoe UI", "Roboto", "Helvetica Neue", "sans-serif"], 700)
static var serif := _font(["Georgia", "Noto Serif", "serif"], 400)
static var serif_bold := _font(["Georgia", "Noto Serif", "serif"], 700)


static func _font(names: Array, weight: int) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(names)
	f.font_weight = weight
	return f


static func box(bg: Color, border := Color.TRANSPARENT, width := 1, radius := 7, pad := 9) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width if border.a > 0 else 0)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s


static func make_theme() -> Theme:
	var x := Theme.new()
	x.default_font = sans
	x.default_font_size = 14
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
	x.set_stylebox("focus", "CheckBox", box(Color.TRANSPARENT, Color("85ccbb"), 1, 5, 2))
	x.set_font_size("font_size", "PopupMenu", 16)
	x.set_constant("v_separation", "PopupMenu", 12)
	x.set_font("bold_font", "RichTextLabel", sans_bold)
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


static func text(words: String, size := 14, color := PAPER, font: Font = null) -> Label:
	var l := Label.new()
	l.text = words
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font:
		l.add_theme_font_override("font", font)
	return l


## A label that keeps its natural width, for the end of a row.
static func tag(words: String, size := 14, color := PAPER, font: Font = null) -> Label:
	var l := text(words, size, color, font)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_horizontal = Control.SIZE_SHRINK_END
	return l


static func heading(words: String, size := 25) -> Label:
	return text(words, size, Color("efc07b"), serif)


static func rich(bbcode: String, size := 14, font: Font = null, color := PAPER) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("normal_font_size", size)
	l.add_theme_font_size_override("bold_font_size", size)
	l.add_theme_color_override("default_color", color)
	if font:
		l.add_theme_font_override("normal_font", font)
	l.text = bbcode
	return l


static func paint(words: String, color: Color) -> String:
	return "[color=#%s]%s[/color]" % [color.to_html(false), words]


## Touch drags pass through buttons so the page still scrolls.
static func button(words: String, action: Callable, size := 14, selected := false) -> Button:
	var b := Button.new()
	b.text = words
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.y = 42
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(action)
	if selected:
		mark(b, Color("3b3024"), Color("f1b965"), Color("ffcc7f"))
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
	b.custom_minimum_size.y = 49
	b.add_theme_font_override("font", sans_bold)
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


## A banner with a colored edge. Warm for danger, cool for a lull.
static func banner(content: Control, calm := false) -> PanelContainer:
	var p := panel(content)
	var s := box(Color("203231") if calm else Color("382725"), Color("8ed8c8") if calm else Color("e68f6b"), 0, 0, 10)
	s.border_width_left = 3
	p.add_theme_stylebox_override("panel", s)
	return p


static func bar(percent: float, color := Color("d9a354"), back := Color("444748"), height := 4) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.value = percent
	p.step = 0
	p.custom_minimum_size.y = height
	p.add_theme_stylebox_override("fill", box(color, Color.TRANSPARENT, 0, 2, 0))
	p.add_theme_stylebox_override("background", box(back, Color.TRANSPARENT, 0, 2, 0))
	return p


static func check(words: String, on: bool, action: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = words
	c.button_pressed = on
	c.custom_minimum_size.y = 40
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.toggled.connect(action)
	return c


static func options(items: Array, selected: int, action: Callable) -> OptionButton:
	var o := OptionButton.new()
	for x in items:
		o.add_item(x)
	o.selected = selected
	o.custom_minimum_size.y = 40
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.mouse_filter = Control.MOUSE_FILTER_PASS
	o.item_selected.connect(action)
	return o


## A titled section that opens on tap. fill runs the first time it opens.
static func fold(title: String, fill: Callable, open := false, toggled := Callable()) -> VBoxContainer:
	var v := column(6)
	var body := column(8)
	var state := {"filled": false}
	var b := button("", func(): pass)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.toggle_mode = true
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
