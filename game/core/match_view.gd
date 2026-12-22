class_name MatchView
extends Node2D
## Everything you see and hear of a battle: camera, fighters, projectiles, particles, impact effects.

class Painter extends Node2D:
	var fn: Callable
	func _draw() -> void: fn.call(self)

var m: Match
var cam: Camera2D
var demo := false
var quality := 2
var focus_idx := -1           # local player in online/solo play
var parts: Array = []         # particles: [pos, vel, life, max, size, color, grav, kind]
var texts: Array = []
var rings: Array = []
var beams: Array = []
var trails := {}
var shake := 0.0
var hitstop := 0.0
var t := 0.0
var body_layer: Painter
var fx_layer: Painter
var prop_layer: Painter
var max_p := 260
var settings: Dictionary
signal banner(text: String, sub: String)

func setup(match_node: Match, is_demo := false) -> void:
	m = match_node; demo = is_demo; settings = Save.d.settings
	quality = int(settings.quality); max_p = [50, 140, 300, 520][quality]
	m.fx_event.connect(_on_fx)
	cam = Camera2D.new(); cam.position = Vector2(0, 80); cam.process_callback = Camera2D.CAMERA2D_PROCESS_IDLE; add_child(cam); cam.make_current()
	prop_layer = _layer(1, _draw_props); body_layer = _layer(2, _draw_fighters); fx_layer = _layer(8, _draw_fx)

func _layer(z: int, f: Callable) -> Painter:
	var p := Painter.new(); p.z_index = z; p.fn = f; add_child(p); return p

func _process(dt: float) -> void:
	if m == null or not is_instance_valid(m): return
	if hitstop > 0.0:
		hitstop -= dt / maxf(Engine.time_scale, 0.05)
		if hitstop <= 0.0: Engine.time_scale = m.time_scale
	t += dt
	if m.role == Match.Role.CLIENT: m.client_process(dt)
	_camera(dt); _particles(dt); _ambient(dt)
	m.arena.update_view(cam.position)
	prop_layer.queue_redraw(); body_layer.queue_redraw(); fx_layer.queue_redraw()

func _camera(dt: float) -> void:
	var lo := Vector2(1e9, 1e9); var hi := -lo; var n := 0
	for f in m.fighters:
		if f.dead and m.fighters.size() > 1: continue
		var p: Vector2 = f.center()
		if f.is_boss: lo = lo.min(p - Vector2(60, 190)); hi = hi.max(p + Vector2(60, 90))
		p = p.clamp(Vector2(-950, -560), Vector2(950, 420))
		lo = lo.min(p); hi = hi.max(p); n += 1
	if n == 0: lo = Vector2(-200, 0); hi = Vector2(200, 200)
	var vs := get_viewport_rect().size
	var want := (hi - lo) + Vector2(560, 430)
	var z := clampf(minf(vs.x / want.x, vs.y / want.y), 0.62, 1.45)
	if demo: z *= 0.92
	var c := (lo + hi) * 0.5 + Vector2(0, -34)
	c.y = minf(c.y, 330.0 - vs.y * 0.5 / z + 190.0)
	c.x = clampf(c.x, -620.0, 620.0)
	if demo: c.x -= vs.x * 0.17 / z
	var k := 1.0 - exp(-dt * 4.5)
	cam.position = cam.position.lerp(c, k); cam.zoom = cam.zoom.lerp(Vector2(z, z), k * 0.8)
	shake = maxf(0.0, shake - dt * 26.0)
	var s: float = shake * float(settings.shake)
	cam.offset = Vector2(sin(t * 91.0), cos(t * 77.0)) * s

func _pose(f: Fighter) -> PackedVector3Array:
	var k := Engine.get_physics_interpolation_fraction()
	var out := PackedVector3Array(); out.resize(10)
	for i in 10:
		var a: Vector3 = f.prev_pose[i]; var b: Vector3 = f.cur_pose[i]
		if absf(a.x - b.x) + absf(a.y - b.y) > 200.0: a = b
		out[i] = Vector3(lerpf(a.x, b.x, k), lerpf(a.y, b.y, k), lerp_angle(a.z, b.z, k))
	return out

