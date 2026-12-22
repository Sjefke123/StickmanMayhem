class_name Match
extends Node2D
## One battle: the whole simulation. Runs locally, on the headless server (one per room, each in its own
## physics world) or as a passive client that replays server snapshots.

signal fx_event(name: String, pos: Vector2, data: Dictionary)
signal round_over(winner_team: int, scores: Dictionary)
signal match_over(result: Dictionary)

enum Role { LOCAL, SERVER, CLIENT }

const ROUND_TIME := 99.0

var role := Role.LOCAL
var cfg := {}
var mode := "versus"       # versus | survival | endless | boss | practice
var arena: Arena
var fighters: Array = []
var projectiles: Array = []
var props: Array = []
var drops: Array = []
var delayed: Array = []
var rng := RandomNumberGenerator.new()
var state := "countdown"
var state_t := 3.0
var round_t := 0.0
var round_no := 1
var scores := {}
var win_score := 2
var round_winner := -1
var tick_n := 0
var next_id := 1
var next_drop := 6.0
var items := true
var quick_drop := true
var wave := 0
var wave_left := 0
var wave_total := 0
var spawn_cd := 0.0
var enemy_kos := 0
var time_scale := 1.0
var dummy_mode := 2        # practice: 0 stand still, 1 block, 2 fight
var events: Array = []
var finished := false
var net_input_owner := {}
var mods: Array = []       # rule changes, see MODS
var weapon_scale := 1.0
var base_gravity := 1700.0
var jump_gravity := 1700.0 # jumps are tuned to this, so low gravity really makes you fly
var exploding := false
var event_t := 8.0
var roulette_t := 9.0
var drop_every := 1.0      # below 1 means more weapons from the sky
var sudden := false
var goal := 0              # endless challenge: this many knockouts is a win
var fight_time := 0.0
signal secret_found(weapon: String)

## Every rule change that can be switched on for a battle.
const MODS := {
	"giant": {"name": "Giants", "desc": "Everybody is huge."}, "tiny": {"name": "Tiny Terrors", "desc": "Everybody is small and quick."},
	"lowgrav": {"name": "Moon Gravity", "desc": "Jumps go sky high."}, "highgrav": {"name": "Heavy World", "desc": "You drop like a brick."},
	"roulette": {"name": "Weapon Roulette", "desc": "A new random weapon every nine seconds."}, "explosive": {"name": "Explosive Hits", "desc": "Every hit sets off a small blast."},
	"onehit": {"name": "One Hit", "desc": "One good hit is a knockout."}, "bigweapons": {"name": "Giant Weapons", "desc": "Weapons are nearly twice as big."},
	"moving": {"name": "Moving Arena", "desc": "All platforms drift."}, "turbo": {"name": "Turbo", "desc": "Everybody runs a third faster."},
	"sudden": {"name": "Sudden Death", "desc": "After 30 seconds everybody has one health left and rocks rain down."}, "chaos": {"name": "Chaos", "desc": "Something strange happens every eight seconds."},
}
const EVENTS := {"meteors": "METEORS!", "weapons": "WEAPON RAIN!", "lowgrav": "MOON GRAVITY!", "quake": "EARTHQUAKE!", "turbo": "TURBO!", "vortex": "BLACK HOLE!", "roulette": "NEW WEAPONS!", "bombs": "BOMBS AWAY!"}

func setup(c: Dictionary, r: Role = Role.LOCAL) -> void:
	cfg = c
	role = r
	mode = c.get("mode", "versus")
	win_score = int(c.get("rounds", 2))
	items = bool(c.get("items", true))
	if c.has("seed"): rng.seed = int(c.seed)
	else: rng.randomize()
	arena = Arena.new()
	add_child(arena)
	mods = []
	for q in c.get("mods", []): if MODS.has(str(q)): mods.append(str(q))
	weapon_scale = 1.7 if mods.has("bigweapons") else 1.0
	goal = int(c.get("goal", 0))
	drop_every = float(c.get("drops", 1.0))
	arena.drifting = mods.has("moving")
	arena.setup(c.get("arena", "volcano"), self)
	base_gravity = float(arena.data.gravity); jump_gravity = base_gravity
	if mods.has("lowgrav"): _gravity(0.42)
	elif mods.has("highgrav"): _gravity(1.6)
	if role != Role.CLIENT:
		var space := get_world_2d().space
		PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY, float(arena.data.gravity))
		PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY_VECTOR, Vector2(0, 1))
	var i := 0
	for f in c.get("fighters", []):
		add_fighter(f, spawn_pos(i))
		i += 1
	_make_props()
	state = "countdown"
	state_t = 3.0 if mode != "practice" else 0.6

func spawn_pos(i: int) -> Vector2:
	var s: Array = arena.data.spawns[i % arena.data.spawns.size()].duplicate()
	if i >= arena.data.spawns.size(): s[0] -= signf(s[0]) * 64.0 * (i / arena.data.spawns.size())      # 3 v 3 needs more places
	return Vector2(s[0], s[1] - 10)

func add_fighter(c: Dictionary, pos: Vector2) -> Fighter:
	var f := Fighter.new()
	add_child(f)
	var i := 0
	for q in fighters: i = maxi(i, q.idx + 1)
	if role == Role.CLIENT and c.has("idx"): i = int(c.idx)
	if role != Role.CLIENT or not c.has("idx"):
		var k := 1.55 if mods.has("giant") else (0.6 if mods.has("tiny") else 1.0)
		if k != 1.0 and not c.has("boss"): c = c.duplicate(); c["size"] = float(c.get("size", 1.0)) * k; if k < 1.0: c["speed"] = float(c.get("speed", 1.0)) * 1.12
		if mods.has("turbo"): c = c.duplicate(); c["speed"] = float(c.get("speed", 1.0)) * 1.35
	f.setup(self, i, c, pos - Vector2(0, 70.0 * (float(c.get("size", 1.0)) - 1.0)), role == Role.CLIENT)
	if role != Role.CLIENT:
		if f.is_boss: f.controller = BossBrain.new(f, self)
		elif f.is_bot: f.controller = BotBrain.new(f, self, float(c.get("skill", 0.5)), str(c.get("ai", "")))
	fighters.append(f)
	if not scores.has(f.team): scores[f.team] = 0
	if role == Role.SERVER and tick_n > 0: _event("spawn", pos, _public_cfg(f, c))
	return f

