extends SceneTree
## Replays the fights in tests/parity/trace.js and compares them with
## tests/parity/expected.txt, which the original JavaScript produced.
##   godot --headless --path . -s tests/parity_trace.gd
##   godot --headless --path . -s tests/parity_trace.gd -- 41      (print one fight step by step)
##   godot --headless --path . -s tests/parity_trace.gd -- 3/12    (shard 3 of 12, see run_all.sh)

const D = preload("res://scripts/data.gd")
const Duel = preload("res://scripts/duel.gd")
const Career = preload("res://scripts/career.gd")

var g
var number := 0
var only := -1
var shard := 0
var shards := 1
var played := 0
var expected := []
var failures := 0


func thousandths(x: float) -> int:
	return D.jround(x * 1000)


func move_line(m: Dictionary) -> String:
	return ",".join([m.id, m.w, m.r, m.c, m.base, m.chance, m.deduction, m.power, m.spend, m.use, m.support, m.function_loss, thousandths(m.score)].map(str))


func body(a) -> String:
	return ",".join([a.name, thousandths(a.fat), thousandths(a.blood), a.pain, thousandths(a.coat), a.shield, a.open, a.next, a.weap["R arm"], a.weap["L arm"],
		"/".join(D.LIMBS.map(func(p): return str(thousandths(a.load[p])))), "/".join(D.PARTS.map(func(p): return str(thousandths(a.harm[p])))),
		a.act.id + "@" + str(a.act.at) if a.act != null else "-"].map(str))


func step(from: int) -> String:
	var top := 0 if g.top_fighter == null else 1 if is_same(g.top_fighter, g.you) else 2
	var rows := ["T %d %d %d %d %s %s" % [g.t, g.d, top, g.pinned_until, "+".join(g.floor_items), g.position_text()],
		body(g.you), body(g.foe), body(g.flank) if g.flank != null else "none",
		"\n".join(g.moves(g.you, g.foe).map(move_line)), "--", "\n".join(g.moves(g.foe, g.you).map(move_line)),
		"-- " + " > ".join(g.picks(g.you, g.foe).map(func(m): return m.id)), g.condition(g.you), g.condition(g.foe), g.grip_tip()]
	for e in g.entries_log.slice(from):
		rows.append("%d~%s~%s~%s" % [e.t, e.name, e.move, e.text.strip_edges()])
	return "\n".join(rows)


func any(list: Array):
	return list[int(g.rand() * list.size())]


func choice() -> Dictionary:
	var r: float = g.rand()
	if r < 0.5:
		return any(g.picks(g.you, g.foe))
	if r < 0.9:
		return any(g.moves(g.you, g.foe))
	var o: Array = g.moves(g.you, g.foe).filter(func(m): return m.k in D.AIMABLE)
	if o.is_empty():
		return g.picks(g.you, g.foe)[0]
	var m: Dictionary = any(o)
	var site: String = any(D.ZONES[m.q])
	return g.targeted(m, site) if g.available(g.foe, m, site) else m


func fight(label: String, setup: Callable, burn := 0) -> void:
	var n := number
	number += 1
	if (only >= 0 and only != n) or n % shards != shard:
		return
	played += 1
	g = Duel.new()
	setup.call()
	for i in burn:
		g.rand()
	var text := [step(0)]
	var count := 0
	while count < 150 and not g.finished():
		var from: int = g.entries_log.size()
		g.commit(g.you, choice())
		g.advance()
		text.append(step(from))
		count += 1
	var a: String = g.out(g.you)
	var b: String = g.out(g.foe)
	var line := "|".join([str(n), label, str(count), str(g.t), a if a else "-", b if b else "-", "\n".join(text).sha256_text()])
	if only >= 0:
		print("BEGIN\n" + line + "\n" + "\n".join(text) + "\nEND")
	elif n >= expected.size() or expected[n] != line:
		failures += 1
		if failures <= 12:
			print("MISMATCH\n  js    ", expected[n] if n < expected.size() else "(missing)", "\n  godot ", line)


func _initialize() -> void:
	Duel.vintage = true
	var args := OS.get_cmdline_user_args()
	if args and args[0].contains("/"):
		shard = int(args[0].get_slice("/", 0))
		shards = int(args[0].get_slice("/", 1))
	elif args:
		only = int(args[0])
	expected = FileAccess.get_file_as_string("res://tests/parity/expected.txt").replace("\r", "").strip_edges().split("\n")
	var s := D.STYLES.keys()
	var w := D.WEAPONS.keys()
	var p := D.PHYSIQUE.keys()
	for i in 288:
		fight(s[i % 4] + " " + w[(i >> 2) % 6] + " v " + w[int(i / 24.0) % 6], func():
			g.selection = {"style": s[i % 4], "weapon": w[(i >> 2) % 6]}
			g.kit = w[int(i / 24.0) % 6]
			g.ambush = i % 4 == 3 and i >= 72
			g.requested_seed = i * 553 + 1
			if i >= 72:
				g.specs[0] = {"body": D.PHYSIQUE[p[i % 4]].duplicate(), "armor": i % 3, "shield": (i >> 1) % 2, "past": i % 5, "study": i % 7,
					"metal": (i >> 1) % 3, "length": (i >> 2) % 3, "bulk": (i >> 3) % 3, "balance": (i >> 4) % 3}
				g.specs[1] = {"body": D.PHYSIQUE[p[(i >> 2) % 4]].duplicate(), "style": (i >> 1) % 5, "armor": (i >> 2) % 3, "shield": (i >> 3) % 2,
					"past": (i >> 1) % 5, "study": (i >> 1) % 7, "metal": i % 3, "length": (i >> 1) % 3, "bulk": (i >> 2) % 3, "balance": (i >> 3) % 3}
			g.start())
	for mode in ["disarm", "throws", "arms", "legs", "hand", "blood", "rush", "inside"]:
		for i in 6:
			fight("drill " + mode, func(): g.start(mode), i)
	for i in 4:
		for n in 13:
			fight("career " + s[i] + " " + str(n), func():
				var c := Career.create(["Wiry", "Compact", "Powerful", "Average"][i], ["sabre", "dagger", "", "mace"][i], [], {})
				c.wins = n
				c.armor = n % 3
				c.shield = (n >> 1) % 2
				for j in range(3, 11):
					c.body[j] = mini(95, c.body[j] + n * 2)
				var bout := Career.match_for(c)
				bout.seed = i * 100 + n
				# The original career had eight fixed opponents, classes and backgrounds. The game no longer does.
				var row: Array = D.LADDER[n if n < 8 else 4 + (n - 8) % 4]
				bout.style = s[i]
				var defense := maxi(0, n - 7)
				var boost: int = [-20, -12, -8, -4, 4, 8, 12, 24][n] if n < 8 else mini(36, 24 + defense * 3)
				var body: Array = D.PHYSIQUE[row[4]].duplicate()
				for j in range(3, body.size()):
					body[j] = clampi(body[j] + boost, 15, 95)
				bout.enemy.merge({"name": row[0], "weapon": row[2]}, true)
				bout.enemy.build = {"body": body, "armor": 2 if defense else row[5], "shield": 1 if defense else row[6]}
				bout.enemy.build.merge({"style": row[3], "study": row[7], "past": (2 if row[2] == "spear" else 4) if n >= 5 else 0})
				g.start("", bout))
	if only < 0:
		print("%d of %d fights match the original" % [played - failures, played])
		if number != expected.size():
			failures += 1
			print("The trace scripts disagree on the number of fights")
	quit(1 if failures else 0)
