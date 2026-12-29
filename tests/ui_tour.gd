extends SceneTree
## Drives the real interface through its buttons and fails on any script error it can see.
## Needs a display for pictures: godot --path . -s tests/ui_tour.gd -- <folder>
## Headless it still presses everything. It uses its own save file.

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


func press(words: String) -> bool:
	for b in buttons(main._overlay if main._overlay.visible else main._content):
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


func settle() -> void:
	for i in 3:
		await process_frame


func shot(title: String) -> void:
	await settle()
	var wide: float = main._content.get_combined_minimum_size().x
	check(wide <= main._content.size.x + 1, "%s fits the width (%d > %d)" % [title, wide, main._content.size.x])
	if folder != "":
		await RenderingServer.frame_post_draw
		if main._bout.visible:
			var picture: Image = main._bout._scene.texture.get_image()
			var colors := {}
			for i in 200:
				colors[picture.get_pixel(i, i * 107 / 199)] = true
			check(colors.size() > 20, title + " shows the fight scene")
		root.get_texture().get_image().save_png(folder.path_join(title + ".png"))


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args:
		folder = args[0]
	tour()


func tour() -> void:
	root.size = Vector2i(490, 900)
	main = load("res://scenes/main.tscn").instantiate()
	main.career.path = "user://ui_tour.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.career.path))
	root.add_child(main)
	await shot("01_roster")
	await press("Duelist")
	await shot("02_arena")
	await press("Shop"); await shot("03_shop")
	await press("12 silver")
	check(main.career.data.weapon == "dagger", "bought a dagger")
	await press("Equip")
	check(main.career.data.weapon == "", "the first owned item is bare hands")
	main._camp.Career.purchase(main.career.data, 3)
	await press("Train"); await shot("04_train")
	await press("Arena"); await press("Fight Iva"); await shot("05_bout")

	var g = main.duel
	await press("All moves"); await shot("06_all_moves")
	for x in ["Footwork", "Gear", "Tavern", "Grapple"]:
		if x == "Grapple" or g.moves(g.you, g.foe).any(func(m): return m.group == x):
			await press("Arena" if x == "Tavern" else x)
	await press("Hide odds"); await shot("07_hidden_odds"); await press("Show odds"); await press("Move details"); await press("Move details")
	await press("You ›"); await press("Head"); await shot("08_inspect"); await press("Close")
	await press("Rules"); await shot("09_rules"); await press("Close")
	await press("Openings")
	var before := var_to_str(g.snapshot())
	main._bout._choose(main._bout._shown[0])
	await settle()
	check(var_to_str(g.snapshot()) != before, "a move changes the bout")
	await press("Go back")
	check(var_to_str(g.snapshot()) == before, "Go back restores the bout")
	await press("Withdraw"); await shot("10_withdraw"); await press("Stay")
	var slowest := 0
	while not g.finished():
		var clock := Time.get_ticks_msec()
		main._bout._choose(main._bout._shown[0])
		slowest = maxi(slowest, Time.get_ticks_msec() - clock)
		await process_frame
		if g.t > 200 and g.t < 400:
			await shot("11_midfight")
	print("Slowest turn %d ms" % slowest)
	await shot("12_ending")
	await press("Review fight"); await shot("13_log"); await press("Close")
	var coins: int = main.career.data.coins
	await press("Collect"); await shot("14_paid")
	check(main.career.data.coins > coins and main.bout == null, "the purse is paid once")
	await press("Record"); await shot("15_record")

	await press("Practice and sandbox"); await shot("16_setup")
	await press("Vanguard"); await press("Mace"); await press("Your build"); await shot("17_build")
	await press("Powerful"); await press("Matchup laboratory"); await press("Save pair"); await press("Swap sides"); await press("Load pair")
	check(main._setup.specs[0].body[1] == 108, "a saved pair is restored")
	await press("Simulate duels")
	while main._setup._busy:
		await process_frame
	check(main._setup._results.contains("Mean duration"), "the laboratory reports")
	main._setup.crowd = true
	await press("Fight as a vanguard"); await shot("18_two_opponents")
	check(g.flank != null and main.career.data.record.size() == 1, "Mara joins, and the career is untouched")
	await press("New duel"); await press("Resume the fight"); await press("New duel")
	for x in [["Hold the spear", "rush"], ["Face the spear", "inside"], ["leg lock", "legs"], ["armbar", "arms"], ["bleeding", "blood"], ["ruined", "hand"], ["disarm", "disarm"], ["Practice a throw", "throws"]]:
		await press(x[0])
		check(g.mode == x[1], "drill " + x[1])
		await shot("20_drill_" + x[1])
		for i in g.lesson_steps().size():
			check(main._bout._hint != null, "gold move in " + x[1])
			main._bout._choose(main._bout._shown[0])
			await settle()
		if x[1] == "hand":
			await press("Aim"); await press("Head"); await press("Nose"); await shot("21_aim"); await press("nose"); check(g.turn == 1, "an aimed strike commits")
		if g.finished():
			await press("Change build")
		else:
			await press("New duel")
	root.size = Vector2i(1280, 800); await shot("22_wide")
	root.size = Vector2i(360, 640); await shot("23_narrow")
	var again = load("res://scripts/career.gd").new()
	again.path = main.career.path
	again.load_saved()
	check(again.data != null and var_to_str(again.data) == var_to_str(main.career.data), "the career is on disk")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.career.path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://lab.json"))
	print("Interface tour finished: %d presses, %d failures" % [presses, failures])
	quit(1 if failures else 0)
