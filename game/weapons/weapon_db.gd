class_name WeaponDB
extends RefCounted
## Every weapon in the game. Data only: the behaviour lives in core/fighter.gd and core/projectile.gd.
##
## swing : slash | overhead | thrust | spin | shoot | throw
## dmg/heavy : light and heavy damage        cd : seconds for a full light attack
## reach : blade length in px                kb : knockback impulse multiplier
## fx : none|burn|freeze|shock|gravity|bleed proj : projectile kind (see Projectile.KINDS)
## len/draw : how the weapon is drawn        unlock : [level, coin price]

const ALL := {
	"fists": {"name": "Fists", "cat": "melee", "swing": "punch", "dmg": 6, "heavy": 12, "cd": 0.30, "reach": 12, "kb": 0.85, "fx": "none", "weight": 0.0, "color": "ffffff", "draw": "none", "unlock": [1, 0]},
	"sword": {"name": "Arming Sword", "cat": "melee", "swing": "slash", "dmg": 11, "heavy": 19, "cd": 0.44, "reach": 62, "kb": 1.0, "fx": "none", "weight": 0.3, "color": "d7e0ea", "draw": "blade", "unlock": [1, 0]},
	"dagger": {"name": "Twin Fang", "cat": "melee", "swing": "thrust", "dmg": 7, "heavy": 14, "cd": 0.24, "reach": 34, "kb": 0.55, "fx": "bleed", "weight": 0.1, "color": "c9f27a", "draw": "blade", "unlock": [1, 0]},
	"katana": {"name": "Moonwake Katana", "cat": "melee", "swing": "slash", "dmg": 13, "heavy": 23, "cd": 0.38, "reach": 74, "kb": 0.8, "fx": "bleed", "weight": 0.25, "color": "f3f7ff", "draw": "katana", "unlock": [3, 300]},
	"axe": {"name": "Timber Axe", "cat": "melee", "swing": "overhead", "dmg": 16, "heavy": 27, "cd": 0.62, "reach": 56, "kb": 1.35, "fx": "none", "weight": 0.55, "color": "c8ced6", "draw": "axe", "unlock": [2, 150]},
	"scythe": {"name": "Gravekeeper", "cat": "melee", "swing": "spin", "dmg": 14, "heavy": 24, "cd": 0.66, "reach": 80, "kb": 1.1, "fx": "bleed", "weight": 0.5, "color": "b9a7ff", "draw": "scythe", "unlock": [9, 1100]},
	"hammer": {"name": "Meteor Hammer", "cat": "melee", "swing": "overhead", "dmg": 18, "heavy": 32, "cd": 0.78, "reach": 58, "kb": 2.1, "fx": "none", "weight": 0.8, "color": "9aa4b5", "draw": "hammer", "unlock": [4, 400]},
	"mace": {"name": "Spike Mace", "cat": "melee", "swing": "slash", "dmg": 14, "heavy": 24, "cd": 0.54, "reach": 48, "kb": 1.5, "fx": "none", "weight": 0.5, "color": "a7b0bd", "draw": "mace", "unlock": [5, 450]},
	"spear": {"name": "Long Spear", "cat": "melee", "swing": "thrust", "dmg": 12, "heavy": 21, "cd": 0.50, "reach": 108, "kb": 1.05, "fx": "none", "weight": 0.35, "color": "e6d3a8", "draw": "spear", "unlock": [2, 200]},
	"boomerang": {"name": "Bonkerang", "cat": "ranged", "swing": "throw", "dmg": 11, "heavy": 17, "cd": 0.75, "reach": 26, "kb": 1.1, "fx": "none", "weight": 0.1, "color": "ffb36b", "draw": "boomerang", "proj": "boomerang", "speed": 900, "ammo": 99, "unlock": [6, 550]},
	"bow": {"name": "Hunter Bow", "cat": "ranged", "swing": "shoot", "dmg": 14, "heavy": 25, "cd": 0.62, "reach": 30, "kb": 0.7, "fx": "none", "weight": 0.15, "color": "c98b4b", "draw": "bow", "proj": "arrow", "speed": 1250, "ammo": 14, "unlock": [1, 0]},
	"crossbow": {"name": "Iron Crossbow", "cat": "ranged", "swing": "shoot", "dmg": 20, "heavy": 32, "cd": 1.0, "reach": 34, "kb": 1.2, "fx": "none", "weight": 0.35, "color": "8f6b46", "draw": "crossbow", "proj": "bolt", "speed": 1900, "ammo": 9, "unlock": [5, 500]},
	"blaster": {"name": "Pulse Blaster", "cat": "ranged", "swing": "shoot", "dmg": 7, "heavy": 17, "cd": 0.22, "reach": 28, "kb": 0.45, "fx": "none", "weight": 0.15, "color": "5cf2ff", "draw": "gun", "proj": "pulse", "speed": 1500, "ammo": 26, "unlock": [3, 350]},
	"scatter": {"name": "Scatter Cannon", "cat": "ranged", "swing": "shoot", "dmg": 5, "heavy": 7, "cd": 0.85, "reach": 36, "kb": 0.8, "fx": "none", "weight": 0.4, "color": "ff9f43", "draw": "gun", "proj": "pellet", "speed": 1400, "pellets": 6, "spread": 0.24, "ammo": 10, "unlock": [7, 700]},
	"plasma": {"name": "Plasma Launcher", "cat": "ranged", "swing": "shoot", "dmg": 19, "heavy": 30, "cd": 1.05, "reach": 42, "kb": 1.6, "fx": "none", "weight": 0.5, "color": "b05cff", "draw": "gun", "proj": "plasma", "speed": 820, "ammo": 7, "unlock": [11, 1500]},
	"bomb": {"name": "Round Bombs", "cat": "ranged", "swing": "throw", "dmg": 26, "heavy": 34, "cd": 0.95, "reach": 18, "kb": 2.2, "fx": "none", "weight": 0.2, "color": "3a3f4b", "draw": "bomb", "proj": "bomb", "speed": 800, "ammo": 6, "unlock": [4, 400]},
	"sticky": {"name": "Gum Bombs", "cat": "ranged", "swing": "throw", "dmg": 24, "heavy": 32, "cd": 1.0, "reach": 18, "kb": 1.9, "fx": "none", "weight": 0.2, "color": "ff6bb5", "draw": "bomb", "proj": "sticky", "speed": 900, "ammo": 6, "unlock": [8, 850]},
	"iceblade": {"name": "Frostbite Blade", "cat": "elemental", "swing": "slash", "dmg": 10, "heavy": 18, "cd": 0.48, "reach": 66, "kb": 0.8, "fx": "freeze", "weight": 0.3, "color": "8fe9ff", "draw": "crystal", "unlock": [6, 650]},
	"froststaff": {"name": "Blizzard Staff", "cat": "elemental", "swing": "shoot", "dmg": 9, "heavy": 16, "cd": 0.60, "reach": 54, "kb": 0.4, "fx": "freeze", "weight": 0.25, "color": "b8f3ff", "draw": "staff", "proj": "frost", "speed": 1000, "ammo": 12, "unlock": [10, 1200]},
	"flamesword": {"name": "Ember Edge", "cat": "elemental", "swing": "slash", "dmg": 11, "heavy": 20, "cd": 0.46, "reach": 66, "kb": 0.9, "fx": "burn", "weight": 0.3, "color": "ff7a2e", "draw": "flame", "unlock": [7, 750]},
	"flamer": {"name": "Dragon Breath", "cat": "elemental", "swing": "shoot", "dmg": 3, "heavy": 5, "cd": 0.09, "reach": 38, "kb": 0.12, "fx": "burn", "weight": 0.45, "color": "ff5a1f", "draw": "gun", "proj": "flame", "speed": 720, "spread": 0.16, "ammo": 60, "unlock": [12, 1700]},
	"stormspear": {"name": "Storm Spear", "cat": "elemental", "swing": "thrust", "dmg": 11, "heavy": 20, "cd": 0.54, "reach": 100, "kb": 0.9, "fx": "shock", "weight": 0.35, "color": "ffe95c", "draw": "spear", "unlock": [9, 1000]},
	"tesla": {"name": "Tesla Coilgun", "cat": "elemental", "swing": "shoot", "dmg": 12, "heavy": 20, "cd": 0.72, "reach": 36, "kb": 0.5, "fx": "shock", "weight": 0.35, "color": "7db4ff", "draw": "gun", "proj": "arc", "speed": 0, "ammo": 10, "unlock": [13, 1900]},
	"gravhammer": {"name": "Singularity Maul", "cat": "elemental", "swing": "overhead", "dmg": 15, "heavy": 26, "cd": 0.82, "reach": 60, "kb": 1.7, "fx": "gravity", "weight": 0.7, "color": "a06bff", "draw": "hammer", "unlock": [14, 2200]},
	"gravgun": {"name": "Vortex Projector", "cat": "elemental", "swing": "shoot", "dmg": 10, "heavy": 16, "cd": 1.30, "reach": 40, "kb": 0.2, "fx": "gravity", "weight": 0.4, "color": "7a4dff", "draw": "gun", "proj": "vortex", "speed": 520, "ammo": 5, "unlock": [15, 2600]},
}

