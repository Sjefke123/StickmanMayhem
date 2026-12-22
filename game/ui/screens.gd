class_name Screens
extends RefCounted
## Builds every offline screen from UiKit parts.

var main: Node
var T := Tr
var setup := {"format": 0, "arena": 0, "rounds": 1, "skill": 1, "items": true}
var local := {"n": 2, "teams": false, "arena": 0, "rounds": 1, "dev": [], "bots": 0}
var tab := "look"
var look_slot := "skin"
var sel_weapon := "sword"
var lb_board := "wins"

func _init(m: Node) -> void: main = m

func build(n: String, root: Control, arg) -> void: call("_" + n, root, arg)

func _header(v: VBoxContainer, title: String, back := "menu") -> HBoxContainer:
	var h := UiKit.hbox(20); v.add_child(h)
	h.add_child(UiKit.button("‹ " + T.t("Back"), func(): Sfx.play("back"); main.go(back), "ghost", 24)); h.add_child(UiKit.label(title, 46, UiKit.TXT, true)); h.add_child(UiKit.spacer()); h.add_child(_wallet()); return h

func _wallet() -> Control:
	var h := UiKit.hbox(12); h.add_child(UiKit.label("%s %d" % [T.t("Level"), Save.level()], 24, UiKit.CYAN)); var b := UiKit.bar(Save.level_frac(), UiKit.CYAN, 130); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b); h.add_child(UiKit.label("● %d" % int(Save.d.coins), 26, UiKit.ACC, true)); return h

func _row(v: Control, name: String, c: Control) -> void:
	var h := UiKit.hbox(18); var l := UiKit.label(name, 24, UiKit.DIM); l.custom_minimum_size.x = 300; h.add_child(l); h.add_child(c); v.add_child(h)

# ---------------------------------------------------------------- menu
func _menu(root: Control, _a) -> void:
	var shade := TextureRect.new(); var g := GradientTexture2D.new(); var gr := Gradient.new(); gr.set_color(0, Color(UiKit.BG, .96)); gr.set_color(1, Color(UiKit.BG, 0.0)); gr.set_offset(0, .22); gr.set_offset(1, .62); g.gradient = gr; shade.texture = g; shade.set_anchors_preset(Control.PRESET_FULL_RECT); shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	root.get_parent().add_child(shade); root.get_parent().move_child(shade, 0)
	var h := UiKit.hbox(0); root.add_child(h)
	var v := UiKit.vbox(13); v.custom_minimum_size.x = 520; h.add_child(v)
	var logo := TextureRect.new(); logo.texture = load("res://assets/images/logo.png"); logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; logo.custom_minimum_size = Vector2(520, 250); v.add_child(logo)
	var bs := [["Play", "modes", "primary", 42], ["Online", "online", "normal", 30], ["Locker", "locker", "normal", 30], ["Progress", "progress", "normal", 30], ["Leaderboard", "leaderboard", "normal", 30], ["Settings", "settings", "normal", 30]]
	for i in bs.size():
		var b := UiKit.button(T.t(bs[i][0]), main.go.bind(bs[i][1]), bs[i][2], bs[i][3]); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(430 - i * 9, 92 if i == 0 else 66); b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; v.add_child(b)
	h.add_child(UiKit.spacer())
	var r := UiKit.vbox(10); h.add_child(r); r.add_child(_wallet())
	var c := int(Save.daily_login()); if c > 0: main.toast(T.t("Daily reward: %d coins") % c)
	r.add_child(UiKit.spacer())
	var ab := UiKit.button(T.t("About") + "  v" + App.VERSION, main.go.bind("about"), "ghost", 20); ab.size_flags_horizontal = Control.SIZE_SHRINK_END; r.add_child(ab)
	if not Save.d.tutorial: Save.d.tutorial = true; Save.store(false); main.dialog.call_deferred(how_to())

func how_to() -> Control:
	var v := UiKit.vbox(16); v.add_child(UiKit.label(T.t("How to play"), 42, UiKit.ACC, true))
	var g := UiKit.grid(3, 22); v.add_child(g); var touch := App.is_touch()
	var rows := [["Move", "WASD / ← →", "Left stick"], ["Jump", "Space / W / ↑", "A"], ["Attack", "F / J", "X"], ["Heavy", "G / K", "Y"], ["Block", "H / L", "LB"], ["Special", "R / U", "B"], ["Swap weapon", "Q / I", "RB"]]
	if touch:
		v.remove_child(g); g.queue_free()
		var tc := TouchControls.new(); tc.editing = false; tc.custom_minimum_size = Vector2(1000, 400); v.add_child(tc)
		tc.set_process_input(false)
	else:
		for r in rows: g.add_child(UiKit.label(T.t(r[0]), 25, UiKit.TXT)); g.add_child(UiKit.label(r[1], 25, UiKit.CYAN)); g.add_child(UiKit.label(r[2], 25, UiKit.DIM))
	v.add_child(UiKit.label(T.t("Hold a direction and press attack to aim"), 22, UiKit.DIM))
	for s in ["Hold jump to jump higher, tap for a small hop. Down makes you fall faster.", "Block while running is a dodge straight through your opponent.", "Three light attacks in a row: the third hits hard.", "Slide down a wall and press jump to leap away from it.", "Knocked down? Press jump to get up sooner."]: v.add_child(UiKit.label(T.t(s), 21, UiKit.DIM))
	v.add_child(UiKit.button(T.t("Got it"), main.close_dialog, "primary")); return v

