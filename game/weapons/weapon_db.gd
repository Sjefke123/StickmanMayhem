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
	"bat": {"name": "Slugger Bat", "cat": "melee", "swing": "slash", "dmg": 11, "heavy": 20, "cd": 0.48, "reach": 60, "kb": 1.75, "fx": "none", "weight": 0.3, "color": "d9a05f", "reflect": true, "unlock": [2, 180]},
	"staff": {"name": "Monk Staff", "cat": "melee", "swing": "spin", "dmg": 9, "heavy": 17, "cd": 0.40, "reach": 88, "kb": 1.0, "fx": "none", "weight": 0.2, "color": "c98b4b", "unlock": [3, 260]},
	"shield": {"name": "Bulwark", "cat": "melee", "swing": "thrust", "dmg": 9, "heavy": 17, "cd": 0.46, "reach": 24, "kb": 1.7, "fx": "none", "weight": 0.4, "color": "4a90d9", "unlock": [4, 420]},
	"duals": {"name": "Twin Sabres", "cat": "melee", "swing": "slash", "dmg": 8, "heavy": 21, "cd": 0.25, "reach": 54, "kb": 0.7, "fx": "bleed", "weight": 0.25, "color": "ffd75e", "dual": true, "unlock": [8, 900]},
	"gianthammer": {"name": "Skull Quaker", "cat": "melee", "swing": "overhead", "dmg": 24, "heavy": 40, "cd": 1.10, "reach": 84, "kb": 2.5, "fx": "none", "weight": 1.0, "color": "ffbf2b", "quake": true, "unlock": [12, 1600]},
	"laserblade": {"name": "Photon Edge", "cat": "elemental", "swing": "slash", "dmg": 14, "heavy": 24, "cd": 0.36, "reach": 72, "kb": 0.75, "fx": "burn", "weight": 0.1, "color": "4dffb8", "reflect": true, "unlock": [16, 2800]},
	"railgun": {"name": "Longshot Rail", "cat": "ranged", "swing": "shoot", "dmg": 27, "heavy": 40, "cd": 1.35, "reach": 52, "kb": 1.5, "fx": "shock", "weight": 0.5, "color": "19e3ff", "proj": "rail", "speed": 3200, "ammo": 5, "unlock": [17, 3200]},
	"starwand": {"name": "Wishing Wand", "cat": "elemental", "swing": "shoot", "dmg": 11, "heavy": 18, "cd": 0.50, "reach": 40, "kb": 0.9, "fx": "none", "weight": 0.1, "color": "ff8fd0", "proj": "star", "speed": 900, "ammo": 16, "unlock": [10, 1300]},
	"fish": {"name": "Angry Trout", "cat": "secret", "swing": "slash", "dmg": 12, "heavy": 22, "cd": 0.34, "reach": 56, "kb": 1.9, "fx": "none", "weight": 0.15, "color": "8fd3c8", "secret": true, "unlock": [99, 0]},
	"pan": {"name": "Sunday Pan", "cat": "secret", "swing": "overhead", "dmg": 15, "heavy": 27, "cd": 0.46, "reach": 46, "kb": 1.9, "fx": "none", "weight": 0.3, "color": "5a6072", "reflect": true, "secret": true, "unlock": [99, 0]},
	"pencil": {"name": "The Pencil", "cat": "secret", "swing": "thrust", "dmg": 15, "heavy": 26, "cd": 0.40, "reach": 104, "kb": 1.2, "fx": "bleed", "weight": 0.15, "color": "ffd23a", "secret": true, "unlock": [99, 0]},
}

static func ids() -> Array:
	return ALL.keys()

## Weapons that may turn up anywhere; the secret ones have to be found.
static func fair() -> Array:
	return ALL.keys().filter(func(k): return not ALL[k].has("secret"))

static func secrets() -> Array:
	return ALL.keys().filter(func(k): return ALL[k].has("secret"))

static func get_w(id: String) -> Dictionary:
	return ALL.get(id, ALL["fists"])

static func index_of(id: String) -> int:
	return maxi(0, ALL.keys().find(id))

static func by_index(i: int) -> String:
	var k := ALL.keys()
	return k[clampi(i, 0, k.size() - 1)]

## Draws a weapon with its grip at the origin, pointing along +X. Used in fights, menus and icons.
static func draw(c: CanvasItem, id: String, t: float = 0.0, s: float = 1.0, skin := "none") -> void:
	if not ItemArt.ART.has(id): return
	var w := get_w(id); var l: float = float(w.reach) * s
	ItemArt.draw(c, id, s, skin_color(skin, t))
	match skin:
		"gold", "ice", "neon":
			var k := fmod(t * .6, 1.0); FighterArt._star(c, Vector2(l * (.25 + k * .7), sin(k * 9) * 5 * s), sin(k * PI) * 6.5 * s, Color(1, 1, 1, .9))
		"lava":
			for i in 3: var k := fmod(t + i * .33, 1.0); c.draw_circle(Vector2(l * (.3 + .25 * i), (-6 - k * 16) * s), (1 - k) * 4 * s, Color("ff7a2e", 1 - k))
	# moving light on the elemental weapons
	match id:
		"flamesword", "flamer":
			for i in 4:
				var k := fmod(t * 1.7 + i * .25, 1.0); var x := l * (.3 + .2 * i) if id == "flamesword" else l * (1.0 + k * .3)
				c.draw_circle(Vector2(x, (-8 - k * 18) * s if id == "flamesword" else sin(t * 9 + i * 2) * 5 * s), (1 - k) * 4.5 * s, Color("ffc23a", 1 - k))
		"stormspear": _zig(c, Vector2(l * .45, 0), Vector2(l * 1.05, 0), t, Color("fff6a8"), 2 * s)
		"laserblade": c.draw_line(Vector2(8 * s, 0), Vector2(l, 0), Color("4dffb8", .22 + .08 * sin(t * 30)), 17 * s, true)
		"starwand": FighterArt._star(c, Vector2(l, 0), (11 + sin(t * 6) * 2.5) * s, Color("ffe95c"))
		"railgun": c.draw_circle(Vector2(l * .98, 0), (3 + sin(t * 12) * 1.5) * s, Color("d9fcff"))
		"tesla": _zig(c, Vector2(l * .3, -10 * s), Vector2(l, 0), t, Color("dcebff"), 2 * s)
		"iceblade", "froststaff":
			for i in 3:
				var k := fmod(t * .8 + i * .33, 1.0); c.draw_circle(Vector2(l * (.45 + i * .25), (8 + k * 14) * s), (1 - k) * 2.6 * s, Color("ffffff", 1 - k))
		"gravhammer", "gravgun": c.draw_arc(Vector2(l * (.92 if id == "gravhammer" else 1.0), 0), ((17 if id == "gravhammer" else 11) + sin(t * 6) * 2) * s, t * 4, t * 4 + 4.2, 18, Color("c9a8ff"), 2.4 * s, true)

## Tint of a weapon skin. Above 1 makes it glow.
static func skin_color(skin: String, t := 0.0) -> Color:
	match skin:
		"gold": return Color(1.5, 1.15, .35)
		"ice": return Color(.6, 1.1, 1.5)
		"lava": return Color(1.5, .55, .35)
		"shadow": return Color(.28, .22, .4)
		"neon": return Color.from_hsv(fmod(t * .25, 1.0), .55, 1.35)
	return Color.WHITE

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
