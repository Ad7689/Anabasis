extends VBoxContainer
## A live bout on one page: the ring with a small body in each top corner, your
## moves below it, and the combat log down the whole right side. On squares the
## numpad walks. Every other move is picked by hand.

const D = preload("res://scripts/data.gd")
const Offers = preload("res://scripts/offers.gd")
const Tactics = preload("res://scripts/tactics.gd")
const Replay = preload("res://scripts/ui/replay.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const Art = preload("res://scripts/ui/art.gd")
const PixelView = preload("res://scripts/ui/pixel_view.gd")
const Figure = preload("res://scripts/ui/figure.gd")
const TimeBar = preload("res://scripts/ui/time_bar.gd")
const GROUPS := ["", "Strike", "Grapple", "Footwork", "Gear", "Tavern"]
const LOG_TURNS := 30
const GRIPS := ["grab", "cradle", "single", "reinforce"]
const SPENT := 96.0         ## Limb fatigue at which the rules open a hand.
const WALK := 70.0          ## Walking speed, in art pixels per second.
const LUNGE := 190.0        ## Milliseconds a lunge takes on screen.
const STEPS := {KEY_KP_6: Vector2.RIGHT, KEY_KP_4: Vector2.LEFT, KEY_KP_8: Vector2.UP, KEY_KP_2: Vector2.DOWN,
	KEY_KP_9: Vector2(1, -1), KEY_KP_7: Vector2(-1, -1), KEY_KP_3: Vector2(1, 1), KEY_KP_1: Vector2(-1, 1)}
const ARROWS := [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]
const OFFERS := 4           ## Suggestions shown at once.
const BELOW := 250.0        ## Height of everything under the ring. It never changes, so neither does the ring.

var app
var g                       ## The Duel being shown.
var _group := ""            ## The open tab. "" shows the suggestions.
var _aim_region := "ribs"
var _aim_site := ""
var _last := 0              ## First log line of the current turn.
var _undo := []
var _scene
var _stage := Control.new() ## Holds the ring.
var _room = null            ## The scenery currently painted.
var _all := []              ## Every legal move right now.
var _shown := []            ## The moves on screen, in shortcut order.
var _cards := []            ## The button of each, with its own colors.
var _columns := 3
var _at := 0                ## The move the arrow keys are on.
var _hint = null
var _why := {}              ## Move id to the opening it uses.
var _order := {}            ## The style and the body part suggestions follow.
var _mind := {}             ## What the plan behind them remembers, and what it will after this turn.
var _next_mind := {}
var _shove := {}            ## The lunge being drawn.
var _foe_bar
var _wait := 0.0            ## Seconds until the picture is redrawn.
var _drawn := {}            ## Where the fighters are drawn. They walk to their real places.


func _init(main) -> void:
	app = main
	g = main.duel
	add_theme_constant_override("separation", 10)
	_scene = PixelView.new(Art.WIDE, Art.SPAN, func(pen):
		if g.you != null:
			Art.scene(pen, g, _posed()), 0, func(pen): Art.scenery(pen, g))
	_stage.clip_contents = true
	_stage.size_flags_vertical = SIZE_EXPAND_FILL
	_stage.resized.connect(_place)
	_stage.gui_input.connect(_click_ring)
	_stage.add_child(_scene)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_stage) and _stage.get_parent() == null:
		_stage.free()


func begin() -> void:
	g = app.duel
	_undo.clear()
	_order = app.advice()
	_order.part = ""
	_mind = Tactics.new_mind()
	_next_mind = _mind
	_group = ""
	_aim_site = ""
	_last = 0
	_drawn = Art.spots(g)
	render()


func leave() -> void:
	if app.bout == null:
		app.show_setup(not g.finished())
	elif not g.finished() and app.bout.has("road"):
		app.confirm("Give up", "Giving up counts as a defeat. " + ("You have been beaten once already, so this life would end here." if app.run.down else "You will be left for dead, and a second defeat ends this life."), "Give up", app.end_road_bout)
	elif not g.finished():
		app.confirm("Withdraw", "Leave this bout? You keep your rank and gear, but earn no silver.", "Leave the ring", app.withdraw)


func _choose(m: Dictionary, aimed := false) -> void:
	if g.finished():
		return
	_undo.append([g.snapshot(), _group, _last, _mind])
	_mind = _next_mind
	_last = g.entries_log.size()
	var before := [g.you.harm.duplicate(), g.foe.harm.duplicate()]
	var to: Vector2 = g.feet.way
	var facing: String = g.foe.name
	g.play(m, aimed)
	if g.foe.name != facing:
		# You turned to the other one. Nobody walked anywhere.
		var was: Vector2 = _drawn.foe
		_drawn.foe = _drawn.get("flank", was)
		_drawn.flank = was
	_shove = {"at": Time.get_ticks_msec(), "you": to.normalized() if m.group == "Strike" else Vector2.ZERO,
		"foe": g.foe.harm != before[1], "hurt": g.you.harm != before[0]}
	_group = ""
	_aim_site = ""
	_at = 0
	render()


func _process(delta: float) -> void:
	# The fires and the fighters' breathing never stop.
	if not is_visible_in_tree():
		return
	var there := Art.spots(g)
	for who in there:
		if not _drawn.has(who):
			_drawn[who] = there[who]
		if _drawn[who] != there[who]:
			_drawn[who] = _drawn[who].move_toward(there[who], WALK * (2.2 if g.squares else 1.0) * delta)
			_wait = 0
	if not _shove.is_empty():
		_wait = 0
	_wait -= delta
	if _wait <= 0:
		_wait = 1 / 8.0
		_scene.refresh()


func _pick(i: int) -> void:
	if i < _shown.size():
		_choose(_shown[i], _shown[i].site != "")


func _go_back() -> void:
	if _undo.is_empty():
		return
	var s: Array = _undo.pop_back()
	g.restore(s[0])
	_group = s[1]
	_last = s[2]
	_mind = s[3]
	_at = 0
	render()


## Parts of the opponent that suggestions can go for.
func _parts() -> Array:
	return D.PARTS.filter(func(q): return not g.broken(g.foe, q))


## Suggestions keep to this part until it is cleared or ruined. "" means any.
func _target(part: String) -> void:
	_order.part = part
	_mind = Tactics.new_mind()
	_tab("")


func _next_target() -> void:
	var parts := [""] + _parts()
	_target(parts[(parts.find(_order.part) + 1) % parts.size()])


func _tab(group: String) -> void:
	if group == "Strike" and _group != "Strike" and _order.part != "":
		_aim_region = _order.part
		_aim_site = ""
	_group = group
	_at = 0
	render(true)


