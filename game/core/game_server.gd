extends Node
## Dedicated server: runs every online battle. Clients only send button presses; positions, hits and damage
## are decided here. Start with:  StickmanMayhem --headless -- --server
## Environment: SM_GAME_PORT (9080), SM_BACKEND (http://127.0.0.1:8080), SM_INTERNAL_KEY, SM_MAX_ROOMS (24)

const GRACE := 30.0
const HELLO_TIMEOUT := 8.0
var tcp := TCPServer.new()
var peers := {}        # id -> Client
var by_resume := {}
var rooms := {}        # code -> Room
var queues := {"1v1": [], "2v2": [], "ffa": [], "ranked": []}
const NEED := {"1v1": 2, "2v2": 4, "ffa": 4, "ranked": 2}
var backend := ""
var key := ""
var max_rooms := 24
var next_id := 1
var tick := 0
var maintenance := false
var crypto := Crypto.new()

class Client:
	var id := ""; var ws: WebSocketPeer; var resume := ""; var name := "Guest"; var user := ""; var cos := {}; var loadout := ["sword", "bow"]
	var ready := false; var room := ""; var gone := 0.0; var born := 0.0; var msgs := 0; var x := 0.0; var y := 0.0; var held := 0; var edges := 0; var idx := -1; var busy := false; var q := ""; var elo := 1000; var since := 0

class Room:
	var code := ""; var priv := true; var host := ""; var members: Array = []; var bots := 0; var arena := ""; var teams := false; var mode := "ffa"
	var roster := []             # [account, fighter index] at the start: whoever leaves early still gets the loss
	var vp: SubViewport; var m: Match; var cfg := {}; var ended := 0.0

func _ready() -> void:
	backend = OS.get_environment("SM_BACKEND"); key = OS.get_environment("SM_INTERNAL_KEY")
	if OS.get_environment("SM_MAX_ROOMS") != "": max_rooms = int(OS.get_environment("SM_MAX_ROOMS"))
	var port := int(OS.get_environment("SM_GAME_PORT")) if OS.get_environment("SM_GAME_PORT") != "" else 9080
	var bind := OS.get_environment("SM_BIND") if OS.get_environment("SM_BIND") != "" else "127.0.0.1"
	Engine.max_fps = 60
	if tcp.listen(port, bind) != OK: printerr("Cannot listen on ", bind, ":", port); get_tree().quit(1); return
	print("Stickman Mayhem server on ", bind, ":", port)

func _rand_code() -> String:
	var a := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"; var c := ""
	for b in crypto.generate_random_bytes(5): c += a[b % a.length()]
	return c if not rooms.has(c) else _rand_code()

func tell(c: Client, m: Dictionary) -> void:
	if c.ws and c.ws.get_ready_state() == WebSocketPeer.STATE_OPEN: c.ws.send_text(JSON.stringify(m))
func err(c: Client, s: String) -> void: tell(c, {"t": "error", "msg": s})

func _process(dt: float) -> void:
	while tcp.is_connection_available():
		var s := tcp.take_connection(); s.set_no_delay(true)
		var c := Client.new(); c.ws = WebSocketPeer.new(); c.ws.inbound_buffer_size = 1 << 14; c.ws.outbound_buffer_size = 1 << 19; c.ws.max_queued_packets = 2048
		if c.ws.accept_stream(s) != OK: continue
		c.id = str(next_id); next_id += 1; peers[c.id] = c
	for id in peers.keys():
		var c: Client = peers[id]
		if c.ws == null:
			c.gone += dt
			if c.gone > GRACE or c.room == "": _drop(c)
			continue
		c.ws.poll(); c.born += dt; c.msgs = maxi(0, c.msgs - 2)
		var st := c.ws.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN:
			while c.ws and c.ws.get_available_packet_count() > 0:
				var p := c.ws.get_packet(); c.msgs += 1
				if c.msgs > 240: c.ws.close(1008, "rate"); break
				if c.ws.was_string_packet():
					if p.size() > 4096: continue
					var m = JSON.parse_string(p.get_string_from_utf8())
					if m is Dictionary: _msg(c, m)
				elif p.size() == 5 and p[0] == 2: c.x = p.decode_s8(1) / 127.0; c.y = p.decode_s8(2) / 127.0; c.edges |= p[4] & 255; c.held = p[3] & 255
			if not c.ready and c.born > HELLO_TIMEOUT and not c.busy: c.ws.close(1008, "hello")
		elif st == WebSocketPeer.STATE_CLOSED:
			c.ws = null; c.gone = 0.0; c.held = 0; c.x = 0; _unqueue(c)
			if c.room != "" and rooms.has(c.room):
				var r: Room = rooms[c.room]
				if r.m == null: _leave(c)
				else: _send_room(r)
	for q in queues: _match_queue(q)

