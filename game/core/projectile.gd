class_name Projectile
extends RefCounted
## A simulated projectile. Moved with ray casts by Match, drawn by MatchView.

const KINDS := {
	"arrow": {"r": 5.0, "grav": 620.0, "life": 2.6}, "bolt": {"r": 5.0, "grav": 120.0, "life": 1.8},
	"pulse": {"r": 8.0, "grav": 0.0, "life": 1.2}, "pellet": {"r": 5.0, "grav": 0.0, "life": 0.42},
	"plasma": {"r": 15.0, "grav": 60.0, "life": 2.4, "boom": 110.0}, "bomb": {"r": 12.0, "grav": 1300.0, "life": 1.5, "boom": 165.0, "bounce": 0.45},
	"sticky": {"r": 11.0, "grav": 1100.0, "life": 1.9, "boom": 150.0, "stick": true}, "frost": {"r": 10.0, "grav": 0.0, "life": 1.4},
	"flame": {"r": 16.0, "grav": -160.0, "life": 0.42, "pierce": true}, "vortex": {"r": 20.0, "grav": 0.0, "life": 2.4, "pierce": true, "pull": 300.0},
	"boomerang": {"r": 15.0, "grav": 0.0, "life": 1.7, "pierce": true, "returns": true}, "ball": {"r": 18.0, "grav": 500.0, "life": 3.0, "boom": 120.0},
	"fireball": {"r": 20.0, "grav": 500.0, "life": 3.0, "boom": 100.0}, "shard": {"r": 12.0, "grav": 200.0, "life": 2.2},
	"rail": {"r": 7.0, "grav": 0.0, "life": 0.6, "pierce": true}, "star": {"r": 13.0, "grav": 260.0, "life": 1.6, "bounce": 0.85}, "ink": {"r": 14.0, "grav": 700.0, "life": 2.0},
}

var id := 0
var kind := "arrow"
var pos := Vector2.ZERO
var prev := Vector2.ZERO
var vel := Vector2.ZERO
var rot := 0.0
var life := 1.0
var age := 0.0
var owner_idx := -1
var team := -1
var dmg := 5.0
var kb := 1.0
var effect := "none"
var hits := {}
var stuck_to: Object = null
var stuck_part := 0
var stuck_off := Vector2.ZERO
var dead := false

static func draw(c: CanvasItem, k: String, p: Vector2, rot: float, t: float) -> void:
	var d := Vector2.from_angle(rot)
	var n := d.orthogonal()
	match k:
		"arrow", "bolt":
			var l := 30.0 if k == "arrow" else 24.0
			c.draw_line(p - d * l, p, Color("14151d"), 6, true); c.draw_line(p - d * l, p, Color("e6d3a8"), 3, true)
			c.draw_colored_polygon(PackedVector2Array([p + d * 10, p + n * 6, p - n * 6]), Color("d7e0ea"))
			c.draw_line(p - d * l, p - d * (l - 9) + n * 6, Color("ff2e63"), 3); c.draw_line(p - d * l, p - d * (l - 9) - n * 6, Color("ff2e63"), 3)
		"pulse": _bolt(c, p, d, 26, 9, Color("5cf2ff"))
		"pellet": _bolt(c, p, d, 14, 6, Color("ffcf6b"))
		"plasma":
			c.draw_circle(p, 24 + sin(t * 20) * 3, Color("b05cff", .3)); c.draw_circle(p, 15, Color("b05cff")); c.draw_circle(p, 8, Color.WHITE)
		"bomb", "sticky", "ball":
			if k != "ball": c.draw_set_transform_matrix(Transform2D(t * 6, p) * Transform2D(0, Vector2(-13, -2))); ItemArt.draw(c, k); c.draw_set_transform(Vector2.ZERO)
			else: c.draw_circle(p, 21, Color("12131c"), true, -1, true); c.draw_circle(p, 17.5, Color("3a4054"), true, -1, true); c.draw_circle(p - Vector2(6, 6), 4.5, Color(1, 1, 1, .7), true, -1, true)
			if k != "ball": var fu := p + Vector2(22, -22).rotated(t * 6); c.draw_circle(fu, 6 + sin(t * 40) * 2, Color("ff7a2e")); c.draw_circle(fu, 3.4, Color("fff3c0"))
		"frost", "shard":
			var s := 1.0 if k == "frost" else 1.5
			c.draw_colored_polygon(PackedVector2Array([p + d * 16 * s, p + n * 7 * s, p - d * 16 * s, p - n * 7 * s]), Color("b8f3ff")); c.draw_line(p - d * 12 * s, p + d * 12 * s, Color.WHITE, 2)
			c.draw_circle(p, 17 * s, Color("8fe9ff", .25))
		"flame", "fireball":
			var r := 15.0 if k == "flame" else 22.0
			c.draw_circle(p, r * 1.4, Color("ff5a1f", .3)); c.draw_circle(p, r, Color("ff7a2e", .85)); c.draw_circle(p + d * 3, r * .55, Color("ffe27a"))
		"vortex":
			c.draw_circle(p, 300, Color("7a4dff", .05)); c.draw_circle(p, 44, Color("7a4dff", .3)); c.draw_circle(p, 20, Color("0b0416"))
			for i in 4: c.draw_arc(p, 28 + i * 16, t * (9 - i) + i, t * (9 - i) + i + 2.2, 14, Color("b9a7ff", .8 - i * .17), 4, true)
		"rail": c.draw_line(p - d * 120, p, Color("19e3ff", .35), 18, true); c.draw_line(p - d * 120, p, Color("19e3ff"), 8, true); c.draw_line(p - d * 110, p, Color.WHITE, 3, true)
		"star":
			c.draw_circle(p, 21, Color("ff8fd0", .25)); c.draw_set_transform(p, t * 9); FighterArt._star(c, Vector2.ZERO, 19, Color("14151d")); FighterArt._star(c, Vector2.ZERO, 14.5, Color("ffe95c")); c.draw_set_transform(Vector2.ZERO)
		"ink": c.draw_line(p - d * 26, p, Color("2b3a8c"), 12, true); c.draw_circle(p, 15, Color("2b3a8c"), true, -1, true); c.draw_circle(p - Vector2(5, 5), 4, Color(1, 1, 1, .55))
		"boomerang":
			c.draw_set_transform(p, t * 24); WeaponDB.draw(c, "boomerang", t, 1.1); c.draw_set_transform(Vector2.ZERO)

static func _bolt(c: CanvasItem, p: Vector2, d: Vector2, l: float, w: float, col: Color) -> void:
	c.draw_line(p - d * l, p, Color(col, .35), w * 2.2, true); c.draw_line(p - d * l, p, col, w, true); c.draw_line(p - d * l * .8, p, Color.WHITE, w * .4, true)
