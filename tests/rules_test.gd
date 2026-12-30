extends SceneTree
## Rule checks ported from the original tests.cjs, plus undo and save checks.
##   godot --headless --path . -s tests/rules_test.gd

const D = preload("res://scripts/data.gd")
const Duel = preload("res://scripts/duel.gd")
const Offers = preload("res://scripts/offers.gd")
const Tactics = preload("res://scripts/tactics.gd")
const Career = preload("res://scripts/career.gd")

var g = Duel.new()
var checks := 0
var failures := 0


func check(passed: bool, what: String) -> void:
	checks += 1
	if not passed:
		failures += 1
		printerr("FAILED: ", what)


func find(k: String, q = null, p = null):
	return Duel._find(g.moves(g.you, g.foe), k, q, p)


func can(k: String, q = null, p = null) -> bool:
	return find(k, q, p) != null


## Resolves a player move at once, without running the clock.
func force(k: String, q = null) -> void:
	var m = find(k, q)
	check(m != null, "legal: " + k)
	if m != null:
		g.commit(g.you, m)
		g.resolve(g.you, g.foe)


func play(k: String, q = null) -> void:
	var m = find(k, q)
	check(m != null, "legal: " + k)
	if m != null:
		g.commit(g.you, m)
		g.advance()


func hurt(a, q: String, n: float, k: String, site: String) -> void:
	g.injury(a, q, n, g._strike(k, site))


func begin(mode: String, roll = null) -> void:
	g.start(mode)
	g.fixed_rand = roll


func drills() -> void:
	for row in [["legs", ["single", "kneebar"]], ["legs", ["single", "ankleLock"]], ["arms", ["cradle", "armbar"]],
			["throws", ["drag", "hip", "pin"]], ["disarm", ["close", "grab", "bite"]]]:
		begin(row[0])
		for k in row[1]:
			play(k, {"cradle": "R arm", "grab": "R arm", "bite": "R hand"}.get(k))
		match row[0]:
			"legs": check(g.broken(g.foe, "R leg"), "leg lock works")
			"arms": check(g.broken(g.foe, "R arm"), "armbar works")
			"disarm": check(g.foe.weap["R arm"] == "", "bite disarms")
			"throws": check(g.pinned(g.foe), "throw ends in a pin")
	for mode in ["disarm", "throws", "arms", "legs", "hand", "rush", "inside"]:
		begin(mode)
		var steps: int = maxi(1, g.lesson_steps().size())
		for i in steps:
			var m = g.hint()
			check(m != null, "%s has a hint at step %d" % [mode, i])
			if m != null:
				g.play(m)


func grapples_and_injuries() -> void:
	begin("arms", 0.0)
	force("cradle", "R arm")
	var baseline: int = find("armbar").chance
	force("reinforce")
	check(g.you.hold.extra != "" and find("armbar").chance > baseline and not can("elbow"), "second grip helps and occupies the hand")
	force("loosen")
	check(can("elbow"), "loosening frees the elbow")
	begin("legs")
	hurt(g.you, "R hand", 4, "heavy", "right thumb")
	check(not g.ok(g.you, "R arm") and can("elbow", "head", "R arm") and not can("jab", "head", "R arm"), "a ruined hand leaves the elbow")
	hurt(g.you, "R arm", 6, "smash", "right forearm")
	hurt(g.you, "L arm", 6, "smash", "left upper arm")
	check(not can("shove") and not can("elbow") and not can("tackle"), "no arms, no shove")
	begin("legs", 0.0)
	hurt(g.foe, "L leg", 6, "smash", "left shin")
	hurt(g.foe, "R leg", 6, "smash", "right shin")
	force("rest")
	check(is_same(g.top_fighter, g.you) and g.out(g.foe) == "" and can("disengage"), "losing both legs goes to the floor")
	check(Duel._find(g.moves(g.foe, g.you), "jab") != null, "a grounded fighter can still punch")
	begin("arms")
	for i in 4:
		var m: Dictionary = g._strike("cut", "", "sabre")
		m.q = "ribs"
		g.contact(g.foe, m, 3)
	check(g.foe.coat == 0, "padding wears out")
	hurt(g.foe, "L arm", 3, "cut", "left forearm")
	var left: Dictionary = g.ability(g.foe, "L arm")
	check(left.drive < 100 and left.feel < 100, "a cut weakens the arm")
	begin("hand")
	check(not g.ok(g.you, "R arm") and can("elbow", "head", "R arm") and can("take", "sabre", "L arm"), "ruined hand drill")


func reach() -> void:
	begin("rush"); play("plant")
	check(g.d == 2 and g.foe.wounds.size() > 0, "bracing stops the rush")
	begin("rush"); play("rest")
	check(g.d == 1 and not can("thrust"), "waiting lets her inside")
	begin("rush"); play("thrust", "ribs")
	check(g.foe.wounds.size() > 0, "a quick thrust lands")
	begin("inside"); play("beat"); play("rush")
	check(g.d == 1 and g.you.wounds.is_empty(), "beating the point opens the way")
	begin("inside"); play("rush")
	check(g.d == 2 and g.you.wounds.size() > 0, "rushing a braced spear hurts")
	begin("inside"); play("careful")
	check(g.d == 1, "a careful advance gets inside")
	begin("inside"); play("rest"); play("rest")
	check(g.you.wounds.is_empty(), "the brace can be waited out")
	begin("rush")
	g.you.fat = 100.0
	g.you.load["R arm"] = 100.0
	var late: Dictionary = find("thrust", "ribs")
	g.foe.act.at = 16
	g.foe.act.mid = 8
	g.commit(g.you, late)
	g.advance()
	check(g.foe.wounds.is_empty() and g.d == 1, "a late thrust misses")


