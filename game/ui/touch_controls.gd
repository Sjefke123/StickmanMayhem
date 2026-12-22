class_name TouchControls
extends Control
## On-screen joystick and buttons with multi-touch. Positions are stored as offsets from the bottom corners.

const BUTTONS := {"attack": [Fighter.ATTACK, 82.0, "ff2e63"], "heavy": [Fighter.HEAVY, 62.0, "ff7a2e"], "jump": [Fighter.JUMP, 70.0, "19e3ff"], "block": [Fighter.BLOCK, 58.0, "4dff88"], "special": [Fighter.SPECIAL, 56.0, "ffc400"], "swap": [Fighter.SWAP, 48.0, "b05cff"], "grab": [Fighter.GRAB, 54.0, "ff8fd0"], "dodge": [Fighter.DODGE, 52.0, "e8edf5"]}
# name: [corner (-1 left / 1 right), x offset, y offset]
const LAYOUTS := {
	"two": {"stick": [-1, 210, 200], "attack": [1, 330, 130], "jump": [1, 130, 190], "heavy": [1, 300, 300], "block": [1, 490, 110], "special": [1, 125, 355], "swap": [1, 465, 255], "grab": [1, 425, 395], "dodge": [1, 262, 445]},
	"one_right": {"stick": [1, 215, 185], "attack": [1, 440, 105], "jump": [1, 425, 270], "heavy": [1, 585, 185], "block": [1, 285, 395], "special": [1, 125, 405], "swap": [1, 590, 330], "grab": [1, 445, 425], "dodge": [1, 725, 100]},
	"one_left": {"stick": [-1, 215, 185], "attack": [-1, 440, 105], "jump": [-1, 425, 270], "heavy": [-1, 585, 185], "block": [-1, 285, 395], "special": [-1, 125, 405], "swap": [-1, 590, 330], "grab": [-1, 445, 425], "dodge": [-1, 725, 100]},
	"arcade": {"stick": [-1, 210, 200], "attack": [1, 445, 245], "heavy": [1, 290, 300], "jump": [1, 370, 100], "block": [1, 120, 330], "special": [1, 170, 465], "swap": [1, 575, 350], "grab": [1, 205, 160], "dodge": [1, 545, 105]},
	"small": {"stick": [-1, 165, 160], "attack": [1, 265, 105], "jump": [1, 100, 150], "heavy": [1, 235, 250], "block": [1, 400, 85], "special": [1, 90, 290], "swap": [1, 375, 205], "grab": [1, 345, 325], "dodge": [1, 205, 370]},
}
var held := 0
var latch := 0          # presses shorter than one physics step still count
var logged := false
var stick := Vector2.ZERO
var stick_id := -1
var stick_org := Vector2.ZERO
var touches := {}
var fighter: Fighter
var editing := false
var drag_name := ""
var drag_off := Vector2.ZERO
var st: Dictionary

func _ready() -> void:
	st = Save.d.settings
	if not get_parent() is Container: set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP if editing else MOUSE_FILTER_IGNORE

func sc() -> float: return float(st.ctl_scale)

func pos_of(n: String) -> Vector2:
	var a: Array = LAYOUTS[st.ctl_layout][n]; var o := Vector2(a[1], a[2]) * lerpf(1.0, sc(), .7)
	var cu: Dictionary = st.ctl_pos
	if cu.has(n): return Vector2(float(cu[n][0]) * size.x, float(cu[n][1]) * size.y)
	return Vector2(o.x if a[0] < 0 else size.x - o.x, size.y - o.y)

func radius(n: String) -> float: return (120.0 if n == "stick" else float(BUTTONS[n][1])) * sc()

