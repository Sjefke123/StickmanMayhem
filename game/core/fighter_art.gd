class_name FighterArt
extends RefCounted
## Draws a stickman from its ten part transforms (x, y, rotation). Shared by battles, menus and icons.

const INK := Color("14151d")
const HALF := [24.0, 15.0, 12.0, 12.0, 12.0, 12.0, 13.5, 13.5, 13.5, 13.5]

static func ends(pose: PackedVector3Array, i: int, s: float) -> Array:
	var p := Vector2(pose[i].x, pose[i].y); var a := Vector2(0, HALF[i] * s).rotated(pose[i].z)
	return [p - a, p + a]

## Forward kinematics for menus. a = raise angles like Fighter._pose: [lean, uar, lar, ual, lal, ulr, llr, ull, lll]
static func pose_from(o: Vector2, dir: float, s: float, a: Array) -> PackedVector3Array:
	var out := PackedVector3Array(); out.resize(10)
	out[0] = Vector3(o.x, o.y, a[0] * dir)
	var top := o - Vector2(0, 24 * s).rotated(a[0] * dir); var hip := o + Vector2(0, 24 * s).rotated(a[0] * dir)
	var hp := top - Vector2(0, 15 * s).rotated(a[0] * dir * .4); out[1] = Vector3(hp.x, hp.y, a[0] * dir * .4)
	var sh := o - Vector2(0, 20 * s).rotated(a[0] * dir)
	for k in 4:
		var st := sh if k < 2 else hip
		var u := 2 + k * 2
		for j in 2:
			var r: float = -dir * a[1 + k * 2 + j]; var h: float = HALF[u + j] * s
			var c := st + Vector2(0, h).rotated(r); out[u + j] = Vector3(c.x, c.y, r); st = c + Vector2(0, h).rotated(r)
	return out

