extends SceneTree
## Headless simulation tests. Run: tests/run_game_tests.sh (sections run in parallel)
## or one section: godot --headless --path game --fixed-fps 60 -s res://tests/sim_test.gd -- basics
var fails := 0
var ran := 0

func check(ok: bool, what: String) -> void:
	ran += 1
	if not ok: fails += 1; print("FAIL  ", what)

func _initialize() -> void: _run()

func mk(cfg: Dictionary) -> Match:
	var vp := SubViewport.new(); vp.world_2d = World2D.new(); vp.size = Vector2i(8, 8)
	root.add_child(vp)
	var m := Match.new(); vp.add_child(m)
	cfg["seed"] = cfg.get("seed", 11)
	m.setup(cfg, Match.Role.SERVER)
	return m

func sane(m: Match) -> bool:
	for f in m.fighters:
		for i in 10:
			var p: Vector2 = f.parts[i].position
			if not p.is_finite(): return false
	return true

func stretch(f: Fighter) -> float:
	var w := 0.0
	for i in range(1, 10):
		var par: int = Fighter.PARTS[i][4]
		var a: Vector2 = f.joint_pos(i)
		var b: Node2D = f.parts[par]
		var lp: Vector2 = Vector2(0, -24) if i == 1 else (Vector2(0, -20) if i in [2, 4] else (Vector2(0, 24) if i in [6, 8] else Vector2(0, Fighter.PARTS[par][1])))
		w = maxf(w, a.distance_to(b.position + (lp * f.size).rotated(b.rotation)))
	return w

func bot(team: int, load := ["sword", "bow"], skill := 0.7) -> Dictionary:
	return {"name": "B", "team": team, "control": "bot", "skill": skill, "loadout": load}
func human(team: int, load := ["sword", "bow"]) -> Dictionary:
	return {"name": "H", "team": team, "control": "remote", "loadout": load}

func frames(n: int) -> void:
	for i in n: await physics_frame

func _run() -> void:
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 1
	await process_frame
	var a := OS.get_cmdline_user_args()
	var sec: String = a[0] if a.size() else "basics"
	match sec:
		"basics": await basics()
		"weapons": await weapons()
		"arenas": await arenas(Array(a[1].split(",")) if a.size() > 1 else ArenaDB.ids(true))
		"bosses": await bosses()
		"survival": await survival()
	print("%s: %d checks, %d failed" % [sec, ran, fails])
	quit(1 if fails else 0)

