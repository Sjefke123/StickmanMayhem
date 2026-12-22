class_name LocalInput
extends RefCounted
## Reads keyboards, gamepads and the touch overlay. Devices: "k1" WASD, "k2" arrows, "kb" both, "touch", "p0".."p3".

static func devices(allow_both := false) -> Array:
	var d := ["kb"] if allow_both else ["k1", "k2"]
	if App.is_touch(): d.push_front("touch")
	for j in Input.get_connected_joypads(): d.append("p%d" % j)
	return d

static func label(d: String) -> String:
	match d:
		"k1": return Tr.t("Keys WASD + FGHE")
		"k2": return Tr.t("Keys arrows + JKLO")
		"touch": return Tr.t("Touch screen")
		"kb": return "Keyboard"
	return "%s %d" % [Tr.t("Gamepad"), int(d.substr(1)) + 1]

static func _k(k: int) -> bool: return Input.is_physical_key_pressed(k)

## Returns [x, y, held buttons]
static func read(dev: String, tc: TouchControls) -> Array:
	var x := 0.0; var y := 0.0; var b := 0
	if dev in ["k1", "kb", "auto"]:
		x += float(_k(KEY_D)) - float(_k(KEY_A)); y += float(_k(KEY_S)) - float(_k(KEY_W))
		if _k(KEY_SPACE) or _k(KEY_W): b |= Fighter.JUMP
		if _k(KEY_F): b |= Fighter.ATTACK
		if _k(KEY_G): b |= Fighter.HEAVY
		if _k(KEY_H): b |= Fighter.BLOCK
		if _k(KEY_R): b |= Fighter.SPECIAL
		if _k(KEY_T) or _k(KEY_Q): b |= Fighter.SWAP
		if _k(KEY_E): b |= Fighter.GRAB
		if _k(KEY_C) or _k(KEY_SHIFT): b |= Fighter.DODGE
	if dev in ["k2", "kb", "auto"]:
		x += float(_k(KEY_RIGHT)) - float(_k(KEY_LEFT)); y += float(_k(KEY_DOWN)) - float(_k(KEY_UP))
		if _k(KEY_UP): b |= Fighter.JUMP
		if _k(KEY_J): b |= Fighter.ATTACK
		if _k(KEY_K): b |= Fighter.HEAVY
		if _k(KEY_L): b |= Fighter.BLOCK
		if _k(KEY_U): b |= Fighter.SPECIAL
		if _k(KEY_I): b |= Fighter.SWAP
		if _k(KEY_O): b |= Fighter.GRAB
		if _k(KEY_P): b |= Fighter.DODGE
	var pads := []
	if dev == "auto": pads = Input.get_connected_joypads()
	elif dev.begins_with("p"): pads = [int(dev.substr(1))]
	for p in pads:
		var ax := Vector2(Input.get_joy_axis(p, JOY_AXIS_LEFT_X), Input.get_joy_axis(p, JOY_AXIS_LEFT_Y))
		if ax.length() > .25: x += ax.x; y += ax.y
		x += float(Input.is_joy_button_pressed(p, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(p, JOY_BUTTON_DPAD_LEFT)); y += float(Input.is_joy_button_pressed(p, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(p, JOY_BUTTON_DPAD_UP))
		if Input.is_joy_button_pressed(p, JOY_BUTTON_A): b |= Fighter.JUMP
		if Input.is_joy_button_pressed(p, JOY_BUTTON_X): b |= Fighter.ATTACK
		if Input.is_joy_button_pressed(p, JOY_BUTTON_Y): b |= Fighter.HEAVY
		if Input.is_joy_button_pressed(p, JOY_BUTTON_LEFT_SHOULDER): b |= Fighter.BLOCK
		if Input.get_joy_axis(p, JOY_AXIS_TRIGGER_LEFT) > .5: b |= Fighter.DODGE
		if Input.get_joy_axis(p, JOY_AXIS_TRIGGER_RIGHT) > .5: b |= Fighter.GRAB
		if Input.is_joy_button_pressed(p, JOY_BUTTON_B): b |= Fighter.SPECIAL
		if Input.is_joy_button_pressed(p, JOY_BUTTON_RIGHT_SHOULDER): b |= Fighter.SWAP
	if (dev == "touch" or dev == "auto") and tc: x += tc.stick.x; y += tc.stick.y; b |= tc.take()
	return [clampf(x, -1, 1), clampf(y, -1, 1), b]
