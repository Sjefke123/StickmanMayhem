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
	"boss_1": ["Giant Slayer", "Defeat a boss", "bosses", 1, 200], "boss_all": ["Clean Sweep", "Defeat every boss", "boss_unique", 6, 1200],
	"cup_1": ["Champion", "Win a tournament", "cups", 1, 400], "streak_5": ["On Fire", "Win 5 battles in a row", "best_streak", 5, 300],
	"online_1": ["Hello World", "Finish an online battle", "online", 1, 150], "arsenal": ["Arsenal", "Unlock 15 weapons", "weapons_owned", 15, 500],
	"throw_25": ["Special Delivery", "Throw 25 fighters or weapons", "throws", 25, 200], "kick_40": ["Legwork", "Land 40 sweeps and flying kicks", "kicks", 40, 200], "upper_25": ["Going Up", "Land 25 uppercuts", "uppercut", 25, 200],
	"counter_10": ["Not Today", "Land 10 counterattacks", "counters", 10, 250], "endless_30": ["No Brakes", "30 knockouts in one Endless run", "best_endless", 30, 300], "endless_80": ["Unstoppable", "80 knockouts in one Endless run", "best_endless", 80, 1000],
	"stars_12": ["Stargazer", "Earn 12 challenge stars", "stars", 12, 400], "stars_all": ["Perfectionist", "Earn every challenge star", "stars", 48, 2500], "party_10": ["Life of the Party", "Finish 10 Mayhem battles", "party", 10, 250],
	"secret_1": ["Curious", "Find a secret weapon", "secrets", 1, 300], "secret_all": ["Nothing Is Hidden", "Find every secret weapon", "secrets", 3, 1000], "shadow": ["Lights Off", "Beat the secret fighter", "shadow_wins", 1, 500], "eraser": ["Permanent Marker", "Defeat the secret boss", "eraser_wins", 1, 800],
	"all_modes": ["Tourist", "Play 9 different modes", "modes_played", 9, 400],
}
const MISSIONS := {
	"win3": ["Win 3 battles", "wins", 3, 120], "ko8": ["Score 8 knockouts", "kos", 8, 100], "dmg800": ["Deal 800 damage", "damage", 800, 110], "head5": ["Land 5 headshots", "headshots", 5, 90],
	"block6": ["Block 6 attacks", "blocks", 6, 80], "waves6": ["Clear 6 survival waves", "waves", 6, 130], "boss1": ["Defeat a boss", "bosses", 1, 150], "play4": ["Finish 4 battles", "games", 4, 80], "hits60": ["Land 60 hits", "hits", 60, 100],
}

const WEEKLY := {
	"w_win15": ["Win 15 battles", "wins", 15, 500], "w_ko60": ["Score 60 knockouts", "kos", 60, 450], "w_dmg8k": ["Deal 8,000 damage", "damage", 8000, 450], "w_throw20": ["Throw 20 fighters or weapons", "throws", 20, 400],
	"w_boss4": ["Defeat 4 bosses", "bosses", 4, 600], "w_party6": ["Finish 6 Mayhem battles", "party", 6, 400], "w_stars5": ["Earn 5 new challenge stars", "new_stars", 5, 500], "w_waves25": ["Clear 25 survival waves", "waves", 25, 550],
}
## Rank titles by level.
const RANKS := [[1, "Doodle", "9aa0b8"], [4, "Scribble", "b8c4d8"], [8, "Brawler", "4dff88"], [12, "Bruiser", "19e3ff"], [17, "Veteran", "4a90d9"], [23, "Elite", "b05cff"], [30, "Master", "ff8fd0"], [40, "Legend", "ff7a2e"], [55, "Mayhem", "ffc400"]]

func rank_of(l: int) -> Array:
	var o: Array = RANKS[0]
	for q in RANKS: if l >= q[0]: o = q
	return o

func _ready() -> void:
	load_all(); d.runs = int(d.runs) + 1; store(false); print("sm: save loaded runs=", d.runs)

