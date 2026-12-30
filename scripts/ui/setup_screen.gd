extends VBoxContainer
## The practice sandbox: both fighters side by side, then drills and the
## matchup laboratory. Nothing here touches the career.

const D = preload("res://scripts/data.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const Art = preload("res://scripts/ui/art.gd")
const PixelView = preload("res://scripts/ui/pixel_view.gd")
const Duel = preload("res://scripts/duel.gd")
const DRILLS := [["Stop a rush with a spear", "rush"], ["Get past a spear", "inside"], ["Guided disarm", "disarm"], ["Throw and pin", "throws"],
	["Leg lock", "legs"], ["Armbar", "arms"], ["Bleeding opponent", "blood"], ["Ruined sword hand", "hand"]]

var app
var lab_path := "user://lab.json"
var selection := {"style": "", "weapon": "sabre"}
var specs := [{"body": D.PHYSIQUE.Average.duplicate()}, {"body": D.PHYSIQUE.Average.duplicate()}]
var kit := "hatchet"
var vary := true
var crowd := false

var _can_resume := false
var _open := [false, false]
var _slot := 0
var _runs := 1
var _lab_note := ""
var _results := ""
var _lines := []
var _busy := false


func _init(main) -> void:
	app = main


func open(can_resume: bool) -> void:
	_can_resume = can_resume
	app.set_header("Practice", [["Return to arena", app.show_camp]])
	draw_choices()


func draw_choices() -> void:
	Kit.clear(self)
	var extra := Kit.column(10)
	extra.custom_minimum_size.x = 330
	extra.size_flags_horizontal = SIZE_FILL
	var all := Kit.row([_fighter(0), _fighter(1), extra], 16)
	all.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(all)
	if _can_resume:
		extra.add_child(Kit.button("Resume the fight", app.resume_bout, 15, true))
	extra.add_child(Kit.primary("Fight", _enter))
	extra.add_child(Kit.check("Vary Orra’s opening each fight", vary, func(on): vary = on))
	extra.add_child(Kit.check("Mara joins Orra (original rules)", crowd, func(on): crowd = on))
	extra.add_child(Kit.check("Fight on squares", app.squares_on(), app.set_squares))
	extra.add_child(Kit.label("Drills"))
	extra.add_child(Kit.grid(DRILLS.map(func(x): return Kit.button(x[0], app.start_duel.bind(x[1]), 13)), 2))
	_laboratory(extra)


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

func _fighter(i: int) -> Control:
	var x: Dictionary = specs[i]
	var v := Kit.column(9)
	v.add_child(Kit.row([Kit.text("Orra" if i else "You", 24, Kit.RED if i else Kit.TEAL), Kit.tag(str(x.body[D.WEIGHT]) + " kilograms", 14, Kit.MUTED)]))

	var weapon: String = kit if i else selection.weapon
	var weapons := []
	for w in D.WEAPONS:
		var face := Kit.column(2)
		var icon := PixelView.new(16, 16, func(pen): Art.icon(pen, w), 3)
		icon.size_flags_horizontal = SIZE_SHRINK_CENTER
		face.add_child(icon)
		var label := Kit.text(D.WEAPONS[w][0], 13)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		face.add_child(label)
		var on: bool = w == weapon
		weapons.append(Kit.card(face, func():
			if i:
				kit = w
			else:
				selection.weapon = w
			draw_choices(), Color("193836") if on else Color("22292b"), Color("85ccbb") if on else Color("3c4342"), 6))
	v.add_child(Kit.label("Weapon"))
	v.add_child(Kit.grid(weapons, 3))
	var reach := Kit.text(D.WEAPONS[weapon][1] + " Reach: " + D.RANGES[D.REACH[weapon]].to_lower() + ".", 13, Kit.MUTED)
	reach.custom_minimum_size.y = 38
	v.add_child(reach)

	v.add_child(Kit.label("Skill"))
	var levels := []
	for n in 5:
		levels.append(Kit.button(["None", "Some", "Skilled", "Expert", "Master"][n], func():
			x.level = n
			draw_choices(), 13, n == x.get("level", 2)))
	v.add_child(Kit.grid(levels.map(Kit.plain), 5, 5))
	v.add_child(Kit.label("Body"))
	var presets := []
	for key in D.PHYSIQUE:
		presets.append(Kit.button(key, func():
			x.body = D.PHYSIQUE[key].duplicate()
			draw_choices(), 13, x.body == D.PHYSIQUE[key]))
	presets.append(Kit.button("Random", func():
		var base: Array = D.PHYSIQUE.values().pick_random()
		x.body = range(base.size()).map(func(j): return base[j] + D.jround((randf() - 0.5) * (10 if j < 3 else 20)))
		draw_choices(), 13))
	v.add_child(Kit.grid(presets.map(Kit.plain), presets.size(), 5))
	v.add_child(Kit.grid([_picker(x, "armor", "Armor", D.SUITS), _picker(x, "shield", "Left hand", ["Free", "Round shield"])], 2, 12))
	v.add_child(Kit.fold("Weapon and ratings", _details.bind(i), _open[i], func(on): _open[i] = on))
	var p := Kit.panel(v, Color("191f22"), Color("343b3c"), 14)
	return p


func _details(v: VBoxContainer, i: int) -> void:
	var x: Dictionary = specs[i]
	var weapon: String = kit if i else selection.weapon
	var g = Duel.forge(weapon, x)
	if g != null:
		v.add_child(Kit.text("%s · %d centimeters · %d grams · Swing inertia %d%%" % [D.WEAPONS[weapon][0], g.cm, g.grams, D.jround(g.inertia * 100)], 16, Color("edc17e")))
		v.add_child(Kit.grid([_picker(x, "metal", "Working metal", ["Steel", "Soft iron", "Bronze", "Obsidian", "Bone"]), _picker(x, "length", "Length", ["Standard", "Short", "Long"]),
			_picker(x, "bulk", "Thickness", ["Standard", "Light", "Thick"]), _picker(x, "balance", "Balance", ["Standard", "Toward the hand", "Toward the tip"])], 2, 12))
		v.add_child(Kit.text("More weight toward the tip increases impact and slows recovery. Steel keeps the keenest edge. Length helps at maximum reach.", 13, Kit.MUTED))
	var sliders := []
	for j in D.FIELDS.size():
		var value := Kit.tag(str(x.body[j]), 13, Color("9bdacb"))
		var s := HSlider.new()
		s.min_value = D.FIELD_MIN[j]
		s.max_value = D.FIELD_MAX[j]
		s.value = x.body[j]
		s.scrollable = false
		s.value_changed.connect(func(n):
			x.body[j] = int(n)
			value.text = str(int(n)))
		var cell := Kit.column(0)
		cell.add_child(Kit.row([Kit.text(D.FIELDS[j], 13), value]))
		cell.add_child(s)
		sliders.append(cell)
	v.add_child(Kit.grid(sliders, 2, 12))
	v.add_child(Kit.text("Ratings center on 50. Weight helps with pins and tackles. Grip slows hand fatigue. Endurance reduces fatigue. Coordination improves accuracy. Reflexes shorten preparation.", 13, Kit.MUTED))
	v.add_child(Kit.text("Mail covers the torso and upper arms. Plate also covers thighs and skull. Both add fatigue. A shield guards the upper body at a distance and occupies the left hand.", 13, Kit.MUTED))


func _picker(x: Dictionary, key: String, title: String, values: Array) -> Control:
	var v := Kit.column(3)
	v.add_child(Kit.text(title, 13, Kit.MUTED))
	v.add_child(Kit.options(values, x.get(key, 0), func(j):
		x[key] = j
		draw_choices()))
	return v


# ── Laboratory ──────────────────────────────────────────────────

func _laboratory(v: VBoxContainer) -> void:
	v.add_child(Kit.label("Matchup laboratory"))
	v.add_child(Kit.text("Run this matchup automatically and see who wins.", 13, Kit.MUTED))
	var run := Kit.button("Simulating…" if _busy else "Simulate duels", _run_batch)
	run.disabled = _busy
	v.add_child(Kit.row([Kit.options(["5 duels", "20 duels", "50 duels"], _runs, func(i): _runs = i), run]))
	if _results != "":
		v.add_child(Kit.text(_results, 14, Color("9bdfcd")))
		v.add_child(Kit.button("See every duel", func():
			app.open_modal("Simulated duels", 820).add_child(Kit.text("\n".join(_lines), 14)), 13))
	v.add_child(Kit.text("Saved matchups", 13, Kit.MUTED))
	v.add_child(Kit.options(["First slot", "Second slot", "Third slot"], _slot, func(i): _slot = i))
	v.add_child(Kit.row([Kit.button("Save", _pair.bind("save"), 13), Kit.button("Load", _pair.bind("load"), 13), Kit.button("Swap sides", _pair.bind("swap"), 13)]))
	if _lab_note != "":
		v.add_child(Kit.text(_lab_note, 13, Color("9bdfcd")))


func _pair(action: String) -> void:
	var slots := {}
	if FileAccess.file_exists(lab_path):
		var saved = str_to_var(FileAccess.get_file_as_string(lab_path))
		if saved is Dictionary:
			slots = saved
	match action:
		"swap":
			specs.reverse()
			var weapon: String = kit
			kit = selection.weapon
			selection = {"style": "", "weapon": weapon}
			_lab_note = "Sides exchanged."
		"save":
			slots[_slot] = {"selection": selection, "kit": kit, "specs": specs}
			var file := FileAccess.open(lab_path, FileAccess.WRITE)
			if file:
				file.store_string(var_to_str(slots))
			_lab_note = "Matchup saved." if file else "The save file could not be written."
		"load":
			if slots.has(_slot):
				selection = slots[_slot].selection
				kit = slots[_slot].kit
				specs = slots[_slot].specs
				# Slots saved when there were still classes.
				selection.style = ""
				for x in specs:
					for key in ["style", "past", "study"]:
						x.erase(key)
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
	var template = load("res://scripts/duel.gd").new()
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
	_lines = []
	for r in done:
		tally[r.result] += 1
		total += r.ticks
		var outcome: String = "You won. Orra was " + r.end if r.result == "You" else "Orra won. You were " + r.end if r.result == "Orra" else "Unresolved"
		_lines.append("Seed %d · %s · %d ticks · Blood left: you %d%%, Orra %d%%" % [r.seed, outcome, r.ticks, r.blood[0], r.blood[1]])
	_results = "You won %d, Orra won %d, unresolved %d. Mean duration %d ticks." % [tally.You, tally.Orra, tally.Unresolved, D.jround(float(total) / count)]
	_busy = false
	draw_choices()