func _public_cfg(f: Fighter, c: Dictionary) -> Dictionary:
	return {"idx": f.idx, "team": f.team, "name": f.display_name, "cosmetics": f.cosmetics, "size": f.size, "hp": f.max_hp, "boss": f.boss_id, "bot": f.is_bot, "loadout": f.loadout}

## Changes gravity for the simulation; k is a factor of what the arena normally has.
func _gravity(k: float) -> void:
	arena.data = arena.data.duplicate(); arena.data.gravity = base_gravity * k
	if role != Role.CLIENT: PhysicsServer2D.area_set_param(get_world_2d().space, PhysicsServer2D.AREA_PARAM_GRAVITY, arena.data.gravity)

func _make_props() -> void:
	for p in props:
		if is_instance_valid(p.body): p.body.queue_free()
	props = []
	for d in arena.data.props:
		var sz: Vector2 = {"crate": Vector2(48, 48), "barrel": Vector2(40, 52), "iceblock": Vector2(64, 64), "pillar": Vector2(44, 118)}[d[0]]
		var b: Node2D
		if role == Role.CLIENT: b = Node2D.new()
		else:
			var rb := RigidBody2D.new()
			rb.mass = {"crate": 2.0, "barrel": 2.4, "iceblock": 4.0, "pillar": 6.0}[d[0]]
			rb.collision_layer = 4
			rb.collision_mask = 1 | 2 | 4 | 8
			var cs := CollisionShape2D.new()
			var rs := RectangleShape2D.new(); rs.size = sz; cs.shape = rs
			rb.add_child(cs)
			b = rb
		b.position = Vector2(d[1], d[2] - sz.y * 0.5 + 24)
		add_child(b)
		props.append({"kind": d[0], "body": b, "size": sz, "hp": {"crate": 26.0, "barrel": 14.0, "iceblock": 45.0, "pillar": 60.0}[d[0]]})

# ------------------------------------------------------------------ main loop

func _physics_process(dt: float) -> void:
	if role == Role.CLIENT or finished: return
	step(dt)

func step(dt: float) -> void:
	tick_n += 1
	arena.advance(dt); arena.tick_floors(dt, fighters)
	state_t -= dt
	for i in range(delayed.size() - 1, -1, -1):
		delayed[i].t -= dt
		if delayed[i].t <= 0.0:
			var fn: Callable = delayed[i].f
			delayed.remove_at(i)
			fn.call()
	match state:
		"countdown":
			if state_t <= 0.0:
				state = "fight"; round_t = 0.0
				fx("fight", Vector2.ZERO)
				if mode == "survival" and wave == 0: _next_wave()
				elif mode == "endless" and wave == 0: wave = 1; fx("wave", Vector2.ZERO, {"n": 1, "boss": false})
		"fight":
			round_t += dt; fight_time += dt
			_mode_tick(dt)
			if state == "fight": _mods_tick(dt)
		"roundend":
			if state_t <= 0.0: _next_round()
		"matchend":
			if state_t <= 0.0 and not finished:
				finished = true
				match_over.emit(result())
	for f in fighters:
		if f.controller and state == "fight" and not f.dead:
			if mode == "practice" and dummy_mode < 2 and f.is_bot: f.feed(0, 0, Fighter.BLOCK if dummy_mode == 1 else 0)
			else: f.controller.think(dt)
		elif state != "fight": f.feed(0, 0, 0)
	var gone := []
	for f in fighters:
		f.tick(dt)
		if state == "fight" and not f.dead: arena.apply_hazards(f)
		var p: Vector2 = f.torso.position
		if (p.y > Arena.KILL_Y or absf(p.x) > Arena.KILL_X or p.y < -2600) and not f.dead and state == "fight":
			if f.is_boss:
				f.hp -= 30; f.teleport(Vector2(0, -260))
				if f.hp <= 0: kill(f)
			elif mode == "practice": f.hp = f.max_hp; f.teleport(spawn_pos(f.idx))
			else:
				fx("ringout", Vector2(p.x, 420))
				kill(f)
		if f.dead and f.has_meta("gone_t"):
			f.set_meta("gone_t", f.get_meta("gone_t") - dt)
			if f.get_meta("gone_t") <= 0.0: gone.append(f)
	for f in gone:
		fighters.erase(f)
		_event("despawn", Vector2.ZERO, {"idx": f.idx})
		f.queue_free()
	_tick_projectiles(dt)
	_tick_drops(dt)
	for p in props:
		if p.hp > 0 and p.body.position.y > Arena.KILL_Y + 100: p.hp = 0; p.body.queue_free(); p.body = null

func alive_teams() -> Array:
	var t := []
	for f in fighters:
		if not f.dead and not t.has(f.team): t.append(f.team)
	return t

func hostile(a: Fighter, b: Fighter) -> bool:
	return a.team != b.team

func nearest_enemy(f: Fighter, prefer := 0.0) -> Fighter:
	var best: Fighter = null
	var bd := 1e9
	for o in fighters:
		if o == f or o.dead or not hostile(f, o): continue
		var d: Vector2 = o.center() - f.center()
		var s := d.length()
		if prefer != 0.0 and signf(d.x) != prefer: s += 500.0
		if s < bd: bd = s; best = o
	return best

func _mode_tick(dt: float) -> void:
	match mode:
		"versus":
			var a := alive_teams()
			if a.size() <= 1: _end_round(a[0] if a.size() == 1 else -1)
			elif round_t > ROUND_TIME:
				var best := -1; var bh := -1.0
				var th := {}
				for f in fighters: th[f.team] = th.get(f.team, 0.0) + maxf(0.0, f.hp)
				for t in th: if th[t] > bh: bh = th[t]; best = t
				_end_round(best)
		"boss":
			var a := alive_teams()
			if not a.has(1): _end_match(0)
			elif not a.has(0): _end_match(1)
		"survival":
			if not alive_teams().has(0): _end_match(1); return
			var alive := 0
			for f in fighters: if f.team == 1 and not f.dead: alive += 1
			spawn_cd -= dt
			if wave_left > 0 and alive < 4 and spawn_cd <= 0.0:
				wave_left -= 1; spawn_cd = 1.1
				_spawn_enemy()
			elif wave_left == 0 and alive == 0:
				fx("wave_clear", Vector2.ZERO, {"n": wave})
				for f in fighters: if f.team == 0 and not f.dead: f.hp = minf(f.max_hp, f.hp + 30.0)
				wave_left = -1
				after(2.2, _next_wave)
		"endless":
			if not alive_teams().has(0): _end_match(1); return
			if goal > 0 and enemy_kos >= goal: _end_match(0); return
			var alive := 0
			for f in fighters: if f.team == 1 and not f.dead: alive += 1
			var lvl := 1 + enemy_kos / 6
			if lvl > wave:
				wave = lvl; fx("wave", Vector2.ZERO, {"n": wave, "boss": wave % 6 == 0})
				if wave % 6 == 0: add_fighter(BossBrain.config(BossBrain.pick(rng), 0.3 + wave * 0.03), Vector2(0, -350))
			spawn_cd -= dt
			if alive < mini(1 + (wave + 1) / 2, 5) and spawn_cd <= 0.0: spawn_cd = maxf(0.7, 1.9 - wave * 0.1); _spawn_enemy()
		"practice":
			for f in fighters:
				if f.dead and f.limp_t < 997.5:
					f.reset_round(spawn_pos(f.idx))