## Returns true when the key did something.
func shortcut(key: int) -> bool:
	if key == KEY_L:
		_logbook()
	elif key == KEY_V and not g.film.is_empty():
		_watch()
	elif key == KEY_ESCAPE:
		_menu()
	elif key == KEY_BACKSPACE:
		_go_back()
	elif g.finished():
		return false
	elif g.squares and STEPS.has(key):
		_go(STEPS[key])
	elif key >= KEY_1 and key <= KEY_9:
		_pick(key - KEY_1)
	elif key in ARROWS:
		_walk_cards(key)
	elif key in [KEY_ENTER, KEY_KP_ENTER]:
		_pick(_at)
	elif key == KEY_T and _hint == null:
		_next_target()
	elif key in [KEY_R, KEY_SPACE, KEY_KP_5, KEY_CLEAR]:
		_rest()
	elif key in [KEY_Q, KEY_E, KEY_G]:
		var open := _open_groups(g.moves(g.you, g.foe))
		_tab(open[posmod(open.find(_group) + (-1 if key == KEY_Q else 1), open.size())])
	else:
		return false
	return true


## Moves the highlight to the next card that way, if there is one.
func _walk_cards(key: int) -> void:
	var to: int = _at + {KEY_LEFT: -1, KEY_RIGHT: 1, KEY_UP: -_columns, KEY_DOWN: _columns}[key]
	if key == KEY_DOWN and to >= _cards.size() and _at / _columns < (_cards.size() - 1) / _columns:
		to = _cards.size() - 1
	if to >= 0 and to < _cards.size():
		_at = to
		_light()


## Lights the card the arrow keys are on.
func _light() -> void:
	for i in _cards.size():
		var x: Array = _cards[i]
		Kit.mark(x[0], Color("2b4644") if i == _at else x[1], Color("85ccbb") if i == _at else x[2], Kit.PAPER)
	if _at < _cards.size():
		_preview(_shown[_at])
		var card: Control = _cards[_at][0]
		var up := card.get_parent()
		while up != null and not up is ScrollContainer:
			up = up.get_parent()
		if up != null:
			up.ensure_control_visible.call_deferred(card)


func _rest() -> void:
	var m = g._find(g.moves(g.you, g.foe), "rest")
	if m != null:
		_choose(m)


# ── Walking ─────────────────────────────────────────────────────

## One key, one square. An open square is a step. Anything solid does nothing and
## costs nothing. Walking into her only opens the moves that fit, since every
## blow and hold is picked by hand.
func _go(going: Vector2) -> void:
	going = Vector2.RIGHT.rotated(roundf(going.angle() / (PI / 4)) * PI / 4).round()
	var all: Array = g.moves(g.you, g.foe)
	if g.locked():
		return _tab("Grapple" if "Grapple" in _open_groups(all) else "")
	var to: Vector2 = g.spot(g.you) + going
	if to == g.spot(g.foe):
		return _tab("Strike" if "Strike" in _open_groups(all) else "")
	if g.flank != null and to == g.feet.flank:
		var turn = g._find(all, "pivot")
		if turn != null:
			_choose(turn)
		return
	var steps := all.filter(func(m): return m.has("to") and m.to == going and not m.get("point", false))
	if steps.is_empty() and g.vacant(to):
		steps = all.filter(func(m): return m.k == "stand")
		if steps.is_empty():
			steps = all.filter(func(m): return m.k == "crawl")
	if steps:
		_choose(steps[0])
	else:
		_shove = {"at": Time.get_ticks_msec(), "you": going.normalized(), "foe": false, "hurt": false}


## Where the fighters are drawn, with the lunge and the jolt of a blow.
func _posed() -> Dictionary:
	# Whole pixels keep the sprites sharp as they walk.
	var out := {"you": _drawn.you.round(), "foe": _drawn.foe.round()}
	if g.flank != null:
		out.flank = _drawn.get("flank", Art.spots(g).flank).round()
	if _shove.is_empty():
		return out
	var ms: float = Time.get_ticks_msec() - _shove.at
	if ms > LUNGE * 2:
		_shove = {}
		return out
	out.you += (_shove.you * sin(PI * clampf(ms / LUNGE, 0, 1)) * 7).round()
	var jolt := roundf(sin(PI * clampf((ms - LUNGE * 0.4) / LUNGE, 0, 1)) * 4)
	if _shove.foe:
		out.foe += g.feet.way * jolt
	if _shove.hurt:
		out.you -= g.feet.way * jolt
	return out


## A click in the ring goes that way from where you stand.
func _click_ring(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and g.squares and not g.finished()):
		return
	var zoom: float = _scene.size.x / Art.WIDE
	var to: Vector2 = (event.position - _scene.position) / zoom - _drawn.you - Vector2(Art.PAD, -8)
	_stage.accept_event()
	if to.length() >= 9:
		_go(to)


# ── The page ────────────────────────────────────────────────────

## same: nothing has happened since the last time, so the moves are still right.
func render(same := false) -> void:
	if _order.part != "" and g.broken(g.foe, _order.part):
		_order.part = ""
	if not same or _all.is_empty():
		_all = g.moves(g.you, g.foe)
	if _stage.get_parent() != null:
		_stage.get_parent().remove_child(_stage)
	for c in _stage.get_children():
		if c != _scene:
			_stage.remove_child(c)
			c.queue_free()
	Kit.clear(self)
	var ended: bool = g.finished()
	var left := Kit.column(10)
	left.size_flags_stretch_ratio = 2.7
	left.add_child(_stage)
	if _room != [g.arena, g.squares]:
		_room = [g.arena, g.squares]
		_scene.refresh_scenery()
	_place()
	_scene.refresh()
	_icon(g.you)
	_icon(g.foe)
	var actions := Kit.column(8)
	actions.custom_minimum_size.y = BELOW
	left.add_child(actions)
	if ended:
		_ending(actions)
	else:
		actions.add_child(_timing())
		_controls(actions)
	var all := Kit.row([left, _log()], 14)
	all.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(all)


func _menu_button() -> Button:
	return Kit.small_button("Menu", _menu)


