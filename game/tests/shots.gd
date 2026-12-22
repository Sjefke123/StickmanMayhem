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
	for s in ["menu", "modes", "setup", "local", "boss", "cup", "locker", "locker_w", "locker_s", "progress", "leaderboard", "settings", "editor", "online", "about", "howto"]:
		if only.size() and not s in only: continue
		if s == "howto": main.dialog(main.screens.how_to())
		else: main.screens.tab = {"locker_w": "weapons", "locker_s": "style"}.get(s, "look"); main.go(s.split("_")[0])
		await wait(.5); await snap("ui_" + s); main.close_dialog()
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
