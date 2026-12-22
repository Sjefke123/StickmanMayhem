extends Node
## Drives a real game client over the network for the end-to-end test.
## godot --headless --path game -- --netbot url=http://127.0.0.1:8080 name=A do=queue|create|join:CODE [drop=1]
var main: Node; var o := {}; var t := 0.0; var brain_t := 0.0; var done := false; var snaps := 0; var dropped := false; var first := -1.0; var moved := 0.0; var last := Vector2.ZERO
func _ready() -> void:
	main = get_parent(); for a in OS.get_cmdline_user_args(): if "=" in a: o[a.split("=")[0]] = a.split("=", true, 1)[1]
	Save.d.settings.server = o.url; Save.d.name = o.get("name", "Bot"); Save.d.tutorial = true; Save.d.token = o.get("token", ""); Api.refresh_base()
	if o.has("loadout"): Save.d.loadout = Array(o.loadout.split(","))
	Net.message.connect(_m); Net.snapshot.connect(func(_b): snaps += 1); main.go("online")
func _m(m: Dictionary) -> void:
	if m.t != "queue": print(o.name, " <- ", JSON.stringify(m).left(150))
	match m.t:
		"welcome":
			var d: String = o.get("do", "queue"); if dropped or m.has("x"): return
			if d == "queue": Net.send({"t": "queue", "mode": o.get("mode", "1v1")})
			elif d == "create": Net.send({"t": "create"})
			elif d.begins_with("join:"): Net.send({"t": "join", "code": d.substr(5)})
		"room": print("ROOM ", m.code, " ", m.players.size()); if m.host == main.online.my_id and m.players.size() == int(o.get("n", "2")) and not done: Net.send({"t": "start"})
		"end": done = true; print(o.name, " RESULT winner=", m.result.winner, " snaps=", snaps, " moved=", int(moved), " screen=", main.screen_name); await get_tree().create_timer(1.0).timeout; print(o.name, " final screen=", main.screen_name); get_tree().quit()
		"start": print("LOADOUTS ", m.cfg.fighters.map(func(f): return f.loadout))
		"error": print(o.name, " ERROR ", m.msg); get_tree().quit(3)
func _physics_process(dt: float) -> void:
	t += dt
	if t > float(o.get("max", "70")): print(o.name, " TIMEOUT screen=", main.screen_name, " net=", Net.state, " snaps=", snaps); get_tree().quit(4)
	if main.match_node == null or not main.is_online: return
	var m: Match = main.match_node; var f := m.fighter_by(Net.my_idx); if f == null: return
	if snaps > 60 and o.has("quit"): print(o.name, " walks out"); main.leave_battle(); set_physics_process(false); await get_tree().create_timer(1.0).timeout; get_tree().quit(); return
	if snaps > 200 and o.has("drop") and not dropped: dropped = true; print(o.name, " dropping connection"); Net.ws.close(4001, "test")
	if f.center().distance_to(last) < 400: moved += f.center().distance_to(last)
	last = f.center(); var e := m.nearest_enemy(f); if e == null: return
	var d := e.center() - f.center(); brain_t += dt; var b := 0
	if fmod(brain_t, .4) < .1 and d.length() < 200: b |= Fighter.ATTACK
	if fmod(brain_t, 1.3) < .1 and d.y < -60: b |= Fighter.JUMP
	Net.send_input(signf(d.x) if absf(d.x) > 60 else 0.0, 0, b, b)
