extends Node
## Entry point. Routes between screens and battles; starts the dedicated server when run with "-- --server".

var match_node: Match
var view: MatchView
var hud: Hud
var touch: TouchControls
var pause_btn: Button
var screen: Control
var screen_name := ""
var screens: Screens
var online: OnlineScreen
var cur_cfg := {}
var locals := []           # [[fighter idx, device]]
var paused := false
var is_online := false
var net_edges := 0
var net_prev := 0
var net_acc := 0
var auto_t := 0.0
var update_checked := false
@onready var world: Node2D = $World
@onready var ui: CanvasLayer = $UiLayer
@onready var top: CanvasLayer = $TopLayer

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; world.process_mode = PROCESS_MODE_PAUSABLE
	if OS.get_cmdline_user_args().has("--server"):
		var s = load("res://core/game_server.gd").new(); s.name = "Server"; add_child(s); return
	screens = Screens.new(self); online = OnlineScreen.new(self)
	Net.message.connect(online.on_message); Net.status.connect(online.on_status); Net.snapshot.connect(func(b): if is_online and match_node: match_node.push_snapshot(b))
	go("menu"); print("sm: menu ready")
	if OS.has_feature("web"): JavaScriptBridge.eval("window.dispatchEvent(new Event('sm-ready'))", true)
	var a := OS.get_cmdline_user_args()
	if a.has("--shots"): add_child(load("res://tests/shots.gd").new())
	elif a.has("--media"): add_child(load("res://tests/media.gd").new())
	elif a.has("--moves"): add_child(load("res://tests/moves.gd").new())
	elif a.has("--netbot"): add_child(load("res://tests/net_bot.gd").new())
	elif not update_checked: _check_update()

## Asked for by the player: also shows a version that was skipped before.
func check_update_now() -> void:
	var r: Dictionary = await Api.check_update()
	if not r.is_empty(): dialog(screens.update_dialog(r))
	elif Api.last_check_ok: toast(Tr.t("You have the newest version."), UiKit.GREEN)
	else: toast(Tr.t("no_connection"), UiKit.RED)

func _check_update() -> void:
	Updater.clean(true)
	update_checked = true
	var r: Dictionary = await Api.check_update()
	if not r.is_empty() and int(r.version_code) != int(Save.d.get("skip_update", 0)):
		print("sm: update offered ", r.version)
		if screen_name == "menu" and dlg == null: dialog(screens.update_dialog(r))
		else: waiting_update = r
	if Api.configured():
		var c: Dictionary = await Api.call_api("GET", "/config")
		if c.ok and str(c.data.get("announcement", "")) != "": toast(str(c.data.announcement))

# screens --------------------------------------------------------------
func go(n: String, arg = null) -> void:
	close_dialog()
	if n in ["menu"]: _demo()
	screen_name = n
	if screen: screen.queue_free()
	screen = Control.new(); screen.set_anchors_preset(Control.PRESET_FULL_RECT); ui.add_child(screen)
	if n != "menu":
		var bg := ColorRect.new(); bg.color = Color(UiKit.BG, 1.0 if n != "results" else .84); bg.set_anchors_preset(Control.PRESET_FULL_RECT); screen.add_child(bg)
	var m := MarginContainer.new(); m.set_anchors_preset(Control.PRESET_FULL_RECT)
	var s := safe(); m.add_theme_constant_override("margin_left", 40 + int(s.x)); m.add_theme_constant_override("margin_right", 40 + int(s.x)); m.add_theme_constant_override("margin_top", 28); m.add_theme_constant_override("margin_bottom", 28)
	screen.add_child(m)
	if n == "online": online.build(m)
	else:
		if n != "results" or not is_online: pass
		screens.build(n, m, arg)
	_focus_first(screen)
	if n == "menu" and not waiting_update.is_empty(): _offer_waiting.call_deferred()

func _focus_first(n: Node) -> void:
	if App.is_touch() and Input.get_connected_joypads().is_empty(): return
	await get_tree().process_frame
	if not is_instance_valid(n): return
	for b in n.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and b.focus_mode != Control.FOCUS_NONE: b.grab_focus(); return

