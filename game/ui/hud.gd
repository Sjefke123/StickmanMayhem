class_name Hud
extends Control
## Health bars, round score, timer, wave counter, boss bar, banners.

var m: Match
var online := false
var lag := {}
var ban := ""
var ban_sub := ""
var ban_t := 0.0
var last_count := 9
var insets := Vector2.ZERO
var goal := ""        # challenge goal, shown under the timer

func _ready() -> void: set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE

func banner(s: String, sub: String) -> void: ban = s; ban_sub = sub; ban_t = 1.5

func _process(dt: float) -> void:
	ban_t -= dt
	for f in m.fighters: lag[f.idx] = move_toward(lag.get(f.idx, f.max_hp), f.hp, dt * f.max_hp * (.5 if lag.get(f.idx, 0.0) > f.hp else 9.0))
	if m.state == "countdown":
		var n := int(ceil(m.state_t))
		if n != last_count and n > 0: last_count = n; Sfx.play("count", 0, 0)
	else: last_count = 9
	queue_redraw()

func _txt(p: Vector2, s: String, sz: int, col: Color, al := 0, big := true) -> void:
	var f := UiKit.font_big if big else UiKit.font_bold; var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var q := p - Vector2(w * (.5 if al == 1 else (1.0 if al == 2 else 0.0)), 0)
	draw_string_outline(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, int(sz * .28), Color("0b0c12")); draw_string(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _slab(r: Rect2, col: Color, sk := 12.0) -> void:
	if r.size.x < 1: return
	draw_colored_polygon(PackedVector2Array([r.position + Vector2(sk, 0), Vector2(r.end.x + sk, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), col)

func _draw() -> void:
	var shown := []; var boss: Fighter = null
	for f in m.fighters:
		if f.is_boss: boss = f
		elif not (m.mode in ["survival", "endless"] and f.team == 1) and not f.has_meta("minion") and not (m.mode == "boss" and f.team == 1): shown.append(f)
	var pad := 26.0 + insets.x; var n := shown.size(); var w := 330.0 if n <= 2 else minf(300.0, (size.x - pad * 2 - 300) / n)
	for i in n:
		var f: Fighter = shown[i]; var right := i >= int(ceil(n / 2.0)); var x := pad + i * (w + 26)
		if right: x = size.x - pad - (n - i) * (w + 26) + 14
		var col := Color(CosmeticDB.COLORS[f.cosmetics.color]); if col.get_luminance() < .12: col = Color("8a90a8")
		var y := 22.0
		_slab(Rect2(x - 4, y - 4, w + 8, 34), Color("0b0c12", .85)); _slab(Rect2(x, y, w, 26), Color("2a2d3f"))
		_slab(Rect2(x, y, w * clampf(lag.get(f.idx, 0.0) / f.max_hp, 0, 1), 26), Color.WHITE); _slab(Rect2(x, y, w * clampf(f.hp / f.max_hp, 0, 1), 26), col)
		_slab(Rect2(x - 5, y + 34, w * .62, 9), Color("0b0c12", .85), 5); _slab(Rect2(x - 5, y + 34, w * .62 * f.energy / 100.0, 9), Color("ffc400") if f.energy < 100 or fmod(Time.get_ticks_msec() / 200.0, 2) < 1 else Color.WHITE, 5)
		_txt(Vector2(x + 2, y + 66), f.display_name + ("  BOT" if f.is_bot and online else ""), 21, Color.WHITE if not f.dead else Color("7d8296"), 0, false)
		if m.mode == "versus":
			for k in m.win_score: draw_circle(Vector2(x + w * .7 + k * 21, y + 40), 7.5, Color("0b0c12")); draw_circle(Vector2(x + w * .7 + k * 21, y + 40), 5.5, Color("ffc400") if k < int(m.scores.get(f.team, 0)) else Color("3b4058"))
	var c := size.x * .5
	match m.mode:
		"versus": _txt(Vector2(c, 62), str(maxi(0, int(ceil(Match.ROUND_TIME - m.round_t)))), 50, Color.WHITE if m.round_t < 89 else UiKit.RED, 1)
		"survival": _txt(Vector2(c, 56), Tr.t("WAVE %d") % maxi(1, m.wave), 44, UiKit.ACC, 1)
		"endless": _txt(Vector2(c, 56), str(m.enemy_kos), 58, UiKit.ACC, 1); _txt(Vector2(c, 84), Tr.t("KNOCKOUTS") + "  ·  " + Tr.t("LEVEL %d") % maxi(1, m.wave), 20, Color.WHITE, 1)
		"practice": _txt(Vector2(c, 50), Tr.t("PRACTICE"), 32, UiKit.CYAN, 1)
	if boss:
		var bw := minf(760.0, size.x * .5); var y := 108.0 if m.mode in ["survival", "endless"] else 40.0
		_slab(Rect2(c - bw * .5 - 5, y - 5, bw + 10, 34), Color("0b0c12", .9)); _slab(Rect2(c - bw * .5, y, bw, 24), Color("3a1524")); _slab(Rect2(c - bw * .5, y, bw * clampf(lag.get(boss.idx, 0.0) / boss.max_hp, 0, 1), 24), Color.WHITE); _slab(Rect2(c - bw * .5, y, bw * clampf(boss.hp / boss.max_hp, 0, 1), 24), UiKit.RED)
		for q in [.33, .66]: draw_line(Vector2(c - bw * .5 + bw * q + 12, y), Vector2(c - bw * .5 + bw * q, y + 24), Color("0b0c12"), 4)
		_txt(Vector2(c, y + 58), boss.display_name, 26, Color.WHITE, 1)
	if m.state == "countdown" and m.state_t > 0:
		var k := fmod(m.state_t, 1.0); _txt(Vector2(c, size.y * .42), str(int(ceil(m.state_t))), int(110 + 70 * k), UiKit.ACC, 1)
		if m.mode == "versus": _txt(Vector2(c, size.y * .5), Tr.t("ROUND %d") % m.round_no, 38, Color.WHITE, 1)
	elif m.state in ["roundend", "matchend"]:
		var s: String = Tr.t("DRAW")
		var names := []
		for f in m.fighters: if f.team == m.round_winner and not f.has_meta("minion"): names.append(f.display_name)
		if m.round_winner >= 0: s = Tr.t("%s WINS") % " & ".join(names) if names.size() and names.size() < 4 else Tr.t("DEFEATED")
		if m.mode in ["survival", "endless"]: s = Tr.t("GAME OVER")
		_txt(Vector2(c, size.y * .36), s, 78, UiKit.ACC, 1)
	elif ban_t > 0:
		var k := clampf(1.5 - ban_t, 0, .15) / .15; _txt(Vector2(c + (1 - k) * -300, size.y * .36), ban, 96, Color(UiKit.ACC, minf(1, ban_t * 3)), 1)
		if ban_sub != "": _txt(Vector2(c, size.y * .36 + 56), ban_sub, 34, Color(1, 1, 1, minf(1, ban_t * 3)), 1)
	if goal != "": _txt(Vector2(c, 118 if boss == null else 150), goal, 22, UiKit.CYAN, 1, false)
	if online: _txt(Vector2(size.x - pad, size.y - 16), "%d ms" % Net.ping, 17, UiKit.DIM, 2, false)
	if Save.d.settings.show_fps: _txt(Vector2(pad, size.y - 16), "%d FPS" % Engine.get_frames_per_second(), 17, UiKit.GREEN, 0, false)
