class_name Preview
extends Control
## Draws an animated fighter, a weapon or an arena thumbnail inside the interface.

var cos: Dictionary = {}
var weapon := "fists"
var arena := ""
var only_weapon := false
var pose_name := "idle"
var scale_f := 2.4
var t := 0.0
var animate := true

func _process(dt: float) -> void:
	if animate and is_visible_in_tree(): t += dt; queue_redraw()

func _draw() -> void:
	if arena != "": _arena(); return
	if only_weapon:
		var l := float(WeaponDB.get_w(weapon).reach)
		if weapon == "fists": draw_circle(size * .5, 15, Color("14151d")); draw_circle(size * .5, 12, Color("f4f6fb")); return
		var s := minf(1.5, (minf(size.x, size.y * 1.8) - 26) / maxf(l + 20, 46)); draw_set_transform(Vector2(size.x * .5 - l * s * .45, size.y * .5 + 8), -.35); WeaponDB.draw(self, weapon, t, s); draw_set_transform(Vector2.ZERO); return
	var o := Vector2(size.x * .5, size.y * .5 + 22 * scale_f); var q := t * 9
	var a := [.04, .55 + sin(t * 3) * .06, 1.6, .35, 1.35, .42, .12, -.2, -.5]; var wa := .95
	match pose_name:
		"cheer": a = [0, 2.8 + sin(q) * .3, 3.0, 2.8 - sin(q) * .3, 3.0, .2, 0, -.2, -.2]; wa = 1.5
		"flex": a = [0, 1.55, 3.0 + sin(q) * .12, -1.55, -3.0, .42, -.05, -.42, -.2]; wa = 1.5
		"dance": a = [sin(q) * .25, 1.6 + sin(q) * .9, 2.5 + sin(q) * .9, 1.6 - sin(q) * .9, 2.5 - sin(q) * .9, .4 * sin(q), .3 * sin(q), -.4 * sin(q), -.3 * sin(q)]
		"spin": a = [t * -7, 2.9, 3.0, 2.9, 3.0, .6, -.6, .3, -.9]
		"pushup": var u := 1.6 + 1.3 * sin(q * .8); var l := .1 + .4 * absf(sin(q * .4)); a = [0, u, u, -u, -u, l, l, -l, -l]
		"guitar": a = [-.25 - .08 * sin(q), .5 + .35 * sin(q * 2.2), 1.9 + .3 * sin(q * 2.2), 1.2, 2.1, .55, -.1, -.3, -.5]
		"robotdance": var k := int(t * 2.6) % 4; a = [[0.0, .16, 0.0, -.16][k], [1.57, 1.57, .2, 2.9][k], [3.1, 1.57, 1.6, 2.9][k], [-1.57, 1.57, -.2, -1.57][k], [-1.57, 3.1, -1.6, -3.0][k], .3, .1, -.3, -.3]
		"sad": a = [.3 + .03 * sin(t * 2), .1, .2, .05, .15, .2, -.1, -.1, -.4]; wa = -.9
		"bow": a = [.55 + .5 * sin(t * 3), 1.2, 1.9, -.6, -.7, .1, 0, -.1, -.1]
	var pose := FighterArt.pose_from(o - Vector2(0, 22 * scale_f), 1.0, scale_f, a)
	draw_set_transform(o + Vector2(0, 58 * scale_f), 0, Vector2(1, .2)); draw_circle(Vector2.ZERO, 40 * scale_f, Color(0, 0, 0, .35)); draw_set_transform(Vector2.ZERO)
	FighterArt.draw(self, pose, cos, scale_f, 1.0, {"t": t, "weapon": weapon, "wang": wa})

func _arena() -> void:
	if arena == "random":
		var ids := ArenaDB.open_ids(99); var n := ids.size(); var w := size.x / n
		for i in n:
			var q := ArenaDB.get_a(ids[i]); var x := i * w; var s := 26.0
			draw_polygon(PackedVector2Array([Vector2(x + (s if i else 0.0), 0), Vector2(x + w + (s if i < n - 1 else 0.0), 0), Vector2(x + w - (s if i < n - 1 else 0.0), size.y), Vector2(x - (s if i else 0.0), size.y)]), PackedColorArray([Color(q.sky[0]), Color(q.sky[0]), Color(q.trim), Color(q.trim)]))
		draw_string_outline(UiKit.font_big, Vector2(0, size.y * .5 + 52), "?", HORIZONTAL_ALIGNMENT_CENTER, size.x, 150, 26, Color("0b0c12")); draw_string(UiKit.font_big, Vector2(0, size.y * .5 + 52), "?", HORIZONTAL_ALIGNMENT_CENTER, size.x, 150, Color.WHITE)
		return
	var d := ArenaDB.get_a(arena); var a := Color(d.sky[0]); var b := Color(d.sky[1])
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([a, a, b, b]))
	var k := size.x / 1700.0; var o := Vector2(size.x * .5, size.y * .72 - 300 * k + 40 * k)
	for s in d.solids + d.vanish + d.movers + d.get("collapse", []):
		var r := Rect2(o + Vector2(s[0], s[1]) * k, Vector2(s[2], s[3]) * k).intersection(Rect2(Vector2.ZERO, size)); draw_rect(r, Color(d.body)); draw_rect(Rect2(r.position, Vector2(r.size.x, minf(4, r.size.y))), Color(d.trim))