func _draw_fighters(c: Painter) -> void:
	for f in m.fighters:
		var vx: float = f.torso.linear_velocity.x if f.torso is RigidBody2D else (f.cur_pose[0].x - f.prev_pose[0].x) * 60.0
		var pose := _pose(f)
		if f.grounded and not f.dead and quality > 0:
			c.draw_set_transform(Vector2(pose[0].x, pose[0].y + 80 * f.size), 0, Vector2(1, .22)); c.draw_circle(Vector2.ZERO, 34 * f.size, Color(0, 0, 0, .3)); c.draw_set_transform(Vector2.ZERO)
		FighterArt.draw(c, pose, f.cosmetics, f.size, f.dir, {"t": t + f.idx, "flash": f.flash, "burn": f.burn > 0, "frozen": f.frozen > 0, "shock": f.shock > 0, "blocking": f.blocking, "limp": f.limp, "dead": f.dead, "weapon": f.weapon if not f.dead else "fists", "wang": f.wang, "vx": vx})
		if demo or f.dead: continue
		var h := Vector2(pose[1].x, pose[1].y - 46 * f.size)
		var col := Color(CosmeticDB.COLORS[f.cosmetics.color])
		var font := UiKit.font_ui
		var nm: String = f.display_name
		var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		if not f.is_boss and m.mode != "survival" or f.team == 0:
			c.draw_string_outline(font, h - Vector2(w * .5, 6), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 7, Color("0b0c12")); c.draw_string(font, h - Vector2(w * .5, 6), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, col.lightened(.25) if col.get_luminance() > .1 else Color.WHITE)
		if m.mode == "survival" and f.team == 1 and not f.is_boss or f.has_meta("minion"):
			c.draw_rect(Rect2(h.x - 24, h.y - 2, 48, 7), Color("0b0c12")); c.draw_rect(Rect2(h.x - 22, h.y, 44 * clampf(f.hp / f.max_hp, 0, 1), 3), Color("ff2e63"))
		if f.idx == focus_idx: c.draw_colored_polygon(PackedVector2Array([h + Vector2(-8, -30), h + Vector2(8, -30), h + Vector2(0, -20)]), Color("ffc400"))