## Everything about the bout that is not a decision.
func _menu() -> void:
	var body: VBoxContainer = app.open_modal("Menu", 420)
	var add := func(words: String, action: Callable, on := false) -> void:
		body.add_child(Kit.button(words, action, 16, on))
	add.call("Resume  [Esc]", app.close_modal)
	add.call("Full log  [L]", _logbook)
	if not g.film.is_empty():
		add.call("Watch the last exchange  [V]", _watch)
	add.call("Inspect your body", _inspect.bind(g.you))
	add.call("Inspect " + g.foe.name + "’s body", _inspect.bind(g.foe))
	if g.squares:
		add.call("Trained attacks", _trained)
	add.call("Exact numbers: " + ("shown" if g.expert else "hidden"), func():
		g.expert = not g.expert
		render()
		_menu())
	add.call("Rules", app.show_rules)
	if app.bout == null:
		add.call("New duel", leave)
	elif not g.finished():
		add.call("Withdraw", leave)


## The last blow, shove or throw, seen from the side.
func _watch() -> void:
	var x: Dictionary = g.film
	var body: VBoxContainer = app.open_modal("The last exchange", 680)
	var mine: Color = Kit.TEAL
	var theirs: Color = Kit.RED
	body.add_child(Replay.new(g.Motion.play(x), [mine, theirs] if x.mine else [theirs, mine], [x.tool != null, x.other]))
	body.add_child(Kit.text("Tick %d, at half speed. Bodies start from an even stance." % x.t, 15, Kit.MUTED))
	for who in [["a", x.mine], ["b", not x.mine]]:
		var s: Array = x[who[0]].s
		body.add_child(Kit.text("%s: %d kilograms. Strength left: torso %d%%, arms %d%% and %d%%, legs %d%% and %d%%." % (["You" if who[1] else g.foe.name, roundi(x[who[0]].kilos)] + s.map(func(n): return roundi(n * 100))), 15, mine if who[1] else theirs))


## What each fighter has learned with the weapon in hand.
func _trained() -> void:
	var body: VBoxContainer = app.open_modal("Trained attacks", 620)
	for a in [g.you, g.foe]:
		var mine := is_same(a, g.you)
		var weapon: String = a.weap[g.main_arm(a)]
		body.add_child(Kit.text("You" if mine else a.name, 20, Kit.TEAL if mine else Kit.RED))
		for id in [weapon, "grapple"]:
			var now: int = g.skill(a, id)
			var known: Array = g.Fencing.ladder(id).filter(func(x): return g.Fencing.open(a.build.skill, id, x))
			body.add_child(Kit.text(g.Fencing.title(id) + " " + str(now) + ". " + g.Fencing.gain(now) + ".", 15, Kit.MUTED))
			for x in known:
				body.add_child(Kit.row([Kit.tag(x[1], 15, Color("ffda98")), Kit.text(x[2], 14)], 10))


## Fills the stage with the ring. The outer ends are cropped first.
func _place() -> void:
	var zoom := maxf(_stage.size.y / Art.SPAN, _stage.size.x / Art.WIDE)
	_scene.size = Vector2(Art.WIDE, Art.SPAN) * zoom
	_scene.position = ((_stage.size - _scene.size) / 2).round()



# ── Fighters ────────────────────────────────────────────────────

## A small body in the ring's top corner on that fighter's side. The body itself
## shows the state, and pointing at it gives the numbers.
func _icon(a) -> void:
	var mine := is_same(a, g.you)
	var held: Array = a.weap.values().filter(func(w): return w != "")
	var lines := [a.name + " · " + D.cap(" and ".join(held) if held else "unarmed")]
	if a.build != null and a.build.get("armor", 0):
		lines[0] += " · " + D.SUITS[a.build.armor]
	if g.shielded(a):
		lines[0] += " · Shield " + str(a.shield) + "%"
	if g.expert:
		lines.append("Blood %d%% · Tired %d%%" % [D.jround(a.blood), D.jround(a.fat)])
		lines.append(", ".join((D.ARMS + D.LEGS).map(func(p): return D.cap(D.full(p)) + " tired %d%%" % D.jround(a.load[p]))) + (", Torso tired %d%%" % D.jround(a.load.get("ribs", 0.0)) if g.squares else ""))
	if g.condition(a) != "":
		lines.append(g.condition(a))
	if not mine and g.Rivals.of(a):
		lines.append(" ".join(g.Rivals.known(g.Rivals.of(a))))
	var targets := []
	if not mine and not g.finished():
		targets = _targets().map(func(m): return m.q) if _group == "Strike" else _parts()
	var chosen: String = "" if mine else _aim_region if _group == "Strike" else _order.part
	var figure = Figure.new(g, a, targets if mine or targets else ["none"], chosen, 3.0)
	figure.summary = "\n".join(lines)
	figure.picked.connect(func(q):
		if mine:
			_inspect(a)
		elif q in targets and _group == "Strike":
			_aim_region = q
			_aim_site = ""
			_tab("Strike")
		elif q in targets:
			_target("" if q == _order.part else q))
	figure.name = "Icon" + ("You" if mine else "Foe")
	_stage.add_child(figure)
	var wide: float = figure.custom_minimum_size.x
	figure.anchor_left = 0.0 if mine else 1.0
	figure.anchor_right = figure.anchor_left
	figure.offset_left = 10.0 if mine else -wide - 10
	figure.offset_right = wide + 10 if mine else -10.0
	figure.offset_top = 8
	if not g.expert:
		return
	var lost: float = 100 - a.blood
	var rate: int = g.loss(a)
	var rows := Kit.column(3)
	rows.name = "Stats" + ("You" if mine else "Foe")
	for x in [["Pain", a.pain, 65, 35, "At 100% they pass out."],
			["Bled", lost, 40, 18, "Blood lost. At 65%% they pass out. %s" % ("Losing %d%% every 100 ticks." % rate if rate else "Nothing is bleeding.")],
			["Tired", a.fat, 70, 35, "Fatigue of the whole body. Dark limbs are tired themselves."],
			["Nerve", a.get("nerve", 100.0), 0, 0, g.Nerve.about(g, a) if a.has("seen") else ""]]:
		rows.add_child(_stat(x[0], x[1], x[2], x[3], x[4].replace("they pass", "you pass") if mine else x[4], mine))
	_stage.add_child(rows)
	rows.anchor_left = figure.anchor_left
	rows.anchor_right = figure.anchor_right
	rows.offset_left = wide + 16 if mine else -wide - 16
	rows.offset_right = rows.offset_left
	rows.grow_horizontal = GROW_DIRECTION_END if mine else GROW_DIRECTION_BEGIN
	rows.offset_top = 8