func _about(root: Control, _a) -> void:
	var v := UiKit.vbox(); root.add_child(v); _header(v, T.t("About"))
	var b := UiKit.vbox(18); v.add_child(UiKit.scroll(b))
	b.add_child(UiKit.label("Stickman Mayhem %s (build %d)" % [App.VERSION, App.VERSION_CODE], 30, UiKit.ACC, true))
	b.add_child(UiKit.button(T.t("How to play"), func(): main.dialog(how_to()), "normal", 24))
	b.add_child(UiKit.wrap("Original game, art, sound and music. All sounds are synthesised, all art is drawn by code.\n\nFonts: Lilita One, © 2011 Juan Montoreano. Rubik, © 2015 The Rubik Project Authors. Both under the SIL Open Font License 1.1.\n\nThis game uses Godot Engine, available under the following license:", 22))
	b.add_child(UiKit.wrap(Engine.get_license_text(), 17))
	var names := []; for c in Engine.get_copyright_info(): names.append(c.name)
	b.add_child(UiKit.wrap("Godot includes third-party components: " + ", ".join(names), 17))

# ---------------------------------------------------------------- modes
func _modes(root: Control, _a) -> void:
	var v := UiKit.vbox(20); root.add_child(v); _header(v, T.t("Choose a mode"))
	var g := UiKit.grid(3, 18); g.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(g)
	for m in [["Classic", "1v1, 2v2 or free-for-all against bots", "setup", 0, "sword", UiKit.ACC], ["Survival", "Endless waves, a boss every fifth", "survival", 1, "axe", UiKit.RED], ["Boss Fights", "Five giants, three phases each", "boss", 2, "hammer", Color("ff7a2e")], ["Tournament", "Eight fighters, one cup", "cup", 0, "katana", UiKit.CYAN], ["Local Multiplayer", "Up to four players, one screen", "local", 3, "bow", UiKit.GREEN], ["Practice", "Test weapons on a dummy", "practice", 5, "bomb", Color("b05cff")]]:
		var b := UiKit.button("", _mode.bind(m[2]), "normal", 30); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.accessibility_name = T.t(m[0]); g.add_child(b)
		var in_v := UiKit.vbox(4); in_v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 26); in_v.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(in_v)
		var p := Preview.new(); p.cos = {"color": m[3], "skin": "solid", "eyes": "angry", "face": "none", "hat": ["headband", "viking", "crown", "wizard", "cap", "none"][m[3]], "acc": "none"}; p.weapon = m[4]; p.scale_f = 1.25; p.size_flags_vertical = Control.SIZE_EXPAND_FILL; p.mouse_filter = Control.MOUSE_FILTER_IGNORE; in_v.add_child(p)
		var l := UiKit.label(T.t(m[0]), 34, m[5], true); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; in_v.add_child(l); var w := UiKit.wrap(T.t(m[1]), 20); w.mouse_filter = Control.MOUSE_FILTER_IGNORE; in_v.add_child(w)

func _mode(m: String) -> void:
	match m:
		"survival":
			main.start_battle({"mode": "survival", "arena": _rand_arena(), "fighters": [me_cfg(0, 160)]}, [[0, "auto"]])
		"practice":
			main.start_battle({"mode": "practice", "arena": "training", "items": false, "fighters": [me_cfg(0), {"name": "Dummy", "team": 1, "control": "bot", "skill": .5, "cosmetics": {"color": 10, "eyes": "wide", "face": "frown", "hat": "none"}, "loadout": ["sword", "bow"]}]}, [[0, "auto"]])
			main.match_node.dummy_mode = 0
		_: main.go(m)

func _rand_arena() -> String: var i := ArenaDB.ids(); return i[randi() % i.size()]
func me_cfg(team := 0, hp := 100) -> Dictionary: return {"name": Save.d.name, "team": team, "control": "local", "cosmetics": Save.d.cos, "loadout": Save.d.loadout, "hp": hp}
const BOT_NAMES := ["Noodle", "Crank", "Bramble", "Socket", "Pogo", "Twitch", "Mustard", "Gizmo", "Rumble", "Pickle", "Vandal", "Biscuit"]
func bot_cfg(team: int, skill: float, i := 0) -> Dictionary:
	var r := RandomNumberGenerator.new(); r.randomize(); var c := CosmeticDB.random(r)
	var used: int = int(Save.d.cos.color); c.color = [1, 2, 3, 4, 5, 0][(i + (1 if used == i + 1 else 0)) % 6]
	if int(c.color) == used: c.color = 6
	var w := WeaponDB.ids(); w.erase("fists"); var lim := mini(w.size(), 8 + int(skill * 18))
	return {"name": BOT_NAMES[(r.randi() % 3) * 4 + i % 4], "team": team, "control": "bot", "skill": skill, "cosmetics": c, "loadout": [w[r.randi() % lim], w[r.randi() % lim]]}

func _arena_pick(v: Control, store: Dictionary) -> void:
	var ids := ArenaDB.ids(); var names := [T.t("Random")]; for i in ids: names.append(ArenaDB.ALL[i].name)
	var p := Preview.new(); p.animate = false; p.custom_minimum_size = Vector2(560, 300); var bl := UiKit.wrap("", 21); bl.custom_minimum_size = Vector2(560, 56)
	var upd := func(i: int): store.arena = i; p.arena = ids[i - 1] if i > 0 else "random"; bl.text = ArenaDB.ALL[ids[i - 1]].blurb if i > 0 else ""; p.queue_redraw()
	v.add_child(p); v.add_child(UiKit.cycler(names, store.arena, upd, 400)); v.add_child(bl); upd.call(store.arena)

