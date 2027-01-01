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
	check(Career.practice(c, 0) and c.body[3] == old + Career.rating_adds(old) and c.coins == 14 and c.days == 2, "a day trains a rating and costs no silver")
	var before: int = c.skill.sabre
	check(Career.drill(c, "sabre") and Career.drill(c, "dagger") and c.skill.sabre == before + Career.day_adds(before) and c.skill.dagger == Career.day_adds(0), "a day trains a weapon")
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
	# "-- 1/4" runs the second of four parts, so parts can run side by side.
	var part := OS.get_cmdline_user_args()[0].split("/") if OS.get_cmdline_user_args() else PackedStringArray(["0", "1"])
	var sections := [road, scars_and_nerve, learning, _check_rivals, spears, squares, physics, blood_and_standing, drills, grapples_and_injuries, reach, builds_and_defense, undo, career, fencing, growth, strangeness]
	for i in sections.size():
		if i % int(part[1]) == int(part[0]):
			var began := Time.get_ticks_msec()
			sections[i].call()
			print("  %s %.1f s" % [sections[i].get_method(), (Time.get_ticks_msec() - began) / 1000.0])
	print("%d of %d rule checks passed" % [checks - failures, checks])
	quit(1 if failures else 0)


const SquareDuel = preload("res://scripts/square_duel.gd")
const Journey = preload("res://scripts/journey.gd")
const Tales = preload("res://scripts/tales.gd")
const Scars = preload("res://scripts/scars.gd")
const Nerve = preload("res://scripts/nerve.gd")


## Starts a run with these answers, at the first map.
func _life(n: int, picks: Array) -> Dictionary:
	var r := Journey.begin(n)
	for id in picks:
		Journey.answer(r, id)
	return r


func scars_and_nerve() -> void:
	var s := SquareDuel.new()
	var r := _life(11, ["hills", "mother", "ran", "best"])
	r.wounds = [{"site": "left knee", "kind": "bad", "shock": 8.0, "layers": {"ligament": "ruptured"}, "damage": {"bone": 6.0}, "days": 0, "cost": 2},
		{"site": "right eye", "kind": "bad", "shock": 4.0, "layers": {"eye": "damaged"}, "damage": {}, "days": 1, "cost": 2},
		{"site": "left little finger", "kind": "lost", "shock": 4.0, "layers": {"digit": "severed"}, "damage": {}, "days": 0, "cost": 2},
		{"site": "right thigh", "kind": "flesh", "shock": 4.0, "layers": {"skin": "split"}, "damage": {}, "days": 0, "cost": 1}]
	r.nerve = 50
	Journey.go(r, 0)
	r.option = {"fight": "foe"}
	Journey._meet(r, "foe")
	s.start("", Journey.match_for(r))
	check(s.you.nerve == 50 + Journey.WALK and s.sight(s.you) == 1 and s.you.tissue["left little finger"].lost, "nerve, a blind eye and a missing finger come into the fight: %s %d" % [s.you.nerve, s.sight(s.you)])
	check(not s.broken(s.you, "L leg") and s.ability(s.you, "L leg").drive < 100 and s.limp(s.you) != 1 and s.you.pain > 0, "a broken knee is bound: it works, weakly")
	check(s.stat(s.you, D.GRIP) < r.c.body[D.GRIP] - 50, "shaking hands hold less")
	check(Scars.after(s.you, s.you.build.wounds).size() == r.wounds.size() and Scars.after(s.you, s.you.build.wounds).all(func(w): return not w.get("fresh", false)), "old wounds do not count as new")
	s.injury(s.you, "ribs", 2.5, s._strike("smash", "left ribs", "mace"))
	var days: Array = r.wounds.map(func(w): return w.days)
	Journey.settle(r, true, "overcome by pain", 0, s.you)
	check(r.wounds.any(func(w): return w.site == "left ribs" and w.days == 0) and r.wounds.filter(func(w): return w.site == "left knee")[0].days == days[0], "new wounds join the old, which keep their age")

	# Mending, settling and setting badly.
	r.c.days = 3
	var knee: Dictionary = r.wounds.filter(func(w): return w.site == "left knee")[0]
	check(Journey.mend(r, knee) and r.c.days == 1 and knee not in r.wounds and not Journey.mend(r, {"kind": "bad", "cost": 2}), "mending takes days")
	r.nerve = 40
	check(Journey.calm(r) and r.nerve == 40 + Journey.CALM and r.c.days == 0 and not Journey.calm(r), "and so does settling")
	var eye: int = r.c.body[D.COORDINATION]
	Journey.rest(r, Scars.SETS)
	var left: Array = r.wounds.filter(func(w): return w.site == "right eye")
	check(left[0].kind == "set" and r.c.body[D.COORDINATION] == eye - Scars.PRICE and r.life[-1].contains("never healed right") and not r.wounds.any(func(w): return w.kind == "flesh"), "what nobody mends sets badly, and flesh heals alone")

	# A ruined weapon hand.
	r.wounds = D.ZONES["R hand"].slice(1).map(func(x): return {"site": x, "kind": "lost", "shock": 4.0, "layers": {"digit": "severed"}, "damage": {}, "days": 0, "cost": 2})
	r.c.hand = 0
	r.option = {"fight": "foe"}
	s.start("", Journey.match_for(r))
	check(s.you.weap["L arm"] == r.c.weapon and s.you.weap["R arm"] == "" and s.held(s.you, "L arm") != null, "without fingers, the weapon goes to the other hand")

	# The test. Each way it can go, and only once.
	var found := {}
	seed(4)
	for n in 60:
		s.start("", Career.match_for(Career.new_career()).merged({"seed": n * 77 + 5}, true))
		s.you.nerve = 1.0
		var before := s.snapshot()
		s.injury(s.you, "L arm", 1.2, s._strike("cut", "left forearm", "sabre"))
		Nerve.settle(s, [s.you, s.foe])
		if s.you.spirit == "":
			continue
		found[s.you.spirit] = true
		var list := s.moves(s.you, s.foe)
		if s.you.spirit == "reckless":
			check(not list.any(func(m): return m.k in ["guard", "parry", "shield"]), "the reckless cannot guard")
		check(not list.is_empty() and s.condition(s.you).contains(s.you.spirit), "a broken nerve is told, and leaves moves: " + s.you.spirit)
		s.you.nerve = 1.0
		var was: String = s.you.spirit
		s.injury(s.you, "R leg", 1.5, s._strike("cut", "right thigh", "sabre"))
		Nerve.settle(s, [s.you, s.foe])
		check(s.you.spirit == was and s.you.nerve >= 1, "nobody is tested twice")
		s.restore(before)
		check(s.you.spirit == "" and s.you.nerve == 1.0, "going back restores nerve")
	check(found.size() == Nerve.SPIRITS.size(), "nerve can go six ways: " + str(found.keys()))