func blood_and_standing() -> void:
	begin("throws")
	check(g.phrase(g.you, find("armbar")).contains("standing elbow lock"), "standing lock wording")
	begin("arms", 0.0)
	force("cradle", "R arm")
	check(g.phrase(g.you, find("armbar")).contains("armbar"), "ground lock wording")
	begin("blood")
	_check_steps()
	_check_tactics()
	_wording()
	_check_offers()
	check(g.foe.wounds[0].arterial and g.foe.marks.size() > 0, "arterial wound marks the floor")
	var left := int(g.forecast(g.foe))
	g.t = left - 1
	g.tick_body(g.foe, g.t)
	check(g.out(g.foe) == "", "conscious just before the forecast")
	g.t += 1
	g.tick_body(g.foe, 1)
	check(g.out(g.foe) != "", "blackout on the forecast tick")
	begin("arms")
	hurt(g.foe, "ribs", 4, "smash", "abdomen")
	g.t = 100
	g.tick_body(g.foe, 100)
	check(g.foe.marks.is_empty() and g.worst_wound(g.foe).internal, "internal bleeding leaves no pool")
	begin("arms")
	hurt(g.foe, "R arm", 1, "cut", "right forearm")
	var rate: int = g.loss(g.foe)
	var due: float = g.forecast(g.foe)
	g.t = 500
	g.tick_body(g.foe, 500)
	check(rate in [1, 2] and g.loss(g.foe) == rate and g.foe.blood == 100 - 5 * rate and g.forecast(g.foe) == due - 500, "bleeding never stops")
	check(g.blood_cost({"blood": 50.0}) == 2, "half blood doubles effort")
	begin("arms", 0.0)
	force("cradle", "R arm")
	force("pin")
	check(find("disengage").chance == 100, "free to stand")
	force("disengage")
	check(g.top_fighter == null and g.you.hold == null and g.pinned_until == 0 and g.foe.down and not g.you.down and g.d == 1, "standing clears the ground state")
	check(Duel._find(g.moves(g.foe, g.you), "stand") != null, "she can stand")
	force("close")
	check(is_same(g.top_fighter, g.you) and not g.foe.down, "closing on a downed fighter returns to the ground")
	begin("arms", 0.999)
	g.foe.hold = {"p": "L arm", "q": "R arm", "extra": ""}
	check(find("disengage").chance < 100, "a grip contests standing")
	force("disengage")
	check(is_same(g.top_fighter, g.you) and g.foe.hold != null, "failure keeps the position")
	g.fixed_rand = 0.0
	force("disengage")
	check(g.top_fighter == null and g.foe.hold == null and g.foe.down, "success breaks the grip")
	begin("arms", 0.0)
	hurt(g.foe, "R leg", 6, "smash", "right shin")
	hurt(g.foe, "L leg", 6, "smash", "left shin")
	force("disengage")
	force("back")
	var kinds: Array = g.moves(g.foe, g.you).map(func(m): return m.k)
	check(g.foe.down and "crawl" in kinds and not ("stand" in kinds or "kick" in kinds or "rush" in kinds), "no legs means crawling")
	begin("arms")
	hurt(g.you, "R leg", 6, "smash", "right shin")
	hurt(g.you, "L leg", 6, "smash", "left shin")
	check(not can("disengage"), "cannot stand without legs")


func incoming() -> void:
	g.kit = "sabre"
	g.start()
	g.foe.act = null
	g.d = 2
	g.commit(g.foe, Duel._find(g.moves(g.foe, g.you), "heavy", "ribs"))
	g.fixed_rand = 0.0


func builds_and_defense() -> void:
	g = Duel.new()
	g.requested_seed = 553
	g.specs[0].body = D.PHYSIQUE.Wiry.duplicate()
	g.start()
	g.specs[0].body = D.PHYSIQUE.Average.duplicate()
	check(g.stat(g.you, D.CARDIO) == 25, "a bout keeps its own copy of the build")
	check(g.contest(g.you, g.foe, "pin") < 0 and g.contest(g.you, g.foe, "trip") > g.contest(g.you, g.foe, "pin"), "size matters less for trips")
	check(Duel.forge("sabre", {"bulk": 2}).inertia > Duel.forge("sabre", {}).inertia, "thick blades swing slower")
	g.start()
	var gear = g.you.gear["R arm"]
	g._drop(g.you, "R arm")
	check(is_same(g.loose[0], gear), "a dropped weapon keeps its construction")
	g.specs[0].past = 4
	g.specs[0].study = 1
	g.start()
	check(g.experience(g.you, "cut", "R arm", "Strike") == 2 and g.experience(g.you, "kick", "R leg", "Strike") == 0, "training covers its discipline")
	var live = g.you
	check(g.simulate(77, "mace") == g.simulate(77, "mace") and is_same(g.you, live), "simulation is repeatable and isolated")
	g.specs[0].shield = 1
	g.specs[0].armor = 2
	g.start()
	check(can("shield") and not can("guard", null, "L arm"), "a shield occupies the left hand")
	var cut: Dictionary = g._strike("cut", "")
	cut.q = "ribs"
	check(g.absorb(g.you, cut, 4).n < 2, "plate stops a cut")
	cut.q = "head"
	cut.site = "nose"
	check(g.absorb(g.you, cut, 4).n == 4, "plate leaves the nose bare")
	incoming()
	check(can("evade"), "can evade")
	force("parry")
	check(g._countered(g.foe, g.you, g.foe.act), "parry counters")
	g.resolve(g.foe, g.you)
	check(g.you.wounds.is_empty(), "a parried blow does no harm")
	incoming()
	g.foe.act.at = 2
	check(not can("evade") and not can("parry"), "too late to defend")
	incoming(); force("parry"); force("bind")
	check(g.linked(g.you, g.foe) and not can("cut"), "a bind ties up the weapon")
	force("wrench")
	check(g.foe.weap["R arm"] == "" and not g.linked(g.you, g.foe), "wrench disarms")
	g.ambush = true
	g.start()
	g.foe.act = null
	g.foe.next = 40
	g.fixed_rand = 0.0
	force("pivot")
	check(g.foe.name == "Mara" and g.flank.name == "Orra", "turning swaps focus")
	var size: int = g.entries_log.size()
	g.side_attack()
	check(g.entries_log.size() > size, "the flank attacks")
	g.foe.pain = 120
	g.advance()
	check(g.flank == null and g.foe.name == "Orra", "focus returns to the survivor")
	g.ambush = false
	incoming()
	var fast: Dictionary = find("parry")
	g.foe.act.at = g.t + fast.w + 1
	g.commit(g.you, fast)
	g.t = g.you.act.at
	g.resolve(g.you, g.foe)
	check(g._countered(g.foe, g.you, g.foe.act), "a parry one tick early still counts")