func _physics_process(_dt: float) -> void:
	tick += 1
	for code in rooms.keys():
		var r: Room = rooms[code]
		if r.m == null: continue
		for id in r.members:
			var c: Client = peers.get(id); if c == null: continue
			var f := r.m.fighter_by(c.idx)
			if f and r.m.state == "fight":
				f.feed(c.x, c.y, c.held); f.edges |= c.edges
			c.edges = 0
		if tick % 3 == 0:
			var s := r.m.snapshot()
			for id in r.members:
				var c: Client = peers.get(id)
				if c and c.ws and c.ws.get_ready_state() == WebSocketPeer.STATE_OPEN and c.ws.get_current_outbound_buffered_amount() < 100000: c.ws.send(s)
	if tick % 300 == 0: _presence()

func _drop(c: Client) -> void:
	_unqueue(c); if c.room != "": _leave(c)
	by_resume.erase(c.resume); peers.erase(c.id)

func _clean_name(s: String) -> String:
	var o := ""
	for ch in s.strip_edges().left(16): if ch.unicode_at(0) >= 32 and not ch in "<>&\"": o += ch
	return o if o.length() >= 2 else "Guest"

func _msg(c: Client, m: Dictionary) -> void:
	var t := str(m.get("t", ""))
	if t == "ping": tell(c, {"t": "pong", "c": m.get("c", 0)}); return
	if t == "hello": _hello(c, m); return
	if not c.ready: return
	if maintenance and t in ["queue", "create"]: err(c, "Online battles are paused for maintenance. Try again later."); return
	match t:
		"queue":
			var q := str(m.get("mode", ""))
			if not queues.has(q) or c.room != "": return
			if q == "ranked" and c.user == "": err(c, "Sign in to play ranked"); return
			_unqueue(c); queues[q].append(c.id); c.q = q; c.since = Time.get_ticks_msec(); _queue_info(q)
		"unqueue": _unqueue(c)
		"create":
			if c.room != "": _leave(c)
			if rooms.size() >= max_rooms: err(c, "The server is full. Try again in a few minutes."); return
			var r := Room.new(); r.code = _rand_code(); r.host = c.id; r.members = [c.id]; rooms[r.code] = r; c.room = r.code; _unqueue(c); _send_room(r)
		"join":
			var code := str(m.get("code", "")).to_upper(); var r: Room = rooms.get(code)
			if r == null: err(c, "Room not found. Check the code."); return
			if r.m: err(c, "That battle has already started."); return
			if r.members.size() + r.bots >= 4: err(c, "That room is full."); return
			if c.room != "": _leave(c)
			_unqueue(c); r.members.append(c.id); c.room = code; _send_room(r)
		"leave": if c.room != "": _leave(c); tell(c, {"t": "left"})
		"config", "bots", "start":
			var r: Room = rooms.get(c.room)
			if r == null or r.host != c.id or r.m: return
			if t == "bots": r.bots = clampi(r.bots + (1 if int(m.get("d", 1)) > 0 else -1), 0, 4 - r.members.size()); _send_room(r)
			elif t == "config":
				if m.has("arena"): r.arena = str(m.arena) if ArenaDB.ALL.has(str(m.arena)) else ""
				if m.has("teams"): r.teams = bool(m.teams)
				_send_room(r)
			elif r.members.size() + r.bots >= 2: _start(r)

func _hello(c: Client, m: Dictionary) -> void:
	if c.ready or c.busy: return
	c.busy = true
	var res := str(m.get("resume", ""))
	if res != "" and by_resume.has(res):
		var old: Client = by_resume[res]
		if old != c:
			if old.ws: old.ws.close(4000, "replaced")
			old.ws = c.ws; old.gone = 0.0; peers.erase(c.id); c.ws = null
			tell(old, {"t": "welcome", "id": old.id, "resume": old.resume})
			if rooms.has(old.room):
				var r: Room = rooms[old.room]
				if r.m: tell(old, {"t": "start", "you": old.idx, "cfg": _live_cfg(r)})
				else: _send_room(r)
			return
	c.name = _clean_name(str(m.get("name", "Guest"))); c.cos = CosmeticDB.sanitize(m.get("cos", {}))
	var lo := []; if m.get("loadout") is Array: for w in m.loadout: if WeaponDB.ALL.has(str(w)) and lo.size() < 2: lo.append(str(w))
	if lo.size(): c.loadout = lo
	var tok := str(m.get("token", ""))
	if tok != "" and backend != "":
		var r := await _backend("/internal/verify", {"token": tok})
		if r.get("username"):
			c.user = r.username; c.name = r.username; c.elo = int(r.get("elo", 1000))
			_only_owned(c, r)
	if c.user == "": _only_owned(c, {})
	if c.user == "": c.name = ("~" + c.name).left(16)     # guests are marked, so nobody can pose as an account
	c.resume = crypto.generate_random_bytes(16).hex_encode(); by_resume[c.resume] = c; c.ready = true; c.busy = false
	tell(c, {"t": "welcome", "id": c.id, "resume": c.resume})