## One line beside a body. Higher is always worse. A dark plate keeps it readable over the bricks.
func _stat(title: String, value: float, bad: int, fair: int, tip: String, mine: bool) -> Label:
	var x := Kit.tag("%s %d%%" % [title, clampi(D.jround(value), 0, 100)], 18, Kit.RED if value >= bad else Color("f0c57d") if value >= fair else Kit.MINT)
	if title == "Nerve":
		# The one that is better high. Once tested, the word says how it went.
		var spirit: String = (g.you if mine else g.foe).get("spirit", "")
		if spirit != "":
			x.text = D.cap(spirit)
		elif not mine and g.Nerve.fearless(g.foe):
			x.text = "No fear"
		x.add_theme_color_override("font_color", Kit.RED if value < 30 or g.Nerve.cracked(g.you if mine else g.foe) else Color("f0c57d") if value < g.Nerve.SHAKY else Kit.MINT)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("1d1a24")
	plate.content_margin_left = 6
	plate.content_margin_right = 4
	plate.content_margin_top = 1
	plate.content_margin_bottom = 1
	x.add_theme_stylebox_override("normal", plate)
	x.name = title
	x.tooltip_text = tip
	x.mouse_filter = MOUSE_FILTER_PASS
	x.size_flags_horizontal = SIZE_SHRINK_BEGIN if mine else SIZE_SHRINK_END
	return x


# ── Timing ──────────────────────────────────────────────────────

func _lane(words: Control, bar: Control) -> Control:
	words.size_flags_stretch_ratio = 2.4
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	bar.visible = g.expert
	return Kit.row([words, bar], 14)


## What is coming, with a bar that also marks the move under the pointer.
func _timing() -> Control:
	var v := Kit.column(4)
	var m = g.foe.act
	_foe_bar = TimeBar.new(Kit.RED)
	_foe_bar.rival_color = Kit.TEAL
	_foe_bar.set_times(m.at - g.t if m != null else 0, g.foe.next - g.t)
	v.add_child(_lane(Kit.rich(_intent(), 18, Color("a5edda") if m == null else Color("ffc0a2")), _foe_bar))
	if g.flank != null:
		var side_bar := TimeBar.new(Color("df9ede"))
		side_bar.set_times(g.flank.next - g.t, 0)
		var turn = g._find(_all, "pivot")
		var near: bool = g._gap(g.feet.flank, g.feet.you) <= 1
		var words: Control = Kit.text(g.flank.name + (" attacks" if near else " comes closer") + (" in " + D.ticks(g.flank.next - g.t) if g.expert else "") + ".", 16, Color("e9b8e8"))
		if turn != null:
			words = Kit.row([words, Kit.small_button("Turn to face " + g.flank.name, _choose.bind(turn), 13)])
			words.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_child(_lane(words, side_bar))
	return v


func _intent() -> String:
	var m = g.foe.act
	var who: String = g.foe.name
	if g.plea() != "":
		return "[b]" + g.plea() + "[/b]" + (" They wait " + D.ticks(g.foe.next - g.t) + " for an answer." if g.expert else "")
	if not g.expert:
		return who + (" is recovering." if m == null else " shifts their weight, preparing to act.")
	if m == null and g.squares and g.foe.open > g.t:
		return who + " is [b]off balance[/b] and needs " + D.ticks(g.foe.next - g.t) + " to recover."
	if m == null:
		return who + " needs " + D.ticks(g.foe.next - g.t) + " to recover."
	if m.k == "plant":
		return (who + "’s spear is knocked aside. " if g.foe.wide > g.t else who + " is bracing their spear. " if m.ready > g.t else who + " has their spear braced and will strike if you come within two squares. ") \
			+ "They can hold it for " + D.ticks(m.at - g.t) + "."
	return who + " will [b]" + m.get("shown", m.verb) + "[/b] in " + D.ticks(m.at - g.t) + "."


## Marks on the bar when a move would land while the pointer is over it.
func _preview(m) -> void:
	if is_instance_valid(_foe_bar):
		_foe_bar.set_times(_foe_bar.act, _foe_bar.end, m.w if m != null else 0.0)


## Compares a move with the committed enemy action. "" when there is nothing to race.
func _order_of(m: Dictionary) -> String:
	var z = g.foe.act
	if z == null or z.k == "plant" or m.k == "plant":
		return ""
	return "before " + g.foe.name if g.t + m.w < z.at else "after " + g.foe.name


# ── Log ─────────────────────────────────────────────────────────

func _line(e: Dictionary) -> String:
	return Kit.paint(e.move, Kit.TEAL if e.name == "You" else Kit.RED) + " " + e.text.strip_edges()


## Newest first, so the latest turn is always in the same place. The buttons that are not moves live in its header.
func _log() -> Control:
	var v := Kit.column(6)
	v.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(Kit.row([Kit.text("Combat log", 16, Kit.GOLD), _back_button(), _menu_button()], 8))
	var status: String = g.position_text() + (" · Tick " + str(g.t) if g.expert else "")
	if g.floor_items:
		status += " · On the floor: " + ", ".join(g.floor_items)
	if g.linked(g.you, g.foe):
		status += " · Weapons bound for " + D.ticks(g.you.tie.until - g.t)
	for a in [g.you, g.foe]:
		var left: float = g.forecast(a)
		if g.out(a) == "" and left > 0 and left <= 500:
			status += " · " + ("You black" if is_same(a, g.you) else a.name + " blacks") + " out in about " + D.ticks(left)
	v.add_child(Kit.text(status, 15, Kit.MUTED))
	var recent: Array = g.entries_log.slice(_last).map(_line)
	if g.t == 0:
		recent.append(_opening())
	var blocks := ["\n".join(recent)] if recent else []
	var starts := _undo.map(func(u): return u[2]) + [_last]
	for i in range(starts.size() - 2, maxi(-1, starts.size() - 2 - LOG_TURNS), -1):
		var old: Array = g.entries_log.slice(starts[i], starts[i + 1])
		if old:
			blocks.append("[color=#8d8a80]" + "\n".join(old.map(func(e): return e.move + " " + e.text.strip_edges())) + "[/color]")
	var words := Kit.rich("\n\n".join(blocks), 19)
	words.fit_content = false
	words.scroll_active = true
	words.mouse_filter = MOUSE_FILTER_STOP
	words.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(words)
	var p := Kit.panel(v, Color("191f22"), Color("343b3c"), 11)
	p.size_flags_vertical = SIZE_EXPAND_FILL
	return p


