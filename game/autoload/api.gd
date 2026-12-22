extends Node
## HTTP client for the Stickman Mayhem backend: accounts, cloud saves, leaderboards, friends, releases.

signal auth_changed
var base := ""
var website := ""      # official site; also used for update notices when there is no backend
var built_in := ""
var _save_timer: Timer
var _saving := false
var last_check_ok := false     # the last update check got an answer

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://server_config.json"))
	if j is Dictionary: built_in = str(j.get("api_base", "")); website = str(j.get("website", ""))
	refresh_base()
	_save_timer = Timer.new(); _save_timer.one_shot = true; _save_timer.wait_time = 2.0
	_save_timer.timeout.connect(_push_now); add_child(_save_timer)

func refresh_base() -> void:
	base = built_in
	if str(Save.d.settings.server) != "": base = str(Save.d.settings.server)
	elif base == "" and OS.has_feature("web"):
		var c = JavaScriptBridge.eval("(window.SM_API||'')", true)
		base = str(c) if c else ""
	base = base.strip_edges().trim_suffix("/")

func configured() -> bool: return base.begins_with("http")
func signed_in() -> bool: return Save.d.token != ""
func ws_url() -> String: return base.replace("https://", "wss://").replace("http://", "ws://") + "/ws/game"

## Returns {ok, code, data, error}
func call_api(method: String, path: String, body = null) -> Dictionary:
	if not configured(): return {"ok": false, "code": 0, "data": {}, "error": Tr.t("no_server")}
	var h := HTTPRequest.new(); h.timeout = 10.0; add_child(h)
	var hd := PackedStringArray(["Content-Type: application/json"])
	if signed_in(): hd.append("Authorization: Bearer " + str(Save.d.token))
	var m: int = {"GET": HTTPClient.METHOD_GET, "POST": HTTPClient.METHOD_POST, "PUT": HTTPClient.METHOD_PUT, "DELETE": HTTPClient.METHOD_DELETE}[method]
	if h.request(base + "/api/v1" + path, hd, m, JSON.stringify(body) if body != null else "") != OK:
		h.queue_free(); return {"ok": false, "code": 0, "data": {}, "error": Tr.t("no_connection")}
	var r: Array = await h.request_completed
	h.queue_free()
	var j = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8()) if r[1] != 0 else null
	var data: Dictionary = j if j is Dictionary else {}
	if r[1] == 401 and signed_in() and not path.begins_with("/auth/"): Save.d.token = ""; Save.d.user = ""; auth_changed.emit()
	return {"ok": r[1] >= 200 and r[1] < 300, "code": r[1], "data": data, "error": Tr.t(str(data.get("error", "no_connection")))}

func sign_in(user: String, pw: String, create := false) -> Dictionary:
	var r := await call_api("POST", "/auth/register" if create else "/auth/login", {"username": user, "password": pw})
	if r.ok:
		Save.d.token = r.data.token; Save.d.user = r.data.user.username; Save.d.name = r.data.user.username
		var s := await call_api("GET", "/me/save")
		if s.ok and s.data.get("save") is Dictionary: Save.apply_cloud(s.data.save)
		Save.store(false); _push_now(); auth_changed.emit()
	return r

func sign_out() -> void:
	await call_api("POST", "/auth/logout", {})
	Save.d.token = ""; Save.d.user = ""; Save.store(false); auth_changed.emit()

func push_save() -> void:
	if configured() and signed_in(): _save_timer.start()

func _push_now() -> void:
	if _saving or not signed_in() or not configured(): return
	_saving = true
	await call_api("PUT", "/me/save", {"save": Save.cloud_blob()})
	_saving = false

## Newer release than this build, or {}.
func check_update() -> Dictionary:
	last_check_ok = false
	if not Updater.possible(): return {}
	var plat := "windows" if OS.has_feature("windows") else ("linux" if OS.has_feature("linux") else "android")
	if not configured():
		if website == "": return {}
		var h := HTTPRequest.new(); h.timeout = 8; add_child(h); var got: Array = [0, 0, [], PackedByteArray()]
		if h.request(website + "/data/releases.json") == OK: got = await h.request_completed
		h.queue_free()
		var j = JSON.parse_string(got[3].get_string_from_utf8()) if got[1] == 200 else null
		if j is Dictionary and j.get("releases") is Array:
			last_check_ok = true
			for q in j.releases:
				if q is Dictionary and q.get("platform") == plat and int(q.get("version_code", 0)) > App.VERSION_CODE: return q
		return {}
	var r := await call_api("GET", "/release/latest?platform=" + plat)
	last_check_ok = r.ok
	if r.ok and r.data.get("release") is Dictionary and int(r.data.release.version_code) > App.VERSION_CODE: return r.data.release
	return {}