func learning() -> void:
	# Ratings have no top, and cost more as they climb.
	var c := Career.create("Average", "sabre", [0, 0, 0, 0, 0, 0, 0, 0], {"sabre": 30})
	c.days = 200
	var steps := []
	while c.body[D.STRENGTH] < 130:
		var was: int = c.body[D.STRENGTH]
		check(Career.practice(c, 0), "no rating is ever finished")
		steps.append(c.body[D.STRENGTH] - was)
	check(steps[0] == 6 and steps[-1] == 1 and range(1, steps.size()).all(func(i): return steps[i] <= steps[i - 1]), "each step costs more")
	var x = _with({"sabre": 30})
	var reach := []
	for n in [50, 95, 130, 400]:
		x.you.build.body[D.CARDIO] = n
		reach.append(x.stat(x.you, D.CARDIO))
	check(reach[0] == 0 and reach[1] == 45 and reach[2] > 45 and reach[3] <= 75 and reach[3] > reach[2], "the very best get a little better: " + str(reach))

	# What is used is what grows, and better opponents teach more.
	var use := func(level: int, rival: int, hit: bool) -> float:
		var z = _with({"sabre": level})
		z.foe.build = {"body": D.PHYSIQUE.Average.duplicate(), "skill": {"sabre": rival}}
		z.foe.weap = {"R arm": "sabre", "L arm": ""}
		var cut = z._find(z.moves(z.you, z.foe), "cut")
		if hit:
			_land(z, cut)
		else:
			_whiff(z, cut)
		return z.you.taught.sabre
	check(use.call(30, 30, true) > use.call(30, 30, false) and use.call(30, 80, true) > use.call(30, 10, true), "a hit and a better opponent teach more")
	x.you.taught = {"sabre": 5.0, "grapple": 2.0, "mace": 0.3}
	var before: Dictionary = c.skill.duplicate()
	var learned := Career.learn(c, x.you)
	check(learned.size() == 2 and c.skill.sabre > before.sabre and c.skill.grapple > 0 and c.skill.mace == 0, "a fight teaches what was done in it")
	x.you.taught = {"sabre": 500.0}
	before = c.skill.duplicate()
	Career.learn(c, x.you)
	check(c.skill.sabre == before.sabre + Career.TAUGHT, "one fight can only teach so much")
	c.skill.sabre = 99
	Career.learn(c, x.you)
	check(c.skill.sabre == 100 and Career.learn(c, x.you).is_empty(), "skill stops at 100")
	check("Rising cut" in Career.Fencing.fresh({"sabre": 9}, {"sabre": 10}) and "Find the gap" not in Career.Fencing.fresh({"sabre": 20}, {"sabre": 40})
		and "Find the gap" in Career.Fencing.fresh({"sabre": 40, "dagger": 29}, {"sabre": 40, "dagger": 30}), "new attacks are announced, and some need two skills")

	# Every new attack.
	var ready := func(weapon: String, skill: Dictionary, gap := 1) -> Object:
		var z = _with(skill, Vector2(2, 3), Vector2(2 + gap, 3), weapon)
		z.foe.build = {"body": D.PHYSIQUE.Average.duplicate(), "skill": {}, "armor": 0}
		z.foe.weap = {"R arm": "sabre", "L arm": ""}
		z.foe.gear = {"R arm": Arms.make("sabre", {})}
		return z
	x = ready.call("sabre", {"sabre": 10})
	check(_form(x, "rising") == null, "a rising cut needs a miss")
	_whiff(x, x._find(x.moves(x.you, x.foe), "cut"))
	check(_form(x, "rising") != null, "a miss opens the rising cut")
	x = ready.call("sabre", {"sabre": 35})
	x.you.counter = {"kind": "parry", "number": 999, "limb": "R arm"}
	x.you.riposte = x.t + 50
	var m = _form(x, "trap")
	check(m != null and m.q == "R arm", "a parry opens the trap")
	_land(x, m)
	check(x.foe.weap["R arm"] == "" and x.entries_log[-1].text.contains("boot"), "the trapped weapon is let go")
	x = ready.call("sabre", {"sabre": 70})
	_swing_at_you(x)
	m = _form(x, "wrist")
	check(m != null and m.q == "R hand", "the hand that swings can be cut")
	_land(x, m)
	check(x.foe.act == null, "and the blow never comes")
	x = ready.call("sabre", {"sabre": 90})
	m = _form(x, "second")
	_whiff(x, m)
	check(x.you.next <= x.t + 4, "second intention is ready again at once")
	x = ready.call("sabre", {"sabre": 60, "dagger": 30})
	check(_form(x, "half") == null, "half-sword is for armor")
	x.foe.build.armor = 2
	x.foe.open = x.t + 50
	var half = _form(x, "half", "ribs")
	var gap_ = _form(x, "gap", "ribs")
	var plain = x.moves(x.you, x.foe).filter(func(y): return y.k == "cut" and y.q == "ribs" and not y.has("form"))[0]
	check(half.through > plain.through and gap_.through > half.through and x.phrase(x.you, half).contains("sabre"), "the point finds more gaps")
	x.you.build.skill.dagger = 29
	check(_form(x, "gap") == null, "finding the gap takes both blades")
	x = ready.call("dagger", {"dagger": 15}, 3)
	m = _form(x, "throw")
	check(m != null, "a dagger flies three squares")
	_land(x, m)
	check(x.foe.wounds.size() > 0 and x.you.weap.values() == ["", ""] and "dagger" in x.floor_items and x._gap(x.dropped[-1], x.spot(x.foe)) <= 1, "and lands beside them")
	x = ready.call("dagger", {"dagger": 10})
	m = _form(x, "pick")
	check(m.power > x._find(x.moves(x.you, x.foe), "stab").power, "an ice-pick stab is harder")
	_land(x, m)
	_swing_at_you(x)
	check(x._find(x.moves(x.you, x.foe), "parry") == null, "but cannot parry after")
	x = ready.call("dagger", {"dagger": 50})
	x.foe.counter = {"kind": "parry", "number": x.seq, "limb": "R arm"}
	_land(x, _form(x, "hidden"))
	check(x.foe.wounds.size() > 0, "a hidden blade gets past a parry")
	x = ready.call("dagger", {"dagger": 65})
	x.you.hold = {"p": "L arm", "q": "L arm", "extra": ""}
	x._sync()
	check(_form(x, "wound") == null, "no wound to work yet")
	x.foe.harm.ribs = 3.0
	check(_form(x, "wound", "ribs") != null, "a grip and a wound open it")


