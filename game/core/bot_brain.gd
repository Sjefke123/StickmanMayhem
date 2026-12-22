class_name BotBrain
extends RefCounted
## Computer opponent. Presses the same buttons a player does; skill 0..1 sets reaction time and accuracy,
## the type decides how it likes to fight.

## agg: wants to attack    guard: blocks    dodge: rolls away    seek: goes for weapons on the floor
## grab: grabs and throws  heavy: share of heavy attacks          jump: hops around   gap: distance it likes, factor
const TYPES := {
	"balanced": {"name": "Balanced", "agg": 1.0, "guard": 1.0, "dodge": 1.0, "seek": 1.0, "grab": 1.0, "heavy": 0.3, "jump": 1.0, "gap": 1.0},
	"aggressive": {"name": "Aggressive", "agg": 1.45, "guard": 0.35, "dodge": 0.6, "seek": 0.6, "grab": 1.5, "heavy": 0.4, "jump": 1.2, "gap": 0.7},
	"defensive": {"name": "Defensive", "agg": 0.75, "guard": 1.9, "dodge": 0.8, "seek": 1.0, "grab": 0.8, "heavy": 0.35, "jump": 0.6, "gap": 1.25},
	"fast": {"name": "Fast", "agg": 1.25, "guard": 0.4, "dodge": 1.6, "seek": 0.9, "grab": 0.6, "heavy": 0.12, "jump": 2.2, "gap": 0.9},
	"heavy": {"name": "Heavy", "agg": 0.9, "guard": 0.9, "dodge": 0.15, "seek": 0.8, "grab": 1.8, "heavy": 0.75, "jump": 0.4, "gap": 0.9},
	"weapon": {"name": "Weapon Specialist", "agg": 1.0, "guard": 0.8, "dodge": 0.8, "seek": 3.0, "grab": 0.4, "heavy": 0.35, "jump": 1.0, "gap": 1.05},
	"dodger": {"name": "Dodging Specialist", "agg": 0.9, "guard": 0.3, "dodge": 3.2, "seek": 0.8, "grab": 0.7, "heavy": 0.25, "jump": 1.6, "gap": 1.2},
}

var f: Fighter
var m: Match
var skill := 0.5
var kind := "balanced"
var k: Dictionary
var t := 0.0
var want_x := 0.0
var want_y := 0.0
var btn := 0
var strafe := 0.0
var strafe_t := 0.0
var block_t := 0.0
var jump_cd := 0.0
var grab_cd := 1.0

func _init(fighter: Fighter, mt: Match, s: float, type := "") -> void:
	f = fighter; m = mt; skill = clampf(s, 0.0, 1.0)
	kind = type if TYPES.has(type) else TYPES.keys()[mt.rng.randi() % TYPES.size()]
	k = TYPES[kind]

func think(dt: float) -> void:
	t -= dt; block_t -= dt; strafe_t -= dt; jump_cd -= dt; grab_cd -= dt
	var out := btn & Fighter.BLOCK
	if t <= 0.0:
		t = lerpf(0.34, 0.07, skill) * m.rng.randf_range(0.8, 1.25)
		btn = _decide()
		out = btn
	f.feed(want_x, want_y, out)

func _chance(p: float) -> bool: return m.rng.randf() < p

## Prefers the enemy that hurts a team mate, and leaves an enemy alone that a team mate already handles.
func _target() -> Fighter:
	var best: Fighter = null; var bs := 1e9
	for o in m.fighters:
		if o == f or o.dead or not m.hostile(f, o): continue
		var s: float = o.center().distance_to(f.center())
		for a in m.fighters:
			if a == f or a.dead or a.team != f.team: continue
			var d: float = a.center().distance_to(o.center())
			if d < 130.0: s += 170.0
			if d < 150.0 and (o.atk != "" or o.holding == a) and a.hp < a.max_hp * 0.5: s -= 420.0
		if s < bs: bs = s; best = o
	return best

