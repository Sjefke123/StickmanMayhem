class_name BossBrain
extends RefCounted
## Giant bosses: three phases, each phase is faster and adds an attack. Every attack is telegraphed.

const BOSSES := {
	"magmor": {"name": "Magmor", "title": "The Molten King", "arena": "volcano", "hp": 620.0, "size": 1.8, "weapon": "hammer", "moves": [["slam", "rain:fireball"], ["charge"], ["nova:burn"]], "cos": {"color": 4, "skin": "magma", "eyes": "angry", "face": "fangs", "hat": "viking", "acc": "none"}},
	"bonebeard": {"name": "Captain Bonebeard", "title": "Terror of the Tides", "arena": "pirate", "hp": 640.0, "size": 1.75, "weapon": "axe", "moves": [["volley:ball", "charge"], ["summon"], ["rain:ball"]], "cos": {"color": 6, "skin": "skeleton", "eyes": "angry", "face": "grin", "hat": "pirate", "acc": "cape"}},
	"colossus": {"name": "Frostbite Colossus", "title": "The Walking Winter", "arena": "frozen", "hp": 760.0, "size": 2.0, "weapon": "iceblade", "moves": [["volley:shard", "slam"], ["nova:freeze"], ["rain:shard"]], "cos": {"color": 2, "skin": "stripes", "eyes": "cyclops", "face": "none", "hat": "mohawk", "acc": "none"}},
	"overseer": {"name": "VX-9 Overseer", "title": "Sublevel Security", "arena": "lab", "hp": 700.0, "size": 1.8, "weapon": "tesla", "moves": [["beam", "volley:plasma"], ["summon"], ["beam2"]], "cos": {"color": 3, "skin": "robot", "eyes": "visor", "face": "none", "hat": "none", "acc": "backpack"}},
	"pharaoh": {"name": "Pharaoh Dusk", "title": "Keeper of the Storm", "arena": "desert", "hp": 780.0, "size": 1.85, "weapon": "stormspear", "moves": [["tornado", "summon"], ["beam"], ["slam", "rain:fireball"]], "cos": {"color": 0, "skin": "gold", "eyes": "sleepy", "face": "none", "hat": "crown", "acc": "cape"}},
	"champion": {"name": "Maximus Rage", "title": "Darling of the Pit", "arena": "colosseum", "hp": 820.0, "size": 1.8, "weapon": "gianthammer", "moves": [["charge", "slam"], ["summon", "volley:ball"], ["nova:none", "charge"]], "cos": {"color": 1, "skin": "stripes", "eyes": "angry", "face": "grin", "hat": "mohawk", "acc": "cape"}},
	"eraser": {"name": "The Eraser", "title": "It rubs you out", "arena": "sketch", "hp": 860.0, "size": 1.9, "weapon": "pencil", "secret": true, "moves": [["volley:ink", "slam"], ["rain:ink", "charge"], ["nova:none", "summon"]], "cos": {"color": 6, "skin": "paper", "head": "box", "eyes": "cross", "face": "frown", "hat": "none", "acc": "none"}},
}

## Bosses everybody can see; the secret one shows up once it has been met.
static func normal() -> Array: return BOSSES.keys().filter(func(b): return not BOSSES[b].has("secret"))
static func pick(rng: RandomNumberGenerator) -> String: var n := normal(); return n[rng.randi() % n.size()]

static func config(id: String, power := 1.0) -> Dictionary:
	var b: Dictionary = BOSSES[id]
	return {"name": b.name, "team": 1, "control": "bot", "boss": id, "hp": b.hp * power, "size": b.size, "damage": lerpf(0.8, 1.25, clampf(power, 0, 1)), "speed": 0.72, "cosmetics": b.cos, "loadout": [b.weapon, "fists"]}

var f: Fighter
var m: Match
var def: Dictionary
var phase := 0
var cd := 2.5
var busy := 0.0
var t := 0.0
var bx := 0.0
var bb := 0

func _init(b: Fighter, mt: Match) -> void:
	f = b; m = mt; def = BOSSES[b.boss_id]

func think(dt: float) -> void:
	var ph := 0 if f.hp > f.max_hp * 0.66 else (1 if f.hp > f.max_hp * 0.33 else 2)
	if ph > phase:
		phase = ph
		f.speed_mul += 0.14
		m.fx("phase", f.center(), {"n": phase + 1})
		m.shockwave(f.center() + Vector2(0, 80), 320.0, 6.0, 900.0, f, "none")
		busy = 0.8
	busy -= dt; cd -= dt; t -= dt
	var e := m.nearest_enemy(f)
	if e == null: f.feed(0, 0, 0); return
	var d := e.center() - f.center()
	if busy > 0.0: f.feed(0, 0, 0); return
	if cd <= 0.0 and not f.limp:
		cd = [4.4, 3.5, 2.6][phase] * m.rng.randf_range(0.85, 1.15)
		var pool := []
		for i in phase + 1: pool.append_array(def.moves[i])
		do_move(pool[m.rng.randi() % pool.size()], e)
		return
	if t <= 0.0:
		t = 0.16
		bb = 0
		var reach: float = (float(WeaponDB.get_w(f.weapon).reach) + 50.0) * f.size
		bx = signf(d.x) if absf(d.x) > reach * 0.75 else 0.0
		if m.arena.danger_at(f.center() + Vector2(bx * 90, 0)) and f.grounded and m.rng.randf() < 0.4: bb |= Fighter.JUMP
		if d.y < -190.0 and m.rng.randf() < 0.25: bb |= Fighter.JUMP
		if f.grounded and bx != 0.0 and not m.arena.ground_below(f.center().x + bx * 110.0, f.center().y, 420.0): bb |= Fighter.JUMP
		var ranged: bool = WeaponDB.get_w(f.weapon).has("proj")
		if d.length() < (430.0 if ranged else reach) and m.rng.randf() < (0.28 if ranged else 0.4) + phase * 0.1: bb |= Fighter.HEAVY if m.rng.randf() < 0.3 else Fighter.ATTACK
		f.ammo[f.weapon] = 99
		f.feed(bx, 0, bb)
	else: f.feed(bx, 0, 0)