func basics() -> void:
	# 1 standing still
	var m := mk({"arena": "training", "fighters": [human(0), human(1)], "items": false})
	await frames(260)
	var f: Fighter = m.fighters[0]
	print("stand height ", 300 - f.torso.position.y, " rot ", f.torso.rotation, " x ", f.torso.position.x, " stretch ", stretch(f))
	check(absf(300 - f.torso.position.y - 78) < 14, "stands at hip height")
	check(absf(f.torso.rotation) < 0.35, "stands upright")
	check(stretch(f) < 6, "joints hold together")
	# 2 run
	var x0 := f.torso.position.x
	for i in 60: f.feed(1, 0, 0); await physics_frame
	print("ran ", f.torso.position.x - x0)
	check(f.torso.position.x - x0 > 200, "runs right")
	for i in 60: f.feed(-1, 0, 0); await physics_frame
	for i in 40: f.feed(0, 0, 0); await physics_frame
	# 3 jump
	var y0 := f.torso.position.y; var top := y0
	for i in 70: f.feed(0, 0, Fighter.JUMP); await physics_frame; top = minf(top, f.torso.position.y)
	print("jump ", y0 - top); var full := y0 - top
	check(full > 140 and full < 330, "jump height")
	for i in 40: f.feed(0, 0, 0); await physics_frame
	top = f.torso.position.y; y0 = top; f.feed(0, 0, Fighter.JUMP)
	for i in 70: await physics_frame; f.feed(0, 0, 0); top = minf(top, f.torso.position.y)
	print("tap jump ", y0 - top); check(y0 - top > 60 and y0 - top < full * 0.8, "a tap gives a lower jump")
	# dodge: fast, short and unhittable
	x0 = f.torso.position.x; f.feed(1, 0, Fighter.BLOCK); await physics_frame; check(f.dash_t > 0 and f.invuln > 0, "block while moving dodges")
	for i in 50: f.feed(0, 0, 0); await physics_frame
	# three light attacks chain
	var seen := {}
	for i in 90: f.feed(0, 0, Fighter.ATTACK if i % 10 < 4 else 0); await physics_frame; seen[f.combo] = true
	check(seen.has(1) and seen.has(2) and seen.has(3), "three-hit chain")
	for i in 40: f.feed(0, 0, 0); await physics_frame
	# 5 specials
	for st in CosmeticDB.STYLES:
		var h := human(0); h.cosmetics = {"style": st}
		var mm := mk({"arena": "training", "fighters": [h, human(1)], "items": false})
		await frames(185)
		var a: Fighter = mm.fighters[0]; var b: Fighter = mm.fighters[1]
		a.teleport(Vector2(-100, 215)); b.teleport(Vector2(20, 215)); a.energy = 100; a.hp = 50
		await frames(3); a.feed(0, 0, Fighter.SPECIAL); await frames(50)
		check(b.stats.taken > 0 or (st == "medic" and a.hp > 75) or b.torso.position.distance_to(Vector2(20, 222)) > 40, "special " + st)
		mm.get_parent().queue_free()
	# 6 block
	var mb := mk({"arena": "training", "fighters": [human(0), human(1)], "items": false})
	await frames(185)
	mb.fighters[0].teleport(Vector2(-60, 215)); mb.fighters[1].teleport(Vector2(10, 215)); mb.fighters[1].dir = -1.0
	for i in 60: mb.fighters[1].feed(0, 0, Fighter.BLOCK); mb.fighters[0].feed(0, 0, Fighter.ATTACK if i > 20 else 0); await physics_frame
	check(mb.fighters[1].stats.blocks > 0, "block works")
	mb.get_parent().queue_free(); m.get_parent().queue_free()
	# wall slide and wall jump, next to the left block of the castle
	var c := mk({"arena": "castle", "fighters": [human(0), human(1)], "items": false}); await frames(260)
	var h: Fighter = c.fighters[0]
	h.teleport(Vector2(-524, 150)); var slid := false; var away := 0.0
	for i in 14: h.feed(-1, 0, 0); await physics_frame; slid = slid or h.wall < 0.0
	check(slid, "slides along a wall")
	for i in 12: h.feed(-1 if i < 1 else 0, 0, Fighter.JUMP); await physics_frame; away = maxf(away, h.torso.linear_velocity.x)
	check(away > 200.0, "jumps away from the wall")
	# getting up: pressing jump shortens a tumble
	var up := []
	for tap in [false, true]:
		for i in 90: h.feed(0, 0, 0); await physics_frame
		h.knock_out(1.2); var n := 0
		while h.limp and n < 200: h.feed(0, 0, Fighter.JUMP if tap and n % 8 < 3 else 0); await physics_frame; n += 1
		up.append(n)
	print("tumble frames ", up); check(up[1] < up[0], "jump gets you up sooner")

