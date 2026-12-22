class_name EffectPreview
extends Control
## Loops a knockout or victory effect inside a shop or locker tile.
var kind := "burst"
var parts := []
var t := 0.0
var wait := 0.0

func _ready() -> void: clip_contents = true; mouse_filter = MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	t += dt; wait -= dt
	if wait <= 0.0: wait = 1.3 if not kind in ["none", "spotlight"] else 9.0; _spawn()
	for i in range(parts.size() - 1, -1, -1):
		var p: Array = parts[i]; p[2] -= dt
		if p[2] <= 0.0: parts.remove_at(i); continue
		p[1].y += p[5] * dt; p[0] += p[1] * dt
	queue_redraw()

func _add(n: int, sp: float, col: Variant, sz: float, g: float, shape := 0, from := Vector2.ZERO) -> void:
	for i in n: parts.append([size * .5 + from, Vector2.from_angle(randf() * TAU) * sp * randf_range(.3, 1.0), randf_range(.6, 1.1), 1.1, col if col is Color else Color.from_hsv(randf(), .75, 1), g, sz * randf_range(.6, 1.2), shape])

func _spawn() -> void:
	var c := Color(CosmeticDB.COLORS[int(Save.d.cos.color)])
	match kind:
		"burst": _add(22, 210, c, 7, 260)
		"confetti": _add(26, 200, null, 8, 200, 3)
		"ghost": for i in 9: parts.append([size * .5 + Vector2(sin(i * 1.3) * 5, 30 - i * 4), Vector2(sin(i) * 6, -52), 1.2, 1.2, Color(.92, .9, 1), 0.0, 15.0 - i, 0])
		"stars": _add(14, 200, Color("ffc400"), 12, 160, 4)
		"ink": _add(20, 180, Color("3a4a9c"), 13, 420)
		"lightning": _add(14, 230, Color("7db4ff"), 6, 0)
		"fireworks": _add(18, 170, null, 6, 90, 0, Vector2(randf_range(-30, 30), -20)); _add(6, 90, Color.WHITE, 8, 90, 4)
		"coins": for i in 9: parts.append([size * .5 + Vector2(0, 30), Vector2(randf_range(-70, 70), randf_range(-270, -170)), 1.2, 1.2, Color("ffc400"), 420.0, 7.0, 0])

func _draw() -> void:
	if kind == "none": draw_line(size * .5 - Vector2(18, 18), size * .5 + Vector2(18, 18), UiKit.DIM, 5, true); draw_line(size * .5 + Vector2(18, -18), size * .5 + Vector2(-18, 18), UiKit.DIM, 5, true); return
	if kind == "spotlight": draw_colored_polygon(PackedVector2Array([Vector2(size.x * .5 - 9, 0), Vector2(size.x * .5 + 9, 0), Vector2(size.x * .5 + 52, size.y), Vector2(size.x * .5 - 52, size.y)]), Color("fff0c4", .3 + .06 * sin(t * 3)))
	if kind == "lightning" and wait > 1.0: for i in 2: WeaponDB._zig(self, Vector2(size.x * (.3 + i * .4), 0), size * .5, t + i, Color("7db4ff"), 4)
	for p in parts:
		var k: float = clampf(p[2] / p[3], 0, 1); var col := Color(p[4], minf(1.0, k * 2))
		match int(p[7]):
			3: draw_set_transform(p[0], t * 7 + p[6]); draw_rect(Rect2(-p[6] * .5, -p[6] * .5, p[6], p[6] * .7), col); draw_set_transform(Vector2.ZERO)
			4: FighterArt._star(self, p[0], p[6] * k, col)
			_: draw_circle(p[0], p[6] * k, col)
