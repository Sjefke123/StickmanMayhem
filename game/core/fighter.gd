class_name Fighter
extends Node2D
## A stickman made of ten rigid bodies held together with pin joints.
## Muscles drive every limb towards a pose, a spring keeps the hips at standing height,
## and when the fighter is knocked out all muscles switch off and it becomes a pure ragdoll.
## On network clients the parts are plain nodes that follow server snapshots.

enum { JUMP = 1, ATTACK = 2, HEAVY = 4, BLOCK = 8, SPECIAL = 16, SWAP = 32, GRAB = 64, DODGE = 128 }

# name, half length, radius, mass, parent, stiffness
const PARTS := [
	["torso", 24.0, 8.0, 3.0, -1, 0.30], ["head", 15.0, 15.0, 0.8, 0, 0.22],
	["uarm_r", 12.0, 5.0, 0.35, 0, 0.42], ["larm_r", 12.0, 5.0, 0.3, 2, 0.42],
	["uarm_l", 12.0, 5.0, 0.35, 0, 0.42], ["larm_l", 12.0, 5.0, 0.3, 4, 0.42],
	["uleg_r", 13.5, 6.0, 0.5, 0, 0.68], ["lleg_r", 13.5, 6.0, 0.4, 6, 0.68],
	["uleg_l", 13.5, 6.0, 0.5, 0, 0.68], ["lleg_l", 13.5, 6.0, 0.4, 8, 0.68],
]
const STAND := 76.0
const RUN_SPEED := 480.0
const JUMP_SPEED := 880.0
const LEG := 27.0           # length of an upper or lower leg

var match_ref: Node
var idx := 0
var team := 0
var display_name := "Player"
var cosmetics: Dictionary = CosmeticDB.DEFAULT.duplicate()
var loadout: Array = ["sword", "bow"]
var size := 1.0
var is_bot := false
var is_boss := false
var boss_id := ""
var puppet := false
var controller: Object = null   # BotBrain / BossBrain
var control := ""               # "local0".."local3", "remote", "bot"

var parts: Array = []
var torso: Node2D
var prev_pose := PackedVector3Array()
var cur_pose := PackedVector3Array()
var total_mass := 0.0

var max_hp := 100.0
var hp := 100.0
var energy := 0.0
var dead := false
var dir := 1.0
var weapon := "fists"
var slot := 1
var ammo := {}
var damage_mul := 1.0
var speed_mul := 1.0

# input
var ix := 0.0
var iy := 0.0
var held := 0
var edges := 0

# state
var grounded := false
var ground_obj: Object = null
var ground_y := 0.0
var coyote := 0.0
var jump_buf := 0.0
var air_jumps := 1
var drop_t := 0.0
var jumping := false       # rising from a jump that can still be cut short
var wall := 0.0            # side of the wall we slide along, 0 when none
var wall_t := 0.0
var cling := 0.0           # seconds on a wall since the last floor or wall jump; the grip runs out
var flip := 0.0            # remaining part of a somersault, 1 to 0
var flip_dir := 1.0
var dodge_cd := 0.0
var atk_buf := 0.0
var buf_kind := ""
var combo := 0             # step of the three-hit chain
var combo_t := 0.0
var foot_ph := 0.0
var limp := false
var limp_t := 0.0
var poise := 0.0
var atk := ""             # "", light, heavy, special
var atk_t := 0.0
var atk_dur := 0.3
var atk_hits := {}
var atk_arm := 0
var fired := false
var blocking := false
var block_t := 0.0
var aim := 0.0            # radians, up is positive
var wang := 0.9           # weapon angle in facing space
var tip_prev := Vector2.ZERO
var burn := 0.0
var frost := 0.0
var frozen := 0.0
var shock := 0.0
var bleed := 0.0
var float_t := 0.0
var dot_t := 0.0
var dash_t := 0.0
var invuln := 0.0
var winning := false
var last_hitter := -1
var last_hit_time := -99.0
var clock := 0.0
var flash := 0.0
var squash := 0.0
var mv := ""              # named move of this attack: sweep, uppercut, flykick, push, ground
var air_upper := true      # one uppercut per jump
var crouch := 0.0
var counter_t := 0.0       # after a parry the next hit is a counter
var holding: Fighter = null
var held_by: Fighter = null
var hold_t := 0.0
var net_hold := false      # client copy of "is holding somebody"
var thrown_t := 0.0        # flying after a throw: hitting a wall or somebody hurts
var thrown_by: Fighter = null
var thrown_v := Vector2.ZERO
var wscale := 1.0
var base_loadout: Array = []
var stats := {"dmg": 0.0, "kos": 0, "hits": 0, "blocks": 0, "headshots": 0, "taken": 0.0, "weapons": {}}

func setup(m: Node, i: int, cfg: Dictionary, pos: Vector2, as_puppet := false) -> void:
	match_ref = m
	idx = i
	puppet = as_puppet
	team = int(cfg.get("team", i))
	display_name = str(cfg.get("name", "Player"))
	cosmetics = CosmeticDB.sanitize(cfg.get("cosmetics", {}))
	size = float(cfg.get("size", 1.0))
	max_hp = float(cfg.get("hp", 100.0))
	hp = max_hp
	control = str(cfg.get("control", "bot"))
	is_bot = control == "bot"
	boss_id = str(cfg.get("boss", ""))
	is_boss = boss_id != ""
	damage_mul = float(cfg.get("damage", 1.0))
	speed_mul = float(cfg.get("speed", 1.0))
	loadout = []
	for w in cfg.get("loadout", ["sword", "bow"]):
		if WeaponDB.ALL.has(str(w)): loadout.append(str(w))
	while loadout.size() < 2: loadout.append("fists")
	base_loadout = loadout.duplicate()
	wscale = float(m.weapon_scale)
	slot = 0
	weapon = loadout[0]
	_refill()
	dir = 1.0 if pos.x < 0 else -1.0
	z_index = 1 if is_boss else 2
	_build(pos)

func _refill() -> void:
	for w in WeaponDB.ALL: ammo[w] = int(WeaponDB.ALL[w].get("ammo", 0))

func _build(pos: Vector2) -> void:
	var offs := _rest_offsets()
	for i in PARTS.size():
		var d: Array = PARTS[i]
		var b: Node2D
		if puppet:
			b = Node2D.new()
		else:
			var rb := RigidBody2D.new()
			rb.mass = d[3] * size * size
			total_mass += rb.mass
			rb.can_sleep = false
			rb.collision_layer = 2 if i < 2 else 0
			rb.collision_mask = 1 | (2 | 4 if i < 2 else 0)
			rb.linear_damp = 0.1
			rb.angular_damp = 1.2
			if i == 0: rb.continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY
			var pm := PhysicsMaterial.new()
			pm.friction = 0.35
			pm.bounce = 0.15
			rb.physics_material_override = pm
			var cs := CollisionShape2D.new()
			if i == 1:
				var c := CircleShape2D.new(); c.radius = d[2] * size; cs.shape = c
			else:
				var c := CapsuleShape2D.new(); c.radius = d[2] * size; c.height = (d[1] + d[2]) * 2.0 * size * (0.92 if i > 1 else 1.0); cs.shape = c
			rb.add_child(cs)
			rb.set_meta("fighter", idx)
			b = rb
		b.name = d[0]
		b.position = pos + offs[i] * size
		add_child(b)
		parts.append(b)
	torso = parts[0]
	if not puppet:
		for i in PARTS.size():
			for j in range(i + 1, PARTS.size()):
				parts[i].add_collision_exception_with(parts[j])
		for i in range(1, PARTS.size()):
			var pj := PinJoint2D.new()
			pj.position = joint_pos(i)
			pj.disable_collision = true
			add_child(pj)
			pj.node_a = pj.get_path_to(parts[PARTS[i][4]])
			pj.node_b = pj.get_path_to(parts[i])
		_set_limb_collision(false)
	prev_pose.resize(10); cur_pose.resize(10)
	store_pose(); store_pose()

