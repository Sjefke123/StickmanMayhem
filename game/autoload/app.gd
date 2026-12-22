extends Node
## Version info, device settings, small shared state.

const VERSION := "1.0.0"
const VERSION_CODE := 1
var tournament := {}      # active cup, see ui/screens.gd
var pads := {}

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless": return
	if Save.d.settings.lang == "": Tr.lang = "nl" if OS.get_locale_language() == "nl" else "en"
	else: Tr.lang = Save.d.settings.lang
	ThemeDB.fallback_font = UiKit.font_ui; ThemeDB.get_default_theme().default_font = UiKit.font_ui
	apply_settings()

## Automatic quality: drops one step when a battle runs clearly below the chosen frame rate for eight seconds.
var slow_t := 0.0
func _process(dt: float) -> void:
	if Save.d.is_empty() or not Save.d.settings.get("autoq", false) or DisplayServer.get_name() == "headless": return
	var main := get_tree().current_scene
	if main == null or main.get("screen_name") != "battle" or get_tree().paused or Engine.time_scale < 1.0: slow_t = 0.0; return
	slow_t = slow_t + dt if Engine.get_frames_per_second() < minf(60.0, float(Save.d.settings.fps)) * 0.72 else 0.0
	if slow_t > 8.0 and int(Save.d.settings.quality) > 0:
		slow_t = 0.0; Save.d.settings.quality = int(Save.d.settings.quality) - 1; Save.store(false); apply_settings()
		if main.view: main.view.quality = int(Save.d.settings.quality); main.view.max_p = [50, 140, 300, 520][main.view.quality]
		main.toast(Tr.t("Graphics lowered for a smoother game"))

func is_touch() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.get_cmdline_user_args().has("--touch") or (OS.has_feature("web") and DisplayServer.is_touchscreen_available())

func apply_settings() -> void:
	var s: Dictionary = Save.d.settings
	Sfx.set_volumes(float(s.music), float(s.sfx), float(s.ui), float(s.master))

	Engine.max_fps = int(s.fps)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	var w := get_window(); var q := int(s.quality)
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT if q == 0 else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	w.content_scale_size = Vector2i(1600, 900)
	OS.low_processor_usage_mode = false

## Frame rates this screen can show.
func fps_options() -> Array:
	var hz := DisplayServer.screen_get_refresh_rate(); var o := [30, 60]
	if hz <= 0 or hz > 80: o.append(90)
	if hz <= 0 or hz > 110: o.append(120)
	return o