func _setup(root: Control, _a) -> void:
	var v := UiKit.vbox(20); root.add_child(v); _header(v, T.t("Classic"), "modes")
	var h := UiKit.hbox(50); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h)
	var a := UiKit.vbox(); h.add_child(a); _arena_pick(a, setup)
	var b := UiKit.vbox(18); h.add_child(b)
	_row(b, T.t("Format"), UiKit.cycler([T.t("1 v 1"), T.t("2 v 2"), T.t("Free-for-all") + " (3)", T.t("Free-for-all") + " (4)"], setup.format, func(i): setup.format = i))
	_row(b, T.t("Rounds to win"), UiKit.cycler(["1", "2", "3", "5"], setup.rounds, func(i): setup.rounds = i))
	_row(b, T.t("Difficulty"), UiKit.cycler([T.t("Easy"), T.t("Normal"), T.t("Hard"), T.t("Insane")], setup.skill, func(i): setup.skill = i))
	_row(b, T.t("Weapon drops"), UiKit.toggle(setup.items, func(x): setup.items = x))
	b.add_child(UiKit.spacer()); b.add_child(UiKit.button(T.t("Start battle"), start_classic, "primary", 38))

func start_classic() -> void:
	var sk: float = [.12, .4, .7, 1.0][setup.skill]; var teams: Array = [[0, 1], [0, 0, 1, 1], [0, 1, 2], [0, 1, 2, 3]][setup.format]; var fs := [me_cfg(0)]
	for i in range(1, teams.size()): fs.append(bot_cfg(teams[i], sk, i))
	var order := fs
	if setup.format == 1: order = [fs[0], fs[2], fs[1], fs[3]]
	main.start_battle({"mode": "versus", "arena": _rand_arena() if setup.arena == 0 else ArenaDB.ids()[setup.arena - 1], "rounds": [1, 2, 3, 5][setup.rounds], "items": setup.items, "fighters": order}, [[0, "auto"]])

func _local(root: Control, _a) -> void:
	var v := UiKit.vbox(20); root.add_child(v); _header(v, T.t("Local Multiplayer"), "modes")
	var h := UiKit.hbox(50); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h); var a := UiKit.vbox(); h.add_child(a); _arena_pick(a, local)
	var devs := LocalInput.devices(); var names := devs.map(func(d): return LocalInput.label(d)); names.append(T.t("Bot")); names.append(T.t("None"))
	var b := UiKit.vbox(14); h.add_child(b)
	if local.dev.size() != 4 or local.get("ndev") != devs.size():
		local.dev = []; local.ndev = devs.size()
		for i in 4: local.dev.append(i if i < devs.size() and i < 2 else (devs.size() if i < 2 else devs.size() + 1))
	for i in 4: _row(b, "%s %d" % [T.t("Player"), i + 1], UiKit.cycler(names, mini(local.dev[i], names.size() - 1), func(x): local.dev[i] = x, 330))
	_row(b, T.t("Teams") + " (1+3 / 2+4)", UiKit.toggle(local.teams, func(x): local.teams = x))
	_row(b, T.t("Rounds to win"), UiKit.cycler(["1", "2", "3", "5"], local.rounds, func(i): local.rounds = i))
	b.add_child(UiKit.spacer()); b.add_child(UiKit.button(T.t("Start battle"), func():
		var fs := []; var loc := []; var used := {}
		for i in 4:
			var d: int = local.dev[i]
			if d > devs.size(): continue
			var team: int = i % 2 if local.teams else i
			if d == devs.size(): fs.append(bot_cfg(team, .5, i))
			else:
				if used.has(d): main.toast("%s: 2×" % names[d], UiKit.RED); return
				used[d] = true; var c := me_cfg(team); c.cosmetics = c.cosmetics.duplicate(); c.name = "%s %d" % [T.t("Player"), i + 1]; c.cosmetics.color = i
				if i > 0: c.cosmetics.hat = ["none", "cap", "tophat", "viking"][i]
				loc.append([fs.size(), devs[d]]); fs.append(c)
		var ts := {}; for f in fs: ts[f.team] = 1
		if ts.size() < 2: main.toast(T.t("Need at least two fighters"), UiKit.RED); return
		main.start_battle({"mode": "versus", "arena": _rand_arena() if local.arena == 0 else ArenaDB.ids()[local.arena - 1], "rounds": [1, 2, 3, 5][local.rounds], "fighters": fs}, loc), "primary", 38))