func _rest_offsets() -> Array:
	return [Vector2(0, 0), Vector2(0, -39), Vector2(0, -8), Vector2(0, 16), Vector2(0, -8), Vector2(0, 16), Vector2(0, 37.5), Vector2(0, 64.5), Vector2(0, 37.5), Vector2(0, 64.5)]

## World position of the joint that attaches part i to its parent.
func joint_pos(i: int) -> Vector2:
	var b: Node2D = parts[i]
	var h: float = PARTS[i][1] * size
	return b.position + (Vector2(0, h) if i == 1 else Vector2(0, -h)).rotated(b.rotation)

func end_pos(i: int) -> Vector2:
	var b: Node2D = parts[i]
	return b.position + Vector2(0, PARTS[i][1] * size).rotated(b.rotation)

func hand() -> Vector2:
	return end_pos(3)

func center() -> Vector2:
	return torso.position

func head_pos() -> Vector2:
	return parts[1].position

func wdir() -> Vector2:
	return Vector2(dir * cos(wang), -sin(wang))

func weapon_tip() -> Vector2:
	return hand() + wdir() * float(WeaponDB.get_w(weapon).reach) * size * wscale

func foot_tip() -> Vector2: return end_pos(7) + Vector2(dir * 18, 0) * size

## Second blade of a pair, held in the other hand and in line with that forearm.
func off_tip() -> Vector2:
	var h := end_pos(5)
	return h + (h - joint_pos(5)).normalized().rotated(-dir * 0.5) * float(WeaponDB.get_w(weapon).reach) * size * wscale

func store_pose() -> void:
	for i in 10:
		prev_pose[i] = cur_pose[i]
		cur_pose[i] = Vector3(parts[i].position.x, parts[i].position.y, parts[i].rotation)

func _set_limb_collision(on: bool) -> void:
	for i in 10:
		var rb: RigidBody2D = parts[i]
		if i < 2: rb.collision_mask = 1 | 2 | 4 | (8 if on else 0)
		else: rb.collision_mask = (1 | 8) if on else 0

func teleport(p: Vector2) -> void:
	var offs := _rest_offsets()
	for i in 10:
		var b: Node2D = parts[i]
		b.position = p + offs[i] * size
		b.rotation = 0.0
		if b is RigidBody2D:
			b.linear_velocity = Vector2.ZERO
			b.angular_velocity = 0.0
			PhysicsServer2D.body_set_state(b.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, b.global_transform)
	store_pose(); store_pose()

func reset_round(p: Vector2) -> void:
	hp = max_hp; dead = false; energy = maxf(energy * 0.5, 0.0); atk = ""; poise = 0.0; winning = false
	burn = 0; frost = 0; frozen = 0; shock = 0; bleed = 0; float_t = 0; dash_t = 0; invuln = 0.0; limp_t = 0
	last_hitter = -1; mv = ""; counter_t = 0.0; thrown_t = 0.0; let_go(); if held_by: held_by.let_go()
	loadout = base_loadout.duplicate()
	slot = 0; weapon = loadout[0]
	_refill()
	combo = 0; combo_t = 0.0; flip = 0.0; atk_buf = 0.0; wall = 0.0; dodge_cd = 0.0
	set_limp(false)
	dir = 1.0 if p.x < 0 else -1.0
	teleport(p)

func set_limp(on: bool) -> void:
	if limp == on or puppet: return
	limp = on
	_set_limb_collision(on)

func knock_out(t: float) -> void:
	limp_t = maxf(limp_t, t)
	atk = ""; flip = 0.0; combo = 0; atk_buf = 0.0; mv = ""
	blocking = false; let_go()
	set_limp(true)

func set_velocity_all(v: Vector2) -> void:
	for b in parts: b.linear_velocity = v

func add_velocity(v: Vector2) -> void:
	for b in parts: b.linear_velocity += v

## Continuous acceleration (hazards, vortexes). a in px/s^2.
func push(a: Vector2) -> void:
	for b in parts: b.linear_velocity += a / 60.0

func feed(x: float, y: float, b: int) -> void:
	ix = clampf(x, -1.0, 1.0)
	iy = clampf(y, -1.0, 1.0)
	edges |= b & ~held
	held = b

## Shortest distance between this fighter's body and a segment, minus body radius.
func dist_to_segment(a: Vector2, b: Vector2) -> float:
	return hit_info(a, b)[0]

func hit_info(a: Vector2, b: Vector2) -> Array:
	var best := 1e9
	var which := 0
	var at := a
	if center().distance_to(Geometry2D.get_closest_point_to_segment(center(), a, b)) > 170.0 * size: return [1e9, 0, a]
	for i in 10:
		var p: Vector2 = parts[i].position
		var ax: Vector2 = Vector2.ZERO if i == 1 else Vector2(0, PARTS[i][1] * size).rotated(parts[i].rotation)
		var pts := Geometry2D.get_closest_points_between_segments(p - ax, p + ax, a, b)
		var d: float = pts[0].distance_to(pts[1]) - PARTS[i][2] * size
		if d < best:
			best = d; which = i; at = pts[0]
	return [best, which, at]

# ------------------------------------------------------------------ simulation (authority only)

func tick(dt: float) -> void:
	clock += dt
	store_pose()
	flash = maxf(0.0, flash - dt * 5.0)
	_status(dt)
	var g_scale := 1.0
	if float_t > 0.0: g_scale = -0.12
	elif not grounded and not limp and not is_boss:
		# a floaty top and a quick way down make jumps easier to steer
		if torso.linear_velocity.y > 90.0: g_scale = 1.75 if iy > 0.6 else 1.18
		if wall != 0.0 and torso.linear_velocity.y > 0.0: g_scale = 0.35
	if dash_t > 0.0: g_scale = 0.1
	for b in parts: b.gravity_scale = g_scale
	var side: float = match_ref.arena.side_force()
	if side != 0.0: push(Vector2(side * (0.5 if grounded else 1.0), 0))
	if thrown_t > 0.0: _flying(dt)
	if holding: _hold(dt)
	if held_by: _held(dt); return
	if dead:
		edges = 0
		_muscles(0.0)
		return
	if limp:
		# pressing jump while tumbling gets you up sooner
		limp_t -= dt * (1.0 if not (edges & JUMP) else 9.0); edges &= ~JUMP
		if limp_t <= 0.0 and frozen <= 0.0 and (torso.linear_velocity.length() < 420.0 or limp_t < -0.25):
			set_limp(false)
			invuln = 0.3; air_jumps = 1
			poise = 0.0
	_ground(dt)
	poise = maxf(0.0, poise - dt * 16.0)
	invuln = maxf(0.0, invuln - dt); dodge_cd = maxf(0.0, dodge_cd - dt); counter_t = maxf(0.0, counter_t - dt); atk_buf = maxf(0.0, atk_buf - dt); combo_t = maxf(0.0, combo_t - dt); flip = maxf(0.0, flip - dt / 0.36)
	if combo_t <= 0.0 and atk == "": combo = 0
	var can_act := not limp and frozen <= 0.0 and shock <= 0.0
	if can_act: _act(dt)
	else:
		blocking = false
		edges &= JUMP if limp else 0
	if atk != "" and not limp: _attack_tick(dt)
	if not limp and frozen <= 0.0:
		_move(dt)
		_pose(dt)
		_muscles(0.35 if shock > 0.0 else 1.0)
	elif frozen > 0.0:
		_hover(1.0)
		_muscles(1.6)
	tip_prev = weapon_tip()

