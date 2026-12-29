extends VBoxContainer
## A live bout: the scene, both fighters, the report and the move cards.

const D = preload("res://scripts/data.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const Art = preload("res://scripts/ui/art.gd")
const PixelView = preload("res://scripts/ui/pixel_view.gd")

var app
var g                       ## The Duel being shown.
var _group := ""            ## The open move list. "" shows the suggestions.
var _last := 0              ## First log line of the current report.
var _undo := []
var _details := true
var _scene
var _body := Kit.column(7)
var _actions: VBoxContainer
var _shown := []
var _hint = null


func _init(main) -> void:
	app = main
	g = main.duel
	add_theme_constant_override("separation", 6)
	_scene = PixelView.new(200, 108, func(pen):
		if g.you != null:
			Art.scene(pen, g))
	add_child(_scene)
	add_child(_body)


func begin() -> void:
	_undo.clear()
	_group = ""
	_last = 0
	render()


func leave() -> void:
	if app.bout == null:
		app.show_setup(not g.finished())
	elif not g.finished():
		app.confirm("Withdraw", "Leave this bout? You keep your rank and gear, but earn no silver.", "Leave the ring", app.withdraw)


func _choose(m: Dictionary, aimed := false) -> void:
	if g.finished():
		return
	_undo.append([g.snapshot(), _group, _last])
	_last = g.entries_log.size()
	g.play(m, aimed)
	_tab("")


func _go_back() -> void:
	if _undo.is_empty():
		return
	var s: Array = _undo.pop_back()
	g.restore(s[0])
	_group = s[1]
	_last = s[2]
	render()
	app.scroll_top()


func _tab(group: String) -> void:
	_group = group
	render()
	app.scroll_top()


# ── The page ────────────────────────────────────────────────────

func render() -> void:
	Kit.clear(_body)
	_scene.refresh()
	var ended: bool = g.finished()
	app.set_header_action("Withdraw" if app.bout != null else "New duel", app.bout == null or not ended)
	if g.flank != null:
		_flank_banner()
	var meta: String = (g.you.style + " · " if g.you.style != "" else "") + g.position_text() + (" · Tick " + str(g.t) if g.expert else "")
	if g.floor_items:
		meta += "  /  " + " and ".join(g.floor_items) + " on the floor"
	if g.linked(g.you, g.foe):
		meta += " · Weapons bound for " + D.ticks(g.you.tie.until - g.t) + " · See Gear"
	var back := Kit.small_button("↶ Go back", _go_back)
	back.disabled = _undo.is_empty()
	_body.add_child(Kit.row([Kit.text(meta, 13, Kit.MUTED), back]))
	var cards := Kit.row([_card(g.you), _card(g.foe)])
	for c in cards.get_children():
		c.size_flags_stretch_ratio = 1
	_body.add_child(cards)
	_report()
	if ended:
		_ending()
		return
	_danger()
	_controls()


func _flank_banner() -> void:
	var words: String = "Facing " + g.foe.name + " · " + g.flank.name + " attacks from the side in " + D.ticks(g.flank.next - g.t) + "."
	var v := Kit.column(6)
	var turn = g._find(g.moves(g.you, g.foe), "pivot")
	v.add_child(Kit.text(words + ("" if turn != null else " Turn during recovery when free of holds."), 14, Color("ffc0a2")))
	if turn != null:
		v.add_child(Kit.button("Turn to face " + g.flank.name + " · " + D.ticks(turn.w), _choose.bind(turn)))
	_body.add_child(Kit.banner(v))


func _card(a) -> Control:
	var mine := is_same(a, g.you)
	var v := Kit.column(3)
	var held: Array = a.weap.values().filter(func(w): return w != "")
	v.add_child(Kit.text(a.name + " ›", 17, Kit.TEAL if mine else Kit.RED, Kit.serif_bold))
	v.add_child(Kit.bar(a.fat))
	var n: int = a.wounds.size()
	var line: String = D.cap(" and ".join(held) if held else "unarmed") + " · Fatigue " + str(D.jround(a.fat)) + "% · " \
		+ (str(n) + (" injury" if n == 1 else " injuries") if n else "Unhurt")
	if a.build != null and a.build.get("armor", 0):
		line += " · " + D.SUITS[a.build.armor]
	if g.shielded(a):
		line += " · Shield " + str(a.shield) + "%"
	v.add_child(Kit.text(line, 12))
	var worst := "R arm"
	for p in D.LIMBS:
		if a.load[p] > a.load[worst]:
			worst = p
	if a.load[worst] >= 20:
		v.add_child(Kit.text(D.cap(D.full(worst)) + " fatigue " + str(D.jround(a.load[worst])) + "%", 12, Kit.RED if a.load[worst] >= 65 else Kit.PAPER))
	_blood(v, a)
	return Kit.card(v, _inspect.bind(a), Color("22292b"), Color("3c4342"), 9)


func _blood(v: VBoxContainer, a) -> void:
	var rate: int = g.loss(a)
	if rate == 0 and a.blood >= 100:
		return
	var left: float = g.forecast(a)
	var urgent := rate >= 5 or left <= 100
	var ink := Color("ff9680") if urgent else Color("edb3a6")
	var label := "Blood loss"
	if rate:
		var w = g.worst_wound(a)
		var level := "Severe" if rate >= 9 else "Heavy" if rate >= 5 else "Steady" if rate >= 3 else "Light"
		label = ("Arterial bleeding" if w.arterial else level + (" internal" if w.internal else "") + " bleeding") + " · " + w.site
	v.add_child(Kit.text(label, 12, ink, Kit.sans_bold))
	v.add_child(Kit.bar(a.blood, Color("ff6956") if urgent else Color("cf4941"), Color("432328"), 5))
	v.add_child(Kit.text("Blood " + str(snappedf(a.blood, 0.1)) + "%" + (" · −" + str(rate) + "% per 100 ticks" if rate else "")
		+ "\nFatigue cost ×%.2f" % g.blood_cost(a), 12, ink))
	if left > 0 and left != INF and g.out(a) == "":
		v.add_child(Kit.text("Blackout in about " + D.ticks(left), 12, ink, Kit.sans_bold))


func _line(e: Dictionary) -> RichTextLabel:
	return Kit.rich(Kit.paint(e.move, Kit.TEAL if e.name == "You" else Kit.RED) + " " + e.text.strip_edges(), 16, Kit.serif)


func _effect(words: String) -> void:
	_body.add_child(Kit.text(words, 13, Color("eac785")))


func _report() -> void:
	if g.t:
		var recent: Array = g.entries_log.slice(_last)
		for e in recent:
			_body.add_child(_line(e))
		for a in [g.you, g.foe]:
			var grabbed := recent.any(func(e): return e.name == a.name and e.text.contains("close enough to bite"))
			var words: String = g.condition(a, grabbed)
			if words != "":
				_effect(words)
		return
	var who: String = g.foe.name
	var words := ""
	match g.mode:
		"blood":
			_body.add_child(_line(g.entries_log[0]))
			_effect(who + " still has her hatchet. Watch her blood loss while you fight.")
			return
		"hand":
			_body.add_child(_line(g.entries_log[0]))
			_effect("Your elbow still works. Strike now or pick up the sabre with your left hand under Gear.")
			return
		"rush": words = "Your spear is level. " + who + " has a dagger. Thrust now, or hold the point and let her come to you."
		"inside": words = "Your dagger is well short of " + who + ". Knock her spear aside before you rush."
		"legs": words = "Catch " + who + "’s right leg and take her down. Follow the gold moves for a kneebar, or choose an ankle lock under Grapple."
		"arms": words = "You are on top. Follow the gold moves to trap " + who + "’s right arm, then use an armbar. Watch the elbow injury and her grip."
		"throws": words = "You hold " + who + "’s right arm. Follow the gold moves to pull her off balance, throw her and pin her."
		_:
			var weapon: String = g.foe.weap["R arm"]
			words = "You wear teal. " + (who + " draws a " + weapon if weapon != "" else who + " is unarmed") + ". " \
				+ ("Follow the gold moves to disarm her." if g.mode == "disarm" else D.STYLES[g.you.style].detail)
	_body.add_child(Kit.text(words, 16, Kit.PAPER, Kit.serif))


func _danger() -> void:
	var m = g.foe.act
	var who: String = g.foe.name
	var words := ""
	if m == null:
		words = who + " needs " + D.ticks(g.foe.next - g.t) + " to recover."
	elif not g.expert:
		words = who + " shifts her weight, preparing to act."
	elif m.k == "plant":
		words = (who + "’s spear is knocked aside. " if g.foe.wide > g.t else who + " is bracing her spear. " if m.ready > g.t else who + " has her spear braced. ") \
			+ D.ticks(m.at - g.t) + " until contact or release."
	else:
		words = who + " is about to [b]" + m.verb + "[/b]. You have " + D.ticks(m.at - g.t) + "."
	_body.add_child(Kit.banner(Kit.rich(words, 14, null, Color("a5edda") if m == null else Color("ffc0a2")), m == null))


func _ending() -> void:
	var lost: String = g.out(g.you)
	var cause: String = ("You are " + lost if lost != "" else g.foe.name + " is " + g.out(g.foe)) + ". "
	if app.bout != null:
		_body.add_child(Kit.heading("Defeat" if lost != "" else "Arena champion" if app.career.data.wins == 7 else "Victory"))
		_body.add_child(Kit.text(cause + ("You keep your rank and earn an appearance fee." if lost != "" else "The purse is yours."), 16))
		_body.add_child(Kit.button("Review fight", _logbook))
		_body.add_child(Kit.primary("Collect " + str(6 if lost != "" else app.bout.enemy.prize) + " silver", app.collect_purse))
		return
	_body.add_child(Kit.heading("Defeat" if lost != "" else "Victory"))
	_body.add_child(Kit.text(cause, 16))
	_body.add_child(Kit.button("Review fight", _logbook))
	_body.add_child(Kit.primary("Rematch", app.start_duel.bind(g.mode)))
	_body.add_child(Kit.button("Change build", app.show_setup.bind(false)))


# ── Moves ───────────────────────────────────────────────────────

func _controls() -> void:
	var all: Array = g.moves(g.you, g.foe)
	var groups := ["Strike", "Grapple", "Footwork", "Gear", "Tavern"].filter(func(x): return all.any(func(m): return m.group == x))
	if _group != "" and _group != "Grapple" and _group not in groups:
		_group = groups[0]
	_hint = g.hint() if _group == "" else null
	if _group == "":
		_shown = g.picks(g.you, g.foe).slice(0, 5)
		if _hint != null:
			_shown = ([_hint] + _shown.filter(func(m): return m.k != _hint.k)).slice(0, 6)
	else:
		_shown = all.filter(func(m): return m.group == _group or (_group == "Grapple" and m.k == "close"))
		_shown = D.sorted_by(_shown, func(m): return int(m.k in D.LOCKS), true)

	var nav := [Kit.button("Openings", _tab.bind(""), 13, _group == ""),
		Kit.button("All moves", _tab.bind("Strike" if "Strike" in groups else "Footwork"), 13, _group not in ["", "Grapple"]),
		Kit.button("Grapple", _tab.bind("Grapple"), 13, _group == "Grapple"),
		Kit.button("Aim", _aim, 13), Kit.button("Log", _logbook, 13)]
	nav[3].size_flags_stretch_ratio = 0.6
	nav[4].size_flags_stretch_ratio = 0.6
	_body.add_child(Kit.row(nav, 4))
	if _group == "Grapple":
		_body.add_child(Kit.text(g.grip_tip(), 13, Color("e7c992")))
	_fatigue_prompt(all)
	if _group != "":
		_body.add_child(Kit.row(groups.map(func(x): return Kit.button("Arena" if x == "Tavern" and g.arena else x, _tab.bind(x), 12, x == _group)), 5))
	var spring := Control.new()
	spring.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_child(Kit.row([Kit.check("Move details", _details, func(on):
		_details = on
		_draw_actions()), spring, Kit.small_button("Hide odds" if g.expert else "Show odds", func():
			g.expert = not g.expert
			render())]))
	_actions = Kit.column(6)
	_body.add_child(_actions)
	_draw_actions()
	var foot := Kit.text("Tap a fighter’s name to inspect wounds, blood loss and fatigue.", 12, Color("afa998"))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(foot)


func _fatigue_prompt(all: Array) -> void:
	var worn := ""
	for p in D.LIMBS:
		if g.you.load[p] >= 50 and (worn == "" or g.you.load[p] > g.you.load[worn]):
			worn = p
	if worn == "" and g.you.fat < 35:
		return
	var rest = g._find(all, "rest")
	_body.add_child(Kit.row([Kit.text("Your " + D.full(worn) + " is tired. Use another limb or rest." if worn != "" else "You are winded. Rest to recover force and accuracy.", 13, Color("edc789")),
		Kit.small_button("Catch breath" + (" · " + D.ticks(rest.w + rest.r) if g.expert else ""), _choose.bind(rest), 13)]))


func _odds(m: Dictionary) -> String:
	if not g.expert:
		return "Certain" if m.chance == 100 else "Likely" if m.chance >= 70 else "Risky"
	return str(m.chance) + ("% on contact" if m.k == "plant" else "% if uninterrupted" if m.k in ["rush", "careful", "back", "close"] else "% chance")


func _draw_actions() -> void:
	Kit.clear(_actions)
	for m in _shown:
		var first: bool = _hint != null and m.id == _hint.id
		var v := Kit.column(5)
		v.add_child(Kit.text(D.cap(g.phrase(g.you, m)) + ".", 17, Color("ffda98") if first else Kit.PAPER, Kit.serif))
		var timing: String = D.ticks(m.w) + (" to set" if m.k == "plant" else " to act")
		if _details:
			timing += (" · Hold up to 42 ticks" if m.k == "plant" else "") + " · " + D.ticks(m.r) + " to recover"
		var odds := Kit.tag(_odds(m), 14, Kit.MINT, Kit.sans_bold)
		odds.size_flags_horizontal = SIZE_FILL
		odds.size_flags_vertical = SIZE_SHRINK_BEGIN
		var time_label := Kit.text(timing, 14, Kit.MUTED)
		time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.add_child(Kit.row([odds, time_label]))
		var cost: String = g.effort_text(m) if _details else ""
		if cost != "":
			v.add_child(Kit.text(cost, 12, Color("ffb185") if m.power <= 70 else Color("c4cecb")))
		_actions.add_child(Kit.card(v, _choose.bind(m), Color("332c22") if first else Color("22292b"), Color("d6aa62") if first else Color("3c4342")))


# ── Aim, log and inspection ─────────────────────────────────────

func _targets() -> Array:
	return g.moves(g.you, g.foe).filter(func(m): return m.k in D.AIMABLE)


func _target_card(title: String, note: String, action: Callable) -> Control:
	var v := Kit.column(1)
	v.add_child(Kit.text(title, 14))
	if note != "":
		v.add_child(Kit.text(note, 12, Color("efc07b")))
	return Kit.card(v, action)


func _aim() -> void:
	var choices := _targets()
	var body: VBoxContainer = app.open_modal("Aim a strike")
	if choices.is_empty():
		body.add_child(Kit.text("No aimed strike is possible from here. Move into reach or free a limb.", 15))
		return
	body.add_child(Kit.text("Choose a region. You can look through the options without spending time.", 15))
	var list := []
	for q in D.PARTS:
		if choices.any(func(m): return m.q == q):
			var hurt: bool = D.ZONES[q].any(func(x): return g.foe.tissue[x].shock > 0)
			list.append(_target_card(D.cap(D.region_name(q)), "Wounded" if hurt else "Unhurt", _aim_region.bind(q)))
	body.add_child(Kit.grid(list, 2))


func _aim_region(q: String) -> void:
	var choices := _targets().filter(func(m): return m.q == q)
	var body: VBoxContainer = app.open_modal(D.cap(D.region_name(q)))
	body.add_child(Kit.button("All regions", _aim))
	body.add_child(Kit.text("Choose an exact target.", 15))
	var list := []
	for x in D.ZONES[q]:
		if choices.any(func(m): return g.available(g.foe, m, x)):
			list.append(_target_card(D.cap(x), "Wounded" if g.foe.tissue[x].shock > 0 else "", _aim_site.bind(q, x)))
	body.add_child(Kit.grid(list, 2))


func _aim_site(q: String, site: String) -> void:
	var body: VBoxContainer = app.open_modal(D.cap(site))
	body.add_child(Kit.button("Change target", _aim_region.bind(q)))
	body.add_child(Kit.text("Tap a move to commit.", 15))
	for x in _targets():
		if x.q != q or not g.available(g.foe, x, site):
			continue
		var m: Dictionary = g.targeted(x, site)
		var v := Kit.column(3)
		v.add_child(Kit.text(D.cap(g.phrase(g.you, m)) + ".", 16, Kit.PAPER, Kit.serif))
		v.add_child(Kit.text(_odds(m) + " · " + D.ticks(m.w) + " to act · " + D.ticks(m.r) + " to recover", 13, Kit.MINT))
		v.add_child(Kit.text(g.effort_text(m), 12, Color("c4cecb")))
		body.add_child(Kit.card(v, func():
			app.close_modal()
			_choose(m, true)))


func _logbook() -> void:
	var body: VBoxContainer = app.open_modal("Fight log")
	if g.entries_log.is_empty():
		body.add_child(Kit.text("No blows exchanged yet.", 15))
	for e in g.entries_log:
		body.add_child(Kit.text("Tick " + str(e.t), 11, Kit.MUTED))
		body.add_child(_line(e))


func _facts(body: VBoxContainer, rows: Array) -> void:
	for r in rows:
		body.add_child(Kit.row([Kit.text(r[0]), Kit.tag(r[1], 14, Kit.PAPER, Kit.sans_bold)]))


func _inspect(a) -> void:
	var body: VBoxContainer = app.open_modal("Your condition" if is_same(a, g.you) else g.foe.name + "’s condition")
	for p in D.ARMS:
		body.add_child(Kit.text(D.cap(D.full(D.hand(p))) + " · " + (D.cap(a.weap[p] if a.weap[p] != "" else "empty") if g.ok(a, p) else "Unable to grip")))
	if g.condition(a) != "":
		body.add_child(Kit.text(g.condition(a), 14, Color("eac785")))
	_facts(body, [["Blood remaining", str(int(ceil(a.blood))) + "%"], ["Blood loss per 100 ticks", str(g.loss(a)) + "%"],
		["Fatigue cost from blood loss", "×%.2f" % g.blood_cost(a)], ["Pain", str(mini(100, a.pain)) + " of 100"]])
	body.add_child(Kit.heading("Wounds", 19))
	if a.wounds.is_empty():
		body.add_child(Kit.text("No injuries yet."))
	for i in range(a.wounds.size() - 1, -1, -1):
		var w: Dictionary = a.wounds[i]
		var words: String = Kit.paint("[b]" + D.cap(w.site) + "[/b]", Kit.RED) + " · Tick " + str(w.t) + "\n" + D.cap(", ".join(w.changes)) + ". " + w.effect
		if w.bleed:
			words += " " + ("Arterial bleeding" if w.arterial else "Internal bleeding" if w.internal else "Blood loss") + " · " + str(w.bleed) + "% per 100 ticks."
		body.add_child(Kit.banner(Kit.rich(words)))
	body.add_child(Kit.heading("What still works", 19))
	for p in D.ARMS + D.LEGS:
		var f: Dictionary = g.ability(a, p)
		body.add_child(Kit.rich("[b]" + D.cap(D.full(p)) + "[/b]\n" + ("Grip %d%% · Push %d%%" % [f.grip, f.drive] if p in D.ARMS else "Support %d%%" % f.drive) + " · Feeling %d%%" % f.feel))
	body.add_child(Kit.text("Coat padding left · " + str(D.jround(a.coat * 100)) + "%"))
	body.add_child(Kit.heading("Anatomy", 19))
	for q in D.PARTS:
		var n: int = D.ZONES[q].filter(func(x): return a.tissue[x].shock > 0).size()
		var state := "Disabled" if g.broken(a, q) else str(n) + " wounded" if n else "Unhurt"
		body.add_child(Kit.fold(D.cap(D.region_name(q)) + " · " + state, func(v):
			for x in D.ZONES[q]:
				var r: Dictionary = a.tissue[x]
				var layers: Array = r.layers.keys().map(func(k): return k + " " + r.layers[k])
				var words: String = "Severed" if r.lost else ", ".join(layers) if layers else "Unhurt"
				v.add_child(Kit.rich(Kit.paint(D.cap(x), Kit.RED if r.shock > 0 else Kit.PAPER) + " · " + words))))
	body.add_child(Kit.heading("Fatigue", 19))
	_facts(body, [["Overall", str(D.jround(a.fat)) + "%"]] + D.LIMBS.map(func(p): return [D.cap(D.full(p)), str(D.jround(a.load[p])) + "%"]))