func road() -> void:
	# Hundreds of lives with random choices. None may get stuck or leave a name unfilled.
	var seen := {}
	var odd := {}
	var ring := SquareDuel.new()
	ring.start("")
	for n in 500:
		seed(n)
		var r := Journey.begin(n)
		var steps := 0
		while r.phase != "over" and steps < 150:
			steps += 1
			var words := []
			match r.phase:
				"open":
					Journey.answer(r, r.offers[r.picks.size()].pick_random())
				"road":
					var on := Journey.ahead(r)
					if on.size() < 2 and r.at < Journey.STOPS - 2:
						odd["only one path"] = true
					for j in on:
						words.append(Journey.title(r, r.map[r.at + 1][j]))
					Journey.go(r, on.pick_random())
					if r.event:
						seen[r.event] = true
						words += [Journey.say(r, Tales.EVENTS[r.event].text), Journey.say(r, Tales.EVENTS[r.event].hint)]
				"event", "close", "mark":
					var open := Journey.options(r).filter(func(x): return x.open)
					if open.is_empty():
						odd["no way on from " + r.event] = true
						break
					for x in open:
						words += [x.label] + x.notes
					Journey.choose(r, open.pick_random().option)
				"fight":
					var bout := Journey.match_for(r)
					if bout.enemy.weapon != bout.enemy.build.who.get("weapon", bout.enemy.weapon) or bout.enemy.name == r.cast.you.name:
						odd["a fight with the wrong person"] = true
					# Every third life gets hurt at random, so wounds and nerve travel too.
					var body = null
					if n % 3 == 0:
						ring.you = ring.new_fighter("You", r.c.weapon)
						ring.foe = ring.new_fighter("Foe", "")
						ring.equip(ring.you, 0, bout.build)
						for i in randi() % 4:
							ring.injury(ring.you, D.PARTS.pick_random(), randf() * 2.5, ring._strike(["cut", "smash", "stab"].pick_random(), "", "sabre"))
						ring.you.nerve = randf() * 100
						ring.you.spirit = ["", "", "frozen", "cold"].pick_random()
						body = ring.you
					Journey.settle(r, randf() < 0.75, ["overcome by pain", Journey.Rivals.SPARED, "unconscious from blood loss"].pick_random(), 0, body)
					if r.nerve < Journey.LEAST or r.nerve > 100 or r.wounds.any(func(w): return w.kind == "bad" and w.days >= Scars.SETS):
						odd["nerve or wounds out of range"] = true
				"after":
					if Journey.again(r):
						Journey.back_to_them(r)
					else:
						Journey.onward(r)
				"town":
					Journey.onward(r)
			words.append(r.after)
			for w in words + r.news + (r.life if r.phase == "over" else []):
				if "{" in w:
					odd[w] = true
			if r.c != null and (r.c.coins < 0 or r.c.body.slice(3).any(func(v): return v < 15)):
				odd["a value out of range"] = true
		if r.phase != "over" or (r.end == "fell") != (r.down == 2):
			odd["life %d ended wrong" % n] = true
	check(odd.is_empty(), "500 lives run to their end: " + str(odd.keys().slice(0, 4)))
	check(seen.size() == Tales.EVENTS.size(), "every event turns up: missing " + str(Tales.EVENTS.keys().filter(func(e): return not seen.has(e))))

	var r := _life(7, ["mine", "deserter", "ran", "save"])
	check(r.c.frame == "Powerful" and r.c.weapon == "spear" and r.c.skill.spear == 26 and r.c.body[D.CARDIO] == 38, "the answers make the fighter")
	check(str(_life(7, ["mine", "deserter", "ran", "save"])) == str(r), "the same seed and answers make the same road")
	check(r.cast.teacher.weapon == "spear" and Journey.met(r, "loved") and not Journey.met(r, "spared"), "the answers fill the cast")
	Journey.apply(r, {"fact": "sold"})
	check(not Journey.possible(r, "teacher") and not Journey.possible(r, "hunters") and Journey.possible(r, "betrayed"), "selling your teacher changes who comes")
	r.at = 3
	r.row = 0
	check(Journey._meet(r, "teacher", {"role": "teacher"}).weapon == "spear" and r.foe == r.cast.teacher.name, "your teacher fights the way they taught you")

	# Beaten once, and then for good.
	r = _life(8, ["house", "thief", "sold", "revenge"])
	Journey.go(r, 0)
	r.option = {"fight": "foe"}
	Journey._meet(r, "foe")
	var was: Array = r.c.body.duplicate()
	var coins: int = r.c.coins
	Journey.settle(r, false, "overcome by pain")
	var lower := range(3, 11).filter(func(k): return r.c.body[k] == was[k] - Journey.WORN)
	check(r.phase == "after" and lower.size() == 1 and r.c.coins == ceili(coins / 2.0) and r.late == 2, "left for dead with less")
	Journey.onward(r)
	r.phase = "fight"
	Journey.settle(r, false, "overcome by pain")
	check(r.phase == "over" and r.end == "fell", "nobody gets up twice")

	# Sparing someone brings them back, and knowing enough opens the other way in.
	r = _life(9, ["ferry", "smith", "oath", "best"])
	Journey.go(r, 0)
	r.option = {"fight": "foe"}
	var name_: String = Journey._meet(r, "foe").name
	Journey.settle(r, true, Journey.Rivals.SPARED)
	check(r.cast.spared.name == name_ and Journey.possible(r, "repaid"), "someone spared can turn up again")
	r.at = 6
	Journey.go(r, 0)
	check(Journey.options(r).map(func(x): return x.open) == [true, false], "the other way in is closed at first")
	r.clue = 2
	var quiet := Journey.options(r)
	r.foes.target.build.armor = 2
	Journey.choose(r, quiet[1].option)
	check(Journey.match_for(r).enemy.build.armor == 0 and r.phase == "fight", "knowing enough takes their armor away")
	Journey.settle(r, true, "overcome by pain")
	check(r.phase == "close", "beating them leaves one choice")
	Journey.choose(r, Journey.options(r)[0].option)
	check(r.phase == "over" and r.end == "done" and r.life.size() >= 6, "and then the life is written")
	r = _life(9, ["ferry", "smith", "oath", "best"])
	r.at = 7
	var early: int = Journey._meet(r, "target").step
	r.late = Journey.SLOW
	r.foes = {}
	check(Journey._meet(r, "target").step == early + 1, "lost days make the last opponent stronger")


## What is not a person, fighting blind, and what a fright leaves behind.
func strangeness() -> void:
	var meet := func(kind: String, weapon := "sabre") -> Object:
		var x = _facing_off(Vector2(3, 3), Vector2(4, 3), weapon)
		x.foe.build = {"body": D.PHYSIQUE.Average.duplicate(), "who": {"habit": "straight", "temper": "grim", "aim": "ribs", "whim": 0.2, "nerve": 0.0}}
		if kind != "":
			x.foe.build.who.kind = kind
		x.Nerve.begin(x.foe, x.foe.build)
		x._sync()
		return x
	# Nothing inside.
	var person = meet.call("")
	var x = meet.call("hollow")
	var blow: Dictionary = x._strike("smash", "left forearm", "mace")
	for y in [person, x]:
		y.fixed_rand = 0.5
		y.injury(y.foe, "L arm", 2.0, blow)
	check(x.foe.harm["L arm"] > person.foe.harm["L arm"] and x.foe.pain < person.foe.pain, "hollow: breaks more, hurts less")
	for y in [person, x]:
		for p in ["L arm", "L leg"]:
			y.injury(y.foe, p, 20.0, y._strike("cut", "left forearm" if p == "L arm" else "left knee", "sabre"))
		y.foe.pain = 0
		y.foe.blood = 100.0
		y.foe.blackout = ""
	check(x.out(x.foe) == "in pieces" and person.out(person.foe) == "", "two ruined limbs end it, and only for them")
	check(x.loss(x.foe) < person.loss(person.foe), "hollow things hardly bleed")
	# No eyes.
	x = meet.call("listener")
	x.facing.foe = Vector2.RIGHT
	check(x.beside(x.you) and not x.unseen(x.you), "a listener cannot be taken from behind")
	x.foe.blind = x.t + 90
	x._endure(x.foe)
	check(x.foe.blind == 0 and x.sight(x.foe) == 0, "nothing to blind")
	# Too many elbows.
	x = meet.call("jointed")
	person = meet.call("")
	for y in [person, x]:
		y.foe.hold = null
		y.you.hold = {"p": "R arm", "q": "L arm", "extra": ""}
		y._joint_injury(y.you, y.foe, {"k": "armbar", "p": "R arm", "q": "L arm", "power": 300, "c": 16, "site": "", "landed": "", "w": 20, "spend": 16, "base": 70, "use": 12, "group": "Grapple", "weapon": ""})
	check(x.ok(x.foe, "L arm") and person.foe.harm["L arm"] > x.foe.harm["L arm"] * 5, "a joint lock does nothing")
	# Up from the water.
	x = meet.call("drowned")
	person = meet.call("")
	x.foe.fat = 80.0
	x.foe.air = 20.0
	x._endure(x.foe)
	check(x.foe.fat <= 5 and x.foe.air == 100, "the drowned do not tire")
	var slow := func(y) -> int: return y.moves(y.foe, y.you).filter(func(m): return m.k == "cut" or m.k == "jab" or m.k == "smash")[0].w
	check(slow.call(x) > slow.call(person), "and they are slow")
	# No fear, no mercy.
	check(x.Nerve.about(x, x.foe) == "They feel no fear.", "says so")
	x.foe.nerve = 5.0
	x.injury(x.foe, "ribs", 6.0, x._strike("cut", "left ribs", "sabre"))
	x.Nerve.settle(x, [x.you, x.foe])
	check(x.foe.spirit == "" and x.foe.nerve == 5, "nothing to break")
	# In the dark.
	x = meet.call("listener")
	var chance := func(y, a) -> int: return y.moves(a, y.other(a)).filter(func(m): return m.q == "ribs" and m.group == "Strike" and not m.has("form"))[0].chance
	var lit := [chance.call(x, x.you), chance.call(x, x.foe)]
	x.dark = true
	x._memo = null
	check(chance.call(x, x.you) < lit[0] and chance.call(x, x.foe) == lit[1], "the dark is only hard on those who see")
	x.you.build = {"mind": {"open": 1}, "body": D.PHYSIQUE.Average.duplicate()}
	x.dark = false
	var before: int = chance.call(x, x.you)
	x.dark = true
	check(chance.call(x, x.you) == before, "someone who has opened hears well enough")
	# The choice, on the road.
	var r := _life(12, ["mine", "deserter", "ran", "truth"])
	check(r.cast.target.has("kind") and r.cast.target.weapon in Journey.Others.KINDS[r.cast.target.kind].with, "the one at the door is not a person")
	r.at = 7
	Journey._meet(r, "target", {"role": "target"})
	check(r.foes.target.build.who.kind == r.cast.target.kind and r.foes.target.build.armor >= 1, "and comes as what they are")
	r = _life(12, ["mine", "deserter", "ran", "truth"])
	r.at = 2
	r.map[3][0] = {"kind": "strange", "event": "seam", "went": false}
	Journey.go(r, 0)
	check(Journey.options(r).size() == 2, "the other tunnel stays hidden")
	var nerve: int = r.nerve
	Journey.choose(r, Journey.options(r)[0].option)
	check(r.nerve == nerve - Journey.DREAD and Journey.match_for(r).dark, "facing it costs nerve, and it is dark")
	Journey.settle(r, true, "overcome by pain")
	check(r.mark and not r.cast.has("grudge"), "it leaves a mark, and no grudge")
	Journey.onward(r)
	check(r.phase == "mark" and Journey.options(r).size() == 2, "harden or open")
	var other := r.duplicate(true)
	var body: Array = r.c.body.duplicate()
	Journey.choose(r, Journey.options(r)[0].option)
	Journey.choose(other, Journey.options(other)[1].option)
	check(r.hard == 1 and r.c.body[D.PAIN_TOLERANCE] == body[D.PAIN_TOLERANCE] + 5 and other.open == 1 and other.c.body[D.REFLEXES] == body[D.REFLEXES] + 5, "each changes the body its own way")
	check(Journey.sway(r, -10) == -8 and Journey.sway(r, 10) == 8 and Journey.sway(other, -10) == -12 and Journey.sway(other, 10) == 10, "and the nerve")
	Journey.onward(r)
	check(r.phase == "road", "then the road goes on")
	r.hard = Journey.NUMB
	r.phase = "close"
	check(Journey.options(r)[0].label == Tales.FORGOTTEN[0][0], "hardened too often, the reason is gone")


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


