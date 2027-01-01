extends VBoxContainer
## The title, and a life on the road: questions, the map, stops and the ending.
## The strip stays at the top throughout. Only what is below it changes.

const D = preload("res://scripts/data.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const Art = preload("res://scripts/ui/art.gd")
const RoadArt = preload("res://scripts/ui/road_art.gd")
const PixelView = preload("res://scripts/ui/pixel_view.gd")
const Journey = preload("res://scripts/journey.gd")
const Tales = preload("res://scripts/tales.gd")
const Arms = preload("res://scripts/arms.gd")
const Fencing = preload("res://scripts/fencing.gd")
const Scars = preload("res://scripts/scars.gd")
const SCALE := 3
const KINDS := {"fight": "A fight", "people": "People", "strange": "Something is wrong here", "town": "A town", "end": "The end of the road"}

var app
var _top := Kit.row([], 8)
var _strip := Control.new()
var _picture: Control
var _body := Kit.column(10)
var _picks := []            ## What the number keys do here.


func _init(main) -> void:
	app = main
	add_theme_constant_override("separation", 10)
	add_child(_top)
	_picture = PixelView.new(RoadArt.WIDE, RoadArt.HIGH, func(pen): RoadArt.paint(pen, app.run), SCALE)
	_strip.custom_minimum_size = Vector2(RoadArt.WIDE, RoadArt.HIGH) * SCALE
	_strip.size_flags_horizontal = SIZE_SHRINK_CENTER
	_strip.add_child(_picture)
	add_child(_strip)
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(_body)


func open() -> void:
	Kit.clear(_body)
	Kit.clear(_top)
	for x in _strip.get_children():
		if x != _picture:
			_strip.remove_child(x)
			x.queue_free()
	_picks = []
	_picture.refresh()
	var run = app.run
	_top.add_child(Kit.tag("RAFTERS", 32, Kit.GOLD))
	var line := Kit.text("", 16, Color("f5e3c5"))
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.size_flags_vertical = SIZE_EXPAND_FILL
	_top.add_child(line)
	if run == null:
		_top.add_child(Kit.small_button("Practice", app.show_setup))
		_top.add_child(Kit.small_button("Rules", app.show_rules))
		_title()
		return
	if run.c != null:
		line.text = "%s · Day %d · %s %d · %d silver" % [run.cast.you.name, Journey.day(run), Fencing.title(run.c.weapon), run.c.skill[run.c.weapon], run.c.coins] + " · Nerve %d" % run.nerve + (" · %d to mend" % Journey.bad(run).size() if Journey.bad(run) else "") + (" · Beaten once" if run.down else "")
		_top.add_child(Kit.small_button("Your fighter", _fighter))
	_top.add_child(Kit.small_button("Rules", app.show_rules))
	_top.add_child(Kit.small_button("Leave", app.show_title if run.phase == "over" else func():
		app.confirm("Leave", "Abandon this life and go back to the title?", "Leave", app.show_title)))
	match run.phase:
		"open": _question(run)
		"road": _map(run)
		"event", "close", "mark": _stop(run)
		"after", "fight": _after(run)
		"over": _life(run)


## The number keys choose, as they are written on the cards.
func pick(i: int) -> bool:
	if i >= _picks.size():
		return false
	_picks[i].call()
	return true


static func _tall(c: Control) -> Control:
	c.size_flags_vertical = SIZE_EXPAND_FILL
	return c


## A large choice. Everything on the page that can be chosen looks like this.
func _card(title: String, lines: Array, action: Callable, open_ := true) -> Control:
	var v := Kit.column(6)
	if open_:
		_picks.append(action)
	var number := Kit.tag(str(_picks.size()) if open_ else "-", 18, Kit.MUTED)
	number.size_flags_vertical = SIZE_SHRINK_BEGIN
	number.size_flags_horizontal = SIZE_FILL
	v.add_child(Kit.text(title, 20, Color("f5e3c5") if open_ else Color("8f918b")))
	for x in lines:
		v.add_child(Kit.text(x[0], x[2] if x.size() > 2 else 16, x[1]))
	var card := Kit.card(Kit.row([number, v], 10), action, Color("22292b"), Color("59615f"), 14)
	card.get_child(0).disabled = not open_
	return card


func _title() -> void:
	var road := _card("The road", [["One life. Say who you were and what you want, then walk until you have it or cannot get up.", Kit.PAPER], ["Every road is different.", Kit.MUTED]], app.start_road)
	var arena := _card("The arena", [["Make a fighter and win eight bouts in the ring.", Kit.PAPER], ["Closing the game ends either one.", Kit.MUTED]], app.show_camp)
	_body.add_child(_tall(Kit.row([_tall(road), _tall(arena)], 14)))


func _question(run: Dictionary) -> void:
	var q: int = run.picks.size()
	_body.add_child(Kit.heading(Tales.QUESTIONS[q], 28))
	var cards := []
	for id in run.offers[q]:
		var x: Dictionary = Journey.table(q)[id]
		var lines := [[Journey.say(run, x.text), Kit.PAPER]]
		if q == 3:
			lines = [[Journey.reason(run, id), Kit.PAPER]]
		if q == 0:
			lines.append([x.frame + " build", Kit.MUTED])
		if q == 1:
			lines.append([D.WEAPONS[x.weapon][0], Color("90d6c6")])
		lines.append([" · ".join(Journey.gains(run, x.gives)), Kit.MINT])
		cards.append(_tall(_card(x.title, lines, func():
			Journey.answer(run, id)
			open())))
	_body.add_child(_tall(Kit.row(cards, 14)))
	var so_far := []
	for i in q:
		so_far.append(Journey.table(i)[run.picks[i]].title)
	_body.add_child(Kit.text(" · ".join(so_far) if so_far else "Question 1 of 4", 15, Kit.MUTED))


func _map(run: Dictionary) -> void:
	_body.add_child(Kit.row([Kit.heading("Where next?", 24), Kit.tag(_know(run), 16, Kit.MUTED)], 14))
	var cards := []
	for row in Journey.ahead(run):
		var node: Dictionary = run.map[run.at + 1][row]
		var go := func():
			Journey.go(run, row)
			app.show_road()
		var hint: String = Journey.say(run, Tales.EVENTS[node.event].hint) if node.event else "%d days to train, mend or settle. A shop and a smith." % Journey.TOWN_DAYS if node.kind == "town" else Journey.say(run, "{target} is here.")
		cards.append(_tall(_card(Journey.title(run, node), [[KINDS[node.kind], Color("ffab89") if node.kind in ["fight", "end"] else Color("d3a6f0") if node.kind == "strange" else Kit.MINT], [hint, Kit.PAPER]], go)))
		# The place on the map can be clicked too.
		var at := RoadArt.spot(run, run.at + 1, row) * SCALE
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.position = at - Vector2(54, 48)
		b.size = Vector2(108, 60)
		b.tooltip_text = Journey.title(run, node)
		b.pressed.connect(go)
		_strip.add_child(b)
		var n := Kit.tag(str(_picks.size()), 22, Color("fff2a4"))
		n.position = at + Vector2(-58, -30)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.add_theme_color_override("font_outline_color", Kit.INK)
		n.add_theme_constant_override("outline_size", 6)
		_strip.add_child(n)
	_body.add_child(_tall(Kit.row(cards, 14)))


func _know(run: Dictionary) -> String:
	var target: String = run.cast.target.name
	return ("You know another way to reach " + target if run.clue >= Journey.CLUES else "Known about %s: %d of %d" % [target, run.clue, Journey.CLUES]) \
		+ (". The days you lost have made them stronger" if run.late >= Journey.SLOW else "")


func _stop(run: Dictionary) -> void:
	var end: bool = run.map[run.at][run.row].kind == "end"
	var v := Kit.column(12)
	v.add_child(Kit.heading(Journey.title(run, run.map[run.at][run.row]), 26))
	var words: String = Journey.motive(run).scene if end else Tales.EVENTS[run.event].text
	if run.phase == "mark":
		words = "It is over, and you cannot put it down. Every time you close your eyes you are back there. You will have to do something with it."
	if run.phase == "close":
		words = "{target} is on the ground and is not getting up. It is very quiet."
	v.add_child(Kit.text(Journey.say(run, words), 18))
	var foe = Journey.facing(run)
	if foe != null and run.phase == "event":
		v.add_child(_tall(Control.new()))
		v.add_child(_who(foe))
	var side := Kit.column(8)
	for x in Journey.options(run):
		side.add_child(_tall(_card(x.label, [[" · ".join(x.notes), Kit.MINT if x.open else Color("8f918b")]] if x.notes else [], func():
			Journey.choose(run, x.option)
			app.show_road(), x.open)))
	_body.add_child(_tall(Kit.row([_tall(Kit.panel(v, Color("222225"), Color("494341"), 18)), _tall(side)], 14)))


func _who(e: Dictionary) -> Control:
	var words := Kit.column(4)
	words.add_child(Kit.text(e.name + ", " + e.title, 18, Color("ffda98")))
	words.add_child(Kit.text("%s · %d kilograms · %s · %s%s%s" % [e.frame, e.build.body[D.WEIGHT], Arms.title(e.weapon, e.build.make) if e.build.make else D.WEAPONS[e.weapon][0],
		D.SUITS[e.build.armor], " · Shield" if e.build.shield else "", " · Left-handed" if e.build.hand else ""], 14, Kit.MUTED))
	words.add_child(Kit.text("%s %d · Grappling %d" % [Fencing.title(e.weapon), e.build.skill[e.weapon], e.build.skill.grapple], 14, Kit.MUTED))
	words.add_child(Kit.text(" ".join(e.known), 14, Kit.MINT))
	return Kit.row([PixelView.new(16, 16, func(pen): Art.icon(pen, e.weapon), 4), words], 12)


func _after(run: Dictionary) -> void:
	var v := Kit.column(12)
	v.add_child(Kit.heading(Journey.title(run, run.map[run.at][run.row]), 26))
	if run.after:
		v.add_child(Kit.text(run.after, 18))
	for x in run.news:
		v.add_child(Kit.text(x + ".", 16, Kit.MINT))
	v.add_child(_tall(Control.new()))
	var next := func():
		if run.phase == "fight":
			app.start_road_bout()
			return
		if run.phase == "after" and run.mark:
			Journey.onward(run)
		elif Journey.again(run):
			Journey.back_to_them(run)
		else:
			Journey.onward(run)
		open()
	_picks.append(next)
	v.add_child(Kit.primary("Fight " + run.foe if run.phase == "fight" else "Go back to " + run.cast.target.name if Journey.again(run) else "Back to the road", next))
	_body.add_child(_tall(Kit.panel(v, Color("222225"), Color("494341"), 18)))


func _life(run: Dictionary) -> void:
	_body.add_child(Kit.heading("The life of " + run.cast.you.name, 26))
	var words := Kit.text(" ".join(run.life), 17)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(words)
	_body.add_child(_tall(Kit.panel(_tall(scroll), Color("222225"), Color("494341"), 18)))
	_picks = [app.start_road, app.show_title]
	_body.add_child(Kit.row([Kit.text("%d fights, %d won. %d days." % [run.fights, run.won, Journey.day(run)], 15, Kit.MUTED), Kit.button("Title", app.show_title), Kit.primary("Another life", app.start_road)], 12))


## Ratings, skills, and the life so far.
func _fighter() -> void:
	var run: Dictionary = app.run
	var c: Dictionary = run.c
	var body: VBoxContainer = app.open_modal(run.cast.you.name, 860)
	body.add_child(Kit.text("%s build · %s-handed · %s · %s%s" % [c.frame, "Left" if c.hand else "Right", Arms.title(c.weapon, c.make) if c.make else D.WEAPONS[c.weapon][0], D.SUITS[c.armor], " · Shield" if c.shield else ""], 15, Kit.MUTED))
	var left := Kit.column(6)
	for lesson in D.LESSONS:
		left.add_child(Kit.meter(D.FIELDS[lesson[1]], str(c.body[lesson[1]]), c.body[lesson[1]], Color("6fb3a4")))
	var right := Kit.column(6)
	for id in Fencing.SKILLS:
		right.add_child(Kit.meter(Fencing.title(id), str(c.skill[id]), c.skill[id], Color("d6aa62")))
	body.add_child(Kit.row([left, right], 20))
	if run.hard or run.open:
		body.add_child(Kit.text("Hardened %d · Opened %d" % [run.hard, run.open] + (" · You can fight in the dark" if run.open else ""), 15, Color("d3a6f0")))
	if run.wounds:
		body.add_child(Kit.text("Wounds", 18, Color("efc07b")))
		for w in run.wounds:
			body.add_child(Kit.row([Kit.text(D.cap(w.site) + ": " + Scars.text(w), 15), Kit.tag(Scars.fate(w), 14, Kit.RED if w.kind == "bad" else Kit.MUTED)]))
	body.add_child(Kit.text(" ".join(run.life), 15))
