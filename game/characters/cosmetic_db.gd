class_name CosmeticDB
extends RefCounted
## All cosmetics and fighting styles. price 0 = owned from the start.

const COLORS := ["ffc400", "ff2e63", "19e3ff", "4dff88", "ff7a2e", "b05cff", "f4f6fb", "ff8fd0", "3d7bff", "a8b820", "c23b22", "22252f"]

const SLOTS := {
	"skin": {
		"solid": {"name": "Solid", "price": 0}, "outline": {"name": "Neon Outline", "price": 250},
		"stripes": {"name": "Stripes", "price": 200}, "robot": {"name": "Robot", "price": 600},
		"skeleton": {"name": "Skeleton", "price": 700}, "magma": {"name": "Magma", "price": 1200},
		"glitch": {"name": "Glitch", "price": 1500}, "gold": {"name": "Champion Gold", "price": 3000},
		"candy": {"name": "Candy Cane", "price": 500}, "galaxy": {"name": "Galaxy", "price": 2200},
		"shadow": {"name": "The Shadow", "price": -1, "need": "secret_char"}, "paper": {"name": "The Sketch", "price": -1, "need": "eraser"},
	},
	"head": {
		"round": {"name": "Round", "price": 0}, "ring": {"name": "Ring", "price": 80}, "cat": {"name": "Cat Ears", "price": 220}, "horns": {"name": "Horns", "price": 260},
		"box": {"name": "Box", "price": 180}, "drop": {"name": "Drop", "price": 200}, "hex": {"name": "Hexagon", "price": 240}, "spike": {"name": "Spiky", "price": 420},
	},
	"eyes": {
		"dots": {"name": "Dots", "price": 0}, "angry": {"name": "Angry", "price": 0}, "wide": {"name": "Wide", "price": 60},
		"cyclops": {"name": "Cyclops", "price": 150}, "sleepy": {"name": "Sleepy", "price": 60}, "visor": {"name": "Visor", "price": 300},
		"cross": {"name": "X Eyes", "price": 120},
	},
	"face": {
		"none": {"name": "None", "price": 0}, "smile": {"name": "Smile", "price": 0}, "grin": {"name": "Big Grin", "price": 80},
		"frown": {"name": "Frown", "price": 40}, "tongue": {"name": "Tongue Out", "price": 120}, "fangs": {"name": "Fangs", "price": 180},
		"moustache": {"name": "Moustache", "price": 220},
	},
	"hat": {
		"none": {"name": "None", "price": 0}, "headband": {"name": "Headband", "price": 0}, "cap": {"name": "Cap", "price": 100},
		"tophat": {"name": "Top Hat", "price": 250}, "pirate": {"name": "Pirate", "price": 350}, "viking": {"name": "Viking", "price": 400},
		"wizard": {"name": "Wizard", "price": 450}, "mohawk": {"name": "Mohawk", "price": 300}, "halo": {"name": "Halo", "price": 800},
		"crown": {"name": "Crown", "price": 1500},
	},
	"acc": {
		"none": {"name": "None", "price": 0}, "scarf": {"name": "Scarf", "price": 150}, "cape": {"name": "Cape", "price": 400},
		"bowtie": {"name": "Bow Tie", "price": 120}, "backpack": {"name": "Jet Pack", "price": 500}, "medal": {"name": "Medal", "price": 200},
	},
	"trail": {
		"none": {"name": "None", "price": 0}, "dust": {"name": "Dust", "price": 0}, "fire": {"name": "Fire", "price": 500},
		"ice": {"name": "Ice", "price": 500}, "rainbow": {"name": "Rainbow", "price": 900}, "stars": {"name": "Stars", "price": 700},
	},
	"victory": {
		"cheer": {"name": "Cheer", "price": 0}, "flex": {"name": "Flex", "price": 150}, "dance": {"name": "Wobble Dance", "price": 300},
		"spin": {"name": "Backflip", "price": 350}, "bow": {"name": "Polite Bow", "price": 200},
		"pushup": {"name": "Star Jumps", "price": 280}, "guitar": {"name": "Air Guitar", "price": 450}, "robotdance": {"name": "The Robot", "price": 500},
	},
	"aura": {
		"none": {"name": "None", "price": 0}, "glow": {"name": "Glow", "price": 300}, "petals": {"name": "Petals", "price": 450}, "shadow": {"name": "Shadow Smoke", "price": 600},
		"orbit": {"name": "Star Orbit", "price": 800}, "flames": {"name": "Flames", "price": 1000}, "storm": {"name": "Storm", "price": 1400},
	},
	"death": {
		"burst": {"name": "Burst", "price": 0}, "confetti": {"name": "Confetti", "price": 200}, "ghost": {"name": "Ghost", "price": 350}, "stars": {"name": "Shooting Stars", "price": 300},
		"ink": {"name": "Ink Splat", "price": 400}, "lightning": {"name": "Lightning", "price": 700},
	},
	"vfx": {
		"none": {"name": "None", "price": 0}, "confetti": {"name": "Confetti Rain", "price": 200}, "fireworks": {"name": "Fireworks", "price": 500}, "coins": {"name": "Coin Shower", "price": 650}, "spotlight": {"name": "Spotlight", "price": 350},
	},
	"wskin": {
		"none": {"name": "Original", "price": 0}, "ice": {"name": "Ice", "price": 600}, "shadow": {"name": "Shadow", "price": 600}, "lava": {"name": "Lava", "price": 900}, "neon": {"name": "Rainbow", "price": 1200}, "gold": {"name": "Golden", "price": 2000},
	},
}

