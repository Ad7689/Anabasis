extends Control
## The application shell: header, navigation, shortcuts and the modal.
## Screens live in scripts/ui and rebuild themselves on change.

const Kit = preload("res://scripts/ui/kit.gd")
const SquareDuel = preload("res://scripts/square_duel.gd")
const Career = preload("res://scripts/career.gd")
const RulesText = preload("res://scripts/ui/rules_text.gd")
const CampScreen = preload("res://scripts/ui/camp_screen.gd")
const SetupScreen = preload("res://scripts/ui/setup_screen.gd")
const BoutScreen = preload("res://scripts/ui/bout_screen.gd")

const Tactics = preload("res://scripts/tactics.gd")

var prefs_path := "user://play_style.cfg"

const MAX_WIDTH := 1400.0

var duel = SquareDuel.new()
var career = Career.new()
var bout = null            ## The career match in progress, or null in the sandbox.

var _scroll := ScrollContainer.new()
var _frames := []          ## Margin containers that hold the centered column.
var _status: Label
var _header: HBoxContainer
var _content: VBoxContainer
var _overlay := Control.new()
var _modal_title: Label
var _modal_body: VBoxContainer
var _modal_scroll: ScrollContainer
var _modal_width := 560.0
var _camp
var _setup
var _bout
var _screen


func _ready() -> void:
	theme = Kit.make_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_window().min_size = Vector2i(960, 600)
	var page := Kit.column(0)
	page.set_anchors_preset(PRESET_FULL_RECT)
	add_child(page)

	_status = Kit.text("", 14, Kit.MUTED)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header = Kit.row([], 8)
	var title := Kit.tag("RAFTERS", 32, Kit.GOLD)
	page.add_child(_frame(Kit.row([title, _status, _header], 16), 10))
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(_scroll)
	_content = Kit.column(0)
	var body := _frame(_content, 14)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("margin_top", 0)
	body.add_theme_constant_override("margin_bottom", 8)
	_scroll.add_child(body)
	_build_modal()
	resized.connect(_fit)
	get_window().size_changed.connect(_sharpen)
	_sharpen()
	_fit()

	_camp = CampScreen.new(self)
	_setup = SetupScreen.new(self)
	_bout = BoutScreen.new(self)
	for s in [_camp, _setup, _bout]:
		s.visible = false
		s.size_flags_vertical = SIZE_EXPAND_FILL
		_content.add_child(s)
	show_camp()


