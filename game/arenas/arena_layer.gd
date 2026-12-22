class_name ArenaLayer
extends Node2D
## One drawn layer of an arena. depth 0-3 = parallax backdrop, 10 = platforms, 11 = moving parts and hazards.

var arena: Arena
var depth := 0
const INK := Color("12131c")

func _draw() -> void:
	match depth:
		0: _sky()
		1, 2, 3: _backdrop()
		10: _platforms()
		11: _dynamic()

func _sky() -> void:
	var a := Color(arena.data.sky[0]); var b := Color(arena.data.sky[1])
	var w := 4200.0
	draw_polygon(PackedVector2Array([Vector2(-w, -2000), Vector2(w, -2000), Vector2(w, -700), Vector2(-w, -700)]), PackedColorArray([a, a, a, a]))
	draw_polygon(PackedVector2Array([Vector2(-w, -700), Vector2(w, -700), Vector2(w, 420), Vector2(-w, 420)]), PackedColorArray([a, a, b, b]))
	draw_polygon(PackedVector2Array([Vector2(-w, 420), Vector2(w, 420), Vector2(w, 2200), Vector2(-w, 2200)]), PackedColorArray([b, b, b.darkened(.5), b.darkened(.5)]))
	var r := RandomNumberGenerator.new(); r.seed = 7
	match arena.data.style:
		"space", "haunted", "pirate", "frozen", "castle":
			for i in 260:
				var p := Vector2(r.randf_range(-1900, 1900), r.randf_range(-1100, 260 if arena.data.style == "space" else -140))
				draw_circle(p, r.randf_range(.8, 2.6), Color(1, 1, 1, r.randf_range(.2, .9)))
	match arena.data.style:
		"space":
			_glow(Vector2(560, -240), 420, Color("7a4dff"), .25)
			draw_circle(Vector2(560, -240), 210, Color("d3683f"))
			for i in 7: draw_line(Vector2(560 - sqrt(210.0 * 210.0 - pow(-150 + i * 48, 2)), -390 + i * 48), Vector2(560 + sqrt(210.0 * 210.0 - pow(-150 + i * 48, 2)), -390 + i * 48), Color("e98a5b" if i % 2 else "b04f35"), 20)
			draw_arc(Vector2(620, -210), 214, .2, 1.9, 40, Color(0, 0, 0, .0), 2)
			_ellipse(Vector2(560, -240), 370, 60, -.3, Color("ffdca0"), 9)
		"haunted", "pirate", "castle":
			_glow(Vector2(-420, -300), 330, Color("fff3c9"), .22)
			draw_circle(Vector2(-420, -300), 92, Color("fff3d6"))
			for q in [[-450, -320, 18], [-390, -270, 12], [-410, -340, 9], [-440, -262, 10]]: draw_circle(Vector2(q[0], q[1]), q[2], Color("e6d6ae"))
		"classic":
			_glow(Vector2(330, -120), 520, Color("fff0c4"), .5); draw_circle(Vector2(330, -120), 150, Color("ff7a52"))
			for i in 5: draw_rect(Rect2(170, -96 + i * 34, 320, 5 + i * 3), b)
		"neon":
			_glow(Vector2(0, 240), 1200, Color("ff3fb4"), .32); _glow(Vector2(-500, -420), 420, Color("19e3ff"), .16)
		"industrial": _glow(Vector2(0, 330), 1000, Color("ff8a3a"), .45)
		"underground": _glow(Vector2(0, 60), 800, Color("8f6bff"), .2)
		"temple", "colosseum":
			_glow(Vector2(-380, -330), 460, Color("fff6cf"), .4); draw_circle(Vector2(-380, -330), 78, Color("fffbe6"))
		"sketch":
			for i in 70: draw_line(Vector2(-w, -1200 + i * 44), Vector2(w, -1200 + i * 44), Color("7fa8e0", .5), 2)
			draw_line(Vector2(-560, -2000), Vector2(-560, 2200), Color("e0483c", .55), 3); draw_line(Vector2(-572, -2000), Vector2(-572, 2200), Color("e0483c", .35), 2)
		"desert", "islands", "jungle":
			_glow(Vector2(430, -300), 420, Color("fff6cf"), .35)
			draw_circle(Vector2(430, -300), 84, Color("fffbe6"))
		"frozen":
			for k in 3:
				var top := PackedVector2Array(); var cols := PackedColorArray()
				var c: Color = [Color("4dffb8"), Color("19e3ff"), Color("b05cff")][k]
				for i in 41: top.append(Vector2(-1700 + i * 85, -640 + k * 70 + sin(i * .45 + k * 2) * 70)); cols.append(Color(c, 0.0))
				for i in 41: top.append(Vector2(1700 - i * 85, -420 + k * 70 + sin((40 - i) * .45 + k * 2) * 70)); cols.append(Color(c, .28))
				draw_polygon(top, cols)
		"volcano":
			_glow(Vector2(0, 260), 1100, Color("ff7a2e"), .5)

func _glow(p: Vector2, r: float, c: Color, a: float) -> void:
	var pts := PackedVector2Array([p]); var cols := PackedColorArray([Color(c, a)])
	for i in 41:
		pts.append(p + Vector2.from_angle(i * TAU / 40) * r); cols.append(Color(c, 0))
	var idx := PackedInt32Array()
	for i in 40: idx.append_array([0, i + 1, i + 2])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)

func _ellipse(c: Vector2, a: float, b: float, rot: float, col: Color, w: float) -> void:
	var p := PackedVector2Array()
	for i in 33: p.append(c + Vector2(cos(-.35 + i * (PI + .7) / 32) * a, sin(-.35 + i * (PI + .7) / 32) * b).rotated(rot))
	draw_polyline(p, col, w, true)

