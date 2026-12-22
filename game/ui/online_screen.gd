class_name OnlineScreen
extends RefCounted
## Account, matchmaking queue, private rooms and friends.

var main: Node
var T := Tr
var root: Control
var room := {}
var queue := {}
var mode := 0
var my_id := ""
var friends := []
var pending_join := ""
var last_err := ""
const MODES := ["1v1", "2v2", "ffa"]

func _init(m: Node) -> void: main = m

func build(r: Control) -> void:
	root = r
	if Api.configured() and Net.state == "offline": Net.open()
	_draw()
	if Api.signed_in(): _load_friends()

func _draw() -> void:
	if not is_instance_valid(root) or main.screen_name != "online": return
	UiKit.clear(root); var v := UiKit.vbox(16); root.add_child(v)
	var h := UiKit.hbox(20); v.add_child(h); h.add_child(UiKit.button("‹ " + T.t("Back"), back, "ghost", 24)); h.add_child(UiKit.label(T.t("Online"), 46, UiKit.TXT, true)); h.add_child(UiKit.spacer())
	var sc: Color = {"online": UiKit.GREEN, "offline": UiKit.RED}.get(Net.state, UiKit.ACC); h.add_child(UiKit.label("● " + T.t({"connecting": "Connecting...", "reconnecting": "Reconnecting..."}.get(Net.state, Net.state)), 22, sc))
	if not Api.configured(): v.add_child(UiKit.wrap(T.t("no_server"), 28, UiKit.TXT)); v.add_child(UiKit.button(T.t("Settings"), main.go.bind("settings"), "primary")); return
	if Net.state == "offline":
		v.add_child(UiKit.wrap(T.t("no_connection"), 28, UiKit.TXT)); v.add_child(UiKit.button("↻", func(): Net.open(); _draw(), "primary")); 
	if last_err != "": v.add_child(UiKit.label(last_err, 22, UiKit.RED))
	if not room.is_empty(): _room(v); return
	if not queue.is_empty():
		v.add_child(UiKit.spacer()); var l := UiKit.label(T.t("Searching for players: %d in queue") % int(queue.get("n", 1)), 38, UiKit.ACC, true); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
		var b := UiKit.button(T.t("Cancel"), func(): Net.send({"t": "unqueue"}); queue = {}; _draw(), "danger"); b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(b); v.add_child(UiKit.spacer()); return
	var c := UiKit.hbox(26); c.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(c); var a := UiKit.vbox(16); a.custom_minimum_size.x = 640; c.add_child(a); var on := Net.state == "online"
	var p := UiKit.panel(); a.add_child(p); var q := UiKit.vbox(12); p.add_child(q); q.add_child(UiKit.label(T.t("Quick match"), 32, UiKit.ACC, true)); q.add_child(UiKit.cycler(["1 v 1", "2 v 2", T.t("Free-for-all") + " (4)"], mode, func(i): mode = i, 330))
	var b1 := UiKit.button(T.t("Play"), func(): Net.send({"t": "queue", "mode": MODES[mode]}); queue = {"n": 1}; last_err = ""; _draw(), "primary", 32); b1.disabled = not on; q.add_child(b1)
	p = UiKit.panel(); a.add_child(p); q = UiKit.vbox(12); p.add_child(q); var b2 := UiKit.button(T.t("Create room"), func(): last_err = ""; Net.send({"t": "create"}), "cyan", 28); b2.disabled = not on; q.add_child(b2)
	var jh := UiKit.hbox(12); q.add_child(jh); var ce := UiKit.edit(T.t("Room code"), "", false, 260); ce.max_length = 5; jh.add_child(ce); var b3 := UiKit.button(T.t("Join room"), func(): join(ce.text), "normal", 26); b3.disabled = not on; jh.add_child(b3)
	var r := UiKit.panel(); r.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.add_child(r); q = UiKit.vbox(12); r.add_child(q)
	if not Api.signed_in(): _login(q)
	else:
		var ah := UiKit.hbox(); q.add_child(ah); ah.add_child(UiKit.label(T.t("Signed in as %s") % Save.d.user, 24)); ah.add_child(UiKit.spacer()); ah.add_child(UiKit.button(T.t("Sign out"), func(): await Api.sign_out(); Net.close(); main.go("online"), "ghost", 20)); q.add_child(UiKit.label(T.t("Friends"), 30, UiKit.ACC, true))
		var fh := UiKit.hbox(10); q.add_child(fh); var fe := UiKit.edit(T.t("Username")); fh.add_child(fe); fh.add_child(UiKit.button(T.t("Add friend"), func(): var x := await Api.call_api("POST", "/friends", {"username": fe.text.strip_edges()}); main.toast(T.t("Request sent") if x.ok else x.error, UiKit.GREEN if x.ok else UiKit.RED); _load_friends(), "normal", 22))
		var l := UiKit.vbox(8); q.add_child(UiKit.scroll(l))
		for f in friends:
			var fr := UiKit.hbox(10); l.add_child(fr); fr.add_child(UiKit.label(f.username, 23)); var s: String = {"incoming": "wants to be friends", "outgoing": "waiting"}.get(f.status, "in a room" if f.get("room") else ("online" if f.online else "offline")); fr.add_child(UiKit.label(T.t(s), 18, UiKit.GREEN if f.online else UiKit.DIM)); fr.add_child(UiKit.spacer())
			if f.status == "incoming": fr.add_child(UiKit.button(T.t("Accept"), func(): await Api.call_api("POST", "/friends/accept", {"username": f.username}); _load_friends(), "primary", 20))
			elif f.get("room"): fr.add_child(UiKit.button(T.t("Join"), join.bind(f.room), "cyan", 20))
			fr.add_child(UiKit.button("✕", func(): await Api.call_api("DELETE", "/friends/" + str(f.username).uri_encode()); _load_friends(), "ghost", 20))

