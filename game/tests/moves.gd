extends Node
## Film strip of the moves of one fighter, to judge the animation: -- --moves
var main: Node
func _ready() -> void: main = get_parent(); Save.d.tutorial = true; main.close_dialog(); _go()
func _go() -> void:
	await get_tree().process_frame
	for l in ["nl", "en"]: Tr.lang = l; main.dialog(main.screens.how_to()); await get_tree().create_timer(.5).timeout; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("user://how_%s.png" % l); main.close_dialog()
	var b := Fighter
	var plan := {"idle": [30, 6, func(_i): return [0, 0, 0]], "run": [14, 2, func(_i): return [1, 0, 0]], "jump": [2, 6, func(_i): return [.6, 0, b.JUMP]], "flip": [2, 4, func(i): return [.6, 0, b.JUMP if i < 14 or i > 20 else 0]], "combo": [2, 7, func(i): return [0, 0, b.ATTACK if i % 12 < 4 else 0]], "dodge": [2, 3, func(i): return [1, 0, b.BLOCK if i < 3 else 0]]}
	var w := 210; var sheet := Image.create(w * 10, 230 * plan.size() * 1, false, Image.FORMAT_RGB8); var row := 0
	for k in plan:
		main.start_battle({"mode": "versus", "arena": "training", "rounds": 3, "seed": 5, "items": false, "fighters": [main.screens.bot_cfg(0, .5, 0), main.screens.bot_cfg(1, .5, 1)]}, [])
		var m: Match = main.match_node
		var f: Fighter = m.fighters[0]; f.control = "test"; f.is_bot = false; f.controller = null; f.loadout = ["sword", "bow"]; f.weapon = "sword"; f.cosmetics.hat = "none"; f.cosmetics.acc = "none"; m.fighters[1].control = "test"; m.fighters[1].is_bot = false; m.fighters[1].controller = null; m.fighters[1].teleport(Vector2(560, 200))
		RenderingServer.render_loop_enabled = false
		for i in 215: f.feed(0, 0, 0); await get_tree().physics_frame
		for i in plan[k][0]: f.feed(1 if k == "run" else 0, 0, 0); await get_tree().physics_frame
		if k == "run": m.fighters[1].teleport(Vector2(-560, 200))
		var n := 0
		for i in 10 * plan[k][1]:
			var q: Array = plan[k][2].call(i); f.feed(q[0], q[1], int(q[2])); await get_tree().physics_frame
			if i % plan[k][1] == 0:
				RenderingServer.render_loop_enabled = true; await get_tree().process_frame; await RenderingServer.frame_post_draw; RenderingServer.render_loop_enabled = false; var img := get_viewport().get_texture().get_image(); var p := get_viewport().get_screen_transform() * get_viewport().get_canvas_transform() * f.center(); var z: float = (get_viewport().get_screen_transform() * get_viewport().get_canvas_transform()).get_scale().x
				var ww := 130.0 * z; var r := Rect2i(clampi(int(p.x - ww), 0, img.get_width() - int(ww * 2)), clampi(int(p.y - ww * 1.15), 0, img.get_height() - int(ww * 2.2)), int(ww * 2), int(ww * 2.2)); var c := img.get_region(r); c.resize(w, 230, Image.INTERPOLATE_LANCZOS); c.convert(Image.FORMAT_RGB8); sheet.blit_rect(c, Rect2i(0, 0, w, 230), Vector2i(n * w, row * 230)); n += 1
		row += 1
	sheet.save_png("user://moves.png"); print("media done"); get_tree().quit()
