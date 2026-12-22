class_name Updater
extends Node
## Updates the game from inside the game: downloads the new version, checks it and hands it to the system.
## Android always asks the player to confirm; nothing is ever installed silently. The version for app stores has the
## feature "store" and leaves updating to the store.

signal changed
enum {IDLE, LOADING, READY, FAILED}
const DIR := "user://update"
var state := IDLE
var part := 0.0            # 0..1 while loading
var error := ""
var rel := {}
var http: HTTPRequest
var file := ""

## Can this build update itself?
static func possible() -> bool: return not OS.has_feature("web") and not OS.has_feature("store") and not OS.has_feature("editor")

## Removes downloads. At the start of the game a newer version stays: Android closes the game when the player allows it
## to install updates, and then nothing has to be downloaded again.
static func clean(keep_newer := false) -> void:
	if not possible(): return
	for f in DirAccess.get_files_at(DIR) if DirAccess.dir_exists_absolute(DIR) else PackedStringArray():
		if not keep_newer or int(f.get_basename().get_slice("-", 1)) <= App.VERSION_CODE: DirAccess.remove_absolute(DIR + "/" + f)
	var old := OS.get_executable_path() + ".old"
	if not OS.has_feature("mobile") and FileAccess.file_exists(old): DirAccess.remove_absolute(old)

func start(r: Dictionary) -> void:
	if state == LOADING: return
	rel = r; part = 0.0; error = ""
	var url := str(r.get("url", ""))
	if not url.begins_with("http"): url = (Api.base if Api.configured() else Api.website).trim_suffix("/") + "/" + url.trim_prefix("/")
	if str(r.get("sha256", "")).length() != 64: _fail("This update cannot be checked, so it was not installed."); return
	file = DIR + "/StickmanMayhem-%d%s" % [int(r.version_code), ".apk" if OS.has_feature("android") else ".zip"]
	if FileAccess.file_exists(file) and FileAccess.get_sha256(file) == str(r.sha256).to_lower(): print("sm: update was already downloaded"); _ready_to_install(); return
	clean(); DirAccess.make_dir_recursive_absolute(DIR)
	http = HTTPRequest.new(); http.download_file = file; http.download_chunk_size = 1 << 18; http.use_threads = true; add_child(http); http.request_completed.connect(_done)
	state = LOADING
	if http.request(url) != OK: _fail("no_connection")
	changed.emit()

func cancel() -> void:
	if state == LOADING: http.cancel_request(); http.queue_free(); http = null; clean(); state = IDLE; changed.emit()

func _process(_dt: float) -> void:
	if state != LOADING or http == null: return
	var total := http.get_body_size() if http.get_body_size() > 0 else int(rel.get("size", 0))
	var p := clampf(float(http.get_downloaded_bytes()) / maxf(1.0, total), 0.0, 1.0)
	if absf(p - part) > 0.004: part = p; changed.emit()

func _done(res: int, code: int, _h, _b) -> void:
	http.queue_free(); http = null
	if res != HTTPRequest.RESULT_SUCCESS or code != 200: _fail("The download failed. Check your connection and try again."); return
	if FileAccess.get_sha256(file) != str(rel.sha256).to_lower(): _fail("The file is damaged, so it was not installed. Try again."); return
	_ready_to_install()

func _ready_to_install() -> void:
	state = READY; part = 1.0; print("sm: update checked ", rel.version); changed.emit(); install()

func _fail(e: String) -> void:
	state = FAILED; error = e; print("sm: update failed: ", e); clean(); changed.emit()

func install() -> void:
	Save.store(false)
	if OS.has_feature("android"):
		# opens Android's own install window on top of the game
		if OS.shell_open(ProjectSettings.globalize_path(file)) != OK: _fail("Android could not open the installer.")
		else: print("sm: installer opened")
		return
	var exe := OS.get_executable_path()      # asked before the swap: Linux follows the renamed file
	var e := _replace_desktop(exe)
	if e != "": _fail(e); return
	print("sm: restarting into the new version"); OS.create_process(exe, OS.get_cmdline_args()); get_tree().quit()

## Windows and Linux: the running program may be renamed, so the new one can take its place.
func _replace_desktop(exe: String) -> String:
	var z := ZIPReader.new()
	if z.open(file) != OK: return "The file is damaged, so it was not installed. Try again."
	var data := PackedByteArray()
	for n in z.get_files(): if n.get_extension() in ["exe", "x86_64"]: data = z.read_file(n)
	z.close()
	if data.size() < 1000000: return "The file is damaged, so it was not installed. Try again."
	var f := FileAccess.open(exe + ".new", FileAccess.WRITE)
	if f == null: return "The game may not write in its own folder. Move it to another folder and try again."
	var ok := f.store_buffer(data); f.close()
	if not ok: DirAccess.remove_absolute(exe + ".new"); return "There is not enough free space."
	if OS.has_feature("linux"): FileAccess.set_unix_permissions(exe + ".new", 0x1ED)
	if DirAccess.rename_absolute(exe, exe + ".old") != OK: DirAccess.remove_absolute(exe + ".new"); return "The game may not write in its own folder. Move it to another folder and try again."
	if DirAccess.rename_absolute(exe + ".new", exe) != OK: DirAccess.rename_absolute(exe + ".old", exe); return "The game may not write in its own folder. Move it to another folder and try again."
	return ""