## Fighting styles decide the special ability.
const STYLES := {
	"brawler": {"name": "Brawler", "special": "Shockwave", "desc": "Slams the ground and blasts everyone away.", "level": 1},
	"runner": {"name": "Runner", "special": "Dash Strike", "desc": "Rockets forward through opponents.", "level": 1},
	"medic": {"name": "Medic", "special": "Second Wind", "desc": "Heals and shakes off every effect.", "level": 3},
	"pyro": {"name": "Pyro", "special": "Fire Nova", "desc": "A ring of fire that keeps burning.", "level": 5},
	"cryo": {"name": "Cryo", "special": "Ice Nova", "desc": "Freezes everyone nearby solid.", "level": 7},
	"void": {"name": "Void", "special": "Black Hole", "desc": "Throws a vortex that drags fighters in.", "level": 10},
}

const DEFAULT := {"color": 0, "skin": "solid", "eyes": "angry", "face": "none", "hat": "headband", "acc": "none", "trail": "dust", "victory": "cheer", "style": "brawler", "head": "round", "aura": "none", "death": "burst", "vfx": "none", "wskin": "none"}

static func sanitize(d: Variant) -> Dictionary:
	var out := DEFAULT.duplicate()
	if d is Dictionary:
		out.color = clampi(int(d.get("color", 0)), 0, COLORS.size() - 1)
		for s in SLOTS:
			var v := str(d.get(s, out[s]))
			if SLOTS[s].has(v): out[s] = v
		if STYLES.has(str(d.get("style", ""))): out.style = str(d.style)
	return out

static func random(rng: RandomNumberGenerator) -> Dictionary:
	var out := {"color": rng.randi() % COLORS.size(), "style": STYLES.keys()[rng.randi() % STYLES.size()]}
	for s in SLOTS:
		var k: Array = SLOTS[s].keys().filter(func(i): return int(SLOTS[s][i].price) >= 0)
		# most fighters stay simple: special heads, auras and weapon skins are rare
		if s in ["head", "aura", "wskin"] and rng.randf() < 0.75: out[s] = DEFAULT[s]; continue
		out[s] = k[rng.randi() % k.size()]
	return out