func undo() -> void:
	for mode in ["", "arms", "throws"]:
		g = Duel.new()
		g.requested_seed = 42
		g.ambush = mode == ""
		g.start(mode)
		var states := []
		for i in 12:
			if g.finished():
				break
			states.append([g.snapshot(), var_to_str(g.snapshot()), var_to_str(g.entries_log), var_to_str(g.moves(g.you, g.foe))])
			g.play(g.picks(g.you, g.foe)[0])
		while states:
			var s: Array = states.pop_back()
			g.restore(s[0])
			check(var_to_str(g.snapshot()) == s[1] and var_to_str(g.entries_log) == s[2] and var_to_str(g.moves(g.you, g.foe)) == s[3], "undo restores the turn")


func career() -> void:
	var c := Career.new_career()
	check(c.coins == 20 and not Career.purchase(c, 8), "starting purse")
	check(Career.purchase(c, 1) and Career.purchase(c, 3) and c.coins == 8, "owned gear is free to equip")
	Career.settle(c, Career.rival(c), false, "overcome by pain", 50)
	check(c.wins == 0 and c.coins == 14, "a loss pays six")
	check(c.days == 3, "a loss gives one day on top of the first two")
	var old: int = c.body[3]
	check(Career.practice(c, 0) and c.body[3] == old + 6 and c.coins == 14 and c.days == 2, "a day trains a rating and costs no silver")
	var before: int = c.skill.sabre
	check(Career.drill(c, "sabre") and Career.drill(c, "dagger") and c.skill.sabre == before + 10 and c.skill.dagger == 10, "a day trains a weapon")
	check(c.days == 0 and not Career.practice(c, 0) and not Career.drill(c, "sabre"), "no days, no training")
	for n in 9:
		var bout := Career.match_for(c)
		g.start("", bout)
		check(g.foe.name == bout.enemy.name and g.you.build.body[3] == old + 6 and g.you.blood == 100 and g.flank == null, "bout setup")
		var balance: int = c.coins
		Career.settle(c, bout.enemy, true, "overcome by pain", 72)
		check(c.coins == balance + bout.enemy.prize and c.wins == n + 1, "purse")
	check(c.record.size() == 10 and Career.purchase(c, 8) and Career.purchase(c, 10), "armor and shield")
	g.start("", Career.match_for(c))
	check(g.shielded(g.you) and g.you.build.armor == 2, "purchases reach the ring")

	var store = Career.new()
	store.path = "user://test_arena.json"
	store.data = c
	store.save()
	var again = Career.new()
	again.path = store.path
	again.load_saved()
	check(var_to_str(again.data) == var_to_str(c), "a career survives saving and loading")
	for bad in ["{\"i\":0}", "[]", "null"]:
		FileAccess.open(store.path, FileAccess.WRITE).store_string(bad)
		var broken = Career.new()
		broken.path = store.path
		broken.load_saved()
		check(broken.data == null, "a damaged save is ignored")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path))


func _initialize() -> void:
	for section in [drills, grapples_and_injuries, reach, blood_and_standing, builds_and_defense, undo, career, squares, fencing, growth, physics]:
		section.call()
	print("%d of %d rule checks passed" % [checks - failures, checks])
	quit(1 if failures else 0)


const SquareDuel = preload("res://scripts/square_duel.gd")


func _facing_off(you_at: Vector2, foe_at: Vector2, weapon := "sabre") -> Object:
	var x = SquareDuel.new()
	x.selection.weapon = weapon
	x.requested_seed = 3
	x.start()
	x.feet.you = you_at
	x.feet.foe = foe_at
	x.foe.act = null
	x.foe.next = x.t + 400
	x.you.next = x.t
	x.facing.foe = (you_at - foe_at).sign()
	x._sync()
	return x


func _kinds(x) -> Array:
	return x.moves(x.you, x.foe).map(func(m): return m.k)


func _skilled(weapon: String, level: int, foe_at := Vector2(3, 3)) -> Object:
	var x = _facing_off(Vector2(2, 3), foe_at, weapon)
	x.you.build = {"body": D.PHYSIQUE.Average.duplicate(), "skill": {weapon: level}}
	return x


func _form(x, form: String, q := ""):
	for m in x.moves(x.you, x.foe):
		if m.get("form", "") == form and (q == "" or m.q == q):
			return m
	return null


## Commits a heavy blow by the opponent.
func _swing_at_you(x) -> void:
	x.foe.next = x.t
	x.commit(x.foe, D.sorted_by(x.moves(x.foe, x.you).filter(func(m): return m.k == "heavy" and not m.has("form")), func(m): return m.w, true)[0])


func _land(x, m) -> void:
	x.fixed_rand = 0.0
	x.commit(x.you, m)
	x.resolve(x.you, x.foe)