func _alive() -> bool:
	return is_instance_valid(f) and not f.dead and m.state == "fight"

func do_move(mv: String, e: Fighter) -> void:
	var a := mv.split(":")
	var arg := a[1] if a.size() > 1 else ""
	var dm := f.damage_mul
	match a[0]:
		"slam":
			busy = 1.7
			m.fx("telegraph", e.center(), {"r": 230.0, "t": 0.95})
			var tx := e.center().x
			f.set_velocity_all(Vector2(clampf((tx - f.center().x) * 1.15, -900, 900), -980 * sqrt(m.arena.data.gravity / 1700.0)))
			m.after(0.95, func():
				if _alive(): f.set_velocity_all(Vector2(0, 1500)))
			m.after(1.15, func():
				if _alive(): m.shockwave(f.center() + Vector2(0, 100), 270.0, 24.0 * dm, 1000.0, f, "none"))
		"charge":
			busy = 1.2
			var s := signf(e.center().x - f.center().x)
			f.dir = s
			m.fx("telegraph_line", f.center(), {"x": f.center().x + s * 900, "y": f.center().y, "t": 0.55})
			m.after(0.55, func():
				if _alive():
					f.dash_t = 0.45; f.atk_hits = {}
					f.set_velocity_all(Vector2(s * 1300.0, -40))
					m.dash_strike(f, 24.0 * dm); m.after(0.2, func(): if _alive(): m.dash_strike(f, 24.0 * dm)))
		"rain":
			busy = 0.7
			m.fx("roar", f.head_pos())
			for i in 5 + phase * 2:
				var x := clampf(e.center().x + (i - 2 - phase) * 135.0 + m.rng.randf_range(-40, 40), -680, 680)
				m.fx("telegraph", Vector2(x, 290), {"r": 60.0, "t": 0.9 + i * 0.12})
				m.after(0.6 + i * 0.12, func(): if _alive(): m.spawn_projectile(arg, Vector2(x, -640), Vector2(0, 900), f, 15.0 * dm, 0.9, {"fireball": "burn", "shard": "freeze"}.get(arg, "none")))
		"volley":
			busy = 0.9
			m.fx("telegraph_line", f.center(), {"x": e.center().x, "y": e.center().y, "t": 0.5})
			for i in 3 + phase:
				m.after(0.5 + i * 0.13, func():
					if _alive() and is_instance_valid(e):
						var v := (e.center() - f.center()).normalized().rotated(m.rng.randf_range(-.12, .12))
						if arg in ["ball", "ink"]: v.y -= 0.22
						m.spawn_projectile(arg, f.center() + v * 90, v * 980.0, f, 13.0 * dm, 0.9, "freeze" if arg == "shard" else "none")
						m.fx("shoot_plasma", f.center() + v * 90, {"r": v.angle()}))
		"nova":
			busy = 1.3
			m.fx("telegraph", f.center(), {"r": 300.0, "t": 0.9})
			m.after(0.9, func(): if _alive(): m.shockwave(f.center(), 300.0, 17.0 * dm, 620.0, f, "deepfreeze" if arg == "freeze" else arg))
		"beam", "beam2":
			busy = 1.4
			for i in 2 if a[0] == "beam2" else 1:
				var y := e.center().y - i * 150.0
				var p := Vector2(-1100, y); var q := Vector2(1100, y)
				m.fx("telegraph_line", p, {"x": q.x, "y": q.y, "t": 0.9})
				m.after(0.9, func():
					if not _alive(): return
					m.fx("beam", p, {"x": q.x, "y": q.y})
					for o in m.fighters.duplicate():
						if o.team != f.team and not o.dead and o.dist_to_segment(p, q) < 22.0: o.take_hit(20.0 * dm, Vector2(0, -520), "shock", f, o.center()))
		"tornado":
			busy = 0.9
			m.fx("roar", f.head_pos())
			m.after(0.4, func():
				if _alive() and is_instance_valid(e): m.spawn_projectile("vortex", f.center() + Vector2(f.dir * 100, 0), (e.center() - f.center()).normalized() * 330.0, f, 14.0 * dm, 0.3, "gravity"))
		"summon":
			busy = 0.8
			m.fx("roar", f.head_pos())
			var n := 0
			for o in m.fighters: if o.team == f.team and not o.dead: n += 1
			if n < 4:
				for i in 2:
					var g := m.add_fighter({"name": "Minion", "team": 1, "control": "bot", "skill": 0.25 + phase * 0.15, "hp": 24.0, "damage": 0.5, "size": 0.72, "cosmetics": def.cos, "loadout": [["dagger", "sword", "axe"][m.rng.randi() % 3], "fists"]}, Vector2(m.rng.randf_range(-400, 400), -380))
					g.set_meta("minion", true)
					m.fx("spawn_in", g.center())
