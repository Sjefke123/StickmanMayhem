class_name Arena
extends Node2D
## Builds an arena from ArenaDB: collision, moving platforms, hazards, drawing.

const KILL_Y := 760.0
const KILL_X := 1500.0

var id := "volcano"
var data: Dictionary
var time := 0.0
var movers: Array = []      # {body, base, d, period, phase, size, vel}
var vanishers: Array = []   # {body, shape, period, on, phase, rect, active}
var floors: Array = []      # {body, rect, t (shaking), down (broken)}: only the server decides when they break
var drifting := false       # rule change: every platform moves
var hit_cd := {}            # "hazard:fighter" -> time when it may hurt again
var layers: Array = []
var front: Node2D
var match_ref: Node = null
var quality := 2
var headless := DisplayServer.get_name() == "headless"

func setup(arena_id: String, m: Node) -> void:
	id = arena_id
	data = ArenaDB.get_a(id)
	match_ref = m
	if drifting: _drift()
	for s in data.get("collapse", []):
		var b := _make_body(Rect2(s[0], s[1], s[2], s[3]), true, false)
		floors.append({"body": b, "rect": Rect2(s[0], s[1], s[2], s[3]), "t": -1.0, "down": 0.0})
	for s in data.solids:
		_make_body(Rect2(s[0], s[1], s[2], s[3]), s[4] == "oneway", false)
	for s in data.movers:
		var b := _make_body(Rect2(0, 0, s[2], s[3]), s.size() < 9, true)
		movers.append({"solid": s.size() > 8, "body": b, "base": Vector2(s[0], s[1]), "d": Vector2(s[4], s[5]), "period": s[6], "phase": s[7], "size": Vector2(s[2], s[3]), "vel": Vector2.ZERO})
	for s in data.vanish:
		var b := _make_body(Rect2(s[0], s[1], s[2], s[3]), true, false)
		vanishers.append({"body": b, "period": s[4], "on": s[5], "phase": s[6], "rect": Rect2(s[0], s[1], s[2], s[3]), "active": true, "left": 1.0})
	if not headless:
		_build_visuals()
	advance(0.0)

func _make_body(r: Rect2, oneway: bool, kinematic: bool) -> PhysicsBody2D:
	var b: StaticBody2D = AnimatableBody2D.new() if kinematic else StaticBody2D.new()
	if kinematic: (b as AnimatableBody2D).sync_to_physics = false
	b.collision_layer = 8 if oneway else 1
	b.collision_mask = 0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.7 * float(data.grip) + 0.05
	b.physics_material_override = pm
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = r.size
	cs.shape = rs
	cs.position = r.size * 0.5
	cs.one_way_collision = oneway
	b.add_child(cs)
	b.position = r.position
	add_child(b)
	return b

## Turns every platform you can jump through into a slowly moving one.
func _drift() -> void:
	data = data.duplicate(true)
	var keep := []; var n := 0
	for s in data.solids:
		if s[4] == "oneway": data.movers.append([s[0], s[1], s[2], s[3], 95.0 if n % 2 == 0 else 0.0, 0.0 if n % 2 == 0 else 62.0, 6.0 + n, n * 0.3]); n += 1
		else: keep.append(s)
	data.solids = keep

## Authority only: floors start to shake when somebody stands on them, break, and return after five seconds.
func tick_floors(dt: float, fighters: Array) -> void:
	for f in floors:
		if f.down > 0.0:
			f.down -= dt
			if f.down <= 0.0: f.body.collision_layer = 8; f.t = -1.0
		elif f.t >= 0.0:
			f.t -= dt
			if f.t < 0.0: f.down = 5.0; f.body.collision_layer = 0; match_ref.fx("crumble", f.rect.get_center(), {})
		else:
			for q in fighters: if q.grounded and q.ground_obj == f.body: f.t = 0.8; break

func reset_floors() -> void:
	for f in floors: f.t = -1.0; f.down = 0.0; f.body.collision_layer = 8

func floor_mask() -> int:
	var m := 0
	for i in floors.size(): m |= (1 << i if floors[i].down <= 0.0 else 0) | (256 << i if floors[i].t >= 0.0 else 0)
	return m

func set_floor_mask(m: int) -> void:
	for i in floors.size(): floors[i].down = 0.0 if m & (1 << i) else 1.0; floors[i].t = 0.5 if m & (256 << i) else -1.0