## Losing balance costs time, not accuracy.
func _balance() -> void:
	var x = _skilled("sabre", 50)
	x.foe.guard = x.t + 40
	var feint: Dictionary = _form(x, "feint")
	var due: int = x.foe.next
	_land(x, feint)
	check(x.foe.wounds.is_empty() and x.foe.guard <= x.t, "a feint does no harm and drops the guard")
	check(x.foe.next == maxi(due, x.t) + feint.costs and x.entries_log[-1].text.contains(str(feint.costs) + " ticks"), "a feint costs ticks and says so")
	check(_form(x, "feint") == null, "nobody falls for it while still reeling")
	check(x.opening(x.foe) == x.foe.next, "the opening lasts until they can act")
	var heavy: Dictionary = x.moves(x.you, x.foe).filter(func(m): return m.k == "heavy" and m.q == "ribs")[0]
	check(feint.r + heavy.w <= feint.costs + maxi(0, due - x.t), "a feint makes room for a heavy cut")
	x.foe.open = 0
	var level: int = x.moves(x.you, x.foe).filter(func(m): return m.id == heavy.id)[0].chance
	check(level == heavy.chance, "balance does not change accuracy")
	x.foe.next = x.t
	check(_form(x, "feint").chance == feint.chance - 30, "the trick works less well the second time, and there is no guard to draw")
	x = _skilled("sabre", 50)
	_swing_at_you(x)
	var at: int = x.foe.act.at
	x.foe.open = x.t
	_land(x, _form(x, "feint"))
	check(x.foe.act != null and x.foe.act.at > at and x.foe.next > x.foe.act.at, "a blow on its way comes later")


## An attack goes after a target who has moved, and says so.
func _moving() -> void:
	var cut := func(x): return x.moves(x.you, x.foe).filter(func(m): return m.k == "cut" and m.q == "ribs" and not m.has("form") and not m.get("lunge", false))[0]
	for to in [Vector2(6, 3), Vector2(4, 5), Vector2(7, 3), Vector2(3, 3)]:
		for roll in [0.0, 0.99]:
			var x = _skilled("sabre", 50)
			x.feet = {"you": Vector2(4, 3), "foe": Vector2(5, 3), "way": Vector2.RIGHT}
			x.facing = {"you": Vector2.RIGHT, "foe": Vector2.LEFT}
			x.fixed_rand = roll
			x.commit(x.you, cut.call(x))
			x.feet.foe = to
			x.resolve(x.you, x.foe)
			var text: String = x.entries_log[-1].text
			var far: bool = to == Vector2(7, 3)
			check((x.foe.wounds.size() > 0) == (roll == 0.0 and not far), "a followed blow can land or miss " + str([to, roll]))
			check(text.contains("well out of reach") if far else text.contains("turn after them" if to == Vector2(3, 3) else "you follow"), "the log says how they moved " + str(to) + text)
			check(not x.solid(x.feet.you) and x.feet.you != x.feet.foe, "following ends on a free square")
	var y = _skilled("sabre", 50)
	y.feet = {"you": Vector2(4, 3), "foe": Vector2(5, 3), "way": Vector2.RIGHT}
	y.facing = {"you": Vector2.RIGHT, "foe": Vector2.LEFT}
	var before: int = cut.call(y).chance
	y.commit(y.foe, y.moves(y.foe, y.you).filter(func(m): return m.has("to") and m.to == Vector2.RIGHT)[0])
	var known: Dictionary = cut.call(y)
	check(known.late == 30 and known.chance == before - 30, "a step on its way is counted in the odds %d %d" % [before, known.chance])
	y = _skilled("spear", 100)
	y.feet = {"you": Vector2(3, 3), "foe": Vector2(5, 3), "way": Vector2.RIGHT}
	y.facing = {"you": Vector2.RIGHT, "foe": Vector2.LEFT}
	y.fixed_rand = 0.0
	y.commit(y.you, y.moves(y.you, y.foe).filter(func(m): return m.k == "thrust" and m.q == "ribs" and not m.has("form"))[0])
	y.feet.foe = Vector2(4, 3)
	y.resolve(y.you, y.foe)
	check(y.entries_log[-1].text.contains("inside the point") and y.entries_log[-1].move.contains("You strike") and y.entries_log[-1].move.contains("shaft"), "a thrust at someone too close becomes a blow with the shaft")


## Small parts are hard to hit, and teeth need bare flesh.
func _small() -> void:
	for level in [0, 100]:
		var x = _skilled("sabre", level)
		var hits := {}
		for m in x.moves(x.you, x.foe):
			if m.k == "cut" and not m.has("form") and not m.get("lunge", false):
				hits[m.q] = m
		var cost: int = 14 if level == 0 else 7
		check(hits["R arm"].chance - hits["R hand"].chance == 13 + cost, "a hand is harder than an arm at %d: %d %d" % [level, hits["R arm"].chance, hits["R hand"].chance])
		var eye: int = hits.head.chance - x.targeted(hits.head, "right eye").chance
		check(eye == (30 if level == 0 else 15) or x.targeted(hits.head, "right eye").chance == 4, "an eye costs more, less with skill: %d" % eye)
	var y = _skilled("", 50)
	y.top_fighter = y.you
	y._sync()
	var bites := func(armor: int) -> Array:
		y.foe.build = y.foe.build.duplicate()
		y.foe.build.armor = armor
		return y.moves(y.you, y.foe).filter(func(m): return m.k == "bite")
	check(bites.call(0).size() == 5, "cloth stops no teeth")
	check(bites.call(2).map(func(m): return m.q) == ["head"], "plate leaves the face")
	check(not y.available(y.foe, bites.call(2)[0], "right ear") and y.available(y.foe, bites.call(2)[0], "nose"), "only the bare part of the face")
	var arm: Dictionary = bites.call(1).filter(func(m): return m.q == "R arm")[0]
	for i in 40:
		check(y._impact_site(y.foe, "R arm", arm) in ["right elbow", "right forearm", "right wrist"], "teeth find the bare arm below the mail")
	y.foe.build.armor = 0
	arm = bites.call(0).filter(func(m): return m.q == "R arm")[0].duplicate()
	arm.power = 100
	y._hit(y.you, y.foe, arm.merged({"weapon": ""}))
	check(y.ok(y.foe, "R arm") and y.foe.wounds.size() == 1, "one bite hurts an arm but does not ruin it")
	var kept := 0
	for i in 200:
		var s: Dictionary = y.snapshot()
		y.foe.weap["R arm"] = "sabre"
		y._biting = true
		y._drop(y.foe, "R arm")
		y._biting = false
		kept += int(y.foe.weap["R arm"] != "")
		y.restore(s)
	check(kept > 125 and kept < 175, "a bitten hand usually holds on: %d of 200" % kept)