func _ridge(r: RandomNumberGenerator, y: float, amp: float, step: float, c: Color, smooth := false) -> void:
	var p := PackedVector2Array([Vector2(-2600, 2000)])
	var x := -2600.0
	var ph := r.randf() * 9.0
	while x < 2600:
		var h := (sin(x * .0031 + ph) * .5 + sin(x * .0077 + ph * 2) * .3) * amp + (0.0 if smooth else r.randf_range(-amp, amp) * .45)
		p.append(Vector2(x, y - h))
		x += step
	p.append(Vector2(2600, 2000))
	draw_colored_polygon(p, c)

func _tri(a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([a, b, c]), col)

func _backdrop() -> void:
	var st: String = arena.data.style
	var far := Color(arena.data.sky[1]); var near := Color(arena.data.sky[0])
	var c := far.lerp(near, [0.0, .38, .62, .84][depth])
	var r := RandomNumberGenerator.new(); r.seed = 40 + depth
	var y: float = [0, 120, 230, 380][depth]
	match st:
		"volcano":
			if depth == 1:
				var hot := Color("ffb347"); var lava := Color("ff7a2e")
				draw_colored_polygon(PackedVector2Array([Vector2(-820, 700), Vector2(-560, 330), Vector2(-420, 60), Vector2(-318, -190), Vector2(-268, -172), Vector2(-214, -186), Vector2(-150, -164), Vector2(-92, -188), Vector2(-46, -170), Vector2(4, -192), Vector2(108, 70), Vector2(260, 350), Vector2(540, 700)]), c)
				draw_colored_polygon(PackedVector2Array([Vector2(4, -192), Vector2(108, 70), Vector2(260, 350), Vector2(540, 700), Vector2(120, 700), Vector2(20, 300), Vector2(-46, -170)]), c.darkened(.14))
				for f in [[-268, -172, -330, 90, -350, 330, 17], [-150, -164, -130, 120, -190, 420, 24], [-46, -170, 30, 60, 60, 260, 13]]:
					var m := Vector2(f[2], f[3]); draw_polyline(PackedVector2Array([Vector2(f[0], f[1]), Vector2(f[0], f[1]).lerp(m, .5) + Vector2(16, 0), m, Vector2(f[4], f[5])]), lava, f[6], true)
					draw_polyline(PackedVector2Array([Vector2(f[0], f[1]), Vector2(f[0], f[1]).lerp(m, .5) + Vector2(16, 0), m]), hot, f[6] * .4, true)
				draw_colored_polygon(PackedVector2Array([Vector2(-318, -190), Vector2(-268, -172), Vector2(-214, -186), Vector2(-150, -164), Vector2(-92, -188), Vector2(-46, -170), Vector2(4, -192), Vector2(-60, -214), Vector2(-160, -222), Vector2(-260, -214)]), hot)
				for i in 9: draw_circle(Vector2(-160 + r.randf_range(-120, 120), -420 - i * 40), 60 + i * 9, Color(.16, .07, .1, .35))
			_ridge(r, y, 90, 90, c)
		"jungle":
			_ridge(r, y + 60, 60, 120, c, true)
			for i in 16:
				var x := -1700 + i * 220 + r.randf_range(-60, 60)
				var h := r.randf_range(420, 640)
				draw_line(Vector2(x, y + 500), Vector2(x + r.randf_range(-40, 40), y - h), c.darkened(.12), 26 + depth * 8)
				for k in 6: draw_circle(Vector2(x + r.randf_range(-130, 130), y - h + r.randf_range(-70, 60)), r.randf_range(50, 105), c.lightened(.05 * (k % 3)))
				if depth == 3 and i % 2 == 0: draw_arc(Vector2(x + 110, y - h + 60), 120, .2, PI - .2, 16, c.darkened(.2), 7, true)
			if depth == 2:
				for k in 5: draw_rect(Rect2(-190 + k * 38, 60 - k * 62, 380 - k * 76, 400), c.darkened(.1 + .03 * k))
				draw_rect(Rect2(-24, -120, 48, 60), Color("ffc400", .35))
		"pirate":
			for i in 30:
				var x := -2200 + i * 150.0
				draw_circle(Vector2(x + depth * 40, y + 260 + depth * 22), 105, c)
			draw_rect(Rect2(-2600, y + 230, 5200, 1500), c)
			if depth == 1:
				_tri(Vector2(560, 330), Vector2(760, 150), Vector2(1010, 330), c.darkened(.15))
			if depth == 3:
				for mx in [-300.0, 300.0]:
					draw_line(Vector2(mx, 420), Vector2(mx, -820), Color("2b1c14"), 24)
					draw_line(Vector2(mx - 230, -640), Vector2(mx + 230, -640), Color("2b1c14"), 12)
					draw_colored_polygon(PackedVector2Array([Vector2(mx - 215, -632), Vector2(mx + 215, -632), Vector2(mx + 185, -300), Vector2(mx, -262), Vector2(mx - 185, -300)]), Color("cbb58f", .85))
				draw_circle(Vector2(-300, -480), 42, Color("2b1c14")); draw_line(Vector2(-350, -410), Vector2(-250, -370), Color("2b1c14"), 12); draw_line(Vector2(-250, -410), Vector2(-350, -370), Color("2b1c14"), 12)
				draw_circle(Vector2(-315, -485), 9, Color("cbb58f")); draw_circle(Vector2(-285, -485), 9, Color("cbb58f"))
		"frozen":
			for i in 9:
				var x := -1900 + i * 460 + r.randf_range(-90, 90); var h := r.randf_range(330, 620) * (1.15 - depth * .2)
				_tri(Vector2(x - 330, y + 400), Vector2(x, y - h), Vector2(x + 330, y + 400), c)
				_tri(Vector2(x - 330 * .26, y - h + (h + 400) * .26), Vector2(x, y - h), Vector2(x + 330 * .26, y - h + (h + 400) * .26), Color(1, 1, 1, .75 - depth * .15))
			_ridge(r, y + 110, 40, 150, c.lightened(.1), true)
		"space":
			for i in 6:
				var x := -1500 + i * 600 + r.randf_range(-100, 100); var yy := r.randf_range(-600, 500)
				if depth < 3: draw_circle(Vector2(x, yy), r.randf_range(16, 46) * depth, Color("2a2550").lightened(.05 * depth))
			if depth == 3:
				var m := Color("171a30")
				for sx in [-1.0, 1.0]:
					draw_rect(Rect2(sx * 900 - 60, -900, 120, 2000), m)
					for k in 12: draw_rect(Rect2(sx * 900 - 22, -860 + k * 150, 44, 60), Color("19e3ff", .16 if k % 3 else .5))
				draw_rect(Rect2(-1000, 470, 2000, 60), m); draw_line(Vector2(-1000, 500), Vector2(1000, 500), Color("19e3ff", .3), 4)
		"castle":
			for i in 8:
				var x := -1700 + i * 450 + r.randf_range(-60, 60); var h := r.randf_range(300, 560); var w := 120.0 + depth * 20
				draw_rect(Rect2(x, y - h, w, h + 700), c)
				for k in 4: draw_rect(Rect2(x - 10 + k * (w + 20) / 4.0, y - h - 26, (w + 20) / 6.0, 30), c)
				if i % 2 == 0: _tri(Vector2(x - 16, y - h - 24), Vector2(x + w * .5, y - h - 190), Vector2(x + w + 16, y - h - 24), Color("5b2440").lerp(c, .4))
				for k in 3: draw_rect(Rect2(x + w * .4, y - h + 60 + k * 110, 16, 38), Color("ffc46b", .55))
			draw_rect(Rect2(-2600, y + 20, 5200, 1300), c)
			if depth == 3:
				for i in 5:
					var bx := -800 + i * 400.0
					draw_colored_polygon(PackedVector2Array([Vector2(bx - 42, -330), Vector2(bx + 42, -330), Vector2(bx + 42, -60), Vector2(bx, -100), Vector2(bx - 42, -60)]), Color("8a1f3d") if i % 2 else Color("8a6a1f"))
		"islands":
			for i in 9:
				var x := -1800 + i * 420 + r.randf_range(-120, 120); var yy := r.randf_range(-520, 520)
				if depth == 2 and i % 2 == 0:
					draw_colored_polygon(PackedVector2Array([Vector2(x - 130, yy), Vector2(x + 130, yy), Vector2(x + 60, yy + 80), Vector2(x, yy + 170), Vector2(x - 70, yy + 70)]), Color("8a7a78").lerp(far, .35))
					draw_line(Vector2(x - 134, yy), Vector2(x + 134, yy), Color("8fdc77").lerp(far, .3), 20, true)
				else:
					for k in 5: draw_circle(Vector2(x + k * 55 - 110, yy + sin(k * 2.0) * 18), 48 + (k % 3) * 16, Color(1, 1, 1, .2 + depth * .12))
		"lab":
			draw_rect(Rect2(-2600, -1500, 5200, 3500), Color(c, .55))
			for i in 12:
				var x := -1650 + i * 300.0
				if depth == 1: draw_rect(Rect2(x, -900, 220, 1800), c.lightened(.05))
				elif depth == 2 and i % 2 == 0:
					draw_rect(Rect2(x, -150, 130, 420), Color("0b2a2c")); draw_rect(Rect2(x + 10, -110, 110, 340), Color("4dffb8", .25))
					draw_circle(Vector2(x + 65, 60 + sin(i) * 40), 34, Color("4dffb8", .35)); draw_rect(Rect2(x - 10, 230, 150, 50), Color("22363c")); draw_rect(Rect2(x - 10, -160, 150, 50), Color("22363c"))
				elif depth == 3:
					if i % 3 == 0: draw_line(Vector2(x, -1200), Vector2(x, 900), Color("142a2e"), 34); draw_line(Vector2(x - 6, -1200), Vector2(x - 6, 900), Color("2a5257"), 6)
			if depth == 3: draw_line(Vector2(-2600, -420), Vector2(2600, -420), Color("142a2e"), 44)
		"haunted":
			if depth == 2:
				draw_rect(Rect2(-330, -260, 660, 900), c); _tri(Vector2(-390, -250), Vector2(-120, -480), Vector2(150, -250), c); draw_rect(Rect2(150, -480, 170, 400), c); _tri(Vector2(130, -470), Vector2(235, -680), Vector2(340, -470), c)
				for q in [[-250, -170], [-120, -170], [10, -170], [215, -390], [215, -200], [-250, 0], [10, 0]]: draw_rect(Rect2(q[0], q[1], 44, 70), Color("ffc46b", .6))
			_ridge(r, y + 90, 50, 130, c, true)
			for i in 9:
				var x := -1700 + i * 420 + r.randf_range(-80, 80)
				if depth == 1: continue
				var tc := c.darkened(.25)
				draw_line(Vector2(x, y + 200), Vector2(x + 20, y - 260), tc, 26)
				for k in 5:
					var s := 1.0 if k % 2 else -1.0
					draw_line(Vector2(x + 12, y - 60 - k * 45), Vector2(x + s * (90 + k * 14), y - 150 - k * 60), tc, 11 - k)
				if depth == 3: draw_circle(Vector2(x + 180, y + 20), 34, tc); draw_rect(Rect2(x + 146, y + 20, 68, 120), tc)
		"classic":
			_ridge(r, y + 70, 70, 130, c, true)
			for i in 7:
				var x := -1700 + i * 560 + r.randf_range(-90, 90)
				if depth == 1: continue
				var b := c.darkened(.18); var h := 150.0 + depth * 40
				if i % 2 == depth % 2:
					for k in 3:
						var ww := 190.0 - k * 46; var yy := y + 60 - h * .2 - k * 92
						draw_rect(Rect2(x - ww * .36, yy - 60, ww * .72, 66), b); draw_colored_polygon(PackedVector2Array([Vector2(x - ww * .75, yy - 54), Vector2(x - ww * .5, yy - 74), Vector2(x, yy - 104), Vector2(x + ww * .5, yy - 74), Vector2(x + ww * .75, yy - 54)]), b.lerp(Color("c43a30"), .3))
				else:
					draw_line(Vector2(x, y + 220), Vector2(x + 26, y - 90), b, 20); draw_line(Vector2(x + 20, y - 40), Vector2(x + 110, y - 130), b, 11)
					for k in 8: draw_circle(Vector2(x + 40 + r.randf_range(-110, 120), y - 140 + r.randf_range(-60, 50)), r.randf_range(34, 62), Color("ff9fb8").lerp(c, .35 - .05 * depth))
		"neon":
			for i in 22:
				var x := -1900 + i * 175 + r.randf_range(-30, 30); var h := r.randf_range(260, 760) * (1.1 - depth * .18); var ww := r.randf_range(100, 160)
				draw_rect(Rect2(x, y - h, ww, h + 1400), c)
				var lit: Color = [Color("ff3fb4"), Color("19e3ff"), Color("ffe95c")][i % 3]
				for k in int(h / 44): for q in int(ww / 30): if r.randf() < .42: draw_rect(Rect2(x + 10 + q * 28, y - h + 18 + k * 44, 13, 20), Color(lit, .16 + .16 * depth))
				if depth == 3 and i % 4 == 1:
					draw_rect(Rect2(x + ww + 4, y - h + 40, 34, 170), INK); draw_rect(Rect2(x + ww + 4, y - h + 40, 34, 170), lit, false, 5)
					for k in 3: draw_circle(Vector2(x + ww + 21, y - h + 74 + k * 50), 9, lit)
				if depth == 2 and i % 5 == 0: draw_line(Vector2(x + ww * .5, y - h), Vector2(x + ww * .5, y - h - 110), c, 7); draw_circle(Vector2(x + ww * .5, y - h - 112), 7, Color("ff2e63"))
		"industrial":
			for i in 9:
				var x := -1700 + i * 420 + r.randf_range(-70, 70); var h := r.randf_range(260, 520)
				if depth < 3:
					draw_rect(Rect2(x, y - h, 90, h + 900), c); draw_rect(Rect2(x - 9, y - h, 108, 30), c.lightened(.08))
					if depth == 1: for k in 5: draw_circle(Vector2(x + 45 + k * 34, y - h - 40 - k * 46), 34 + k * 13, Color(.2, .13, .1, .3))
					draw_rect(Rect2(x + 120, y - h * .4, 210, h + 900), c.darkened(.08)); for k in 4: draw_rect(Rect2(x + 138 + k * 46, y - h * .4 + 30, 26, 50), Color("ffb347", .3))
				else:
					var g := Vector2(x, y - 380 + (i % 3) * 120); var rr := 90.0 + (i % 3) * 34; var gc := Color("2a211e")
					var pts := PackedVector2Array()
					for k in 48: pts.append(g + Vector2.from_angle(k * TAU / 48) * (rr + (18 if k % 4 < 2 else 0)))
					draw_colored_polygon(pts, gc); draw_circle(g, rr * .66, c.darkened(.1)); draw_circle(g, rr * .3, gc); for k in 3: draw_line(g + Vector2.from_angle(k * PI / 3) * rr * .8, g - Vector2.from_angle(k * PI / 3) * rr * .8, gc, 20)
			if depth == 3: draw_line(Vector2(-2600, -560), Vector2(2600, -560), Color("2a211e"), 40); draw_line(Vector2(-2600, -566), Vector2(2600, -566), Color("4a3a33"), 8)
		"underground":
			_ridge(r, y + 40, 120, 80, c)
			for i in 26:
				var x := -1900 + i * 150 + r.randf_range(-50, 50); var h := r.randf_range(90, 300)
				_tri(Vector2(x - 60, -1100), Vector2(x + 60, -1100), Vector2(x, -640 + h + depth * 30), c.darkened(.1))
			draw_rect(Rect2(-2600, -2100, 5200, 1150), c.darkened(.1))
			if depth == 2:
				for i in 12:
					var x := -1650 + i * 300 + r.randf_range(-80, 80); var yy := r.randf_range(-120, 300); var cc: Color = [Color("b05cff"), Color("19e3ff"), Color("4dffb8")][i % 3]
					_glow(Vector2(x, yy), 110, cc, .3)
					for k in 3: var a := -PI / 2 + (k - 1) * .5; draw_colored_polygon(PackedVector2Array([Vector2(x - 12, yy), Vector2(x, yy) + Vector2.from_angle(a - .12) * 50, Vector2(x, yy) + Vector2.from_angle(a) * 74, Vector2(x, yy) + Vector2.from_angle(a + .12) * 50, Vector2(x + 12, yy)]), cc.lerp(c, .25))
			if depth == 3:
				for x in [-760.0, -250.0, 250.0, 760.0]:
					draw_line(Vector2(x, 460), Vector2(x, -520), Color("33241c"), 34); draw_line(Vector2(x - 10, 460), Vector2(x - 10, -520), Color("4a3527"), 7)
					_glow(Vector2(x + 44, -210), 170, Color("ffc46b"), .5); draw_line(Vector2(x, -270), Vector2(x + 44, -262), Color("33241c"), 8); draw_rect(Rect2(x + 32, -250, 24, 34), Color("ffd98a")); draw_rect(Rect2(x + 32, -250, 24, 34), INK, false, 3)
				draw_line(Vector2(-2600, -510), Vector2(2600, -510), Color("33241c"), 38)
		"temple":
			_ridge(r, y + 70, 60, 120, c, true)
			for i in 8:
				var x := -1650 + i * 430 + r.randf_range(-50, 50); var h := r.randf_range(300, 520)
				if depth == 1: for k in 5: draw_rect(Rect2(x - 170 + k * 34, y + 160 - k * 78, 340 - k * 68, 90), c.darkened(.03 * k))
				else:
					draw_rect(Rect2(x, y - h, 66, h + 700), c); draw_rect(Rect2(x - 16, y - h - 24, 98, 32), c.lightened(.07)); draw_rect(Rect2(x - 8, y - h + 14, 82, 14), c.darkened(.12))
					for k in 5: draw_line(Vector2(x + 10, y - h + 70 + k * 90), Vector2(x + 56, y - h + 70 + k * 90), c.darkened(.16), 6)
					if depth == 3: for k in 4: draw_line(Vector2(x + 8 + k * 16, y - h + 4), Vector2(x + 12 + k * 16 + sin(k * 3.0) * 12, y - h + 90 + k * 34), Color("3a8a5a").lerp(c, .3), 6, true)
			if depth == 2:
				draw_circle(Vector2(0, -190), 150, c.darkened(.12)); draw_circle(Vector2(0, -190), 122, c); draw_rect(Rect2(-70, -230, 46, 28), Color("3fc7a0", .8)); draw_rect(Rect2(24, -230, 46, 28), Color("3fc7a0", .8)); draw_rect(Rect2(-60, -150, 120, 16), c.darkened(.25))
		"colosseum":
			if depth < 3:
				var yy := y - 330.0 + depth * 60
				draw_rect(Rect2(-2600, yy, 5200, 2400), c); draw_rect(Rect2(-2600, yy - 20, 5200, 26), c.lightened(.12))
				for i in 24:
					var x := -1800 + i * 160.0
					if depth == 1: draw_rect(Rect2(x, yy + 60, 80, 150), c.darkened(.28)); draw_circle(Vector2(x + 40, yy + 62), 40, c.darkened(.28))
					else: for k in 3: draw_circle(Vector2(x + k * 52 + r.randf_range(-9, 9), yy - 34 + (k % 2) * 15), 20, Color.from_hsv(r.randf(), .4, .8).lerp(c, .35)); draw_line(Vector2(x + k * 52, yy - 20), Vector2(x + k * 52 + r.randf_range(-16, 16), yy - 78), c.darkened(.2), 7)
			else:
				for i in 6:
					var x := -1000 + i * 400.0
					draw_line(Vector2(x, 420), Vector2(x, -300), c.darkened(.2), 16); draw_colored_polygon(PackedVector2Array([Vector2(x + 8, -290), Vector2(x + 140, -262), Vector2(x + 96, -220), Vector2(x + 140, -178), Vector2(x + 8, -170)]), Color("c4303a") if i % 2 else Color("2f6fc4"))
		"sketch":
			var k := Color("3a4a9c", .16 + depth * .07)
			for i in 7:
				var x := -1500 + i * 480 + r.randf_range(-120, 120); var yy := r.randf_range(-360, 120)
				match (i + depth) % 5:
					0:
						draw_arc(Vector2(x, yy - 90), 34, 0, TAU, 20, k, 5); draw_line(Vector2(x, yy - 56), Vector2(x, yy + 30), k, 5); draw_line(Vector2(x, yy - 30), Vector2(x - 46, yy - 64), k, 5); draw_line(Vector2(x, yy - 30), Vector2(x + 50, yy), k, 5); draw_line(Vector2(x, yy + 30), Vector2(x - 32, yy + 90), k, 5); draw_line(Vector2(x, yy + 30), Vector2(x + 34, yy + 88), k, 5)
					1: for q in 9: draw_line(Vector2(x, yy) + Vector2.from_angle(q * TAU / 9) * 70, Vector2(x, yy) + Vector2.from_angle(q * TAU / 9) * 108, k, 5)
					2: draw_rect(Rect2(x - 80, yy - 40, 160, 130), k, false, 5); draw_polyline(PackedVector2Array([Vector2(x - 100, yy - 40), Vector2(x, yy - 130), Vector2(x + 100, yy - 40)]), k, 5); draw_rect(Rect2(x - 20, yy + 20, 40, 70), k, false, 5)
					3: for q in 6: draw_line(Vector2(x - 100 + q * 34, yy + 60), Vector2(x - 50 + q * 34, yy - 60), k, 4)
					4: draw_polyline(PackedVector2Array([Vector2(x, yy - 80), Vector2(x + 26, yy - 20), Vector2(x + 90, yy - 16), Vector2(x + 40, yy + 24), Vector2(x + 58, yy + 86), Vector2(x, yy + 50), Vector2(x - 58, yy + 86), Vector2(x - 40, yy + 24), Vector2(x - 90, yy - 16), Vector2(x - 26, yy - 20), Vector2(x, yy - 80)]), k, 5)
		"desert":
			if depth == 1:
				for q in [[-520, 420], [120, 560], [620, 300]]:
					_tri(Vector2(q[0] - q[1] * .8, 330), Vector2(q[0], 330 - q[1]), Vector2(q[0] + q[1] * .8, 330), c)
					_tri(Vector2(q[0], 330 - q[1]), Vector2(q[0] + q[1] * .8, 330), Vector2(q[0] + q[1] * .16, 330), c.darkened(.16))
			_ridge(r, y + 80, 70, 110, c, true)
			if depth == 3:
				for x in [-900.0, -640.0, 760.0, 1000.0]:
					draw_line(Vector2(x, 420), Vector2(x, 60), c.darkened(.2), 34, true); draw_line(Vector2(x, 230), Vector2(x + 70, 230), c.darkened(.2), 22); draw_line(Vector2(x + 70, 236), Vector2(x + 70, 140), c.darkened(.2), 22, true)
		_:
			var g := Color("3b4780", .22 if depth == 1 else .1)
			if depth == 1:
				for i in 60: draw_line(Vector2(-2400 + i * 80, -1500), Vector2(-2400 + i * 80, 1500), g, 2); draw_line(Vector2(-2400, -1500 + i * 80), Vector2(2400, -1500 + i * 80), g, 2)

