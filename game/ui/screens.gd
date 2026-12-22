class_name Screens
extends RefCounted
## Builds every offline screen from UiKit parts.

var main: Node
var T := Tr
var setup := {"format": 0, "arena": 0, "rounds": 1, "skill": 1, "items": true, "ai": 0}
var kind := "classic"        # classic | team | weapon | party: which battle the setup screen builds
var party: Array = ["chaos"]
var shop_tab := "offers"
var prog_tab := "missions"
const FORMATS := {"classic": [["1 v 1", [0, 1]], ["Free-for-all (3)", [0, 1, 2]], ["Free-for-all (4)", [0, 1, 2, 3]]], "team": [["2 v 2", [0, 0, 1, 1]], ["3 v 3", [0, 0, 0, 1, 1, 1]], ["1 v 2", [0, 1, 1]], ["2 v 3", [0, 0, 1, 1, 1]]], "weapon": [["1 v 1", [0, 1]], ["2 v 2", [0, 0, 1, 1]], ["Free-for-all (4)", [0, 1, 2, 3]]], "party": [["1 v 1", [0, 1]], ["2 v 2", [0, 0, 1, 1]], ["Free-for-all (4)", [0, 1, 2, 3]]]}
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
	var h := UiKit.hbox(12); var rk: Array = Save.rank_of(Save.level()); h.add_child(UiKit.label(T.t(rk[1]), 22, Color(rk[2]), true)); h.add_child(UiKit.label("%s %d" % [T.t("Level"), Save.level()], 24, UiKit.CYAN)); var b := UiKit.bar(Save.level_frac(), UiKit.CYAN, 130); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b); h.add_child(UiKit.label("● %d" % int(Save.d.coins), 26, UiKit.ACC, true)); return h

func _row(v: Control, name: String, c: Control) -> void:
	var h := UiKit.hbox(18); var l := UiKit.label(name, 24, UiKit.DIM); l.custom_minimum_size.x = 300; h.add_child(l); h.add_child(c); v.add_child(h)

# ---------------------------------------------------------------- menu
func _menu(root: Control, _a) -> void:
	var shade := TextureRect.new(); var g := GradientTexture2D.new(); var gr := Gradient.new(); gr.set_color(0, Color(UiKit.BG, .96)); gr.set_color(1, Color(UiKit.BG, 0.0)); gr.set_offset(0, .22); gr.set_offset(1, .62); g.gradient = gr; shade.texture = g; shade.set_anchors_preset(Control.PRESET_FULL_RECT); shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	root.get_parent().add_child(shade); root.get_parent().move_child(shade, 0)
	var h := UiKit.hbox(0); root.add_child(h)
	var v := UiKit.vbox(9); v.custom_minimum_size.x = 520; h.add_child(v)
	var logo := TextureRect.new(); logo.texture = load("res://assets/images/logo.png"); logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; logo.custom_minimum_size = Vector2(520, 236); v.add_child(logo)
	var bs := [["Play", "modes", "primary", 42], ["Online", "online", "normal", 30], ["Locker", "locker", "normal", 30], ["Shop", "shop", "normal", 30], ["Progress", "progress", "normal", 30], ["Leaderboard", "leaderboard", "normal", 30], ["Settings", "settings", "normal", 30]]
	for i in bs.size():
		var b := UiKit.button(T.t(bs[i][0]), main.go.bind(bs[i][1]), bs[i][2], bs[i][3]); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(430 - i * 9, 86 if i == 0 else 62); b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; v.add_child(b)
	h.add_child(UiKit.spacer())
	var r := UiKit.vbox(10); h.add_child(r); r.add_child(_wallet())
	var c := int(Save.daily_login()); if c > 0: main.toast(T.t("Daily reward: %d coins") % c)
	r.add_child(UiKit.spacer())
	var ab := UiKit.button(T.t("About") + "  v" + App.VERSION, main.go.bind("about"), "ghost", 20); ab.size_flags_horizontal = Control.SIZE_SHRINK_END; r.add_child(ab)
	if not Save.d.tutorial: Save.d.tutorial = true; Save.store(false); main.dialog.call_deferred(how_to())

func how_to() -> Control:
	var v := UiKit.vbox(16); v.add_child(UiKit.label(T.t("How to play"), 42, UiKit.ACC, true))
	var g := UiKit.grid(3, 12); g.add_theme_constant_override("h_separation", 40); v.add_child(g); var touch := App.is_touch()
	var rows := [["Move", "WASD / ← →", "Left stick"], ["Jump", "Space / W / ↑", "A"], ["Attack", "F / J", "X"], ["Heavy", "G / K", "Y"], ["Block", "H / L", "LB"], ["Dodge", "C / P", "LT"], ["Grab, pick up, throw", "E / O", "RT"], ["Special", "R / U", "B"], ["Swap weapon", "Q / I", "RB"]]
	if touch:
		v.remove_child(g); g.queue_free()
		var tc := TouchControls.new(); tc.editing = false; tc.custom_minimum_size = Vector2(1060, 440); v.add_child(tc)
		tc.set_process_input(false)
	else:
		for r in rows: g.add_child(UiKit.label(T.t(r[0]), 25, UiKit.TXT)); g.add_child(UiKit.label(r[1], 25, UiKit.CYAN)); g.add_child(UiKit.label(r[2], 25, UiKit.DIM))
	for s in ["Heavy with up is an uppercut, heavy in the air a flying kick. Attack with down is a sweep.", "The action button picks up a weapon, grabs an opponent, or throws what you hold.", "Block just before a hit lands and your next blow is a counter.", "Block while running is a dodge straight through your opponent.", "Knocked down? Press jump to get up sooner."]: v.add_child(UiKit.label(T.t(s), 20, UiKit.DIM))
	v.add_child(UiKit.button(T.t("Got it"), main.close_dialog, "primary")); return v

