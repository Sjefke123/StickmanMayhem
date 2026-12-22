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
		"moves": await moves()
		"modes": await modes()
		"rules": await rules()
		"challenges": await challenges()
		"progress": progress()
		"stress": await stress()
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


## Two humans on the training floor, facing each other at the given distance.
func duel(gap: float, la := ["fists", "fists"], lb := ["fists", "fists"], extra := {}) -> Match:
	var c := {"arena": "training", "fighters": [human(0, la), human(1, lb)], "items": false}; c.merge(extra, true)
	var m := mk(c)
	await frames(185)
	m.fighters[0].teleport(Vector2(-60, 215)); m.fighters[1].teleport(Vector2(-60 + gap, 215)); m.fighters[0].dir = 1.0; m.fighters[1].dir = -1.0
	await frames(3)
	return m

func press(m: Match, b: int, x := 0.0, y := 0.0, n := 34) -> void:
	for i in n: m.fighters[0].feed(x, y, b if i < 4 else 0); m.fighters[1].feed(0, 0, 0); await physics_frame

func moves() -> void:
	# every special attack hits and does what it should
	for q in [["sweep", Fighter.ATTACK, 1.0], ["uppercut", Fighter.HEAVY, -1.0]]:
		var m := await duel(62); await press(m, q[1], 0.0, q[2])
		var b: Fighter = m.fighters[1]; check(m.fighters[0].stats.get(q[0], 0) > 0 and b.stats.taken > 0, "%s hits" % q[0]); check(b.limp or b.torso.position.y < 190, "%s knocks over" % q[0]); m.get_parent().queue_free()
	var m := await duel(230)
	for i in 50: m.fighters[0].feed(1, 0, Fighter.JUMP if i < 5 else (Fighter.HEAVY if i in [9, 10, 11] else 0)); await physics_frame
	check(m.fighters[0].stats.get("flykick", 0) > 0, "flying kick hits"); m.get_parent().queue_free()
	# shove
	m = await duel(62); var bx: float = m.fighters[1].torso.position.x
	for i in 40: m.fighters[0].feed(0, 0, Fighter.BLOCK | (Fighter.ATTACK if i in [6, 7, 8] else 0)); await physics_frame
	check(m.fighters[1].torso.position.x - bx > 40, "push moves the other"); m.get_parent().queue_free()
	# grab and throw
	m = await duel(48); check(m.fighters[0].context() == "grab", "action button offers a grab"); await press(m, Fighter.GRAB, 0, 0, 14)
	check(m.fighters[0].holding == m.fighters[1] and m.fighters[0].context() == "throw", "grab holds the other"); bx = m.fighters[1].torso.position.x
	await press(m, Fighter.GRAB, 1.0, -0.3, 40); check(m.fighters[0].holding == null and m.fighters[1].torso.position.x - bx > 150, "throw sends the other flying"); check(m.fighters[1].stats.taken > 0, "throw hurts"); check(sane(m), "throw sane"); m.get_parent().queue_free()
	# struggling free
	m = await duel(48); await press(m, Fighter.GRAB, 0, 0, 6); var held := 0
	while m.fighters[0].holding and held < 120: m.fighters[0].feed(0, 0, 0); m.fighters[1].feed(0, 0, Fighter.JUMP if held % 6 < 3 else 0); await physics_frame; held += 1
	check(held < 62, "pressing buttons breaks a grab"); m.get_parent().queue_free()
	# weapons: throw, hit, stay on the floor, change owner
	m = await duel(330, ["hammer", "fists"]); check(m.fighters[0].context() == "throw", "action button offers a throw"); await press(m, Fighter.GRAB, 0, 0, 50)
	check(m.fighters[0].weapon == "fists", "thrown weapon leaves the hand"); check(m.fighters[1].stats.taken > 5, "thrown weapon hurts"); check(m.drops.size() == 1 and not m.drops[0].hot, "thrown weapon stays in the world")
	if m.drops.size(): m.drops[0].pos = Vector2(200, 270); m.drops[0].wait = 0.0; m.fighters[1].limp_t = 0.0; await frames(40); m.fighters[1].teleport(Vector2(200, 215)); await frames(20)
	check(m.fighters[1].weapon == "hammer", "the other can take the weapon"); m.get_parent().queue_free()
	m = await duel(600, ["sword", "bow"]); var d := m._new_drop("axe", Vector2(-60, 270), Vector2.ZERO, 12.0); await frames(12); check(d.ground, "weapon lies on the floor"); check(m.fighters[0].context() == "pick" and m.fighters[0].weapon == "sword", "an armed fighter chooses"); await press(m, Fighter.GRAB, 0, 0, 6)
	check(m.fighters[0].weapon == "axe" and m.drops.any(func(q): return q.w == "sword"), "swap puts the old weapon down"); m.get_parent().queue_free()
	# parry gives a counter; dodge button moves without a direction
	m = await duel(62, ["sword", "fists"], ["sword", "fists"]); var a: Fighter = m.fighters[0]; a.counter_t = 0.9; await press(m, Fighter.ATTACK); check(int(a.stats.get("counters", 0)) == 1, "counterattack counts"); a.feed(0, 0, Fighter.DODGE); await physics_frame; check(a.dash_t > 0 and a.invuln > 0, "dodge button"); m.get_parent().queue_free()
	# bat returns shots, shield blocks more, ground attack hits someone lying down
	m = await duel(260, ["bat", "fists"], ["bow", "fists"]); var p := m.spawn_projectile("pulse", m.fighters[0].center() + Vector2(150, 0), Vector2(-700, 0), m.fighters[1], 9, 1, "none"); for i in 24: m.fighters[0].feed(0, 0, Fighter.ATTACK if i < 3 else 0); await physics_frame
	check(p.team == 0, "bat returns a shot"); m.get_parent().queue_free()
	m = await duel(56); m.fighters[1].knock_out(2.0); await frames(22); m.fighters[1].invuln = 0.0; await press(m, Fighter.HEAVY); check(m.fighters[1].stats.taken > 0, "attack on somebody lying down"); m.get_parent().queue_free()
	# holding towards the side of the floor must not keep somebody hanging there
	m = await duel(300, ["fists", "fists"], ["fists", "fists"], {"arena": "classic"}); m.fighters[0].teleport(Vector2(-690, -300)); await frames(2); m.fighters[0].teleport(Vector2(-690, 430)); var y0 := 0.0
	for i in 200: m.fighters[0].feed(1, 0, 0); await physics_frame; y0 = maxf(y0, m.fighters[0].torso.position.y); if m.fighters[0].dead: break
	check(m.fighters[0].dead or y0 > 800, "no hanging on the side of the floor"); m.get_parent().queue_free()
	# the held weapon is drawn and measured on the correct side
	for way in [1.0, -1.0]:
		m = await duel(400, ["sword", "fists"]); for i in 20: m.fighters[0].feed(way, 0, 0); await physics_frame
		check(signf(m.fighters[0].weapon_tip().x - m.fighters[0].hand().x) == way, "weapon points forward, way %d" % way); m.get_parent().queue_free()