## Moves the arena clock forward and updates platforms.
func advance(dt: float) -> void:
	time += dt
	for m in movers:
		var p: Vector2 = m.base + m.d * sin(TAU * (time / m.period + m.phase))
		m.vel = (p - m.body.position) / dt if dt > 0.0 else Vector2.ZERO
		m.body.position = p
	for v in vanishers:
		var f := fposmod(time / v.period + v.phase, 1.0)
		var act: bool = f < v.on
		v.left = (v.on - f) * v.period if act else 0.0
		if act != v.active:
			v.active = act
			v.body.collision_layer = 8 if act else 0

func surface_velocity(collider: Object, x: float) -> Vector2:
	for m in movers:
		if m.body == collider: return m.vel
	for h in data.hazards:
		if h.t == "conveyor" and x > h.x and x < h.x + h.w: return Vector2(h.speed, 0)
	return Vector2.ZERO

func in_quicksand(p: Vector2) -> bool:
	for h in data.hazards:
		if h.t == "quicksand" and p.x > h.x and p.x < h.x + h.w and p.y > h.y - 95 and p.y < h.y + 40: return true
	return false

## Sideways acceleration from wind and tilting decks.
func side_force() -> float:
	var f := 0.0
	for h in data.hazards:
		if h.t == "tilt": f += h.amp * sin(TAU * time / h.period)
		elif h.t == "wind":
			var c := time / float(h.period)
			var fr := fposmod(c, 1.0)
			if fr > 1.0 - h.on:
				f += h.force * (1.0 if int(floor(c)) % 2 == 0 else -1.0) * sin((fr - 1.0 + h.on) / h.on * PI)
	return f

func _pulse(h: Dictionary) -> float:
	return fposmod(time / float(h.period) + float(h.get("phase", 0.0)), 1.0)

func _rnd(n: int, salt: int) -> int:
	return absi(hash(n * 7919 + salt * 104729 + 17))

func lava_y(h: Dictionary) -> float:
	return h.y - maxf(0.0, sin(TAU * time / h.period - 0.8)) * h.amp

func pend_tip(h: Dictionary) -> Vector2:
	var a: float = h.amp * sin(TAU * (time / h.period + h.phase))
	return Vector2(h.x, h.y) + Vector2(sin(a), cos(a)) * h.len

func saw_pos(h: Dictionary) -> Vector2:
	return Vector2(h.x, h.y) + Vector2(h.dx, h.dy) * sin(TAU * time / h.period)

func ghost_pos(h: Dictionary) -> Vector2:
	var a = TAU * (time / h.period + h.phase)
	return Vector2(sin(a) * h.rx, h.y + sin(a * 2.0) * h.ry)

## Falling icicle or rock: [position, warning 0..1, falling]
func falling_state(h: Dictionary) -> Array:
	var n := int(floor(time / h.period))
	var f: float = time - n * h.period
	var x: float = h.xs[_rnd(n, 3) % h.xs.size()]
	var warn := 0.9
	if f < warn: return [Vector2(x, -560), f / warn, false]
	var ft := f - warn
	return [Vector2(x, -560 + 0.5 * 2600.0 * ft * ft), 1.0, true]

## Factory press: height of the plate above the floor, and whether it is on its way down.
func press_state(h: Dictionary) -> Array:
	var f := _pulse(h)
	if f < 0.62: return [230.0, false, f > 0.42]
	if f < 0.68: return [230.0 * (1.0 - (f - 0.62) / 0.06), true, false]
	if f < 0.76: return [0.0, false, false]
	return [230.0 * smoothstep(0.76, 1.0, f), false, false]

func dart_state(h: Dictionary) -> Array:
	var f := _pulse(h) * float(h.period)
	if f < 0.7: return [Vector2(h.x, h.y), false, f / 0.7]
	return [Vector2(h.x + h.dir * (f - 0.7) * 1300.0, h.y), true, 1.0]

func cart_pos(h: Dictionary) -> Vector2:
	return Vector2(h.x + h.dx * sin(TAU * time / h.period), h.y - 30)

func cannon_state(h: Dictionary) -> Array:
	var n := int(floor(time / h.period))
	var f: float = time - n * h.period
	var y: float = h.ys[_rnd(n, 5) % h.ys.size()]
	var dir := 1.0 if _rnd(n, 9) % 2 == 0 else -1.0
	if f < 1.1: return [Vector2(-900 * dir, y), f / 1.1, false, dir]
	return [Vector2((-900 + (f - 1.1) * 1150.0) * dir, y + 60.0 * (f - 1.1) * (f - 1.1)), 1.0, true, dir]