func _status(dt: float) -> void:
	for k in ["burn", "frost", "frozen", "shock", "bleed", "float_t", "dash_t"]:
		set(k, maxf(0.0, get(k) - dt))
	dot_t += dt
	if dot_t >= 0.5:
		dot_t = 0.0
		if burn > 0.0 and not dead: _dot(2.2, "burn")
		if bleed > 0.0 and not dead: _dot(1.4, "bleed")
	energy = minf(100.0, energy + dt * 2.2)

func _dot(d: float, kind: String) -> void:
	hp -= d
	match_ref.credit_damage(self, d)
	match_ref.fx("dot_" + kind, center())
	if hp <= 0.0: match_ref.kill(self)

func _ground(dt: float) -> void:
	drop_t = maxf(0.0, drop_t - dt)
	var was := grounded
	grounded = false
	ground_obj = null
	if limp: return
	var from := torso.position
	var reach := (STAND + 16.0) * size
	var mask := 1 | 4 | (8 if drop_t <= 0.0 else 0)
	var sp := get_world_2d().direct_space_state
	for ox in [0.0, -11.0, 11.0]:
		var q := PhysicsRayQueryParameters2D.create(from + Vector2(ox * size, 0), from + Vector2(ox * size, reach), mask)
		q.hit_from_inside = false
		var h := sp.intersect_ray(q)
		if h and h.normal.y < -0.5 and torso.linear_velocity.y > -240.0:
			if not grounded or h.position.y < ground_y:
				grounded = true
				ground_obj = h.collider
				ground_y = h.position.y
	if grounded:
		coyote = 0.1
		air_jumps = 1; air_upper = true
		if not was and torso.linear_velocity.y > 420.0:
			squash = 1.0
			match_ref.fx("land", Vector2(torso.position.x, ground_y))
	else:
		coyote = maxf(0.0, coyote - dt)
	squash = maxf(0.0, squash - dt * 5.0)

## Finds a wall right next to the body so that it can be slid along and jumped from.
func _wall() -> void:
	wall = 0.0
	if grounded or limp or is_boss: cling = 0.0; return
	var sp := get_world_2d().direct_space_state
	for sd in [-1.0, 1.0]:
		var q := PhysicsRayQueryParameters2D.create(torso.position, torso.position + Vector2(sd * 26.0 * size, 0), 1)
		var h := sp.intersect_ray(q)
		if h and absf(h.normal.x) > 0.8 and (ix * sd > 0.3 or (wall_t > 0.0 and absf(ix) < 0.3)): wall = sd
	if wall != 0.0:
		cling += get_physics_process_delta_time()
		wall_t = 0.14
		if cling > 1.1: ix = 0.0; wall = 0.0; return
		air_jumps = 1
		if torso.linear_velocity.y > 170.0: for b in parts: b.linear_velocity.y = lerpf(b.linear_velocity.y, 170.0, 0.3)

func _hover(strength: float) -> void:
	if not grounded: return
	var target := ground_y - (STAND - squash * 14.0 - crouch * 24.0) * size
	var err := target - torso.position.y
	var g: float = match_ref.arena.data.gravity
	var gv: float = match_ref.arena.surface_velocity(ground_obj, torso.position.x).y if ground_obj else 0.0
	var acc: float = clampf(err * 420.0 - (torso.linear_velocity.y - gv) * 34.0, -2600.0, 9000.0) - g
	(torso as RigidBody2D).apply_central_force(Vector2(0, acc * total_mass * 0.86 * strength))

func _move(dt: float) -> void:
	_hover(1.0)
	wall_t = maxf(0.0, wall_t - dt); var was_wall := wall; _wall()
	if wall != 0.0: was_wall = wall
	var w: Dictionary = WeaponDB.get_w(weapon)
	var spd := RUN_SPEED * speed_mul * (1.0 - float(w.weight) * 0.32)
	if frost > 0.0: spd *= 0.5
	if blocking: spd *= 0.35
	if atk == "heavy" and mv == "": spd *= 0.6
	if mv == "sweep": spd *= 0.3
	if holding: spd *= 0.6
	crouch = move_toward(crouch, 1.0 if grounded and (mv == "sweep" or iy > 0.6 and absf(ix) < 0.3 and atk == "") else 0.0, dt * 9.0)
	var sink: bool = match_ref.arena.in_quicksand(torso.position)
	if sink: spd *= 0.4
	var gv := Vector2.ZERO
	if grounded and ground_obj: gv = match_ref.arena.surface_velocity(ground_obj, torso.position.x)
	if dash_t <= 0.0:
		var want := ix * spd + gv.x
		var grip: float = lerpf(1.0, match_ref.arena.data.grip, 0.85) if grounded else 0.62
		var dv: float = clampf(want - torso.linear_velocity.x, -6400.0 * dt * grip, 6400.0 * dt * grip)
		if not grounded and absf(ix) < 0.1: dv *= 0.25
		for b in parts: b.linear_velocity.x += dv * 0.8
		(torso as RigidBody2D).linear_velocity.x += dv * 0.2
	if absf(ix) > 0.15 and atk == "": dir = signf(ix)
	jump_buf = maxf(0.0, jump_buf - dt)
	if edges & JUMP: jump_buf = 0.14
	if jumping and not is_bot and not (held & JUMP) and torso.linear_velocity.y < -260.0:
		for b in parts: b.linear_velocity.y *= 0.72
		jumping = false
	if torso.linear_velocity.y > 0.0: jumping = false
	if jump_buf > 0.0:
		if iy > 0.6 and grounded and ground_obj and ground_obj is CollisionObject2D and ground_obj.collision_layer == 8:
			drop_t = 0.28; jump_buf = 0.0; grounded = false
		elif coyote <= 0.0 and wall_t > 0.0 and was_wall != 0.0:
			jump_buf = 0.0; wall_t = 0.0; wall = 0.0; cling = 0.0; dir = -was_wall; jumping = true
			set_velocity_all(Vector2(-was_wall * 560.0, -JUMP_SPEED * 0.94))
			match_ref.fx("jump", center() + Vector2(was_wall * 20.0, 30))
		elif coyote > 0.0 or air_jumps > 0:
			if coyote <= 0.0: air_jumps -= 1; flip = 1.0; flip_dir = signf(ix) if absf(ix) > 0.15 else dir
			jumping = true
			coyote = 0.0; jump_buf = 0.0; grounded = false
			var js := JUMP_SPEED * (0.72 if sink else 1.0) * (0.8 if frost > 0.0 else 1.0) * sqrt(float(match_ref.jump_gravity) / 1700.0)
			for b in parts: b.linear_velocity.y = -js
			match_ref.fx("jump", end_pos(7))
	if iy > 0.7 and grounded and ground_obj is CollisionObject2D and ground_obj.collision_layer == 8 and not is_boss and match_ref.quick_drop: drop_t = 0.28
	edges &= ~JUMP

