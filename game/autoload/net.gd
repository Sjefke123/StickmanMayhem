extends Node
## WebSocket connection to the authoritative game server. JSON for control messages, binary for snapshots and input.

signal message(m: Dictionary)
signal snapshot(b: PackedByteArray)
signal status(s: String)        # connecting, online, reconnecting, offline

var ws: WebSocketPeer
var state := "offline"
var want := false
var resume := ""
var my_idx := -1
var retry_t := 0.0
var retries := 0
var ping := 0
var _ping_t := 0.0
var _opened := false

func _ready() -> void: process_mode = PROCESS_MODE_ALWAYS

func open() -> void:
	want = true; retries = 0; _dial()

func _dial() -> void:
	ws = WebSocketPeer.new(); ws.inbound_buffer_size = 1 << 19; ws.max_queued_packets = 4096
	_opened = false
	_status("connecting" if resume == "" else "reconnecting")
	if ws.connect_to_url(Api.ws_url()) != OK: _lost()

func close() -> void:
	want = false; resume = ""
	if ws: ws.close(1000, "bye")
	ws = null
	_status("offline")

func _status(s: String) -> void:
	if s != state: state = s; status.emit(s)

func send(m: Dictionary) -> void:
	if ws and ws.get_ready_state() == WebSocketPeer.STATE_OPEN: ws.send_text(JSON.stringify(m))

func send_input(x: float, y: float, held: int, edges: int) -> void:
	if ws and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		var b := PackedByteArray([2, 0, 0, held, edges]); b.encode_s8(1, int(x * 127)); b.encode_s8(2, int(y * 127)); ws.send(b)

func _lost() -> void:
	ws = null
	if not want: _status("offline"); return
	retries += 1
	if retries > (12 if resume != "" else 2): want = false; resume = ""; _status("offline"); return
	retry_t = minf(0.6 * retries, 3.0); _status("reconnecting" if resume != "" else "connecting")

func _process(dt: float) -> void:
	if ws == null:
		if want:
			retry_t -= dt
			if retry_t <= 0.0: _dial()
		return
	ws.poll()
	var st := ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _opened:
			_opened = true
			send({"t": "hello", "token": Save.d.token, "name": Save.d.name, "cos": Save.d.cos, "loadout": Save.d.loadout, "resume": resume, "v": App.VERSION_CODE})
		_ping_t -= dt
		if _ping_t <= 0.0: _ping_t = 2.0; send({"t": "ping", "c": Time.get_ticks_msec()})
		while ws and ws.get_available_packet_count() > 0:
			var p := ws.get_packet()
			if ws.was_string_packet():
				var m = JSON.parse_string(p.get_string_from_utf8())
				if m is Dictionary: _handle(m)
			elif p.size() > 0 and p[0] == 1: snapshot.emit(p)
	elif st == WebSocketPeer.STATE_CLOSED: _lost()

func _handle(m: Dictionary) -> void:
	match m.get("t", ""):
		"welcome": resume = m.resume; retries = 0; _status("online")
		"pong": ping = Time.get_ticks_msec() - int(m.c); return
		"start": my_idx = int(m.you)
	message.emit(m)