## Swings at nothing.
func _whiff(x, m) -> void:
	x.fixed_rand = (x._tries(x.foe, m)[0].find(0) + 0.5) / 100.0
	x.commit(x.you, m)
	x.resolve(x.you, x.foe)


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
			check(x.foe.wounds.is_empty() if far else roll > 0 or x.foe.wounds.size() > 0, "a followed blow can land " + str([to, roll]))
			check(text.contains("well out of reach") if far else text.contains("turn after them" if to == Vector2(3, 3) else "you follow"), "the log says how they moved " + str(to) + text)
			check(not x.solid(x.feet.you) and x.feet.you != x.feet.foe, "following ends on a free square")
	var y = _skilled("sabre", 50)
	y.feet = {"you": Vector2(4, 3), "foe": Vector2(5, 3), "way": Vector2.RIGHT}
	y.facing = {"you": Vector2.RIGHT, "foe": Vector2.LEFT}
	var before: int = cut.call(y).control
	y.commit(y.foe, y.moves(y.foe, y.you).filter(func(m): return m.has("to") and m.to == Vector2.RIGHT)[0])
	var known: Dictionary = cut.call(y)
	check(known.late == 30 and known.control == before - 30 and known.chance < known.control + 10, "a step on its way is counted in the odds %d %d" % [before, known.control])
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
		check(hits["R arm"].chance - hits["R hand"].chance >= 10 and hits.ribs.chance > hits["R arm"].chance, "a hand is harder than an arm at %d: %d %d" % [level, hits["R arm"].chance, hits["R hand"].chance])
		var eye: int = x.targeted(hits.head, "right eye").chance
		check(eye >= 1 and eye < hits.head.chance / 2, "an eye is a small mark: %d" % eye)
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


## Simulated bodies: standing, pushes, swings, throws, blood and breath.
func _skeletons() -> void:
	var x = _skilled("sabre", 30)
	var M = x.Motion
	var plain: Dictionary = M.ordinary()
	var make := func(d: Dictionary) -> Dictionary: return plain.merged(d, true)
	var weak: Dictionary = make.call({"s": [0.6, 0.6, 0.6, 0.6, 0.6], "wits": 0.28})
	var w = M.K.new()
	w.add(78, 0.3, plain.s, M.Stances.pose({"blade": 0.6}), 0.85, 0.16)
	w.run(960)
	check(not w.down(0) and absf(w.p[2].x) < 0.15, "a body stands for four seconds")
	var push := func(d: Dictionary, n: float) -> Dictionary: return M.knock(d, n, 1)
	check(push.call(plain, 36.0).steps == 0 and push.call(plain, 108.0).steps > 0, "a hard push takes steps to stop")
	check(push.call(weak, 108.0).down and not push.call(plain, 108.0).down, "a tired body falls where a fresh one steps")
	check(push.call(make.call({"kilos": 108.0}), 108.0).moved < push.call(plain, 108.0).moved, "weight is harder to move")
	var sabre = x.Arms.make("sabre", {})
	check(absf(M.ratio("cut", sabre, plain).force - 1) < 0.01, "the plain fighter is the measure")
	var arm := func(n: float) -> float: return M.ratio("heavy", sabre, make.call({"s": [1.0, n, n, 1.0, 1.0]})).force
	check(arm.call(0.6) < arm.call(1.0) and arm.call(1.0) < arm.call(1.3), "a stronger arm hits harder")
	check(M.give(plain, x.Arms.make("dagger", {}), 15) > M.give(plain, x.Arms.make("mace", {}), 15), "a light weapon is driven back further")
	check(M.throw("tackle", plain, make.call({"kilos": 108.0})).share < M.throw("tackle", plain, plain).share, "a heavy body is hard to tackle")
	var once: Dictionary = M._throws("hip", M._broad(plain), M._broad(plain), 0.0, 0.0)
	check(once == M.throw("hip", plain, plain), "the same throw always comes out the same")
	# An arm lifted to swing.
	var cut: Dictionary = x.moves(x.you, x.foe).filter(func(m): return m.k == "cut" and m.q == "ribs" and not m.has("form"))[0]
	x.foe.guard = 0
	var before: int = x._shares(x.foe, cut).get("ribs", 0)
	x.foe.act = {"k": "heavy", "p": "L arm", "at": x.t + 20, "group": "Strike", "q": "ribs", "base": 60}
	check(x.lifted(x.foe) == "^L arm" and x._shares(x.foe, cut).get("ribs", 0) > before, "a lifted arm bares the side")
	# Heart and lungs.
	x.foe.act = null
	x.foe.fat = 80.0
	x._breathe(x.foe, 200)
	check(x.foe.pulse > 120 and x.flow_of_blood(x.foe) > x.flow_of_blood(x.you), "effort raises the pulse and the bleeding")
	x.foe.tissue["left ribs"].layers["lung"] = "pierced"
	x.foe.tissue["right ribs"].layers["lung"] = "pierced"
	x._breathe(x.foe, 900)
	check(x.foe.air < 90 and x.body(x.foe).s[1] < x.body(x.you).s[1], "no breath, no strength")
	# The side view.
	for how in [["swing", "heavy", true], ["swing", "cut", false], ["shove", "shove", true], ["throw", "hip", true], ["throw", "trip", false]]:
		x._filmed(x.you, x.foe, how[0], {"k": how[1], "p": "R arm"}, how[2], 90.0)
		var film: Array = M.play(x.film)
		check(film.size() > 30 and film[0].size() == 32, "the side view plays: " + how[1])
	var s: Dictionary = x.snapshot()
	x.film = {}
	x.restore(s)
	check(x.film.k == "trip", "undo keeps the last exchange")


## Looking up one committed move gives the same answer as listing them all.
func _lookups() -> void:
	var bad := {}
	var seen := 0
	for n in 10:
		var x = _skilled(["sabre", "spear", "mace", "hatchet", "dagger"][n % 5], 100, Vector2(3 if n % 2 else 2, 3))
		for turn in 7:
			if x.finished():
				break
			for a in [x.you, x.foe]:
				var b = x.other(a)
				var all: Array = x.moves(a, b, true)
				for m in all:
					x._sought = ["back", "around", "close"] if m.has("to") else [m.k, m.get("plain", m.k), m.id.get_slice("|", 0)]
					if seen % 5 == 0:
						var found = null
						for y in x.moves(a, b, true):
							if y.id == m.id:
								found = y
								break
						var first = null
						for y in all:
							if y.id == m.id:
								first = y
								break
						if var_to_str(found) != var_to_str(first):
							bad[m.id] = true
					seen += 1
				x._sought = []
			var legal: Array = x.moves(x.you, x.foe)
			x.play(legal[(n * 7 + turn * 5) % legal.size()])
	check(bad.is_empty() and seen > 1000, "a move looked up alone matches the full list (%d): %s" % [seen, bad.keys().slice(0, 6)])