func _act(dt: float) -> void:
	if edges & SWAP and atk == "":
		slot = (slot + 1) % 3
		weapon = loadout[slot] if slot < 2 else "fists"
		if weapon == "fists" and slot < 2: slot = 2
		match_ref.fx("swap", hand())
	var was := blocking
	blocking = bool(held & BLOCK) and atk == ""
	block_t = 0.0 if not blocking else (block_t + dt if was else 0.0)
	if holding:
		if edges & (GRAB | ATTACK | HEAVY): _throw_held()
		edges &= JUMP
		return
	# the dodge button, or block while running, rolls through the opponent; without a direction it hops back
	if (edges & DODGE or edges & BLOCK and absf(ix) > 0.5) and atk == "" and dodge_cd <= 0.0 and not is_boss and not (is_bot and not _floor_ahead(260.0)):
		var way := signf(ix) if absf(ix) > 0.3 else -dir
		dash_t = 0.17; invuln = maxf(invuln, 0.24); dodge_cd = 0.75; flip = 1.0 if grounded else 0.0; flip_dir = way; blocking = false
		if absf(ix) > 0.3: dir = way
		set_velocity_all(Vector2(way * 980.0, 0.0 if grounded else -40.0)); match_ref.fx("dodge", center(), {"r": way})
	if edges & GRAB and atk == "" and not is_boss and dash_t <= 0.0: blocking = false; _context()
	if blocking and edges & ATTACK: blocking = false; atk_buf = 0.0; edges &= ~ATTACK; _start("push")
	# a press during the previous swing is kept and used as soon as possible
	if edges & HEAVY: atk_buf = 0.22; buf_kind = "heavy"
	elif edges & ATTACK: atk_buf = 0.22; buf_kind = "light"
	if atk == "" and not blocking and dash_t <= 0.0:
		if edges & SPECIAL and energy >= 100.0: _special()
		elif atk_buf > 0.0: atk_buf = 0.0; _start(buf_kind)
		elif held & ATTACK: _start("light")
	edges &= JUMP

func _floor_ahead(d: float) -> bool: return match_ref.arena.ground_below(center().x + (signf(ix) if absf(ix) > 0.15 else dir) * d, center().y, 420.0)

## What the action button does right now: pick, grab, throw or push. The touch button shows it as a picture.
func context() -> String:
	if holding or net_hold: return "throw"
	if match_ref.near_drop(self) != null: return "pick"
	if _grabbable() != null: return "grab"
	return "throw" if weapon != "fists" else "push"

func _grabbable() -> Fighter:
	var e: Fighter = match_ref.nearest_enemy(self, dir)
	if e == null or e.is_boss or e.held_by or e.holding or e.invuln > 0.0 or e.size > size * 1.5: return null
	var d := e.center() - center()
	return e if absf(d.x) < 72.0 * maxf(size, e.size) and absf(d.y) < 80.0 * size and (signf(d.x) == dir or absf(d.x) < 24.0) else null

func _context() -> void:
	match context():
		"pick": match_ref.take_drop(self, match_ref.near_drop(self))
		"grab":
			holding = _grabbable(); holding.knock_out(0.6); holding.held_by = self; hold_t = 1.15; match_ref.fx("grab", holding.center())
		"throw": match_ref.throw_weapon(self)
		"push": _start("push")

func let_go() -> void:
	if holding and is_instance_valid(holding): holding.held_by = null
	holding = null

## Keeps the caught fighter in front of the chest. Pressing buttons breaks free.
func _hold(dt: float) -> void:
	hold_t -= dt
	if not is_instance_valid(holding): holding = null; return
	if dead or limp or frozen > 0.0 or shock > 0.0: let_go(); return
	if hold_t <= 0.0:
		var e := holding; let_go(); e.limp_t = 0.0; add_velocity(Vector2(-dir * 300.0, -120.0)); e.add_velocity(Vector2(dir * 300.0, -120.0)); match_ref.fx("break_free", center()); return
	var goal := center() + Vector2(dir * 40.0, -34.0) * size
	for b in holding.parts: b.linear_velocity = b.linear_velocity.lerp((goal - holding.torso.position) * 16.0 + torso.linear_velocity, 0.35)

func _held(dt: float) -> void:
	if not is_instance_valid(held_by): held_by = null; return
	if edges: held_by.hold_t -= 0.13
	if is_bot: held_by.hold_t -= dt * 0.6
	edges = 0; limp_t = 0.25; tip_prev = weapon_tip()

func _throw_held() -> void:
	var e := holding; let_go()
	var aimv := Vector2(ix, iy) if Vector2(ix, iy).length() > 0.4 else Vector2(dir, -0.35)
	if absf(aimv.x) > 0.3: dir = signf(aimv.x); aimv.y = minf(aimv.y, -0.18) if grounded else aimv.y
	var v := aimv.normalized() * 1080.0 * (1.0 + (1.0 - e.hp / e.max_hp) * 0.35)
	e.set_velocity_all(v); e.torso.angular_velocity = dir * 12.0; e.invuln = 0.0
	e.take_hit(5.0 * damage_mul, Vector2.ZERO, "none", self, e.center())
	if not e.dead: e.knock_out(0.9)
	e.thrown_t = 0.8; e.thrown_by = self; e.thrown_v = v
	atk = "special"; mv = "toss"; atk_t = 0.0; atk_dur = 0.28; stats.throws = int(stats.get("throws", 0)) + 1
	match_ref.fx("toss", center())

## A thrown body hurts itself on walls and floors, and everybody it runs into.
func _flying(dt: float) -> void:
	thrown_t -= dt
	var v: Vector2 = torso.linear_velocity
	var by := thrown_by if is_instance_valid(thrown_by) else null
	if thrown_v.length() > 520.0 and v.length() < thrown_v.length() * 0.55 and not dead:
		thrown_t = 0.0; invuln = 0.0; match_ref.fx("slam", center()); take_hit(9.0, Vector2.ZERO, "none", by, center())
	elif by:
		for f in match_ref.fighters:
			if f == self or f == by or f.dead or f.invuln > 0.0 or not match_ref.hostile(by, f) or f.center().distance_to(center()) > 60.0 * maxf(size, f.size): continue
			f.take_hit(11.0, v * 0.7 + Vector2(0, -220), "none", by, f.center()); f.knock_out(0.6); set_velocity_all(v * 0.3); thrown_t = 0.0; match_ref.fx("hit_heavy", f.center(), {"c": "ffffff", "d": 11.0, "h": false}); break
	thrown_v = v

## Picks the move that fits the situation: stick direction, height, distance and what the opponent is doing.
func _pick_move(kind: String, w: Dictionary) -> String:
	if kind == "push": return "push"
	if is_boss: return ""
	var e: Fighter = match_ref.nearest_enemy(self, dir)
	var dist := e.center().distance_to(center()) if e else 999.0
	if w.has("proj") and dist > 105.0 * size: return ""
	if kind == "light": return "sweep" if iy > 0.6 and grounded else ""
	if iy < -0.6 and (grounded or air_upper): return "uppercut"
	if not grounded and absf(ix) > 0.3 and iy < 0.6: return "flykick"
	if e and e.limp and grounded and dist < 115.0 * size and e.center().y > center().y + 12.0: return "ground"
	return ""