func fencing() -> void:
	_small()
	_moving()
	var plain := func(x): return x.moves(x.you, x.foe).filter(func(m): return m.k == "cut" and m.q == "ribs" and not m.has("form"))[0]
	var green: Dictionary = plain.call(_skilled("sabre", 0))
	var able: Dictionary = plain.call(_skilled("sabre", 100))
	check(able.chance == mini(95, green.chance + 20) and able.w == roundi(green.w * 0.75) and able.power == roundi(green.power * 1.25), "skill adds accuracy, speed and force")
	check(_form(_skilled("sabre", 24), "feint") == null and _form(_skilled("sabre", 25), "feint") != null, "a feint takes training")
	check(_form(_skilled("mace", 100), "draw") == null and _form(_skilled("mace", 10), "beat") != null, "each weapon has its own moves")
	var x = _skilled("sabre", 100)
	check(_form(x, "stop") == null and _form(x, "renew") == null and _form(x, "glide") == null, "answers wait for their moment")
	check(_form(x, "false", "head") == null and _form(x, "false") != null, "the back edge goes for arms and hands")
	var aimed: Dictionary = x.targeted(_form(x, "beat", "head"), "nose")
	check(aimed.form == "beat" and aimed.site == "nose", "a trained move can be aimed")
	_swing_at_you(x)
	check(_form(x, "stop") != null, "a stop hit answers a blow on its way")
	var hard: Dictionary = _form(x, "stop", "head").duplicate()
	hard.power = 300
	_land(x, hard)
	check(x.foe.act == null, "a hard enough stop hit calls off the blow")
	for form in ["", "beat"]:
		x = _skilled("sabre", 100)
		x.fixed_rand = 0.0
		x.commit(x.you, _form(x, "beat", "ribs") if form else plain.call(x))
		x.foe.counter = {"kind": "parry", "number": x.you.act.n, "limb": "R arm"}
		x.resolve(x.you, x.foe)
		check((x.foe.wounds.size() > 0) == (form != ""), "a parry stops a cut but not a beat " + form)
		if form == "":
			check(_form(x, "renew") != null, "a stopped attack can be renewed")
	_balance()
	x = _skilled("sabre", 100)
	_land(x, _form(x, "draw"))
	check(x.apart() == 2 and x.foe.wounds.size() > 0, "a draw cut steps away")
	x = _skilled("hatchet", 100, Vector2(5, 3))
	check(_form(x, "run") != null, "a running attack starts three squares out")
	_land(x, _form(x, "run"))
	check(x.apart() == 1 and x.foe.wounds.size() > 0, "and ends face to face")
	x = _skilled("", 0)
	var basic := _kinds(x)
	check("tackle" in basic and "grab" in basic and "single" not in basic, "basic grappling needs no training")
	x.you.build.skill.grapple = 100
	check("single" in _kinds(x), "leg catches do")
	for n in 8:
		var c := Career.new_career()
		c.wins = n
		var r := Career.rival(c)
		check(r.build.skill[r.weapon] >= Career.RIVAL_SKILL[n], "opponents get better")


