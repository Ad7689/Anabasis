extends VBoxContainer
## The practice sandbox: builds, drills and the matchup laboratory.
## Nothing here touches the career.

const D = preload("res://scripts/data.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const Art = preload("res://scripts/ui/art.gd")
const PixelView = preload("res://scripts/ui/pixel_view.gd")
const Duel = preload("res://scripts/duel.gd")
const LAB_PATH := "user://lab.json"

var app
var selection := {"style": "Duelist", "weapon": "sabre"}
var specs := [{"body": D.PHYSIQUE.Average.duplicate()}, {"body": D.PHYSIQUE.Average.duplicate()}]
var kit := "hatchet"
var vary := true
var crowd := false

var _can_resume := false
var _open := {}
var _slot := 0
var _runs := 0
var _lab_note := ""
var _results := ""
var _busy := false


func _init(main) -> void:
	app = main
	add_theme_constant_override("separation", 9)


func open(can_resume: bool) -> void:
	_can_resume = can_resume
	draw_choices()


func draw_choices() -> void:
	Kit.clear(self)
	add_child(Kit.button("Resume the fight" if _can_resume else "Return to arena", app.resume_bout if _can_resume else app.show_camp))
	if _can_resume:
		add_child(Kit.button("Abandon it and return to arena", func(): app.show_camp()))
	add_child(Kit.heading("Practice and sandbox"))
	add_child(Kit.text("Choose a fighter or try the rush from either side.", 16, Color("cfc3ac"), Kit.serif))
	add_child(Kit.grid([_trial("Hold the spear", "Stop a rush", "rush"), _trial("Face the spear", "Get inside", "inside")], 2, 8))

	_label("Class")
	var classes := []
	for s in D.STYLES:
		var v := Kit.column(3)
		v.add_child(Kit.text(s, 18, Kit.PAPER, Kit.serif_bold))
		v.add_child(Kit.text(D.STYLES[s].tag, 12, Color("d3cabc")))
		classes.append(_choice(v, s == selection.style, func(): selection.style = s))
	add_child(Kit.grid(classes, 2))
	add_child(Kit.text(D.STYLES[selection.style].detail, 14, Color("ded7c8")))

	_label("Weapon")
	var weapons := []
	for w in D.WEAPONS:
		var v := Kit.column(3)
		v.add_child(PixelView.new(26, 26, func(pen): Art.icon(pen, w), 1.1))
		var name_label := Kit.text(D.WEAPONS[w][0], 13)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(name_label)
		weapons.append(_choice(v, w == selection.weapon, func(): selection.weapon = w))
	add_child(Kit.grid(weapons, 3))
	add_child(Kit.text(D.WEAPONS[selection.weapon][1] + " Reach · " + D.RANGES[D.REACH[selection.weapon]] + ".", 14, Color("ded7c8")))
	var best: String = D.STYLES[selection.style].best
	if best != selection.weapon:
		add_child(Kit.button("Try " + ("the " + best if best != "" else "bare hands"), func():
			selection.weapon = best
			draw_choices()))

	_label("Orra’s weapon")
	var kits := ["hatchet", "spear", "dagger", "sabre", "mace", ""]
	add_child(Kit.options(kits.map(func(w): return D.WEAPONS[w][0]), kits.find(kit), func(i):
		kit = kits[i]
		draw_choices()))
	add_child(Kit.check("Vary Orra’s opening each fight", vary, func(on): vary = on))
	for i in 2:
		add_child(Kit.fold(_build_title(i), _build_panel.bind(i), _open.get(i, false), func(on): _open[i] = on))
	add_child(Kit.fold("Matchup laboratory", _lab_panel, _open.get("lab", false), func(on): _open["lab"] = on))
	add_child(Kit.check("Fight two opponents · Mara joins Orra", crowd, func(on): crowd = on))
	add_child(Kit.primary("Fight as a " + selection.style.to_lower() + (" with a " + selection.weapon if selection.weapon != "" else " with bare hands"), _enter))

	_label("Drills")
	for x in [["Practice a leg lock as a Wrestler", "legs"], ["Practice an armbar as a Brawler", "arms"], ["Fight a bleeding opponent", "blood"],
			["Fight with a ruined sword hand", "hand"], ["Guided disarm", "disarm"], ["Practice a throw", "throws"]]:
		add_child(Kit.button(x[0], app.start_duel.bind(x[1])))


func _label(words: String) -> void:
	add_child(Kit.text(words, 15, Color("efc07b"), Kit.sans_bold))


func _trial(title: String, note: String, mode: String) -> Control:
	var v := Kit.column(2)
	v.add_child(Kit.text(title, 18, Color("f4d69a"), Kit.serif))
	v.add_child(Kit.text(note, 13, Color("d9d1bf")))
	return Kit.card(v, app.start_duel.bind(mode), Color("22292b"), Color("a48250"))


func _choice(content: Control, on: bool, pick: Callable) -> Control:
	return Kit.card(content, func():
		pick.call()
		draw_choices(), Color("193836") if on else Color("22292b"), Color("85ccbb") if on else Color("3c4342"), 8)


## Copies the sandbox choices onto a duel.
func apply(duel) -> void:
	duel.selection = selection.duplicate()
	duel.specs = specs.duplicate(true)
	duel.kit = kit
	duel.ambush = crowd
	duel.requested_seed = null if vary else 42


func _enter() -> void:
	apply(app.duel)
	app.start_duel("")


# ── Builds ──────────────────────────────────────────────────────

func _build_title(i: int) -> String:
	return ("Orra’s build" if i else "Your build") + " · " + str(specs[i].body[D.WEIGHT]) + " kilograms"


func _build_panel(v: VBoxContainer, i: int) -> void:
	var x: Dictionary = specs[i]
	var presets := []
	for key in D.PHYSIQUE:
		presets.append(Kit.button(key, func():
			x.body = D.PHYSIQUE[key].duplicate()
			draw_choices(), 13))
	presets.append(Kit.button("Randomize", func():
		var base: Array = D.PHYSIQUE.values().pick_random()
		x.body = range(base.size()).map(func(j): return base[j] + D.jround((randf() - 0.5) * (10 if j < 3 else 20)))
		draw_choices(), 13))
	v.add_child(Kit.grid(presets, 3))
	if i:
		_picker(v, x, "style", "Orra’s class", ["None"] + D.STYLES.keys())
	_picker(v, x, "past", "Background", D.HISTORIES.map(func(h): return h[0]))
	_picker(v, x, "study", "Special practice", ["None"] + D.SCHOOLS)
	var covered: Array = D.HISTORIES[x.get("past", 0)][1].map(func(j): return D.SCHOOLS[j].to_lower())
	v.add_child(Kit.text("Background training covers " + (" and ".join(covered) if covered else "no disciplines")
		+ ". Each level gives 4 points of accuracy in contests and reduces preparation by 6%.", 14, Kit.MUTED))
	var weapon: String = kit if i else selection.weapon
	var g = Duel.forge(weapon, x)
	if g == null:
		v.add_child(Kit.text("Fighting barehanded.", 14, Kit.MUTED))
	else:
		v.add_child(Kit.text("%s · %d centimeters · %d grams" % [D.WEAPONS[weapon][0], g.cm, g.grams], 15, Color("edc17e"), Kit.sans_bold))
		_picker(v, x, "metal", "Working metal", ["Steel", "Soft iron", "Bronze"])
		_picker(v, x, "length", "Length", ["Standard", "Short", "Long"])
		_picker(v, x, "bulk", "Thickness", ["Standard", "Light", "Thick"])
		_picker(v, x, "balance", "Balance", ["Standard", "Toward the hand", "Toward the tip"])
		v.add_child(Kit.text("Relative swing inertia %d%%. More weight toward the tip increases impact and slows recovery. Steel keeps the keenest edge. Length helps at maximum reach."
			% D.jround(g.inertia * 100), 14, Kit.MUTED))
	_picker(v, x, "armor", "Armor", D.SUITS)
	_picker(v, x, "shield", "Left hand", ["Free", "Round shield"])
	v.add_child(Kit.text("Mail covers the torso and upper arms. Plate also covers thighs and skull. Both add fatigue. A shield occupies the left hand and can guard the upper body at a distance.", 14, Kit.MUTED))
	v.add_child(Kit.text("Weight helps with pins and tackles. Against a heavier fighter, try a trip. Grip slows hand fatigue while holding. Higher endurance reduces fatigue. Coordination improves accuracy. Reflexes shorten preparation. Ratings center on 50.", 14, Kit.MUTED))
	for j in D.FIELDS.size():
		var value := Kit.tag(str(x.body[j]), 14, Color("9bdacb"))
		var s := HSlider.new()
		s.min_value = D.FIELD_MIN[j]
		s.max_value = D.FIELD_MAX[j]
		s.value = x.body[j]
		s.custom_minimum_size.y = 26
		s.scrollable = false
		s.value_changed.connect(func(n):
			x.body[j] = int(n)
			value.text = str(int(n)))
		v.add_child(Kit.row([Kit.text(D.FIELDS[j]), value]))
		v.add_child(s)


func _picker(v: VBoxContainer, x: Dictionary, key: String, title: String, values: Array) -> void:
	var o := Kit.options(values, x.get(key, 0), func(j):
		x[key] = j
		draw_choices())
	v.add_child(Kit.row([Kit.text(title), o]))


# ── Laboratory ──────────────────────────────────────────────────

func _lab_panel(v: VBoxContainer) -> void:
	v.add_child(Kit.options(["First", "Second", "Third"], _slot, func(i): _slot = i))
	v.add_child(Kit.row([Kit.button("Save pair", _pair.bind("save")), Kit.button("Load pair", _pair.bind("load")), Kit.button("Swap sides", _pair.bind("swap"))]))
	if _lab_note != "":
		v.add_child(Kit.text(_lab_note, 14, Color("9bdfcd")))
	v.add_child(Kit.text("Both fighters choose automatically. Orra starts with a scripted opening. Compare the same seeds across builds. A fight stops after 120 decisions.", 14, Kit.MUTED))
	var run := Kit.button("Simulating…" if _busy else "Simulate duels", _run_batch)
	run.disabled = _busy
	v.add_child(Kit.row([Kit.options(["5", "20", "50"], _runs, func(i): _runs = i), run]))
	if _results != "":
		v.add_child(Kit.text(_results, 13))


func _pair(action: String) -> void:
	var slots := {}
	if FileAccess.file_exists(LAB_PATH):
		var saved = str_to_var(FileAccess.get_file_as_string(LAB_PATH))
		if saved is Dictionary:
			slots = saved
	match action:
		"swap":
			var style: String = D.STYLES.keys()[maxi(1, specs[1].get("style", 0)) - 1]
			specs.reverse()
			specs[1].style = D.STYLES.keys().find(selection.style) + 1
			var weapon: String = kit
			kit = selection.weapon
			selection = {"style": style, "weapon": weapon}
			_lab_note = "Sides exchanged. An unclassed opponent becomes a Duelist on your side."
		"save":
			slots[_slot] = {"selection": selection, "kit": kit, "specs": specs}
			var file := FileAccess.open(LAB_PATH, FileAccess.WRITE)
			if file:
				file.store_string(var_to_str(slots))
			_lab_note = "Saved on this device." if file else "The save file could not be written."
		"load":
			if slots.has(_slot):
				selection = slots[_slot].selection
				kit = slots[_slot].kit
				specs = slots[_slot].specs
				_lab_note = "Matchup restored."
			else:
				_lab_note = "This slot is empty."
	draw_choices()


## Simulated duels share nothing, so they run on worker threads.
func _run_batch() -> void:
	if _busy:
		return
	_busy = true
	_results = ""
	draw_choices()
	var count: int = [5, 20, 50][_runs]
	var template = Duel.new()
	apply(template)
	var weapon := kit
	var done := []
	done.resize(count)
	var task := WorkerThreadPool.add_group_task(func(i): done[i] = template.simulate((i + 1) * 553, weapon), count)
	while not WorkerThreadPool.is_group_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_group_task_completion(task)
	var tally := {"You": 0, "Orra": 0, "Unresolved": 0}
	var total := 0
	var lines := []
	for r in done:
		tally[r.result] += 1
		total += r.ticks
		lines.append("Seed %d · %s · %s · %d ticks · Blood remaining %d%% and %d%%" % [r.seed, r.result, r.end, r.ticks, r.blood[0], r.blood[1]])
	_results = "Your wins %d · Orra’s wins %d · Unresolved %d · Mean duration %d ticks\n" % [tally.You, tally.Orra, tally.Unresolved, D.jround(float(total) / count)] + "\n".join(lines)
	_busy = false
	draw_choices()