func _start(kind: String) -> void:
	var w := WeaponDB.get_w(weapon)
	mv = _pick_move(kind, w)
	if kind == "push": kind = "light"
	if mv != "":
		atk = kind; atk_t = 0.0; atk_hits = {}; fired = false; combo = 0; aim = 0.0
		atk_dur = {"sweep": 0.42, "uppercut": 0.5, "flykick": 0.55, "push": 0.34, "ground": 0.5}[mv] * (1.35 if frost > 0.0 else 1.0)
		match mv:
			"uppercut": air_upper = false; for b in parts: b.linear_velocity.y = minf(b.linear_velocity.y, -560.0 * sqrt(float(match_ref.jump_gravity) / 1700.0)); b.linear_velocity.x += dir * 90.0
			"flykick":
				dir = signf(ix); add_velocity(Vector2(dir * 330.0, 60.0))
				# dives at an opponent in front instead of sailing over the head
				var e: Fighter = match_ref.nearest_enemy(self, dir)
				if e and (e.center().x - center().x) * dir > 20.0 and absf(e.center().x - center().x) < 330.0 * size:
					var vy := clampf((e.center().y - center().y - 30.0 * size) / maxf(absf(e.center().x - center().x) / 620.0, 0.16), -160.0, 640.0)
					for b in parts: b.linear_velocity.y = vy
			"push": add_velocity(Vector2(dir * 170.0, 0))
			"sweep": add_velocity(Vector2(dir * 200.0, 0))
		match_ref.fx("swing_heavy", center()); return
	if w.has("proj") and int(ammo.get(weapon, 0)) <= 0:
		match_ref.fx("empty", hand())
		slot = 2; weapon = "fists"
		w = WeaponDB.get_w(weapon)
	atk = kind; mv = ""
	atk_t = 0.0
	atk_hits = {}
	fired = false
	atk_arm = 1 - atk_arm
	if kind == "light" and not w.has("proj") and not is_boss: combo = combo % 3 + 1; combo_t = 9.0
	else: combo = 0
	atk_dur = float(w.cd) * (0.86 if combo in [1, 2] else 1.0) * (1.65 if kind == "heavy" else 1.0) * (1.35 if frost > 0.0 else 1.0)
	_auto_aim(w)
	if w.swing != "shoot":
		var lunge := (250.0 if kind == "light" else 380.0) * (1.0 if grounded else 0.6)
		if combo == 3: lunge *= 1.45
		if is_bot and not _floor_ahead(170.0): lunge = 0.0
		if iy > 0.6 and not grounded: add_velocity(Vector2(dir * 60.0, 420.0))
		if absf(iy) < 0.5: add_velocity(Vector2(dir * lunge * (0.6 if absf(ix) < 0.1 else 0.8), 0))
	match_ref.fx("swing_heavy" if kind == "heavy" else "swing", hand())

func _auto_aim(w: Dictionary) -> void:
	aim = 0.0
	var ranged: bool = w.has("proj")
	var e: Fighter = match_ref.nearest_enemy(self, dir if absf(ix) > 0.15 else 0.0)
	if e:
		var d := e.center() - center()
		if absf(ix) < 0.15 and absf(d.x) > 8.0 and (ranged or d.length() < 260.0): dir = signf(d.x)
		if signf(d.x) == dir or absf(d.x) < 40.0:
			var lead := Vector2.ZERO
			if ranged and float(w.speed) > 0.0:
				var tt: float = d.length() / float(w.speed)
				lead = e.torso.linear_velocity * tt * 0.5
				if w.proj in ["arrow", "bomb", "sticky"]: lead.y -= 0.5 * float(Projectile.KINDS[w.proj].grav) * tt * tt
			d += lead
			aim = clampf(atan2(-d.y, maxf(absf(d.x), 1.0)), -1.2, 1.2)
	if absf(iy) > 0.45 and not is_bot: aim = clampf(-iy * 1.1, -1.2, 1.2)
	if not ranged: aim *= 0.7

func _attack_tick(dt: float) -> void:
	atk_t += dt
	var p := atk_t / atk_dur
	if p >= 1.0 or mv == "flykick" and grounded and p > 0.4:
		atk = ""; mv = ""; combo_t = 0.32
		if combo == 3: combo = 0
		return
	if atk == "special": return
	var w := WeaponDB.get_w(weapon)
	if mv != "": _move_tick(p, w); return
	if w.has("reflect"): _bat_back(w)
	if w.has("quake") and atk == "heavy" and grounded and p > 0.55 and not fired:
		fired = true; match_ref.shockwave(Vector2(weapon_tip().x, ground_y - 20.0), 150.0, 7.0 * damage_mul, 420.0, self, "none")
	if w.has("proj"):
		if p > (0.3 if atk == "heavy" else 0.12) and not fired:
			fired = true
			_fire(w)
		return
	if p < 0.28 or p > 0.72: return
	var dmg: float = (w.heavy if atk == "heavy" else w.dmg) * damage_mul
	var a := joint_pos(2)
	var b := weapon_tip()
	var rad := 9.0 * size * wscale
	var off: bool = w.has("dual") and atk == "light" and atk_arm == 1
	if off: a = joint_pos(4); b = off_tip()
	if weapon == "fists":
		rad = 13.0 * size
		if atk == "heavy" or combo == 3: a = joint_pos(6); b = end_pos(7) + Vector2(dir * 16, 0) * size
		else:
			a = joint_pos(4 if atk_arm else 2); b = end_pos(5 if atk_arm else 3) + Vector2(dir * 14, 0) * size
	for pass_i in 2:
		var s0 := a if pass_i == 0 else tip_prev
		if pass_i == 1 and (weapon == "fists" or off): break
		for f in match_ref.fighters:
			if f == self or f.dead or atk_hits.has(f.idx) or not match_ref.hostile(self, f): continue
			var h: Array = f.hit_info(s0, b)
			if h[0] <= rad:
				atk_hits[f.idx] = true
				var head: bool = h[1] == 1
				var kb: float = (330.0 if atk == "light" else 640.0) * float(w.kb) * (1.0 + 0.4 * (size - 1.0)) * (1.75 if combo == 3 else (0.8 if combo > 0 else 1.0))
				var v := Vector2(dir, -0.42 if atk == "light" else -0.72).normalized() * kb
				if combo == 2: v = Vector2(dir * 0.55, -0.85) * kb
				if iy > 0.6 and not grounded: v = Vector2(dir * 0.35, 0.95) * kb; for b2 in parts: b2.linear_velocity.y = -430.0
				if w.swing == "overhead" and not f.grounded: v.y = kb * 0.8
				var done: float = f.take_hit(dmg * (1.35 if head else 1.0) * (1.25 if combo == 3 else 1.0), v, w.fx, self, h[2], h[1])
				if done > 0.0:
					if head: stats.headshots += 1
					match_ref.fx("hit_heavy" if atk == "heavy" or combo == 3 or dmg > 17 else "hit", h[2], {"c": w.color, "d": done, "h": head, "m": ("kick" if combo == 3 else "punch") if weapon == "fists" else ""})
		for pr in match_ref.props:
			if pr.hp > 0 and not atk_hits.has(pr.body) and Geometry2D.get_closest_point_to_segment(pr.body.position, s0, b).distance_to(pr.body.position) < 34.0:
				atk_hits[pr.body] = true
				pr.body.apply_central_impulse(Vector2(dir * 420, -160) * float(w.kb) * pr.body.mass)
				match_ref.damage_prop(pr, dmg, self)