func _decide() -> int:
	var b := 0
	var p := f.center()
	var a := m.arena
	want_y = 0.0
	if f.holding:
		# throw towards the nearest edge, or simply forwards
		var edge := 1.0 if a.ground_below(p.x - 330.0, p.y, 500.0) and not a.ground_below(p.x + 330.0, p.y, 500.0) else (-1.0 if not a.ground_below(p.x - 330.0, p.y, 500.0) else f.dir)
		want_x = edge * 0.9; want_y = -0.35
		return Fighter.GRAB if _chance(0.5 + skill * 0.4) else 0
	# recover from falling off
	if not f.grounded and not a.ground_below(p.x, p.y, 500.0):
		want_x = signf(_nearest_ground(p) - p.x)
		if f.torso.linear_velocity.y > 60.0 or f.wall != 0.0:
			# let go in between, or the second press does not count
			if jump_cd <= 0.0: b |= Fighter.JUMP; jump_cd = 0.16
			if f.air_jumps <= 0 and f.air_upper and _chance(0.3 + skill * 0.7): want_y = -1.0; b = Fighter.HEAVY
		return b
	var e := _target()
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
	var reach: float = (float(w.reach) * f.wscale + 62.0) * f.size
	# movement
	if ranged:
		var ideal: float = (150.0 if w.proj == "flame" else (260.0 if w.proj in ["pellet", "arc"] else 420.0)) * k.gap
		if absf(d.x) > ideal * 1.25: want_x = signf(d.x)
		elif absf(d.x) < ideal * 0.45: want_x = -signf(d.x)
		else: want_x = strafe * 0.8
	elif kind == "defensive" and dist < 260.0 and e.atk == "" and f.counter_t <= 0.0 and _chance(0.45): want_x = -signf(d.x) * 0.5 if dist < 150.0 else 0.0
	else:
		if absf(d.x) > reach * 0.85: want_x = signf(d.x)
		else: want_x = strafe * 0.5 if _chance(0.5) else 0.0
	if f.hp < f.max_hp * 0.25 and _chance(0.25 * skill / maxf(k.agg, 0.5)): want_x = -signf(d.x)
	# do not stand in a team mate
	for o in m.fighters:
		if o != f and not o.dead and o.team == f.team and absf(o.center().x - p.x) < 46.0 and absf(o.center().y - p.y) < 60.0: want_x = signf(p.x - o.center().x + (0.1 if f.idx % 2 else -0.1)); break
	# weapons on the floor
	var bare: bool = f.weapon == "fists" or ranged and int(f.ammo.get(f.weapon, 0)) < 2
	var near = m.near_drop(f)
	if near != null and (bare or kind == "weapon" and _worth(near.w) > _worth(f.weapon) + 3.0) and f.atk == "":
		return Fighter.GRAB
	if bare or k.seek > 2.0:
		var q := _best_drop(p, dist, bare)
		if not q.is_empty():
			want_x = signf(q.pos.x - p.x) if absf(q.pos.x - p.x) > 26.0 else 0.0
			if q.pos.y < p.y - 80.0 and jump_cd <= 0.0 and absf(q.pos.x - p.x) < 260.0: b |= Fighter.JUMP; jump_cd = 0.5
			elif q.pos.y > p.y + 130.0 and _on_thin(): want_y = 1.0
	# jumping
	# up to somebody on a platform, but not after every jump of somebody who comes down again anyway
	if d.y < -95.0 and jump_cd <= 0.0 and absf(d.x) < 420.0:
		if e.grounded or absf(d.x) < 150.0 and f.grounded and _chance(0.3): b |= Fighter.JUMP; jump_cd = 0.42
		else: jump_cd = 0.12
	if d.y > 130.0 and _on_thin(): want_y = 1.0
	if f.grounded and _chance(0.022 * k.jump): b |= Fighter.JUMP
	# do not walk into gaps
	if f.grounded and absf(want_x) > 0.1:
		var look := p.x + signf(want_x) * 75.0
		if not a.ground_below(look, p.y, 420.0):
			if a.ground_below(p.x + signf(want_x) * 330.0, p.y - 60.0, 420.0): b |= Fighter.JUMP
			else: want_x = -want_x * 0.6
	# hazards
	if _chance(0.35 + skill * 0.65):
		if a.danger_at(p):
			var l := a.danger_at(p + Vector2(-150, 0)); var r := a.danger_at(p + Vector2(150, 0))
			if not l and a.ground_below(p.x - 150, p.y, 400.0): want_x = -1.0
			elif not r and a.ground_below(p.x + 150, p.y, 400.0): want_x = 1.0
			b |= Fighter.JUMP
		elif absf(want_x) > 0.1 and a.danger_at(p + Vector2(signf(want_x) * 95.0, 0)):
			want_x = 0.0
			if _chance(0.4): b |= Fighter.JUMP; want_x = signf(d.x)
	# incoming: roll through it or put the guard up
	var threat := e.atk != "" and dist < 190.0 * maxf(1.0, e.size)
	for q in m.projectiles:
		if q.team != f.team and q.pos.distance_to(p) < 230.0 and q.vel.dot(p - q.pos) > 0.0: threat = true; if _chance(skill * 0.3 * k.guard): block_t = 0.22; f.dir = signf(q.pos.x - p.x)
	for q in m.drops: if q.hot and q.owner != f.idx and q.pos.distance_to(p) < 230.0: threat = true
	if threat and f.dodge_cd <= 0.0 and _chance(skill * 0.2 * k.dodge):
		want_x = signf(d.x) if _chance(0.6) and f._floor_ahead(260.0) else -signf(d.x)
		return Fighter.DODGE
	if e.atk != "" and dist < 190.0 and _chance(skill * 0.42 * k.guard): block_t = 0.28
	if block_t > 0.0 and f.grounded: return b | Fighter.BLOCK
	# attack
	if f.energy >= 100.0 and (dist < 210.0 or f.cosmetics.style == "medic" and f.hp < f.max_hp * 0.6) and _chance(0.2 + skill * 0.5): return b | Fighter.SPECIAL
	var close: bool = absf(d.x) < 74.0 * maxf(f.size, e.size) and absf(d.y) < 70.0
	if close and grab_cd <= 0.0 and not e.is_boss and signf(d.x) == f.dir and _chance((0.10 + skill * 0.16 + (0.35 if e.blocking else 0.0)) * k.grab):
		grab_cd = 2.6; return Fighter.GRAB
	var hit := clampf((0.32 + skill * 0.55) * k.agg, 0.0, 0.97)
	if ranged:
		if absf(d.y) < 330.0 and dist < 900.0 and _chance(hit): b |= Fighter.HEAVY if _chance(0.18) else Fighter.ATTACK
		if dist < 90.0 and _chance(0.25): b |= Fighter.SWAP
	elif dist < reach * 1.15 and absf(d.y) < reach:
		if _chance(hit):
			if f.counter_t > 0.0 or e.limp or _chance(k.heavy):
				b |= Fighter.HEAVY
				if d.y < -50.0 or f.grounded and not e.limp and _chance(0.22): want_y = -1.0
			else:
				b |= Fighter.ATTACK
				if f.grounded and _chance(0.12 + skill * 0.08): want_y = 1.0; want_x = 0.0
	elif not f.grounded and dist < 230.0 and absf(d.y) < 110.0 and _chance(hit * 0.35): want_x = signf(d.x); b |= Fighter.HEAVY     # flying kick
	elif dist > 230.0 and dist < 620.0 and f.weapon != "fists" and absf(d.y) < 170.0 and grab_cd <= 0.0 and signf(d.x) == f.dir and f.loadout.count("fists") == 0 and _chance(0.02 + skill * 0.03): grab_cd = 6.0; return Fighter.GRAB  # throws its weapon
	elif dist > 480.0 and _chance(0.06) and WeaponDB.get_w(f.loadout[0]).has("proj") != WeaponDB.get_w(f.loadout[1]).has("proj"): b |= Fighter.SWAP
	if f.weapon == "fists" and (f.loadout[0] != "fists" or f.loadout[1] != "fists") and _chance(0.3): b |= Fighter.SWAP
	return b

func _on_thin() -> bool: return f.grounded and f.ground_obj is CollisionObject2D and f.ground_obj.collision_layer == 8

func _worth(id: String) -> float: var w := WeaponDB.get_w(id); return float(w.dmg) / float(w.cd) * 0.4 + float(w.reach) * 0.08

func _best_drop(p: Vector2, foe: float, bare: bool) -> Dictionary:
	var best := {}; var bs := 1e9
	for q in m.drops:
		if q.hot or not m.arena.ground_below(q.pos.x, q.pos.y - 30.0, 700.0): continue
		var l: float = q.pos.distance_to(p)
		if l > (900.0 if bare else 420.0) or not bare and (l > foe or _worth(q.w) < _worth(f.weapon) + 3.0): continue
		if l < bs: bs = l; best = q
	return best

func _nearest_ground(p: Vector2) -> float:
	var best := 0.0; var bd := 1e9
	for s in m.arena.data.solids:
		if s[1] < p.y - 260.0: continue
		var x := clampf(p.x, s[0] + 40.0, s[0] + s[2] - 40.0)
		if absf(x - p.x) < bd: bd = absf(x - p.x); best = x
	return best
