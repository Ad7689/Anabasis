extends VBoxContainer
## The career between bouts: fighter choice, next opponent, shop, training and record.

const D = preload("res://scripts/data.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const Art = preload("res://scripts/ui/art.gd")
const PixelView = preload("res://scripts/ui/pixel_view.gd")
const Career = preload("res://scripts/career.gd")

var app
var _page := 0
var _body := Kit.column(9)


func _init(main) -> void:
	app = main
	add_theme_constant_override("separation", 9)
	add_child(PixelView.new(240, 52, Art.vista))
	add_child(_body)


func open(page := 0, note := "") -> void:
	_page = page
	Kit.clear(_body)
	var c = app.career.data
	var title := [Kit.heading("The Cinder Ring", 27)]
	if c != null:
		title.append(Kit.tag(str(c.coins) + " silver", 16, Color("ffd288"), Kit.sans_bold))
	_body.add_child(Kit.row(title))
	if c == null:
		_roster()
	else:
		_body.add_child(Kit.text(("Champion · " if c.wins >= 8 else "") + c.style + " · " + c.frame + " · " + _count(c.wins, "win") + "\n"
			+ _kit_line(c.weapon, c.armor, c.shield), 14, Kit.MUTED))
		var tabs := []
		for i in 4:
			tabs.append(Kit.button(["Arena", "Shop", "Train", "Record"][i], func(): open(i), 15, i == page))
		_body.add_child(Kit.grid(tabs, 4, 5))
		if note != "":
			_body.add_child(Kit.text(note, 14, Color("9bdfcd")))
		[_arena, _shop, _school, _record][page].call(c)
	_body.add_child(Kit.button("Practice and sandbox", func(): app.show_setup()))
	var foot := Kit.text("The save file could not be written. This session only." if app.career.save_failed else "Saved on this device between bouts.", 13, Color("adaea8"))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(foot)


static func _count(n: int, word: String) -> String:
	return str(n) + " " + word + ("" if n == 1 else "s" if word == "win" else "es")


static func _kit_line(weapon: String, armor: int, shield: int) -> String:
	return D.WEAPONS[weapon][0] + " · " + D.SUITS[armor] + (" · Shield" if shield else "")


func _roster() -> void:
	_body.add_child(Kit.heading("Choose your fighter", 22))
	_body.add_child(Kit.text("Win eight bouts to take the crown. Your first weapon and padded coat are yours to keep.", 14, Kit.MUTED))
	for i in D.ENTRANTS.size():
		var e: Array = D.ENTRANTS[i]
		var words := Kit.column(3)
		words.add_child(Kit.text(e[0] + " · " + e[1], 18, Color("f5e3c5"), Kit.serif_bold))
		words.add_child(Kit.text(D.WEAPONS[e[2]][0] + " · " + ("20" if e[2] != "" else "32") + " silver", 14, Color("90d6c6")))
		words.add_child(Kit.text(e[3], 14, Kit.MUTED))
		var icon = PixelView.new(26, 26, func(pen): Art.icon(pen, e[2]), 1.65)
		_body.add_child(Kit.card(Kit.row([icon, words], 13), func():
			app.career.data = Career.new_career(i)
			app.career.save()
			open()))


func _arena(c: Dictionary) -> void:
	var e := Career.rival(c)
	var steps := []
	for i in 8:
		var mark := ColorRect.new()
		mark.color = Color("81cab7") if i < c.wins else Color("eeb35f") if i == c.wins else Color("3d4243")
		mark.custom_minimum_size.y = 4
		mark.size_flags_horizontal = SIZE_EXPAND_FILL
		steps.append(mark)
	_body.add_child(Kit.row(steps, 4))
	var v := Kit.column(9)
	v.add_child(Kit.row([Kit.text("Title defense " + str(c.wins - 7) if c.wins >= 8 else "Bout " + str(c.wins + 1) + " of 8", 14, Color("90d6c6")),
		Kit.tag(str(e.prize) + " silver", 15, Color("ffd288"), Kit.sans_bold)]))
	v.add_child(Kit.heading(e.name + ", " + e.title, 23))
	v.add_child(Kit.text(e.frame + " · " + str(e.build.body[D.WEIGHT]) + " kilograms · " + _kit_line(e.weapon, e.build.armor, e.build.shield), 14, Kit.MUTED))
	v.add_child(Kit.text(e.note, 15))
	v.add_child(Kit.primary("Fight " + e.name, app.start_career_bout))
	_body.add_child(Kit.panel(v))
	_body.add_child(Kit.text("Defeat pays 6 silver. You keep your gear and retry the same opponent. Health and equipment recover between bouts.", 14, Kit.MUTED))


func _sale(title: String, detail: String, desc: String, action: String, enabled: bool, buy: Callable) -> void:
	var words := Kit.column(2)
	words.add_child(Kit.text(title, 18, Color("f5e3c5"), Kit.serif_bold))
	if detail != "":
		words.add_child(Kit.text(detail, 14, Color("90d6c6")))
	words.add_child(Kit.text(desc, 14, Kit.MUTED))
	var b := Kit.small_button(action, buy, 15)
	b.custom_minimum_size.x = 98
	b.disabled = not enabled
	b.add_theme_color_override("font_color", Color("f2c177"))
	_body.add_child(Kit.row([words, b]))
	var rule := ColorRect.new()
	rule.color = Color("37383b")
	rule.custom_minimum_size.y = 1
	_body.add_child(rule)


func _shop(c: Dictionary) -> void:
	_body.add_child(Kit.text("Buying an item equips it. Switch owned gear for free.", 14, Kit.MUTED))
	for j in D.STOCK.size():
		var item: Array = D.STOCK[j]
		var active: bool = c[item[0]] == item[1]
		_sale(item[3], "", item[4], "Equipped" if active else "Equip" if c.owned[j] else str(item[2]) + " silver",
			not active and (c.owned[j] or item[2] <= c.coins), func():
				if Career.purchase(c, j):
					app.career.save()
					open(1, item[3] + " equipped."))


func _school(c: Dictionary) -> void:
	_body.add_child(Kit.text("Pay for a permanent increase. Each lesson raises a rating by up to 6, to a maximum of 95.", 14, Kit.MUTED))
	for j in D.LESSONS.size():
		var item: Array = D.LESSONS[j]
		var value: int = c.body[item[1]]
		var cost := Career.lesson_cost(c, j)
		_sale(item[0], D.FIELDS[item[1]] + " " + str(value) + (" to " + str(mini(95, value + 6)) if value < 95 else ""), item[2],
			"Mastered" if value >= 95 else str(cost) + " silver", value < 95 and cost <= c.coins, func():
				if Career.practice(c, j):
					app.career.save()
					open(2, D.FIELDS[item[1]] + " is now " + str(c.body[item[1]]) + "."))


func _record(c: Dictionary) -> void:
	_body.add_child(Kit.heading(_count(c.wins, "win") + " · " + _count(c.losses, "loss"), 22))
	for x in c.record:
		var v := Kit.column(4)
		v.add_child(Kit.row([Kit.text(("Victory" if x.won else "Defeat") + " · " + x.name, 17, Color("f5e3c5"), Kit.serif_bold), Kit.tag("+" + str(x.pay) + " silver", 14, Color("ffd288"))]))
		v.add_child(Kit.text(D.WEAPONS[x.weapon][0] + " · " + D.ticks(x.duration), 14, Kit.MUTED))
		v.add_child(Kit.text((x.name + " was " if x.won else "You were ") + x.cause + ".", 14, Kit.MUTED))
		_body.add_child(Kit.panel(v))
	_body.add_child(Kit.button("Retire fighter", func():
		app.confirm("Retire fighter", "Retire this fighter? This clears your arena record, training and equipment.", "Retire", func():
			app.career.data = null
			app.career.save()
			open())))