func _about(root: Control, _a) -> void:
	var v := UiKit.vbox(); root.add_child(v); _header(v, T.t("About"))
	var b := UiKit.vbox(18); v.add_child(UiKit.scroll(b))
	b.add_child(UiKit.label("Stickman Mayhem %s (build %d)" % [App.VERSION, App.VERSION_CODE], 30, UiKit.ACC, true))
	b.add_child(UiKit.button(T.t("How to play"), func(): main.dialog(how_to()), "normal", 24))
	if Updater.possible(): b.add_child(UiKit.button(T.t("Check for updates"), main.check_update_now, "normal", 24))
	b.add_child(UiKit.wrap("Original game, art, sound and music. All sounds are synthesised, all art is drawn by code.\n\nFonts: Lilita One, © 2011 Juan Montoreano. Rubik, © 2015 The Rubik Project Authors. Both under the SIL Open Font License 1.1.\n\nThis game uses Godot Engine, available under the following license:", 22))
	b.add_child(UiKit.wrap(Engine.get_license_text(), 17))
	var names := []; for c in Engine.get_copyright_info(): names.append(c.name)
	b.add_child(UiKit.wrap("Godot includes third-party components: " + ", ".join(names), 17))

# ---------------------------------------------------------------- modes
func _modes(root: Control, _a) -> void:
	var v := UiKit.vbox(20); root.add_child(v); _header(v, T.t("Choose a mode"))
	var g := UiKit.grid(4, 14); g.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(g)
	for m in [["Classic", "One winner. 1v1 or free-for-all", "classic", 0, "sword", UiKit.ACC, "headband"], ["Team Battle", "2v2, 3v3 or outnumbered", "team", 2, "duals", UiKit.GREEN, "cap"], ["Weapon Battle", "Start with nothing, grab what falls", "weapon", 3, "gianthammer", Color("ff7a2e"), "none"], ["Tournament", "Eight fighters, one cup", "cup", 0, "katana", UiKit.CYAN, "crown"],
		["Survival", "Waves, a boss every fifth", "survival", 1, "axe", UiKit.RED, "viking"], ["Endless", "They keep coming. How many can you take?", "endless", 5, "scythe", Color("b05cff"), "horns" if CosmeticDB.SLOTS.hat.has("horns") else "none"], ["Boss Fights", "Six giants, three phases each", "boss", 2, "hammer", Color("ff7a2e"), "crown"], ["Challenges", "Sixteen battles with odd rules", "challenges", 4, "fish", UiKit.ACC, "wizard"],
		["Mayhem Party", "Giants, moon gravity, chaos: mix the rules", "party", 7, "bomb", Color("ff8fd0"), "party" if CosmeticDB.SLOTS.hat.has("party") else "tophat"], ["Local Multiplayer", "Up to four players, one screen", "local", 3, "bow", UiKit.GREEN, "tophat"], ["Online", "Ranked, casual and private rooms", "online", 1, "laserblade", UiKit.CYAN, "none"], ["Practice", "Test weapons on a dummy", "practice", 5, "staff", Color("b05cff"), "none"]]:
		var b := UiKit.button("", _mode.bind(m[2]), "normal", 30); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.accessibility_name = T.t(m[0]); g.add_child(b)
		var in_v := UiKit.vbox(0); in_v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 18); in_v.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(in_v)
		var p := Preview.new(); p.cos = {"color": m[3], "skin": "solid", "eyes": "angry", "face": "none", "hat": m[6], "acc": "none"}; p.weapon = m[4]; p.scale_f = .98; p.size_flags_vertical = Control.SIZE_EXPAND_FILL; p.mouse_filter = Control.MOUSE_FILTER_IGNORE; in_v.add_child(p)
		var l := UiKit.label(T.t(m[0]), 28, m[5], true); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; in_v.add_child(l); var w := UiKit.wrap(T.t(m[1]), 17); w.mouse_filter = Control.MOUSE_FILTER_IGNORE; in_v.add_child(w)

func _mode(m: String) -> void:
	match m:
		"classic", "team", "weapon", "party": kind = m; setup.format = 0; main.go("setup")
		"endless": main.start_battle({"mode": "endless", "arena": _rand_arena(), "fighters": [me_cfg(0, 150)]}, [[0, "auto"]])
		"survival":
			main.start_battle({"mode": "survival", "arena": _rand_arena(), "fighters": [me_cfg(0, 160)]}, [[0, "auto"]])
		"practice":
			main.start_battle({"mode": "practice", "arena": "training", "items": false, "fighters": [me_cfg(0), {"name": "Dummy", "team": 1, "control": "bot", "skill": .5, "cosmetics": {"color": 10, "eyes": "wide", "face": "frown", "hat": "none"}, "loadout": ["sword", "bow"]}]}, [[0, "auto"]])
			main.match_node.dummy_mode = 0
		_: main.go(m)

func _rand_arena() -> String: var i := ArenaDB.open_ids(Save.level(), Save.secret_arena()); return i[randi() % i.size()]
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
	var upd := func(i: int):
		store.arena = i; p.arena = ids[i - 1] if i > 0 else "random"; bl.text = T.t(ArenaDB.ALL[ids[i - 1]].blurb) if i > 0 else ""; var lk: bool = i > 0 and Save.arena_locked(ids[i - 1])
		if lk: bl.text = T.t("Needs level %d") % ArenaDB.ALL[ids[i - 1]].level if ArenaDB.ALL[ids[i - 1]].has("level") else T.t("Hidden. Reach wave 10 in Survival or beat every boss.")
		p.modulate = Color(.35, .35, .45) if lk else Color.WHITE; bl.add_theme_color_override("font_color", UiKit.RED if lk else UiKit.DIM); p.queue_redraw()
	v.add_child(p); v.add_child(UiKit.cycler(names, store.arena, upd, 400)); v.add_child(bl); upd.call(store.arena)

## The chosen arena, or "" with a message when it is still locked.
func _arena_of(store: Dictionary) -> String:
	if store.arena == 0: return _rand_arena()
	var id: String = ArenaDB.ids()[store.arena - 1]
	if Save.arena_locked(id): main.toast(T.t("This arena is still locked"), UiKit.RED); return ""
	return id