# ------------------------------------------------------------------ rule changes and arena events

func _mods_tick(dt: float) -> void:
	if mods.has("roulette"):
		roulette_t -= dt
		if roulette_t <= 0.0: roulette_t = 9.0; _roulette()
	if mods.has("chaos"):
		event_t -= dt
		if event_t <= 0.0: event_t = 8.0; var k: Array = EVENTS.keys(); start_event(k[rng.randi() % k.size()])
	if mods.has("sudden") and round_t > 30.0:
		if not sudden:
			sudden = true; event_t = 0.0; fx("event", Vector2.ZERO, {"n": "SUDDEN DEATH!"})
			for f in fighters: if not f.dead and not f.is_boss: f.hp = minf(f.hp, 1.0)
		if not mods.has("chaos"):
			event_t -= dt
			if event_t <= 0.0: event_t = 1.6; _sky("fireball", 1, 14.0, "burn")

func _roulette() -> void:
	var pool := WeaponDB.fair(); pool.erase("fists")
	for f in fighters:
		if f.dead or f.is_boss: continue
		var w: String = pool[rng.randi() % pool.size()]
		f.slot = 0; f.loadout[0] = w; f.weapon = w; f.ammo[w] = int(WeaponDB.ALL[w].get("ammo", 0)); fx("pickup", f.center(), {"w": w, "i": f.idx})

func _sky(kind: String, n: int, dmg: float, effect: String) -> void:
	for i in n:
		var x := rng.randf_range(-600, 600); var t := 0.9 + i * 0.22
		fx("telegraph", Vector2(x, 285), {"r": 60.0, "t": t})
		after(t - 0.35, func(): if state == "fight": spawn_projectile(kind, Vector2(x, -620), Vector2(rng.randf_range(-60, 60), 900), null, dmg, 0.9, effect))

func start_event(n: String) -> void:
	fx("event", Vector2.ZERO, {"n": EVENTS[n]})
	match n:
		"meteors": _sky("fireball", 8, 13.0, "burn")
		"bombs": _sky("bomb", 6, 20.0, "none")
		"weapons": for i in 5: _add_drop(Vector2(rng.randf_range(-520, 520), -560 - i * 60))
		"lowgrav": _gravity(0.4); after(6.5, func(): _gravity(0.42 if mods.has("lowgrav") else (1.6 if mods.has("highgrav") else 1.0)))
		"roulette": _roulette()
		"turbo":
			var who := fighters.duplicate()
			for f in who: f.speed_mul *= 1.5
			after(6.5, func(): for f in who: if is_instance_valid(f): f.speed_mul /= 1.5)
		"quake":
			after(0.7, func():
				fx("quake", Vector2(0, 300))
				for f in fighters: if f.grounded and not f.dead and not f.is_boss and f.invuln <= 0.0: f.add_velocity(Vector2(rng.randf_range(-200, 200), -620)); f.knock_out(0.7)
				for pr in props: if pr.hp > 0: pr.body.apply_central_impulse(Vector2(rng.randf_range(-200, 200), -500) * pr.body.mass))
		"vortex":
			var q := spawn_projectile("vortex", Vector2(rng.randf_range(-300, 300), -40), Vector2.ZERO, null, 0.0, 0.0, "gravity"); q.life = 3.6

func _next_wave() -> void:
	wave += 1
	wave_total = mini(2 + wave / 2, 9)
	wave_left = wave_total
	spawn_cd = 0.8
	fx("wave", Vector2.ZERO, {"n": wave, "boss": wave % 5 == 0})
	for f in fighters:
		if f.team == 0 and f.dead and not f.has_meta("gone_t"): f.reset_round(spawn_pos(f.idx)); f.hp = 50.0
	if wave % 5 == 0:
		wave_left = 1 + wave / 10
		var ids := BossBrain.normal(); var b: String = ids[(wave / 5 - 1) % ids.size()]
		if wave == 10 and rng.randf() < 0.5: b = "eraser"     # the secret boss sometimes takes the place of the second one
		var bc := BossBrain.config(b, 0.35 + wave * 0.03)
		add_fighter(bc, Vector2(0, -350))

func _spawn_enemy() -> void:
	var pool := ["fists", "dagger", "sword", "axe", "spear", "bat", "mace", "bow", "blaster", "hammer", "katana", "bomb", "iceblade", "flamesword", "stormspear", "scatter", "plasma", "duals", "staff", "shield", "gianthammer"]
	var n := mini(4 + wave, pool.size())
	var c := {"name": ["Scrapper", "Bruiser", "Lunatic", "Goon", "Rascal", "Menace"][rng.randi() % 6], "team": 1, "control": "bot", "skill": minf(0.95, 0.15 + wave * 0.06),
		"hp": 34.0 + wave * 5.0, "damage": 0.55 + wave * 0.03, "cosmetics": CosmeticDB.random(rng), "loadout": [pool[rng.randi() % n], "fists"], "size": rng.randf_range(0.85, 1.05), "ai": BotBrain.TYPES.keys()[rng.randi() % BotBrain.TYPES.size()]}
	if c.ai == "heavy": c.size = 1.25; c.hp *= 1.5; c.speed = 0.85
	elif c.ai == "fast": c.size = 0.8; c.hp *= 0.75; c.speed = 1.2
	c.cosmetics.color = [1, 5, 10][wave % 3]
	add_fighter(c, Vector2(rng.randf_range(-420, 420), -420))
	fx("spawn_in", fighters[-1].center())