## Kicks, uppercuts and shoves. They use the body itself, whatever weapon is in hand.
func _move_tick(p: float, w: Dictionary) -> void:
	if p < 0.22 or p > 0.8: return
	var a := joint_pos(6); var b := end_pos(7) + Vector2(dir * 14, 0) * size; var rad := 16.0 * size
	var d := 0.0; var v := Vector2.ZERO; var ko := 0.0; var eff := "none"
	match mv:
		"sweep": d = 7.0; v = Vector2(dir * 0.35, -0.55) * 420.0; ko = 0.75; a = center() + Vector2(0, 58) * size; b = a + Vector2(dir * 76, 8) * size
		"uppercut":
			d = 13.0 if weapon == "fists" or w.has("proj") else float(w.heavy) * 0.85; v = Vector2(dir * 0.22, -1.0) * 760.0; ko = 0.7; eff = str(w.fx) if not w.has("proj") else "none"
			a = joint_pos(2); b = hand() + Vector2(dir * 14, -8) * size if weapon == "fists" or w.has("proj") else weapon_tip()
		"flykick": d = 14.0; v = Vector2(dir, -0.4) * 720.0; ko = 0.6; b += Vector2(dir * 8, 0) * size
		"push": d = 2.0; v = Vector2(dir, -0.22) * 820.0; eff = "push"; a = center() + Vector2(0, -14) * size; b = a + Vector2(dir * 58, 0) * size
		"ground": d = maxf(13.0, float(w.heavy) * 0.8 if not w.has("proj") else 0.0); v = Vector2(dir * 0.3, -0.5) * 380.0; a = center() + Vector2(dir * 30, 20) * size; b = a + Vector2(dir * 34, 56) * size; rad = 24.0 * size
	for f in match_ref.fighters:
		if f == self or f.dead or atk_hits.has(f.idx) or not match_ref.hostile(self, f): continue
		var h: Array = f.hit_info(a, b)
		if h[0] > rad: continue
		atk_hits[f.idx] = true
		var done: float = f.take_hit(d * damage_mul, v, eff, self, h[2], h[1])
		if done <= 0.0: continue
		if ko > 0.0 and not f.dead and not f.is_boss and not f.blocking: f.knock_out(ko)
		stats[mv] = int(stats.get(mv, 0)) + 1
		match_ref.fx("hit" if mv in ["sweep", "push"] else "hit_heavy", h[2], {"c": "ffffff", "d": done, "h": h[1] == 1 and mv != "push", "m": "kick" if mv in ["sweep", "flykick", "ground"] else "punch"})
	for pr in match_ref.props:
		if pr.hp > 0 and not atk_hits.has(pr.body) and Geometry2D.get_closest_point_to_segment(pr.body.position, a, b).distance_to(pr.body.position) < 40.0:
			atk_hits[pr.body] = true; pr.body.apply_central_impulse(v * 0.9 * pr.body.mass); match_ref.damage_prop(pr, d, self)

## Bats and pans knock projectiles back.
func _bat_back(_w: Dictionary) -> void:
	var a := hand(); var b := weapon_tip()
	for q in match_ref.projectiles:
		if q.team == team or q.stuck_to != null or q.kind == "flame": continue
		if Geometry2D.get_closest_point_to_segment(q.pos, a, b).distance_to(q.pos) < 34.0 + float(Projectile.KINDS[q.kind].r):
			q.vel = Vector2(dir, -0.12).normalized() * maxf(q.vel.length(), 700.0) * 1.15; q.owner_idx = idx; q.team = team; q.hits = {idx: true}; q.age = 0.0; match_ref.fx("parry", q.pos)

func _fire(w: Dictionary) -> void:
	ammo[weapon] = int(ammo[weapon]) - 1
	var d := Vector2(dir * cos(aim), -sin(aim))
	var from := joint_pos(2) + d * (float(w.reach) + 22.0) * size
	var dmg: float = (w.heavy if atk == "heavy" else w.dmg) * damage_mul
	var n := int(w.get("pellets", 1))
	if atk == "heavy" and w.proj in ["pulse", "arrow", "frost"]: n = 3
	for i in n:
		var spread: float = float(w.get("spread", 0.09)) * ((i - (n - 1) * 0.5) if n > 1 else match_ref.rng.randf_range(-0.5, 0.5) * (1.0 if w.has("spread") else 0.0))
		match_ref.spawn_projectile(w.proj, from, d.rotated(spread) * float(w.speed) * (1.15 if atk == "heavy" else 1.0), self, dmg * (0.6 if n == 3 and w.proj != "pellet" else 1.0), float(w.kb), w.fx)
	add_velocity(-d * 90.0 * float(w.kb))
	match_ref.fx("shoot_" + w.proj, from, {"r": d.angle()})

func _special() -> void:
	energy = 0.0
	atk = "special"; mv = ""; atk_t = 0.0; atk_dur = 0.55; atk_hits = {}
	var c := center()
	match cosmetics.style:
		"brawler":
			match_ref.shockwave(c + Vector2(0, 50), 250.0, 20.0 * damage_mul, 900.0, self, "none")
		"runner":
			dash_t = 0.24; invuln = 0.3
			set_velocity_all(Vector2(dir * 1500.0, -60.0))
			match_ref.dash_strike(self, 22.0 * damage_mul)
		"medic":
			hp = minf(max_hp, hp + 32.0)
			burn = 0; frost = 0; bleed = 0; shock = 0; float_t = 0
			match_ref.fx("heal", c)
		"pyro":
			match_ref.shockwave(c, 230.0, 15.0 * damage_mul, 520.0, self, "burn")
		"cryo":
			match_ref.shockwave(c, 230.0, 11.0 * damage_mul, 200.0, self, "deepfreeze")
		"void":
			match_ref.spawn_projectile("vortex", c + Vector2(dir * 60, -20), Vector2(dir * 420, 0), self, 16.0 * damage_mul, 0.2, "gravity")
	match_ref.fx("special", c, {"s": cosmetics.style})