func _opening() -> String:
	var who: String = g.foe.name
	match g.mode:
		"blood": return who + " still has their hatchet. Watch their blood loss while you fight."
		"hand": return "Your elbow still works. Strike now or pick up the sabre with your left hand under Gear."
		"rush": return "Your spear is level. " + who + " has a dagger. Thrust now, or hold the point and let them come to you."
		"inside": return "Your dagger is well short of " + who + ". Knock their spear aside before you rush."
		"legs": return "Catch " + who + "’s right leg and take them down. Follow the gold moves for a kneebar, or choose an ankle lock under Grapple."
		"arms": return "You are on top. Follow the gold moves to trap " + who + "’s right arm, then use an armbar. Watch the elbow injury and their grip."
		"throws": return "You hold " + who + "’s right arm. Follow the gold moves to pull them off balance, throw them and pin them."
	var weapon: String = g.foe.weap[g.main_arm(g.foe)]
	if g.squares and weapon != "" and g.foe.gear.get(g.main_arm(g.foe)) != null:
		weapon = g.Arms.material(g.foe.gear[g.main_arm(g.foe)]).name.to_lower() + " " + weapon
	return "You wear teal. " + (who + " draws " + ("an " if weapon[0] in "aio" else "a ") + weapon if weapon != "" else who + " is unarmed") + ". " \
		+ ("They are left-handed. " if g.main_arm(g.foe) == "L arm" else "") + ("Follow the gold moves to disarm them." if g.mode == "disarm" else "")


func _logbook() -> void:
	var body: VBoxContainer = app.open_modal("Fight log", 760)
	if g.entries_log.is_empty():
		body.add_child(Kit.text("No blows exchanged yet.", 15))
		return
	body.add_child(Kit.rich("\n".join(g.entries_log.map(func(e): return Kit.paint(str(e.t), Color("8f918b")) + "  " + _line(e))), 16))


func _ending(actions: VBoxContainer) -> void:
	var lost: String = g.out(g.you)
	var cause: String = ("You are " + lost if lost != "" else g.foe.name + " is " + g.out(g.foe)) + ". "
	var title := "Defeat" if lost != "" else "Victory"
	var choices := []
	if app.bout != null and app.bout.has("road"):
		choices.append(Kit.primary("Continue", app.end_road_bout))
	elif app.bout != null:
		if lost == "" and app.career.data.wins == 7:
			title = "Arena champion"
		cause += "You keep your rank and earn an appearance fee." if lost != "" else "You refused the surrender, and the crowd pays extra for it." if g.wits.get("refused", false) else "The purse is yours."
		choices.append(Kit.primary("Collect " + str(app.Career.purse(app.bout.enemy, lost == "", g.wits.get("refused", false))) + " silver", app.collect_purse))
	else:
		choices.append(Kit.primary("Rematch", app.start_duel.bind(g.mode)))
		choices.append(Kit.button("Change build", app.show_setup.bind(false)))
	for b in choices:
		b.size_flags_horizontal = SIZE_FILL
		b.size_flags_vertical = SIZE_FILL
		b.custom_minimum_size.x = 260 if b == choices[0] else 130
	var v := Kit.column(16)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	for line in [Kit.heading(title, 44), Kit.text(cause, 18)]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(line)
	var buttons := Kit.row(choices, 10)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(buttons)
	var p := Kit.panel(v, Color("191f22"), Color("343b3c"))
	p.size_flags_vertical = SIZE_EXPAND_FILL
	actions.add_child(p)


# ── Moves ───────────────────────────────────────────────────────

func _back_button() -> Button:
	var b := Kit.small_button("Go back", _go_back)
	b.tooltip_text = "Undo your last move (Backspace)"
	b.disabled = _undo.is_empty()
	return b


func _targets() -> Array:
	return _all.filter(func(m): return m.group == "Strike" or m.k == "bite")


func _open_groups(all: Array) -> Array:
	return GROUPS.filter(func(x): return x == "" or all.any(func(m): return m.group == x and not Offers.walks(m)))


func _controls(v: VBoxContainer) -> void:
	# Plain steps belong to the numpad.
	var all: Array = _all.filter(func(m): return not Offers.walks(m))
	var open := _open_groups(all)
	if _group not in open:
		_group = ""
	if _group != "":
		var tabs := []
		for x in open:
			var b := Kit.button("Suggested" if x == "" else "Arena" if x == "Tavern" and g.arena else x, _tab.bind(x), 14, x == _group)
			b.autowrap_mode = TextServer.AUTOWRAP_OFF
			tabs.append(b)
		v.add_child(Kit.row(tabs, 5))

	_hint = null
	_why = {}
	match _group:
		"":
			_hint = g.hint()
			# Rest has its own button, so it is only offered when it is the lesson.
			var offers: Dictionary = Offers.directed(g, OFFERS, _order, _mind, _all)
			_shown = offers.moves
			_next_mind = offers.mind
			if offers.missing and _hint == null:
				v.add_child(Kit.text("Nothing good reaches their %s from here." % D.region_name(_order.part), 14, Kit.MUTED))
			if _hint != null:
				_shown = ([_hint] + _shown.filter(func(m): return m.k != _hint.k)).slice(0, OFFERS)
			else:
				_why = offers.why
		"Strike":
			_aim(v)
		_:
			_shown = D.sorted_by(all.filter(func(m): return m.group == _group), func(m): return int(m.k in D.LOCKS), true)
	if _group == "Grapple":
		v.add_child(Kit.text(g.grip_tip(), 13, Color("e7c992")))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	var cards := []
	_cards = []
	for i in _shown.size():
		cards.append(_move_card(i))
	_at = clampi(_at, 0, maxi(0, _shown.size() - 1))
	var columns := 3 if _group == "Strike" else 2
	_columns = columns
	_light()
	while cards.size() < columns:
		cards.append(Control.new())
	var grid := Kit.grid(cards, columns, 8)
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	if _group == "":
		scroll.add_child(grid)
		v.add_child(scroll)
		if _shown.size() < 3 and g.apart() > 1:
			v.add_child(Kit.text("Move with the number pad.", 14, Kit.MUTED))
		v.add_child(_more(open))
		return
	scroll.add_child(grid)
	v.add_child(scroll)


## The quiet row under the suggestions.
func _more(open: Array) -> Control:
	var rest := Kit.small_button("Rest  [R]", _rest)
	rest.tooltip_text = "Catch your breath. Recovers up to 32 body fatigue and 40 from each limb."
	if g.you.fat >= 35 or g.you.load.values().max() >= 50:
		Kit.mark(rest, Color("3b3024"), Color("f1b965"), Color("ffcc7f"))
	var more := Kit.small_button("More moves  [G]", func(): _tab(open[1]))
	more.disabled = open.size() < 2
	var parts := [more, rest]
	if _hint == null:
		var gap := Control.new()
		gap.size_flags_horizontal = SIZE_EXPAND_FILL
		parts.append_array([gap, _setting("Style", Tactics.STYLES.keys(), Tactics.STYLES.keys(), "style", Tactics.STYLES[_order.style]),
			_target_button()])
	return Kit.row(parts, 8)