## Pace, weapon sides, stray blows, footing and wounds.
func _bodies() -> void:
	var x = _skilled("sabre", 30)
	var pick := func(k: String, q: String): return x.moves(x.you, x.foe).filter(func(m): return m.k == k and m.q == q and not m.has("form"))[0]
	check(x.pace(x.you) == Vector2.ZERO, "still at the start")
	x._shift(x.you, Vector2.RIGHT)
	check(x.pace(x.you, x.t + 25).x > 0.4 and x.pace(x.you, x.t + 60) == Vector2.ZERO, "pace runs out")
	check(x._momentum(x.foe, "cut") > 1.1, "pace adds force")
	var steps := {}
	for m in x.moves(x.you, x.foe):
		if m.has("to"):
			steps[m.to] = m
	check(steps[Vector2(-1, 0)].w > 14, "turning back is slow: %d" % steps[Vector2(-1, 0)].w)
	x.you.go = Vector2.ZERO
	# Weapon sides.
	x.you.line = {"p": "R arm", "at": -1, "t": x.t}
	check(pick.call("cut", "R arm").w < pick.call("cut", "L arm").w, "a cut flows on to the near side")
	x.foe.line = {"p": "R arm", "at": 1, "t": x.t}
	check(pick.call("cut", "L arm").side == 8 and pick.call("cut", "R arm").side == -6, "a weapon covers one side")
	x.t += 200
	check(x.lies(x.you, "R arm") == 0, "a weapon comes back to rest")
	x.t -= 200
	x.you.line = {}
	x._settle(x.you, pick.call("cut", "L leg"))
	check(x.you.line.at == -1, "a swing ends on the other side")
	# Weight against weapon.
	var swing := {"k": "smash", "p": "R arm", "power": 100}
	x.foe.weap["R arm"] = "mace"
	x.foe.gear["R arm"] = x.Arms.make("mace", {})
	var sabre: int = x.outweighed(x.you, "R arm", swing)
	x.you.gear["R arm"] = x.Arms.make("dagger", {})
	check(x.outweighed(x.you, "R arm", swing) > sabre and sabre > 0, "a dagger stops a mace worse than a sabre does")
	# Throws, shoves and size.
	var force: float = x.shove_force(x.you, x.foe, 100)
	x._shift(x.foe, Vector2.RIGHT)
	check(x.shove_force(x.you, x.foe, 100) > force, "push someone the way they are going")
	x.foe.harm["R leg"] = 8.0
	check(x.limp(x.foe) == 1 and x.steady(x.foe) < x.steady(x.you), "a bad leg is easier to move")
	# Ground.
	var y = _skilled("sabre", 30, Vector2(5, 3))
	y.foe.marks.append({"x": 3.0, "y": 3.0, "size": 2.0})
	var wet: Dictionary = y.moves(y.you, y.foe).filter(func(m): return m.get("to") == Vector2.RIGHT)[0]
	check(y.slick(Vector2(3, 3)) and wet.chance < 100 and wet.under == "blood", "blood is slippery")
	y._now = wet
	y._shift(y.you, Vector2(2, 0))
	y._slip(y.you)
	check(y.you.down and y.feet.you == Vector2(3, 3), "running through it puts you down")
	# Misses.
	var z = _skilled("sabre", 30)
	z._shift(z.you, Vector2(2, 0))
	var from: Vector2 = z.feet.you
	z.fixed_rand = 0.99
	z._now = z.moves(z.you, z.foe).filter(func(m): return m.k == "heavy")[0]
	z._swung = "R arm"
	z._missed(z.you, z.foe, "heavy")
	check(z.feet.you != from and z.vacant(from) and z.feet.you != z.feet.foe, "a charge that misses carries on past")
	# Eyes.
	z.feet = {"you": Vector2(3, 4), "foe": Vector2(4, 3), "way": Vector2.RIGHT}
	z.facing.foe = Vector2.LEFT
	check(not z.unseen(z.you), "in front and seen")
	z.foe.brow = -1
	check(z.unseen(z.you), "in front but on the blind side")
	z._landed(z.foe, z.you, {"k": "rest", "p": "", "q": ""})
	check(z.foe.brow == 0, "resting clears it")
	z.stool = false
	z._splinter(z.foe)
	check(z.floor_items[-1] == "stool leg" and z.loose[-1] != null and z.dropped.size() == z.floor_items.size(), "a broken stool leaves a leg")
	z.you.weap["R arm"] = "stool leg"
	z.you.gear["R arm"] = z.loose[-1]
	z._sync()
	check(z.moves(z.you, z.foe).any(func(m): return m.k == "smash" and "stool leg" in z.phrase(z.you, m)), "and it can be swung")
	var saved: Dictionary = z.snapshot()
	z._shift(z.you, Vector2(1, 0))
	z.restore(saved)
	check(z.you.get("go", Vector2.ZERO) == saved.you.get("go", Vector2.ZERO), "going back restores pace")


## A stronger hand, and a much worse one.
func _hands() -> void:
	var worst := {}
	for hand in [0, 1]:
		var x = SquareDuel.new()
		x.selection.weapon = "sabre"
		x.specs[0] = {"body": D.PHYSIQUE.Average.duplicate(), "level": 2, "hand": hand, "shield": 1}
		x.start()
		var arm: String = ["R arm", "L arm"][hand]
		var other: String = ["L arm", "R arm"][hand]
		check(x.main_arm(x.you) == arm and x.you.weap[arm] == "sabre" and x.you.weap[other] == "" and x.you.gear.get(arm) != null, "the weapon starts in the strong hand")
		check(x._occupied(x.you, x.foe, other) and not x._occupied(x.you, x.foe, arm), "the shield is on the other arm")
		x.you.shield = 0
		x.feet = {"you": Vector2(2, 3), "foe": Vector2(3, 3), "way": Vector2.RIGHT}
		x.foe.act = null
		x.foe.next = x.t + 300
		x._sync()
		var cut := func(): return x.moves(x.you, x.foe).filter(func(m): return m.k == "cut" and m.q == "ribs" and not m.has("form"))[0]
		var good: Dictionary = cut.call()
		var forms: int = x.moves(x.you, x.foe).filter(func(m): return m.has("form")).size()
		x.you.weap = {arm: "", other: "sabre"}
		x.you.gear = {other: x.you.gear[arm]}
		var bad: Dictionary = cut.call()
		check(bad.control <= good.control - 18 and bad.chance < good.chance and bad.w > good.w * 1.25 and bad.power < good.power * 0.8 and bad.off and not good.get("off", false),
			"the weaker hand is much worse: %d %d, %d %d, %d %d" % [good.chance, bad.chance, good.w, bad.w, good.power, bad.power])
		check(x.moves(x.you, x.foe).filter(func(m): return m.has("form")).size() < forms, "and knows fewer attacks")
		worst[hand] = [good.chance, good.w, bad.chance, bad.w]
	check(worst[0] == worst[1], "left and right-handed fighters are equals: %s" % [worst])
	var c := Career.create("Average", "mace", [], {}, 1)
	check(Career.match_for(c).build.hand == 1, "a career remembers the hand")