func _setup(root: Control, _a) -> void:
	var v := UiKit.vbox(16); root.add_child(v); _header(v, T.t({"classic": "Classic", "team": "Team Battle", "weapon": "Weapon Battle", "party": "Mayhem Party"}[kind]), "modes")
	var h := UiKit.hbox(44); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h)
	var a := UiKit.vbox(10); h.add_child(a); _arena_pick(a, setup)
	var b := UiKit.vbox(12); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
	setup.format = mini(setup.format, FORMATS[kind].size() - 1)
	_row(b, T.t("Format"), UiKit.cycler(FORMATS[kind].map(func(x): return T.t(x[0])), setup.format, func(i): setup.format = i, 300))
	_row(b, T.t("Rounds to win"), UiKit.cycler(["1", "2", "3", "5"], setup.rounds, func(i): setup.rounds = i, 300))
	_row(b, T.t("Difficulty"), UiKit.cycler([T.t("Easy"), T.t("Normal"), T.t("Hard"), T.t("Insane")], setup.skill, func(i): setup.skill = i, 300))
	if kind != "party":
		var tn := [T.t("Mixed")]; for q in BotBrain.TYPES: tn.append(T.t(BotBrain.TYPES[q].name))
		_row(b, T.t("Opponent type"), UiKit.cycler(tn, setup.ai, func(i): setup.ai = i, 300))
	if kind in ["classic", "team"]: _row(b, T.t("Weapon drops"), UiKit.toggle(setup.items, func(x): setup.items = x))
	if kind == "party":
		var g := UiKit.grid(3, 8); b.add_child(g); var info := UiKit.wrap(T.t("Pick up to four rules, or none for a surprise."), 20)
		for q in Match.MODS:
			var tb := UiKit.button(T.t(Match.MODS[q].name), Callable(), "normal", 19); tb.toggle_mode = true; tb.button_pressed = party.has(q); tb.custom_minimum_size = Vector2(0, 54); tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for st in ["pressed", "hover_pressed"]: tb.add_theme_stylebox_override(st, UiKit.box(UiKit.ACC, .14, 7, 10))
			for cn in ["font_pressed_color", "font_hover_pressed_color"]: tb.add_theme_color_override(cn, UiKit.BG)
			tb.toggled.connect(func(x):
				info.text = T.t(Match.MODS[q].desc)
				if not x: party.erase(q); return
				var not_with: String = {"giant": "tiny", "tiny": "giant", "lowgrav": "highgrav", "highgrav": "lowgrav"}.get(q, "")
				if party.size() >= 4 or party.has(not_with): tb.set_pressed_no_signal(false); info.text = T.t("That does not fit. Switch another rule off first."); Sfx.play("back"); return
				if not party.has(q): party.append(q))
			g.add_child(tb)
		b.add_child(info)
	b.add_child(UiKit.spacer()); b.add_child(UiKit.button(T.t("Start battle"), start_setup, "primary", 38))

func start_setup() -> void:
	var ar := _arena_of(setup)
	if ar == "": return
	var sk: float = [.12, .4, .7, 1.0][setup.skill]; var teams: Array = FORMATS[kind][setup.format][1]; var fs := [me_cfg(0)]
	for i in range(1, teams.size()):
		var b := bot_cfg(teams[i], sk, i)
		if setup.ai > 0 and teams[i] != 0 and kind != "party": b.ai = BotBrain.TYPES.keys()[setup.ai - 1]
		fs.append(b)
	# a rare guest: beat it and its skin is yours
	if kind == "classic" and Save.level() >= 3 and randf() < .08: fs[1].merge({"name": "The Shadow", "ai": "dodger", "skill": clampf(sk + .25, .5, 1.0), "loadout": ["katana", "daggers" if WeaponDB.ALL.has("daggers") else "dagger"], "cosmetics": {"color": 7, "skin": "shadow", "eyes": "angry", "face": "none", "hat": "none", "acc": "scarf" if CosmeticDB.SLOTS.acc.has("scarf") else "none", "aura": "shadow", "trail": "none"}}, true)
	if kind == "weapon": for f in fs: f.loadout = ["fists", "fists"]
	# team mates do not start next to each other's enemies: spawn places alternate left and right
	var order := []; var t0 := fs.filter(func(f): return f.team == 0); var rest := fs.filter(func(f): return f.team != 0)
	if teams.count(0) > 1 or teams.count(1) > 1:
		while t0.size() or rest.size():
			if t0.size(): order.append(t0.pop_front())
			if rest.size(): order.append(rest.pop_front())
	else: order = fs
	var ms: Array = []
	if kind == "party":
		ms = party.duplicate()
		if ms.is_empty(): var k: Array = Match.MODS.keys(); while ms.size() < 2: var q: String = k[randi() % k.size()]; if not ms.has(q) and not (q in ["giant", "tiny"] and (ms.has("giant") or ms.has("tiny"))) and not (q in ["lowgrav", "highgrav"] and (ms.has("lowgrav") or ms.has("highgrav"))): ms.append(q)
	main.start_battle({"mode": "versus", "kind": kind, "arena": ar, "rounds": [1, 2, 3, 5][setup.rounds], "items": setup.items or kind in ["weapon", "party"], "drops": .28 if kind == "weapon" else 1.0, "mods": ms, "fighters": order}, [[0, "auto"]])
	if ms.size(): main.view.banner.emit(" + ".join(ms.slice(0, 2).map(func(q): return T.t(Match.MODS[q].name))), " + ".join(ms.slice(2).map(func(q): return T.t(Match.MODS[q].name))))

# ---------------------------------------------------------------- challenges
func _challenges(root: Control, _a) -> void:
	var v := UiKit.vbox(14); root.add_child(v); var hd := _header(v, T.t("Challenges"), "modes"); var n := UiKit.label("★ %d / %d" % [int(Save.stat("stars")), Challenges.ALL.size() * 3], 28, UiKit.ACC, true); hd.add_child(n); hd.move_child(n, 2)
	var g := UiKit.grid(4, 12); v.add_child(UiKit.scroll(g))
	for id in Challenges.ALL:
		var c: Dictionary = Challenges.ALL[id]; var st := int(Save.d.challenges.get(id, 0)); var p := UiKit.panel(UiKit.PANEL2 if st == 3 else UiKit.PANEL, 12); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(p); var q := UiKit.vbox(5); p.add_child(q)
		q.add_child(UiKit.label(T.t(c.name), 25, UiKit.ACC if st else UiKit.TXT, true)); q.add_child(UiKit.wrap(T.t(c.desc), 18)); q.add_child(UiKit.spacer())
		q.add_child(UiKit.label("★".repeat(st) + "☆".repeat(3 - st), 30, UiKit.ACC)); q.add_child(UiKit.wrap(goal_text(id), 16, UiKit.CYAN))
		q.add_child(UiKit.button(T.t("Play"), start_challenge.bind(id), "primary" if st == 0 else "normal", 22))