func _slab(rc: Rect2, solid: bool, alpha := 1.0) -> void:
	var body := Color(arena.data.body); var trim := Color(arena.data.trim)
	body.a = alpha; trim.a = alpha
	var st: String = arena.data.style
	if st == "sketch":
		draw_rect(rc, body); var pen := Color(trim, alpha * .95); var x := rc.position.x - minf(rc.size.y, 90)
		while x < rc.end.x:
			var a := Vector2(maxf(x, rc.position.x), 0); a.y = rc.position.y + (a.x - x); var e := minf(rc.end.x, x + minf(rc.size.y, 90)); draw_line(a, Vector2(e, rc.position.y + e - x), Color(trim, alpha * .3), 2, true); x += 13
		for k in 2: draw_polyline(PackedVector2Array([rc.position + Vector2(-4, k * 3), Vector2(rc.end.x + 5, rc.position.y - k * 2 + 1), rc.end + Vector2(k * 3 - 1, 3), Vector2(rc.position.x + k * 2, rc.end.y - 1), rc.position + Vector2(k * 3, -5)]), pen, 3.2, true)
		return
	draw_rect(rc.grow(3), Color(INK, alpha))
	draw_rect(rc, body)
	var th := 12.0 if solid else 9.0
	if solid:
		var r := RandomNumberGenerator.new(); r.seed = int(rc.position.x * 3 + rc.position.y)
		match st:
			"castle", "haunted", "desert", "temple", "colosseum":
				var yy := rc.position.y + 14; var row := 0
				while yy < rc.end.y:
					draw_line(Vector2(rc.position.x, yy), Vector2(rc.end.x, yy), body.darkened(.28), 3)
					var x := rc.position.x + (45 if row % 2 else 0)
					while x < rc.end.x: draw_line(Vector2(x, yy), Vector2(x, minf(yy + 40, rc.end.y)), body.darkened(.28), 3); x += 90
					yy += 40; row += 1
			"pirate", "classic", "underground":
				var yy := rc.position.y + 28
				while yy < rc.end.y: draw_line(Vector2(rc.position.x, yy), Vector2(rc.end.x, yy), body.darkened(.35), 3); yy += 24
				var x := rc.position.x + 60
				while x < rc.end.x: draw_circle(Vector2(x, rc.position.y + 19), 2.5, body.darkened(.5)); x += 120
			"space", "lab", "training", "neon", "industrial":
				var x := rc.position.x + 20
				while x < rc.end.x - 60: draw_rect(Rect2(x, rc.position.y + 22, 90, minf(44, rc.size.y - 30)), body.darkened(.2)); draw_rect(Rect2(x + 8, rc.position.y + 30, 12, 5), Color(trim, .7)); x += 110
			_:
				for i in int(rc.size.x * minf(rc.size.y, 300) / 5200.0):
					var p := Vector2(r.randf_range(rc.position.x + 20, rc.end.x - 20), r.randf_range(rc.position.y + 30, minf(rc.end.y - 8, rc.position.y + 330)))
					draw_circle(p, r.randf_range(5, 17), body.lightened(.08) if i % 2 else body.darkened(.18))
	draw_rect(Rect2(rc.position, Vector2(rc.size.x, th)), trim)
	draw_rect(Rect2(rc.position, Vector2(rc.size.x, 3)), trim.lightened(.35))
	if st in ["jungle", "islands", "frozen", "volcano", "desert"]:
		var x := rc.position.x + 8; var k := 0
		while x < rc.end.x - 10:
			var d := 7.0 + absf(sin(x * 1.7)) * 13.0
			_tri(Vector2(x - 8, rc.position.y + th - 1), Vector2(x + 10, rc.position.y + th - 1), Vector2(x + 1, rc.position.y + th + d * (.6 if not solid else 1.0)), trim)
			if st in ["jungle", "islands"] and k % 3 == 0: draw_line(Vector2(x, rc.position.y), Vector2(x + 4, rc.position.y - 11), trim.darkened(.12), 3)
			x += 19; k += 1