## Nobody brings what they cannot have: secret weapons and skins need an account whose save holds them,
## and a saved account only brings weapons it has unlocked.
func _only_owned(c: Client, r: Dictionary) -> void:
	var has: Array = r.get("weapons", []); var own: Array = r.get("owned", []); var saved: bool = r.get("saved", false); var lvl := int(r.get("level", 1)); var lo := []
	for i in c.loadout.size():
		var w: String = c.loadout[i]; var d: Dictionary = WeaponDB.ALL[w]
		var fine: bool = has.has(w) if d.has("secret") or saved else true
		if saved and int(d.get("level", 1)) > lvl + 1: fine = false
		lo.append(w if fine or w == "fists" else ["sword", "bow"][i])
	c.loadout = lo
	for s in CosmeticDB.SLOTS:
		if CosmeticDB.SLOTS[s][c.cos[s]].has("need") and not own.has(s + ":" + c.cos[s]): c.cos[s] = CosmeticDB.DEFAULT[s]

func _backend(path: String, body: Dictionary) -> Dictionary:
	if backend == "": return {}
	var h := HTTPRequest.new(); h.timeout = 5; add_child(h)
	if h.request(backend + path, ["Content-Type: application/json", "X-Internal-Key: " + key], HTTPClient.METHOD_POST, JSON.stringify(body)) != OK: h.queue_free(); return {}
	var r: Array = await h.request_completed; h.queue_free()
	var j = JSON.parse_string(r[3].get_string_from_utf8()) if r[1] == 200 else null
	return j if j is Dictionary else {}

func _unqueue(c: Client) -> void:
	if c.q != "": queues[c.q].erase(c.id); var q := c.q; c.q = ""; _queue_info(q)
func _queue_info(q: String) -> void:
	for id in queues[q]: if peers.has(id): tell(peers[id], {"t": "queue", "mode": q, "n": queues[q].size()})

func _match_queue(q: String) -> void:
	if queues[q].size() < NEED[q]: return
	if rooms.size() >= max_rooms: return
	var pick := _pick(q)
	if pick.is_empty(): return
	var r := Room.new(); r.code = _rand_code(); r.priv = false; r.mode = q; r.teams = q == "2v2"
	for id in pick: var c: Client = peers[id]; queues[q].erase(id); c.q = ""; c.room = r.code; r.members.append(id)
	r.host = r.members[0]; rooms[r.code] = r; _start(r); _queue_info(q)

## Who fights whom. Casual takes the longest waiting; ranked looks for a close rating and widens that every second.
## One account can never meet itself.
func _pick(q: String) -> Array:
	var ids: Array = queues[q]; var out := []; var users := {}
	if q == "ranked":
		var now := Time.get_ticks_msec(); var best := []; var bd := 1e9
		for i in ids.size():
			for j in range(i + 1, ids.size()):
				var a: Client = peers[ids[i]]; var b: Client = peers[ids[j]]; var d := absf(a.elo - b.elo)
				if a.user != b.user and d < bd and d <= 120.0 + (now - mini(a.since, b.since)) * 0.03: bd = d; best = [ids[i], ids[j]]
		return best
	for id in ids:
		var c: Client = peers[id]
		if c.user != "" and users.has(c.user): continue
		users[c.user] = 1; out.append(id)
		if out.size() == NEED[q]: return out
	return []

func _send_room(r: Room) -> void:
	var ps := []
	for id in r.members: var c: Client = peers[id]; ps.append({"id": id, "name": c.name, "cos": c.cos, "weapon": c.loadout[0], "bot": false, "on": c.ws != null})
	for i in r.bots: ps.append({"id": "b%d" % i, "name": ["Noodle", "Crank", "Pogo"][i % 3], "cos": {"color": 3 + i, "hat": "cap"}, "weapon": "axe", "bot": true, "on": true})
	for id in r.members: tell(peers[id], {"t": "room", "code": r.code, "private": r.priv, "host": r.host, "arena": r.arena, "teams": r.teams, "players": ps})