func goal_text(id: String) -> String:
	var c: Dictionary = Challenges.ALL[id]
	return "★ " + (T.t("Win") if not c.has("kos") else T.t("%d knockouts") % c.kos) + "   ★ " + T.t("within %d s") % c.time + "   ★ " + T.t("50% health left")

func start_challenge(id: String) -> void:
	var c := Challenges.config(id, me_cfg(0, 100), bot_cfg); main.start_battle(c, [[0, "auto"]]); main.hud.goal = goal_text(id)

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
		var ar := _arena_of(local)
		if ar == "": return
		main.start_battle({"mode": "versus", "kind": "local", "arena": ar, "rounds": [1, 2, 3, 5][local.rounds], "fighters": fs}, loc), "primary", 38))

func _boss(root: Control, _a) -> void:
	var v := UiKit.vbox(20); root.add_child(v); _header(v, T.t("Choose your boss"), "modes")
	var duo := [false]; var h := UiKit.hbox(14); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h)
	for id in BossBrain.BOSSES:
		if BossBrain.BOSSES[id].has("secret") and not Save.secret_arena(): continue
		var d: Dictionary = BossBrain.BOSSES[id]; var p := UiKit.panel(UiKit.PANEL, 16); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(p); var c := UiKit.vbox(8); p.add_child(c)
		var pr := Preview.new(); pr.cos = d.cos; pr.weapon = d.weapon; pr.scale_f = 1.6; pr.size_flags_vertical = Control.SIZE_EXPAND_FILL; pr.clip_contents = true; c.add_child(pr)
		c.add_child(UiKit.wrap(d.name, 23, UiKit.TXT)); c.add_child(UiKit.wrap(d.title, 18)); c.add_child(UiKit.label(("✔ " if (Save.d.stats.get("boss_ids", []) as Array).has(id) else "") + ArenaDB.ALL[d.arena].name, 17, UiKit.CYAN))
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
		main.start_battle({"mode": "versus", "kind": "cup", "cup": true, "arena": _rand_arena(), "rounds": 2, "fighters": [me_cfg(0), foe]}, [[0, "auto"]]), "primary", 32))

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
	if r.mode == "endless": title = "%s: %d" % [T.t("Knockouts"), int(r.kos)]; col = UiKit.CYAN if int(r.get("goal", 0)) == 0 or won else UiKit.RED
	if r.has("challenge"): title = T.t(Challenges.ALL[r.challenge].name) + ("" if won else ": " + T.t("not yet"))
	if r.mode == "survival": title = "%s: %d" % [T.t("Waves survived"), maxi(0, int(r.wave) - 1)]; col = UiKit.CYAN
	if main.locals.size() > 1 and r.mode == "versus":
		for p in r.players: if p.won: title = T.t("%s WINS") % p.name; col = UiKit.ACC
	var extra := []
	if cup:
		extra = cup_advance(won); if App.tournament.over: title = T.t("You won the cup!") if won else T.t("Knocked out of the cup")
	var good: bool = won or r.mode in ["survival", "endless"] and gain.get("recs", []).size() > 0
	Sfx.play("win" if won or r.mode == "survival" else "lose", 0, 0); Sfx.music("victory" if good else "defeat")
	# the fighter itself: celebrating, or not
	var pv := Preview.new(); pv.cos = Save.d.cos if main.locals.size() < 2 else _winner_cos(r); pv.weapon = Save.d.loadout[0] if good else "fists"; pv.scale_f = 2.6; pv.pose_name = str(pv.cos.get("victory", "cheer")) if good or main.locals.size() > 1 else "sad"; pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.get_parent().add_child(pv); pv.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE); pv.offset_left = 20; pv.offset_right = 400; root.get_parent().move_child(pv, 1)
	var tl := UiKit.label(title, 76, col, true); tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(tl)
	var g := UiKit.grid(5, 40); var cc := CenterContainer.new(); cc.add_child(g); v.add_child(cc)
	for s in ["", T.t("Damage"), T.t("Knockouts"), T.t("Hits"), T.t("Block")]: g.add_child(UiKit.label(s, 20, UiKit.DIM))
	for p in r.players:
		if p.boss == "" or true:
			g.add_child(UiKit.label(("★ " if p.won else "") + str(p.name) + ("  (bot)" if p.bot and p.boss == "" else ""), 25, Color(CosmeticDB.COLORS[int(p.color)]).lightened(.15)))
			for k in ["dmg", "kos", "hits", "blocks"]: g.add_child(UiKit.label(str(int(p.stats[k])), 25))
	if int(gain.get("stars", -1)) >= 0: _center(v, "★".repeat(gain.stars) + "☆".repeat(3 - gain.stars), UiKit.ACC, 54); _center(v, goal_text(r.challenge) + "   (%d s)" % int(r.time_all), UiKit.DIM, 20)
	for x in gain.get("recs", []): _center(v, "%s: %s %d" % [T.t("New record"), T.t(x[0]), x[1]], UiKit.CYAN)
	if str(gain.get("rank", "")) != "": _center(v, T.t("New rank: %s") % T.t(gain.rank), UiKit.GREEN, 34)
	if gain.get("xp", 0) > 0:
		var h := UiKit.hbox(36); h.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(h); h.add_child(UiKit.label("+%d XP" % gain.xp, 34, UiKit.CYAN, true)); h.add_child(UiKit.label("+%d ●" % gain.coins, 34, UiKit.ACC, true))
		if gain.up > 0: _center(v, T.t("Level up! You reached level %d") % gain.up, UiKit.GREEN); Sfx.play("levelup")
	for x in gain.get("ach", []) + extra: _center(v, T.t("Achievement: %s") % T.t(x), UiKit.ACC)
	var bh := UiKit.hbox(18); bh.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(bh)
	if a.get("online", false): bh.add_child(UiKit.button(T.t("Rematch"), main.online.after_results, "primary", 32))
	elif cup: bh.add_child(UiKit.button(T.t("Next match") if not App.tournament.over else T.t("Tournament"), main.go.bind("cup"), "primary", 32))
	else: bh.add_child(UiKit.button(T.t("Play again"), func(): _again(), "primary", 32))
	if r.has("challenge"): bh.add_child(UiKit.button(T.t("Challenges"), main.go.bind("challenges"), "cyan", 32))
	if not a.get("online", false): bh.add_child(UiKit.button(T.t("Main menu"), main.go.bind("menu"), "normal", 32))