## Returns the damage that got through.
func take_hit(dmg: float, kb: Vector2, effect: String, attacker: Fighter, at: Vector2, part := 0) -> float:
	if dead or invuln > 0.0 or match_ref.state != "fight": return 0.0
	if effect == "push":
		if blocking: match_ref.fx("guard_break", at); shock = maxf(shock, 0.3)
		blocking = false; effect = "none"
	if attacker and attacker.counter_t > 0.0 and dmg > 3.0:
		attacker.counter_t = 0.0; dmg *= 1.5; kb *= 1.25; match_ref.fx("counter", at); attacker.stats.counters = int(attacker.stats.get("counters", 0)) + 1
	var has_shield := weapon == "shield"
	if attacker and blocking and signf(attacker.center().x - center().x) == dir:
		stats.blocks += 1
		energy = minf(100.0, energy + 6.0)
		if block_t < (0.26 if has_shield else 0.16):
			match_ref.fx("parry", at); counter_t = 0.9
			if attacker.center().distance_to(center()) < 200.0 and not attacker.is_boss:
				attacker.add_velocity(Vector2(dir * 420.0, -260.0)); attacker.knock_out(0.55)
			return 0.0
		match_ref.fx("block", at)
		dmg *= 0.05 if has_shield else 0.2; kb *= 0.25 if has_shield else 0.4; effect = "none"
	if is_boss: kb *= 0.22
	elif match_ref.mods.has("onehit") and attacker and dmg >= 4.0: dmg = hp
	if held_by: held_by.let_go()
	var pct := hp / max_hp
	kb *= 1.0 + (1.0 - pct) * 0.55
	hp -= dmg
	flash = 1.0
	poise += dmg
	stats.taken += dmg
	energy = minf(100.0, energy + dmg * 0.55)
	if attacker:
		last_hitter = attacker.idx
		last_hit_time = clock
		attacker.stats.dmg += dmg
		attacker.stats.hits += 1
		attacker.energy = minf(100.0, attacker.energy + dmg * 0.8)
		attacker.stats.weapons[attacker.weapon] = int(attacker.stats.weapons.get(attacker.weapon, 0)) + 1
	match effect:
		"burn": burn = 2.4
		"bleed": bleed = 3.0
		"freeze":
			if frost > 0.6 and frozen <= 0.0 and not is_boss: frozen = 1.0; frost = 0.0; match_ref.fx("frozen", center())
			else: frost = 2.4
		"deepfreeze":
			if is_boss: frost = 3.0
			else: frozen = 1.7
			match_ref.fx("frozen", center())
		"shock":
			if not is_boss: shock = 0.38
			energy = maxf(0.0, energy - 12.0)
			match_ref.fx("shock", center())
		"gravity":
			if not is_boss: float_t = 0.9; kb.y -= 180.0
	if kb != Vector2.ZERO:
		add_velocity(kb * 0.72)
		var hb: RigidBody2D = parts[part]
		hb.linear_velocity += kb * 0.5
		(torso as RigidBody2D).angular_velocity += signf(kb.x) * minf(kb.length() * 0.012, 9.0)
	if hp <= 0.0:
		match_ref.kill(self)
	elif not is_boss and (dmg >= 18.0 or kb.length() > 640.0 or poise > 34.0):
		knock_out(clampf(0.45 + dmg * 0.022, 0.5, 1.3))
		if attacker and dmg >= 18.0 and weapon != "fists" and match_ref.rng.randf() < 0.3: match_ref.drop_weapon(self, kb * 0.6 + Vector2(0, -300), idx)
	elif is_boss and poise > 130.0:
		poise = 0.0; knock_out(1.1)
	if attacker and match_ref.mods.has("explosive") and not match_ref.exploding and dmg >= 5.0:
		match_ref.exploding = true; match_ref.explode(at, 95.0, 5.0, 1.0, attacker); match_ref.exploding = false
	return dmg

# ------------------------------------------------------------------ animation

var _t := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0])