func _boss(root: Control, _a) -> void:
	var v := UiKit.vbox(20); root.add_child(v); _header(v, T.t("Choose your boss"), "modes")
	var duo := [false]; var h := UiKit.hbox(14); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h)
	for id in BossBrain.BOSSES:
		var d: Dictionary = BossBrain.BOSSES[id]; var p := UiKit.panel(UiKit.PANEL, 16); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(p); var c := UiKit.vbox(8); p.add_child(c)
		var pr := Preview.new(); pr.cos = d.cos; pr.weapon = d.weapon; pr.scale_f = 1.9; pr.size_flags_vertical = Control.SIZE_EXPAND_FILL; pr.clip_contents = true; c.add_child(pr)
		c.add_child(UiKit.wrap(d.name, 25, UiKit.TXT)); c.add_child(UiKit.wrap(d.title, 18)); c.add_child(UiKit.label(("✔ " if (Save.d.stats.get("boss_ids", []) as Array).has(id) else "") + ArenaDB.ALL[d.arena].name, 17, UiKit.CYAN))
		c.add_child(UiKit.button(T.t("Play"), func():
			var fs := [me_cfg(0, 220)]; var loc := [[0, "auto"]]
			if duo[0]: var q := me_cfg(0, 200); q.name = T.t("Player") + " 2"; q.cosmetics = q.cosmetics.duplicate(); q.cosmetics.color = 2; fs.append(q); var dv := LocalInput.devices(); loc = [[0, dv[0]], [1, dv[1 if dv.size() > 1 else 0]]]
			fs.append(BossBrain.config(id, 1.0 if not duo[0] else 1.4)); main.start_battle({"mode": "boss", "arena": d.arena, "fighters": fs}, loc), "danger", 26))
	var r := UiKit.hbox(); v.add_child(r); r.add_child(UiKit.label(T.t("Two players vs boss"), 24, UiKit.DIM)); r.add_child(UiKit.toggle(false, func(x): duo[0] = x))

# ---------------------------------------------------------------- tournament
func _cup(root: Control, _a) -> void:
	var v := UiKit.vbox(16); root.add_child(v); _header(v, T.t("Tournament"), "modes")
	var c: Dictionary = App.tournament
	if c.is_empty() or c.get("over", false):
		c = {"round": 0, "tree": [[me_cfg(0)]], "over": false}
		var names := BOT_NAMES.duplicate(); names.shuffle()
		for i in 7: var b := bot_cfg(1, .2 + i * .08, i); b.name = names[i]; c.tree[0].append(b)
		App.tournament = c
	var h := UiKit.hbox(34); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h)
	for r in 4:
		var col := UiKit.vbox(10); col.alignment = BoxContainer.ALIGNMENT_CENTER; col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(col); col.add_child(UiKit.label(T.t(["Quarter-final", "Semi-final", "Final", "Champion"][r]), 22, UiKit.ACC, true))
		for i in [8, 4, 2, 1][r]:
			var p := UiKit.panel(UiKit.PANEL2 if r < c.tree.size() else UiKit.PANEL, 8); var f = c.tree[r][i] if r < c.tree.size() else null
			p.add_child(UiKit.label(f.name if f else "…", 23, Color(CosmeticDB.COLORS[int(f.cosmetics.color)]).lightened(.15) if f else UiKit.DIM)); col.add_child(p)
			if i % 2 == 1 and r < 2: var sp := Control.new(); sp.custom_minimum_size.y = 14; col.add_child(sp)
	v.add_child(UiKit.button(T.t("Start battle") + ": " + str(c.tree[c.round][0].name) + " – " + str(c.tree[c.round][1].name), func():
		var foe: Dictionary = c.tree[c.round][1].duplicate(); foe.skill = [.35, .6, .85][c.round]
		main.start_battle({"mode": "versus", "cup": true, "arena": _rand_arena(), "rounds": 2, "fighters": [me_cfg(0), foe]}, [[0, "auto"]]), "primary", 32))

func cup_advance(won: bool) -> Array:
	var c: Dictionary = App.tournament
	if not won: c.over = true; return []
	var nx := [c.tree[c.round][0]]; var cur: Array = c.tree[c.round]
	for i in range(2, cur.size(), 2): nx.append(cur[i] if randf() * cur[i].skill > randf() * cur[i + 1].skill else cur[i + 1])
	c.tree.append(nx); c.round += 1
	if c.round >= 3: c.over = true; return Save.cup_won()
	return []

# ---------------------------------------------------------------- results
func _results(root: Control, a) -> void:
	var r: Dictionary = a.r; var me: Dictionary = a.me; var gain: Dictionary = a.gain; var cup: bool = main.cur_cfg.get("cup", false) and not a.get("online", false)
	var v := UiKit.vbox(16); v.alignment = BoxContainer.ALIGNMENT_CENTER; root.add_child(v)
	var won: bool = me.get("won", false); var title := T.t("Victory!") if won else (T.t("Draw") if int(r.winner) < 0 else T.t("Defeat")); var col := UiKit.ACC if won else UiKit.RED
	if r.mode == "survival": title = "%s: %d" % [T.t("Waves survived"), maxi(0, int(r.wave) - 1)]; col = UiKit.CYAN
	if main.locals.size() > 1 and r.mode == "versus":
		for p in r.players: if p.won: title = T.t("%s WINS") % p.name; col = UiKit.ACC
	var extra := []
	if cup:
		extra = cup_advance(won); if App.tournament.over: title = T.t("You won the cup!") if won else T.t("Knocked out of the cup")
	Sfx.play("win" if won or r.mode == "survival" else "lose", 0, 0); Sfx.music("menu")
	var tl := UiKit.label(title, 76, col, true); tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(tl)
	var g := UiKit.grid(5, 40); var cc := CenterContainer.new(); cc.add_child(g); v.add_child(cc)
	for s in ["", T.t("Damage"), T.t("Knockouts"), T.t("Hits"), T.t("Block")]: g.add_child(UiKit.label(s, 20, UiKit.DIM))
	for p in r.players:
		if p.boss == "" or true:
			g.add_child(UiKit.label(("★ " if p.won else "") + str(p.name) + ("  (bot)" if p.bot and p.boss == "" else ""), 25, Color(CosmeticDB.COLORS[int(p.color)]).lightened(.15)))
			for k in ["dmg", "kos", "hits", "blocks"]: g.add_child(UiKit.label(str(int(p.stats[k])), 25))
	if gain.get("xp", 0) > 0:
		var h := UiKit.hbox(36); h.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(h); h.add_child(UiKit.label("+%d XP" % gain.xp, 34, UiKit.CYAN, true)); h.add_child(UiKit.label("+%d ●" % gain.coins, 34, UiKit.ACC, true))
		if gain.up > 0: _center(v, T.t("Level up! You reached level %d") % gain.up, UiKit.GREEN); Sfx.play("levelup")
	for x in gain.get("ach", []) + extra: _center(v, T.t("Achievement: %s") % x, UiKit.ACC)
	var bh := UiKit.hbox(18); bh.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(bh)
	if a.get("online", false): bh.add_child(UiKit.button(T.t("Rematch"), main.online.after_results, "primary", 32))
	elif cup: bh.add_child(UiKit.button(T.t("Next match") if not App.tournament.over else T.t("Tournament"), main.go.bind("cup"), "primary", 32))
	else: bh.add_child(UiKit.button(T.t("Play again"), func(): main.start_battle(main.cur_cfg, main.locals), "primary", 32))
	if not a.get("online", false): bh.add_child(UiKit.button(T.t("Main menu"), main.go.bind("menu"), "normal", 32))