func after(t: float, f: Callable) -> void:
	delayed.append({"t": t, "f": f})

func kill(f: Fighter) -> void:
	if f.dead: return
	f.dead = true
	f.hp = 0.0
	f.knock_out(999.0)
	if f.last_hitter >= 0 and f.clock - f.last_hit_time < 5.0:
		for o in fighters:
			if o.idx == f.last_hitter: o.stats.kos += 1
	if f.weapon != "fists" and not f.is_boss and mode != "practice" and (mode == "versus" or rng.randf() < 0.3): drop_weapon(f, Vector2(rng.randf_range(-160, 160), -380), -1)
	if f.team == 1 and mode in ["survival", "endless"]:
		enemy_kos += 1
		if mode == "endless": for o in fighters: if o.team == 0 and not o.dead: o.hp = minf(o.max_hp, o.hp + 5.0)
	if (mode in ["survival", "endless"] and f.team == 1) or f.has_meta("minion"): f.set_meta("gone_t", 2.5)
	fx("ko", f.center(), {"c": CosmeticDB.COLORS[f.cosmetics.color], "i": f.idx, "boss": f.is_boss})

func credit_damage(f: Fighter, d: float) -> void:
	for o in fighters: if o.idx == f.last_hitter: o.stats.dmg += d

func _end_round(team: int) -> void:
	round_winner = team
	if team >= 0: scores[team] = int(scores.get(team, 0)) + 1
	for f in fighters: if f.team == team and not f.dead: f.winning = true; f.blocking = false; f.atk = ""
	round_over.emit(team, scores)
	fx("round", Vector2.ZERO, {"w": team, "s": _scores_str()})
	if team >= 0 and scores[team] >= win_score:
		state = "matchend"; state_t = 3.2
	else:
		state = "roundend"; state_t = 2.6

func _scores_str() -> Dictionary:
	var d := {}
	for k in scores: d[str(k)] = scores[k]
	return d

func _end_match(team: int) -> void:
	round_winner = team
	for f in fighters: if f.team == team and not f.dead: f.winning = true; f.atk = ""; f.blocking = false
	fx("round", Vector2.ZERO, {"w": team, "s": _scores_str()})
	state = "matchend"; state_t = 3.2

func _next_round() -> void:
	round_no += 1
	projectiles.clear(); drops.clear(); delayed.clear()
	next_drop = 6.0 * drop_every; event_t = 8.0; roulette_t = 9.0; sudden = false
	if role != Role.CLIENT: _gravity(0.42 if mods.has("lowgrav") else (1.6 if mods.has("highgrav") else 1.0))
	arena.reset_floors()
	arena.time = 0.0
	arena.hit_cd.clear()
	_make_props()
	var i := 0
	for f in fighters:
		f.reset_round(spawn_pos(i + round_no - 1 if fighters.size() != 2 else (i + round_no - 1) % 2))
		i += 1
	state = "countdown"; state_t = 2.4
	fx("next_round", Vector2.ZERO, {"n": round_no})

func result() -> Dictionary:
	var ps := []
	for f in fighters:
		if f.has_meta("gone_t"): continue
		ps.append({"idx": f.idx, "name": f.display_name, "team": f.team, "control": f.control, "bot": f.is_bot, "stats": f.stats, "won": f.team == round_winner, "color": f.cosmetics.color, "boss": f.boss_id, "hp": clampf(f.hp / f.max_hp, 0.0, 1.0), "weapon": f.base_loadout[0]})
	return {"mode": mode, "winner": round_winner, "scores": _scores_str(), "players": ps, "wave": wave, "kos": enemy_kos, "time": arena.time, "time_all": fight_time, "endless": mode == "endless", "arena": arena.id, "mods": mods}

# ------------------------------------------------------------------ projectiles, blasts, props

func spawn_projectile(kind: String, p: Vector2, v: Vector2, who: Fighter, dmg: float, kb: float, effect: String) -> Projectile:
	if kind == "arc":
		_arc_shot(p, v, who, dmg, kb, effect)
		return null
	var q := Projectile.new()
	q.id = next_id; next_id = (next_id + 1) % 65000
	q.kind = kind; q.pos = p; q.prev = p; q.vel = v; q.rot = v.angle()
	q.life = Projectile.KINDS[kind].life
	q.dmg = dmg; q.kb = kb; q.effect = effect
	if who: q.owner_idx = who.idx; q.team = who.team
	projectiles.append(q)
	return q

func fighter_by(i: int) -> Fighter:
	for f in fighters: if f.idx == i: return f
	return null

func _arc_shot(p: Vector2, _v: Vector2, who: Fighter, dmg: float, kb: float, effect: String) -> void:
	# chain lightning: jumps to at most three targets
	var from := p
	var hit := {}
	for n in 3:
		var best: Fighter = null; var bd := 430.0 if n == 0 else 260.0
		for f in fighters:
			if f == who or f.dead or hit.has(f.idx) or not hostile(who, f): continue
			var d: Vector2 = f.center() - from
			if n == 0 and signf(d.x) != who.dir: continue
			if d.length() < bd: bd = d.length(); best = f
		if best == null:
			if n == 0: fx("arc", from, {"x": from.x + who.dir * 260.0, "y": from.y + rng.randf_range(-60, 60)})
			break
		fx("arc", from, {"x": best.center().x, "y": best.center().y})
		hit[best.idx] = true
		best.take_hit(dmg * pow(0.7, n), Vector2(who.dir * 260.0 * kb, -160.0), effect, who, best.center())
		from = best.center()