## Authority only: apply hazards to one fighter.
func apply_hazards(f: Node) -> void:
	var p: Vector2 = f.torso.global_position
	var feet: float = p.y + 78.0 * f.size
	var i := 0
	for h in data.hazards:
		i += 1
		match h.t:
			"lava":
				if feet > lava_y(h) and p.x > h.x and p.x < h.x + h.w and _ready_to_hit(i, f, 0.6):
					f.set_velocity_all(Vector2(-signf(p.x) * 160.0, -980.0))
					f.take_hit(12, Vector2.ZERO, "burn", null, p)
					match_ref.fx("lava", Vector2(p.x, lava_y(h)))
			"geyser":
				if _pulse(h) < h.on and absf(p.x - h.x) < 48 and p.y < h.y and p.y > h.y - 420:
					f.push(Vector2(0, -5200))
					if _ready_to_hit(i, f, 0.5): f.take_hit(7, Vector2.ZERO, "burn", null, p)
			"spikes":
				if p.x > h.x - 8 and p.x < h.x + h.w + 8 and feet > h.y - 14 and feet < h.y + 60 and _ready_to_hit(i, f, 0.7):
					f.set_velocity_all(Vector2((1.0 if p.x > h.x + h.w * .5 else -1.0) * 420.0, -640.0))
					f.take_hit(13, Vector2.ZERO, "bleed", null, Vector2(p.x, h.y))
			"bounce":
				if p.x > h.x - 6 and p.x < h.x + h.w + 6 and feet > h.y - 16 and feet < h.y + 40 and f.torso.linear_velocity.y > -100 and _ready_to_hit(i, f, 0.25):
					f.set_velocity_all(Vector2(f.torso.linear_velocity.x, -1180.0))
					match_ref.fx("bounce", Vector2(h.x + h.w * .5, h.y))
			"pendulum":
				var tip := pend_tip(h)
				if _near(f, tip, 46.0) and _ready_to_hit(i, f, 0.8):
					var a := cos(TAU * (time / h.period + h.phase))
					f.take_hit(20 if h.look == "axe" else 14, Vector2(signf(a) * 950.0, -480.0), "bleed" if h.look == "axe" else "none", null, tip)
			"laser":
				var ph := _pulse(h)
				if ph > 1.0 - h.on and _ready_to_hit(i, f, 0.35):
					var a := Vector2(h.x1, h.y1); var b := Vector2(h.x2, h.y2)
					if f.dist_to_segment(a, b) < 16.0:
						f.take_hit(11, Vector2(0, -360.0), "burn", null, p)
					else: hit_cd.erase(str(i, ":", f.idx))
			"electric":
				if _pulse(h) > 1.0 - h.on and p.x > h.x and p.x < h.x + h.w and feet > h.y - 14 and _ready_to_hit(i, f, 0.6):
					f.take_hit(10, Vector2(0, -420.0), "shock", null, Vector2(p.x, h.y))
			"saw":
				if _near(f, saw_pos(h), h.r + 6.0) and _ready_to_hit(i, f, 0.6):
					f.take_hit(16, (p - saw_pos(h)).normalized() * 800.0, "bleed", null, saw_pos(h))
			"press":
				var s := press_state(h)
				if s[1] and absf(p.x - h.x) < h.w * 0.5 + 14.0 and p.y < h.y and p.y > h.y - 260.0 and p.y - 60.0 * f.size < h.y - s[0] + 10.0 - 60.0 and _ready_to_hit(i, f, 1.0):
					f.take_hit(24, Vector2(signf(p.x - h.x + 0.1) * 620.0, -260.0), "none", null, Vector2(p.x, h.y - s[0]))
					match_ref.fx("slam", Vector2(p.x, h.y - 40))
			"dart":
				var s := dart_state(h)
				if s[1] and absf(s[0].x) < absf(h.x) + 40 and _near(f, s[0], 9.0) and _ready_to_hit(i, f, 1.0):
					if f.blocking and f.dir == -h.dir: match_ref.fx("block", s[0])
					else: f.take_hit(10, Vector2(h.dir * 420.0, -180.0), "bleed", null, s[0])
			"cart":
				if _near(f, cart_pos(h), 40.0) and _ready_to_hit(i, f, 0.8):
					f.take_hit(15, Vector2(cos(TAU * time / h.period) * 760.0, -560.0), "none", null, cart_pos(h))
			"ghost":
				if _near(f, ghost_pos(h), 34.0) and _ready_to_hit(i, f, 1.4):
					f.take_hit(9, (p - ghost_pos(h)).normalized() * 420.0, "freeze", null, ghost_pos(h))
			"falling":
				var s := falling_state(h)
				if s[2] and s[0].y < h.floor + 60 and _near(f, s[0], 26.0) and _ready_to_hit(i, f, 1.0):
					f.take_hit(h.dmg, Vector2(0, 240), h.fx, null, s[0])
			"cannon":
				var s := cannon_state(h)
				if s[2] and _near(f, s[0], 26.0) and _ready_to_hit(i, f, 1.0):
					f.take_hit(18, Vector2(s[3] * 1000.0, -350.0), "none", null, s[0])
					match_ref.fx("boom", s[0])