func modes() -> void:
	var ms := []
	ms.append(["endless", mk({"mode": "endless", "arena": "classic", "goal": 12, "fighters": [bot(0, ["katana", "blaster"], 1.0)]})]); ms[0][1].fighters[0].max_hp = 2500; ms[0][1].fighters[0].hp = 2500
	ms.append(["team 3v3", mk({"arena": "colosseum", "fighters": [bot(0), bot(1), bot(0), bot(1), bot(0), bot(1)]})])
	ms.append(["weapon battle", mk({"arena": "neon", "drops": 0.28, "fighters": [bot(0, ["fists", "fists"]), bot(1, ["fists", "fists"]), bot(2, ["fists", "fists"])]})])
	for t in BotBrain.TYPES: var x := bot(0, ["sword", "hammer"], .7); x.ai = t; ms.append(["ai " + t, mk({"arena": "classic", "fighters": [x, bot(1, ["sword", "bow"], .7)]})])
	var picked := false; var grabs := 0; var dodges := 0
	for i in 60 * 100:
		await physics_frame
		for q in ms[2][1].fighters: if q.weapon != "fists": picked = true
		for q in ms: for e in q[1].events: if e[0] == "grab": grabs += 1
		for q in ms: for e in q[1].events: if e[0] == "dodge": dodges += 1
		for q in ms: q[1].events.clear()
		if ms.all(func(q): return q[1].finished): break
	for q in ms: check(q[1].finished and sane(q[1]), q[0] + " finishes")
	print("  endless kos ", ms[0][1].enemy_kos, " level ", ms[0][1].wave, "  grabs ", grabs, " dodges ", dodges)
	check(ms[0][1].enemy_kos >= 12 and ms[0][1].round_winner == 0, "endless goal wins"); check(picked, "bots pick up weapons"); check(grabs > 0, "bots grab"); check(dodges > 3, "bots dodge")

