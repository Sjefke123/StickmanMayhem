extends Node
## Visual smoke test: walks every screen and arena and saves screenshots to user://shots (needs a display).
## godot --path game -- --shots [name,name]
var main: Node
func _ready() -> void: main = get_parent(); _go()
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://shots/%s.png" % n); print("shot ", n)
func wait(s: float) -> void:
	RenderingServer.render_loop_enabled = s < 1.0
	await get_tree().create_timer(s, true, false, true).timeout
	RenderingServer.render_loop_enabled = true
func _go() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var a := OS.get_cmdline_user_args(); var only := []
	for x in a: if not x.begins_with("--"): only = x.split(",")
	Engine.max_fps = 0; Save.d.tutorial = true; Save.d.coins = 900; Save.d.xp = 2600; main.close_dialog()
	await wait(3.0)
	for s in ["menu", "modes", "setup", "local", "boss", "cup", "locker", "locker_w", "locker_s", "locker_head", "locker_aura", "shop", "shop_death", "setup_party", "setup_team", "challenges", "progress", "progress_achievements", "progress_stats", "progress_history", "results", "leaderboard", "settings", "editor", "online", "about", "howto"]:
		if only.size() and not s in only: continue
		if s == "howto": main.dialog(main.screens.how_to())
		else:
			var x: String = s.get_slice("_", 1) if "_" in s else ""; var sc: Screens = main.screens
			sc.tab = {"locker_w": "weapons", "locker_s": "style"}.get(s, "look"); sc.kind = x if s.begins_with("setup_") else "classic"
			if x in CosmeticDB.SLOTS: sc.look_slot = x
			sc.shop_tab = x if s.begins_with("shop_") else "offers"; sc.prog_tab = x if s.begins_with("progress_") else "missions"
			if s == "results": _results()
			else: main.go(s.split("_")[0])
		await wait(.7); await snap("ui_" + s); main.close_dialog()
	var i := 0
	for ar in ArenaDB.ids(true):
		i += 1
		if only.size() and not ar in only: continue
		var fs := []
		for k in 4: var c: Dictionary = main.screens.bot_cfg(k, .8, k); c.hp = 260; c.cosmetics.color = k; fs.append(c)
		main.start_battle({"mode": "versus", "arena": ar, "rounds": 2, "seed": 40 + i, "fighters": fs}, [])
		await wait(7.0); await snap("arena_" + ar); await wait(1.7); await snap("arena_%s_b" % ar)
	for b in BossBrain.BOSSES:
		if only.size() and not b in only: continue
		main.start_battle({"mode": "boss", "arena": BossBrain.BOSSES[b].arena, "seed": 3, "fighters": [main.screens.bot_cfg(0, 1.0, 0), BossBrain.config(b)]}, []); main.match_node.fighters[0].hp = 600
		await wait(8.5); await snap("boss_" + b)
	get_tree().quit()

func _results() -> void:
	main.start_battle({"mode": "versus", "arena": "neon", "rounds": 1, "seed": 4, "kind": "classic", "fighters": [main.screens.me_cfg(0), main.screens.bot_cfg(1, .2, 1)]}, [[0, "auto"]])
	var m: Match = main.match_node; m.fighters[0].stats.dmg = 212.0; m.fighters[0].stats.kos = 2; m.round_winner = 0; main._on_over(m.result())