func _center(v: Control, s: String, c: Color) -> void: var l := UiKit.label(s, 26, c); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)

# ---------------------------------------------------------------- locker
func _locker(root: Control, _a) -> void:
	var v := UiKit.vbox(14); root.add_child(v); var hd := _header(v, T.t("Locker"))
	for q in [["look", "Look"], ["weapons", "Weapons"], ["style", "Style"]]:
		var b := UiKit.button(T.t(q[1]), func(): tab = q[0]; main.go("locker"), "primary" if tab == q[0] else "normal", 24); hd.add_child(b); hd.move_child(b, hd.get_child_count() - 2)
	var h := UiKit.hbox(26); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h)
	var left := UiKit.vbox(8); left.custom_minimum_size.x = 420; h.add_child(left); var pn := UiKit.panel(); pn.size_flags_vertical = Control.SIZE_EXPAND_FILL; left.add_child(pn)
	var pr := Preview.new(); pr.cos = Save.d.cos; pr.weapon = Save.d.loadout[0]; pr.scale_f = 2.9; pn.add_child(pr); if tab == "look" and look_slot == "victory": pr.pose_name = Save.d.cos.victory
	var body := UiKit.vbox(12); body.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(body)
	match tab:
		"look": _look(body, pr)
		"weapons": _weapons(body, left)
		"style": _style(body)

func _look(body: Control, pr: Preview) -> void:
	var cg := UiKit.hbox(8); body.add_child(cg)
	for i in CosmeticDB.COLORS.size():
		var b := Button.new(); b.custom_minimum_size = Vector2(62, 58); b.accessibility_name = "%s %d" % [T.t("Color"), i + 1]; var on: bool = int(Save.d.cos.color) == i
		for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, UiKit.box(Color(CosmeticDB.COLORS[i]), .14, 8, 4, Color.WHITE, 5 if on else 0))
		b.pressed.connect(func(): Sfx.play("click"); Save.d.cos.color = i; Save.store(); main.go("locker")); cg.add_child(b)
	var th := UiKit.hbox(8); body.add_child(th)
	for s in [["skin", "Skin"], ["eyes", "Eyes"], ["face", "Face"], ["hat", "Hat"], ["acc", "Accessory"], ["trail", "Trail"], ["victory", "Victory"]]: th.add_child(UiKit.button(T.t(s[1]), func(): look_slot = s[0]; main.go("locker"), "cyan" if look_slot == s[0] else "ghost", 21))
	var g := UiKit.grid(4, 12); body.add_child(UiKit.scroll(g))
	for id in CosmeticDB.SLOTS[look_slot]:
		var it: Dictionary = CosmeticDB.SLOTS[look_slot][id]; var own := Save.owns(look_slot, id); var on: bool = Save.d.cos[look_slot] == id
		var p := UiKit.panel(UiKit.PANEL2 if on else UiKit.PANEL, 10); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(p); var c := UiKit.vbox(6); p.add_child(c)
		var q := Preview.new(); q.cos = Save.d.cos.duplicate(); q.cos[look_slot] = id; q.scale_f = 1.05; q.custom_minimum_size = Vector2(150, 150); q.clip_contents = true; if look_slot == "victory": q.pose_name = id
		c.add_child(q); c.add_child(UiKit.label(it.name, 20))
		var b := UiKit.button(T.t("Equipped") if on else (T.t("Equip") if own else "● %d" % it.price), func():
			if not Save.owns(look_slot, id) and not Save.buy(look_slot, id): Sfx.play("back"); return
			if not own: Sfx.play("coin")
			Save.d.cos[look_slot] = id; Save.store(); main.go("locker"), "primary" if on else "normal", 20)
		b.disabled = not own and int(Save.d.coins) < int(it.price); c.add_child(b)