func _frame(child: Control, gap: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.size_flags_horizontal = SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_top", gap)
	m.add_theme_constant_override("margin_bottom", gap)
	m.add_child(child)
	_frames.append(m)
	return m


## Rounds the window's scale so the smallest letters land on whole pixels, when
## that leaves enough room for every screen.
func _sharpen() -> void:
	var w := get_window()
	var natural := minf(w.size.x / 1280.0, w.size.y / 800.0)
	var whole := roundf(natural * 1.5) / 1.5
	var fits := whole > 0 and w.size.x / whole >= 1240 and w.size.y / whole >= 720
	w.content_scale_factor = whole / natural if fits else 1.0


func _fit() -> void:
	var side := int(maxf(20, (size.x - MAX_WIDTH) / 2))
	for m in _frames:
		m.add_theme_constant_override("margin_left", side)
		m.add_theme_constant_override("margin_right", side)


# ── Navigation ──────────────────────────────────────────────────

func _show(screen) -> void:
	close_modal()
	_screen = screen
	for s in [_camp, _setup, _bout]:
		s.visible = s == screen
	# Every screen fills the same area. Only practice needs the separate header.
	_frames[0].visible = screen == _setup
	_frames[1].add_theme_constant_override("margin_top", 0 if screen == _setup else 10)
	_scroll.scroll_vertical = 0


## Each action is [label, callable].
func set_header(status: String, actions: Array) -> void:
	_status.text = status
	Kit.clear(_header)
	for x in actions + [["Rules", show_rules]]:
		_header.add_child(Kit.small_button(x[0], x[1]))


func show_camp(page := 0, note := "") -> void:
	if bout != null:
		return
	_show(_camp)
	_camp.open(page, note)


func show_setup(can_resume := false) -> void:
	_show(_setup)
	_setup.open(can_resume)


func resume_bout() -> void:
	_show(_bout)
	_bout.render()


func start_career_bout() -> void:
	bout = Career.match_for(career.data)
	start_duel("")


## Any mode accepted by Duel.start().
func start_duel(mode: String) -> void:
	duel.start(mode, bout)
	_show(_bout)
	_bout.begin()


## The style the player last asked suggestions to follow.
func advice() -> Dictionary:
	var saved := ConfigFile.new()
	saved.load(prefs_path)
	var order := Tactics.new_order()
	var style: String = str(saved.get_value("advice", "style", ""))
	if Tactics.STYLES.has(style):
		order.style = style
	return order


func set_advice(order: Dictionary) -> void:
	var saved := ConfigFile.new()
	saved.load(prefs_path)
	saved.set_value("advice", "style", order.style)
	saved.save(prefs_path)


func collect_purse() -> void:
	if bout == null or not duel.finished():
		return
	var lost: String = duel.out(duel.you)
	var enemy: Dictionary = bout.enemy
	var pay: int = Career.settle(career.data, enemy, lost == "", lost if lost != "" else duel.out(duel.foe), duel.t, duel.wits.get("refused", false))
	bout = null
	career.save()
	show_camp(5 if lost == "" else 0, ("Victory over " if lost == "" else "Defeat against ") + enemy.name + " · Earned " + str(pay) + " silver and " + ("three training days" if lost == "" else "one training day") + ". You are fully healed.")


func withdraw() -> void:
	Career.withdraw(career.data, duel.foe.name, duel.t)
	bout = null
	career.save()
	show_camp(0, "You withdrew. No silver earned.")


## The fight gets its keys first, so a button clicked earlier cannot take the arrows.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and _screen == _bout and not _overlay.visible and event.keycode != KEY_F11:
		# With Num Lock off the pad sends arrows. Where the key sits still tells them apart.
		var pad: bool = event.physical_keycode >= KEY_KP_0 and event.physical_keycode <= KEY_KP_9
		var code: int = event.physical_keycode if pad else event.keycode
		if (not event.echo or code in _bout.ARROWS) and _bout.shortcut(code):
			get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.keycode == KEY_F11:
		var w := get_window()
		w.mode = Window.MODE_MAXIMIZED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	elif _overlay.visible:
		if event.keycode != KEY_ESCAPE:
			return
		close_modal()
	elif _screen == _setup and event.keycode == KEY_ESCAPE:
		show_camp()
	else:
		return
	get_viewport().set_input_as_handled()


# ── Modal ───────────────────────────────────────────────────────

func _build_modal() -> void:
	_overlay.set_anchors_preset(PRESET_FULL_RECT)
	_overlay.visible = false
	add_child(_overlay)
	var shade := ColorRect.new()
	shade.color = Color("080907c9")
	shade.set_anchors_preset(PRESET_FULL_RECT)
	shade.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			close_modal())
	_overlay.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	_overlay.add_child(center)
	var column := Kit.column(10)
	_modal_title = Kit.text("", 24, Kit.GOLD)
	column.add_child(Kit.row([_modal_title, Kit.small_button("Close", close_modal)]))
	_modal_scroll = ScrollContainer.new()
	_modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_modal_body = Kit.column(9)
	_modal_scroll.add_child(_modal_body)
	column.add_child(_modal_scroll)
	var panel := Kit.panel(column, Color("1b2124"), Color("67533a"), 18)
	panel.mouse_filter = MOUSE_FILTER_STOP
	center.add_child(panel)
	_modal_body.minimum_size_changed.connect(_fit_modal)
	resized.connect(_fit_modal)


func _fit_modal() -> void:
	_modal_scroll.custom_minimum_size = Vector2(minf(size.x - 80, _modal_width), minf(_modal_body.get_combined_minimum_size().y, size.y - 150))


## Returns the empty body to fill.
func open_modal(title: String, width := 560.0) -> VBoxContainer:
	Kit.clear(_modal_body)
	_modal_width = width
	_fit_modal()
	_modal_title.text = title
	_overlay.visible = true
	_modal_scroll.scroll_vertical = 0
	return _modal_body


func close_modal() -> void:
	_overlay.visible = false


func confirm(title: String, question: String, yes: String, action: Callable) -> void:
	var body := open_modal(title, 440)
	body.add_child(Kit.text(question, 16))
	body.add_child(Kit.row([Kit.button("Stay", close_modal), Kit.button(yes, func():
		close_modal()
		action.call(), 14, true)]))


func show_rules() -> void:
	var body := open_modal("How to duel", 720)
	body.add_child(Kit.text("The number pad walks one square, diagonals included, and 5 rests. Walking into them opens your blows\nKeys: arrows move between the choices and Enter plays one · 1 to 9 play a move directly · G or E goes through the lists of moves, Q goes back through them · R or Space rests · L opens the full log · Backspace goes back · Escape opens the menu · F11 toggles full screen", 14, Kit.MINT))
	body.add_child(Kit.rich(RulesText.TEXT, 15))