func _hit(p: Vector2) -> String:
	var best := ""; var bd := 1e9
	for n in BUTTONS:
		var d := pos_of(n).distance_to(p) / radius(n)
		if d < 1.28 and d < bd: bd = d; best = n
	return best

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or editing: return
	if e is InputEventScreenTouch:
		if e.pressed:
			var b := _hit(e.position)
			if b != "": touches[e.index] = b; get_viewport().set_input_as_handled()
			elif stick_id < 0 and pos_of("stick").distance_to(e.position) < radius("stick") * 2.1:
				stick_id = e.index; stick_org = pos_of("stick") if pos_of("stick").distance_to(e.position) < radius("stick") * .7 else e.position; _stick(e.position)
		else:
			touches.erase(e.index)
			if e.index == stick_id: stick_id = -1; stick = Vector2.ZERO
		_upd()
	elif e is InputEventScreenDrag:
		if e.index == stick_id: _stick(e.position)
		elif touches.has(e.index):
			var b := _hit(e.position)
			if b != "" and b != touches[e.index]: touches[e.index] = b; _upd()

func _stick(p: Vector2) -> void:
	var r := radius("stick") * .75; var d := p - stick_org
	if d.length() > r * 1.5: stick_org = p - d.normalized() * r * 1.5
	stick = (d / r).limit_length(1.0)
	if stick.length() < .18: stick = Vector2.ZERO

func _upd() -> void:
	held = 0
	for b in touches.values(): held |= int(BUTTONS[b][0])
	latch |= held
	if held and not logged: logged = true; print("sm: touch input")

func take() -> int:
	var h := held | latch; latch = 0; return h

func release_all() -> void: touches.clear(); stick_id = -1; stick = Vector2.ZERO; held = 0; latch = 0

func _notification(w: int) -> void:
	if w == NOTIFICATION_APPLICATION_FOCUS_OUT or w == NOTIFICATION_APPLICATION_PAUSED: release_all()

func _gui_input(e: InputEvent) -> void:
	if not editing: return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			drag_name = _hit(e.position)
			if drag_name == "" and pos_of("stick").distance_to(e.position) < radius("stick"): drag_name = "stick"
			if drag_name != "": drag_off = pos_of(drag_name) - e.position
		else: drag_name = ""
	elif e is InputEventMouseMotion and drag_name != "":
		var p: Vector2 = (e.position + drag_off).clamp(Vector2(50, 50), size - Vector2(50, 50)); st.ctl_pos[drag_name] = [p.x / size.x, p.y / size.y]

func _process(_d: float) -> void: queue_redraw()

func _draw() -> void:
	var al: float = 1.0 if editing else float(st.ctl_alpha)
	var c := pos_of("stick"); var r := radius("stick")
	if stick_id >= 0: c = stick_org
	draw_circle(c, r, Color(0, 0, 0, .28 * al)); draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, .4 * al), 3, true)
	draw_circle(c + stick * r * .62, r * .42, Color(1, 1, 1, .55 * al))
	for n in BUTTONS:
		var p := pos_of(n); var q := radius(n) * .88; var on: bool = held & int(BUTTONS[n][0]); var col := Color(BUTTONS[n][2]); var a := al
		var rdy: bool = n != "special" or fighter == null or fighter.energy >= 100.0
		if on: q *= .92
		draw_circle(p, q, Color("0b0c12", .5 * a)); draw_circle(p, q * .93, Color(col, (.85 if on else .42) * a * (1.0 if rdy else .45))); draw_arc(p, q, 0, TAU, 40, Color(col, .95 * a), 3.5, true)
		if n == "dodge" and fighter and fighter.dodge_cd > 0.0: draw_arc(p, q + 5, -PI / 2, -PI / 2 + TAU * (1.0 - fighter.dodge_cd / .75), 30, Color(1, 1, 1, a * .8), 5, true)
		if n == "special" and fighter: draw_arc(p, q + 7, -PI / 2, -PI / 2 + TAU * fighter.energy / 100.0, 40, Color("ffc400", a), 7, true)
		_icon(n, p, q * .5, Color(1, 1, 1, minf(1, a + .3)))

