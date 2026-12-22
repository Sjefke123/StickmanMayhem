extends Node
## Player progress. Written to user://save.json (atomically, with a backup) and mirrored to the account when signed in.

signal changed

const PATH := "user://save.json"
const VERSION := 1
var d := {}

const ACHIEVEMENTS := {
	"first_win": ["First Blood", "Win a battle", "wins", 1, 50], "win_25": ["Regular Menace", "Win 25 battles", "wins", 25, 250], "win_100": ["Mayhem Machine", "Win 100 battles", "wins", 100, 1000],
	"ko_10": ["Lights Out", "Score 10 knockouts", "kos", 10, 60], "ko_250": ["Knockout Artist", "Score 250 knockouts", "kos", 250, 600],
	"dmg_10k": ["Heavy Hitter", "Deal 10,000 damage", "damage", 10000, 400], "head_50": ["Bonk", "Land 50 headshots", "headshots", 50, 200],
	"block_50": ["Brick Wall", "Block 50 attacks", "blocks", 50, 200], "wave_5": ["Still Standing", "Reach wave 5 in Survival", "best_wave", 5, 150], "wave_15": ["Last Stick", "Reach wave 15 in Survival", "best_wave", 15, 800],
	"boss_1": ["Giant Slayer", "Defeat a boss", "bosses", 1, 200], "boss_all": ["Clean Sweep", "Defeat every boss", "boss_unique", 5, 1200],
	"cup_1": ["Champion", "Win a tournament", "cups", 1, 400], "streak_5": ["On Fire", "Win 5 battles in a row", "best_streak", 5, 300],
	"online_1": ["Hello World", "Finish an online battle", "online", 1, 150], "arsenal": ["Arsenal", "Unlock 15 weapons", "weapons_owned", 15, 500],
}
const MISSIONS := {
	"win3": ["Win 3 battles", "wins", 3, 120], "ko8": ["Score 8 knockouts", "kos", 8, 100], "dmg800": ["Deal 800 damage", "damage", 800, 110], "head5": ["Land 5 headshots", "headshots", 5, 90],
	"block6": ["Block 6 attacks", "blocks", 6, 80], "waves6": ["Clear 6 survival waves", "waves", 6, 130], "boss1": ["Defeat a boss", "bosses", 1, 150], "play4": ["Finish 4 battles", "games", 4, 80], "hits60": ["Land 60 hits", "hits", 60, 100],
}

func _ready() -> void:
	load_all(); d.runs = int(d.runs) + 1; store(false); print("sm: save loaded runs=", d.runs)

func defaults() -> Dictionary:
	return {"v": VERSION, "runs": 0, "name": "Player%d" % (randi() % 9000 + 1000), "xp": 0, "coins": 200, "cos": CosmeticDB.DEFAULT.duplicate(), "owned": [], "weapons": ["fists", "sword", "dagger", "bow"], "loadout": ["sword", "bow"],
		"stats": {}, "ach": [], "daily": {"day": "", "m": {}, "claimed": [], "login": ""}, "streak": 0, "login_streak": 0, "token": "", "user": "", "updated": 0, "tutorial": false, "seen_version": 0,
		"settings": {"quality": 2, "fps": 60, "music": 0.7, "sfx": 0.9, "shake": 1.0, "vibrate": true, "lang": "", "numbers": true, "server": "", "show_fps": false, "ctl_scale": 1.0, "ctl_alpha": 0.6, "ctl_pos": {}, "ctl_layout": "two", "autofire": true}}

func load_all() -> void:
	d = defaults()
	for p in [PATH, PATH + ".bak"]:
		if FileAccess.file_exists(p):
			var j = JSON.parse_string(FileAccess.get_file_as_string(p))
			if j is Dictionary and j.has("xp"):
				merge_into(d, j)
				break
	d.cos = CosmeticDB.sanitize(d.cos)
	_roll_daily()

func merge_into(a: Dictionary, b: Dictionary) -> void:
	for k in b:
		if a.has(k) and a[k] is Dictionary and b[k] is Dictionary and not (k in ["m", "stats", "ctl_pos"]): merge_into(a[k], b[k])
		else: a[k] = b[k]

func store(sync := true) -> void:
	d.updated = int(Time.get_unix_time_from_system())
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null: push_warning("Cannot write save"); return
	f.store_string(JSON.stringify(d)); f.close()
	var dir := DirAccess.open("user://")
	if dir.file_exists("save.json"):
		if dir.file_exists("save.json.bak"): dir.remove("save.json.bak")
		dir.rename("save.json", "save.json.bak")
	dir.rename("save.json.tmp", "save.json")
	changed.emit()
	if sync and d.token != "": Api.push_save()

## What goes to the account: everything except device settings and the session token.
func cloud_blob() -> Dictionary:
	var c: Dictionary = d.duplicate(true)
	for k in ["settings", "token", "user"]: c.erase(k)
	return c

## Newest progress wins, but nothing that was unlocked is ever lost.
func apply_cloud(c: Dictionary) -> void:
	if c.is_empty() or not c.has("xp"): return
	var mine := cloud_blob()
	if int(c.get("xp", 0)) > int(d.xp): merge_into(d, c)
	for k in ["owned", "weapons", "ach"]:
		for x in mine[k] + c.get(k, []): if not d[k].has(x): d[k].append(x)
	d.cos = CosmeticDB.sanitize(d.cos)
	store(false)