func rules() -> void:
	var ms := {}
	for q in Match.MODS: ms[q] = mk({"arena": "classic", "rounds": 1, "mods": [q], "fighters": [bot(0), bot(1), bot(2)]})
	check(ms.giant.fighters[0].size > 1.4 and ms.tiny.fighters[0].size < 0.7, "sizes"); check(ms.bigweapons.weapon_scale > 1.5, "weapon size"); check(ms.moving.arena.movers.size() >= 3, "platforms move"); check(ms.lowgrav.arena.data.gravity < 900 and ms.highgrav.arena.data.gravity > 2500, "gravity")
	var seen := {}
	for i in 60 * 100:
		await physics_frame
		for k in ms: for e in ms[k].events: if e[0] == "event": seen[e[3].get("n", "")] = 1
		for q in ms.values(): q.events.clear()
		if ms.values().all(func(q): return q.finished): break
	for k in ms:
		check(ms[k].finished and sane(ms[k]), "rule %s finishes" % k)
	# a one-round battle can be over before the first event, so this one lasts as long as it needs
	var long := mk({"arena": "classic", "rounds": 9, "mods": ["chaos"], "fighters": [bot(0), bot(1), bot(2)]})
	for i in 60 * 60:
		await physics_frame
		for e in long.events: if e[0] == "event": seen[e[3].get("n", "")] = 1
		long.events.clear()
	print("  events seen ", seen.keys()); check(seen.size() > 1, "chaos events")
	var m := await duel(500, ["sword", "bow"], ["sword", "bow"], {}); for e in Match.EVENTS: m.start_event(e); await frames(30)
	await frames(500); check(sane(m) and absf(m.arena.data.gravity - 1700.0) < 1.0, "events end and gravity returns")

