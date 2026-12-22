class_name Challenges
extends RefCounted
## Hand-made battles with their own rules. One star for winning, one for being quick, one for staying healthy.

## me: overrides for the player   foes: opponents   time: seconds for the second star   kos: goal for endless ones
const ALL := {
	"knuckle": {"name": "Bare Knuckle", "desc": "No weapons at all. Punch, kick, grab, throw.", "arena": "classic", "time": 35, "me": {"loadout": ["fists", "fists"]}, "foes": [{"loadout": ["fists", "fists"], "skill": 0.45, "ai": "aggressive"}]},
	"giant": {"name": "Small Problem", "desc": "You are tiny. Your opponent is not.", "arena": "castle", "time": 45, "me": {"size": 0.62, "speed": 1.15}, "foes": [{"size": 1.6, "hp": 170, "speed": 0.82, "skill": 0.5, "ai": "heavy", "loadout": ["gianthammer", "fists"]}]},
	"onehit": {"name": "One Chance", "desc": "One hit decides. First to three.", "arena": "temple", "rounds": 3, "time": 40, "mods": ["onehit"], "foes": [{"skill": 0.55, "ai": "balanced", "loadout": ["katana", "spear"]}]},
	"moon": {"name": "Moon Brawl", "desc": "Two opponents and hardly any gravity.", "arena": "space", "time": 60, "mods": ["lowgrav"], "foes": [{"skill": 0.35, "loadout": ["laserblade", "fists"]}, {"skill": 0.35, "loadout": ["blaster", "fists"]}]},
	"archer": {"name": "Eye of the Storm", "desc": "Bow and crossbow only, against two swords.", "arena": "islands", "time": 60, "me": {"loadout": ["bow", "crossbow"]}, "foes": [{"skill": 0.4, "loadout": ["sword", "fists"]}, {"skill": 0.4, "loadout": ["duals", "fists"], "ai": "fast"}]},
	"wall": {"name": "The Wall", "desc": "Only a shield between you and two archers.", "arena": "colosseum", "time": 60, "me": {"loadout": ["shield", "fists"]}, "foes": [{"skill": 0.4, "loadout": ["bow", "fists"]}, {"skill": 0.4, "loadout": ["crossbow", "fists"]}]},
	"boom": {"name": "Handle With Care", "desc": "Every hit explodes. Everybody has bombs.", "arena": "industrial", "time": 40, "mods": ["explosive"], "me": {"loadout": ["bomb", "bat"]}, "foes": [{"skill": 0.5, "loadout": ["bomb", "hammer"]}, {"skill": 0.4, "loadout": ["sticky", "axe"]}]},
	"roulette": {"name": "Wheel of Misfortune", "desc": "Your weapon changes every nine seconds.", "arena": "neon", "rounds": 2, "time": 80, "mods": ["roulette"], "foes": [{"skill": 0.6, "ai": "weapon"}]},
	"disarm": {"name": "Finders Keepers", "desc": "You start with nothing. They do not.", "arena": "jungle", "time": 60, "drops": 0.3, "me": {"loadout": ["fists", "fists"]}, "foes": [{"skill": 0.45, "loadout": ["katana", "fists"]}, {"skill": 0.45, "loadout": ["axe", "fists"], "ai": "weapon"}]},
	"heavy": {"name": "Gravity Wins", "desc": "Heavy world, heavy hammers.", "arena": "underground", "time": 45, "mods": ["highgrav"], "me": {"loadout": ["hammer", "mace"]}, "foes": [{"skill": 0.6, "loadout": ["gianthammer", "hammer"], "ai": "heavy"}]},
	"fish": {"name": "Something Fishy", "desc": "Three giants. One trout.", "arena": "pirate", "time": 90, "me": {"loadout": ["fish", "fists"], "hp": 140}, "foes": [{"size": 1.4, "skill": 0.35, "loadout": ["fists", "fists"], "ai": "heavy"}, {"size": 1.4, "skill": 0.35, "loadout": ["bat", "fists"], "ai": "heavy"}, {"size": 1.4, "skill": 0.35, "loadout": ["fists", "fists"], "ai": "heavy"}]},
	"race": {"name": "Too Much Coffee", "desc": "Everybody is far too fast.", "arena": "lab", "rounds": 2, "time": 60, "mods": ["turbo", "moving"], "foes": [{"skill": 0.65, "ai": "fast", "loadout": ["dagger", "claws"]}]},
	"dodge": {"name": "Hard to Hit", "desc": "Two opponents who love to roll away.", "arena": "haunted", "time": 70, "foes": [{"skill": 0.7, "ai": "dodger"}, {"skill": 0.6, "ai": "dodger"}]},
	"chaos": {"name": "Absolute Chaos", "desc": "Four fighters, big weapons, strange events.", "arena": "volcano", "time": 60, "mods": ["chaos", "bigweapons"], "foes": [{"skill": 0.5}, {"skill": 0.5}, {"skill": 0.5}]},
	"tinyboss": {"name": "Ant versus King", "desc": "You are tiny and Magmor is waiting.", "arena": "volcano", "time": 110, "boss": "magmor", "me": {"size": 0.65, "speed": 1.2, "hp": 220}, "foes": []},
	"horde": {"name": "Thirty of Them", "desc": "Knock out thirty enemies. They keep coming.", "arena": "desert", "time": 150, "kos": 30, "me": {"hp": 170}, "foes": []},
}

## Battle setup for Match, built from the player's own fighter.
static func config(id: String, me: Dictionary, bot: Callable) -> Dictionary:
	var c: Dictionary = ALL[id]
	var p := me.duplicate(true); p.merge(c.get("me", {}).duplicate(true), true)
	var fs := [p]; var i := 1
	for e in c.foes:
		var b: Dictionary = bot.call(1 if not id == "chaos" else i, 0.5, i); b.merge(e.duplicate(true), true); fs.append(b); i += 1
	if c.has("boss"): fs.append(BossBrain.config(c.boss, 0.8))
	return {"mode": "boss" if c.has("boss") else ("endless" if c.has("kos") else "versus"), "challenge": id, "arena": c.arena, "rounds": int(c.get("rounds", 1)), "mods": c.get("mods", []), "drops": c.get("drops", 1.0), "goal": int(c.get("kos", 0)), "items": id != "knuckle" and id != "onehit", "fighters": fs}

static func stars(id: String, r: Dictionary, me: Dictionary) -> int:
	var c: Dictionary = ALL[id]
	if not me.get("won", false): return 0
	return 1 + int(float(r.time_all) <= float(c.time)) + int(float(me.hp) >= 0.5)