func _winner_cos(r: Dictionary) -> Dictionary:
	for p in r.players: if p.won and p.idx < main.cur_cfg.fighters.size(): return main.cur_cfg.fighters[p.idx].cosmetics
	return Save.d.cos

func _again() -> void:
	main.start_battle(main.cur_cfg, main.locals)
	if main.cur_cfg.has("challenge"): main.hud.goal = goal_text(main.cur_cfg.challenge)

func _center(v: Control, s: String, c: Color, sz := 26) -> void: var l := UiKit.label(s, sz, c); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)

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
	var th := HFlowContainer.new(); th.add_theme_constant_override("h_separation", 8); th.add_theme_constant_override("v_separation", 6); body.add_child(th)
	for s in [["skin", "Skin"], ["head", "Head"], ["eyes", "Eyes"], ["face", "Face"], ["hat", "Hat"], ["acc", "Accessory"], ["trail", "Trail"], ["aura", "Aura"], ["wskin", "Weapon skin"], ["victory", "Victory"], ["vfx", "Victory effect"], ["death", "Knockout effect"]]: th.add_child(UiKit.button(T.t(s[1]), func(): look_slot = s[0]; main.go("locker"), "cyan" if look_slot == s[0] else "ghost", 19))
	var g := UiKit.grid(4, 12); body.add_child(UiKit.scroll(g))
	for id in CosmeticDB.SLOTS[look_slot]:
		var it: Dictionary = CosmeticDB.SLOTS[look_slot][id]; var own := Save.owns(look_slot, id); var on: bool = Save.d.cos[look_slot] == id
		var p := UiKit.panel(UiKit.PANEL2 if on else UiKit.PANEL, 10); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(p); var c := UiKit.vbox(6); p.add_child(c)
		c.add_child(_cos_preview(look_slot, id)); c.add_child(UiKit.label(T.t(it.name), 20))
		var need := int(it.price) < 0 and not own
		var b := UiKit.button(T.t("Equipped") if on else (T.t("Equip") if own else (T.t(NEEDS[it.need]) if need else "● %d" % it.price)), func():
			if not Save.owns(look_slot, id) and not Save.buy(look_slot, id): Sfx.play("back"); return
			if not own: Sfx.play("coin")
			Save.d.cos[look_slot] = id; Save.store(); main.go("locker"), "primary" if on else "normal", 20 if not need else 15)
		b.disabled = not own and (need or int(Save.d.coins) < int(it.price)); c.add_child(b)

const NEEDS := {"secret_char": "Beat the secret fighter", "eraser": "Beat the secret boss"}

func _cos_preview(slot: String, id: String) -> Control:
	if slot in ["death", "vfx"]: var e := EffectPreview.new(); e.kind = id; e.custom_minimum_size = Vector2(150, 150); return e
	var q := Preview.new(); q.cos = Save.d.cos.duplicate(); q.cos[slot] = id; q.scale_f = 1.05 if slot != "head" else 1.35; q.custom_minimum_size = Vector2(150, 150); q.clip_contents = true
	if slot == "victory": q.pose_name = id
	if slot == "head": q.cos.hat = "none"
	if slot == "wskin": q.weapon = Save.d.loadout[0]
	return q

func _weapons(body: Control, left: Control) -> void:
	var w: Dictionary = WeaponDB.ALL[sel_weapon]; var info := UiKit.vbox(6); left.add_child(info)
	info.add_child(UiKit.label(w.name if not w.has("secret") or Save.d.weapons.has(sel_weapon) else "???", 30, Color(w.color).lightened(.2), true))
	for s in [["Damage", float(w.dmg) * float(w.get("pellets", 1)) / 30.0], ["Speed", clampf(.28 / float(w.cd), .08, 1)], ["Reach", float(w.reach) / 110.0 if not w.has("proj") else 1.0], ["Knockback", float(w.kb) / 2.2]]:
		var h := UiKit.hbox(8); var l := UiKit.label(T.t(s[0]), 19, UiKit.DIM); l.custom_minimum_size.x = 130; h.add_child(l); var b := UiKit.bar(clampf(s[1], 0, 1), UiKit.ACC, 250); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b); info.add_child(h)
	if Save.d.weapons.has(sel_weapon):
		var h := UiKit.hbox(8); info.add_child(h)
		for i in 2: var b := UiKit.button(T.t("Slot %d" % (i + 1)), func(): var l: Array = Save.d.loadout; if l[1 - i] == sel_weapon: l[1 - i] = l[i]; l[i] = sel_weapon; Save.store(); main.go("locker"), "primary" if Save.d.loadout[i] == sel_weapon else "normal", 22); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
	elif w.has("secret"): info.add_child(UiKit.wrap(T.t("Hidden in crates and barrels. Pick it up once and it is yours."), 20, UiKit.CYAN, 380))
	else:
		var u: Array = w.unlock; var b := UiKit.button("%s  ● %d" % [T.t("Buy"), u[1]] if Save.level() >= u[0] else T.t("Needs level %d") % u[0], func(): if Save.buy_weapon(sel_weapon): Sfx.play("coin"); main.go("locker"), "primary", 24); b.disabled = Save.level() < u[0] or int(Save.d.coins) < u[1]; info.add_child(b)
	var g := UiKit.grid(5, 10); body.add_child(UiKit.scroll(g))
	for id in WeaponDB.ids():
		var sec: bool = WeaponDB.ALL[id].has("secret"); var own: bool = Save.d.weapons.has(id); var b := UiKit.button("", func(): sel_weapon = id; main.go("locker"), "normal"); b.custom_minimum_size = Vector2(150, 148); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.accessibility_name = WeaponDB.ALL[id].name; g.add_child(b)
		if id == sel_weapon: b.add_theme_stylebox_override("normal", UiKit.box(UiKit.PANEL2, .06, 8, 8, UiKit.ACC, 4))
		else: b.add_theme_stylebox_override("normal", UiKit.box(UiKit.PANEL2 if own else UiKit.PANEL, .06, 8, 8))
		var c := UiKit.vbox(0); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(c)
		var p := Preview.new(); p.only_weapon = true; p.weapon = id; p.size_flags_vertical = Control.SIZE_EXPAND_FILL; p.mouse_filter = Control.MOUSE_FILTER_IGNORE; if not own: p.modulate = Color(1, 1, 1, .4) if not sec else Color(0, 0, 0, .8)
		c.add_child(p); var l := UiKit.label(WeaponDB.ALL[id].name if own else "???" if sec else "Lv %d  ● %d" % [WeaponDB.ALL[id].unlock[0], WeaponDB.ALL[id].unlock[1]], 17, UiKit.TXT if own else UiKit.DIM); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.clip_text = true; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(l)