func _login(q: Control) -> void:
	q.add_child(UiKit.label(T.t("Playing as guest") + ": " + Save.d.name, 25)); q.add_child(UiKit.wrap(T.t("Sign in to keep progress on every device and enter the leaderboard."), 20)); var u := UiKit.edit(T.t("Username")); u.max_length = 16; q.add_child(u); var p := UiKit.edit(T.t("Password (8+ characters)"), "", true); q.add_child(p); var h := UiKit.hbox(12); q.add_child(h)
	for k in [["Sign in", false, "primary"], ["Create account", true, "normal"]]:
		h.add_child(UiKit.button(T.t(k[0]), func():
			var r := await Api.sign_in(u.text.strip_edges(), p.text, k[1])
			if r.ok: Net.close(); main.go("online")
			else: main.toast(r.error, UiKit.RED), k[2], 24))

func _load_friends() -> void:
	var r := await Api.call_api("GET", "/friends"); if r.ok: friends = r.data.friends; _draw()

func join(code: String) -> void: last_err = ""; Net.send({"t": "join", "code": code.strip_edges().to_upper()})

func _room(v: Control) -> void:
	var host: bool = room.host == my_id; var c := UiKit.hbox(26); c.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(c); var a := UiKit.vbox(14); a.custom_minimum_size.x = 620; c.add_child(a)
	if room.private: a.add_child(UiKit.label(T.t("Share this code with your friends"), 22, UiKit.DIM)); var h := UiKit.hbox(18); a.add_child(h); h.add_child(UiKit.label(room.code, 84, UiKit.ACC, true)); h.add_child(UiKit.button(T.t("Copy"), func(): DisplayServer.clipboard_set(room.code), "normal", 22))
	if room.private:
		var ids := ArenaDB.ids(); var names := [T.t("Random")] + ids.map(func(x): return ArenaDB.ALL[x].name)
		if host:
			a.add_child(UiKit.cycler(names, 0 if room.arena == "" else ids.find(room.arena) + 1, func(i): Net.send({"t": "config", "arena": "" if i == 0 else ids[i - 1]}), 380)); a.add_child(UiKit.cycler([T.t("Free-for-all"), T.t("Teams")], 1 if room.teams else 0, func(i): Net.send({"t": "config", "teams": i == 1}), 380)); var bh := UiKit.hbox(10); a.add_child(bh); bh.add_child(UiKit.button(T.t("Add bot"), func(): Net.send({"t": "bots", "d": 1}), "normal", 22)); bh.add_child(UiKit.button(T.t("Remove bot"), func(): Net.send({"t": "bots", "d": -1}), "normal", 22))
		else: a.add_child(UiKit.label(names[0 if room.arena == "" else ids.find(room.arena) + 1], 26))
	a.add_child(UiKit.spacer())
	if host: var b := UiKit.button(T.t("Start"), func(): Net.send({"t": "start"}), "primary", 40); b.disabled = room.players.size() < 2; a.add_child(b)
	else: a.add_child(UiKit.label(T.t("Waiting for the host to start"), 26, UiKit.CYAN))
	a.add_child(UiKit.button(T.t("Leave room"), func(): Net.send({"t": "leave"}); room = {}; _draw(), "ghost", 24))
	var g := UiKit.grid(2, 14); g.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.add_child(g)
	for p in room.players:
		var pn := UiKit.panel(); pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pn.size_flags_vertical = Control.SIZE_EXPAND_FILL; g.add_child(pn); var q := UiKit.vbox(4); pn.add_child(q); var pr := Preview.new(); pr.cos = CosmeticDB.sanitize(p.cos); pr.weapon = p.weapon; pr.scale_f = 1.2; pr.size_flags_vertical = Control.SIZE_EXPAND_FILL; q.add_child(pr); q.add_child(UiKit.label(p.name + ("  BOT" if p.bot else ("  ★" if p.id == room.host else "")), 24, UiKit.TXT if p.on else UiKit.DIM))

func back() -> void:
	if not queue.is_empty(): Net.send({"t": "unqueue"}); queue = {}
	if not room.is_empty(): Net.send({"t": "leave"}); room = {}
	Net.close(); last_err = ""; main.go("menu")

func after_results() -> void: main._clear_match(); main.is_online = false; main.go("online")

func on_status(s: String) -> void:
	if s == "offline":
		room = {}; queue = {}
		if main.is_online: main.toast(T.t("Connection lost"), UiKit.RED); main._clear_match(); main.is_online = false; main.go("online"); return
	elif s == "reconnecting" and main.is_online: main.toast(T.t("Reconnecting..."))
	_draw()

func on_message(m: Dictionary) -> void:
	match m.t:
		"welcome": my_id = m.id; _draw()
		"queue": queue = m; _draw()
		"room": room = m; queue = {}; last_err = ""; _draw()
		"left": room = {}; _draw()
		"error":
			last_err = T.t(m.msg); queue = {}
			if main.screen_name == "online": _draw()
			else: main.toast(last_err, UiKit.RED)
		"start":
			main.start_battle(m.cfg, [[int(m.you), "auto"]], Match.Role.CLIENT)
		"end":
			var me := {}; for p in m.result.players: if int(p.idx) == Net.my_idx: me = p
			if me.is_empty(): return
			var gain := Save.after_match(m.result, me, true); main.go("results", {"r": m.result, "me": me, "gain": gain, "online": true})