func _icon(n: String, p: Vector2, s: float, w: Color) -> void:
	match n:
		"attack": draw_line(p + Vector2(-s, s) * .8, p + Vector2(s, -s) * .8, w, s * .24, true); draw_line(p + Vector2(-s * .75, 0), p + Vector2(0, s * .75), w, s * .2, true)
		"heavy": draw_line(p + Vector2(-s, s) * .75, p + Vector2(s, -s) * .3, w, s * .2, true); draw_line(p + Vector2(-s * .1, -s * .8), p + Vector2(s * .8, s * .1), w, s * .55, true)
		"jump": draw_polyline(PackedVector2Array([p + Vector2(-s * .7, 0), p + Vector2(0, -s * .7), p + Vector2(s * .7, 0)]), w, s * .24, true); draw_polyline(PackedVector2Array([p + Vector2(-s * .7, s * .6), p + Vector2(0, -s * .1), p + Vector2(s * .7, s * .6)]), w, s * .24, true)
		"block": draw_colored_polygon(PackedVector2Array([p + Vector2(-s * .7, -s * .7), p + Vector2(0, -s * .95), p + Vector2(s * .7, -s * .7), p + Vector2(s * .6, s * .3), p + Vector2(0, s), p + Vector2(-s * .6, s * .3)]), w)
		"special": FighterArt._star(self, p, s, w)
		"dodge":
			draw_circle(p + Vector2(s * .35, -s * .1), s * .34, w); draw_arc(p + Vector2(s * .35, -s * .1), s * .72, -2.4, 1.2, 16, w, s * .17, true)
			for i in 3: draw_line(p + Vector2(-s * (.95 - i * .1), s * (-.5 + i * .45)), p + Vector2(-s * (.4 - i * .1), s * (-.5 + i * .45)), w, s * .16, true)
		"grab":
			var k: String = fighter.context() if fighter and is_instance_valid(fighter) and fighter.match_ref else "grab"
			match k:
				"pick": draw_line(p + Vector2(-s * .8, s * .75), p + Vector2(s * .8, s * .75), w, s * .2, true); draw_line(p + Vector2(0, s * .4), p + Vector2(0, -s * .75), w, s * .22, true); draw_polyline(PackedVector2Array([p + Vector2(-s * .5, -s * .25), p + Vector2(0, -s * .8), p + Vector2(s * .5, -s * .25)]), w, s * .22, true)
				"throw": draw_arc(p + Vector2(-s * .1, s * .75), s * 1.15, -2.5, -.75, 16, w, s * .2, true); draw_colored_polygon(PackedVector2Array([p + Vector2(s * .98, s * .28), p + Vector2(s * .95, -s * .5), p + Vector2(s * .28, s * .08)]), w); draw_circle(p + Vector2(-s * .85, s * .25), s * .26, w)
				"push":
					draw_line(p + Vector2(-s * .9, 0), p + Vector2(s * .3, 0), w, s * .24, true); draw_colored_polygon(PackedVector2Array([p + Vector2(s * .15, -s * .5), p + Vector2(s * .8, 0), p + Vector2(s * .15, s * .5)]), w); draw_line(p + Vector2(s * .95, -s * .7), p + Vector2(s * .95, s * .7), w, s * .18, true)
				_:
					draw_circle(p + Vector2(0, s * .3), s * .5, w)
					for i in 4: draw_line(p + Vector2(-s * .42 + i * s * .28, s * .2), p + Vector2(-s * .5 + i * s * .33, -s * (.6 if i in [0, 3] else .85)), w, s * .22, true)
					draw_line(p + Vector2(-s * .3, s * .45), p + Vector2(-s * .9, 0), w, s * .22, true)
		"swap":
			if fighter:
				var l := float(WeaponDB.get_w(fighter.weapon).reach); var k := minf(1.0, s * 1.7 / maxf(l, 20)); draw_set_transform(p + Vector2(-l * k * .5, 4), -.5); WeaponDB.draw(self, fighter.weapon, 0, k); draw_set_transform(Vector2.ZERO)
			if fighter == null or fighter.weapon == "fists": draw_arc(p, s * .65, .4, PI, 14, w, s * .2, true); draw_arc(p, s * .65, PI + .4, TAU, 14, w, s * .2, true)
			if fighter and WeaponDB.get_w(fighter.weapon).has("proj"): draw_string_outline(UiKit.font_bold, p + Vector2(s * .5, s * 1.5), str(fighter.ammo.get(fighter.weapon, 0)), 0, -1, 22, 6, Color("0b0c12")); draw_string(UiKit.font_bold, p + Vector2(s * .5, s * 1.5), str(fighter.ammo.get(fighter.weapon, 0)), 0, -1, 22, w)