func _style(body: Control) -> void:
	var g := UiKit.grid(2, 14); body.add_child(UiKit.scroll(g))
	for id in CosmeticDB.STYLES:
		var s: Dictionary = CosmeticDB.STYLES[id]; var ok: bool = Save.level() >= int(s.level); var on: bool = Save.d.cos.style == id
		var p := UiKit.panel(UiKit.PANEL2 if on else UiKit.PANEL, 18); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(p); var c := UiKit.vbox(6); p.add_child(c)
		c.add_child(UiKit.label(s.name, 30, UiKit.ACC, true)); c.add_child(UiKit.label(T.t(s.special), 23, UiKit.CYAN)); c.add_child(UiKit.wrap(s.desc, 20))
		var b := UiKit.button(T.t("Equipped") if on else (T.t("Equip") if ok else T.t("Needs level %d") % s.level), func(): Save.d.cos.style = id; Save.store(); main.go("locker"), "primary" if on else "normal", 22); b.disabled = not ok; c.add_child(b)

# ---------------------------------------------------------------- progress
func _progress(root: Control, _a) -> void:
	var v := UiKit.vbox(14); root.add_child(v); var hd := _header(v, T.t("Progress"))
	for q in [["missions", "Missions"], ["achievements", "Achievements"], ["stats", "Statistics"], ["history", "Battles"]]:
		var b := UiKit.button(T.t(q[1]), func(): prog_tab = q[0]; main.go("progress"), "primary" if prog_tab == q[0] else "normal", 21); hd.add_child(b); hd.move_child(b, hd.get_child_count() - 2)
	match prog_tab:
		"missions": _missions(v)
		"achievements":
			v.add_child(UiKit.label("%d / %d" % [Save.d.ach.size(), Save.ACHIEVEMENTS.size()], 26, UiKit.ACC, true)); var ag := UiKit.grid(3, 10); v.add_child(UiKit.scroll(ag))
			for id in Save.ACHIEVEMENTS:
				var x: Array = Save.ACHIEVEMENTS[id]; var got: bool = Save.d.ach.has(id); var p := UiKit.panel(UiKit.PANEL2 if got else UiKit.PANEL, 12); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ag.add_child(p); var c := UiKit.vbox(3); p.add_child(c)
				c.add_child(UiKit.label(("★ " if got else "") + T.t(x[0]), 23, UiKit.ACC if got else UiKit.TXT)); c.add_child(UiKit.wrap("%s   ● %d" % [T.t(x[1]), x[4]], 18)); c.add_child(UiKit.bar(clampf(Save.stat(x[2]) / x[3], 0, 1), UiKit.CYAN, 200, 8))
		"stats":
			var g := UiKit.grid(4, 12); v.add_child(UiKit.scroll(g))
			var rows := [["Wins", "wins"], ["Losses", "losses"], ["Battles", "games"], ["Knockouts", "kos"], ["Damage", "damage"], ["Hits", "hits"], ["Headshots", "headshots"], ["Blocks", "blocks"], ["Counterattacks", "counters"], ["Throws", "throws"], ["Kicks", "kicks"], ["Uppercuts", "uppercut"], ["Win streak now", "_streak"], ["Best streak", "best_streak"], ["Best wave", "best_wave"], ["Best Endless run", "best_endless"], ["Most knockouts in one battle", "best_kos"], ["Most damage in one battle", "best_dmg"], ["Bosses beaten", "bosses"], ["Cups", "cups"], ["Challenge stars", "stars"], ["Secret weapons", "secrets"], ["Online battles", "online"]]
			for b in BossBrain.BOSSES: if Save.d.stats.has("bt_" + b): rows.append(["Fastest: %s", "bt_" + b, BossBrain.BOSSES[b].name])
			for s in rows:
				var p := UiKit.panel(UiKit.PANEL, 12); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(p); var c := UiKit.vbox(0); p.add_child(c)
				c.add_child(UiKit.wrap(T.t(s[0]) if s.size() < 3 else T.t(s[0]) % s[2], 18)); c.add_child(UiKit.label(str(int(Save.d.streak)) if s[1] == "_streak" else (str(int(Save.stat(s[1]))) if s.size() < 3 else "%.1f s" % Save.stat(s[1])), 32, UiKit.TXT, true))
			var fav := ""; var fn := 0
			for k in Save.d.stats: if str(k).begins_with("w_") and WeaponDB.ALL.has(str(k).substr(2)) and int(Save.d.stats[k]) > fn: fn = int(Save.d.stats[k]); fav = str(k).substr(2)
			if fav != "": var p := UiKit.panel(UiKit.PANEL, 12); g.add_child(p); var c := UiKit.vbox(0); p.add_child(c); c.add_child(UiKit.wrap(T.t("Favourite weapon"), 18)); c.add_child(UiKit.label(WeaponDB.ALL[fav].name, 26, UiKit.ACC, true))
		"history":
			var l := UiKit.vbox(6); v.add_child(UiKit.scroll(l))
			if Save.d.history.is_empty(): l.add_child(UiKit.label(T.t("No battles yet"), 24, UiKit.DIM))
			for x in Save.d.history:
				var p := UiKit.panel(UiKit.PANEL, 9); l.add_child(p); var h := UiKit.hbox(20); p.add_child(h); var run: bool = x.mode in ["survival", "endless"]
				var a := UiKit.label(T.t("Victory!") if x.won else (T.t("Defeat") if not run else str(int(x.n))), 23, UiKit.GREEN if x.won else (UiKit.CYAN if run else UiKit.RED), true); a.custom_minimum_size.x = 160; h.add_child(a)
				var m := UiKit.label(T.t(MODE_NAMES.get(x.mode, "Classic")), 22); m.custom_minimum_size.x = 270; h.add_child(m); var ar := UiKit.label(ArenaDB.get_a(x.arena).name, 20, UiKit.DIM); ar.custom_minimum_size.x = 300; h.add_child(ar)
				h.add_child(UiKit.label("%d KO   %d %s" % [int(x.kos), int(x.dmg), T.t("Damage").to_lower()], 21)); h.add_child(UiKit.spacer()); h.add_child(UiKit.label(Time.get_datetime_string_from_unix_time(int(x.t) + int(Time.get_time_zone_from_system().bias) * 60).replace("T", "  ").left(17), 18, UiKit.DIM))