## Names the chosen part. Clicking their body sets it too.
func _target_button() -> Button:
	var part: String = _order.part
	var b := Kit.small_button("Target: %s  [T]" % ("Any" if part == "" else D.cap(D.region_name(part))), _next_target)
	b.name = "Target"
	b.tooltip_text = "Click a part of their body, in the corner of the picture, to see moves that go for it. Click it again to clear."
	if part != "":
		Kit.mark(b, Color("3b3024"), Color("f1b965"), Color("ffcc7f"))
	return b


## How the suggestions should fight. Every other move stays under More moves.
func _setting(title: String, ids: Array, names: Array, key: String, tip: String) -> OptionButton:
	var o := Kit.options(names.map(func(x): return title + ": " + x), ids.find(_order[key]), func(i: int):
		_order[key] = ids[i]
		_mind = Tactics.new_mind()
		app.set_advice(_order)
		render(true))
	o.name = title
	o.tooltip_text = tip
	# Number and arrow keys belong to the fight.
	o.focus_mode = Control.FOCUS_NONE
	o.size_flags_horizontal = SIZE_SHRINK_END
	if _order[key] != ids[0]:
		o.add_theme_color_override("font_color", Color("ffcc7f"))
	return o


func _chip(words: String, action: Callable, on: bool, hurt: bool) -> Button:
	var b := Kit.plain(Kit.small_button(words, action, 13))
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	b.custom_minimum_size.y = 28
	if on:
		Kit.mark(b, Color("3b3024"), Color("f1b965"), Color("ffcc7f"))
	elif hurt:
		b.add_theme_color_override("font_color", Kit.RED)
	return b


## The part to hit, then an exact spot if wanted, then every way of hitting it.
func _aim(v: VBoxContainer) -> void:
	var choices := _targets()
	var regions: Array = D.PARTS.filter(func(q): return choices.any(func(m): return m.q == q))
	if _aim_region not in regions:
		_aim_region = "ribs" if "ribs" in regions else regions[0]
		_aim_site = ""
	choices = choices.filter(func(m): return m.q == _aim_region)
	var exact := choices.filter(func(m): return m.k in D.AIMABLE)
	var sites: Array = D.ZONES[_aim_region].filter(func(x): return exact.any(func(m): return g.available(g.foe, m, x)))
	if _aim_site not in sites:
		_aim_site = ""
	var hurt := func(x) -> bool: return g.foe.tissue[x].shock > 0
	var parts := HFlowContainer.new()
	for x in regions:
		parts.add_child(_chip(D.cap(D.region_name(x)), func():
			_aim_region = x
			_aim_site = ""
			render(true), x == _aim_region, D.ZONES[x].any(hurt)))
	var spots := HFlowContainer.new()
	for x in [""] + sites:
		spots.add_child(_chip("Anywhere" if x == "" else D.cap(x), func():
			_aim_site = x
			render(true), x == _aim_site, x != "" and hurt.call(x)))
	for flow in [parts, spots]:
		flow.add_theme_constant_override("h_separation", 5)
		flow.add_theme_constant_override("v_separation", 4)
		v.add_child(flow)
	_shown = choices if _aim_site == "" else exact.filter(func(m): return g.available(g.foe, m, _aim_site)).map(func(m): return g.targeted(m, _aim_site))
	_shown = D.sorted_by(_shown, func(m): return m.score, true)


## Ticks until a hand taking this grip is spent. INF for moves that take no grip.
func _grip_left(m: Dictionary) -> float:
	if m.k not in GRIPS or m.p not in D.ARMS:
		return INF
	var after: float = g.you.load[m.p] + m.use
	return maxf(0, SPENT - after) / (0.13 * (g.EFFORT if g.squares else 1.0) * g.blood_cost(g.you) * (1 - g.stat(g.you, D.GRIP) * 0.008))


## A tired hand can win the grip and lose it in the same instant.
func _grip_warning(m: Dictionary) -> String:
	var left := _grip_left(m)
	if left >= 60:
		return ""
	var arm: String = "Your " + D.full(m.p)
	if left < 1:
		return arm + " is too tired. It will let go at once."
	return arm + (" will give out after about " + D.ticks(left) + "." if g.expert else " is close to giving out.")


func _odds(m: Dictionary) -> String:
	if _grip_left(m) < 1:
		return "Slips"
	if not g.expert:
		return "Certain" if m.chance == 100 else "Likely" if m.chance >= 70 else "Risky"
	return str(m.chance) + "%"


func _odds_note(m: Dictionary) -> String:
	return "Chance on contact." if m.k == "plant" else "Chance if uninterrupted." if m.k in ["rush", "careful", "back", "close"] else "Chance of success."


## What armor, a wall or a weapon does to a move, in a word.
func _hindered(m: Dictionary) -> String:
	return "They move first" if m.has("late") else "No room to swing" if m.get("cramped", false) else "Armor" if m.get("through", 1.0) < 0.6 else "Their weapon" if m.get("danger", 0) >= 15 \
		else "Weaker hand" if m.get("off", false) else "Heavy blow" if m.get("outweighed", 0) >= 12 else "Bad footing" if m.has("under") else "Bad leg" if m.get("lame", false) else "Backswing" if m.get("flow", 1.0) > 1.1 else ""


func _details(m: Dictionary) -> String:
	if m.has("form"):
		var form: Dictionary = g.Fencing.FORMS[m.form]
		var plain := m.duplicate()
		plain.erase("form")
		if m.form == "feint":
			return "%s. %s\nThis one costs them %s. Each feint they fall for makes the next less likely to work.\n" % [form.name, form.text, D.ticks(m.costs)] + _plain_details(m)
		return form.name + ". " + form.text + "\n" + _details(plain)
	if m.get("danger", 0) > 0:
		return "Your grappling skill is %d%%. Getting hold of them costs %d points of chance.\n" % [D.jround(g.grappling(g.you) * 100), m.danger] + _plain_details(m)
	if m.get("through", 1.0) < 1:
		return "About %d%% of the force gets through their armor.\n" % D.jround(m.through * 100) + _plain_details(m)
	return _plain_details(m)


## What happens if they leave the square before this lands.
func _follow_note(m: Dictionary) -> String:
	if not g.squares or g.locked() or not g._aimed(m):
		return ""
	if m.has("late"):
		return "They will have moved by then. You follow, which costs %d points of control and some force. Already counted.\n" % m.late
	if g.foe.act == null and g.foe.next + 14 <= g.t + m.w:
		return "Slow enough for them to step away. You would follow, at a cost of %d points of control.\n" % g.follow_cost(g.you, m)
	return ""