func _tick_projectiles(dt: float) -> void:
	var sp := get_world_2d().direct_space_state
	for q in projectiles.duplicate():
		var k: Dictionary = Projectile.KINDS[q.kind]
		q.age += dt
		q.prev = q.pos
		var own := fighter_by(q.owner_idx)
		if q.stuck_to != null and not is_instance_valid(q.stuck_to): q.stuck_to = null
		if q.stuck_to != null:
			q.pos = (q.stuck_to as Node2D).position + q.stuck_off.rotated((q.stuck_to as Node2D).rotation)
		else:
			q.vel.y += k.grav * dt
			if k.has("returns") and q.age > 0.45 and own:
				q.vel = q.vel.move_toward((own.center() - q.pos).normalized() * 1050.0, 3600.0 * dt)
				if q.pos.distance_to(own.center()) < 40.0: q.dead = true
				if q.age - dt <= 0.45: q.hits = {}
			var to: Vector2 = q.pos + q.vel * dt
			var mask := 1 | 4 | (8 if q.vel.y > 0 and k.has("bounce") else 0)
			if not k.has("returns") and q.kind != "vortex":
				var h := sp.intersect_ray(PhysicsRayQueryParameters2D.create(q.pos, to, mask))
				if h:
					to = h.position + h.normal * 2.0
					for pr in props: if pr.hp > 0 and pr.body == h.collider: damage_prop(pr, q.dmg, own); if pr.hp > 0: pr.body.apply_central_impulse(q.vel.normalized() * 260.0 * q.kb)
					if k.has("bounce"):
						q.vel = q.vel.bounce(h.normal) * k.bounce
					elif k.has("stick"): q.stuck_to = h.collider; q.stuck_off = to - (h.collider as Node2D).position; q.vel = Vector2.ZERO
					elif q.kind != "flame": q.dead = true; fx("proj_hit", to, {"k": q.kind})
			q.pos = to
			if q.vel.length() > 20.0: q.rot = q.vel.angle()
		if k.has("pull"):
			for f in fighters:
				if f.dead or (own and not hostile(own, f)) or f.is_boss: continue
				var d: Vector2 = q.pos - f.center()
				if d.length() < k.pull: f.push(d.normalized() * 3000.0 * (1.0 - d.length() / k.pull * 0.5))
			for pr in props: if pr.hp > 0 and pr.body.position.distance_to(q.pos) < k.pull: pr.body.linear_velocity += (q.pos - pr.body.position).normalized() * 40.0
		if state == "fight" and not q.dead and q.stuck_to == null:
			for f in fighters:
				if f.dead or q.hits.has(f.idx) or (own and not hostile(own, f)) or (own == null and q.team == f.team): continue
				var h: Array = f.hit_info(q.prev, q.pos)
				if h[0] < k.r:
					if k.has("stick"):
						q.stuck_to = f.parts[h[1]]; q.stuck_off = (q.pos - f.parts[h[1]].position).rotated(-f.parts[h[1]].rotation); q.hits[f.idx] = true
						fx("splat", q.pos); break
					q.hits[f.idx] = true
					if f.blocking and own and signf(q.pos.x - f.center().x) == f.dir and f.block_t < 0.16 and not k.has("boom"):
						q.vel = -q.vel * 1.2; q.owner_idx = f.idx; q.team = f.team; q.hits = {f.idx: true}; q.age = 0.0
						f.stats.blocks += 1
						fx("parry", q.pos); break
					var head: bool = h[1] == 1
					var done := 0.0
					if not k.has("boom"):
						done = f.take_hit(q.dmg * (1.3 if head else 1.0), q.vel.normalized() * 420.0 * q.kb + Vector2(0, -120 * q.kb), q.effect, own, h[2], h[1])
						if done > 0.0:
							if head and own: own.stats.headshots += 1
							fx("hit", h[2], {"c": "ffffff", "d": done, "h": head})
					if not k.has("pierce"): q.dead = true; break
		if q.age > q.life: q.dead = true
		if q.pos.y > Arena.KILL_Y + 200: q.dead = true; k = {}
		if q.dead:
			projectiles.erase(q)
			if k.has("boom"): explode(q.pos, k.boom, q.dmg, q.kb, own, q.effect)

func explode(p: Vector2, r: float, dmg: float, kb: float, who: Fighter, effect := "none") -> void:
	fx("boom", p, {"r": r})
	for f in fighters:
		if f.dead or (who and f != who and not hostile(who, f)): continue
		var d: float = maxf(0.0, f.dist_to_segment(p, p))
		if d < r:
			var fall := 1.0 - d / r * 0.65
			var dirv: Vector2 = (f.center() + Vector2(0, -30) - p).normalized()
			f.take_hit(dmg * fall * (0.5 if f == who else 1.0), dirv * 560.0 * kb * fall, effect, who if f != who else null, f.center())
	for pr in props:
		if pr.hp > 0 and pr.body.position.distance_to(p) < r + 30:
			pr.body.apply_central_impulse((pr.body.position - p).normalized() * 700.0 * pr.body.mass)
			damage_prop(pr, dmg, who)

func shockwave(p: Vector2, r: float, dmg: float, kb: float, who: Fighter, effect: String) -> void:
	fx("shockwave", p, {"r": r, "e": effect})
	for f in fighters:
		if f == who or f.dead or not hostile(who, f): continue
		var d: Vector2 = f.center() - p
		if d.length() < r:
			f.take_hit(dmg, Vector2(signf(d.x if d.x != 0 else 1.0) * kb, -kb * 0.7), effect, who, f.center())
	for pr in props: if pr.hp > 0 and pr.body.position.distance_to(p) < r: damage_prop(pr, dmg, who); if pr.hp > 0: pr.body.apply_central_impulse((pr.body.position - p).normalized() * 500.0 * pr.body.mass)

func dash_strike(who: Fighter, dmg: float) -> void:
	for n in 5:
		after(0.04 + n * 0.05, func():
			if not is_instance_valid(who): return
			for f in fighters:
				if f != who and not f.dead and hostile(who, f) and not who.atk_hits.has(f.idx) and f.dist_to_segment(who.center(), who.center() - Vector2(who.dir * 80, 0)) < 34.0:
					who.atk_hits[f.idx] = true
					f.take_hit(dmg, Vector2(who.dir * 820, -420), "none", who, f.center())
					fx("hit_heavy", f.center(), {"c": "ffc400", "d": dmg, "h": false}))

func damage_prop(pr: Dictionary, dmg: float, who: Fighter) -> void:
	if pr.hp <= 0: return
	pr.hp -= dmg
	if pr.hp > 0:
		fx("prop_hit", pr.body.position); return
	var p: Vector2 = pr.body.position
	fx("prop_break", p, {"k": pr.kind})
	pr.body.queue_free()
	pr.body = null
	if pr.kind == "barrel": after(0.05, func(): explode(p, 170.0, 24.0, 1.8, who if is_instance_valid(who) else null, "burn"))
	elif items and rng.randf() < 0.45:
		_add_drop(p)
		# now and then a crate hides one of the secret weapons
		if rng.randf() < 0.14: drops[-1].w = WeaponDB.secrets()[rng.randi() % WeaponDB.secrets().size()]; fx("secret", p, {})