func _draw_props(c: Painter) -> void:
	for p in m.props:
		if p.hp <= 0 or p.body == null: continue
		c.draw_set_transform(p.body.position, p.body.rotation)
		var s: Vector2 = p.size; var r := Rect2(-s * .5, s); var k := Color("12131c")
		match p.kind:
			"crate":
				c.draw_rect(r.grow(2.5), k); c.draw_rect(r, Color("b87a3c")); c.draw_rect(r.grow(-7), Color("8f5a2a")); c.draw_line(r.position + Vector2(5, 5), r.end - Vector2(5, 5), Color("b87a3c"), 7); c.draw_rect(r, Color("d9a05f"), false, 3)
			"barrel":
				c.draw_rect(r.grow(2.5), k); c.draw_rect(r, Color("e0322b")); c.draw_rect(Rect2(-s.x * .5, -s.y * .32, s.x, 5), Color("7d1512")); c.draw_rect(Rect2(-s.x * .5, s.y * .24, s.x, 5), Color("7d1512"))
				c.draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(9, 6), Vector2(-9, 6)]), Color("ffc400")); c.draw_line(Vector2(0, -4), Vector2(0, 2), k, 2.5)
			"iceblock": c.draw_rect(r.grow(2.5), Color("4b8fb5")); c.draw_rect(r, Color("a9e4f7")); c.draw_line(Vector2(-20, -10), Vector2(-4, -24), Color.WHITE, 5); c.draw_line(Vector2(-18, 6), Vector2(8, -20), Color.WHITE, 3)
			"pillar":
				c.draw_rect(r.grow(2.5), k); c.draw_rect(r, Color("c9b48a")); for i in 3: c.draw_line(Vector2(-12 + i * 12, -s.y * .4), Vector2(-12 + i * 12, s.y * .4), Color("9d8960"), 4)
				c.draw_rect(Rect2(-s.x * .5, -s.y * .5, s.x, 12), Color("e2d2a8")); c.draw_rect(Rect2(-s.x * .5, s.y * .5 - 12, s.x, 12), Color("e2d2a8"))
	c.draw_set_transform(Vector2.ZERO)
	for d in m.drops:
		if d.t < 3.0 and fmod(d.t, .3) < .12: continue
		var p: Vector2 = d.pos + Vector2(0, sin(t * 4) * 3)
		if not d.ground and m.role != Match.Role.CLIENT:
			c.draw_arc(p + Vector2(0, -58), 34, PI, TAU, 16, Color("ff2e63"), 13); c.draw_line(p + Vector2(-34, -56), p, Color.WHITE, 1.5); c.draw_line(p + Vector2(34, -56), p, Color.WHITE, 1.5)
		c.draw_circle(p, 32 + sin(t * 5) * 3, Color("ffc400", .16)); c.draw_arc(p, 30, 0, TAU, 28, Color("ffc400", .8), 2.5, true)
		var l := float(WeaponDB.get_w(d.w).reach); var sc := minf(.8, 40.0 / maxf(l, 20))
		c.draw_set_transform(p + Vector2(-l * sc * .5, 5), -.4); WeaponDB.draw(c, d.w, t, sc); c.draw_set_transform(Vector2.ZERO)