func _plain_details(m: Dictionary) -> String:
	if m.k == "plant":
		return "Holds for %s. Strikes whoever comes within two squares in front of you, and stops them if it lands.\n" % D.ticks(g.BRACED) + _basic_details(m)
	if m.get("point", false):
		return "Your spear is braced for %s as soon as you have stepped.\n" % D.ticks(g.BEHIND_POINT) + _basic_details(m)
	if g.squares and m.k == "bite" and m.q.contains("hand") and g.foe.weap[m.q[0] + " arm"] != "":
		return "A bitten hand drops its weapon about %d%% of the time.\n" % g.let_go(g.foe) + _basic_details(m)
	return _basic_details(m)


## What bodies in motion do to a move: pace, footing, and where weapons are.
func _motion_note(m: Dictionary) -> String:
	if not g.squares:
		return ""
	var out := []
	if m.get("off", false):
		out.append("Your weaker hand is slower, less accurate and hits with less force." + (" Only half your skill counts." if g.you.weap.get(m.p, "") != "" else ""))
	if m.get("flow", 1.0) > 1.1:
		out.append("Your weapon is on the wrong side and has to come back first.")
	elif m.get("flow", 1.0) < 0.85:
		out.append("Carries straight on from your last swing.")
	if m.get("side", 0) != 0:
		out.append("Their weapon is %s: %+d points of control." % ["away from this side" if m.side > 0 else "covering this side", m.side])
	var others: Array = g.elsewhere(m)
	if others:
		out.append("If it strays, it may land on: " + ", ".join(others.slice(0, 4).map(func(x): return "%s %d%%" % x)) + ".")
	if m.get("dark", 0) != 0:
		out.append("You cannot see here: -%d points of control." % m.dark)
	if m.get("odd", 0) != 0:
		out.append("Their arm bends the wrong way: -%d points of chance." % m.odd)
	if m.get("tilt", 0) != 0:
		out.append("Weight, footing and the way they are moving: %+d points of chance." % m.tilt)
	if m.get("rushed", 0) > 0:
		out.append("You are still moving: −%d points of chance." % m.rushed)
	if m.has("control") and g.lifted(g.foe) != "":
		out.append("Their arm is lifted to swing, so that side is bare.")
	if m.get("outweighed", 0) > 0:
		out.append("The blow is heavy for what you are holding: −%d points of chance." % m.outweighed)
	if m.has("under"):
		out.append(("There is blood on that square." if m.under == "blood" else "There is a " + m.under + " underfoot there.") + " A slip can put you on the ground.")
	if m.get("lame", false):
		out.append("Toward your bad leg, so it is slower.")
	if m.k == "shove":
		var force: float = g.shove_force(g.you, g.foe, m.power)
		out.append("They are too heavy or too steady to move from here." if force < 0.5 else "Hard enough to throw them two squares." if force >= 1.5 else "Hard enough to move them a square.")
	if m.group == "Strike" and g.carry(g.you, m.k, m.p) >= g.STUMBLE:
		out.append("A miss will carry you a square past them.")
	if g.sore(g.you, m):
		out.append("Your hurt ribs will make this painful.")
	return "\n".join(out) + ("\n" if out else "")


func _basic_details(m: Dictionary) -> String:
	return _motion_note(m) + _follow_note(m) + _odds_note(m) + ("\n" + D.ticks(m.w) + " to act, then " + D.ticks(m.r) + " to recover.\n" + g.effort_text(m) + "." if g.expert else "")


## A blow's name alone, for when the target is already chosen above the cards.
func _short(m: Dictionary) -> String:
	if m.has("form"):
		var twin: bool = _shown.any(func(x): return x.get("form", "") == m.form and x.id != m.id)
		return g.Fencing.FORMS[m.form].name + (" · " + _short({"k": m.get("plain", m.k), "p": m.p, "q": m.q}) if twin else "")
	if m.get("lunge", false):
		return "Lunge"
	var armed: bool = g.you.weap.get(m.p, "") != ""
	var side: String = "Left " if m.p.begins_with("L") else "Right "
	match m.k:
		"cut": return "Cut"
		"heavy": return "Heavy cut"
		"thrust": return "Thrust"
		"stab": return "Stab"
		"blunt": return "Swing"
		"smash": return "Heavy swing"
		"double": return "Both fists"
		"jab": return "Strike with the handle" if armed else side + "punch"
		"kick": return side + "kick"
		"elbow": return side + "elbow"
		"bite": return "Bite"
	return D.cap(g.phrase(g.you, m))


## The move in words. Your own weapon goes without saying when only one hand has one.
func _title(m: Dictionary) -> String:
	var words: String = D.cap(g.phrase(g.you, m))
	var weapon: String = g.you.weap.get(m.p, "")
	return words.replace(" with your " + weapon, "") if weapon != "" and D.ARMS.filter(func(p): return g.you.weap[p] != "").size() == 1 else words