func _near(f: Node, p: Vector2, r: float) -> bool:
	return f.dist_to_segment(p, p) < r

func _ready_to_hit(i: int, f: Node, cd: float) -> bool:
	var k := str(i, ":", f.idx)
	if hit_cd.get(k, -1.0) > time: return false
	hit_cd[k] = time + cd
	return true

## For bots: is this spot dangerous now or in the next moment?
func danger_at(p: Vector2) -> bool:
	for h in data.hazards:
		match h.t:
			"spikes":
				if p.x > h.x - 45 and p.x < h.x + h.w + 45 and absf(p.y + 78 - h.y) < 80: return true
			"geyser":
				var ph := _pulse(h)
				if (ph > 0.9 or ph < h.on) and absf(p.x - h.x) < 80: return true
			"electric":
				if _pulse(h) > 1.0 - h.on - 0.12 and p.x > h.x - 20 and p.x < h.x + h.w + 20 and p.y > h.y - 120: return true
			"laser":
				if _pulse(h) > 1.0 - h.on - 0.12:
					if Geometry2D.get_closest_point_to_segment(p, Vector2(h.x1, h.y1), Vector2(h.x2, h.y2)).distance_to(p) < 80: return true
			"pendulum":
				if pend_tip(h).distance_to(p) < 130: return true
			"saw":
				if saw_pos(h).distance_to(p) < 130: return true
			"ghost":
				if ghost_pos(h).distance_to(p) < 120: return true
			"press":
				var ph := _pulse(h)
				if ph > 0.42 and ph < 0.72 and absf(p.x - h.x) < h.w * 0.5 + 40.0 and p.y > h.y - 260.0: return true
			"dart":
				var s := dart_state(h)
				if s[2] > 0.2 and absf(p.y - h.y) < 70 and (s[0].x - p.x) * h.dir < 0.0 and absf(s[0].x - p.x) < 420: return true
			"cart":
				if cart_pos(h).distance_to(p) < 150: return true
			"falling":
				var s := falling_state(h)
				if absf(s[0].x - p.x) < 55 and s[0].y < p.y: return true
			"lava":
				if p.y + 78 > lava_y(h) - 60: return true
			"quicksand":
				if in_quicksand(p): return true
	return false

## Is there ground under this point (used by bots near ledges)?
func ground_below(x: float, y: float, depth: float) -> bool:
	for s in data.solids:
		if x > s[0] and x < s[0] + s[2] and s[1] > y - 20 and s[1] < y + depth: return true
	for f in floors:
		var r: Rect2 = f.rect
		if f.down <= 0.0 and f.t < 0.0 and x > r.position.x and x < r.end.x and r.position.y > y - 20 and r.position.y < y + depth: return true
	for m in movers:
		var q: Vector2 = m.body.position
		if x > q.x and x < q.x + m.size.x and q.y > y - 20 and q.y < y + depth: return true
	for v in vanishers:
		var r: Rect2 = v.rect
		if v.active and v.left > 0.6 and x > r.position.x and x < r.end.x and r.position.y > y - 20 and r.position.y < y + depth: return true
	return false

# ---------------------------------------------------------------- drawing

func _build_visuals() -> void:
	for i in 4:
		var n := ArenaLayer.new()
		n.arena = self
		n.depth = i
		n.z_index = -100 + i
		add_child(n)
		layers.append(n)
	var st := ArenaLayer.new()
	st.arena = self
	st.depth = 10
	st.z_index = -20
	add_child(st)
	front = ArenaLayer.new()
	front.arena = self
	front.depth = 11
	front.z_index = 5
	add_child(front)

func update_view(cam: Vector2) -> void:
	for i in layers.size():
		layers[i].position = cam * [1.0, 0.86, 0.68, 0.45][i]
	if front: front.queue_redraw()
