extends SceneTree
## Rule checks ported from the original tests.cjs, plus undo and save checks.
##   godot --headless --path . -s tests/rules_test.gd

const D = preload("res://scripts/data.gd")
const Duel = preload("res://scripts/duel.gd")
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
	var c := Career.new_career(0)
	check(c.coins == 20 and not Career.purchase(c, 8), "starting purse")
	check(Career.purchase(c, 1) and Career.purchase(c, 3) and c.coins == 8 and not Career.practice(c, 0), "owned gear is free to equip")
	Career.settle(c, Career.rival(c), false, "overcome by pain", 50)
	check(c.wins == 0 and c.coins == 14, "a loss pays six")
	var old: int = c.body[3]
	check(Career.practice(c, 0) and c.body[3] == old + 6 and c.coins == 4, "training")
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
	for section in [drills, grapples_and_injuries, reach, blood_and_standing, builds_and_defense, undo, career]:
		section.call()
	print("%d of %d rule checks passed" % [checks - failures, checks])
	quit(1 if failures else 0)