## One budget of energy, and muscles that tire apart from the body.
func _energy() -> void:
	for w in ["sabre", "mace", "dagger", "hatchet", "spear", ""]:
		var x = _skilled(w, 100, Vector2(4, 3) if w == "spear" else Vector2(3, 3))
		x.you.gear = {"R arm": x.Arms.make(w, {"bulk": 2, "balance": 2})}
		for m in x.moves(x.you, x.foe):
			if m.group == "Strike" and m.k not in ["feint", "bite", "plant"]:
				check(x.blow(m) <= x.work(m) * 0.95, "no blow carries more than went in: %s %d of %d" % [m.id, x.blow(m), x.work(m)])
	var y = _skilled("sabre", 30)
	var cut := func(): return y.moves(y.you, y.foe).filter(func(m): return m.k == "cut" and m.q == "ribs" and not m.has("form"))[0]
	var fresh: Dictionary = cut.call()
	y._tire(y.you, fresh)
	check(y.you.load.ribs > 0 and y.you.load["L leg"] > 0 and y.you.load["R arm"] == 0, "a swing tires more than the arm")
	y.you.load.ribs = 90.0
	y.you.load["R leg"] = 90.0
	y.you.load["L leg"] = 90.0
	var spent: Dictionary = cut.call()
	check(spent.power < fresh.power * 0.85 and spent.w > fresh.w and y.you.fat == 0, "spent legs and torso weaken a swing from a fresh arm: %d %d" % [fresh.power, spent.power])
	check("joules" in y.effort_text(spent) and "Torso" in y.effort_text(spent), "the card says where the effort goes")
	y._landed(y.you, y.foe, {"k": "rest", "p": "", "q": ""})
	check(y.you.load.ribs == 50, "rest helps the torso")
	var sabre: Dictionary = y.Arms.make("sabre", {})
	check(y.impulse(80, y.Arms.make("mace", {})) > y.impulse(80, sabre) and y.impulse(80, sabre) > y.impulse(80, y.Arms.make("dagger", {})), "heavy heads are harder to stop")


## Blows travel, and land on what is in the way as often as the card says.
func _paths() -> void:
	var W = load("res://scripts/swings.gd")
	for q in load("res://scripts/data.gd").PARTS:
		for x in load("res://scripts/data.gd").ZONES[q]:
			for guard in ["", "R arm", "L arm"]:
				var i: int = W.at(W.body(guard, 0), W.mark(x, guard))
				check(i > 0, "%s can be reached" % x)
				if guard == "":
					check(W.site(i) == x, "%s is where it is aimed at, not %s" % [x, W.site(i) if i else "air"])
	var x = _skilled("sabre", 40)
	var cut := func(q): return x.moves(x.you, x.foe).filter(func(m): return m.k == "cut" and m.q == q and not m.has("form"))[0]
	var plain: Dictionary = cut.call("ribs")
	var landed := {}
	for i in 100:
		var y = _skilled("sabre", 40)
		y.fixed_rand = (i + 0.5) / 100
		y.commit(y.you, y.moves(y.you, y.foe).filter(func(m): return m.id == plain.id)[0])
		y.resolve(y.you, y.foe)
		var at: String = y.foe.wounds[0].site if y.foe.wounds else ""
		var part: String = ""
		for q in y.foe.harm:
			if at != "" and at in load("res://scripts/data.gd").ZONES[q]:
				part = q
		landed[part] = landed.get(part, 0) + 1
	check(landed.get("ribs", 0) == plain.chance, "the card tells the truth: %d of 100 at %d%%" % [landed.get("ribs", 0), plain.chance])
	var others: Array = x.elsewhere(plain)
	check(others.size() > 0 and others.all(func(o): return landed.get({"head": "head", "torso": "ribs", "right arm": "R arm", "left arm": "L arm", "right hand": "R hand", "left hand": "L hand", "right leg": "R leg", "left leg": "L leg"}[o[0]], 0) == o[1]), "and about where else it lands %s %s" % [others, landed])
	var open: int = cut.call("head").chance
	x.foe.guard_arm = "L arm"
	x.foe.guard = x.t + 90
	var barred: Dictionary = cut.call("head")
	check(barred.chance < open and x.elsewhere(barred).any(func(o): return o[0] in ["left arm", "left hand"] and o[1] > 10), "a raised arm takes the cut %d %d" % [open, barred.chance])


## Falls and locks come out of weight and leverage.
func _weight() -> void:
	var x = _skilled("", 100)
	x.you.hold = {"p": "R arm", "q": "R arm", "extra": ""}
	x._sync()
	var hip := {"k": "hip", "p": "R arm", "q": "", "power": 100, "c": 20}
	var light: float = x.plunge(x.you, x.foe, hip)
	x.foe.build = {"body": load("res://scripts/data.gd").PHYSIQUE.Average.duplicate(), "armor": 2}
	check(x.plunge(x.you, x.foe, hip) > light * 1.2, "armor falls hard")
	hip.k = "trip"
	check(x.plunge(x.you, x.foe, hip) < light, "a trip is a shorter drop than a hip throw")
	var lock := {"k": "armbar", "p": "R arm", "q": "R arm", "power": 100, "c": 16}
	var fresh: float = x.leverage(x.foe, lock)
	x.foe.load["R arm"] = 90.0
	check(x.leverage(x.foe, lock) > fresh * 1.2, "a tired arm resists a lock less")


## Every drill can be finished on squares, and a second opponent walks and strikes.
func _drills() -> void:
	for mode in ["disarm", "throws", "arms", "legs", "hand", "rush", "inside", "blood"]:
		var x = SquareDuel.new()
		x.start(mode)
		check(x.apart() == {"rush": 3, "inside": 2, "disarm": 2}.get(mode, 1) or x.locked(), "%s starts at its range: %d" % [mode, x.apart()])
		var steps: int = x.lesson_steps().size()
		for i in maxi(1, steps):
			if mode == "blood":
				break
			x.fixed_rand = 0.0
			# Only the lesson is on trial here, so they stand still for it.
			if mode not in ["rush", "inside"]:
				x.foe.act = null
				x.foe.next = x.t + 300
			var m = x.hint()
			check(m != null, "%s has a hint at step %d on squares" % [mode, i])
			if m == null:
				break
			x.play(m)
	var crowd := [0, 0, 0]
	for i in 6:
		var x = SquareDuel.new()
		x.ambush = true
		x.requested_seed = 50 + i
		x.start()
		check(x.flank.name == "Mara" and x.feet.flank != x.feet.foe, "Mara has a square of her own")
		for j in 60:
			if x.finished():
				break
			var turn = x._find(x.moves(x.you, x.foe), "pivot")
			if turn != null and j % 4 == 3:
				var was: Vector2 = x.feet.flank
				x.commit(x.you, turn)
				x.t = x.you.act.at
				x.resolve(x.you, x.foe)
				check(x.feet.foe == was and x.facing.you == (was - x.feet.you).sign(), "turning faces the one who stood there")
				crowd[1] += 1
				x.advance()
			else:
				x.play(x.automate(x.you, x.foe))
			if x.flank != null:
				check(x.feet.flank != x.feet.you and x.feet.flank != x.feet.foe and not x.solid(x.feet.flank), "no two share a square")
		crowd[0] += x.entries_log.filter(func(e): return e.move.contains("attacks you from")).size()
		crowd[2] += int(x.out(x.you) != "")
	check(crowd[0] > 5 and crowd[1] > 0, "the second opponent takes part %s" % [crowd])