func defaults() -> Dictionary:
	return {"v": VERSION, "runs": 0, "name": "Player%d" % (randi() % 9000 + 1000), "xp": 0, "coins": 200, "cos": CosmeticDB.DEFAULT.duplicate(), "owned": [], "weapons": ["fists", "sword", "dagger", "bow"], "loadout": ["sword", "bow"],
		"stats": {}, "ach": [], "daily": {"day": "", "m": {}, "claimed": [], "login": ""}, "weekly": {"week": "", "m": {}, "claimed": []}, "history": [], "challenges": {}, "secrets": [], "bought_day": "", "streak": 0, "login_streak": 0, "token": "", "user": "", "updated": 0, "tutorial": false, "seen_version": 0,
		"settings": {"quality": 2, "fps": 60, "music": 0.7, "sfx": 0.9, "shake": 1.0, "vibrate": true, "lang": "", "numbers": true, "server": "", "show_fps": false, "ctl_scale": 1.0, "ctl_alpha": 0.6, "ctl_pos": {}, "ctl_layout": "two", "autofire": true, "master": 1.0, "ui": 0.9, "zoom": 1.0, "autoq": true}}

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
		if a.has(k) and a[k] is Dictionary and b[k] is Dictionary and not (k in ["m", "stats", "ctl_pos", "challenges"]): merge_into(a[k], b[k])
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
	for id in mine.challenges: d.challenges[id] = maxi(int(d.challenges.get(id, 0)), int(mine.challenges[id]))
	for k in ["owned", "weapons", "ach", "secrets"]:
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
		"boss_unique": return (d.stats.get("boss_ids", []) as Array).filter(func(b): return b != "eraser").size()
		"modes_played": return (d.stats.get("mode_ids", []) as Array).size()
		"secrets": return d.secrets.size()
		"stars": var n := 0; for q in d.challenges.values(): n += int(q); return n
	return float(d.stats.get(k, 0))

func bump(k: String, n: float) -> void:
	d.stats[k] = float(d.stats.get(k, 0)) + n
	for id in d.daily.m:
		if MISSIONS[id][1] == k: d.daily.m[id] = float(d.daily.m[id]) + n
	for id in d.weekly.m:
		if WEEKLY[id][1] == k: d.weekly.m[id] = float(d.weekly.m[id]) + n

func _roll_weekly() -> void:
	# weeks start on Monday; day 0 of the unix calendar was a Thursday
	var w := str(int(Time.get_unix_time_from_datetime_string(Time.get_date_string_from_system())) / 86400 + 3).to_int() / 7
	if str(d.weekly.week) == str(w): return
	var r := RandomNumberGenerator.new(); r.seed = hash("week%d" % w)
	var pool := WEEKLY.keys(); var m := {}
	while m.size() < 3: m[pool[r.randi() % pool.size()]] = 0
	d.weekly = {"week": str(w), "m": m, "claimed": []}

func week_days_left() -> int:
	return 7 - (int(Time.get_unix_time_from_datetime_string(Time.get_date_string_from_system())) / 86400 + 3) % 7

func _roll_daily() -> void:
	_roll_weekly()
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

func claim_weekly(id: String) -> bool:
	if not d.weekly.m.has(id) or d.weekly.claimed.has(id) or float(d.weekly.m[id]) < WEEKLY[id][2]: return false
	d.weekly.claimed.append(id); d.coins = int(d.coins) + int(WEEKLY[id][3]); d.xp = int(d.xp) + 150
	store()
	return true

## Four cosmetics a day at 30 percent off, the same four all day long.
func offers() -> Array:
	var r := RandomNumberGenerator.new(); r.seed = hash("shop" + Time.get_date_string_from_system())
	var pool := []
	for s in CosmeticDB.SLOTS: for i in CosmeticDB.SLOTS[s]: if int(CosmeticDB.SLOTS[s][i].price) >= 150: pool.append([s, i])
	var o := []
	while o.size() < 4:
		var q: Array = pool[r.randi() % pool.size()]
		if not o.any(func(x): return x[0] == q[0]): o.append([q[0], q[1], int(CosmeticDB.SLOTS[q[0]][q[1]].price * 0.7 / 10.0) * 10])
	return o

func buy_offer(q: Array) -> bool:
	if not offers().has(q) or owns(q[0], q[1]) or int(d.coins) < q[2]: return false
	d.coins = int(d.coins) - q[2]; d.owned.append(q[0] + ":" + q[1]); store()
	return true

func find_secret(w: String) -> bool:
	if d.secrets.has(w): return false
	d.secrets.append(w); if not d.weapons.has(w): d.weapons.append(w)
	_achievements(); store()
	return true

## The hidden arena opens after wave 10, or when every boss is beaten.
func secret_arena() -> bool: return float(d.stats.get("best_wave", 0)) >= 10 or stat("boss_unique") >= 6 or float(d.stats.get("eraser_wins", 0)) > 0
func arena_locked(id: String) -> bool: return ArenaDB.locked(id, level(), secret_arena())