func _new_drop(w: String, p: Vector2, v: Vector2, t: float) -> Dictionary:
	var d := {"id": next_id, "pos": p, "prev": p, "vel": v, "rot": 0.0, "av": 0.0, "w": w, "t": t, "ground": false, "chute": false, "hot": false, "owner": -1, "home": -1, "wait": 0.0, "ammo": -1, "dir": 1.0}
	next_id = (next_id + 1) % 65000
	if drops.size() >= 14:
		for q in drops: if q.home < 0 and not q.hot: drops.erase(q); break
	drops.append(d)
	return d

func _add_drop(p: Vector2) -> void:
	var pool := WeaponDB.fair(); pool.erase("fists")
	_new_drop(pool[rng.randi() % pool.size()], p, Vector2.ZERO, 16.0).chute = true

## The nearest weapon on the floor this fighter can grab.
func near_drop(f: Fighter) -> Variant:
	var best = null; var bd := 84.0 * maxf(1.0, f.size)
	for d in drops:
		if d.get("hot", false) or d.get("wait", 0.0) > 0.0 and d.get("owner", -1) == f.idx: continue
		var l: float = f.center().distance_to(d.pos)
		if l < bd: bd = l; best = d
	return best

func take_drop(f: Fighter, d: Dictionary) -> void:
	if not drops.has(d): return
	var s := mini(f.slot, 1)
	if f.weapon == "fists":
		if f.loadout[s] != "fists": s = 1 - s if f.loadout[1 - s] == "fists" else s
	else: drop_weapon(f, Vector2(-f.dir * 120.0, -200.0), -1)
	f.loadout[s] = d.w; f.slot = s; f.weapon = d.w
	f.ammo[d.w] = d.ammo if d.ammo >= 0 else int(WeaponDB.ALL[d.w].get("ammo", 0))
	fx("pickup", d.pos, {"w": d.w, "i": f.idx})
	if WeaponDB.ALL[d.w].has("secret") and not f.is_bot: secret_found.emit(d.w)
	drops.erase(d)

## Lets go of the weapon in hand. home = fighter who gets it back when nobody picks it up, or -1.
func drop_weapon(f: Fighter, v: Vector2, home: int) -> Dictionary:
	if f.weapon == "fists": return {}
	var d := _new_drop(f.weapon, f.hand(), v, 9.0 if home >= 0 else 13.0)
	d.rot = -f.wang if f.dir > 0 else PI + f.wang; d.av = f.dir * rng.randf_range(4.0, 11.0); d.owner = f.idx; d.home = home; d.wait = 0.5; d.dir = f.dir
	if WeaponDB.ALL[f.weapon].has("proj"): d.ammo = int(f.ammo.get(f.weapon, 0))
	for i in 2: if f.loadout[i] == f.weapon: f.loadout[i] = "fists"; break
	f.weapon = "fists"; f.slot = 2 if f.loadout[0] != "fists" or f.loadout[1] != "fists" else 0
	return d

## Hurls the weapon in hand. It hurts whoever it hits, bounces and stays on the floor for anyone to take.
func throw_weapon(f: Fighter) -> void:
	var w: Dictionary = WeaponDB.get_w(f.weapon)
	f._auto_aim({"proj": 1, "speed": 1100.0, "swing": "throw"} if not w.has("proj") else w)
	var v := Vector2(f.dir * cos(f.aim), -sin(f.aim) - 0.1).normalized() * (1250.0 - float(w.weight) * 380.0)
	var d := drop_weapon(f, v, f.idx)
	if d.is_empty(): return
	d.pos = f.center() + Vector2(f.dir * 34, -18) * f.size; d.prev = d.pos; d.hot = true; d.dmg = (7.0 + float(w.dmg) * (0.85 if not w.has("proj") else 0.35)) * f.damage_mul
	d.hits = {f.idx: true}; d.fx = w.fx; d.kb = float(w.kb)
	if w.swing == "thrust": d.av = 0.0; d.rot = v.angle(); d.straight = true
	else: d.av = f.dir * 17.0
	f.atk = "special"; f.mv = "toss"; f.atk_t = 0.0; f.atk_dur = 0.3; f.stats.throws = int(f.stats.get("throws", 0)) + 1
	fx("throw", d.pos, {})

func _drop_hits(d: Dictionary) -> void:
	var own := fighter_by(d.owner)
	for f in fighters:
		if f.dead or d.hits.has(f.idx) or own and not hostile(own, f): continue
		var h: Array = f.hit_info(d.prev, d.pos)
		if h[0] > 17.0 * weapon_scale: continue
		d.hits[f.idx] = true
		if f.blocking and f.block_t < 0.26 and signf(d.pos.x - f.center().x) == f.dir:
			d.vel = -d.vel; d.owner = f.idx; d.hits = {f.idx: true}; d.av = -d.av; f.stats.blocks += 1; f.counter_t = 0.9; fx("parry", d.pos); return
		var done: float = f.take_hit(d.dmg * (1.3 if h[1] == 1 else 1.0), d.vel.normalized() * 420.0 * d.kb + Vector2(0, -150), d.fx, own, h[2], h[1])
		if done > 0.0: fx("hit_heavy", h[2], {"c": WeaponDB.get_w(d.w).color, "d": done, "h": h[1] == 1})
		d.hot = false; d.straight = false; d.vel = Vector2(-d.vel.x * 0.22, -260.0); d.av = -signf(d.vel.x) * 9.0
		return

