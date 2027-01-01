extends SceneTree
## Drives the real interface through its buttons and fails on any script error it can see.
## Needs a display for pictures: godot --path . -s tests/ui_tour.gd -- <folder>
## Headless it still presses everything. It uses its own save files.

var main
var folder := ""
var failures := 0
var presses := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAILED: ", what)


func buttons(node: Node, out := []) -> Array:
	for c in node.get_children():
		if c is Control and not c.visible:
			continue
		if c is Button:
			out.append(c)
		buttons(c, out)
	return out


func label_of(b: Button) -> String:
	if b.text != "":
		return b.text
	var parts := []
	var stack: Array = b.get_parent().get_children()
	while stack:
		var n = stack.pop_front()
		if n is Label:
			parts.append(n.text)
		stack = n.get_children() + stack
	return " ".join(parts)


var _ring := []


func press(words: String) -> bool:
	for b in buttons(main._overlay if main._overlay.visible else main):
		if label_of(b).contains(words):
			check(not b.disabled, "enabled: " + words)
			presses += 1
			if b.toggle_mode:
				b.button_pressed = not b.button_pressed
			else:
				b.pressed.emit()
			await settle()
			return true
	check(false, "button: " + words)
	return false


## Opens the bout menu and presses one of its buttons.
func from_menu(words: String) -> void:
	await press("Menu")
	await press(words)


func settle() -> void:
	for i in 3:
		await process_frame


func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	root.push_input(e)
	presses += 1
	await settle()


func shot(title: String, one_page := false) -> void:
	await settle()
	var need: Vector2 = main._content.get_combined_minimum_size()
	if main._bout.visible and one_page:
		var now := [root.size, main._bout._stage.size]
		check(_ring.is_empty() or _ring[0] != now[0] or _ring[1] == now[1], "%s keeps the ring's size: %s, was %s" % [title, now, _ring])
		_ring = now
		for sc in main._bout.find_children("*", "ScrollContainer", true, false):
			if main._bout._group == "" and sc.get_child_count() and sc.get_child(0) is GridContainer and sc.get_child(0).size.y > sc.size.y + 1:
				check(false, "%s shows every suggestion without scrolling: %d over" % [title, sc.get_child(0).size.y - sc.size.y])
	check(need.x <= main._content.size.x + 1, "%s fits the width (%d > %d)" % [title, need.x, main._content.size.x])
	if one_page:
		check(not main._scroll.get_v_scroll_bar().visible, title + " fits on one page (%d)" % need.y)
	for b in buttons(main._overlay if main._overlay.visible else main):
		if b.text != "" and not b is OptionButton:
			var room: float = b.size.x - b.get_theme_stylebox("normal").get_minimum_size().x
			for word in b.text.split(" "):
				var wide: float = b.get_theme_font("font").get_string_size(word, 0, -1, b.get_theme_font_size("font_size")).x
				check(wide <= room + 1, "%s cuts off %s" % [title, word])
	if main._bout.visible:
		check(main._bout._stage.size.y >= 300, "%s leaves room for the ring (%d)" % [title, main._bout._stage.size.y])
		var tall: float = main._bout.get_child(0).get_child(1).size.y
		check(tall >= main._bout.size.y - 1, "%s gives the log the whole right side (%d)" % [title, tall])
		var ring: Vector2 = main._bout._scene.size
		check(ring.x >= main._bout._stage.size.x - 1 and ring.y >= main._bout._stage.size.y - 1, "%s fills its corner with the ring (%s)" % [title, ring])
	if folder != "":
		await RenderingServer.frame_post_draw
		if main._bout.visible:
			var picture: Image = main._bout._scene.texture.get_image()
			var colors := {}
			for y in range(0, picture.get_height(), 2):
				for x in range(0, picture.get_width(), 2):
					colors[picture.get_pixel(x, y)] = true
			check(colors.size() > 20, title + " shows the fight scene")
		root.get_texture().get_image().save_png(folder.path_join(title + ".png"))


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args:
		folder = args[0]
	tour()