# levels ---------------------------------------------------------------
func xp_for(l: int) -> int: return 60 * (l - 1) * (l + 2) / 2
func level() -> int:
	var l := 1
	while int(d.xp) >= xp_for(l + 1) and l < 99: l += 1
	return l
func level_frac() -> float:
	var l := level()
	return clampf(float(int(d.xp) - xp_for(l)) / maxf(1.0, xp_for(l + 1) - xp_for(l)), 0.0, 1.0)

func stat(k: String) -> float:
	match k:
		"weapons_owned": return d.weapons.size()
		"boss_unique": return (d.stats.get("boss_ids", []) as Array).size()
	return float(d.stats.get(k, 0))

func bump(k: String, n: float) -> void:
	d.stats[k] = float(d.stats.get(k, 0)) + n
	if d.daily.m.has(k): pass
	for id in d.daily.m:
		if MISSIONS[id][1] == k: d.daily.m[id] = float(d.daily.m[id]) + n

func _roll_daily() -> void:
	var day := Time.get_date_string_from_system()
	if d.daily.day == day: return
	var r := RandomNumberGenerator.new(); r.seed = hash(day)
	var pool := MISSIONS.keys(); var m := {}
	while m.size() < 3: m[pool[r.randi() % pool.size()]] = 0
	d.daily.day = day; d.daily.m = m; d.daily.claimed = []

## Daily login reward; returns coins or 0.
func daily_login() -> int:
	_roll_daily()
	var day := Time.get_date_string_from_system()
	if d.daily.login == day: return 0
	var y := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(day)) - 86400)
	d.login_streak = int(d.login_streak) + 1 if d.daily.login == y else 1
	d.daily.login = day
	var c := 40 + 15 * mini(int(d.login_streak), 7)
	d.coins = int(d.coins) + c
	store()
	return c

func claim(id: String) -> bool:
	if not d.daily.m.has(id) or d.daily.claimed.has(id) or float(d.daily.m[id]) < MISSIONS[id][2]: return false
	d.daily.claimed.append(id); d.coins = int(d.coins) + int(MISSIONS[id][3]); d.xp = int(d.xp) + 40
	store()
	return true

func owns(slot: String, id: String) -> bool:
	return int(CosmeticDB.SLOTS[slot][id].price) == 0 or d.owned.has(slot + ":" + id)

func buy(slot: String, id: String) -> bool:
	var p := int(CosmeticDB.SLOTS[slot][id].price)
	if owns(slot, id) or int(d.coins) < p: return false
	d.coins = int(d.coins) - p; d.owned.append(slot + ":" + id); store()
	return true

func buy_weapon(id: String) -> bool:
	var u: Array = WeaponDB.ALL[id].unlock
	if d.weapons.has(id) or level() < u[0] or int(d.coins) < u[1]: return false
	d.coins = int(d.coins) - int(u[1]); d.weapons.append(id); _achievements(); store()
	return true

## Applies a finished match. me = this player's entry from Match.result().
func after_match(r: Dictionary, me: Dictionary, online := false) -> Dictionary:
	_roll_daily()
	var l0 := level()
	var s: Dictionary = me.stats
	var won: bool = me.won
	bump("games", 1); bump("kos", s.kos); bump("damage", s.dmg); bump("hits", s.hits); bump("headshots", s.headshots); bump("blocks", s.blocks)
	for w in s.weapons: d.stats["w_" + w] = int(d.stats.get("w_" + w, 0)) + int(s.weapons[w])
	var xp := 15 + int(s.dmg * 0.12) + int(s.kos) * 8
	var coins := 5 + int(s.kos) * 4 + int(s.dmg * 0.03)
	match r.mode:
		"survival":
			var w := maxi(0, int(r.wave) - 1)
			bump("waves", w); d.stats["best_wave"] = maxi(int(d.stats.get("best_wave", 0)), int(r.wave))
			xp += w * 14; coins += w * 11
		"practice": xp = 0; coins = 0
		_:
			if won:
				bump("wins", 1); xp += 45; coins += 35
				d.streak = int(d.streak) + 1
				d.stats["best_streak"] = maxi(int(d.stats.get("best_streak", 0)), int(d.streak))
				coins += mini(int(d.streak), 10) * 3
			else: bump("losses", 1); d.streak = 0
			if r.mode == "boss" and won:
				bump("bosses", 1); xp += 80; coins += 90
				var b: Array = d.stats.get("boss_ids", [])
				for p in r.players: if p.boss != "" and not b.has(p.boss): b.append(p.boss)
				d.stats["boss_ids"] = b
	if online: bump("online", 1); xp = int(xp * 1.3)
	d.xp = int(d.xp) + xp; d.coins = int(d.coins) + coins
	var ach := _achievements()
	var l1 := level()
	if l1 > l0: d.coins = int(d.coins) + (l1 - l0) * 50
	store()
	return {"xp": xp, "coins": coins, "ach": ach, "up": l1 if l1 > l0 else 0}

func cup_won() -> Array:
	bump("cups", 1); d.coins = int(d.coins) + 250; d.xp = int(d.xp) + 200
	var a := _achievements(); store(); return a

func _achievements() -> Array:
	var got := []
	for id in ACHIEVEMENTS:
		if not d.ach.has(id) and stat(ACHIEVEMENTS[id][2]) >= ACHIEVEMENTS[id][3]:
			d.ach.append(id); d.coins = int(d.coins) + int(ACHIEVEMENTS[id][4]); got.append(ACHIEVEMENTS[id][0])
	return got

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not d.is_empty(): store(false)