func _tick_drops(dt: float) -> void:
	if items and state == "fight" and mode != "practice":
		next_drop -= dt
		if next_drop <= 0.0:
			next_drop = rng.randf_range(7.0, 12.0) * drop_every
			if drops.size() < (3 if drop_every >= 1.0 else 7): _add_drop(Vector2(rng.randf_range(-480, 480), -620))
	var sp := get_world_2d().direct_space_state
	for d in drops.duplicate():
		d.t -= dt; d.wait = maxf(0.0, d.wait - dt); d.prev = d.pos
		if not d.ground or tick_n % 8 == 0:
			var was: bool = d.ground
			d.vel.y += (500.0 if d.chute else float(arena.data.gravity) * (0.45 if d.get("straight", false) else 0.8)) * dt
			if d.chute: d.vel.y = minf(d.vel.y, 190.0)
			var step_v: Vector2 = d.vel * dt if not was else Vector2(0, 6)
			var h := sp.intersect_ray(PhysicsRayQueryParameters2D.create(d.pos, d.pos + step_v + step_v.normalized() * 14.0, 1 | 4 | (8 if step_v.y > 0.0 else 0)))
			d.ground = false
			if h:
				if d.hot:
					for pr in props: if pr.hp > 0 and pr.body == h.collider: pr.body.apply_central_impulse(d.vel * 0.5 * pr.body.mass); damage_prop(pr, d.dmg, fighter_by(d.owner))
					if d.vel.length() > 300.0: fx("clang", h.position)
				d.hot = false; d.straight = false
				if h.normal.y < -0.5 and (was or d.chute or d.vel.length() < 260.0):
					d.ground = true; d.chute = false; d.vel = Vector2.ZERO; d.pos = h.position + Vector2(0, -14); d.rot = 0.0 if cos(d.rot) >= 0.0 else PI; d.av = 0.0
				else: d.vel = d.vel.bounce(h.normal) * 0.42; d.vel.x *= 0.8; d.av *= 0.6; d.pos = h.position + h.normal * 14.0
			elif not was: d.pos += step_v
			else: d.vel = Vector2.ZERO
			if d.get("straight", false): d.rot = d.vel.angle()
			else: d.rot += d.av * dt
		if d.hot and state == "fight": _drop_hits(d)
		if d.t <= 0.0 or d.pos.y > Arena.KILL_Y or absf(d.pos.x) > Arena.KILL_X:
			drops.erase(d); _send_home(d); continue
		if state != "fight" or d.hot: continue
		# empty hands take a weapon by walking over it; with a weapon in hand you press the action button
		for f in fighters:
			if f.dead or f.limp or f.is_boss or f.atk != "" or f.weapon != "fists" or f.holding or d.wait > 0.0 and d.owner == f.idx: continue
			if f.slot == 2 and f.loadout[0] != "fists" and f.loadout[1] != "fists": continue
			if f.center().distance_to(d.pos) < 78.0 * maxf(1.0, f.size): take_drop(f, d); break

## A lost weapon that nobody took goes back to its owner.
func _send_home(d: Dictionary) -> void:
	if d.home < 0: return
	var f := fighter_by(d.home)
	if f == null or f.dead: return
	for i in 2:
		if f.loadout[i] == "fists":
			f.loadout[i] = d.w; if d.ammo >= 0: f.ammo[d.w] = maxi(int(d.ammo), 2)
			if f.weapon == "fists": f.slot = i; f.weapon = d.w
			fx("pickup", f.center(), {"w": d.w, "i": f.idx}); return

# ------------------------------------------------------------------ events and snapshots

func fx(n: String, p: Vector2, d: Dictionary = {}) -> void:
	if role == Role.SERVER: _event(n, p, d)
	else: fx_event.emit(n, p, d)

func _event(n: String, p: Vector2, d: Dictionary) -> void:
	if role == Role.SERVER: events.append([n, int(p.x), int(p.y), d])

const STATES := ["countdown", "fight", "roundend", "matchend"]

func snapshot() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(1)
	b.put_float(tick_n / 60.0); b.put_float(arena.time); b.put_u8(STATES.find(state)); b.put_float(state_t); b.put_float(round_t)
	b.put_u8(wave); b.put_u8(maxi(wave_left, 0))
	b.put_u8(fighters.size())
	for f in fighters:
		b.put_u8(f.idx); b.put_u16(int(clampf(f.hp, 0, 6000) * 10)); b.put_u8(int(f.energy))
		b.put_u16((1 if f.dead else 0) | (2 if f.limp else 0) | (4 if f.blocking else 0) | (8 if f.dir > 0 else 0) | (16 if f.burn > 0 else 0) | (32 if f.frost > 0 else 0) | (64 if f.frozen > 0 else 0) | (128 if f.shock > 0 else 0) | (256 if f.float_t > 0 else 0) | (512 if f.atk != "" else 0) | (1024 if f.winning else 0) | (2048 if f.dash_t > 0 else 0) | (4096 if f.flash > 0.5 else 0) | (8192 if f.grounded else 0) | (16384 if f.held_by else 0) | (32768 if f.holding else 0))
		b.put_u8(WeaponDB.index_of(f.weapon)); b.put_u8(int(f.ammo.get(f.weapon, 0))); b.put_16(int(f.wang * 1000))
		for i in 10:
			var p: Node2D = f.parts[i]
			b.put_16(clampi(int(p.position.x * 4), -32000, 32000)); b.put_16(clampi(int(p.position.y * 4), -32000, 32000)); b.put_16(int(wrapf(p.rotation, -PI, PI) * 10000))
	b.put_u8(mini(projectiles.size(), 255))
	for i in mini(projectiles.size(), 255):
		var q: Projectile = projectiles[i]
		b.put_u16(q.id); b.put_u8(Projectile.KINDS.keys().find(q.kind)); b.put_16(clampi(int(q.pos.x * 4), -32000, 32000)); b.put_16(clampi(int(q.pos.y * 4), -32000, 32000)); b.put_16(int(wrapf(q.rot, -PI, PI) * 10000))
	b.put_u8(drops.size())
	for d in drops: b.put_u8(WeaponDB.index_of(d.w)); b.put_16(clampi(int(d.pos.x * 4), -32000, 32000)); b.put_16(clampi(int(d.pos.y * 4), -32000, 32000)); b.put_16(int(wrapf(d.rot, -PI, PI) * 10000)); b.put_u16(int(d.id)); b.put_u8((1 if d.chute else 0) | (2 if d.ground else 0) | (4 if d.hot else 0))
	b.put_u16(arena.floor_mask())
	b.put_u8(props.size())
	for p in props:
		b.put_u8(1 if p.hp > 0 else 0)
		if p.hp > 0: b.put_16(clampi(int(p.body.position.x * 4), -32000, 32000)); b.put_16(clampi(int(p.body.position.y * 4), -32000, 32000)); b.put_16(int(wrapf(p.body.rotation, -PI, PI) * 10000))
	b.put_utf8_string(JSON.stringify(events) if events.size() else "")
	events.clear()
	return b.data_array