static func draw(c: CanvasItem, pose: PackedVector3Array, cos: Dictionary, s: float, dir: float, o: Dictionary = {}) -> void:
	var t: float = o.get("t", 0.0)
	var col := Color(CosmeticDB.COLORS[int(cos.color)])
	var flash: float = o.get("flash", 0.0)
	if o.get("frozen", false): col = Color("8fe9ff")
	elif o.get("burn", false): col = col.lerp(Color("ff7a2e"), .35 + .25 * sin(t * 30))
	col = col.lerp(Color.WHITE, clampf(flash, 0, 1) * .8)
	if o.get("dead", false): col = col.lerp(Color("555a6a"), .45)
	var line := INK; var w := 12.0 * s; var ow := w + 7.0 * s
	var skin: String = cos.skin
	if skin == "outline": line = col; col = INK
	elif skin == "skeleton": col = Color("f2efe2").lerp(col, .12)
	elif skin == "gold": col = Color("ffcf3a").lerp(Color("fff6c9"), .5 + .5 * sin(t * 3))
	elif skin == "magma": line = Color("2a0f0a")
	elif skin == "robot": col = col.lerp(Color("aab4c4"), .55)
	var back := [[4, 5], [8, 9]]; var frontl := [[6, 7], [2, 3]]
	var tor := ends(pose, 0, s); var hrot: float = pose[1].z; var head := Vector2(pose[1].x, pose[1].y) + Vector2(0, -4.5 * s).rotated(hrot); var hr := 21.0 * s
	var gear := col.darkened(.42) if skin != "outline" else INK
	if cos.acc == "cape": _cape(c, tor[0], tor[1], dir, s, t, col, float(o.get("vx", 0.0)))
	if cos.acc == "backpack":
		var b: Vector2 = (tor[0] as Vector2).lerp(tor[1], .4) - Vector2(dir * 13 * s, 0)
		c.draw_circle(b, 12 * s, INK); c.draw_circle(b, 9.5 * s, Color("7c879c")); c.draw_circle(b + Vector2(0, 12 * s), (5 + sin(t * 30)) * s, Color("ff9f43"))
	if skin == "glitch":
		var g := sin(t * 13) * 5 * s
		for q in [[Vector2(g, 0), Color("19e3ff", .5)], [Vector2(-g, 1), Color("ff2e63", .5)]]:
			for l in back + frontl: _limb(c, pose, l, s, q[1], w, q[0])
			c.draw_line(tor[0] + q[0], tor[1] + q[0], q[1], w); c.draw_circle(head + q[0], hr, q[1])
	for l in back: _limb(c, pose, l, s, line, ow, Vector2.ZERO)
	for l in back: _limb(c, pose, l, s, col.darkened(.16) if skin != "outline" else col, w, Vector2.ZERO); _detail(c, pose, l, s, skin, col, t)
	_boot(c, pose, 9, s, dir, line, gear.darkened(.15))
	c.draw_line(tor[0], tor[1], line, ow + 5 * s, true); _cap(c, tor[1], ow * .5 + 1.5 * s, line); _cap(c, tor[0], ow * .5 + 2.5 * s, line)
	for l in frontl: _limb(c, pose, l, s, line, ow, Vector2.ZERO)
	c.draw_line(tor[0], tor[1], col, w + 5 * s, true); _cap(c, tor[1], w * .5 + 1.5 * s, col); _cap(c, tor[0], w * .5 + 2.5 * s, col)
	if skin == "skeleton":
		for i in 3:
			var q: Vector2 = (tor[0] as Vector2).lerp(tor[1], .25 + i * .2); c.draw_line(q - Vector2(9, 0) * s, q + Vector2(9, 0) * s, INK, 3 * s)
	if skin != "outline": _shine(c, tor[0], tor[1], s, col, dir, 1.4)
	_detail(c, pose, [0], s, skin, col, t)
	_limb(c, pose, frontl[0], s, col, w, Vector2.ZERO); _gloss(c, pose, frontl[0], s, skin, col, dir); _detail(c, pose, frontl[0], s, skin, col, t)
	_boot(c, pose, 7, s, dir, line, gear)
	# head
	c.draw_circle(head, hr + 3.5 * s, line, true, -1, true); c.draw_circle(head, hr, col, true, -1, true)
	if skin != "outline":
		c.draw_arc(head, hr - 2.6 * s, .25 if dir > 0 else 1.2, 1.95 if dir > 0 else 2.9, 14, col.darkened(.2), 4.6 * s, true)
		c.draw_circle(head + Vector2(-dir * 6.5, -8.5) * s, 3.6 * s, Color(1, 1, 1, .6), true, -1, true)
	if skin == "magma": c.draw_arc(head, hr * .6, 2.2, 4.4, 8, Color("ffb347"), 3 * s)
	c.draw_set_transform(head, hrot, Vector2(dir, 1) * s * 1.24)
	_face(c, cos, skin, o, t); _hat(c, cos, t, col)
	c.draw_set_transform(Vector2.ZERO)
	if cos.acc == "scarf":
		var n: Vector2 = tor[0]; var sc := Color("ff2e63") if int(cos.color) != 1 else Color("ffc400")
		c.draw_line(n - Vector2(9, 0) * s, n + Vector2(9, 0) * s, sc, 8 * s, true)
		var pl := PackedVector2Array([n])
		for i in range(1, 6): pl.append(n + Vector2(-dir * i * 9, 2 + sin(t * 8 + i) * 4 + i) * s)
		c.draw_polyline(pl, sc, 6 * s, true)
	elif cos.acc == "bowtie":
		var n: Vector2 = (tor[0] as Vector2) + Vector2(dir * 4, 4) * s
		c.draw_colored_polygon(PackedVector2Array([n, n + Vector2(-9, -6) * s, n + Vector2(-9, 6) * s]), Color("ff2e63")); c.draw_colored_polygon(PackedVector2Array([n, n + Vector2(9, -6) * s, n + Vector2(9, 6) * s]), Color("ff2e63"))
	elif cos.acc == "medal":
		var n: Vector2 = (tor[0] as Vector2).lerp(tor[1], .5) + Vector2(dir * 3, 0) * s; c.draw_line(tor[0], n, Color("19e3ff"), 3 * s); c.draw_circle(n, 6 * s, Color("ffc400")); c.draw_circle(n, 3 * s, Color("fff3c0"))
	# weapon, then the front arm on top of the grip
	var hand: Vector2 = ends(pose, 3, s)[1]
	var wid: String = o.get("weapon", "fists")
	if wid != "fists":
		c.draw_set_transform(hand, Vector2(dir * cos(float(o.get("wang", .9))), -sin(float(o.get("wang", .9)))).angle(), Vector2(1, dir))
		WeaponDB.draw(c, wid, t, s); c.draw_set_transform(Vector2.ZERO)
	_limb(c, pose, frontl[1], s, col, w, Vector2.ZERO); _gloss(c, pose, frontl[1], s, skin, col, dir); _detail(c, pose, frontl[1], s, skin, col, t)
	_glove(c, hand, s, line, gear); _glove(c, ends(pose, 5, s)[1], s, line, gear)
	if o.get("blocking", false):
		var m: Vector2 = (tor[0] as Vector2).lerp(tor[1], .3) + Vector2(dir * 20, 0) * s
		c.draw_arc(m, 46 * s, (0.0 if dir > 0 else PI) - .95, (0.0 if dir > 0 else PI) + .95, 18, Color("ffffff", .75), 5 * s, true)
	if o.get("frozen", false):
		var m: Vector2 = (tor[0] as Vector2).lerp(tor[1], .7)
		c.draw_rect(Rect2(m - Vector2(38, 74) * s, Vector2(76, 142) * s), Color("b8f3ff", .38)); c.draw_rect(Rect2(m - Vector2(38, 74) * s, Vector2(76, 142) * s), Color("ffffff", .8), false, 3)
	if o.get("shock", false): for i in 3: WeaponDB._zig(c, tor[1], head + Vector2(sin(t * 50 + i * 2) * 26, -10) * s, t + i, Color("ffe95c"), 3)
	if o.get("limp", false) and not o.get("dead", false):
		for i in 3:
			var a := t * 5 + i * TAU / 3; _star(c, head + Vector2(cos(a) * 24, -24 + sin(a) * 7) * s, 6 * s, Color("ffc400"))