func _move_card(i: int) -> Control:
	var m: Dictionary = _shown[i]
	var gold: bool = _hint != null and m.id == _hint.id
	var v := Kit.column(4)
	var title := Kit.text(_short(m) if _group == "Strike" else _title(m), 16, Color("ffda98") if gold else Kit.PAPER)
	title.max_lines_visible = 2
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var line := [title]
	# A certain move needs no number.
	if m.chance < 100 or _odds(m) == "Slips":
		var ink := Kit.RED if _odds(m) == "Slips" else Kit.MINT if m.chance >= 70 else Color("f0c57d") if m.chance >= 45 else Kit.RED
		var odds := Kit.tag(_odds(m), 24 if g.expert else 16, ink)
		odds.size_flags_vertical = SIZE_SHRINK_BEGIN
		line.append(odds)
	if i < 9:
		var key := Kit.tag(str(i + 1), 16, Color("8f918b"))
		key.size_flags_vertical = SIZE_SHRINK_BEGIN
		line.push_front(key)
	v.add_child(Kit.row(line, 9))
	var why: String = _why.get(m.id, "")
	# Speed, and a warning only when the move would wear a limb out. Pointing at
	# the card tells the rest.
	var order := _order_of(m)
	var notes := []
	if g.expert:
		notes.append(Kit.text(D.ticks(m.w) + (", " + order if order != "" else ""), 14, Kit.MINT if order.begins_with("before") else Color("e0a088") if order != "" else Kit.MUTED))
	if _hindered(m) != "":
		notes.append(Kit.tag(_hindered(m), 14, Color("ffb185")))
	elif m.get("flow", 1.0) < 0.85:
		notes.append(Kit.tag("Flows on", 14, Kit.MINT))
	elif g.you.load.get(m.p, 0.0) + m.use >= 85:
		notes.append(Kit.tag("Exhausting", 14, Color("ffb185")))
	elif m.power <= 70 and m.group == "Strike":
		notes.append(Kit.tag("Weak", 14, Color("ffb185")))
	if notes:
		v.add_child(Kit.spacer())
		v.get_child(-1).size_flags_vertical = SIZE_EXPAND_FILL
		v.add_child(Kit.row(notes))
	# One line only: why the card is here, or what is wrong with it.
	var warning := _grip_warning(m)
	if warning != "" or why != "":
		var line_ := Kit.text(warning if warning != "" else why, 14, Kit.RED if warning != "" else Color("ffda98"))
		line_.max_lines_visible = 1
		line_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if notes and notes[0] is Label:
			notes[0].size_flags_horizontal = SIZE_SHRINK_BEGIN
			notes[0].autowrap_mode = TextServer.AUTOWRAP_OFF
			line_.size_flags_horizontal = SIZE_EXPAND_FILL
			v.get_child(-1).add_child(line_)
			v.get_child(-1).move_child(line_, 1)
		else:
			v.add_child(line_)
	var card := Kit.card(v, _pick.bind(i), Color("332c22") if gold else Color("22292b"), Color("d6aa62") if gold or why != "" else Color("3c4342"), 8)
	var b: Button = card.get_child(0)
	b.focus_mode = Control.FOCUS_NONE
	_cards.append([b, Color("332c22") if gold else Color("22292b"), Color("d6aa62") if gold or why != "" else Color("3c4342")])
	b.mouse_entered.connect(func():
		# Only written when someone points at it.
		if b.tooltip_text == "":
			b.tooltip_text = _details(m)
		_preview(m))
	b.mouse_exited.connect(_preview.bind(null))
	return card


# ── Inspection ──────────────────────────────────────────────────

func _facts(body: VBoxContainer, rows: Array) -> void:
	for r in rows:
		body.add_child(Kit.row([Kit.text(r[0]), Kit.tag(r[1], 14, Kit.PAPER)]))


func _inspect(a) -> void:
	var body: VBoxContainer = app.open_modal("Your condition" if is_same(a, g.you) else g.foe.name + "’s condition", 940)
	var left := Kit.column(8)
	var right := Kit.column(8)
	body.add_child(Kit.row([left, right], 24))
	_facts(left, [["Blood remaining", str(int(ceil(a.blood))) + "%"], ["Blood loss per 100 ticks", str(g.loss(a)) + "%"],
		["Fatigue cost from blood loss", "×%.2f" % g.blood_cost(a)], ["Pain", str(mini(100, a.pain)) + " of 100"], ["Pulse", "%d beats a minute" % roundi(a.get("pulse", 80.0))], ["Breath", "%d%%" % roundi(a.get("air", 100.0))],
		["Nerve", str(D.jround(a.get("nerve", 100.0))) + "%" + (" · " + D.cap(a.spirit) if a.get("spirit", "") else "")], ["Coat padding left", str(D.jround(a.coat * 100)) + "%"]])
	if g.squares:
		_facts(left, [["Stronger hand", "Left" if g.main_arm(a) == "L arm" else "Right"], ["Weight carried", "%.1f kilograms" % g.burden(a)], ["Skill with this weapon", str(g._hand_skill(a))], ["Grappling skill", "%d%%" % D.jround(g.grappling(a) * 100)]])
		for p in D.ARMS:
			var held = g.held(a, p)
			if held != null:
				var state: String = g.Arms.state(held)
				_facts(left, [[g.Arms.title(held.kind, held.make), D.cap(state) if state != "" else "Sound"]])
		var dents: Array = a.plates.keys().filter(func(z): return a.plates[z] < 1)
		for z in dents:
			_facts(left, [["Armor on the " + D.region_name(z), "%d%% sound" % D.jround(a.plates[z] * 100)]])
	left.add_child(Kit.heading("Wounds"))
	if a.wounds.is_empty():
		left.add_child(Kit.text("No injuries yet."))
	for i in range(a.wounds.size() - 1, -1, -1):
		var w: Dictionary = a.wounds[i]
		var words: String = Kit.paint("[b]" + D.cap(w.site) + "[/b]", Kit.RED) + " · Tick " + str(w.t) + "\n" + D.cap(", ".join(w.changes)) + ". " + w.effect
		if w.bleed:
			words += " " + ("Arterial bleeding" if w.arterial else "Internal bleeding" if w.internal else "Blood loss") + " · " + str(w.bleed) + "% per 100 ticks."
		left.add_child(Kit.banner(Kit.rich(words)))
	right.add_child(Kit.heading("What still works"))
	for p in D.ARMS:
		var f: Dictionary = g.ability(a, p)
		var holding: String = (a.weap[p] if a.weap[p] != "" else "empty") if g.ok(a, p) else "unable to grip"
		right.add_child(Kit.rich("[b]%s[/b] · %s\nGrip %d%% · Push %d%% · Feeling %d%% · Fatigue %d%%" % [D.cap(D.full(p)), D.cap(holding), f.grip, f.drive, f.feel, D.jround(a.load[p])]))
	for p in D.LEGS:
		var f: Dictionary = g.ability(a, p)
		right.add_child(Kit.rich("[b]%s[/b]\nSupport %d%% · Feeling %d%% · Fatigue %d%%" % [D.cap(D.full(p)), f.drive, f.feel, D.jround(a.load[p])]))
	if g.squares:
		right.add_child(Kit.rich("[b]Torso[/b]\nFatigue %d%%" % D.jround(a.load.get("ribs", 0.0))))
	right.add_child(Kit.text("Jaw fatigue %d%%" % D.jround(a.load.jaw)))
	right.add_child(Kit.heading("Anatomy"))
	for q in D.PARTS:
		var n: int = D.ZONES[q].filter(func(x): return a.tissue[x].shock > 0).size()
		var state := "Disabled" if g.broken(a, q) else str(n) + " wounded" if n else "Unhurt"
		right.add_child(Kit.fold(D.cap(D.region_name(q)) + " · " + state, func(v):
			for x in D.ZONES[q]:
				var r: Dictionary = a.tissue[x]
				var layers: Array = r.layers.keys().map(func(k): return k + " " + r.layers[k])
				var words: String = "Severed" if r.lost else ", ".join(layers) if layers else "Unhurt"
				v.add_child(Kit.rich(Kit.paint(D.cap(x), Kit.RED if r.shock > 0 else Kit.PAPER) + " · " + words))))