static func parse_snapshot(data: PackedByteArray) -> Dictionary:
	var b := StreamPeerBuffer.new()
	b.data_array = data
	b.get_u8()
	var s := {"t": b.get_float(), "at": b.get_float(), "state": STATES[mini(b.get_u8(), 3)], "state_t": b.get_float(), "round_t": b.get_float(), "wave": b.get_u8(), "left": b.get_u8(), "f": {}, "p": {}, "d": [], "props": []}
	for n in b.get_u8():
		var i := b.get_u8()
		var f := {"hp": b.get_u16() / 10.0, "en": b.get_u8(), "fl": b.get_u16(), "w": b.get_u8(), "am": b.get_u8(), "wa": b.get_16() / 1000.0}
		var pose := PackedVector3Array()
		for k in 10: pose.append(Vector3(b.get_16() / 4.0, b.get_16() / 4.0, b.get_16() / 10000.0))
		f.pose = pose
		s.f[i] = f
	for n in b.get_u8():
		var id := b.get_u16()
		s.p[id] = [b.get_u8(), b.get_16() / 4.0, b.get_16() / 4.0, b.get_16() / 10000.0]
	for n in b.get_u8(): s.d.append([b.get_u8(), b.get_16() / 4.0, b.get_16() / 4.0, b.get_16() / 10000.0, b.get_u16(), b.get_u8()])
	s.floors = b.get_u16()
	for n in b.get_u8():
		if b.get_u8(): s.props.append([b.get_16() / 4.0, b.get_16() / 4.0, b.get_16() / 10000.0])
		else: s.props.append(null)
	var ev := b.get_utf8_string()
	s.ev = JSON.parse_string(ev) if ev != "" else []
	return s

# ------------------------------------------------------------------ client playback

var snaps: Array = []
var play_t := -1.0
const DELAY := 0.1

func push_snapshot(data: PackedByteArray) -> void:
	var s := parse_snapshot(data)
	if snaps.size() and s.t < snaps[-1].t: snaps.clear(); play_t = -1.0
	snaps.append(s)
	if snaps.size() > 60: snaps.pop_front()

func client_process(dt: float) -> void:
	if snaps.is_empty(): return
	var newest: float = snaps[-1].t
	if play_t < 0.0: play_t = newest - DELAY
	play_t += dt
	var drift := (newest - DELAY) - play_t
	play_t = newest - DELAY if absf(drift) > 0.5 else play_t + drift * minf(1.0, dt * 4.0)
	while snaps.size() > 2 and snaps[1].t <= play_t:
		_client_events(snaps[0]); snaps.pop_front()
	var a: Dictionary = snaps[0]
	_client_events(a)
	var b: Dictionary = snaps[1] if snaps.size() > 1 else a
	var k := clampf((play_t - a.t) / maxf(b.t - a.t, 0.001), 0.0, 1.0)
	arena.time = lerpf(a.at, b.at, k) if b.at >= a.at else b.at
	arena.advance(0.0)
	state = a.state; state_t = a.state_t; round_t = a.round_t; wave = a.wave; wave_left = a.left
	for f in fighters:
		if not a.f.has(f.idx): continue
		var fa: Dictionary = a.f[f.idx]; var fb: Dictionary = b.f.get(f.idx, fa)
		f.hp = fa.hp; f.energy = fa.en; f.weapon = WeaponDB.by_index(fa.w); f.ammo[f.weapon] = fa.am; f.wang = lerpf(fa.wa, fb.wa, k)
		var fl: int = fa.fl
		f.dead = fl & 1; f.limp = bool(fl & 2); f.blocking = bool(fl & 4); f.dir = 1.0 if fl & 8 else -1.0
		f.burn = 1.0 if fl & 16 else 0.0; f.frost = 1.0 if fl & 32 else 0.0; f.frozen = 1.0 if fl & 64 else 0.0; f.shock = 1.0 if fl & 128 else 0.0
		f.float_t = 1.0 if fl & 256 else 0.0; f.atk = "light" if fl & 512 else ""; f.winning = bool(fl & 1024); f.dash_t = 1.0 if fl & 2048 else 0.0; f.flash = 1.0 if fl & 4096 else maxf(0.0, f.flash - dt * 5); f.grounded = bool(fl & 8192); f.net_hold = bool(fl & 32768)
		for i in 10:
			var pa: Vector3 = fa.pose[i]; var pb: Vector3 = fb.pose[i]
			var far := Vector2(pa.x, pa.y).distance_to(Vector2(pb.x, pb.y)) > 300.0
			var kk := 0.0 if far else k
			f.parts[i].position = Vector2(lerpf(pa.x, pb.x, kk), lerpf(pa.y, pb.y, kk)); f.parts[i].rotation = lerp_angle(pa.z, pb.z, kk)
		f.store_pose(); f.store_pose()
	projectiles.clear()
	for id in a.p:
		var pa: Array = a.p[id]; var pb: Array = b.p.get(id, pa)
		var q := Projectile.new()
		q.id = id; q.kind = Projectile.KINDS.keys()[mini(pa[0], Projectile.KINDS.size() - 1)]
		q.pos = Vector2(lerpf(pa[1], pb[1], k), lerpf(pa[2], pb[2], k)); q.prev = q.pos; q.rot = lerp_angle(pa[3], pb[3], k)
		projectiles.append(q)
	drops.clear()
	arena.set_floor_mask(a.floors)
	for d in a.d:
		var e: Array = d
		for q in b.d: if q[4] == d[4]: e = q; break
		drops.append({"pos": Vector2(lerpf(d[1], e[1], k), lerpf(d[2], e[2], k)), "rot": lerp_angle(d[3], e[3], k), "w": WeaponDB.by_index(d[0]), "t": 9.0, "chute": bool(d[5] & 1), "ground": bool(d[5] & 2), "hot": bool(d[5] & 4)})
	for i in mini(props.size(), a.props.size()):
		if a.props[i] == null: props[i].hp = 0
		else: props[i].hp = 1; props[i].body.position = Vector2(a.props[i][0], a.props[i][1]); props[i].body.rotation = a.props[i][2]

func _client_events(s: Dictionary) -> void:
	for e in s.ev:
		var p := Vector2(e[1], e[2])
		match e[0]:
			"spawn": if fighter_by(int(e[3].idx)) == null: add_fighter(e[3], p)
			"despawn":
				var f := fighter_by(int(e[3].idx))
				if f: fighters.erase(f); f.queue_free()
			"round":
				round_winner = int(e[3].w)
				for k in e[3].s: scores[int(k)] = int(e[3].s[k])
				fx_event.emit(e[0], p, e[3])
			"next_round": round_no = int(e[3].n); fx_event.emit(e[0], p, e[3])
			_: fx_event.emit(e[0], p, e[3])
	s.ev = []