func squares() -> void:
	var x = _facing_off(Vector2(2, 3), Vector2(3, 3))
	check(x.d == 1 and "heavy" in _kinds(x) and "grab" in _kinds(x) and x.you.flank == 0, "face to face she can be struck and seized")
	var steps: Array = x.moves(x.you, x.foe).filter(func(m): return m.has("to"))
	check(steps.size() == 7, "seven open squares around you (%d)" % steps.size())
	x = _facing_off(Vector2(3, 4), Vector2(3, 3))
	x.facing = {"you": Vector2.UP, "foe": Vector2.UP}
	x._sync()
	check(x.you.flank > x.t and x.foe.flank == 0, "standing behind her is her flank")
	x = _facing_off(Vector2(1, 3), Vector2(3, 3))
	var far: Array = x.moves(x.you, x.foe).filter(func(m): return m.group == "Strike")
	check(not far.is_empty() and far.all(func(m): return m.get("lunge", false) or m.get("form", "") == "run" or m.k == "stool"), "a sabre only reaches two squares by lunging")
	x = _facing_off(Vector2(1, 3), Vector2(3, 3), "spear")
	check("thrust" in _kinds(x), "a spear reaches two squares")
	x = _facing_off(Vector2(0, 3), Vector2(3, 3), "spear")
	check("thrust" not in _kinds(x), "but not three")
	# Her blow is coming. Leave the square and it hits nothing.
	x = _facing_off(Vector2(2, 3), Vector2(3, 3))
	x.foe.next = x.t
	x.commit(x.foe, D.sorted_by(x.moves(x.foe, x.you).filter(func(m): return m.group == "Strike" and x.t + m.w > 20), func(m): return m.w, true)[0])
	var out: Array = x.moves(x.you, x.foe).filter(func(m): return m.has("to") and m.to == Vector2.LEFT)
	check(out[0].dodge, "stepping back clears the blow")
	x.play(out[0])
	while x.t < 60 and not x.finished():
		x.play(x._find(x.moves(x.you, x.foe), "rest"))
	check(x.you.wounds.is_empty() or x.entries_log.any(func(e): return e.text.contains("out of reach")), "a blow at an empty square misses")
	# A post behind her.
	x = _facing_off(Vector2(4, 4), Vector2(5, 4))
	var slam = x._find(x.moves(x.you, x.foe), "shove")
	x._landed(x.you, x.foe, slam)
	check(x.foe.harm.head > 0 and x.feet.foe == Vector2(5, 4), "a post stops her and hurts")
	x = _facing_off(Vector2(2, 3), Vector2(3, 3))
	x._landed(x.you, x.foe, x._find(x.moves(x.you, x.foe), "shove"))
	check(x.feet.foe == Vector2(4, 3), "a shove drives her back a square")
	x.you.hold = {"p": "L arm", "q": "R arm", "extra": ""}
	x._sync()
	check(x.d == 0 and x.moves(x.you, x.foe).all(func(m): return not m.has("to")), "a grip locks you together")
	# Whole fights keep to the squares and end.
	var bad := []
	for n in 6:
		x = SquareDuel.new()
		x.selection.weapon = ["sabre", "spear", "", "mace"][n % 4]
		x.kit = ["spear", "hatchet", "dagger"][n % 3]
		x.requested_seed = n + 1
		x.start()
		for j in 150:
			if x.finished():
				break
			var from: Vector2 = x.feet.you
			var m: Dictionary = Tactics.think(x, Tactics.new_order(), Tactics.new_mind()).move
			x.play(m)
			if x.solid(x.feet.you) or x.solid(x.feet.foe) or x.feet.you == x.feet.foe or (m.has("to") and x._gap(from, x.feet.you) > 2):
				bad.append([n, m.id, x.feet])
	check(bad.is_empty(), "nobody walks through anything: " + str(bad))


func _with(skill := {}, you_at := Vector2(2, 3), foe_at := Vector2(3, 3), weapon := "sabre") -> Object:
	var x = _facing_off(you_at, foe_at, weapon)
	x.you.build = {"body": D.PHYSIQUE.Average.duplicate(), "skill": skill}
	return x


func growth() -> void:
	var c := Career.create("Wiry", "spear", [1, 0, 0, 0, 0, 3, 0, 0], {"spear": 30, "": 10})
	check(c.skill.spear == 30 and c.skill[""] == 10 and c.skill.mace == 0 and c.body[D.STRENGTH] == 48 and c.body[D.REFLEXES] == 86 and c.owned[5] and c.coins == 12, "a fighter is made from parts")
	var bout := Career.match_for(c)
	check(bout.build.skill == c.skill and bout.style == "" and bout.enemy.build.skill.has("grapple"), "skill reaches the ring")
	# A fighter saved when there were classes, techniques and vows.
	var store = Career.new()
	store.path = "user://test_arena.json"
	var old := Career.new_career()
	old.erase("skill")
	old.merge({"i": 1, "style": "Wrestler", "past": 2, "tech": ["followdown", "undertow", "drive"], "mastered": ["undertow"], "vows": ["openhand"], "wins": 2, "days": 1}, true)
	store.data = old
	store.save()
	var again = Career.new()
	again.path = store.path
	again.load_saved()
	var kept = again.data
	check(kept != null and kept.wins == 2 and kept.skill.sabre == 34 and kept.skill.grapple == 40, "an older fighter keeps their record")
	check(not kept.has("tech") and not kept.has("style") and not kept.has("vows") and kept.days == 9, "and trades old picks for training days")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path))
	for id in Career.Fencing.SKILLS:
		check(Career.Fencing.ladder(id).size() >= 2, "every skill opens something: " + Career.Fencing.title(id))

	# Fights on squares are bloodier and less tiring than the original.
	var x = _with()
	var plain = Duel.new()
	plain.requested_seed = 5
	plain.start()
	x._rng = 7
	plain._rng = 7
	var blow: Dictionary = x._strike("cut", D.ZONES.ribs[0], "sabre")
	x.injury(x.foe, "ribs", 1.5, blow)
	plain.injury(plain.foe, "ribs", 1.5, blow)
	check(x.foe.harm.ribs > plain.foe.harm.ribs * 1.5, "wounds are far worse on squares")
	x = _with()
	x.you.hold = {"p": "R arm", "q": "R arm", "extra": ""}
	x.you.load["R arm"] = 20.0
	x._tick_fighter(x.you, 100)
	check(x.you.load["R arm"] < 27.0 and x.you.load["R arm"] > 21.0, "holding on tires an arm half as fast")

	# Getting hold of an armed fighter takes skill.
	var odds := func(level: int, armed: bool) -> int:
		var z = _with({"grapple": level})
		z.you.weap = {"R arm": "", "L arm": ""}
		z.foe.weap = {"R arm": "sabre" if armed else "", "L arm": ""}
		z.foe.next = z.t
		return z._find(z.moves(z.you, z.foe), "tackle").chance
	print("Tackle odds at 0, 40 and 100 skill: armed %d %d %d, bare %d %d %d" % [odds.call(0, true), odds.call(40, true), odds.call(100, true), odds.call(0, false), odds.call(40, false), odds.call(100, false)])
	check(odds.call(0, true) <= 30 and odds.call(0, false) >= odds.call(0, true) + 25, "a novice rarely takes down an armed fighter")
	check(odds.call(100, true) >= odds.call(0, true) + 40, "a master can")