func _draw_fx(c: Painter) -> void:
	for q in m.projectiles:
		var k := Engine.get_physics_interpolation_fraction() if m.role != Match.Role.CLIENT else 1.0
		Projectile.draw(c, q.kind, q.prev.lerp(q.pos, k) if not q.stuck_to else q.pos, q.rot, t)
	for r in rings:
		var f: float = r.a / r.d
		match r.k:
			"tele":
				c.draw_circle(r.p, r.r, Color("ff2e63", .10 + .08 * sin(t * 24))); c.draw_arc(r.p, r.r, 0, TAU, 40, Color("ff2e63", .8), 3); c.draw_arc(r.p, r.r * f, 0, TAU, 40, Color("ff2e63", .5), 3)
			"tline": c.draw_dashed_line(r.p, r.q, Color("ff2e63", .5 + .4 * sin(t * 26)), 4, 22)
			"beam": c.draw_line(r.p, r.q, Color("4dffb8", 1 - f), 46 * (1 - f)); c.draw_line(r.p, r.q, Color.WHITE, 18 * (1 - f))
			"arc": for i in 3: WeaponDB._zig(c, r.p, r.q, t + i * .4, Color("fff6a0" if i % 2 else "7db4ff", 1 - f), 4 - i)
			_: c.draw_arc(r.p, r.r * (1.0 - pow(1.0 - f, 3)), 0, TAU, 44, Color(r.c, 1 - f), 16 * (1 - f) + 1)
	for p in parts:
		var k: float = p[2] / p[3]; var col: Color = p[5]
		match p[7]:
			0: c.draw_circle(p[0], p[4] * k, Color(col, minf(1.0, k * 2)))
			1: c.draw_line(p[0], p[0] - p[1] * .035, Color(col, k), p[4] * k)
			2: c.draw_circle(p[0], p[4] * (1.6 - k), Color(col, k * .4))
			3: c.draw_set_transform(p[0], t * 9 + p[4]); c.draw_rect(Rect2(-p[4] * .5, -p[4] * .5, p[4], p[4] * .7), Color(col, minf(1, k * 2))); c.draw_set_transform(Vector2.ZERO)
			4: FighterArt._star(c, p[0], p[4] * k, col)
	for x in texts:
		var k: float = x.a / x.d; var sz: int = x.s
		var pop := 1.0 + maxf(0.0, .25 - k) * 2.4
		var w := UiKit.font_big.get_string_size(x.t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		c.draw_set_transform(x.p + Vector2(0, -54 * k), x.r, Vector2(pop, pop))
		c.draw_string_outline(UiKit.font_big, Vector2(-w * .5, 0), x.t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 9, Color("0b0c12", 1 - k * k)); c.draw_string(UiKit.font_big, Vector2(-w * .5, 0), x.t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(x.c, 1 - k * k))
	c.draw_set_transform(Vector2.ZERO)

func add_p(p: Vector2, v: Vector2, life: float, size: float, col: Color, g := 900.0, kind := 0) -> void:
	if parts.size() < max_p: parts.append([p, v, life, life, size, col, g, kind])

func burst(p: Vector2, n: int, sp: float, col: Color, size := 7.0, life := .5, g := 900.0, kind := 0) -> void:
	for i in int(n * [.35, .7, 1.0, 1.5][quality]): add_p(p, Vector2.from_angle(randf() * TAU) * sp * randf_range(.25, 1.0), life * randf_range(.5, 1.2), size * randf_range(.5, 1.2), col, g, kind)

func _particles(dt: float) -> void:
	for i in range(parts.size() - 1, -1, -1):
		var p: Array = parts[i]; p[2] -= dt
		if p[2] <= 0: parts[i] = parts[-1]; parts.pop_back(); continue
		p[1].y += p[6] * dt; p[0] += p[1] * dt
	for a in [rings, texts]:
		for i in range(a.size() - 1, -1, -1): a[i].a += dt; if a[i].a >= a[i].d: a.remove_at(i)

func _ambient(_dt: float) -> void:
	for f in m.fighters:
		if f.dead: continue
		var feet: Vector2 = f.end_pos(7); var vel: Vector2 = Vector2(f.cur_pose[0].x - f.prev_pose[0].x, f.cur_pose[0].y - f.prev_pose[0].y) * 60.0
		if f.burn > 0 and randf() < .5: add_p(f.center() + Vector2(randf_range(-14, 14), randf_range(-50, 40)), Vector2(0, -120), .45, 10, Color("ff7a2e" if randf() < .6 else "ffcf4a"), -200)
		if f.frost > 0 and randf() < .2: add_p(f.center() + Vector2(randf_range(-20, 20), randf_range(-50, 50)), Vector2(0, 30), .6, 5, Color("b8f3ff"), 40, 3)
		if f.float_t > 0 and randf() < .3: add_p(f.center() + Vector2(randf_range(-26, 26), 50), Vector2(0, -160), .5, 5, Color("b9a7ff"), -100)
		if vel.length() < 170 or quality == 0: continue
		match f.cosmetics.trail:
			"dust": if f.grounded and randf() < .22: add_p(feet, Vector2(-vel.x * .15, -40), .35, 8, Color(1, 1, 1, .5), 0, 2)
			"fire": if randf() < .5: add_p(feet, Vector2(0, -60), .4, 9, Color("ff7a2e"), -100)
			"ice": if randf() < .4: add_p(feet, Vector2(0, 10), .5, 7, Color("8fe9ff"), 100, 3)
			"rainbow": add_p(f.center(), Vector2.ZERO, .4, 11, Color.from_hsv(fmod(t, 1.0), .7, 1), 0)
			"stars": if randf() < .3: add_p(f.center(), Vector2(randf_range(-60, 60), -60), .6, 10, Color("ffc400"), 300, 4)

func text(p: Vector2, s: String, col: Color, size := 30, d := .75) -> void:
	texts.append({"p": p + Vector2(randf_range(-14, 14), -26), "t": s, "c": col, "s": size, "a": 0.0, "d": d, "r": randf_range(-.12, .12)})

func impact(s: float, stop := 0.0, vib := 0) -> void:
	if demo: return
	shake = maxf(shake, s)
	if stop > 0 and m.role == Match.Role.LOCAL and m.time_scale == 1.0: hitstop = stop; Engine.time_scale = .08
	if vib > 0 and settings.vibrate: Input.vibrate_handheld(vib); for j in Input.get_connected_joypads(): Input.start_joy_vibration(j, .3, .6, vib / 1000.0)

func _snd(n: String, v := 0.0) -> void: if not demo: Sfx.play(n, v)

func _on_fx(n: String, p: Vector2, d: Dictionary) -> void:
	match n:
		"hit", "hit_heavy":
			var big := n == "hit_heavy"; var c := Color(str(d.get("c", "ffffff")))
			burst(p, 16 if big else 8, 560 if big else 380, c.lightened(.3), 6, .3, 600, 1); burst(p, 5, 200, Color.WHITE, 9, .2, 0)
			rings.append({"k": "ring", "p": p, "r": 70 if big else 40, "a": 0.0, "d": .22, "c": Color.WHITE})
			if settings.numbers and not demo: text(p, str(int(round(float(d.get("d", 0))))), Color("ffc400") if d.get("h", false) else Color.WHITE, 40 if big else 28)
			if d.get("h", false) and big: text(p + Vector2(0, -30), Tr.t("BONK!"), Color("ff2e63"), 40, .9)
			_snd(n); impact(9 if big else 4, .07 if big else .025, 30 if big else 12)
		"swing": _snd("swing", -4)
		"swing_heavy": _snd("swing_heavy", -3)
		"block": _snd("block"); burst(p, 8, 320, Color("dfe8ff"), 5, .25, 300, 1); impact(3)
		"parry":
			_snd("parry"); burst(p, 16, 480, Color("fff3a0"), 9, .35, 0, 4); text(p, Tr.t("PARRY!"), Color("19e3ff"), 40, .9); impact(6, .09, 25)
		"jump": _snd("jump", -7); burst(p, 4, 120, Color(1, 1, 1, .6), 8, .3, 0, 2)
		"land": _snd("land", -5); burst(p, 6, 170, Color(1, 1, 1, .6), 9, .35, -60, 2)
		"boom":
			var r := float(d.get("r", 70)); _snd("boom" if r > 80 else "cannon"); rings.append({"k": "ring", "p": p, "r": r, "a": 0.0, "d": .35, "c": Color("ffcf4a")})
			burst(p, 22, r * 4.2, Color("ff7a2e"), 17, .5, 0); burst(p, 12, r * 3, Color("ffe27a"), 13, .35, 0); burst(p, 10, r * 2, Color("3a3f4b"), 20, .8, -120, 2); impact(15, .05, 45)
		"shockwave":
			var c: Color = {"burn": Color("ff7a2e"), "deepfreeze": Color("8fe9ff"), "freeze": Color("8fe9ff")}.get(d.get("e", ""), Color("ffc400"))
			_snd("shockwave"); rings.append({"k": "ring", "p": p, "r": float(d.r), "a": 0.0, "d": .45, "c": c}); burst(p, 26, float(d.r) * 3, c, 11, .5, 200); impact(13, 0, 40)
		"special": _snd("levelup", -5); burst(p, 14, 300, Color("ffc400"), 11, .5, -100, 4)
		"heal": _snd("heal"); burst(p, 18, 170, Color("4dff88"), 9, .8, -260); text(p, "+32", Color("4dff88"), 36)
		"ko":
			_snd("ko"); burst(p, 34, 720, Color(str(d.get("c", "ffffff"))), 13, .9, 900); burst(p, 14, 420, Color.WHITE, 12, .5, 200, 4); rings.append({"k": "ring", "p": p, "r": 230, "a": 0.0, "d": .5, "c": Color.WHITE})
			text(p, Tr.t("K.O.!"), Color("ff2e63"), 62, 1.3); impact(20, .22, 90)
		"ringout": _snd("ko", -3); burst(p, 26, 900, Color("19e3ff"), 12, .8, 700, 1); text(Vector2(clampf(p.x, -700, 700), 260), Tr.t("OUT!"), Color("19e3ff"), 54, 1.2); impact(14, 0, 60)
		"telegraph": rings.append({"k": "tele", "p": p, "r": float(d.r), "a": 0.0, "d": float(d.t)})
		"telegraph_line": rings.append({"k": "tline", "p": p, "q": Vector2(d.x, d.y), "a": 0.0, "d": float(d.t)})
		"beam": rings.append({"k": "beam", "p": p, "q": Vector2(d.x, d.y), "a": 0.0, "d": .4}); _snd("zap"); _snd("cannon"); impact(12, 0, 40)
		"arc": rings.append({"k": "arc", "p": p, "q": Vector2(d.x, d.y), "a": 0.0, "d": .22}); _snd("zap")
		"roar": _snd("roar"); impact(8); rings.append({"k": "ring", "p": p, "r": 170, "a": 0.0, "d": .4, "c": Color("ff2e63")})
		"phase": _snd("roar"); impact(18, .12, 90); banner.emit(Tr.t("PHASE %d") % int(d.n), "")
		"prop_hit": _snd("land"); burst(p, 4, 200, Color("d9a05f"), 6, .4, 900, 3)
		"prop_break": _snd("break"); burst(p, 16, 420, {"crate": Color("b87a3c"), "barrel": Color("e0322b"), "iceblock": Color("a9e4f7")}.get(d.get("k", ""), Color("c9b48a")), 13, .8, 1100, 3)
		"pickup": _snd("pickup"); text(p, Tr.t(WeaponDB.get_w(d.w).name), Color("ffc400"), 26, 1.0)
		"swap": _snd("click", -4)
		"empty": _snd("back"); text(p, Tr.t("EMPTY"), Color("ff2e63"), 24)
		"lava": _snd("flame"); burst(p, 20, 480, Color("ffb347"), 11, .7, 900)
		"bounce": _snd("bounce"); burst(p, 8, 240, Color("ff8fd0"), 8, .4, 300)
		"frozen": _snd("ice"); burst(p, 16, 260, Color("b8f3ff"), 9, .6, 500, 3)
		"shock": _snd("zap", -4); burst(p, 8, 300, Color("ffe95c"), 5, .25, 0, 1)
		"splat": _snd("land")
		"dot_burn": burst(p, 4, 120, Color("ff7a2e"), 7, .4, -200)
		"dot_bleed": burst(p, 4, 130, Color("c21f3a"), 5, .5, 900)
		"spawn_in": burst(p, 14, 260, Color("b05cff"), 9, .5, 0); _snd("vortex", -6)
		"proj_hit": burst(p, 5, 190, Color.WHITE, 5, .25, 300, 1)
		"fight": _snd("fight"); banner.emit(Tr.t("FIGHT!"), "")
		"wave": banner.emit(Tr.t("WAVE %d") % int(d.n), Tr.t("Boss incoming!") if d.boss else ""); _snd("fight")
		"wave_clear": banner.emit(Tr.t("WAVE CLEARED"), "+30 HP"); _snd("levelup")
		"next_round": pass
		_:
			if n.begins_with("shoot_"):
				var k := n.substr(6)
				_snd({"arrow": "bow", "bolt": "bow", "boomerang": "swing_heavy", "bomb": "swing_heavy", "sticky": "swing_heavy", "frost": "ice", "flame": "flame", "vortex": "vortex", "arc": "zap", "plasma": "cannon", "pellet": "cannon"}.get(k, "shoot"), -3)
				if k in ["pulse", "pellet", "plasma"]:
					var dv := Vector2.from_angle(float(d.get("r", 0))); for i in 5: add_p(p, dv.rotated(randf_range(-.5, .5)) * 330, .14, 9, Color("fff3a0"), 0)

func _exit_tree() -> void: Engine.time_scale = 1.0