func remove_saves() -> void:
	for path in ["user://ui_tour_lab.json", "user://ui_tour_style.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Whole lives on the road. Fights are decided at once, since bouts are toured elsewhere.
func road() -> void:
	var seen := {}
	for n in 6:
		if n == 0:
			await press("The road")
		main.run = main.Journey.begin(40 + n)
		main.show_road()
		await settle()
		for k in 90:
			var r: Dictionary = main.run
			var page: String = r.phase + (str(r.picks.size()) if r.phase == "open" else r.event if r.phase == "event" else "")
			if not seen.has(page):
				seen[page] = true
				if r.phase != "town":
					await shot("60_road_" + page, true)
				if r.phase == "road":
					await press("Your fighter"); await shot("61_road_fighter"); await key(KEY_ESCAPE)
			if r.phase == "over":
				break
			if r.phase == "town":
				if n == 0:
					# Hurt and frightened, for the page that deals with it.
					for site in ["left knee", "right wrist", "left ribs", "jaw", "right thigh"]:
						r.wounds.append({"site": site, "kind": "flesh" if site == "right thigh" else "bad", "shock": 5.0, "layers": {"bone": "fractured"} if site != "right thigh" else {"skin": "split"}, "damage": {}, "days": 1, "cost": 1})
					r.nerve = 35
					for tab in ["Recover", "Body", "Shop", "Smith", "Skills", "Recover"]:
						await press(tab); await shot("62_town_" + tab, true)
					await press("Mend, 1 day"); await press("Settle a day")
					check(r.nerve == 65 and main.Journey.bad(r).size() == 3, "mended and settled")
				await press("Back to the road")
			elif main._road._picks.size() > 1:
				await key(KEY_1 + k % main._road._picks.size())
			else:
				await key(KEY_1)
			if main._screen == main._bout:
				if k % 2:
					await from_menu("Withdraw"); await press("Give up")
				else:
					if not seen.has("nerve"):
						seen.nerve = true
						main.duel.you.nerve = 22.0
						main.duel.foe.nerve = 30.0
						main.duel.foe.spirit = "panicked"
						main._bout.render()
						await shot("65_nerve", true)
						await from_menu("Inspect your body"); await shot("66_nerve_inspect"); await press("Close")
					main.duel.foe.pain = 100
					main._bout.render()
					await settle()
					await press("Continue")
				check(main.bout == null and main._screen == main._road, "a fight leads back to the story")
		check(main.run.phase == "over", "life %d reaches its end" % n)
		if n == 0:
			for size in [Vector2i(960, 600), Vector2i(2560, 1080)]:
				main.run = main.Journey.begin(3)
				main.show_road()
				root.size = size
				await shot("63_road_%d" % size.x, true)
				for i in 4:
					await key(KEY_1)
				await shot("64_map_%d" % size.x, true)
			root.size = Vector2i(1280, 800)
			await settle()
			await press("Leave"); await press("Leave")
			check(main.run == null and main.career.data == null, "leaving ends the life")
	# Every strange place, and the page that follows one.
	for id in main.Journey.T.EVENTS.keys().filter(func(e): return main.Journey.T.EVENTS[e].kind == "strange"):
		var r: Dictionary = main.Journey.begin(77)
		for x in [0, 0, 0]:
			main.Journey.answer(r, r.offers[r.picks.size()][x])
		main.Journey.answer(r, "save" if id == "voice" else "truth")
		r.cast.spared = {"name": "Nadir", "state": "alive", "weapon": ""}
		r.open = 1
		r.at = 3
		r.map[4][0] = {"kind": "strange", "event": id, "went": false}
		main.run = r
		main.show_road()
		await settle()
		main.Journey.go(r, 0)
		main.show_road()
		await shot("67_strange_" + id, true)
		if id == "seam":
			await key(KEY_1)
			await press("Fight " + r.foe)
			check(main.duel.dark and main._screen == main._bout, "a fight in the dark")
			await shot("68_dark", true)
			main.duel.foe.pain = 100
			main._bout.render()
			await settle()
			await press("Continue")
			r.mark = true
			await key(KEY_1)
			check(r.phase == "mark", "a mark to deal with")
			r.hard = 1
			main._road.open()
			await shot("69_mark", true)
			await key(KEY_2)
			check(r.open == 2, "opened")
			await press("Your fighter"); await shot("69_opened"); await key(KEY_ESCAPE)
	main.show_title()
	await settle()


## A career bout on squares, by keys alone.
func squares() -> void:
	main.show_camp()
	await settle()
	await shot("30_arena_squares", true)
	main.start_career_bout()
	await settle()
	var g = main.duel
	var b = main._bout
	check(g.squares and b.g == g, "the arena uses squares")
	await shot("31_squares", true)
	# A surrender leads the cards and can be refused, taken back and accepted.
	var before_plea: Dictionary = g.snapshot()
	g.foe.act = null
	g.foe.build.who.temper = "early"
	g.commit(g.foe, {"k": "yield", "lie": false})
	b.render()
	check(b._shown[0].k == "accept" and b._intent().contains(g.plea()), "the plea is on screen")
	await shot("31b_plea", true)
	await key(KEY_1)
	check(g.finished() and g.out(g.you) == "", "accepting wins")
	await shot("31c_spared", true)
	await key(KEY_BACKSPACE)
	check(not g.finished(), "accepting can be taken back")
	g.restore(before_plea)
	b.render()
	var fresh := var_to_str(g.snapshot())
	g.feet.you = Vector2(-2, 3)
	b.render()
	var tick: int = g.t
	await key(KEY_KP_4)
	check(g.t == tick and g.feet.you == Vector2(-2, 3), "walking into the wall costs nothing")
	# Hold her still, so only the player's own steps show.
	for x in [[KEY_KP_6, Vector2(1, 0)], [KEY_KP_8, Vector2(0, -1)], [KEY_KP_3, Vector2(1, 1)], [KEY_KP_7, Vector2(-1, -1)], [KEY_KP_1, Vector2(-1, 1)]]:
		g.foe.act = null
		g.foe.next = g.t + 500
		var from: Vector2 = g.feet.you
		await key(x[0])
		check(g.feet.you == from + x[1], "%s steps one square" % OS.get_keycode_string(x[0]))
	g.feet = {"you": Vector2(4, 3), "foe": Vector2(5, 4), "way": Vector2(1, 1)}
	b.render()
	await shot("32_squares_slant", true)
	# They are about to step away, and the cards say so.
	g.commit(g.foe, g.moves(g.foe, g.you).filter(func(m): return m.has("to") and m.k == "back")[0])
	b.render()
	await shot("32_squares_leaving", true)
	g.foe.act = null
	b.render()
	g.foe.next = g.t + 500
	tick = g.t
	await key(KEY_KP_3)
	check(g.t == tick and b._group == "Strike", "walking into her opens the blows and costs nothing")
	await shot("33_squares_aim", true)
	b._tab("")
	await key(KEY_G)
	check(b._group != "", "G opens every move")
	for x in b._open_groups(g.moves(g.you, g.foe)):
		b._tab(x)
		await shot("34_squares_" + (x if x else "Suggested"), true)
	b._tab("")
	await settle()
	for x in [["Style", 1]]:
		var pick: OptionButton = b.find_child(x[0], true, false)
		pick.select(x[1])
		pick.item_selected.emit(x[1])
		await settle()
	check(b._order.style == "Press" and main.advice().style == "Press" and b.find_child("Goal", true, false) == null, "the style is kept and goals are gone")
	check(b._why.has(b._shown[0].id) or b._shown[0].k == "rest", "the plan leads the suggestions")
	var body = b.find_child("IconFoe", true, false)
	body.picked.emit("R arm")
	await settle()
	check(b._order.part == "R arm" and b._group == "" and b._shown.all(func(m): return b.Offers.concerns(g, m, "R arm") or b.Offers._answers(m, g)), "clicking a part keeps the suggestions to it")
	await shot("34_squares_directed", true)
	await key(KEY_T)
	check(b._order.part == "R hand", "T moves to the next part")
	b._target("head")
	await settle()
	await shot("34_squares_head", true)
	b._target("")
	b._order.style = "Balanced"
	b.render()
	await settle()
	var clock: int = g.t
	await key(KEY_RIGHT)
	await key(KEY_DOWN)
	check(b._at == 3 and g.t == clock, "arrows move between the cards")
	await shot("34_squares_lit", true)
	var chosen: String = b._shown[3].k
	await key(KEY_ENTER)
	check(g.t > clock and b._at == 0 and chosen in g.you.recent, "Enter plays the lit card")
	await key(KEY_BACKSPACE)
	for i in 14:
		if not g.finished():
			await key(KEY_1)
			await shot("35_squares_%02d" % i, true)
	while not b._undo.is_empty():
		await key(KEY_BACKSPACE)
	check(g.feet.foe == Vector2(5, 3) and fresh.contains("facing"), "going back returns her to her square")
	main.withdraw()
	await settle()


func tour() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 800)
	main = load("res://scenes/main.tscn").instantiate()
	remove_saves()
	root.add_child(main)
	await settle()
	main._setup.lab_path = "user://ui_tour_lab.json"
	main.prefs_path = "user://ui_tour_style.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.prefs_path))
	await shot("00_title", true)
	await road()
	await press("The arena"); await shot("01_roster", true)
	if folder != "":
		# A picture that was let go too early draws as a solid white block.
		var banner: Image = main._content.find_children("*", "TextureRect", true, false)[0].texture.get_image()
		var white := 0
		for y in banner.get_height():
			for x in banner.get_width():
				white += int(banner.get_pixel(x, y) == Color.WHITE)
		check(white < 200, "the banner is painted (%d white)" % white)
	await press("Enter the arena"); await shot("02_arena", true)
	await press("Shop"); await shot("03_shop", true)
	await press("12 silver")
	check(main.career.data.weapon == "dagger", "bought a dagger")
	main._camp.Career.purchase(main.career.data, 3)
	await press("Body"); await shot("04_train"); await press("Skills"); await shot("04_skills", true)
	await press("Arena"); await press("Fight " + main.career.rival(main.career.data).name); await shot("05_bout", true)

	var g = main.duel
	var b = main._bout
	check(b._shown.size() in range(1, 5), "full control shows the moves")
	for x in b._open_groups(g.moves(g.you, g.foe)):
		b._tab(x)
		await shot("06_tab_" + (x if x else "Suggested"), true)
	b._tab("")
	await settle()
	var started := var_to_str(g.snapshot())
	await key(KEY_G)
	check(b._group != "", "G opens the next tab")
	b._tab("")
	await settle()
	g.you.load["L arm"] = 95.0
	check(b._grip_warning({"k": "cradle", "p": "L arm", "use": 9}).contains("too tired"), "an exhausted hand gets a warning")
	g.you.load["L arm"] = 0.0
	check(b._grip_warning({"k": "cradle", "p": "L arm", "use": 9}) == "", "a fresh hand does not")
	check(b.find_children("Icon*", "", true, false).size() == 2, "both bodies are shown")
	check(["Pain", "Bled", "Tired"].all(func(x): return b.find_child("StatsFoe", true, false).find_child(x, true, false) != null) and b.find_child("StatsYou", true, false).find_child("Tired", true, false).text == "Tired %d%%" % roundi(g.you.fat), "pain, bleeding and tiredness are beside each body")
	await from_menu("Exact numbers"); await press("Resume"); await shot("07_hidden_odds", true); await from_menu("Exact numbers"); await press("Resume")
	await from_menu("Inspect"); await press("Head"); await shot("08_inspect")
	await key(KEY_1)
	check(var_to_str(g.snapshot()) == started, "number keys do nothing behind a window")
	await key(KEY_ESCAPE)
	check(not main._overlay.visible, "Escape closes a window")
	await from_menu("Rules"); await shot("09_rules"); await press("Close")
	b._preview(b._shown[0]); await shot("10_preview", true)
	await key(KEY_1)
	check(var_to_str(g.snapshot()) != started, "1 plays the first move")
	await key(KEY_BACKSPACE)
	check(var_to_str(g.snapshot()) == started, "Backspace restores the bout")
	await key(KEY_ESCAPE); await shot("11_menu"); await press("Withdraw"); await shot("11_withdraw"); await press("Stay")
	var slowest := 0
	while not g.finished():
		var clock := Time.get_ticks_msec()
		b._pick(0)
		slowest = maxi(slowest, Time.get_ticks_msec() - clock)
		await settle()
		check(not main._scroll.get_v_scroll_bar().visible, "the bout stays on one page at tick %d" % g.t)
		if g.t > 200 and g.t < 500:
			await shot("12_midfight", true)
	print("Slowest turn %d ms" % slowest)
	await shot("13_ending", true)
	await key(KEY_L); await shot("14_log"); await press("Close")
	var coins: int = main.career.data.coins
	await press("Collect"); await shot("15_paid")
	check(main.career.data.coins > coins and main.bout == null, "the purse is paid once")
	await press("Record"); await shot("16_record")

	await press("Practice"); await shot("17_setup", true)
	await press("Expert"); await press("Mace"); await press("Weapon and ratings"); await shot("18_build")
	await press("Powerful"); await press("Save"); await press("Swap sides"); await press("Load")
	check(main._setup.specs[0].body[1] == 108, "a saved pair is restored")
	await press("Simulate duels")
	while main._setup._busy:
		await process_frame
	check(main._setup._results.contains("Mean duration"), "the laboratory reports")
	await press("See every duel"); await shot("19_laboratory"); await press("Close")
	await press("Mara joins"); await press("Fight"); await shot("20_two_opponents", true)
	check(g.flank != null and main.career.data.record.size() == 1, "Mara joins, and the career is untouched")
	await from_menu("New duel"); await press("Resume the fight"); await from_menu("New duel")
	for x in main._setup.DRILLS:
		await press(x[0])
		check(g.mode == x[1], "drill " + x[1])
		await shot("21_drill_" + x[1], true)
		for i in g.lesson_steps().size():
			check(b._hint != null, "gold move in " + x[1])
			b._pick(0)
			await settle()
		if x[1] == "hand":
			b._tab("Strike"); await settle(); await press("Head"); await press("Nose"); await shot("22_aim", true); await key(KEY_1)
			check(g.turn == 1 and g.entries_log.any(func(e): return e.move.contains("nose")), "an aimed strike commits")
		if g.finished():
			await press("Change build")
		else:
			await from_menu("New duel")
	await press("Resume the fight")
	for size in [Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(2560, 1440), Vector2i(1366, 768), Vector2i(960, 600)]:
		root.size = size
		await shot("23_size_%d" % size.x, true)
	root.size = Vector2i(1280, 800)
	await squares()
	check(main.career.path == "" and load("res://scripts/main.gd").new().career.data == null, "a run is not kept")
	main.show_camp()
	await settle()
	await press("Start over"); await shot("40_start_over"); await press("Stay")
	check(main.career.data != null, "staying keeps the fighter")
	await press("Start over"); await press("Start over")
	check(main.career.data == null, "starting over clears the career")
	await shot("42_create", true)
	await press("Wiry"); await press("Hatchet")
	for i in 4:
		await press("+")
	check(buttons(main).filter(func(b): return b.text == "+").all(func(b): return b.disabled), "the points run out")
	await press("Enter the arena")
	check(main.career.data.skill.hatchet == 30 and main.career.data.weapon == "hatchet" and main.career.data.frame == "Wiry" and main.career.data.body[3] == 63, "the fighter made is the fighter who enters")
	main.show_camp()
	await press("Skills"); await shot("44_skills", true)
	await press("Train a day"); await shot("44_skills_trained", true)
	check(main.career.data.skill.hatchet == 38 and main.career.data.days == 1, "a day trains the weapon")
	for id in main._camp.Fencing.SKILLS:
		main._camp._seen = id
		main.career.data.skill[id] = 45
		main.career.data.body[3] = 112
		main._camp.open(5)
		await settle()
		await shot("44_skill_" + (id if id else "hands"), true)
	await press("Body"); await press("Train a day"); await shot("44_body", true)
	check(main.career.data.days == 0, "or the body")
	main.career.data.wins = 1
	main.career.data.coins = 300
	await press("Smith"); await shot("46_smith", true)
	var piece: Dictionary = main.career.rack(main.career.data)[1]
	await press(str(main._camp.Arms.price(piece.w, piece.make)) + " silver")
	check(main.career.data.pieces.size() == 1 and main.career.data.make == main.career.data.pieces[0].make, "bought from the smith")
	for win in 6:
		main.career.data.wins = win
		for each in main.career.rack(main.career.data):
			main.career.data.coins = 300
			main.career.forge(main.career.data, each)
		main.career.data.wins = win + 1
		main._camp.open(4)
		await settle()
		await shot("47_smith_bought", true)
	main.career.data.wins = 1
	main.career.data.coins = 300
	await press("Shop"); await shot("48_shop_squares", true)
	await press("Arena"); await shot("49_arena_squares", true)
	main.career.data.wins = 7
	main.show_camp()
	await press("Fight " + main.career.rival(main.career.data).name)
	main._bout._inspect(main.duel.foe); await shot("50_inspect_armor"); await press("Close")
	for i in 14:
		if main.duel == null or main.duel.finished():
			break
		main._bout._pick(0)
		await settle()
	await shot("51_against_plate")
	main.withdraw()
	main.career.data.wins = 1
	main.show_camp()
	await settle()
	await press("Fight " + main.career.rival(main.career.data).name)
	await from_menu("Trained attacks"); await shot("45_bout_techniques"); await press("Close")
	var bout = main._bout.g
	if bout != null:
		bout._filmed(bout.you, bout.foe, "swing", {"k": "heavy", "p": "R arm"}, true, 110.0)
		await from_menu("Watch the last exchange"); await shot("46_side_view"); await press("Close")
	check(bout != null, "found the fight for the side view")
	main.withdraw()
	await settle()
	await press("Start over"); await press("Start over")
	await press("Enter the arena")
	check(main.career.data.wins == 0 and main.career.data.skill.sabre == 30, "a new fighter starts at bout 1")
	await shot("41_new_fighter", true)
	remove_saves()
	print("Interface tour finished: %d presses, %d failures" % [presses, failures])
	quit(1 if failures else 0)
