class_name BotBrain
extends RefCounted
## Computer opponent. Presses the same buttons a player does; skill 0..1 sets reaction time and accuracy.

var f: Fighter
var m: Match
var skill := 0.5
var t := 0.0
var want_x := 0.0
var want_y := 0.0
var btn := 0
var strafe := 0.0
var strafe_t := 0.0
var block_t := 0.0
var jump_cd := 0.0

func _init(fighter: Fighter, mt: Match, s: float) -> void:
	f = fighter; m = mt; skill = clampf(s, 0.0, 1.0)

func think(dt: float) -> void:
	t -= dt; block_t -= dt; strafe_t -= dt; jump_cd -= dt
	var out := btn & ~(Fighter.JUMP | Fighter.ATTACK | Fighter.HEAVY | Fighter.SWAP | Fighter.SPECIAL)
	if t <= 0.0:
		t = lerpf(0.34, 0.07, skill) * m.rng.randf_range(0.8, 1.25)
		btn = _decide()
		out = btn
	f.feed(want_x, want_y, out)

func _decide() -> int:
	var b := 0
	var p := f.center()
	var a := m.arena
	want_y = 0.0
	# recover from falling off
	var safe := a.ground_below(p.x, p.y, 500.0)
	if not safe and not f.grounded:
		var tx := _nearest_ground(p)
		want_x = signf(tx - p.x)
		if f.torso.linear_velocity.y > 60.0: b |= Fighter.JUMP
		return b
	var e := m.nearest_enemy(f)
	if e == null:
		want_x = 0.0 if absf(p.x) < 80 else -signf(p.x)
		return 0
	var d := e.center() - p
	var dist := d.length()
	var w: Dictionary = WeaponDB.get_w(f.weapon)
	var ranged: bool = w.has("proj")
	if strafe_t <= 0.0:
		strafe_t = m.rng.randf_range(0.5, 1.4)
		strafe = m.rng.randf_range(-1.0, 1.0)
	var reach: float = (float(w.reach) + 62.0) * f.size
	# movement
	if ranged:
		var ideal := 150.0 if w.proj == "flame" else (260.0 if w.proj in ["pellet", "arc"] else 420.0)
		if absf(d.x) > ideal * 1.25: want_x = signf(d.x)
		elif absf(d.x) < ideal * 0.45: want_x = -signf(d.x)
		else: want_x = strafe * 0.8
	else:
		if absf(d.x) > reach * 0.85: want_x = signf(d.x)
		else: want_x = strafe * 0.5 if m.rng.randf() < 0.5 else 0.0
	if f.hp < f.max_hp * 0.25 and m.rng.randf() < 0.25 * skill: want_x = -signf(d.x)
	# pickup
	if m.drops.size() and (w.has("proj") and int(f.ammo.get(f.weapon, 0)) < 2 or f.weapon == "fists"):
		want_x = signf(m.drops[0].pos.x - p.x)
	# jumping
	if d.y < -95.0 and jump_cd <= 0.0 and absf(d.x) < 420.0: b |= Fighter.JUMP; jump_cd = 0.42
	if d.y > 130.0 and f.grounded and f.ground_obj is CollisionObject2D and f.ground_obj.collision_layer == 8: want_y = 1.0
	if m.rng.randf() < 0.05: b |= Fighter.JUMP
	# do not walk into gaps
	if f.grounded and absf(want_x) > 0.1:
		var look := p.x + signf(want_x) * 75.0
		if not a.ground_below(look, p.y, 420.0):
			if a.ground_below(p.x + signf(want_x) * 330.0, p.y - 60.0, 420.0): b |= Fighter.JUMP
			else: want_x = -want_x * 0.6
	# hazards
	if m.rng.randf() < 0.35 + skill * 0.65:
		if a.danger_at(p):
			var l := a.danger_at(p + Vector2(-150, 0)); var r := a.danger_at(p + Vector2(150, 0))
			if not l and a.ground_below(p.x - 150, p.y, 400.0): want_x = -1.0
			elif not r and a.ground_below(p.x + 150, p.y, 400.0): want_x = 1.0
			b |= Fighter.JUMP
		elif absf(want_x) > 0.1 and a.danger_at(p + Vector2(signf(want_x) * 95.0, 0)):
			want_x = 0.0
			if m.rng.randf() < 0.4: b |= Fighter.JUMP; want_x = signf(d.x)
	# block incoming
	if e.atk != "" and dist < 190.0 and m.rng.randf() < skill * 0.42: block_t = 0.28
	for q in m.projectiles:
		if q.team != f.team and q.pos.distance_to(p) < 210.0 and q.vel.dot(p - q.pos) > 0 and m.rng.randf() < skill * 0.3: block_t = 0.22; f.dir = signf(q.pos.x - p.x)
	if block_t > 0.0 and f.grounded: return b | Fighter.BLOCK
	# attack
	if f.energy >= 100.0 and (dist < 210.0 or f.cosmetics.style == "medic" and f.hp < f.max_hp * 0.6) and m.rng.randf() < 0.2 + skill * 0.5: return b | Fighter.SPECIAL
	if ranged:
		if absf(d.y) < 330.0 and dist < 900.0 and m.rng.randf() < 0.3 + skill * 0.6: b |= Fighter.HEAVY if m.rng.randf() < 0.18 else Fighter.ATTACK
		if dist < 90.0 and m.rng.randf() < 0.25: b |= Fighter.SWAP
	elif dist < reach * 1.15 and absf(d.y) < reach:
		if m.rng.randf() < 0.35 + skill * 0.6: b |= Fighter.HEAVY if e.limp or m.rng.randf() < 0.3 else Fighter.ATTACK
	elif dist > 480.0 and m.rng.randf() < 0.06 and WeaponDB.get_w(f.loadout[0]).has("proj") != WeaponDB.get_w(f.loadout[1]).has("proj"): b |= Fighter.SWAP
	if f.weapon == "fists" and (f.loadout[0] != "fists") and m.rng.randf() < 0.3: b |= Fighter.SWAP
	return b

func _nearest_ground(p: Vector2) -> float:
	var best := 0.0; var bd := 1e9
	for s in m.arena.data.solids:
		if s[1] < p.y - 260.0: continue
		var x := clampf(p.x, s[0] + 40.0, s[0] + s[2] - 40.0)
		if absf(x - p.x) < bd: bd = absf(x - p.x); best = x
	return best