func progress() -> void:
	var sv = root.get_node("Save"); var keep: Dictionary = sv.d.duplicate(true); sv.d = sv.defaults(); sv._roll_daily()
	var r := {"mode": "versus", "kind": "party", "arena": "neon", "wave": 0, "kos": 0, "time_all": 20.0, "players": [{"idx": 0, "won": true, "boss": "", "bot": false, "name": "H", "hp": .8, "stats": {"kos": 2, "dmg": 150.0, "hits": 9, "headshots": 1, "blocks": 0, "taken": 3.0, "weapons": {"sword": 9}, "throws": 3, "uppercut": 1, "sweep": 2}}, {"idx": 1, "won": false, "boss": "", "bot": true, "name": "The Shadow", "hp": 0.0, "stats": {"kos": 0, "dmg": 3.0, "taken": 150.0, "weapons": {}}}]}
	var g: Dictionary = sv.after_match(r, r.players[0]); check(g.xp > 0 and g.coins > 0 and sv.d.history.size() == 1, "reward and history"); check(sv.owns("skin", "shadow"), "secret fighter gives a skin"); check(sv.stat("throws") == 3 and sv.stat("kicks") == 2, "move statistics")
	r.kind = "challenge"; r.challenge = "knuckle"; g = sv.after_match(r, r.players[0]); check(g.stars == 3 and sv.stat("stars") == 3, "challenge stars"); r.erase("challenge")
	r.mode = "endless"; r.kind = "endless"; r.kos = 31; g = sv.after_match(r, r.players[0]); check(sv.stat("best_endless") == 31 and sv.d.ach.has("endless_30") and g.recs.size() > 0, "endless record")
	check(sv.arena_locked("sketch") and sv.arena_locked("colosseum") and not sv.arena_locked("volcano"), "arena locks"); sv.d.stats.best_wave = 10; sv.d.xp = 99999; check(not sv.arena_locked("sketch") and not sv.arena_locked("colosseum"), "arenas open")
	check(sv.find_secret("fish") and not sv.find_secret("fish") and sv.d.weapons.has("fish"), "secret weapon kept")
	var o: Array = sv.offers(); check(o.size() == 4 and o == sv.offers(), "four fixed offers"); sv.d.coins = o[0][2]; check(sv.buy_offer(o[0]) and int(sv.d.coins) == 0 and sv.owns(o[0][0], o[0][1]), "buy an offer"); check(not sv.buy("skin", "paper"), "secret skin is not for sale")
	for id in sv.d.weekly.m: sv.d.weekly.m[id] = 1e9; check(sv.claim_weekly(id) and not sv.claim_weekly(id), "weekly claim once")
	sv.d.name = "Persist"; sv.store(false); sv.d = {}; sv.load_all(); check(sv.d.name == "Persist" and sv.d.secrets.has("fish") and int(sv.d.challenges.knuckle) == 3, "save survives a restart")
	# a save from version 1.0.0 has none of the new fields
	var old := {"v": 1, "xp": 5000, "coins": 77, "name": "Old", "weapons": ["fists", "sword", "axe"], "cos": {"color": 3, "skin": "robot"}, "stats": {"wins": 12}, "settings": {"music": 0.2}}
	var f := FileAccess.open(sv.PATH, FileAccess.WRITE); f.store_string(JSON.stringify(old)); f.close(); sv.load_all(); check(int(sv.d.xp) == 5000 and sv.d.weapons.has("axe") and sv.d.cos.head == "round" and sv.d.cos.skin == "robot" and float(sv.d.settings.zoom) == 1.0 and sv.d.has("weekly"), "old save keeps everything")
	f = FileAccess.open(sv.PATH, FileAccess.WRITE); f.store_string("{broken"); f.close(); sv.load_all(); check(sv.d.has("xp"), "damaged save falls back")
	sv.d = keep; sv.store(false); sv.store(false)

func stress() -> void:
	# twelve ragdolls, weapons and props at once
	var fs := []; for i in 12: fs.append(bot(i % 2, [WeaponDB.fair()[1 + i * 2], "bomb"], .8)); fs[-1].hp = 400
	var m := mk({"arena": "classic", "fighters": fs, "mods": ["chaos"], "drops": .3}); await frames(200); var t0 := Time.get_ticks_usec(); var n := 0
	for i in 60 * 12: await physics_frame; n += 1; m.events.clear(); if i % 120 == 0: for f in m.fighters: if not f.dead: f.knock_out(.8)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n; print("  12 fighters: %.2f ms per physics step" % ms); check(sane(m), "stress sane"); check(ms < 12.0, "stress fits in a frame"); check(m.drops.size() <= 14, "weapons on the floor are limited")

## A strong computer player takes every challenge: all of them end, and they can be won.
func challenges() -> void:
	var ms := {}
	for id in Challenges.ALL: var c := Challenges.config(id, human(0), func(t, s, _i): return bot(t, ["sword", "bow"], s)); c.fighters[0].control = "bot"; c.fighters[0].skill = 1.0; ms[id] = mk(c)
	for i in 60 * 170:
		await physics_frame
		for q in ms.values(): q.events.clear()
		if ms.values().all(func(q): return q.finished): break
	var stars := 0
	for k in ms:
		check(ms[k].finished and sane(ms[k]), "challenge %s finishes" % k)
		if ms[k].finished: var r: Dictionary = ms[k].result(); for p in r.players: if p.idx == 0: stars += Challenges.stars(k, r, p)
	print("  stars won by a strong bot ", stars); check(stars > 6, "challenges can be won")
