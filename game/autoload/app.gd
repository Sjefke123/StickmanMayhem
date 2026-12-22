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
	apply_settings()

func is_touch() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.get_cmdline_user_args().has("--touch") or (OS.has_feature("web") and DisplayServer.is_touchscreen_available())

func apply_settings() -> void:
	var s: Dictionary = Save.d.settings
	Sfx.set_volumes(float(s.music), float(s.sfx))

	Engine.max_fps = int(s.fps)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	var w := get_window(); var q := int(s.quality)
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT if q == 0 else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	w.content_scale_size = Vector2i(1600, 900)
	w.msaa_2d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	OS.low_processor_usage_mode = false

## Frame rates this screen can show.
func fps_options() -> Array:
	var hz := DisplayServer.screen_get_refresh_rate(); var o := [30, 60]
	if hz <= 0 or hz > 80: o.append(90)
	if hz <= 0 or hz > 110: o.append(120)
	return o
