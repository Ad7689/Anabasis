extends VBoxContainer
## The career between bouts: fighter choice, next opponent, shop, training and record.

const D = preload("res://scripts/data.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const Art = preload("res://scripts/ui/art.gd")
const PixelView = preload("res://scripts/ui/pixel_view.gd")
const Career = preload("res://scripts/career.gd")
const Arms = preload("res://scripts/arms.gd")
const Fencing = preload("res://scripts/fencing.gd")
const Scars = preload("res://scripts/scars.gd")
const Journey = preload("res://scripts/journey.gd")

var app
var _body := Kit.column(14)
var _page: VBoxContainer
var _seen = null             ## The skill being read. null means the weapon in hand.
var _draft := {}            ## The fighter being made.


func _init(main) -> void:
	app = main
	add_theme_constant_override("separation", 14)
	var banner: Control = PixelView.new(240, 52, Art.vista, 1).as_banner(210)
	add_child(banner)
	var top := Kit.row([Kit.tag("RAFTERS", 32, Kit.GOLD), Kit.spacer(), Kit.small_button("Title", _to_title), Kit.small_button("Practice", app.show_setup), Kit.small_button("Rules", app.show_rules)], 8)
	top.set_anchors_and_offsets_preset(PRESET_TOP_WIDE, PRESET_MODE_MINSIZE, 10)
	banner.add_child(top)
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(_body)


## A life on the road ends at the title, so that asks first.
func _to_title() -> void:
	if app.in_town():
		app.confirm("Leave", "Abandon this life and go back to the title?", "Leave", app.show_title)
	else:
		app.show_title()


func open(page := 0, note := "") -> void:
	Kit.clear(_body)
	var c = app.career.data
	if c == null:
		_roster()
		return
	_page = Kit.column(10)
	var side := _summary(c)
	side.custom_minimum_size.x = 300
	side.size_flags_horizontal = SIZE_FILL
	_body.add_child(_tall(Kit.row([side, _page], 20)))
	var tabs := []
	for i in ([5, 2, 6, 1, 4] if app.in_town() else [0, 5, 2, 1, 4, 3]):
		var tab := Kit.button(["Arena", "Shop", "Body", "Record", "Smith", "Skills", "Recover"][i], func(): open(i), 16, i == page)
		if (i == 5 and c.days > 0 and page not in [2, 5, 6]) or (i == 6 and page != 6 and c.days > 0 and Journey.bad(app.run)):
			Kit.mark(tab, Color("3b3024"), Color("f1b965"), Color("ffcc7f"))
		tabs.append(tab)
	_page.add_child(Kit.grid(tabs, tabs.size()))
	if note != "":
		_page.add_child(Kit.text(note, 15, Color("9bdfcd")))
	[_arena, _shop, _school, _record, _smith, _skills, _recover][page].call(c)


static func _count(n: int, word: String) -> String:
	return str(n) + " " + word + ("" if n == 1 else "es" if word == "loss" else "s")


static func _kit_line(weapon: String, armor: int, shield: int, make := {}) -> String:
	return (Arms.title(weapon, make) if make else D.WEAPONS[weapon][0]) + " · " + D.SUITS[armor] + (" · Shield" if shield else "")


static func _picture(weapon: String, size: float) -> Control:
	return PixelView.new(16, 16, func(pen): Art.icon(pen, weapon), roundf(size * 1.6))


## Lets a control take up the height that is left.
static func _tall(c: Control) -> Control:
	c.size_flags_vertical = SIZE_EXPAND_FILL
	for x in c.get_children():
		if c is GridContainer:
			x.size_flags_vertical = SIZE_EXPAND_FILL
	return c


## Everything a new fighter is made of, on one page.
func _roster(change := {}) -> void:
	if _draft.is_empty():
		_draft = {"frame": "Average", "weapon": "sabre", "hand": 0, "spent": [0, 0, 0, 0, 0, 0, 0, 0], "skill": {"sabre": 3, "grapple": 1}}
	if change.has("weapon") and change.weapon != _draft.weapon:
		# Practice goes along with the weapon.
		var moved: Dictionary = _draft.skill.duplicate()
		var other: int = moved.get(change.weapon, 0)
		moved[change.weapon] = moved.get(_draft.weapon, 0)
		moved[_draft.weapon] = other
		_draft.skill = moved
	_draft.merge(change, true)
	Kit.clear(_body)
	var d := _draft
	var sum := func(list): return list.reduce(func(n, x): return n + x, 0)
	var left: int = Career.POINTS - sum.call(d.spent)
	var lots: int = Career.PRACTICE - sum.call(d.skill.values())
	var levels := {}
	for id in d.skill:
		levels[id] = d.skill[id] * Career.LOT
	var made := Career.create(d.frame, d.weapon, d.spent, levels, d.hand)
	var begin := Kit.primary("Enter the arena", func():
		app.career.data = made
		app.career.save()
		_draft = {}
		_seen = null
		open())
	begin.size_flags_horizontal = SIZE_FILL
	begin.custom_minimum_size.x = 240
	_body.add_child(Kit.row([Kit.heading("Make your fighter", 28), begin], 12))

	var first := Kit.column(8)
	first.add_child(Kit.label("Weapon"))
	var weapons := []
	for w in D.WEAPONS:
		var face := Kit.column(4)
		var icon := PixelView.new(16, 16, func(pen): Art.icon(pen, w), 4)
		icon.size_flags_horizontal = SIZE_SHRINK_CENTER
		face.add_child(icon)
		var name_ := Kit.text(D.WEAPONS[w][0], 14)
		name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		face.add_child(name_)
		weapons.append(_choice(face, {"weapon": w}, w == d.weapon, 6))
	first.add_child(Kit.grid(weapons, 3, 6))
	first.add_child(Kit.text(D.WEAPONS[d.weapon][1] + " Leaves " + str(made.coins) + " silver.", 14, Kit.MUTED))
	first.add_child(Kit.label("Stronger hand"))
	first.add_child(Kit.grid(["Right", "Left"].map(func(x): return Kit.plain(Kit.button(x, _roster.bind({"hand": int(x == "Left")}), 13, int(x == "Left") == d.hand))), 2, 5))
	first.add_child(Kit.text("The other hand is slower, weaker and less accurate, and knows half as much.", 14, Kit.MUTED))

	var second := Kit.column(5)
	second.add_child(Kit.label("Body"))
	second.add_child(Kit.grid(D.PHYSIQUE.keys().map(func(x): return Kit.plain(Kit.button(x, _roster.bind({"frame": x}), 13, x == d.frame))), 4, 5))
	second.add_child(Kit.text("%d centimeters, %d kilograms. %s to spend, worth %d each." % [made.body[D.HEIGHT], made.body[D.WEIGHT], _count(left, "point"), Career.POINT], 14, Kit.MINT if left else Kit.MUTED))
	for lesson in D.LESSONS:
		var j: int = lesson[1]
		var spent: int = d.spent[j - 3]
		var add := func(n: int):
			var next: Array = d.spent.duplicate()
			next[j - 3] += n
			_roster({"spent": next})
		second.add_child(_stepper(D.FIELDS[j], made.body[j], lesson[2], spent > 0, left > 0 and made.body[j] < 95, add))

	var third := Kit.column(5)
	third.add_child(Kit.label("Skills"))
	third.add_child(Kit.text("Skill makes you more accurate, faster and stronger with a weapon, and opens new attacks.", 14, Kit.MUTED))
	third.add_child(Kit.text("%s to spend, worth %d each." % [_count(lots, "point"), Career.LOT], 14, Kit.MINT if lots else Kit.MUTED))
	for id in Fencing.SKILLS:
		var now: int = d.skill.get(id, 0)
		var add := func(n: int):
			var next: Dictionary = d.skill.duplicate()
			next[id] = now + n
			_roster({"skill": next})
		var tip := ""
		for x in Fencing.ladder(id):
			tip += ("\n" if tip else "") + str(x[0]) + ": " + x[1]
		third.add_child(_stepper(Fencing.title(id), now * Career.LOT, tip, now > 0, lots > 0 and now * Career.LOT < Career.MOST, add))
	_body.add_child(_tall(Kit.row([Kit.panel(first), Kit.panel(second), Kit.panel(third)], 14)))


## A bar with a button to lower it and one to raise it.
func _stepper(title: String, value: int, tip: String, can_lower: bool, can_raise: bool, add: Callable) -> Control:
	var less := Kit.small_button("-", add.bind(-1))
	less.disabled = not can_lower
	var more := Kit.small_button("+", add.bind(1))
	more.disabled = not can_raise
	for b in [less, more]:
		b.custom_minimum_size = Vector2(26, 26)
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var face: StyleBox = b.get_theme_stylebox(state).duplicate()
			face.set_content_margin_all(2)
			b.add_theme_stylebox_override(state, face)
	var bar: Control = Kit.meter(title, str(value), value, Color("ffcc7f") if can_lower else Color("6fb3a4"))
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.tooltip_text = tip
	return Kit.row([bar, less, more], 5)


func _choice(content: Control, change: Dictionary, on: bool, pad := 8) -> Control:
	return Kit.card(content, _roster.bind(change), Color("193836") if on else Color("22292b"), Color("85ccbb") if on else Color("3c4342"), pad)


func _days(c: Dictionary, words: String) -> void:
	_page.add_child(Kit.row([Kit.text(words, 14, Kit.MUTED), Kit.tag(_count(c.days, "day") + " left", 20, Color("ffd288") if c.days else Kit.MUTED)]))


## Every skill, what the chosen one has opened so far, and what comes next.
func _skills(c: Dictionary) -> void:
	_days(c, ("A town gives %d days and a won fight one." % Journey.TOWN_DAYS if app.in_town() else "A win gives three training days and a loss one.") + " Skills also grow from what you do in a fight.")
	var id: String = c.weapon if _seen == null else _seen
	var cells := []
	for x in Fencing.SKILLS:
		var v := Kit.column(4)
		v.add_child(Kit.tag("Fists" if x == "" else Fencing.title(x), 16, Color("f5e3c5")))
		var gauge: Control = Kit.bar(c.skill[x], Color("d6aa62"), Color("33393b"))
		gauge.size_flags_horizontal = SIZE_EXPAND_FILL
		gauge.size_flags_vertical = SIZE_SHRINK_CENTER
		v.add_child(Kit.row([gauge, Kit.tag(str(c.skill[x]), 16, Color("ffda98") if c.skill[x] else Kit.MUTED)], 6))
		cells.append(Kit.card(v, func():
			_seen = x
			open(5), Color("3b3024") if x == id else Color("22292b"), Color("f1b965") if x == id else Color("3c4342"), 9))
	_page.add_child(Kit.grid(cells, 7, 6))
	var now: int = c.skill[id]
	var body := Kit.column(8)
	var words := Kit.column(4)
	words.add_child(Kit.text(Fencing.title(id) + " " + str(now), 22, Color("f5e3c5")))
	words.add_child(Kit.text(Fencing.gain(now), 15, Kit.MINT))
	var b := Kit.primary("Train a day, +" + str(Career.day_adds(now)) if now < 100 else "Mastered", func():
		if Career.drill(c, id):
			app.career.save()
			open(5))
	b.disabled = c.days < 1 or now >= 100
	b.size_flags_horizontal = SIZE_FILL
	b.custom_minimum_size.x = 210
	body.add_child(Kit.row([words, b], 14))
	var steps := []
	var all: Array = Fencing.ladder(id)
	# A long list keeps to names, and says what the next ones are.
	var long := all.size() > 11
	var soon: int = Fencing.next(id, now)
	for x in all:
		var open_ := Fencing.open(c.skill, id, x)
		var line := Kit.column(1)
		line.add_child(Kit.text(x[1], 16, Color("ffda98") if open_ else Color("8f918b")))
		if not long or x[0] == soon:
			line.add_child(Kit.text(x[2], 13, Kit.PAPER if open_ else Color("77756f")))
		var at := Kit.tag(str(x[0]), 18, Kit.MINT if open_ else Color("77756f"))
		at.custom_minimum_size.x = 34
		at.size_flags_horizontal = SIZE_FILL
		at.size_flags_vertical = SIZE_SHRINK_BEGIN
		var step := Kit.row([at, line], 8)
		if long:
			step.tooltip_text = x[1] + ". " + x[2]
			step.mouse_filter = MOUSE_FILTER_PASS
		steps.append(step)
	body.add_child(Kit.grid(steps, 3 if long else 2, 9))
	if long:
		body.add_child(Kit.text("Point at an attack to see what it does.", 13, Kit.MUTED))
	_page.add_child(_tall(Kit.panel(body)))


## Wounds to mend and nerve to settle, in a town on the road.
func _recover(c: Dictionary) -> void:
	var run: Dictionary = app.run
	_days(c, "Days spent here are not spent training.")
	var calm := Kit.column(6)
	calm.add_child(Kit.text("Nerve " + str(run.nerve), 22, Color("f5e3c5")))
	calm.add_child(Kit.bar(run.nerve, Kit.RED if run.nerve < 30 else Color("f0c57d") if run.nerve < 60 else Kit.MINT))
	calm.add_child(Kit.text("You start the next fight with this much. Under 60 your heart races and your grip weakens. At 0 it breaks.", 13, Kit.MUTED))
	var b := Kit.primary("Settle a day, +%d" % mini(Journey.sway(run, Journey.CALM), 100 - run.nerve) if run.nerve < 100 else "Steady", func():
		if Journey.calm(run):
			open(6))
	b.disabled = c.days < 1 or run.nerve >= 100
	b.size_flags_horizontal = SIZE_FILL
	b.custom_minimum_size.x = 210
	_page.add_child(Kit.panel(Kit.row([calm, b], 14)))
	_page.add_child(Kit.label("Wounds"))
	if run.wounds.is_empty():
		_page.add_child(Kit.text("Nothing that will not be gone by morning.", 16, Kit.MUTED))
		return
	var cards := []
	var order := ["bad", "flesh", "set", "lost"]
	for w in D.sorted_by(run.wounds, func(x): return order.find(x.kind) * 10 - x.days):
		var bad: bool = w.kind == "bad"
		cards.append(_sale(D.cap(w.site), Scars.fate(w), D.cap(Scars.text(w)) + ".", "Mend, %s" % _count(w.cost, "day") if bad else "Cannot be mended" if w.kind in ["set", "lost"] else "Healing", bad and c.days >= w.cost, func():
			if Journey.mend(run, w):
				open(6, D.cap(w.site) + " mended.")))
	var shelf := ScrollContainer.new()
	shelf.size_flags_vertical = SIZE_EXPAND_FILL
	shelf.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid := Kit.grid(cards, 2, 8)
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	shelf.add_child(grid)
	_page.add_child(shelf)


## The panel that stays beside every page.
func _summary(c: Dictionary) -> Control:
	var v := Kit.column(8)
	var icon := _picture(c.weapon, 2)
	var words := Kit.column(6)
	words.add_child(Kit.text(app.run.cast.you.name if app.in_town() else "Champion" if c.wins >= 8 else "Your fighter", 22, Color("f5e3c5")))
	words.add_child(Kit.text(c.frame + " build", 14, Kit.MUTED))
	v.add_child(Kit.row([icon, words], 12))
	v.add_child(Kit.row([Kit.text(_count(c.wins, "win") + " · " + _count(c.losses, "loss"), 15), Kit.tag(str(c.coins) + " silver", 16, Color("ffd288"))]))
	v.add_child(Kit.text(_kit_line(c.weapon, c.armor, c.shield, c.make), 14, Color("90d6c6")))
	var best: Array = Fencing.SKILLS.filter(func(x): return c.skill[x] > 0)
	v.add_child(Kit.text(" · ".join(D.sorted_by(best, func(x): return c.skill[x], true).slice(0, 4).map(func(x): return Fencing.title(x) + " " + str(c.skill[x]))), 14, Color("ffda98")))
	for lesson in D.LESSONS:
		var j: int = lesson[1]
		v.add_child(Kit.meter(D.FIELDS[j], str(c.body[j]), c.body[j], Color("6fb3a4")))
	v.add_child(Kit.text("Closing the game ends this run.", 12, Color("8f918b")))
	v.add_child(_tall(Control.new()))
	if app.in_town():
		v.add_child(Kit.primary("Back to the road", app.leave_town))
		return Kit.panel(v)
	var again := (Kit.small_button("Start over", func():
		app.confirm("Start over", "Choose a new fighter and begin again at bout 1? This erases your " + _count(c.wins, "win") + ", silver, training and gear.", "Start over", func():
			app.career.data = null
			_seen = null
			app.career.save()
			open())))
	v.add_child(Kit.row([Kit.spacer(), again], 6))
	return Kit.panel(v)


func _arena(c: Dictionary) -> void:
	var e := Career.rival(c)
	var steps := []
	for i in 8:
		var mark := ColorRect.new()
		mark.color = Color("81cab7") if i < c.wins else Color("eeb35f") if i == c.wins else Color("3d4243")
		mark.custom_minimum_size.y = 6
		mark.size_flags_horizontal = SIZE_EXPAND_FILL
		steps.append(mark)
	_page.add_child(Kit.row(steps, 5))
	var v := Kit.column(12)
	v.add_child(Kit.row([Kit.text("Title defense " + str(c.wins - 7) if c.wins >= 8 else "Bout " + str(c.wins + 1) + " of 8", 15, Color("90d6c6")),
		Kit.tag("Purse " + str(e.prize) + " silver", 16, Color("ffd288"))]))
	var words := Kit.column(12)
	words.add_child(Kit.heading(e.name + ", " + e.title, 32))
	words.add_child(Kit.text(e.frame + " · " + str(e.build.body[D.WEIGHT]) + " kilograms · " + _kit_line(e.weapon, e.build.armor, e.build.shield, e.build.make), 16, Kit.MUTED))
	words.add_child(Kit.text(e.known[0] + (" Left-handed." if e.build.hand else ""), 17))
	words.add_child(Kit.text(e.known[1] + " " + e.known[2], 17, Kit.MINT))
	for id in [e.weapon, "grapple"]:
		var now: int = e.build.skill[id]
		var known: Array = Fencing.ladder(id).filter(func(x): return Fencing.open(e.build.skill, id, x) and x[0] > 0).map(func(x): return x[1])
		words.add_child(Kit.text(Fencing.title(id) + " " + str(now) + (": " + ", ".join(known) if known else ""), 15, Color("ffda98")))
	v.add_child(Kit.row([_picture(e.weapon, 5), words], 18))
	v.add_child(_tall(Control.new()))
	v.add_child(Kit.primary("Fight " + e.name, app.start_career_bout))
	_page.add_child(_tall(Kit.panel(v, Color("222225"), Color("494341"), 20)))
	_page.add_child(Kit.text("Defeat pays 6 silver. You keep your gear and retry the same opponent. Health and equipment recover between bouts.", 14, Kit.MUTED))


func _sale(title: String, detail: String, desc: String, action: String, enabled: bool, buy: Callable, active := false) -> Control:
	var words := Kit.column(6)
	words.add_child(Kit.text(title, 16, Color("f5e3c5")))
	if detail != "":
		words.add_child(Kit.text(detail, 14, Color("90d6c6")))
	words.add_child(Kit.text(desc, 13, Kit.MUTED))
	var b := Kit.small_button(action, buy)
	b.custom_minimum_size.x = 86
	b.disabled = not enabled
	if enabled:
		b.add_theme_color_override("font_color", Color("f2c177"))
	return Kit.panel(Kit.row([words, b]), Color("193836") if active else Color("1b2124"), Color("85ccbb") if active else Color("343b3c"), 11)


func _shop(c: Dictionary) -> void:
	_page.add_child(Kit.text("Buying an item equips it. Switch owned gear for free.", 14, Kit.MUTED))
	for kind in [["weapon", "Weapon"], ["armor", "Armor"], ["shield", "Weaker hand"]]:
		_page.add_child(Kit.label(kind[1]))
		var cards := []
		for j in D.STOCK.size():
			var item: Array = D.STOCK[j]
			if item[0] != kind[0]:
				continue
			var active: bool = c[item[0]] == item[1] and (item[0] != "weapon" or c.make.is_empty())
			var about: String = item[4]
			if item[0] == "armor" and item[1] > 0:
				about = ["Guards torso and upper arms. 9 kilograms.", "Adds head, neck, forearms and legs. 22 kilograms."][item[1] - 1]
			cards.append(_sale(item[3], "", about, "Equipped" if active else "Equip" if c.owned[j] else str(item[2]) + " silver",
				not active and (c.owned[j] or item[2] <= c.coins), func():
					if Career.purchase(c, j):
						app.career.save()
						open(1, item[3] + " equipped."), active))
		_page.add_child(_tall(Kit.grid(cards, 3, 8)))


func _smith(c: Dictionary) -> void:
	_page.add_child(Kit.text("New pieces after every bout. Compared with plain steel. Repairs are free.", 14, Kit.MUTED))
	var sell := func(piece: Dictionary) -> Control:
		var g = Arms.make(piece.w, piece.make)
		var mine := Career.owns(c, piece)
		var active: bool = c.weapon == piece.w and c.make == piece.make
		var cost := Arms.price(piece.w, piece.make)
		return _sale(Arms.title(piece.w, piece.make), Arms.compare(piece.w, piece.make), "%d cm, %d grams. %s" % [g.cm, g.grams, Arms.material(g).text],
			"Equipped" if active else "Equip" if mine else str(cost) + " silver", not active and (mine or cost <= c.coins), func():
				if Career.forge(c, piece):
					app.career.save()
					open(4, Arms.title(piece.w, piece.make) + " equipped."), active)
	_page.add_child(Kit.label("On the rack"))
	_page.add_child(Kit.grid(Career.rack(c).filter(func(p): return not Career.owns(c, p)).map(sell), 2, 8))
	if c.pieces:
		_page.add_child(Kit.label("Yours"))
		var mine: Array = c.pieces.duplicate()
		mine.reverse()
		var shelf := ScrollContainer.new()
		shelf.size_flags_vertical = SIZE_EXPAND_FILL
		shelf.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var grid := Kit.grid(mine.map(sell), 2, 8)
		grid.size_flags_horizontal = SIZE_EXPAND_FILL
		shelf.add_child(grid)
		_page.add_child(shelf)


func _school(c: Dictionary) -> void:
	_days(c, "The higher a rating is, the less a day adds. There is no maximum.")
	var cards := []
	for j in D.LESSONS.size():
		var item: Array = D.LESSONS[j]
		var value: int = c.body[item[1]]
		cards.append(_sale(D.FIELDS[item[1]], str(value) + " to " + str(value + Career.rating_adds(value)), item[2],
			"Train a day", c.days > 0, func():
				if Career.practice(c, j):
					app.career.save()
					open(2)))
	_page.add_child(_tall(Kit.grid(cards, 2, 8)))


func _record(c: Dictionary) -> void:
	if c.record.is_empty():
		_page.add_child(Kit.text("No bouts yet.", 15, Kit.MUTED))
	var cards := []
	for x in c.record:
		var v := Kit.column(4)
		v.add_child(Kit.row([Kit.text(("Victory" if x.won else "Defeat") + " · " + x.name, 16, Kit.MINT if x.won else Kit.RED), Kit.tag("+" + str(x.pay) + " silver", 14, Color("ffd288"))]))
		v.add_child(Kit.text(D.WEAPONS[x.weapon][0] + " · " + D.ticks(x.duration), 14, Kit.MUTED))
		v.add_child(Kit.text((x.name + " was " if x.won else "You were ") + x.cause + ".", 14, Kit.MUTED))
		cards.append(Kit.panel(v))
	_page.add_child(Kit.grid(cards, 2, 8))