func _weapons(body: Control, left: Control) -> void:
	var w: Dictionary = WeaponDB.ALL[sel_weapon]; var info := UiKit.vbox(6); left.add_child(info)
	info.add_child(UiKit.label(w.name, 30, Color(w.color).lightened(.2), true))
	for s in [["Damage", float(w.dmg) * float(w.get("pellets", 1)) / 30.0], ["Speed", clampf(.28 / float(w.cd), .08, 1)], ["Reach", float(w.reach) / 110.0 if not w.has("proj") else 1.0], ["Knockback", float(w.kb) / 2.2]]:
		var h := UiKit.hbox(8); var l := UiKit.label(T.t(s[0]), 19, UiKit.DIM); l.custom_minimum_size.x = 130; h.add_child(l); var b := UiKit.bar(clampf(s[1], 0, 1), UiKit.ACC, 250); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b); info.add_child(h)
	if Save.d.weapons.has(sel_weapon):
		var h := UiKit.hbox(8); info.add_child(h)
		for i in 2: var b := UiKit.button(T.t("Slot %d" % (i + 1)), func(): var l: Array = Save.d.loadout; if l[1 - i] == sel_weapon: l[1 - i] = l[i]; l[i] = sel_weapon; Save.store(); main.go("locker"), "primary" if Save.d.loadout[i] == sel_weapon else "normal", 22); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
	else:
		var u: Array = w.unlock; var b := UiKit.button("%s  ● %d" % [T.t("Buy"), u[1]] if Save.level() >= u[0] else T.t("Needs level %d") % u[0], func(): if Save.buy_weapon(sel_weapon): Sfx.play("coin"); main.go("locker"), "primary", 24); b.disabled = Save.level() < u[0] or int(Save.d.coins) < u[1]; info.add_child(b)
	var g := UiKit.grid(5, 10); body.add_child(UiKit.scroll(g))
	for id in WeaponDB.ids():
		var own: bool = Save.d.weapons.has(id); var b := UiKit.button("", func(): sel_weapon = id; main.go("locker"), "normal"); b.custom_minimum_size = Vector2(150, 148); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.accessibility_name = WeaponDB.ALL[id].name; g.add_child(b)
		if id == sel_weapon: b.add_theme_stylebox_override("normal", UiKit.box(UiKit.PANEL2, .06, 8, 8, UiKit.ACC, 4))
		else: b.add_theme_stylebox_override("normal", UiKit.box(UiKit.PANEL2 if own else UiKit.PANEL, .06, 8, 8))
		var c := UiKit.vbox(0); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(c)
		var p := Preview.new(); p.only_weapon = true; p.weapon = id; p.size_flags_vertical = Control.SIZE_EXPAND_FILL; p.mouse_filter = Control.MOUSE_FILTER_IGNORE; if not own: p.modulate = Color(1, 1, 1, .4)
		c.add_child(p); var l := UiKit.label(WeaponDB.ALL[id].name if own else "Lv %d  ● %d" % [WeaponDB.ALL[id].unlock[0], WeaponDB.ALL[id].unlock[1]], 17, UiKit.TXT if own else UiKit.DIM); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.clip_text = true; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(l)

func _style(body: Control) -> void:
	var g := UiKit.grid(2, 14); body.add_child(UiKit.scroll(g))
	for id in CosmeticDB.STYLES:
		var s: Dictionary = CosmeticDB.STYLES[id]; var ok: bool = Save.level() >= int(s.level); var on: bool = Save.d.cos.style == id
		var p := UiKit.panel(UiKit.PANEL2 if on else UiKit.PANEL, 18); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(p); var c := UiKit.vbox(6); p.add_child(c)
		c.add_child(UiKit.label(s.name, 30, UiKit.ACC, true)); c.add_child(UiKit.label(T.t(s.special), 23, UiKit.CYAN)); c.add_child(UiKit.wrap(s.desc, 20))
		var b := UiKit.button(T.t("Equipped") if on else (T.t("Equip") if ok else T.t("Needs level %d") % s.level), func(): Save.d.cos.style = id; Save.store(); main.go("locker"), "primary" if on else "normal", 22); b.disabled = not ok; c.add_child(b)