func safe() -> Vector2:
	if not OS.has_feature("mobile"): return Vector2.ZERO
	var r := DisplayServer.get_display_safe_area(); var w := DisplayServer.window_get_size(); var k := get_viewport().get_visible_rect().size.x / maxf(1, w.x)
	return Vector2(clampf(maxf(r.position.x, w.x - r.end.x) * k, 0, 120), 0)

var dlg: Control
var waiting_update := {}
func dialog(content: Control) -> void:
	close_dialog()
	dlg = Control.new(); dlg.set_anchors_preset(Control.PRESET_FULL_RECT); top.add_child(dlg)
	var bg := ColorRect.new(); bg.color = Color(0, 0, 0, .72); bg.set_anchors_preset(Control.PRESET_FULL_RECT); dlg.add_child(bg)
	var c := CenterContainer.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); dlg.add_child(c)
	var p := UiKit.panel(UiKit.PANEL, 30); c.add_child(p); p.add_child(content); _focus_first(dlg)
func close_dialog() -> void:
	if dlg: dlg.queue_free(); dlg = null
	if not waiting_update.is_empty() and screen_name == "menu": _offer_waiting.call_deferred()

## An update that was found while the tutorial or a battle was on the screen.
func _offer_waiting() -> void:
	if waiting_update.is_empty() or dlg or screen_name != "menu": return
	var r := waiting_update; waiting_update = {}; dialog(screens.update_dialog(r))

func toast(s: String, col := UiKit.ACC) -> void:
	var p := UiKit.panel(UiKit.PANEL2, 14); p.add_child(UiKit.label(s, 24, col)); top.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); p.position.y = 26; p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var tw := create_tween(); tw.tween_interval(2.6); tw.tween_property(p, "modulate:a", 0.0, .4); tw.tween_callback(p.queue_free)

# battles --------------------------------------------------------------
func _clear_match() -> void:
	get_tree().paused = false; paused = false; Engine.time_scale = 1.0
	if view: view.queue_free(); view = null
	if match_node: match_node.queue_free(); match_node = null
	for n in [hud, touch, pause_btn]: if n: n.queue_free()
	hud = null; touch = null; pause_btn = null

func _demo() -> void:
	if view and view.demo: return
	_clear_match(); is_online = false
	Sfx.music("menu")
	var r := RandomNumberGenerator.new(); r.randomize()
	var fs := []; var ws := WeaponDB.ids()
	for i in 3:
		var c := CosmeticDB.random(r); c.color = [0, 1, 2][i]
		fs.append({"name": "", "team": i, "control": "bot", "skill": .6, "hp": 220, "cosmetics": Save.d.cos if i == 0 else c, "loadout": [ws[r.randi() % ws.size()], ws[r.randi() % ws.size()]]})
	var ids := ArenaDB.open_ids(99)
	_spawn_match({"mode": "versus", "arena": ids[r.randi() % ids.size()], "rounds": 99, "fighters": fs}, Match.Role.LOCAL, true)

func _spawn_match(cfg: Dictionary, role: int, demo := false) -> void:
	match_node = Match.new(); world.add_child(match_node); match_node.setup(cfg, role)
	view = MatchView.new(); world.add_child(view); view.setup(match_node, demo)

## cfg as for Match; locals = [[fighter index, device], ...]
func start_battle(cfg: Dictionary, loc: Array, role: int = Match.Role.LOCAL) -> void:
	close_dialog(); _clear_match(); cur_cfg = cfg; locals = loc; is_online = role == Match.Role.CLIENT
	if screen: screen.queue_free(); screen = null
	screen_name = "battle"
	_spawn_match(cfg, role); print("sm: battle ", cfg.get("mode"), " ", cfg.get("arena"))
	Sfx.music("boss" if cfg.get("mode") == "boss" else "battle2" if cfg.get("mode") == "endless" else "battle%d" % (1 + absi(hash(cfg.arena)) % 3))
	hud = Hud.new(); hud.m = match_node; hud.online = is_online; hud.insets = safe(); $HudLayer.add_child(hud)
	view.banner.connect(hud.banner)
	if locals.size() == 1: view.focus_idx = locals[0][0]
	if App.is_touch():
		touch = TouchControls.new(); $HudLayer.add_child(touch)
	pause_btn = UiKit.button("II", toggle_pause, "ghost", 22); pause_btn.focus_mode = Control.FOCUS_NONE; pause_btn.custom_minimum_size = Vector2(64, 56); $HudLayer.add_child(pause_btn)
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT); pause_btn.offset_left = -96 - safe().x; pause_btn.offset_right = -32 - safe().x; pause_btn.offset_top = 98; pause_btn.offset_bottom = 154
	if not is_online:
		match_node.match_over.connect(_on_over)
		match_node.secret_found.connect(func(w): if Save.find_secret(w): toast(Tr.t("Secret weapon found: %s") % WeaponDB.ALL[w].name, Color("ff8fd0")))