func _grant(slot: String, id: String) -> void: if not d.owned.has(slot + ":" + id): d.owned.append(slot + ":" + id)

func owns(slot: String, id: String) -> bool:
	return int(CosmeticDB.SLOTS[slot][id].price) == 0 or d.owned.has(slot + ":" + id)

func buy(slot: String, id: String) -> bool:
	var p := int(CosmeticDB.SLOTS[slot][id].price)
	if owns(slot, id) or p < 0 or int(d.coins) < p: return false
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
	for k in ["throws", "uppercut", "counters"]: if s.get(k, 0): bump(k, s[k])
	if int(s.get("sweep", 0)) + int(s.get("flykick", 0)) > 0: bump("kicks", int(s.get("sweep", 0)) + int(s.get("flykick", 0)))
	var kind := "online" if online else str(r.get("kind", r.mode)); var modes: Array = d.stats.get("mode_ids", [])
	if not modes.has(kind): modes.append(kind); d.stats["mode_ids"] = modes
	var recs := []
	if r.mode != "practice":
		if kind == "party": bump("party", 1)
		for q in [["best_kos", "Most knockouts in one battle", s.kos], ["best_dmg", "Most damage in one battle", s.dmg]]:
			if int(q[2]) > int(d.stats.get(q[0], 0)): if int(d.stats.get("games", 0)) > 3: recs.append([q[1], int(q[2])]); d.stats[q[0]] = int(q[2])
	for w in s.weapons: d.stats["w_" + w] = int(d.stats.get("w_" + w, 0)) + int(s.weapons[w])
	var xp := 15 + int(s.dmg * 0.12) + int(s.kos) * 8
	var coins := 5 + int(s.kos) * 4 + int(s.dmg * 0.03)
	match r.mode:
		"survival":
			var w := maxi(0, int(r.wave) - 1)
			bump("waves", w); d.stats["best_wave"] = maxi(int(d.stats.get("best_wave", 0)), int(r.wave))
			xp += w * 14; coins += w * 11
			for p in r.players: if p.boss == "eraser" and p.stats.taken > 0 and p.hp <= 0.0: _eraser()
		"endless":
			if int(r.kos) > int(d.stats.get("best_endless", 0)): d.stats["best_endless"] = int(r.kos); recs.append(["Best Endless run", int(r.kos)])
			xp += int(r.kos) * 5; coins += int(r.kos) * 3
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
				for p in r.players:
					if p.boss != "" and not b.has(p.boss): b.append(p.boss)
					if p.boss == "eraser": _eraser()
				d.stats["boss_ids"] = b
				var bt := "bt_" + str(b[-1]); for p in r.players: if p.boss != "": bt = "bt_" + p.boss
				if float(r.time_all) < float(d.stats.get(bt, 1e9)): d.stats[bt] = snappedf(float(r.time_all), 0.1); recs.append(["Fastest boss win (s)", int(ceil(r.time_all))])
			for p in r.players: if won and not online and p.bot and p.name == "The Shadow": bump("shadow_wins", 1); _grant("skin", "shadow")
	var stars := -1
	if r.has("challenge"):
		stars = Challenges.stars(r.challenge, r, me); var had := int(d.challenges.get(r.challenge, 0))
		if stars > had: d.challenges[r.challenge] = stars; bump("new_stars", stars - had); coins += (stars - had) * 60; xp += (stars - had) * 40
	if online: bump("online", 1); xp = int(xp * 1.3)
	if r.mode != "practice":
		d.history.push_front({"t": int(Time.get_unix_time_from_system()), "mode": kind, "arena": r.arena, "won": won, "kos": int(s.kos), "dmg": int(s.dmg), "n": int(r.wave) if r.mode == "survival" else (int(r.kos) if r.mode == "endless" else 0)})
		while d.history.size() > 20: d.history.pop_back()
	d.xp = int(d.xp) + xp; d.coins = int(d.coins) + coins
	var ach := _achievements()
	var l1 := level()
	if l1 > l0: d.coins = int(d.coins) + (l1 - l0) * 50
	store()
	return {"xp": xp, "coins": coins, "ach": ach, "up": l1 if l1 > l0 else 0, "rank": rank_of(l1)[1] if rank_of(l1) != rank_of(l0) else "", "recs": recs, "stars": stars}

func _eraser() -> void: bump("eraser_wins", 1); _grant("skin", "paper")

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