static func _star(c: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	if r < 1.2: return
	var q := PackedVector2Array()
	for i in 10: q.append(p + Vector2.from_angle(-PI / 2 + i * PI / 5) * (r if i % 2 == 0 else r * .45))
	c.draw_colored_polygon(q, col)

static func _cap(c: CanvasItem, p: Vector2, r: float, col: Color) -> void: c.draw_circle(p, r, col, true, -1, true)

static func _limb(c: CanvasItem, pose: PackedVector3Array, l: Array, s: float, col: Color, w: float, off: Vector2) -> void:
	var a := ends(pose, l[0], s); var b := ends(pose, l[1], s); var k: Vector2 = ((a[1] as Vector2) + b[0]) * .5 + off
	c.draw_line(a[0] + off, k, col, w, true); c.draw_line(k, b[1] + off, col, w, true); _cap(c, k, w * .5, col); _cap(c, b[1] + off, w * .5, col); _cap(c, a[0] + off, w * .5, col)

static func _gloss(c: CanvasItem, pose: PackedVector3Array, l: Array, s: float, skin: String, col: Color, dir: float) -> void:
	if skin == "outline": return
	for i in l: var e := ends(pose, i, s); _shine(c, e[0], e[1], s, col, dir, 1.0)

## Light stroke on the upper left side of a limb
static func _shine(c: CanvasItem, a: Vector2, b: Vector2, s: float, col: Color, _dir: float, k: float) -> void:
	var n := (b - a).orthogonal().normalized(); if n.dot(Vector2(-.6, -.8)) < 0: n = -n
	n *= 2.4 * s * k; c.draw_line(a.lerp(b, .12) + n, a.lerp(b, .88) + n, col.lerp(Color.WHITE, .5), 2.4 * s, true)

static func _detail(c: CanvasItem, pose: PackedVector3Array, l: Array, s: float, skin: String, col: Color, t: float) -> void:
	if skin in ["solid", "outline", "gold", "glitch", "skeleton"]: return
	for i in l:
		var e := ends(pose, i, s); var a: Vector2 = e[0]; var b: Vector2 = e[1]; var n := (b - a).orthogonal().normalized() * 5 * s
		match skin:
			"stripes": for q in [.3, .7]: c.draw_line(a.lerp(b, q) - n, a.lerp(b, q) + n, col.darkened(.45), 4 * s)
			"robot": c.draw_circle(b, 4.5 * s, INK); c.draw_circle(b, 2.5 * s, Color("19e3ff")); c.draw_line(a.lerp(b, .5) - n, a.lerp(b, .5) + n, INK, 2 * s)
			"magma": c.draw_line(a.lerp(b, .15), a.lerp(b, .85), Color("ffb347").lerp(Color("ff3b1f"), .5 + .5 * sin(t * 4 + i)), 3.5 * s, true)

static func _cape(c: CanvasItem, a: Vector2, b: Vector2, dir: float, s: float, t: float, col: Color, vx: float) -> void:
	var sway := clampf(absf(vx) / 430.0, 0, 1) * 34 + sin(t * 5) * 5
	var e := b + Vector2(-dir * (18 + sway), 34 - sway * .5) * s
	var q := PackedVector2Array([a + Vector2(-8, 2) * s, a + Vector2(8, 2) * s, e + Vector2(14 * dir, 0) * s, e + Vector2(-8 * dir, 3 + sin(t * 7) * 4) * s])
	var k := col.darkened(.35).lerp(Color("8a1f3d"), .5)
	c.draw_primitive(q, PackedColorArray([k, k, k, k]), PackedVector2Array())

static func _eye(c: CanvasItem, p: Vector2, k: Color, t: float, big: float) -> void:
	if fmod(t + big, 3.7) < .11: c.draw_line(p + Vector2(-4, 1), p + Vector2(4, 1), k, 2.4, true); return
	var q := PackedVector2Array(); var u := PackedVector2Array()
	for i in 16: var a := Vector2.from_angle(i * TAU / 16); q.append(p + a * Vector2(5.4 + big, 7.2 + big)); u.append(p + a * Vector2(3.9 + big, 5.7 + big))
	c.draw_colored_polygon(q, INK); c.draw_colored_polygon(u, Color.WHITE)
	c.draw_circle(p + Vector2(1.3, .6), 2.7, INK, true, -1, true); c.draw_circle(p + Vector2(.4, -1), 1, Color.WHITE)

## Boot at the end of a lower leg
static func _boot(c: CanvasItem, pose: PackedVector3Array, i: int, s: float, dir: float, line: Color, col: Color) -> void:
	var a: float = pose[i].z; var p: Vector2 = ends(pose, i, s)[1]
	c.draw_set_transform(p, a, Vector2(dir, 1) * s)
	var q := PackedVector2Array([Vector2(-7, -9), Vector2(6, -9), Vector2(7, -4), Vector2(14, -2), Vector2(17, 2), Vector2(16, 6), Vector2(-8, 6)])
	var o := q.duplicate(); o.append(q[0]); c.draw_polyline(o, line, 7, true); for v in q: c.draw_circle(v, 3.5, line)
	c.draw_colored_polygon(q, col); c.draw_line(Vector2(-8, 5), Vector2(16, 5), Color("f4f6fb") if line == INK else line, 2.6); c.draw_line(Vector2(-5, -6.5), Vector2(4.5, -6.5), col.lerp(Color.WHITE, .45), 2.4)
	c.draw_set_transform(Vector2.ZERO)

static func _glove(c: CanvasItem, p: Vector2, s: float, line: Color, col: Color) -> void:
	c.draw_circle(p, 11 * s, line, true, -1, true); c.draw_circle(p, 7.8 * s, col, true, -1, true); c.draw_circle(p + Vector2(-2.4, -2.6) * s, 2.3 * s, col.lerp(Color.WHITE, .6), true, -1, true)

static func _face(c: CanvasItem, cos: Dictionary, skin: String, o: Dictionary, t: float) -> void:
	var k := INK if skin != "outline" else Color.WHITE
	if skin == "magma": k = Color("ffe27a")
	if o.get("dead", false) or cos.eyes == "cross":
		for x in [1.0, 10.0]: c.draw_line(Vector2(x - 3, -5), Vector2(x + 3, 1), k, 2.5); c.draw_line(Vector2(x + 3, -5), Vector2(x - 3, 1), k, 2.5)
	else:
		match cos.eyes:
			"dots": _eye(c, Vector2(1.5, -2), k, t, 0); _eye(c, Vector2(11, -2), k, t, 0)
			"angry":
				_eye(c, Vector2(1.5, -1), k, t, 0); _eye(c, Vector2(11, -1), k, t, 0)
				c.draw_colored_polygon(PackedVector2Array([Vector2(-5, -10.5), Vector2(6.8, -5.8), Vector2(6.2, -2.6), Vector2(-5.5, -6.8)]), k); c.draw_colored_polygon(PackedVector2Array([Vector2(16.5, -10.5), Vector2(7.2, -5.8), Vector2(7.6, -2.6), Vector2(17, -6.8)]), k)
			"wide": _eye(c, Vector2(0, -3), k, t, 1.6); _eye(c, Vector2(12, -3), k, t, 1.6)
			"cyclops": c.draw_circle(Vector2(6, -2), 7.5, Color.WHITE); c.draw_arc(Vector2(6, -2), 7.5, 0, TAU, 16, k, 1.8); c.draw_circle(Vector2(8 + sin(t * 2), -2), 3.4, k)
			"sleepy": c.draw_line(Vector2(-2, -1), Vector2(5, -1), k, 2.6); c.draw_line(Vector2(8, -1), Vector2(14, -1), k, 2.6)
			"visor": c.draw_rect(Rect2(-5, -7, 22, 8), INK); c.draw_rect(Rect2(-3, -5.5, 18, 5), Color("19e3ff")); c.draw_rect(Rect2(-3 + fposmod(t * 14, 15), -5.5, 3, 5), Color.WHITE)
	match cos.face:
		"smile": c.draw_arc(Vector2(6, 5), 5, .25, PI - .25, 10, k, 2.2)
		"grin": c.draw_colored_polygon(PackedVector2Array([Vector2(-1, 5), Vector2(13, 4), Vector2(9, 11), Vector2(3, 11)]), Color.WHITE); c.draw_line(Vector2(-1, 5), Vector2(13, 4), k, 2); c.draw_line(Vector2(6, 4.5), Vector2(6, 11), k, 1.4)
		"frown": c.draw_arc(Vector2(6, 12), 5.5, PI + .3, TAU - .3, 10, k, 2.2)
		"tongue": c.draw_line(Vector2(1, 6), Vector2(12, 6), k, 2.2); c.draw_circle(Vector2(8, 9), 3.6, Color("ff4f79"))
		"fangs": c.draw_line(Vector2(0, 6), Vector2(13, 6), k, 2.2); for x in [2.0, 9.0]: c.draw_colored_polygon(PackedVector2Array([Vector2(x, 6), Vector2(x + 4, 6), Vector2(x + 2, 12)]), Color.WHITE)
		"moustache": c.draw_colored_polygon(PackedVector2Array([Vector2(6, 3), Vector2(16, 8), Vector2(10, 9), Vector2(6, 7), Vector2(1, 9), Vector2(-5, 8)]), Color("4a2a18"))

static func _hat(c: CanvasItem, cos: Dictionary, t: float, col: Color) -> void:
	match cos.hat:
		"headband":
			var h := Color("ff2e63") if int(cos.color) != 1 else Color("f4f6fb")
			c.draw_line(Vector2(-16, -9), Vector2(16, -10), h, 6); c.draw_line(Vector2(-16, -9), Vector2(-31, -4 + sin(t * 9) * 4), h, 4.5); c.draw_line(Vector2(-16, -8), Vector2(-28, 3 + cos(t * 8) * 4), h, 4)
		"cap": _pl(c, [Vector2(-17, -7), Vector2(-14, -19), Vector2(0, -24), Vector2(13, -18), Vector2(16, -8), Vector2(29, -6), Vector2(28, -3), Vector2(-17, -4)], Color("3d7bff"))
		"tophat": _pl(c, [Vector2(-23, -12), Vector2(-14, -13), Vector2(-15, -40), Vector2(15, -40), Vector2(14, -13), Vector2(23, -12), Vector2(23, -8), Vector2(-23, -8)], Color("2b2e3d")); c.draw_line(Vector2(-14, -16), Vector2(14, -16), Color("ff2e63"), 5)
		"pirate": _pl(c, [Vector2(-28, -8), Vector2(-22, -20), Vector2(0, -33), Vector2(22, -20), Vector2(28, -8), Vector2(0, -13)], Color("22252f")); c.draw_circle(Vector2(1, -21), 5, Color.WHITE); c.draw_circle(Vector2(-1, -21), 1.3, INK); c.draw_circle(Vector2(3, -21), 1.3, INK)
		"viking":
			for x in [-1.0, 1.0]: _pl(c, [Vector2(x * 13, -14), Vector2(x * 26, -20), Vector2(x * 27, -36), Vector2(x * 19, -26), Vector2(x * 10, -21)], Color("f4eeda"))
			_pl(c, [Vector2(-18, -6), Vector2(-14, -20), Vector2(0, -26), Vector2(14, -20), Vector2(18, -6)], Color("9aa4b5")); c.draw_line(Vector2(-18, -7), Vector2(18, -7), Color("d8a02f"), 4)
		"wizard": _pl(c, [Vector2(-25, -7), Vector2(-13, -13), Vector2(-6, -44), Vector2(-16, -52), Vector2(2, -48), Vector2(13, -13), Vector2(25, -7)], Color("5b3fd6")); _star(c, Vector2(0, -24), 6, Color("ffc400"))
		"mohawk": for i in 5: _pl(c, [Vector2(-16 + i * 6, -12), Vector2(-19 + i * 7, -36 + absf(i - 2) * 4), Vector2(-7 + i * 6, -12)], Color("4dff88") if int(cos.color) != 3 else Color("ff2e63"))
		"halo": _ring(c, Vector2(0, -27 + sin(t * 3) * 2))
		"crown": _pl(c, [Vector2(-16, -9), Vector2(-19, -29), Vector2(-8, -19), Vector2(0, -33), Vector2(8, -19), Vector2(19, -29), Vector2(16, -9)], Color("ffc400")); for x in [-8.0, 0.0, 8.0]: c.draw_circle(Vector2(x, -13), 2.4, Color("ff2e63"))

static func _ring(c: CanvasItem, p: Vector2) -> void:
	var q := PackedVector2Array()
	for i in 25: q.append(p + Vector2(cos(i * TAU / 24) * 17, sin(i * TAU / 24) * 5))
	c.draw_polyline(q, Color("ffc400", .35), 9); c.draw_polyline(q, Color("fff3a0"), 4)

static func _pl(c: CanvasItem, p: Array, col: Color) -> void:
	var q := PackedVector2Array(p); c.draw_colored_polygon(q, col); for v in p: c.draw_circle(v, 1.4, INK)
	q.append(q[0]); c.draw_polyline(q, INK, 2.8, true)
	c.draw_colored_polygon(PackedVector2Array(p), col)