func arenas(list: Array) -> void:
	var ms := {}
	for a in list:
		var q := mk({"arena": a, "rounds": 1, "fighters": [bot(0), bot(1, ["hammer", "bomb"]), bot(2, ["katana", "plasma"]), bot(3, ["spear", "gravgun"])]})
		var box := {"r": null}
		q.match_over.connect(func(r): box.r = r)
		ms[a] = [q, box]
	var worst := 0.0; var bytes := 0; var maxs := 0
	for i in 60 * 105:
		await physics_frame
		if i % 3 == 0:
			for a in ms:
				var q: Match = ms[a][0]
				if q.finished: continue
				var s := q.snapshot(); maxs = maxi(maxs, s.size()); bytes += s.size()
				if i % 300 == 0:
					var p := Match.parse_snapshot(s)
					if p.f.size() != q.fighters.size(): check(false, "snapshot parse " + a)
				for ff in q.fighters: worst = maxf(worst, stretch(ff))
		if ms.values().all(func(v): return v[0].finished): break
	for a in ms:
		check(ms[a][1].r != null, "arena %s finishes" % a)
		check(sane(ms[a][0]), "arena %s sane" % a)
		if ms[a][1].r: print("  ", a, " winner ", ms[a][1].r.winner, " t ", snappedf(ms[a][1].r.time, .1), " dmg ", ms[a][1].r.players.map(func(p): return int(p.stats.dmg)))
		ms[a][0].get_parent().queue_free()
	print("max joint stretch ", worst, "  max snapshot ", maxs)

func bosses() -> void:
	var bs := {}
	for b in BossBrain.BOSSES:
		var q := mk({"mode": "boss", "arena": BossBrain.BOSSES[b].arena, "fighters": [bot(0, ["katana", "crossbow"], .95), bot(0, ["hammer", "plasma"], .95), BossBrain.config(b, .8)]})
		var box := {"r": null}; q.match_over.connect(func(r): box.r = r); bs[b] = [q, box]
	for i in 60 * 100:
		await physics_frame
		if i % 60 == 0: for q in bs.values(): q[0].events.clear()
		if bs.values().all(func(v): return v[0].finished): break
	for b in bs:
		var q: Match = bs[b][0]; var bf: Fighter = null
		for x in q.fighters: if x.is_boss: bf = x
		print("  boss ", b, " finished ", q.finished, " winner ", q.round_winner, " t ", int(q.arena.time), " boss hp ", bf.hp if bf else -1.0, " phase ", bf.controller.phase if bf else -1, " dealt ", bf.stats.dmg if bf else 0)
		check(sane(q), "boss sane " + b); check(bf != null and bf.stats.dmg > 0, "boss %s deals damage" % b); check(bf != null and bf.stats.taken > 50, "boss %s takes damage" % b)

func survival() -> void:
	# 9 survival
	var sv := mk({"mode": "survival", "arena": "castle", "fighters": [bot(0, ["katana", "bow"], 1.0)]})
	sv.fighters[0].max_hp = 900; sv.fighters[0].hp = 900
	var sbox := {"r": null}; sv.match_over.connect(func(r): sbox.r = r)
	for i in 60 * 110:
		await physics_frame
		sv.events.clear()
		if sv.finished: break
	print("  survival wave ", sv.wave, " kos ", sv.enemy_kos)
	check(sv.wave >= 3, "survival reaches wave 3")

func weapons() -> void:
	var all := []
	for w in WeaponDB.ids():
		for heavy in [false, true]:
			var mm := mk({"arena": "training", "fighters": [human(0, [w, "fists"]), human(1)], "items": false})
			all.append([w, heavy, mm])
	await frames(185)
	for q in all:
		q[2].fighters[0].teleport(Vector2(-250, 215))
		q[2].fighters[1].teleport(Vector2(-205 if q[0] == "fists" else (-180 if not WeaponDB.ALL[q[0]].has("proj") else -20), 215))
	await frames(4)
	for i in 170:
		for q in all:
			q[2].fighters[0].feed(0, 0, (Fighter.HEAVY if q[1] else Fighter.ATTACK) if i % 20 < 2 else 0); q[2].fighters[1].feed(0, 0, 0)
		await physics_frame
	for q in all:
		var b: Fighter = q[2].fighters[1]
		print("  %-10s %-5s dmg %.1f" % [q[0], "heavy" if q[1] else "light", b.stats.taken])
		check(b.stats.taken > 0, "weapon %s heavy=%s hits" % [q[0], q[1]]); check(sane(q[2]), "weapon %s sane" % q[0])