func _leave(c: Client) -> void:
	var r: Room = rooms.get(c.room); c.room = ""
	if r == null: return
	r.members.erase(c.id)
	if r.m:
		var f := r.m.fighter_by(c.idx)
		if f and not f.dead and r.m.state == "fight": f.last_hitter = -1; r.m.kill(f)
		elif f: f.max_hp = 1.0; f.hp = minf(f.hp, 1.0)
	if r.members.is_empty(): _close(r); return
	if r.host == c.id: r.host = r.members[0]
	if r.m == null: _send_room(r)

func _close(r: Room) -> void:
	if r.vp: r.vp.queue_free()
	r.m = null; rooms.erase(r.code)

func _start(r: Room) -> void:
	var fs := []; var i := 0; var n := r.members.size() + r.bots; var used := {}
	for id in r.members:
		var c: Client = peers[id]; c.idx = i; c.edges = 0; c.held = 0; var co: Dictionary = c.cos.duplicate()
		while used.has(int(co.color)): co.color = (int(co.color) + 1) % CosmeticDB.COLORS.size()
		used[int(co.color)] = 1; fs.append({"name": c.name, "team": i % 2 if r.teams else i, "control": "remote", "cosmetics": co, "loadout": c.loadout}); i += 1
	for b in r.bots:
		var co := b + 3
		while used.has(co): co = (co + 1) % 12
		used[co] = 1; fs.append({"name": ["Noodle", "Crank", "Pogo"][b % 3], "team": i % 2 if r.teams else i, "control": "bot", "skill": .5, "cosmetics": {"color": co, "hat": "cap"}, "loadout": ["axe", "blaster"]}); i += 1
	var ts := {}; for f in fs: ts[f.team] = 1
	if ts.size() < 2: return
	r.roster = r.members.map(func(id): return [peers[id].user, peers[id].idx])
	var ids := ArenaDB.open_ids(99, false)
	r.cfg = {"mode": "versus", "arena": r.arena if r.arena != "" else ids[randi() % ids.size()], "rounds": 2 if n == 2 else 1, "fighters": fs, "teams": r.teams}
	if r.vp: r.vp.queue_free()
	r.vp = SubViewport.new(); r.vp.world_2d = World2D.new(); r.vp.size = Vector2i(4, 4); r.vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(r.vp)
	r.m = Match.new(); r.vp.add_child(r.m); r.m.setup(r.cfg, Match.Role.SERVER); r.m.quick_drop = true
	r.m.match_over.connect(_over.bind(r))
	for id in r.members: tell(peers[id], {"t": "start", "you": peers[id].idx, "cfg": r.cfg})

func _live_cfg(r: Room) -> Dictionary: return r.cfg

func _over(res: Dictionary, r: Room) -> void:
	var rows := []
	for id in r.members:
		var c: Client = peers.get(id); if c == null: continue
		tell(c, {"t": "end", "result": res})
	for q in r.roster: if q[0] != "": for p in res.players: if p.idx == q[1]: rows.append({"username": q[0], "won": p.won, "kos": p.stats.kos, "damage": p.stats.dmg})
	# battles against bots only do not count for the online ranking
	if rows.size() and r.roster.size() > 1: _report({"mode": r.mode if not r.priv else "room", "arena": res.arena, "players": rows})
	r.vp.queue_free(); r.vp = null; r.m = null
	for id in r.members.duplicate():
		var c: Client = peers.get(id)
		if c == null or c.ws == null: if c: _leave(c)
	if not rooms.has(r.code): return
	if r.priv: _send_room(r)
	else:
		for id in r.members: peers[id].room = ""; tell(peers[id], {"t": "left"})
		rooms.erase(r.code)

func _report(b: Dictionary) -> void:
	var a := await _backend("/internal/result", b)
	if not a.get("elo") is Dictionary: return
	for c in peers.values():
		if c.user != "" and a.elo.has(c.user):
			c.elo = int(a.elo[c.user][0])
			if b.mode == "ranked": tell(c, {"t": "rating", "elo": c.elo, "d": int(a.elo[c.user][1])})

func _presence() -> void:
	if backend == "": return
	var u := {}; var on := 0; var battles := 0
	for c in peers.values(): if c.ws and c.ready: on += 1; if c.user != "": u[c.user] = c.room if rooms.has(c.room) and rooms[c.room].priv and rooms[c.room].m == null else ""
	for r in rooms.values(): if r.m: battles += 1
	var ans := await _backend("/internal/presence", {"users": u, "online": on, "battles": battles, "rooms": rooms.size(), "queued": queues["1v1"].size() + queues["2v2"].size() + queues["ffa"].size() + queues["ranked"].size(), "fps": Engine.get_frames_per_second()})
	if ans.has("ok"): maintenance = bool(ans.get("maintenance", false))