func _pose(dt: float) -> void:
	var vx: float = torso.linear_velocity.x
	var run := clampf(absf(vx) / 300.0, 0.0, 1.0) if absf(ix) > 0.1 else 0.0
	var br := sin(clock * 3.2) * 0.06
	var lean := dir * 0.04 + clampf(vx / 480.0, -1.0, 1.0) * 0.26
	var uar := 0.55 + br; var lar := 1.6 + br; var ual := 0.35 - br; var lal := 1.35 - br
	var ulr := 0.3; var llr := 0.0; var ull := -0.2; var lll := -0.5
	var w_t := 0.95
	if grounded:
		# Legs follow the feet: the standing foot stays on its spot while the other one swings forward.
		var hip := end_pos(0); var floor_y := (ground_y - hip.y) / size - 6.0
		var stride := lerpf(16.0, 37.0, clampf(absf(vx) / 480.0, 0.0, 1.0)); var move := clampf(absf(vx) / 90.0, 0.0, 1.0)
		foot_ph = fposmod(foot_ph + vx * dir * dt / (4.0 * stride * size), 1.0)
		for k in 2:
			var u := fposmod(foot_ph + k * 0.5, 1.0); var fx_: float; var lift := 0.0
			if u < 0.5: fx_ = lerpf(stride, -stride, u * 2.0)
			else: var q := (u - 0.5) * 2.0; fx_ = lerpf(-stride, stride, smoothstep(0.0, 1.0, q)); lift = sin(q * PI) * (10.0 + 13.0 * run)
			var foot := Vector2(lerpf(15.0 if k == 0 else -15.0, fx_ + 3.0, move), floor_y - lift * move)
			var leg := _leg(foot)
			if k == 0: ulr = leg.x; llr = leg.y
			else: ull = leg.x; lll = leg.y
		br += sin(clock * 6.4) * 0.03 * (1.0 - move)
		lean += dir * squash * 0.25
		if run > 0.05:
			var sw := cos(foot_ph * TAU) * run
			ual = lerpf(ual, -sw * 1.0 + 0.1, run); lal = ual + 1.25
			if weapon == "fists": uar = lerpf(uar, sw * 1.0 + 0.1, run); lar = uar + 1.25
	elif wall != 0.0:
		dir = wall; ulr = 1.35; llr = -0.35; ull = 0.35; lll = -0.75; ual = 2.6; lal = 2.9; lean = -wall * 0.1
	else:
		var up := clampf(-torso.linear_velocity.y / 700.0, -1.0, 1.0)
		if up > 0.0: ulr = 1.25; llr = -0.45; ull = -0.1 - up * 0.35; lll = -0.8 - up * 0.3
		else: ulr = 0.65; llr = 0.2 + up * 0.2; ull = -0.35; lll = -0.75
		ual = 1.5 - up * 1.3; lal = ual + 0.6
		if weapon == "fists": uar = 1.7 - up; lar = uar + 0.5
	var wd: Dictionary = WeaponDB.get_w(weapon)
	if blocking:
		uar = 1.25; lar = 2.45; ual = 1.1; lal = 2.3; w_t = 1.45
	elif winning:
		var q := clock * 9.0
		match cosmetics.victory:
			"flex": uar = 1.55; lar = 3.0 + sin(q) * .12; ual = -1.55; lal = -3.0 - sin(q) * .12
			"dance": uar = 1.6 + sin(q) * .9; lar = uar + .9; ual = 1.6 - sin(q) * .9; lal = ual + .9; lean += sin(q) * .3; ulr = .4 * sin(q); ull = -.4 * sin(q)
			"pushup": uar = 1.6 + 1.3 * sin(q * .8); lar = uar; ual = uar; lal = uar; ulr = .1 + .5 * absf(sin(q * .4)); llr = ulr; ull = -ulr; lll = -ulr; if grounded and fmod(clock, .75) < dt: set_velocity_all(Vector2(0, -330))
			"guitar": uar = .5 + .35 * sin(q * 2.2); lar = 1.9 + .3 * sin(q * 2.2); ual = 1.2; lal = 2.1; lean = -dir * (.22 + .1 * sin(q)); ulr = .55; llr = -.1; ull = -.3; lll = -.5
			"robotdance": var k := int(clock * 2.6) % 4; uar = [1.57, 1.57, 0.2, 2.9][k]; lar = [3.1, 1.57, 1.6, 2.9][k]; ual = [-1.57, 1.57, -0.2, -1.57][k]; lal = [-1.57, 3.1, -1.6, -3.0][k]; lean = [0.0, .16, 0.0, -.16][k]
			"spin": uar = 2.9; lar = 3.0; ual = 2.9; lal = 3.0; if grounded and fmod(clock, 1.1) < dt: set_velocity_all(Vector2(0, -640)); (torso as RigidBody2D).angular_velocity = -dir * 13.0
			"bow": lean = dir * (0.55 + 0.5 * sin(clock * 3.0)); uar = 1.2; lar = 1.9; ual = -.6; lal = -.7
			_: uar = 2.8 + sin(q) * .3; lar = 3.0; ual = 2.8 - sin(q) * .3; lal = 3.0
		w_t = 1.5
	elif holding: uar = 1.75; lar = 2.1; ual = 1.6; lal = 2.0; w_t = 2.2
	elif mv != "":
		var p := atk_t / atk_dur; var a := smoothstep(0.0, 0.24, p); var b := smoothstep(0.24, 0.46, p); var c := smoothstep(0.78, 1.0, p)
		match mv:
			"sweep": ulr = lerpf(lerpf(ulr, -0.3, a), 1.5, b); llr = lerpf(lerpf(llr, -0.9, a), 1.5, b); ull = 1.5; lll = -0.9; lean = -dir * 0.55 * b; ual = -0.9; lal = -0.4
			"uppercut": uar = lerpf(lerpf(uar, -0.7, a), 3.0, b); lar = lerpf(lerpf(lar, 0.6, a), 3.1, b); w_t = lerpf(lerpf(w_t, -1.3, a), 1.7, b); lean += -dir * 0.2 * b + dir * 0.3 * a * (1.0 - b); ulr = 1.3 * b + 0.3; llr = -0.4; ual = -0.4
			"flykick": ulr = lerpf(ulr, 1.65, a); llr = lerpf(-0.9, 1.65, b); ull = 0.9; lll = -1.0; lean = -dir * 0.75 * a; uar = -0.7; lar = -0.2; ual = 0.9; lal = 2.0
			"push": uar = lerpf(lerpf(uar, 0.9, a), 1.6, b); lar = lerpf(lerpf(lar, 2.7, a), 1.6, b); ual = uar - 0.1; lal = lar - 0.1; w_t = 1.5; lean = dir * lerpf(-0.12 * a, 0.35, b)
			"ground": ulr = lerpf(lerpf(ulr, 1.9, a), 0.75, b); llr = lerpf(lerpf(llr, 0.2, a), 0.75, b); lean = dir * lerpf(-0.1, 0.25, b); uar = lerpf(uar, 2.6, a) - 1.8 * b; lar = uar + 0.4; w_t = lerpf(2.2, -0.9, b)
			"toss": uar = lerpf(0.6, 2.4, b); lar = uar; ual = uar; lal = uar; lean = dir * 0.3 * b
		if c > 0.0 and mv != "flykick": w_t = lerpf(w_t, 0.95, c)
	elif atk != "" and atk != "special":
		var p := atk_t / atk_dur
		var a := smoothstep(0.0, 0.26, p); var b := smoothstep(0.28, 0.5, p)
		var sw: String = wd.swing
		if combo == 2 and sw in ["slash", "overhead"]: sw = "rise"
		elif combo == 3 and sw in ["slash", "thrust"]: sw = "spin" if sw == "thrust" else "overhead"
		match sw:
			"rise": uar = lerpf(lerpf(uar, -0.5, a), 2.0 + aim, b); lar = lerpf(lerpf(lar, 0.1, a), 2.3 + aim, b); w_t = lerpf(lerpf(w_t, -1.2, a), 1.5 + aim, b); lean += dir * lerpf(0.25 * a, -0.12, b)
			"slash": uar = lerpf(lerpf(uar, 2.7, a), 0.85 + aim, b); lar = lerpf(lerpf(lar, 3.1, a), 1.15 + aim, b); w_t = lerpf(lerpf(w_t, 2.3, a), -0.55 + aim, b); lean += dir * lerpf(-0.18 * a, 0.28, b)
			"overhead": uar = lerpf(lerpf(uar, 3.1, a), 0.7 + aim, b); lar = lerpf(lerpf(lar, 3.5, a), 0.95 + aim, b); w_t = lerpf(lerpf(w_t, 2.7, a), -0.85 + aim, b); ual = uar * .9; lal = lar * .9; lean += dir * lerpf(-0.3 * a, 0.42, b)
			"thrust": uar = lerpf(lerpf(uar, -0.4, a), 1.55 + aim, b); lar = lerpf(lerpf(lar, 1.3, a), 1.57 + aim, b); w_t = lerpf(0.1, aim, b); lean += dir * 0.2 * b
			"spin": uar = lerpf(uar, 1.6, a); lar = 1.6; w_t = 2.9 - b * 6.0; lean += dir * 0.2 * b
			"shoot": uar = 1.57 + aim; lar = 1.57 + aim; w_t = aim; ual = 1.3 + aim; lal = 1.75 + aim
			"throw": uar = lerpf(lerpf(uar, 3.3, a), 1.4 + aim, b); lar = lerpf(lerpf(lar, 3.7, a), 1.4 + aim, b); w_t = lerpf(2.4, 0.2, b)
			"punch":
				if atk == "heavy" or combo == 3:
					ulr = lerpf(lerpf(ulr, -0.5, a), 1.75 + aim * .6, b); llr = lerpf(lerpf(llr, -1.6, a), 1.65 + aim * .6, b); lean -= dir * 0.4 * b; ual = 2.0; lal = 2.4
				elif atk_arm: ual = lerpf(lerpf(ual, -0.5, a), 1.6 + aim, b); lal = lerpf(lerpf(lal, 1.5, a), 1.6 + aim, b); lean += dir * 0.22 * b
				else: uar = lerpf(lerpf(uar, -0.5, a), 1.6 + aim, b); lar = lerpf(lerpf(lar, 1.5, a), 1.6 + aim, b); lean += dir * 0.22 * b
		if wd.has("dual") and atk == "light" and atk_arm == 1 and sw != "punch":
			ual = uar; lal = lar; uar = 0.4; lar = 1.3; w_t = 0.7
		if p > 0.72: w_t = lerpf(w_t, 0.95, (p - 0.72) / 0.28)
	elif atk == "special" and mv != "toss": uar = 2.9; lar = 3.0; ual = 2.9; lal = 3.0
	elif wd.has("proj"): w_t = 0.25
	if dash_t > 0.0 and flip <= 0.0: lean = dir * 1.1
	if crouch > 0.05 and mv == "": lean += dir * 0.28 * crouch
	if flip > 0.0 and atk == "": ulr = 1.9; llr = 0.0; ull = 1.6; lll = -0.3; ual = 1.4; lal = 2.2
	wang = lerpf(wang, w_t, 0.45 if atk != "" else 0.25)
	_t[0] = lean; _t[1] = lean * 0.4
	_t[2] = -dir * uar; _t[3] = -dir * lar; _t[4] = -dir * ual; _t[5] = -dir * lal
	_t[6] = -dir * ulr; _t[7] = -dir * llr; _t[8] = -dir * ull; _t[9] = -dir * lll
	if flip > 0.0 and atk == "":
		var turn := flip_dir * TAU * (1.0 - flip)
		for i in 10: _t[i] += turn

## Two-bone reach: angles of the upper and lower leg that put the foot at t (x is forward, y is down, unscaled).
static func _leg(t: Vector2) -> Vector2:
	var d := clampf(t.length(), 12.0, LEG * 2.0 - 0.3); var base := atan2(t.x, maxf(t.y, 1.0)); var k := acos(d / (LEG * 2.0))
	return Vector2(base + k, base - k)

func _muscles(power: float) -> void:
	if power <= 0.0: return
	var boost := 1.5 if atk != "" else 1.0
	for i in 10:
		var b: RigidBody2D = parts[i]
		var err := wrapf(_t[i] - b.rotation, -PI, PI)
		var want := clampf(err * 27.0, -34.0, 34.0)
		b.angular_velocity = lerpf(b.angular_velocity, want, minf(PARTS[i][5] * power * (boost if i >= 2 and i < 8 else 1.0), 0.85))