func _wording() -> void:
	var gendered := RegEx.create_from_string("(?i)\\b(she|her|hers|herself)\\b")
	for table in [Career.Fencing.FORMS, Tactics.LINES, Tactics.GOALS, Tactics.STYLES, D.LADDER]:
		check(gendered.search(str(table)) == null, "opponents are they in every description")


const Arms = preload("res://scripts/arms.gd")


## The average force that reaches the ribs, and what is left of the weapon.
func _blow(weapon: String, make: Dictionary, k: String, armor: int, m_weapon := true) -> Array:
	var x = _with({}, Vector2(2, 3), Vector2(3, 3), weapon)
	x.foe.build = {"body": D.PHYSIQUE.Average.duplicate(), "armor": armor}
	var force := 0.0
	var whole := 0.0
	for i in 200:
		x.you.weap["R arm"] = weapon
		x.you.gear = {"R arm": Arms.make(weapon, make)}
		x.foe.plates = {}
		x.foe.coat = 0.0
		var m := {"k": k, "q": "ribs", "p": "R arm", "site": "", "landed": "right ribs", "weapon": weapon if m_weapon else "", "power": 100}
		force += x.contact(x.foe, m, D.BASE_FORCE[k]).force / 200
		whole += (x.you.gear["R arm"].whole if x.you.gear.has("R arm") else 0.0) / 200
	return [force, whole]


func physics() -> void:
	var heavy = Arms.make("sabre", {"length": 2, "bulk": 2, "balance": 2})
	var plain = Arms.make("sabre", {})
	var a := Arms.handling(heavy, "cut", 50)
	var b := Arms.handling(plain, "cut", 50)
	check(heavy.grams > plain.grams and a.time > b.time and a.effort > b.effort and a.force > b.force, "a heavier blade is slower, tiring and hits harder")
	check(Arms.handling(heavy, "cut", 90).time < a.time, "strength speeds a heavy blade")
	check(_blow("sabre", {}, "heavy", 2)[0] < _blow("sabre", {}, "heavy", 1)[0] and _blow("sabre", {}, "heavy", 1)[0] < _blow("sabre", {}, "heavy", 0)[0], "plate stops more than mail, mail more than cloth")
	check(_blow("mace", {}, "smash", 2)[0] > 2.5 * _blow("sabre", {}, "heavy", 2)[0], "a mace works through plate")
	check(_blow("sabre", {"metal": 3}, "heavy", 0)[0] > _blow("sabre", {"metal": 4}, "heavy", 0)[0], "obsidian is keener than bone")
	check(_blow("sabre", {"metal": 3}, "heavy", 2)[1] < 0.1 and _blow("sabre", {"metal": 2}, "heavy", 2)[1] > 0.85, "obsidian shatters on plate, bronze does not")
	check(_blow("sabre", {}, "elbow", 2, false)[0] < 0.4 * _blow("sabre", {}, "elbow", 0, false)[0], "an elbow does little to plate")
	var x = _with()
	var bare: float = x.mass(x.foe)
	x.foe.build.armor = 2
	check(x.mass(x.foe) > bare + 20, "plate is weight")
	x = _with({}, Vector2(4, 0), Vector2(5, 0))
	check(x.cramped(x.you, "R arm", "heavy") and x._find(x.moves(x.you, x.foe), "heavy").cramped, "no room to swing along a wall")
	x = _with()
	check(not x.cramped(x.you, "R arm", "heavy"), "room in the open")
	x.you.gear["R arm"].whole = 0.01
	check(x._wear(x.you, "R arm", 5.0, 1.0).contains("snaps") and x.you.weap["R arm"] == "" and x.you.gear.is_empty(), "a worn blade breaks and is gone")
	var plain_rules = Duel.new()
	plain_rules.start()
	check(not plain_rules.you.gear["R arm"].has("whole"), "the original rules know nothing of wear")
	var c := Career.new_career()
	c.coins = 500
	var rack := Career.rack(c)
	check(rack.size() == 4 and rack == Career.rack(c), "the smith shows four pieces")
	check(Career.forge(c, rack[0]) and c.weapon == rack[0].w and c.make == rack[0].make and c.coins < 500, "a piece is bought and carried")
	var left: int = c.coins
	Career.purchase(c, 0)
	check(c.make.is_empty() and Career.forge(c, rack[0]) and c.coins == left, "an owned piece is free to take up again")
	check(Career.match_for(c).build.make == rack[0].make, "it reaches the ring")
	c.wins = 1
	check(Career.rack(c) != rack, "the rack changes")
	var store = Career.new()
	store.path = "user://test_arena.json"
	store.data = c
	store.save()
	var again = Career.new()
	again.path = store.path
	again.load_saved()
	check(again.data.make == c.make and again.data.pieces == c.pieces, "pieces survive saving")
	c.make = {"metal": 99}
	c.erase("pieces")
	store.save()
	again.load_saved()
	check(again.data.make == {} and again.data.pieces == [], "a damaged piece falls back to plain steel")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path))