func fencing() -> void:
	_drills()
	_paths()
	_weight()
	_energy()
	_hands()
	_skeletons()
	_lookups()
	_bodies()
	_small()
	_moving()
	var plain := func(x): return x.moves(x.you, x.foe).filter(func(m): return m.k == "cut" and m.q == "ribs" and not m.has("form"))[0]
	var green: Dictionary = plain.call(_skilled("sabre", 0))
	var able: Dictionary = plain.call(_skilled("sabre", 100))
	check(able.control == mini(95, green.control + 20) and able.chance > green.chance and able.w == roundi(green.w * 0.75) and able.power == roundi(green.power * 1.25), "skill adds accuracy, speed and force")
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
		check(r.build.skill[r.weapon] >= Career.Rivals.SKILL[n], "opponents get better")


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
	var x = SquareDuel.new()
	var bad := []
	for n in 6:
		x.kit = ["sabre", "spear", "mace", "", "dagger", "hatchet"][n]
		x.requested_seed = n + 1
		x.start()
		for j in 12:
			if x.finished():
				break
			# Listing moves clears a flank that has run out.
			x.moves(x.you, x.foe)
			var before := var_to_str([x.snapshot(), x._rng])
			var offers: Dictionary = Offers.directed(x, 4, Tactics.new_order(), Tactics.new_mind())
			if var_to_str([x.snapshot(), x._rng]) != before:
				bad.append("changed the duel")
			var legal: Array = x.moves(x.you, x.foe).map(func(m): return m.id)
			var kinds := {}
			for m in offers.moves:
				kinds[m.k + m.get("form", "")] = true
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
	check(Offers.directed(x, 4, Tactics.new_order(), Tactics.new_mind()).why.values().all(func(w): return not w.contains("off balance")), "no opening is claimed without one")
	x.foe.open = x.t + 90
	for style in Tactics.STYLES:
		for goal in [""] + D.PARTS:
			var asked := {"style": style, "goal": "adapt", "focus": "", "part": goal}
			var was := var_to_str([x.snapshot(), x._rng])
			var led: Dictionary = Offers.directed(x, 4, asked, Tactics.new_mind())
			var ids: Array = x.moves(x.you, x.foe).map(func(m): return m.id)
			check(led.moves.size() in range(1, 5) and not led.moves.any(Offers.walks) and led.moves.all(func(m): return m.id in ids) and var_to_str([x.snapshot(), x._rng]) == was, "one to four legal suggestions and no steps for " + style + ", " + goal)
	_check_styles()
	x = _facing_off(Vector2(2, 3), Vector2(3, 3))
	x.foe.open = x.t + 90
	var offer: Dictionary = Offers.directed(x, 4, Tactics.new_order(), Tactics.new_mind())
	check(offer.moves.any(func(m): return offer.why.get(m.id, "").contains("off balance") and x.t + m.w <= maxi(x.foe.open, x.foe.next)), "an opening is offered with its reason and lands in time")
	x = _facing_off(Vector2(1, 3), Vector2(5, 3))
	x.foe.act = null
	offer = Offers.directed(x, 4, Tactics.new_order(), Tactics.new_mind())
	check(not offer.moves.any(func(m): return m.k in Offers.SHED or m.has("to")) and offer.moves.size() <= 3, "few cards from across the ring, and none is a step")
	x = _facing_off(Vector2(2, 3), Vector2(3, 3))
	offer = Offers.directed(x, 4, Tactics.new_order(), Tactics.new_mind())
	check(offer.moves.size() == 4 and offer.moves.all(func(m): return Offers._sound(x, m)) and offer.moves.any(func(m): return m.group == "Strike"), "face to face, every card does something")


## Styles offer their own kinds of move, and a chosen part is what the cards go for.
func _check_styles() -> void:
	var x = _facing_off(Vector2(2, 3), Vector2(3, 3))
	x.foe.act = null
	var ask := func(style: String, part: String) -> Dictionary: return Offers.directed(x, 4, {"style": style, "goal": "adapt", "focus": "", "part": part}, Tactics.new_mind())
	var shown := {}
	for style in Offers.WAYS:
		shown[style] = ask.call(style, "").moves
		check(shown[style].filter(func(m): return Offers.fit(x, m, style) > 0).size() >= 2, style + " offers its own moves")
	check(shown.Press.all(func(m): return not shown.Grapple.any(func(n): return n.id == m.id)), "Press and Grapple share nothing")
	for style in Tactics.STYLES:
		for part in D.PARTS:
			var led: Dictionary = ask.call(style, part)
			check(led.missing or led.moves.all(func(m): return Offers.concerns(x, m, part)), "%s keeps to the %s" % [style, part])
	check(D.PARTS.any(func(q): return ask.call("Dirty", q).moves.any(func(m): return m.site in Offers.SPOTS.Dirty)), "Dirty picks exact spots")


## An arena bout against someone with these traits, with the fighters where the test wants them.
func _against(traits: Dictionary, weapon := "sabre", gap := 1):
	var c := Career.new_career()
	c.seed = 4
	c.wins = 5
	var x = SquareDuel.new()
	var bout := Career.match_for(c)
	bout.seed = 5
	bout.enemy.weapon = weapon
	bout.enemy.build.make = {}
	bout.enemy.build.armor = 0
	bout.enemy.build.shield = int(traits.get("habit", "") == "cover")
	bout.enemy.build.skill = {weapon: 60, "grapple": 30}
	bout.enemy.build.who = {"habit": "chase", "temper": "grim", "aim": "head", "whim": 0.2, "nerve": 0.0}
	bout.enemy.build.who.merge(traits, true)
	x.start("", bout)
	x.feet.you = Vector2(4 - gap, 3)
	x.feet.foe = Vector2(4, 3)
	for a in [x.you, x.foe]:
		a.act = null
		a.next = x.t
	x.wits = Tactics.new_mind()
	x._sync()
	return x


## You with a spear at this skill, facing an armed opponent on open ground.
func _with_spear(level: int, gap: int):
	var x = _against({}, "sabre", gap)
	x.you.weap = {"R arm": "", "L arm": ""}
	x.you.weap[x.main_arm(x.you)] = "spear"
	x.you.build.skill = {"spear": level, "grapple": 10}
	x.feet.you = Vector2(3, 6)
	x.feet.foe = Vector2(3 + gap, 6)
	x.facing.you = Vector2(1, 0)
	x.facing.foe = Vector2(-1, 0)
	x._sync()
	return x


func _foe_step(x, v: Vector2):
	return x.moves(x.foe, x.you).filter(func(m): return m.has("to") and m.to == v)[0]


func spears() -> void:
	var held := 0
	var met := 0
	for n in 40:
		# Any step into reach sets off the brace, and a hit stops the step.
		var x = _with_spear(80, 3)
		x.commit(x.you, x._find(x.moves(x.you, x.foe), "plant"))
		x.t = x.you.act.ready
		x.fight_seed = n
		x.seq += n
		x.commit(x.foe, _foe_step(x, Vector2(-1, 0)))
		var before: float = x.foe.harm.ribs
		x.t = x.foe.act.at
		x.resolve(x.foe, x.you)
		met += int(x.you.act == null)
		if x.foe.harm.ribs > before:
			held += int(x.apart() == 3)
			check(x.apart() == 3 and x.foe.act == null, "a braced spear that hits stops the step")
	check(met == 40, "coming into reach always sets off the brace")
	check(held >= 15, "a practiced brace usually lands")
	var x = _with_spear(80, 3)
	x.commit(x.you, x._find(x.moves(x.you, x.foe), "plant"))
	x.t = x.you.act.ready
	x.commit(x.foe, _foe_step(x, Vector2(0, -1)))
	x.resolve(x.foe, x.you)
	check(x.you.act != null, "a step that comes no closer does not set off the brace")
	x.t = x.you.act.expires
	x.resolve(x.you, x.foe)
	check(x.entries_log[-1].text.contains("No one steps"), "an unmet brace runs out")
	# Regaining distance is learned.
	var ways := func(g): return [g.moves(g.you, g.foe).any(func(m): return m.get("shaft", false)), g.moves(g.you, g.foe).any(func(m): return m.get("point", false))]
	check(ways.call(_with_spear(0, 1)) == [false, false], "no spear tricks without training")
	check(ways.call(_with_spear(10, 1)) == [true, false], "push off opens at 10")
	check(ways.call(_with_spear(20, 1)) == [true, true], "back behind the point opens at 20")
	x = _with_spear(60, 1)
	x.commit(x.you, x.moves(x.you, x.foe).filter(func(m): return m.get("point", false) and m.to == Vector2(-1, 0))[0])
	x.t = x.you.act.at
	x.resolve(x.you, x.foe)
	check(x.apart() == 2 and x.you.act != null and x.you.act.k == "plant", "stepping back behind the point ends braced")
	# A step still happens when the other fighter has circled in the meantime.
	x = _with_spear(0, 1)
	x.commit(x.you, x.moves(x.you, x.foe).filter(func(m): return m.has("to") and m.to == Vector2(-1, 0))[0])
	x.feet.foe = Vector2(3, 7)
	x._sync()
	x.resolve(x.you, x.foe)
	check(x.feet.you == Vector2(2, 6), "a step goes ahead when the other fighter has circled")