static func ids() -> Array:
	return ALL.keys()

static func get_w(id: String) -> Dictionary:
	return ALL.get(id, ALL["fists"])

static func index_of(id: String) -> int:
	return maxi(0, ALL.keys().find(id))

static func by_index(i: int) -> String:
	var k := ALL.keys()
	return k[clampi(i, 0, k.size() - 1)]

## Draws a weapon with its grip at the origin, pointing along +X. Used in fights, menus and icons.
static func draw(c: CanvasItem, id: String, t: float = 0.0, s: float = 1.0) -> void:
	var w := get_w(id)
	var col := Color(w.color)
	var l: float = float(w.reach) * s
	var ink := Color("14151d")
	var wood := Color("7a4a28")
	match w.draw:
		"none":
			pass
		"blade", "crystal", "flame":
			var th := 5.0 * s
			if w.draw == "crystal":
				_poly(c, [Vector2(0, -th), Vector2(l * .3, -th * 1.7), Vector2(l * .55, -th * .9), Vector2(l * .8, -th * 1.3), Vector2(l, 0), Vector2(l * .7, th * 1.2), Vector2(l * .4, th * .9), Vector2(0, th)], col, ink)
				c.draw_line(Vector2(4, 0), Vector2(l * .85, 0), Color.WHITE, 1.5 * s, true)
			elif w.draw == "flame":
				var pts := [Vector2(0, -th * .8)]
				for i in 5:
					pts.append(Vector2(l * (.18 + i * .17), -th * (1.0 + sin(t * 14.0 + i * 1.9) * .7)))
				pts.append(Vector2(l * 1.05, sin(t * 11.0) * 3.0))
				for i in 5:
					pts.append(Vector2(l * (.86 - i * .17), th * (1.0 + cos(t * 13.0 + i * 1.7) * .6)))
				_poly(c, pts, col, Color("7c1d05"))
				c.draw_line(Vector2(4, 0), Vector2(l * .86, 0), Color("ffe9a0"), 3.0 * s, true)
			else:
				_poly(c, [Vector2(0, -th), Vector2(l * .86, -th * .8), Vector2(l, 0), Vector2(l * .86, th * .8), Vector2(0, th)], col, ink)
				c.draw_line(Vector2(4, 0), Vector2(l * .84, 0), col.darkened(.3), 1.5 * s, true)
			c.draw_line(Vector2(0, -11 * s), Vector2(0, 11 * s), Color("d8a02f"), 5 * s, true)
			c.draw_line(Vector2(-12 * s, 0), Vector2(0, 0), wood, 5 * s, true)
		"katana":
			var top := []
			var bot := []
			for i in 7:
				var f := i / 6.0
				var y := -sin(f * PI * .5) * 9.0 * s
				top.append(Vector2(l * f, y - 3.2 * s * (1.0 - f * .6)))
				bot.push_front(Vector2(l * f, y + 2.6 * s * (1.0 - f)))
			_poly(c, top + bot, col, ink)
			c.draw_circle(Vector2.ZERO, 6 * s, Color("d8a02f"))
			c.draw_line(Vector2(-18 * s, 2 * s), Vector2.ZERO, Color("b3202a"), 5 * s, true)
		"axe":
			c.draw_line(Vector2(-12 * s, 0), Vector2(l, 0), wood, 6 * s, true)
			_poly(c, [Vector2(l * .72, -4 * s), Vector2(l * .62, -24 * s), Vector2(l * .9, -30 * s), Vector2(l * 1.14, -20 * s), Vector2(l * .98, -4 * s)], col, ink)
			_poly(c, [Vector2(l * .74, 4 * s), Vector2(l * .7, 15 * s), Vector2(l * .98, 15 * s), Vector2(l * .96, 4 * s)], col.darkened(.2), ink)
		"hammer":
			c.draw_line(Vector2(-12 * s, 0), Vector2(l, 0), wood, 6 * s, true)
			_poly(c, [Vector2(l * .7, -23 * s), Vector2(l * 1.16, -23 * s), Vector2(l * 1.16, 23 * s), Vector2(l * .7, 23 * s)], col, ink)
			c.draw_rect(Rect2(l * .7, -4 * s, l * .46, 8 * s), Color("ffc400") if w.fx == "none" else col.lightened(.5))
			if w.fx == "gravity":
				c.draw_arc(Vector2(l * .93, 0), (28 + sin(t * 6) * 3) * s, t * 4, t * 4 + 4.2, 20, col.lightened(.3), 3 * s, true)
		"mace":
			c.draw_line(Vector2(-12 * s, 0), Vector2(l * .8, 0), wood, 6 * s, true)
			for i in 8:
				var d := Vector2.from_angle(i * TAU / 8.0)
				c.draw_line(Vector2(l * .9, 0) + d * 8 * s, Vector2(l * .9, 0) + d * 20 * s, ink, 5 * s, true)
			c.draw_circle(Vector2(l * .9, 0), 14 * s, ink)
			c.draw_circle(Vector2(l * .9, 0), 11.5 * s, col)
		"scythe":
			c.draw_line(Vector2(-22 * s, 0), Vector2(l * .95, 0), Color("4a3a55"), 6 * s, true)
			_poly(c, [Vector2(l * .9, -3 * s), Vector2(l * 1.06, 16 * s), Vector2(l * .98, 42 * s), Vector2(l * .7, 58 * s), Vector2(l * .84, 36 * s), Vector2(l * .8, 6 * s)], col, ink)
		"spear":
			c.draw_line(Vector2(-34 * s, 0), Vector2(l * .84, 0), wood, 5 * s, true)
			_poly(c, [Vector2(l * .78, 0), Vector2(l * .86, -9 * s), Vector2(l * 1.06, 0), Vector2(l * .86, 9 * s)], col, ink)
			if w.fx == "shock":
				_zig(c, Vector2(l * .3, 0), Vector2(l, 0), t, col.lightened(.4), 2 * s)
		"boomerang":
			_poly(c, [Vector2(-3, -5) * s, Vector2(24, -17) * s, Vector2(29, -11) * s, Vector2(9, 0) * s, Vector2(29, 11) * s, Vector2(24, 17) * s, Vector2(-3, 5) * s], col, ink)
		"bow":
			c.draw_arc(Vector2(-14 * s, 0), 32 * s, -1.05, 1.05, 18, ink, 8 * s, true)
			c.draw_arc(Vector2(-14 * s, 0), 32 * s, -1.05, 1.05, 18, col, 5 * s, true)
			c.draw_line(Vector2(2, -28) * s, Vector2(2, 28) * s, Color("f4eeda"), 1.6 * s, true)
		"crossbow":
			c.draw_line(Vector2(-10 * s, 0), Vector2(l, 0), col, 8 * s, true)
			c.draw_line(Vector2(l * .7, -20 * s), Vector2(l * .95, 0), Color("b7c0cc"), 5 * s, true)
			c.draw_line(Vector2(l * .7, 20 * s), Vector2(l * .95, 0), Color("b7c0cc"), 5 * s, true)
			c.draw_line(Vector2(l * .7, -20 * s), Vector2(l * .7, 20 * s), Color("f4eeda"), 1.5 * s, true)
		"gun":
			_poly(c, [Vector2(-8, -8) * s, Vector2(l * .7, -10 * s), Vector2(l * .7, 6 * s), Vector2(4 * s, 6 * s), Vector2(0, 16 * s), Vector2(-9 * s, 14 * s)], Color("39404f"), ink)
			_poly(c, [Vector2(l * .62, -7 * s), Vector2(l * 1.02, -9 * s), Vector2(l * 1.02, 5 * s), Vector2(l * .62, 3 * s)], col, ink)
			c.draw_line(Vector2(2 * s, -3 * s), Vector2(l * .5, -3 * s), col.lightened(.2 + .2 * sin(t * 6)), 3 * s, true)
		"staff":
			c.draw_line(Vector2(-34 * s, 0), Vector2(l * .85, 0), Color("4d6a8f"), 5 * s, true)
			c.draw_circle(Vector2(l, 0), (11 + sin(t * 5) * 1.5) * s, Color(col, .35))
			c.draw_circle(Vector2(l, 0), 8 * s, col)
		"bomb":
			c.draw_circle(Vector2(14, 0) * s, 13 * s, ink)
			c.draw_circle(Vector2(14, 0) * s, 11 * s, col)
			c.draw_circle(Vector2(10, -4) * s, 3 * s, Color(1, 1, 1, .5))
			c.draw_line(Vector2(20, -10) * s, Vector2(27, -18) * s, Color("e6d3a8"), 3 * s, true)
			c.draw_circle(Vector2(27, -18) * s, (3 + sin(t * 20)) * s, Color("ffc400"))

static func _poly(c: CanvasItem, pts: Array, fill: Color, line: Color) -> void:
	var p := PackedVector2Array(pts)
	c.draw_colored_polygon(p, fill)
	p.append(p[0])
	c.draw_polyline(p, line, 2.0, true)

static func _zig(c: CanvasItem, a: Vector2, b: Vector2, t: float, col: Color, wd: float) -> void:
	var p := PackedVector2Array()
	var n := (b - a).orthogonal().normalized()
	for i in 9:
		p.append(a.lerp(b, i / 8.0) + n * sin(t * 40.0 + i * 2.4) * (0.0 if i == 0 or i == 8 else 8.0))
	c.draw_polyline(p, col, wd, true)
