class_name UiKit
extends RefCounted
## Shared look: ink-black panels, slanted slabs of flat colour, one loud accent.

static var font_big: Font = _with_symbols(load("res://assets/fonts/LilitaOne.woff2"))
static var font_ui: Font = _ui_font(560)
static var font_bold: Font = _ui_font(760)
const BG := Color("0b0c12")
const PANEL := Color("171924")
const PANEL2 := Color("232637")
const TXT := Color("f4f6fb")
const DIM := Color("9aa0b8")
const ACC := Color("ffc400")
const RED := Color("ff2e63")
const CYAN := Color("19e3ff")
const GREEN := Color("4dff88")

## Browsers have no system fonts to fall back on, so symbols come from our own small font.
static func _with_symbols(f: FontFile) -> FontFile:
	f.fallbacks = [load("res://assets/fonts/Symbols.woff2")]; return f
static func _ui_font(w: int) -> Font:
	var v := FontVariation.new(); v.base_font = _with_symbols(load("res://assets/fonts/Rubik.woff2")); v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("weight"): w}; return v

static func box(c: Color, skew := 0.0, r := 8, pad := 14, border := Color.TRANSPARENT, bw := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.skew = Vector2(skew, 0); s.set_corner_radius_all(r); s.set_content_margin_all(pad); s.content_margin_left = pad * 1.5; s.content_margin_right = pad * 1.5
	if bw > 0: s.border_color = border; s.set_border_width_all(bw)
	return s

static func label(t: String, size := 24, col := TXT, big := false) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_override("font", font_big if big else font_ui); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col); return l

static func wrap(t: String, size := 22, col := DIM, w := 0.0) -> Label:
	var l := label(t, size, col); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; if w > 0: l.custom_minimum_size.x = w
	return l

static func button(t: String, cb: Callable, kind := "normal", size := 28) -> Button:
	var b := Button.new(); b.text = t; b.custom_minimum_size = Vector2(0, maxf(64, size * 2.1))
	b.add_theme_font_override("font", font_big); b.add_theme_font_size_override("font_size", size)
	var base := PANEL2; var fg := TXT
	match kind:
		"primary": base = ACC; fg = BG
		"danger": base = RED; fg = TXT
		"cyan": base = CYAN; fg = BG
		"ghost": base = Color(1, 1, 1, .06)
	for q in [["normal", base], ["hover", base.lightened(.12)], ["pressed", base.darkened(.2)], ["disabled", Color(PANEL2, .45)], ["hover_pressed", base.darkened(.1)]]: b.add_theme_stylebox_override(q[0], box(q[1], .14, 7, 12))
	var f := box(Color.TRANSPARENT, .14, 9, 12, Color.WHITE, 3); f.draw_center = false; f.set_expand_margin_all(4); b.add_theme_stylebox_override("focus", f)
	for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(s, fg)
	b.add_theme_color_override("font_disabled_color", Color(DIM, .6))
	b.pressed.connect(func(): Sfx.play("click"); if cb.is_valid(): cb.call())
	return b

static func panel(c := PANEL, pad := 22) -> PanelContainer:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", box(c, 0, 14, pad)); return p

static func vbox(sep := 14) -> VBoxContainer:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", sep); return v
static func hbox(sep := 14) -> HBoxContainer:
	var v := HBoxContainer.new(); v.add_theme_constant_override("separation", sep); return v
static func grid(cols: int, sep := 12) -> GridContainer:
	var g := GridContainer.new(); g.columns = cols; g.add_theme_constant_override("h_separation", sep); g.add_theme_constant_override("v_separation", sep); return g
static func spacer() -> Control:
	var c := Control.new(); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_vertical = Control.SIZE_EXPAND_FILL; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; return c

static func scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new(); s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; s.size_flags_vertical = Control.SIZE_EXPAND_FILL; s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.follow_focus = true
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.add_child(child); return s

## < value > selector
static func cycler(names: Array, idx: int, cb: Callable, w := 260) -> HBoxContainer:
	var h := hbox(6); var st := [idx]
	var l := label(str(names[idx]), 23); l.custom_minimum_size.x = w; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.clip_text = true
	var mv := func(d: int): st[0] = posmod(st[0] + d, names.size()); l.text = str(names[st[0]]); cb.call(st[0])
	for d in [-1, 1]:
		var b := button("‹" if d < 0 else "›", mv.bind(d), "normal", 28); b.custom_minimum_size = Vector2(66, 60); b.accessibility_name = "previous" if d < 0 else "next"
		h.add_child(b)
	h.add_child(l); h.move_child(l, 1); return h

static func slider(v: float, lo: float, hi: float, cb: Callable, step := 0.05, w := 330) -> HSlider:
	var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = step; s.value = v; s.custom_minimum_size = Vector2(w, 52)
	s.add_theme_stylebox_override("slider", box(PANEL2, 0, 6, 6)); s.add_theme_stylebox_override("grabber_area", box(ACC, 0, 6, 6)); s.add_theme_stylebox_override("grabber_area_highlight", box(ACC.lightened(.2), 0, 6, 6))
	s.value_changed.connect(func(x): cb.call(x)); return s

static func toggle(on: bool, cb: Callable) -> Button:
	var b := button(Tr.t("On") if on else Tr.t("Off"), Callable(), "normal", 22); b.toggle_mode = true; b.button_pressed = on; b.custom_minimum_size = Vector2(120, 58)
	b.add_theme_stylebox_override("pressed", box(ACC, .14, 7, 12)); b.add_theme_stylebox_override("hover_pressed", box(ACC.lightened(.1), .14, 7, 12)); b.add_theme_color_override("font_pressed_color", BG); b.add_theme_color_override("font_hover_pressed_color", BG)
	b.toggled.connect(func(x): b.text = Tr.t("On") if x else Tr.t("Off"); cb.call(x)); return b

static func edit(ph: String, txt := "", secret := false, w := 340) -> LineEdit:
	var e := LineEdit.new(); e.placeholder_text = ph; e.text = txt; e.secret = secret; e.custom_minimum_size = Vector2(w, 62)
	e.add_theme_font_override("font", font_ui); e.add_theme_font_size_override("font_size", 24); e.add_theme_stylebox_override("normal", box(PANEL2, 0, 8, 12)); e.add_theme_stylebox_override("focus", box(PANEL2, 0, 8, 12, ACC, 3)); return e

static func bar(v: float, col: Color, w := 200, h := 14) -> Control:
	var p := ProgressBar.new(); p.show_percentage = false; p.max_value = 1.0; p.value = v; p.custom_minimum_size = Vector2(w, h)
	var a := box(Color("0b0c12"), 0, 5, 0); var b := box(col, 0, 5, 0); p.add_theme_stylebox_override("background", a); p.add_theme_stylebox_override("fill", b); return p

static func clear(n: Node) -> void:
	for c in n.get_children(): n.remove_child(c); c.queue_free()