# ---------------------------------------------------------------- progress
func _progress(root: Control, _a) -> void:
	var v := UiKit.vbox(14); root.add_child(v); _header(v, T.t("Progress"))
	var h := UiKit.hbox(24); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h)
	var a := UiKit.vbox(12); a.custom_minimum_size.x = 560; h.add_child(a); a.add_child(UiKit.label(T.t("Missions today"), 30, UiKit.ACC, true))
	for id in Save.d.daily.m:
		var m: Array = Save.MISSIONS[id]; var n: float = minf(Save.d.daily.m[id], m[2]); var p := UiKit.panel(UiKit.PANEL, 14); a.add_child(p); var r := UiKit.hbox(14); p.add_child(r); var c := UiKit.vbox(6); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(c)
		c.add_child(UiKit.label("%s   %d/%d" % [m[0], int(n), m[2]], 22)); c.add_child(UiKit.bar(n / m[2], UiKit.GREEN, 260))
		var cl: bool = Save.d.daily.claimed.has(id); var b := UiKit.button(T.t("Claimed") if cl else "● %d" % m[3], func(): if Save.claim(id): Sfx.play("coin"); main.go("progress"), "primary", 22); b.disabled = cl or n < m[2]; r.add_child(b)
	a.add_child(UiKit.label(T.t("Statistics"), 30, UiKit.ACC, true)); var g := UiKit.grid(2, 8); a.add_child(UiKit.scroll(g))
	for s in [["Wins", "wins"], ["Losses", "losses"], ["Games", "games"], ["Knockouts", "kos"], ["Damage", "damage"], ["Headshots", "headshots"], ["Blocks", "blocks"], ["Best wave", "best_wave"], ["Best streak", "best_streak"], ["Bosses beaten", "bosses"], ["Cups", "cups"], ["Online battles", "online"]]:
		var l := UiKit.label(T.t(s[0]), 21, UiKit.DIM); l.custom_minimum_size.x = 300; g.add_child(l); g.add_child(UiKit.label(str(int(Save.stat(s[1]))), 21))
	var b2 := UiKit.vbox(10); b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b2); b2.add_child(UiKit.label("%s  %d/%d" % [T.t("Achievements"), Save.d.ach.size(), Save.ACHIEVEMENTS.size()], 30, UiKit.ACC, true)); var ag := UiKit.grid(2, 10); b2.add_child(UiKit.scroll(ag))
	for id in Save.ACHIEVEMENTS:
		var x: Array = Save.ACHIEVEMENTS[id]; var got: bool = Save.d.ach.has(id); var p := UiKit.panel(UiKit.PANEL2 if got else UiKit.PANEL, 12); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ag.add_child(p); var c := UiKit.vbox(3); p.add_child(c)
		c.add_child(UiKit.label(("★ " if got else "") + x[0], 23, UiKit.ACC if got else UiKit.TXT)); c.add_child(UiKit.wrap("%s   ● %d" % [x[1], x[4]], 18)); c.add_child(UiKit.bar(clampf(Save.stat(x[2]) / x[3], 0, 1), UiKit.CYAN, 200, 8))

func _leaderboard(root: Control, _a) -> void:
	var v := UiKit.vbox(14); root.add_child(v); var hd := _header(v, T.t("Leaderboard"))
	for q in [["wins", "Wins"], ["best_wave", "Survival"], ["level", "Level"]]: var b := UiKit.button(T.t(q[1]), func(): lb_board = q[0]; main.go("leaderboard"), "primary" if lb_board == q[0] else "normal", 22); hd.add_child(b); hd.move_child(b, hd.get_child_count() - 2)
	var list := UiKit.vbox(8); v.add_child(UiKit.scroll(list)); var st := UiKit.wrap(T.t("Loading..."), 24); list.add_child(st)
	var r: Dictionary = await Api.call_api("GET", "/leaderboard?board=" + lb_board)
	if not is_instance_valid(list): return
	if not r.ok: st.text = r.error; return
	var rows: Array = r.data.get("rows", [])
	if rows.is_empty(): st.text = T.t("No scores yet. Be the first."); return
	st.queue_free()
	for i in rows.size():
		var p := UiKit.panel(UiKit.PANEL2 if rows[i].username == Save.d.user else UiKit.PANEL, 10); list.add_child(p); var h := UiKit.hbox(24); p.add_child(h); var n := UiKit.label(str(i + 1), 28, UiKit.ACC, true); n.custom_minimum_size.x = 60; h.add_child(n); h.add_child(UiKit.label(rows[i].username, 25)); h.add_child(UiKit.spacer()); h.add_child(UiKit.label(str(int(rows[i].value)), 28, UiKit.CYAN, true))

# ---------------------------------------------------------------- settings
func _settings(root: Control, _a) -> void:
	var v := UiKit.vbox(14); root.add_child(v); _header(v, T.t("Settings")); var s: Dictionary = Save.d.settings; var ap := func(): Save.store(false); App.apply_settings()
	var h := UiKit.hbox(60); v.add_child(UiKit.scroll(h)); var a := UiKit.vbox(12); h.add_child(a); var b := UiKit.vbox(12); h.add_child(b)
	_row(a, T.t("Graphics"), UiKit.cycler([T.t("Low"), T.t("Medium"), T.t("High"), T.t("Ultra")], int(s.quality), func(i): s.quality = i; ap.call()))
	var fo := App.fps_options(); _row(a, T.t("Frame rate"), UiKit.cycler(fo.map(func(x): return "%d FPS" % x), maxi(0, fo.find(int(s.fps))), func(i): s.fps = fo[i]; ap.call()))
	_row(a, T.t("Music"), UiKit.slider(s.music, 0, 1, func(x): s.music = x; ap.call())); _row(a, T.t("Sound"), UiKit.slider(s.sfx, 0, 1, func(x): s.sfx = x; ap.call(); Sfx.play("hit")))
	_row(a, T.t("Screen shake"), UiKit.slider(s.shake, 0, 1.5, func(x): s.shake = x; ap.call())); _row(a, T.t("Vibration"), UiKit.toggle(s.vibrate, func(x): s.vibrate = x; ap.call()))
	_row(a, T.t("Damage numbers"), UiKit.toggle(s.numbers, func(x): s.numbers = x; ap.call())); _row(a, T.t("Show FPS"), UiKit.toggle(s.show_fps, func(x): s.show_fps = x; ap.call()))
	var lk := Tr.LANGS.keys(); _row(b, T.t("Language"), UiKit.cycler(Tr.LANGS.values(), lk.find(Tr.lang), func(i): Tr.lang = lk[i]; s.lang = lk[i]; ap.call(); main.go("settings")))
	var ly := ["two", "one_right", "one_left"]; _row(b, T.t("Touch controls"), UiKit.cycler([T.t("Two hands"), T.t("One hand, right"), T.t("One hand, left")], ly.find(s.ctl_layout), func(i): s.ctl_layout = ly[i]; s.ctl_pos = {}; ap.call()))
	_row(b, T.t("Auto attack"), UiKit.toggle(s.autofire, func(x): s.autofire = x; ap.call()))
	_row(b, T.t("Button size"), UiKit.slider(s.ctl_scale, .6, 1.5, func(x): s.ctl_scale = x; ap.call())); _row(b, T.t("Button opacity"), UiKit.slider(s.ctl_alpha, .15, 1, func(x): s.ctl_alpha = x; ap.call())); b.add_child(UiKit.button(T.t("Move buttons"), main.go.bind("editor"), "normal", 24))
	if not Api.signed_in(): var ne := UiKit.edit(T.t("Player name"), Save.d.name); ne.max_length = 16; ne.text_changed.connect(func(x): if x.strip_edges().length() > 1: Save.d.name = x.strip_edges(); Save.store(false)); _row(b, T.t("Player name"), ne)
	var se := UiKit.edit("https://…", s.server); se.text_submitted.connect(func(_x): se.release_focus()); se.focus_exited.connect(func(): s.server = se.text.strip_edges(); ap.call(); Api.refresh_base()); _row(b, T.t("Server address"), se)