func _on_over(r: Dictionary) -> void:
	var gain := {}; var me := {}
	r["kind"] = "challenge" if cur_cfg.has("challenge") else str(cur_cfg.get("kind", r.mode)); r["goal"] = int(cur_cfg.get("goal", 0))
	if cur_cfg.has("challenge"): r["challenge"] = cur_cfg.challenge
	if locals.size():
		for p in r.players: if p.idx == locals[0][0]: me = p
	if not me.is_empty(): gain = Save.after_match(r, me)
	go("results", {"r": r, "me": me, "gain": gain})

func toggle_pause() -> void:
	if match_node == null or screen_name != "battle": return
	paused = not paused
	if paused: print("sm: paused")
	if not is_online: get_tree().paused = paused
	if touch: touch.release_all(); touch.visible = not paused
	if paused: dialog(screens.pause_menu(match_node, is_online))
	else: close_dialog()

func leave_battle() -> void:
	if is_online: Net.send({"t": "leave"}); _clear_match(); is_online = false; go("online")
	else: App.tournament = {}; go("menu")

func _physics_process(dt: float) -> void:
	if match_node == null or screen_name != "battle" or paused:
		if is_online and paused: Net.send_input(0, 0, 0, 0)
		return
	for l in locals:
		var i := LocalInput.read(l[1], touch)
		var f := match_node.fighter_by(l[0])
		if f == null: continue
		if touch: touch.fighter = f
		if l[1] in ["touch", "auto"] and Save.d.settings.ctl_layout != "two" and Save.d.settings.autofire or l.size() > 2: _auto(f, i, dt)
		if is_online:
			net_edges |= i[2] & ~net_prev; net_prev = i[2]; net_acc += 1
			if net_acc >= 2: net_acc = 0; Net.send_input(i[0], i[1], i[2], net_edges); net_edges = 0
		elif match_node.state == "fight": f.feed(i[0], i[1], i[2])

func _auto(f: Fighter, i: Array, dt: float) -> void:
	auto_t -= dt
	var e := match_node.nearest_enemy(f)
	if e and auto_t <= 0 and not (i[2] & Fighter.BLOCK):
		var w := WeaponDB.get_w(f.weapon)
		if e.center().distance_to(f.center()) < (620.0 if w.has("proj") else float(w.reach) + 78.0): i[2] |= Fighter.ATTACK; auto_t = .12

# app lifecycle ----------------------------------------------------------
func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_START): _back()

func _back() -> void:
	if screens == null: return
	if screen_name == "battle": toggle_pause()
	elif dlg: close_dialog()
	elif screen_name == "menu": dialog(screens.quit_dialog())
	elif screen_name == "online": online.back()
	elif screen_name == "results" and is_online: online.after_results()
	else: Sfx.play("back"); go("menu" if not screen_name in ["setup", "boss", "cup", "local", "challenges"] else "modes")

func _notification(w: int) -> void:
	match w:
		NOTIFICATION_WM_GO_BACK_REQUEST: _back()
		NOTIFICATION_WM_CLOSE_REQUEST: get_tree().quit()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if screen_name == "battle" and not paused and not is_online and OS.has_feature("mobile"): toggle_pause()
			if w == NOTIFICATION_APPLICATION_PAUSED: AudioServer.set_bus_mute(0, true)
		NOTIFICATION_APPLICATION_RESUMED: AudioServer.set_bus_mute(0, false)