func _platforms() -> void:
	for s in arena.data.solids: _slab(Rect2(s[0], s[1], s[2], s[3]), s[4] == "solid")
	for h in arena.data.hazards:
		match h.t:
			"quicksand":
				draw_rect(Rect2(h.x, h.y - 1, h.w, 60), Color("8a5a2b"))
				for i in 5: draw_arc(Vector2(h.x + h.w * .5, h.y + 14), 20 + i * 24, .1, PI - .1, 16, Color("c79352"), 3)

func _dynamic() -> void:
	var t := arena.time
	for m in arena.movers:
		_slab(Rect2(m.body.position, m.size), m.solid)
		if m.solid: continue
		draw_circle(m.body.position + Vector2(m.size.x * .5, m.size.y), 7, Color(arena.data.trim))
	for v in arena.vanishers:
		var r: Rect2 = v.rect
		if v.active:
			var shake := Vector2(sin(t * 60) * 3, 0) if v.left < 1.2 else Vector2.ZERO
			_slab(Rect2(r.position + shake, r.size), false, 1.0 if v.left > .5 else .5)
		else:
			draw_rect(r, Color(1, 1, 1, .13), false, 2)
	for f in arena.floors:
		var r: Rect2 = f.rect
		if f.down > 0.0: draw_rect(r, Color(1, 1, 1, .1), false, 2); continue
		_slab(Rect2(r.position + (Vector2(sin(t * 70 + r.position.x) * 3, 0) if f.t >= 0.0 else Vector2.ZERO), r.size), false)
		draw_polyline(PackedVector2Array([r.position + Vector2(r.size.x * .3, 2), r.position + Vector2(r.size.x * .42, r.size.y * .5), r.position + Vector2(r.size.x * .36, r.size.y - 1)]), INK, 2.4); draw_polyline(PackedVector2Array([r.position + Vector2(r.size.x * .7, 2), r.position + Vector2(r.size.x * .62, r.size.y * .6), r.position + Vector2(r.size.x * .74, r.size.y - 1)]), INK, 2.4)
	for h in arena.data.hazards:
		match h.t:
			"press":
				var s := arena.press_state(h); var y: float = h.y - s[0]; var x: float = h.x - h.w * .5
				if s[2]: draw_rect(Rect2(x, h.y - 5, h.w, 5), Color("ff2e63", .5 + .5 * sin(t * 20)))
				draw_rect(Rect2(h.x - 17, -900, 34, y - 60 + 900), INK); draw_rect(Rect2(h.x - 13, -900, 26, y - 60 + 900), Color("8d93a6"))
				draw_rect(Rect2(x - 4, y - 66, h.w + 8, 66), INK); draw_rect(Rect2(x, y - 62, h.w, 58), Color("5b606e"))
				for i in 6: draw_colored_polygon(PackedVector2Array([Vector2(x + i * h.w / 6, y - 4), Vector2(x + (i + .5) * h.w / 6, y - 4), Vector2(x + (i + 1) * h.w / 6, y - 22), Vector2(x + (i + .5) * h.w / 6, y - 22)]), Color("ffbf2b"))
			"dart":
				var s := arena.dart_state(h); var p: Vector2 = s[0]
				draw_circle(Vector2(h.x, h.y), 13, INK); draw_circle(Vector2(h.x, h.y), 7, Color("ff2e63", s[2]) if not s[1] else Color("2a2a2a"))
				if s[1] and absf(p.x) < absf(h.x): draw_line(p - Vector2(h.dir * 34, 0), p, INK, 7); draw_line(p - Vector2(h.dir * 34, 0), p, Color("e6d3a8"), 3); _tri(p + Vector2(h.dir * 12, 0), p + Vector2(0, -7), p + Vector2(0, 7), Color("d7e0ea"))
			"cart":
				var p := arena.cart_pos(h); draw_line(Vector2(h.x - h.dx - 40, h.y - 3), Vector2(h.x + h.dx + 40, h.y - 3), Color("8d93a6"), 5)
				var q := PackedVector2Array([p + Vector2(-46, -28), p + Vector2(46, -28), p + Vector2(34, 16), p + Vector2(-34, 16)])
				for k in 5: draw_circle(p + Vector2(-30 + k * 15, -30 - (k % 2) * 6), 13, [Color("19e3ff"), Color("b05cff"), Color("6b7385")][k % 3])
				draw_colored_polygon(q, Color("7a4a2c")); q.append(q[0]); draw_polyline(q, INK, 4); draw_line(p + Vector2(-42, -12), p + Vector2(42, -12), Color("454c60"), 6)
				for w in [-22.0, 22.0]: draw_circle(p + Vector2(w, 19), 11, INK); draw_circle(p + Vector2(w, 19), 6, Color("8d93a6")); draw_line(p + Vector2(w, 19), p + Vector2(w, 19) + Vector2.from_angle(p.x * .09) * 8, INK, 3)
			"lava":
				var y := arena.lava_y(h)
				var p := PackedVector2Array(); var cols := PackedColorArray()
				for i in 57: p.append(Vector2(h.x * 1.8 + i * h.w * 1.8 / 56.0, y + sin(i * .9 + t * 2.2) * 7)); cols.append(Color("ffcf4a"))
				p.append(Vector2((h.x + h.w) * 1.8, y + 60)); cols.append(Color("ff5a1f")); p.append(Vector2(h.x * 1.8, y + 60)); cols.append(Color("ff5a1f"))
				draw_polygon(p, cols)
				draw_rect(Rect2(h.x * 1.8, y + 58, h.w * 1.8, 1400), Color("e0400f"))
				for i in 12:
					var f := fposmod(t * .5 + i * .37, 1.0)
					draw_circle(Vector2(-700 + i * 127, y + 14 - f * 26), 9 * (1 - f), Color("fff0a0"))
			"geyser":
				var ph := arena._pulse(h)
				draw_colored_polygon(PackedVector2Array([Vector2(h.x - 40, h.y), Vector2(h.x - 22, h.y - 16), Vector2(h.x + 22, h.y - 16), Vector2(h.x + 40, h.y)]), Color("5a2a22"))
				if ph < h.on:
					for i in 16: draw_circle(Vector2(h.x + sin(i * 2.3 + t * 25) * 22, h.y - 16 - i * 25), 30 - i * .9, Color("ffb347" if i % 2 else "ff5a1f", .8))
				elif ph > .88:
					for i in 5: draw_circle(Vector2(h.x + sin(t * 30 + i * 3) * 18, h.y - 20 - i * 9), 6, Color("ffb347"))
			"spikes":
				var n := int(h.w / 20)
				for i in n: _tri(Vector2(h.x + i * 20, h.y + 2), Vector2(h.x + i * 20 + 10, h.y - 26), Vector2(h.x + i * 20 + 20, h.y + 2), INK); _tri(Vector2(h.x + i * 20 + 3, h.y + 1), Vector2(h.x + i * 20 + 10, h.y - 20), Vector2(h.x + i * 20 + 17, h.y + 1), Color("d7e0ea"))
			"bounce":
				var c := Vector2(h.x + h.w * .5, h.y)
				draw_rect(Rect2(c.x - 9, c.y - 12, 18, 14), Color("f4e6c8"))
				var pts := PackedVector2Array()
				for i in 17: pts.append(c + Vector2(cos(PI + i * PI / 16) * h.w * .52, -10 + sin(PI + i * PI / 16) * (20 + sin(t * 4) * 2)))
				draw_colored_polygon(pts, Color("ff4f79"))
				for q in [-.28, 0.0, .28]: draw_circle(c + Vector2(q * h.w, -19 + absf(q) * 14), 4.5, Color("ffe7ee"))
			"pendulum":
				var o := Vector2(h.x, h.y); var tip := arena.pend_tip(h); var d := (tip - o).normalized(); var n := d.orthogonal()
				draw_line(o, tip, INK, 10); draw_line(o, tip, Color("8d93a6") if h.look == "axe" else Color("5f8a3a"), 5)
				if h.look == "axe":
					var pts := PackedVector2Array([tip - d * 26 - n * 12, tip - d * 34 - n * 60, tip + d * 14 - n * 74, tip + d * 34, tip + d * 14 + n * 74, tip - d * 34 + n * 60, tip - d * 26 + n * 12])
					draw_colored_polygon(pts, Color("c8ced6")); pts.append(pts[0]); draw_polyline(pts, INK, 4)
				else:
					draw_line(tip - n * 74, tip + n * 74, INK, 58); draw_line(tip - n * 71, tip + n * 71, Color("7a4a28"), 50); draw_circle(tip + n * 71, 25, Color("d8a05f")); draw_circle(tip + n * 71, 14, Color("a8703a"))
			"laser":
				var ph := arena._pulse(h); var a := Vector2(h.x1, h.y1); var b := Vector2(h.x2, h.y2)
				if ph > 1 - h.on:
					draw_line(a, b, Color("ff2e63", .35), 34 + sin(t * 50) * 6); draw_line(a, b, Color("ff2e63"), 15); draw_line(a, b, Color.WHITE, 6)
				elif ph > 1 - h.on - .14: draw_dashed_line(a, b, Color("ff2e63", .5 + .4 * sin(t * 30)), 3, 18)
			"electric":
				var ph := arena._pulse(h)
				draw_rect(Rect2(h.x, h.y - 1, h.w, 8), Color("ffe95c") if ph > 1 - h.on - .12 and int(t * 10) % 2 == 0 else Color("39505a"))
				if ph > 1 - h.on:
					for k in 4: WeaponDB._zig(self, Vector2(h.x, h.y - 6 - k * 9), Vector2(h.x + h.w, h.y - 6 - k * 9), t + k * .3, Color("fff6a0" if k % 2 else "7db4ff"), 3)
			"conveyor":
				var x := fposmod(t * h.speed, 50.0)
				while x < h.w - 14:
					var s := signf(h.speed); var q := Vector2(h.x + x, h.y + 6)
					draw_polyline(PackedVector2Array([q + Vector2(-5 * s, -5), q + Vector2(3 * s, 0), q + Vector2(-5 * s, 5)]), INK, 4); x += 50
			"saw":
				var c := arena.saw_pos(h); var pts := PackedVector2Array()
				draw_line(Vector2(h.x - h.dx, h.y - h.dy), Vector2(h.x + h.dx, h.y + h.dy), Color(0, 0, 0, .45), 6)
				for i in 24: pts.append(c + Vector2.from_angle(t * 14 + i * TAU / 24) * (h.r + (7 if i % 2 else -4)))
				draw_colored_polygon(pts, Color("c8ced6")); draw_circle(c, h.r * .45, Color("6b7385")); draw_circle(c, 6, INK)
			"ghost":
				var c := arena.ghost_pos(h); var pts := PackedVector2Array()
				for i in 13: pts.append(c + Vector2.from_angle(PI + i * PI / 12) * 32)
				for i in 7: pts.append(c + Vector2(32 - i * 64 / 6.0, 36 + (9 if i % 2 else -3) + sin(t * 8 + i) * 3))
				draw_circle(c, 56, Color("b9a7ff", .12)); draw_colored_polygon(pts, Color("e9e2ff", .82))
				draw_circle(c + Vector2(-11, -4), 6, INK); draw_circle(c + Vector2(11, -4), 6, INK); draw_circle(c + Vector2(0, 12), 7, INK)
			"falling":
				var s := arena.falling_state(h); var p: Vector2 = s[0]
				if not s[2]: draw_colored_polygon(PackedVector2Array([Vector2(p.x - 16, -250), Vector2(p.x + 16, -250), Vector2(p.x, -222)]), Color("ff2e63", .4 + .5 * absf(sin(t * 12)))); draw_rect(Rect2(p.x - 26, h.floor - 4, 52, 4), Color("ff2e63", .7))
				elif p.y < h.floor + 30:
					if h.look == "icicle":
						_tri(p + Vector2(-19, -44), p + Vector2(19, -44), p + Vector2(0, 32), INK); _tri(p + Vector2(-15, -41), p + Vector2(15, -41), p + Vector2(0, 24), Color("d9f6ff"))
					elif h.look == "ink": draw_colored_polygon(PackedVector2Array([p + Vector2(0, -46), p + Vector2(14, -10), p + Vector2(-14, -10)]), Color("2b3a8c")); draw_circle(p, 18, Color("2b3a8c")); draw_circle(p + Vector2(-6, -4), 5, Color(1, 1, 1, .5))
					else: draw_circle(p, 28, INK); draw_circle(p, 24, Color("9a6a3a")); draw_circle(p + Vector2(-7, -7), 7, Color("b98550"))
			"cannon":
				var s := arena.cannon_state(h); var p: Vector2 = s[0]
				if not s[2]:
					var q := Vector2(-690 * s[3], p.y); draw_colored_polygon(PackedVector2Array([q, q + Vector2(-26 * s[3], -16), q + Vector2(-26 * s[3], 16)]), Color("ff2e63", .4 + .5 * absf(sin(t * 14))))
				else: draw_circle(p, 22, INK); draw_circle(p, 18, Color("3a3f4b")); draw_circle(p + Vector2(-6, -6), 5, Color(1, 1, 1, .4))
			"wind":
				var f := arena.side_force()
				if absf(f) > 40:
					for i in 26:
						var x := fposmod(i * 173.0 + t * f * 3.0, 2400.0) - 1200.0; var y := -520 + (i * 97) % 860
						draw_line(Vector2(x, y), Vector2(x + 90 * signf(f), y + sin(i) * 6), Color(1, 1, 1, absf(f) / h.force * .5) if arena.data.style != "desert" else Color("fff0c0", absf(f) / h.force * .7), 3)