func _editor(root: Control, _a) -> void:
	var scr := root.get_parent(); var tc := TouchControls.new(); tc.editing = true; scr.add_child(tc)
	var v := UiKit.vbox(12); root.add_child(v); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.mouse_filter = Control.MOUSE_FILTER_IGNORE; scr.move_child(root, -1)
	var h := UiKit.hbox(14); h.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(h); h.add_child(UiKit.label(T.t("Drag every button where you want it"), 26))
	h.add_child(UiKit.button(T.t("Reset"), func(): Save.d.settings.ctl_pos = {}, "normal", 24)); h.add_child(UiKit.button(T.t("Done"), func(): Save.store(false); main.go("settings"), "primary", 24))

# ---------------------------------------------------------------- dialogs
func pause_menu(m: Match, online: bool) -> Control:
	var v := UiKit.vbox(12); v.custom_minimum_size.x = 560; v.add_child(UiKit.label(T.t("Paused") if not online else T.t("Settings"), 48, UiKit.ACC, true)); v.add_child(UiKit.button(T.t("Resume"), main.toggle_pause, "primary", 32))
	if m.mode == "practice":
		_row(v, T.t("Dummy"), UiKit.cycler([T.t("Stand still"), T.t("Block"), T.t("Fight back")], m.dummy_mode, func(i): m.dummy_mode = i))
		var f: Fighter = m.fighters[0]; var ids := WeaponDB.ids(); _row(v, T.t("Weapon"), UiKit.cycler(ids.map(func(x): return WeaponDB.ALL[x].name), ids.find(f.weapon), func(i): f.loadout = [ids[i], f.loadout[1]]; f.slot = 0; f.weapon = ids[i]; f._refill(); f.energy = 100))
		_row(v, T.t("Slow motion"), UiKit.toggle(m.time_scale < 1, func(x): m.time_scale = .3 if x else 1.0; Engine.time_scale = m.time_scale))
		_row(v, T.t("Gravity"), UiKit.slider(m.arena.data.gravity, 200, 3000, func(x): m.arena.data = m.arena.data.duplicate(); m.arena.data.gravity = x; PhysicsServer2D.area_set_param(m.get_world_2d().space, PhysicsServer2D.AREA_PARAM_GRAVITY, x), 100, 330))
	_row(v, T.t("Music"), UiKit.slider(Save.d.settings.music, 0, 1, func(x): Save.d.settings.music = x; App.apply_settings())); _row(v, T.t("Sound"), UiKit.slider(Save.d.settings.sfx, 0, 1, func(x): Save.d.settings.sfx = x; App.apply_settings()))
	if not online and m.mode != "practice" and not main.cur_cfg.get("cup", false): v.add_child(UiKit.button(T.t("Restart"), func(): main.start_battle(main.cur_cfg, main.locals), "normal", 26))
	v.add_child(UiKit.button(T.t("Leave battle"), main.leave_battle, "danger", 26)); return v

func quit_dialog() -> Control:
	var v := UiKit.vbox(16); v.add_child(UiKit.label("Stickman Mayhem", 40, UiKit.ACC, true)); v.add_child(UiKit.button(T.t("Resume"), main.close_dialog, "primary"))
	if not OS.has_feature("web"): v.add_child(UiKit.button(T.t("Quit"), func(): Save.store(false); main.get_tree().quit(), "normal"))
	return v

func update_dialog(r: Dictionary) -> Control:
	var v := UiKit.vbox(14); v.custom_minimum_size.x = 700; v.add_child(UiKit.label(T.t("Update available"), 44, UiKit.ACC, true)); v.add_child(UiKit.label(T.t("Version %s is out. You have %s.") % [r.version, App.VERSION], 25))
	var c := UiKit.wrap(str(r.get("changelog", "")), 21); var s := UiKit.scroll(c); s.custom_minimum_size = Vector2(660, 240); v.add_child(s); v.add_child(UiKit.wrap(T.t("The page shows how to install the update. Your progress stays saved."), 20, UiKit.DIM, 640))
	var h := UiKit.hbox(); v.add_child(h); h.add_child(UiKit.button(T.t("Open download page"), func(): OS.shell_open(Api.download_page()), "primary")); h.add_child(UiKit.button(T.t("Later"), main.close_dialog)); return v
