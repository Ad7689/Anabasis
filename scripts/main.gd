extends Control
## The application shell: navigation, the column every screen draws into,
## and the modal. Screens live in scripts/ui and rebuild themselves on change.

const Kit = preload("res://scripts/ui/kit.gd")
const Duel = preload("res://scripts/duel.gd")
const Career = preload("res://scripts/career.gd")
const RulesText = preload("res://scripts/ui/rules_text.gd")
const CampScreen = preload("res://scripts/ui/camp_screen.gd")
const SetupScreen = preload("res://scripts/ui/setup_screen.gd")
const BoutScreen = preload("res://scripts/ui/bout_screen.gd")

const MAX_WIDTH := 520.0

var duel = Duel.new()
var career = Career.new()
var bout = null            ## The career match in progress, or null in the sandbox.

var _scroll := ScrollContainer.new()
var _margin := MarginContainer.new()
var _header_action: Button
var _content: VBoxContainer
var _overlay := Control.new()
var _modal_title: Label
var _modal_body: VBoxContainer
var _modal_scroll: ScrollContainer
var _camp
var _setup
var _bout
var _screen


func _ready() -> void:
	theme = Kit.make_theme()
	get_tree().quit_on_go_back = false
	_scroll.set_anchors_preset(PRESET_FULL_RECT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_margin.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(_margin)
	_content = Kit.column(4)
	_margin.add_child(_content)
	_header_action = Kit.small_button("New duel", func(): _bout.leave(), 13)
	_content.add_child(Kit.row([Kit.text("R A F T E R S", 21, Kit.GOLD, Kit.serif_bold), Kit.small_button("Rules", show_rules, 13), _header_action]))
	_build_modal()
	resized.connect(_fit)
	_fit()

	_camp = CampScreen.new(self)
	_setup = SetupScreen.new(self)
	_bout = BoutScreen.new(self)
	for s in [_camp, _setup, _bout]:
		s.visible = false
		_content.add_child(s)
	career.load_saved()
	show_camp()


func _fit() -> void:
	var side := maxf(13, (size.x - MAX_WIDTH) / 2)
	var top := 6.0
	if OS.has_feature("mobile"):
		var screen := DisplayServer.window_get_size()
		top += DisplayServer.get_display_safe_area().position.y * size.y / maxf(1, screen.y)
	_margin.add_theme_constant_override("margin_left", int(side))
	_margin.add_theme_constant_override("margin_right", int(side))
	_margin.add_theme_constant_override("margin_top", int(top))
	_margin.add_theme_constant_override("margin_bottom", 30)


# ── Navigation ──────────────────────────────────────────────────

func _show(screen) -> void:
	close_modal()
	_screen = screen
	for s in [_camp, _setup, _bout]:
		s.visible = s == screen
	_header_action.visible = screen == _bout
	scroll_top()


func set_header_action(words: String, shown: bool) -> void:
	_header_action.text = words
	_header_action.visible = shown and _screen == _bout


func scroll_top() -> void:
	_scroll.scroll_vertical = 0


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


func collect_purse() -> void:
	if bout == null or not duel.finished():
		return
	var lost: String = duel.out(duel.you)
	var enemy: Dictionary = bout.enemy
	var pay: int = Career.settle(career.data, enemy, lost == "", lost if lost != "" else duel.out(duel.foe), duel.t)
	bout = null
	career.save()
	show_camp(0, ("Victory over " if lost == "" else "Defeat against ") + enemy.name + " · Earned " + str(pay) + " silver. You are fully healed.")


func withdraw() -> void:
	Career.withdraw(career.data, duel.foe.name, duel.t)
	bout = null
	career.save()
	show_camp(0, "You withdrew. No silver earned.")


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
	var column := Kit.column(8)
	_modal_title = Kit.text("", 19, Kit.GOLD, Kit.serif_bold)
	column.add_child(Kit.row([_modal_title, Kit.small_button("Close ×", close_modal)]))
	_modal_scroll = ScrollContainer.new()
	_modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_modal_body = Kit.column(9)
	_modal_scroll.add_child(_modal_body)
	column.add_child(_modal_scroll)
	var panel := Kit.panel(column, Color("1b2124"), Color("67533a"), 14)
	panel.mouse_filter = MOUSE_FILTER_STOP
	center.add_child(panel)
	_modal_body.minimum_size_changed.connect(_fit_modal)
	resized.connect(_fit_modal)


func _fit_modal() -> void:
	var width := minf(size.x * 0.94, 490) - 28
	_modal_scroll.custom_minimum_size = Vector2(width, minf(_modal_body.get_combined_minimum_size().y, size.y * 0.86 - 80))


## Returns the empty body to fill.
func open_modal(title: String) -> VBoxContainer:
	Kit.clear(_modal_body)
	_modal_title.text = title
	_overlay.visible = true
	_modal_scroll.scroll_vertical = 0
	return _modal_body


func close_modal() -> void:
	_overlay.visible = false


func confirm(title: String, question: String, yes: String, action: Callable) -> void:
	var body := open_modal(title)
	body.add_child(Kit.text(question, 16))
	body.add_child(Kit.row([Kit.button("Stay", close_modal), Kit.button(yes, func():
		close_modal()
		action.call(), 14, true)]))


func show_rules() -> void:
	open_modal("How to duel").add_child(Kit.rich(RulesText.TEXT, 15))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _overlay.visible:
		close_modal()
		accept_event()


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if _overlay.visible:
		close_modal()
	elif _screen == _bout:
		_bout.leave()
	elif _screen == _setup:
		show_camp()
	else:
		get_tree().quit()
