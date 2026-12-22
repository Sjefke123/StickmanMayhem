extends Node
## Makes the website pictures and trailer clips from the running game (needs a display).
## -- --media pics|arenas:<a,b>|clip:<arena or boss>
var main: Node
func _ready() -> void: main = get_parent(); Save.d.tutorial = true; main.close_dialog(); _go()
func _bots(n: int, seed_: int) -> Array:
	var fs := []; var r := RandomNumberGenerator.new(); r.seed = seed_; var ws := WeaponDB.fair(); var hats := ["headband", "viking", "wizard", "pirate", "crown", "cap"]
	for k in n:
		var c: Dictionary = main.screens.bot_cfg(k, .9, k); c.hp = 420; c.cosmetics = CosmeticDB.sanitize({"color": k, "skin": "solid", "eyes": ["angry", "wide", "visor", "sleepy"][k], "hat": hats[(k + seed_) % 6], "acc": ["cape", "scarf", "none", "backpack"][(k + seed_) % 4]}); c.loadout = [ws[1 + r.randi() % (ws.size() - 1)], ws[1 + r.randi() % (ws.size() - 1)]]; fs.append(c)
	return fs
func _start(what: String) -> void:
	if BossBrain.BOSSES.has(what):
		var h: Dictionary = _bots(1, 7)[0]; h.hp = 900
		main.start_battle({"mode": "boss", "arena": BossBrain.BOSSES[what].arena, "seed": 5, "fighters": [h, BossBrain.config(what)]}, [])
	else: main.start_battle({"mode": "versus", "arena": what, "rounds": 3, "seed": hash(what) % 99, "fighters": _bots(4, hash(what) % 97)}, [])
	main.pause_btn.visible = false
func _png(n: String, img: Image = null) -> void:
	if img == null: await RenderingServer.frame_post_draw; img = get_viewport().get_texture().get_image()
	img.save_png("user://media/%s.png" % n)
func _go() -> void:
	DirAccess.make_dir_recursive_absolute("user://media"); var a := OS.get_cmdline_user_args(); var what: String = a[a.find("--media") + 1]
	await get_tree().process_frame
	if what.begins_with("clip:"): Sfx.set_volumes(0, 1); _start(what.substr(5)); await get_tree().create_timer(10.5, false, false, false).timeout; get_tree().quit(); return
	if what.begins_with("arenas:"):
		for ar in what.substr(7).split(","):
			_start(ar)
			RenderingServer.render_loop_enabled = false; await get_tree().create_timer(5.6).timeout; RenderingServer.render_loop_enabled = true
			for i in 4: await get_tree().create_timer(.75).timeout; await _png("%s_%d" % [ar, i])
		get_tree().quit(); return
	var vp := SubViewport.new(); vp.transparent_bg = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp)
	var p := Preview.new(); p.animate = false; vp.add_child(p)
	var data := {"weapons": [], "arenas": [], "bosses": [], "cosmetics": {}, "achievements": Save.ACHIEVEMENTS.size(), "missions": Save.MISSIONS.size()}
	data["modes"] = 12; data["challenges"] = Challenges.ALL.size(); data["secrets"] = WeaponDB.secrets().size(); data["bot_types"] = BotBrain.TYPES.size(); data["rules"] = Match.MODS.size(); var nl: Dictionary = load("res://autoload/tr_nl.gd").table()
	for w in WeaponDB.fair():
		vp.size = Vector2i(1200, 780); p.size = Vector2(400, 260); p.scale = Vector2(3, 3); p.only_weapon = true; p.weapon = w; p.t = .6; p.queue_redraw(); await _sub(vp, "w_" + w)
		var q: Dictionary = WeaponDB.ALL[w]; data.weapons.append({"id": w, "name": q.name, "cat": q.cat, "dmg": q.dmg, "heavy": q.heavy, "cd": q.cd, "reach": q.reach, "fx": q.fx, "level": q.unlock[0], "coins": q.unlock[1]})
	p.only_weapon = false; p.scale = Vector2.ONE
	var looks := [["brawler", {"color": 0, "hat": "headband"}, "sword", "flex"], ["raider", {"color": 1, "hat": "viking", "acc": "cape"}, "axe", "idle"], ["wizard", {"color": 5, "hat": "wizard", "acc": "scarf"}, "blackhole", "idle"], ["pirate", {"color": 6, "hat": "pirate", "skin": "stripes"}, "katana", "idle"], ["king", {"color": 2, "hat": "crown", "acc": "cape"}, "hammer", "cheer"], ["robot", {"color": 3, "skin": "robot", "eyes": "visor", "hat": "none", "acc": "backpack"}, "blaster", "idle"], ["bones", {"color": 6, "skin": "skeleton", "hat": "none"}, "scythe", "idle"], ["dancer", {"color": 7, "hat": "cap", "eyes": "wide"}, "fists", "dance"]]
	for l in looks: await _char(vp, p, "c_" + l[0], l[1], l[2] if WeaponDB.ALL.has(l[2]) else "sword", l[3])
	for b in BossBrain.normal(): var q: Dictionary = BossBrain.BOSSES[b]; await _char(vp, p, "b_" + b, q.cos, q.weapon, "idle"); data.bosses.append({"id": b, "name": q.name, "title": q.title, "arena": q.arena, "hp": q.hp, "weapon": WeaponDB.get_w(q.weapon).name})
	for ar in ArenaDB.ids():
		var q := ArenaDB.get_a(ar)
		if q.has("secret"): continue
		data.arenas.append({"id": ar, "name": q.name, "blurb": q.blurb, "nl": nl.get(q.blurb, q.blurb), "level": q.get("level", 1), "falls": q.has("collapse"), "gravity": q.gravity, "hazards": q.hazards.map(func(h): return h.t), "sky": q.sky, "trim": q.trim})
	for s in CosmeticDB.SLOTS: data.cosmetics[s] = CosmeticDB.SLOTS[s].size()
	data.cosmetics.color = CosmeticDB.COLORS.size(); data.cosmetics.style = CosmeticDB.STYLES.size()
	var f := FileAccess.open("user://media/game.json", FileAccess.WRITE); f.store_string(JSON.stringify(data, " ")); f.close(); print("media done"); get_tree().quit()
func _char(vp: SubViewport, p: Preview, n: String, cos: Dictionary, w: String, pose: String) -> void:
	vp.size = Vector2i(900, 860); p.size = vp.size; p.scale_f = 3.6; p.cos = CosmeticDB.sanitize(cos); p.weapon = w; p.pose_name = pose; p.t = .35; p.queue_redraw(); await _sub(vp, n)
func _sub(vp: SubViewport, n: String) -> void:
	await get_tree().process_frame; await RenderingServer.frame_post_draw; await _png(n, vp.get_texture().get_image())