const MODE_NAMES := {"classic": "Classic", "versus": "Classic", "team": "Team Battle", "weapon": "Weapon Battle", "party": "Mayhem Party", "cup": "Tournament", "local": "Local Multiplayer", "survival": "Survival", "endless": "Endless", "boss": "Boss Fights", "online": "Online", "challenge": "Challenges"}

func _missions(v: Control) -> void:
	var h := UiKit.hbox(24); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h)
	for col in [["Missions today", Save.d.daily, Save.MISSIONS, "claim", UiKit.GREEN], ["Missions this week", Save.d.weekly, Save.WEEKLY, "claim_weekly", UiKit.CYAN]]:
		var a := UiKit.vbox(12); a.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(a); a.add_child(UiKit.label(T.t(col[0]) + ("   (" + T.t("%d days left") % Save.week_days_left() + ")" if col[3] == "claim_weekly" else ""), 28, UiKit.ACC, true))
		for id in col[1].m:
			var m: Array = col[2][id]; var n: float = minf(col[1].m[id], m[2]); var p := UiKit.panel(UiKit.PANEL, 14); a.add_child(p); var r := UiKit.hbox(14); p.add_child(r); var c := UiKit.vbox(6); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(c)
			c.add_child(UiKit.label("%s   %d/%d" % [T.t(m[0]), int(n), m[2]], 22)); c.add_child(UiKit.bar(n / m[2], col[4], 260))
			var cl: bool = col[1].claimed.has(id); var b := UiKit.button(T.t("Claimed") if cl else "● %d" % m[3], func(): if Save.call(col[3], id): Sfx.play("coin"); main.go("progress"), "primary", 22); b.disabled = cl or n < m[2]; r.add_child(b)
	var rp := UiKit.panel(UiKit.PANEL, 16); v.add_child(rp); var rh := UiKit.hbox(14); rp.add_child(rh); var lv := Save.level()
	for i in Save.RANKS.size():
		var q: Array = Save.RANKS[i]; var c := UiKit.vbox(0); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; rh.add_child(c); var l := UiKit.label(T.t(q[1]), 21, Color(q[2]) if lv >= q[0] else Color(UiKit.DIM, .5), true); c.add_child(l); c.add_child(UiKit.label("Lv %d" % q[0], 16, UiKit.DIM))

# ---------------------------------------------------------------- shop
func _shop(root: Control, _a) -> void:
	var v := UiKit.vbox(12); root.add_child(v); _header(v, T.t("Shop")); v.add_child(UiKit.label(T.t("Everything costs coins you earn by playing. There is nothing to buy with real money."), 19, UiKit.DIM))
	var th := HFlowContainer.new(); th.add_theme_constant_override("h_separation", 8); th.add_theme_constant_override("v_separation", 6); v.add_child(th)
	for s in [["offers", "Today's offers"], ["weapons", "Weapons"], ["skin", "Skin"], ["head", "Head"], ["hat", "Hat"], ["acc", "Accessory"], ["eyes", "Eyes"], ["face", "Face"], ["trail", "Trail"], ["aura", "Aura"], ["wskin", "Weapon skin"], ["victory", "Victory"], ["vfx", "Victory effect"], ["death", "Knockout effect"]]: th.add_child(UiKit.button(T.t(s[1]), func(): shop_tab = s[0]; main.go("shop"), "cyan" if shop_tab == s[0] else "ghost", 19))
	var g := UiKit.grid(5 if shop_tab != "offers" else 4, 12); v.add_child(UiKit.scroll(g)); var empty := true
	var card := func(pv: Control, nm: String, price: int, old: int, own: bool, lock: String, cb: Callable):
		var p := UiKit.panel(UiKit.PANEL2 if own else UiKit.PANEL, 12); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(p); var c := UiKit.vbox(6); p.add_child(c); pv.custom_minimum_size = Vector2(150, 250 if shop_tab == "offers" else 150); c.add_child(pv); c.add_child(UiKit.label(nm, 22))
		if old > 0: c.add_child(UiKit.label(T.t("Usually %d") % old, 17, UiKit.DIM))
		var b := UiKit.button(T.t("Owned") if own else (lock if lock != "" else "● %d" % price), func(): if cb.call(): Sfx.play("coin"); main.go("shop"), "primary", 22); b.disabled = own or lock != "" or int(Save.d.coins) < price; c.add_child(b)
	if shop_tab == "offers":
		for o in Save.offers():
			empty = false; var pv := _cos_preview(o[0], o[1])
			if pv is Preview: pv.scale_f = 1.9
			card.call(pv, T.t(CosmeticDB.SLOTS[o[0]][o[1]].name), o[2], int(CosmeticDB.SLOTS[o[0]][o[1]].price), Save.owns(o[0], o[1]), "", Save.buy_offer.bind(o))
	elif shop_tab == "weapons":
		for id in WeaponDB.fair():
			if Save.d.weapons.has(id): continue
			empty = false; var pv := Preview.new(); pv.only_weapon = true; pv.weapon = id; var u: Array = WeaponDB.ALL[id].unlock; card.call(pv, WeaponDB.ALL[id].name, int(u[1]), 0, false, "" if Save.level() >= u[0] else T.t("Needs level %d") % u[0], Save.buy_weapon.bind(id))
	else:
		for id in CosmeticDB.SLOTS[shop_tab]:
			var it: Dictionary = CosmeticDB.SLOTS[shop_tab][id]
			if Save.owns(shop_tab, id) or int(it.price) < 0: continue
			empty = false; card.call(_cos_preview(shop_tab, id), T.t(it.name), int(it.price), 0, false, "", Save.buy.bind(shop_tab, id))
	if empty: g.add_child(UiKit.label(T.t("You own everything here"), 26, UiKit.GREEN))