func _check_rivals() -> void:
	var Rivals = Career.Rivals
	for id in Rivals.HABITS:
		check(Tactics.STYLES.has(Rivals.HABITS[id].style), "sound habit: " + id)
	for id in Rivals.AIMS:
		check(Rivals.AIMS[id].taste.keys().all(func(x): return Tactics.LINES.has(x)), "sound target: " + id)
	# Who comes to the ring.
	var seen := {}
	var odd := []
	for career_ in 60:
		var line := range(12).map(func(n): return Rivals.generate(career_, n))
		if var_to_str(line[7]) != var_to_str(Rivals.generate(career_, 7)):
			odd.append("not the same twice")
		if line.map(func(r): return r.name).any(func(n): return line.filter(func(r): return r.name == n).size() > 1):
			odd.append("a name returns")
		for n in 12:
			var r: Dictionary = line[n]
			seen[r.habit] = true
			seen[r.temper] = true
			seen[r.aim] = true
			seen["with " + r.weapon] = true
			if n and (r.weapon == line[n - 1].weapon or r.habit == line[n - 1].habit):
				odd.append("two alike in a row")
			if r.habit == "cover" and not r.shield or r.temper in ["liar", "proud"] and r.weapon == "" or r.habit == "feints" and r.skill[r.weapon] < 30:
				odd.append("a trait that cannot work: " + r.habit + " " + r.temper)
			if r.body.any(func(v): return v < 13) or r.skill.values().any(func(v): return v > 100) or not Rivals.known(r.character).all(func(t): return t != ""):
				odd.append("bad numbers")
			if n >= 7 and (r.armor != 2 or Rivals.TEMPERS[r.temper].yields < 2 and r.temper != "proud"):
				odd.append("a soft champion")
	check(odd.is_empty(), "opponents make sense: " + str(odd.slice(0, 5)))
	check(seen.size() == Rivals.HABITS.size() + Rivals.TEMPERS.size() + Rivals.AIMS.size() + 6, "every trait and weapon turns up (%d)" % seen.size())
	check(Rivals.generate(1, 3).name != Rivals.generate(2, 3).name or Rivals.generate(1, 4).name != Rivals.generate(2, 4).name, "careers differ")

	# Each habit shows far more often than not.
	var often := func(habit: String, weapon: String, gap: int, ready: Callable, shown: Callable) -> int:
		var count := 0
		for i in 40:
			var x = _against({"habit": habit}, weapon, gap)
			x._rng = i * 7919 + 1
			ready.call(x)
			count += int(shown.call(x, x.automate(x.foe, x.you)))
		return count
	var wound := func(x): x.injury(x.foe, "L leg", 1.2, x._strike("cut", "left thigh", "sabre"))
	check(often.call("chase", "mace", 2, func(x): x.you.recent = ["back"], func(_x, m): return m.k in ["rush", "close"]) >= 30, "some chase")
	check(often.call("again", "hatchet", 1, func(x): x.wits.missed = true, func(_x, m): return m.group == "Strike") >= 28, "some swing again after a miss")
	check(often.call("cover", "sabre", 1, wound, func(_x, m): return m.k in ["shield", "guard"]) >= 28, "some cover up after a wound")
	check(often.call("slip", "dagger", 1, func(x): x.foe.recent = ["stab"], func(_x, m): return m.k == "back") >= 28, "some slip away after a stab")
	check(often.call("straight", "", 3, func(_x): pass, func(_x, m): return m.k == "close") >= 30, "some walk straight in")
	check(often.call("wait", "sabre", 1, func(_x): pass, func(_x, m): return m.k == "guard") >= 28, "some wait behind a guard")
	check(often.call("retreat", "spear", 1, func(_x): pass, func(_x, m): return m.k == "back") >= 28, "some back away")
	check(often.call("feints", "spear", 2, func(_x): pass, func(_x, m): return m.k == "feint") >= 28, "some threaten first")
	check(often.call("feints", "spear", 2, func(x): x.wits.beat = 2, func(_x, m): return m.group == "Strike" and m.k != "feint") >= 28, "then strike")
	check(often.call("grudge", "sabre", 1, wound, func(_x, m): return m.group == "Strike" and m.q == "L leg") >= 28, "some pay back a wound in kind")
	check(often.call("dust", "mace", 1, func(_x): pass, func(_x, m): return m.k == "ash") >= 28, "some start with ash")
	check(often.call("breath", "mace", 1, func(x): x.wits.missed = true, func(_x, m): return m.k == "rest") >= 28, "some rest after a miss")

	# Giving up.
	var x = _against({"temper": "early"})
	x.foe.pain = 60
	check(x.automate(x.foe, x.you).k == "yield", "some yield when badly hurt")
	x.commit(x.foe, {"k": "yield", "lie": false})
	check(x.plea() != "" and x.foe.next > x.t and x._find(x.moves(x.you, x.foe), "accept") != null, "a surrender waits for an answer")
	var offer: Dictionary = Offers.directed(x, 4, Tactics.new_order(), Tactics.new_mind())
	check(offer.moves[0].k == "accept" and offer.moves.size() > 1 and offer.moves[1].k != "accept", "accepting leads the suggestions")
	var was: Dictionary = x.snapshot()
	x.play(offer.moves[0])
	check(x.finished() and x.out(x.foe) == Rivals.SPARED and x.out(x.you) == "", "accepting ends the bout as a win")
	x.restore(was)
	check(not x.finished() and x.plea() != "", "undo brings the plea back")
	x.play(x._find(x.moves(x.you, x.foe), "rest"))
	if x.wits.has("plea"):
		x.play(x._find(x.moves(x.you, x.foe), "rest"))
	check(x.plea() == "" and x.wits.refused and x.foe.pain < 60, "no answer is a refusal")
	check(x._find(x.moves(x.you, x.foe), "accept") == null and x.automate(x.foe, x.you).k != "yield", "nobody yields twice")
	x = _against({"temper": "early"})
	x.foe.pain = 60
	x.commit(x.foe, {"k": "yield", "lie": false})
	x.commit(x.you, x.moves(x.you, x.foe).filter(func(m): return m.group == "Strike")[0])
	check(x.wits.get("refused", false) and x.plea() == "", "attacking refuses")

	x = _against({"temper": "liar"}, "dagger")
	x.foe.pain = 35
	var trick: Dictionary = x.automate(x.foe, x.you)
	check(trick.k == "yield" and trick.lie, "a liar lies first")
	x.commit(x.foe, trick)
	check(x.plea().contains("still in their hand"), "the weapon in hand gives the lie away")
	was = x.snapshot()
	x.play(x._find(x.moves(x.you, x.foe), "accept"))
	check(x.out(x.foe) != Rivals.SPARED and x.plea() == "" and not x.wits.get("refused", false), "believing it does not end the bout")
	x.restore(was)
	x.commit(x.you, x.moves(x.you, x.foe).filter(func(m): return m.group == "Strike")[0])
	check(x.foe.next == x.t + 35 and not x.wits.get("refused", false), "seeing through it catches them flat")
	x = _against({"temper": "proud"})
	x.foe.pain = 60
	check(x.automate(x.foe, x.you).k != "yield", "the proud will not yield armed")
	x.foe.weap = {"R arm": "", "L arm": ""}
	check(x.automate(x.foe, x.you).k == "yield", "but does without a weapon")
	for id in ["wild", "cold", "grim"]:
		x = _against({"temper": id})
		x.foe.pain = 95
		check(x.automate(x.foe, x.you).k != "yield", id + " never yields")
	x = _against({"temper": "faint"})
	x.foe.blood = 70.0
	check(x.automate(x.foe, x.you).k == "yield", "some cannot bear their own blood")
	x = _facing_off(Vector2(2, 3), Vector2(3, 3))
	x.foe.pain = 90
	check(x.automate(x.foe, x.you).k != "yield", "practice partners do not yield")
	var enemy := Career.rival(Career.new_career())
	check(Career.purse(enemy, true, true) > Career.purse(enemy, true) and Career.purse(enemy, false, true) == 6, "the crowd pays for a refusal only if you win")