## The picture must move the fighter who acted, and only by that action.
func _check_steps() -> void:
	var x = load("res://scripts/duel.gd").new()
	x.requested_seed = 7
	x.start()
	for way in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		for who in ["you", "foe"]:
			var a = x.you if who == "you" else x.foe
			var still := "foe" if who == "you" else "you"
			var her: Vector2 = Vector2(3, 3) + way
			x.feet = {"you": Vector2(3, 3) - way * int(way.y == 0), "foe": her - way * int(way.y != 0), "way": way}
			var from: Dictionary = x.feet.duplicate()
			x.d = int((from.foe - from.you).length()) - 1
			x.d += 1
			x._step(a, "back")
			check(x.feet[still] == from[still] and (x.feet.foe - x.feet.you) == way * x._apart(), who + " steps back alone")
			x.d -= 1
			x._step(a, "close")
			check(x.feet == from, who + " steps in alone")
			x._step(a, "evade")
			check(x.feet[still] == from[still] and x.feet.way.dot(way) == 0 and (x.feet.foe - x.feet.you) == x.feet.way * x._apart(), who + " circles")
	x.d = 1
	for to in [Vector2.UP, Vector2.DOWN]:
		x.feet = {"you": Vector2(1, 3), "foe": Vector2(3, 3), "way": Vector2.RIGHT}
		x.side = to
		x._step(x.you, "duck")
		check(x.feet.you == Vector2(3, 3) + to * 2, "you go around the way you chose")
	x.side = Vector2.ZERO
	for i in 600:
		x.d = i * 7 % 4
		x._step(x.you if i % 3 else x.foe, ["back", "evade", "close", "duck", "stool"][i % 5])
		var spots := [x.feet.you, x.feet.foe]
		if x.feet.foe - x.feet.you != x.feet.way * x._apart() or spots.any(func(p): return not Rect2(-2, 1, 11, 5).has_point(p) or p in [Vector2(0, 1), Vector2(6, 1)]):
			check(false, "feet stay on the floor at step %d: %s" % [i, x.feet])
			return
	check(true, "feet stay on the floor")


## Suggestions must be legal, varied, quiet about the rules, and use openings.
## Auto only reads the duel, always finds a legal move and does what it is told.
func _check_tactics() -> void:
	var x = Duel.new()
	var bad := []
	var done := {"adapt": 0, "arm": 0}
	var eyes := 0
	for n in 24:
		x.kit = ["sabre", "spear", "mace", "", "dagger", "hatchet"][n / 2 % 6]
		x.selection.weapon = ["sabre", "", "spear", "mace"][n / 6]
		x.requested_seed = n / 2 + 1
		x.start()
		var order := Tactics.new_order()
		order.style = Tactics.STYLES.keys()[n / 2 % 5]
		order.goal = done.keys()[n % 2]
		var mind := Tactics.new_mind()
		for j in 40:
			if x.finished():
				break
			var before := var_to_str([x.snapshot(), x._rng, mind])
			var plan := Tactics.think(x, order, mind)
			if var_to_str([x.snapshot(), x._rng, mind]) != before:
				bad.append("changed the duel")
			if plan.move.id not in x.moves(x.you, x.foe).map(func(m): return m.id):
				bad.append("illegal " + plan.move.id)
			var aim := {"style": order.style, "goal": "eyes", "focus": ""}
			var ways := Tactics.bumps(x, aim, mind)
			if var_to_str([x.snapshot(), x._rng, mind]) != before:
				bad.append("a bump changed the duel")
			var legal: Array = x.moves(x.you, x.foe).map(func(m): return m.id)
			for m in [ways.away, ways.around, ways.hold, ways.toward.move if ways.toward != null else null]:
				if m != null and (m.id not in legal or (m.site != "" and not m.site.ends_with("eye"))):
					bad.append("bad bump " + m.id)
			eyes += int(ways.toward != null and ways.toward.move.site != "")
			if plan.steps and plan.at >= plan.steps.size():
				bad.append("no such step in " + plan.title)
			mind = plan.mind
			x.play(plan.move)
		done[order.goal] += int(x.broken(x.foe, "R arm") or x.broken(x.foe, "L arm"))
	check(bad.is_empty(), "plans are legal and change nothing: " + str(bad))
	check(eyes > 50, "the eyes can be aimed at (%d)" % eyes)
	check(done.arm > done.adapt, "a goal changes the fight: " + str(done))
	for goal in Tactics.GOALS:
		check(Tactics.GOALS[goal][1].all(func(id): return Tactics.LINES.has(id)), "known lines for " + goal)


func _check_offers() -> void:
	var x = Duel.new()
	var bad := []
	for n in 6:
		x.kit = ["sabre", "spear", "mace", "", "dagger", "hatchet"][n]
		x.requested_seed = n + 1
		x.start()
		for j in 12:
			if x.finished():
				break
			var before := var_to_str([x.snapshot(), x._rng])
			var offers: Dictionary = Offers.choose(x, 4)
			if var_to_str([x.snapshot(), x._rng]) != before:
				bad.append("changed the duel")
			var legal: Array = x.moves(x.you, x.foe).map(func(m): return m.id)
			var kinds := {}
			for m in offers.moves:
				kinds[m.k] = true
				if m.id not in legal:
					bad.append("illegal " + m.id)
			if kinds.size() != offers.moves.size() or kinds.is_empty() or kinds.size() > 4:
				bad.append("repeats a kind")
			x.play(offers.moves[j % offers.moves.size()])
	check(bad.is_empty(), "suggestions are legal, varied and change nothing: " + str(bad))
	x.kit = "hatchet"
	x.requested_seed = 3
	x.start()
	x.foe.open = 0
	check(Offers.choose(x, 4).why.values().all(func(w): return not w.contains("off balance")), "no opening is claimed without one")
	x.foe.open = x.t + 90
	for style in Tactics.STYLES:
		for goal in Tactics.GOALS:
			var asked := {"style": style, "goal": goal, "focus": ""}
			var was := var_to_str([x.snapshot(), x._rng])
			var led: Dictionary = Offers.directed(x, 4, asked, Tactics.new_mind())
			var ids: Array = x.moves(x.you, x.foe).map(func(m): return m.id)
			check(led.moves.size() == 4 and led.moves.all(func(m): return m.id in ids) and var_to_str([x.snapshot(), x._rng]) == was, "four legal suggestions for " + style + ", " + goal)
	var offer: Dictionary = Offers.choose(x, 4)
	check(offer.why.get(offer.moves[0].id, "").contains("off balance") and x.t + offer.moves[0].w <= x.foe.open, "an opening comes first and lands in time")