func _leaderboard(root: Control, _a) -> void:
	var v := UiKit.vbox(14); root.add_child(v); var hd := _header(v, T.t("Leaderboard"))
	for q in [["wins", "Wins"], ["best_wave", "Survival"], ["best_endless", "Endless"], ["elo", "Ranked"], ["level", "Level"]]: var b := UiKit.button(T.t(q[1]), func(): lb_board = q[0]; main.go("leaderboard"), "primary" if lb_board == q[0] else "normal", 22); hd.add_child(b); hd.move_child(b, hd.get_child_count() - 2)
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
	_row(a, T.t("Lower graphics automatically"), UiKit.toggle(s.autoq, func(x): s.autoq = x; ap.call()))
	var fo := App.fps_options(); _row(a, T.t("Frame rate"), UiKit.cycler(fo.map(func(x): return "%d FPS" % x), maxi(0, fo.find(int(s.fps))), func(i): s.fps = fo[i]; ap.call()))
	_row(a, T.t("Overall volume"), UiKit.slider(s.master, 0, 1, func(x): s.master = x; ap.call())); _row(a, T.t("Music"), UiKit.slider(s.music, 0, 1, func(x): s.music = x; ap.call())); _row(a, T.t("Menu sounds"), UiKit.slider(s.ui, 0, 1, func(x): s.ui = x; ap.call(); Sfx.play("click"))); _row(a, T.t("Sound"), UiKit.slider(s.sfx, 0, 1, func(x): s.sfx = x; ap.call(); Sfx.play("hit")))
	_row(a, T.t("Screen shake"), UiKit.slider(s.shake, 0, 1.5, func(x): s.shake = x; ap.call())); _row(a, T.t("Vibration"), UiKit.toggle(s.vibrate, func(x): s.vibrate = x; ap.call()))
	_row(a, T.t("Damage numbers"), UiKit.toggle(s.numbers, func(x): s.numbers = x; ap.call())); _row(a, T.t("Show FPS"), UiKit.toggle(s.show_fps, func(x): s.show_fps = x; ap.call()))
	var lk := Tr.LANGS.keys(); _row(b, T.t("Language"), UiKit.cycler(Tr.LANGS.values(), lk.find(Tr.lang), func(i): Tr.lang = lk[i]; s.lang = lk[i]; ap.call(); main.go("settings")))
	_row(b, T.t("Camera distance"), UiKit.cycler([T.t("Far"), T.t("Normal"), T.t("Close")], [.85, 1.0, 1.18].find(float(s.zoom)) if float(s.zoom) in [.85, 1.0, 1.18] else 1, func(i): s.zoom = [.85, 1.0, 1.18][i]; ap.call()))
	var ly := ["two", "arcade", "small", "one_right", "one_left"]; _row(b, T.t("Touch controls"), UiKit.cycler([T.t("Two hands"), T.t("Arcade"), T.t("Small phone"), T.t("One hand, right"), T.t("One hand, left")], ly.find(s.ctl_layout), func(i): s.ctl_layout = ly[i]; s.ctl_pos = {}; ap.call()))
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

## New version: read what changed, then Skip or OK. Everything happens in the game; only Android's own question is on top.
func update_dialog(r: Dictionary) -> Control:
	var v := UiKit.vbox(14); v.custom_minimum_size.x = 760; v.add_child(UiKit.label(T.t("Update available"), 44, UiKit.ACC, true))
	v.add_child(UiKit.label(T.t("Version %s is out. You have %s.") % [r.version, App.VERSION], 25))
	var notes := str(r.get("changelog_nl", "")) if T.lang == "nl" and str(r.get("changelog_nl", "")) != "" else str(r.get("changelog", ""))
	var s := UiKit.scroll(UiKit.wrap(notes.replace("## ", ""), 21)); s.custom_minimum_size = Vector2(700, 270); v.add_child(s)
	var up := Updater.new(); v.add_child(up)
	var info := UiKit.wrap("", 21, UiKit.DIM, 700); v.add_child(info); var bar := ProgressBar.new(); bar.custom_minimum_size.y = 26; bar.max_value = 1.0; bar.step = 0.001; bar.show_percentage = false
	bar.add_theme_stylebox_override("background", UiKit.box(UiKit.PANEL2, 0.0, 8, 0)); bar.add_theme_stylebox_override("fill", UiKit.box(UiKit.CYAN, 0.0, 8, 0)); v.add_child(bar)
	var h := UiKit.hbox(16); v.add_child(h)
	var skip := UiKit.button(T.t("Skip"), func(): up.cancel(); Save.d.skip_update = int(r.version_code); Save.store(false); main.close_dialog(), "normal", 30)
	var ok := UiKit.button("OK", func(): if up.state == Updater.READY: up.install() else: up.start(r), "primary", 30)
	for b in [skip, ok]: b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
	var draw := func():
		bar.visible = up.state in [Updater.LOADING, Updater.READY]; bar.value = up.part; ok.disabled = up.state == Updater.LOADING; ok.text = "OK"; skip.text = T.t("Skip")
		match up.state:
			Updater.IDLE: info.text = T.t("The new version is %d MB. Your progress stays saved.") % ceili(float(r.get("size", 0)) / 1048576.0)
			Updater.LOADING: info.text = T.t("Downloading: %d%%") % int(up.part * 100); skip.text = T.t("Cancel")
			Updater.READY: info.text = T.t("Ready. Android asks if you want to install it. The first time you have to allow this game to install updates. If the game closes, open it again and tap OK.") if OS.has_feature("android") else T.t("Ready. The game restarts."); ok.text = T.t("Install")
			Updater.FAILED: info.text = T.t(up.error); ok.text = T.t("Try again")
	up.changed.connect(draw); draw.call(); return v
