class_name ArenaDB
extends RefCounted
## Arena layouts. Coordinates are pixels, y grows downwards, the main floor is around y = 300.
## solids  [x, y, w, h, kind]            kind: solid | oneway
## movers  [x, y, w, h, dx, dy, period, phase]
## vanish  [x, y, w, h, period, on_fraction, phase]
## hazards are pure functions of match time, so every client sees exactly what the server simulates.

const ALL := {
	"volcano": {
		"name": "Cinder Crater", "blurb": "Lava rises, geysers launch. Keep climbing.",
		"sky": ["2a0a12", "c4401a"], "body": "3b2229", "trim": "ff7a2e", "style": "volcano", "gravity": 1700.0, "grip": 1.0,
		"solids": [[-620, 300, 480, 400, "solid"], [140, 300, 480, 400, "solid"], [-420, 140, 220, 22, "oneway"], [200, 140, 220, 22, "oneway"]],
		"movers": [], "vanish": [[-110, 20, 220, 22, 9.0, 0.72, 0.0], [-110, 250, 220, 24, 7.0, 0.7, 0.4]],
		"hazards": [{"t": "lava", "x": -1400, "w": 2800, "y": 430, "amp": 95, "period": 22.0}, {"t": "geyser", "x": -300, "y": 300, "period": 8.0, "on": 0.16, "phase": 0.2}, {"t": "geyser", "x": 330, "y": 300, "period": 8.0, "on": 0.16, "phase": 0.7}],
		"props": [["crate", -520, 270], ["crate", 520, 270], ["barrel", 380, 100]], "spawns": [[-480, 230], [480, 230], [-300, 80], [300, 80]]},
	"jungle": {
		"name": "Tangle Temple", "blurb": "Bouncy mushrooms, a swinging log and hidden spikes.",
		"sky": ["0d3b3a", "9ad06a"], "body": "4a3a26", "trim": "5fbf3f", "style": "jungle", "gravity": 1700.0, "grip": 1.0,
		"solids": [[-700, 300, 560, 400, "solid"], [140, 300, 560, 400, "solid"], [-140, 380, 280, 320, "solid"], [-620, 130, 240, 22, "oneway"], [380, 130, 240, 22, "oneway"], [-130, 60, 260, 22, "oneway"]],
		"movers": [], "vanish": [],
		"hazards": [{"t": "spikes", "x": -60, "y": 380, "w": 120}, {"t": "bounce", "x": -230, "y": 300, "w": 80}, {"t": "bounce", "x": 150, "y": 300, "w": 80}, {"t": "pendulum", "x": 0, "y": -420, "len": 420, "amp": 1.0, "period": 5.0, "phase": 0.0, "look": "log"}],
		"props": [["crate", -560, 100], ["crate", 560, 100], ["crate", 600, 270]], "spawns": [[-560, 230], [560, 230], [-480, 70], [480, 70]]},
	"pirate": {
		"name": "The Rusty Kraken", "blurb": "The deck rolls and cannonballs fly.",
		"sky": ["0f1e4a", "e98a5b"], "body": "5a3820", "trim": "c98b4b", "style": "pirate", "gravity": 1700.0, "grip": 0.8,
		"solids": [[-680, 300, 1360, 90, "solid"], [-680, 180, 200, 120, "solid"], [480, 180, 200, 120, "solid"], [-160, 110, 320, 20, "oneway"], [-90, -60, 180, 20, "oneway"]],
		"movers": [], "vanish": [],
		"hazards": [{"t": "tilt", "amp": 260.0, "period": 9.0}, {"t": "cannon", "period": 3.6, "ys": [230, 110, -20, 60]}],
		"props": [["barrel", -300, 260], ["barrel", 300, 260], ["crate", -580, 140], ["crate", 580, 140], ["barrel", 0, 80]], "spawns": [[-400, 230], [400, 230], [-200, 230], [200, 230]]},
	"frozen": {
		"name": "Frostfang Peak", "blurb": "Slippery ice under, sharp icicles above.",
		"sky": ["0b2148", "9fd8ef"], "body": "5f8fb8", "trim": "eaf9ff", "style": "frozen", "gravity": 1700.0, "grip": 0.16,
		"solids": [[-660, 300, 1320, 400, "solid"], [-540, 150, 260, 22, "oneway"], [280, 150, 260, 22, "oneway"]],
		"movers": [[-110, 40, 220, 22, 220, 0, 8.0, 0.0]], "vanish": [],
		"hazards": [{"t": "falling", "look": "icicle", "period": 2.2, "xs": [-560, -330, -120, 90, 310, 540], "floor": 300, "fx": "freeze", "dmg": 14}],
		"props": [["iceblock", -200, 260], ["iceblock", 200, 260], ["crate", 0, 260]], "spawns": [[-480, 230], [480, 230], [-400, 90], [400, 90]]},
	"space": {
		"name": "Orbit Nine", "blurb": "Low gravity and lasers. Do not drift off.",
		"sky": ["05060f", "1b1440"], "body": "39415a", "trim": "19e3ff", "style": "space", "gravity": 780.0, "grip": 0.9,
		"solids": [[-520, 300, 1040, 60, "solid"], [-800, 120, 180, 24, "oneway"], [620, 120, 180, 24, "oneway"]],
		"movers": [[-100, 60, 200, 22, 0, 130, 7.0, 0.0], [-420, -60, 180, 22, 120, 0, 9.0, 0.5], [240, -60, 180, 22, -120, 0, 9.0, 0.5]], "vanish": [],
		"hazards": [{"t": "laser", "x1": -900, "y1": 215, "x2": 900, "y2": 215, "period": 9.0, "on": 0.13, "phase": 0.0}, {"t": "laser", "x1": 0, "y1": -700, "x2": 0, "y2": 300, "period": 9.0, "on": 0.13, "phase": 0.5}],
		"props": [["barrel", -350, 260], ["barrel", 350, 260], ["crate", 0, 260]], "spawns": [[-400, 230], [400, 230], [-700, 60], [700, 60]]},
	"castle": {
		"name": "Ironkeep", "blurb": "Swinging axes guard the great hall.",
		"sky": ["1c1a2e", "6b5a7a"], "body": "565a6b", "trim": "8c91a5", "style": "castle", "gravity": 1700.0, "grip": 1.0,
		"solids": [[-700, 300, 1400, 400, "solid"], [-700, 150, 150, 150, "solid"], [550, 150, 150, 150, "solid"], [-330, 130, 200, 22, "oneway"], [130, 130, 200, 22, "oneway"], [-110, -30, 220, 22, "oneway"]],
		"movers": [], "vanish": [],
		"hazards": [{"t": "pendulum", "x": -420, "y": -380, "len": 580, "amp": 0.62, "period": 4.2, "phase": 0.0, "look": "axe"}, {"t": "pendulum", "x": 420, "y": -380, "len": 580, "amp": 0.62, "period": 4.2, "phase": 0.5, "look": "axe"}, {"t": "spikes", "x": -50, "y": 300, "w": 100}],
		"props": [["crate", -230, 90], ["crate", 230, 90], ["pillar", -480, 230], ["pillar", 480, 230]], "spawns": [[-250, 230], [250, 230], [-620, 90], [620, 90]]},
	"islands": {
		"name": "Skydrift Isles", "blurb": "Gusts of wind and a very long way down.",
		"sky": ["2a6fd6", "c9efff"], "body": "7a5a3c", "trim": "7ed957", "style": "islands", "gravity": 1500.0, "grip": 1.0,
		"solids": [[-660, 260, 380, 70, "solid"], [280, 260, 380, 70, "solid"], [-150, 330, 300, 70, "solid"], [-130, -20, 260, 22, "oneway"]],
		"movers": [[-420, 90, 170, 22, 0, 90, 6.0, 0.0], [250, 90, 170, 22, 0, 90, 6.0, 0.5]], "vanish": [],
		"hazards": [{"t": "wind", "force": 620.0, "period": 11.0, "on": 0.3}, {"t": "bounce", "x": -40, "y": 330, "w": 80}],
		"props": [["crate", -560, 220], ["crate", 560, 220]], "spawns": [[-520, 190], [520, 190], [-360, 190], [360, 190]]},
	"lab": {
		"name": "Sublevel 13", "blurb": "Electric floors, saw blades and conveyor belts.",
		"sky": ["0a1a1c", "17464a"], "body": "2c3b42", "trim": "4dffb8", "style": "lab", "gravity": 1700.0, "grip": 1.0,
		"solids": [[-700, 300, 1400, 400, "solid"], [-600, 140, 280, 24, "oneway"], [320, 140, 280, 24, "oneway"], [-140, 20, 280, 24, "oneway"]],
		"movers": [], "vanish": [],
		"hazards": [{"t": "electric", "x": -240, "y": 300, "w": 480, "period": 8.0, "on": 0.2, "phase": 0.0}, {"t": "conveyor", "x": -700, "y": 300, "w": 400, "speed": 170.0}, {"t": "conveyor", "x": 300, "y": 300, "w": 400, "speed": -170.0}, {"t": "saw", "x": 0, "y": 150, "dx": 230, "dy": 0, "period": 6.5, "r": 34}],
		"props": [["barrel", -460, 100], ["barrel", 460, 100], ["crate", 0, -20]], "spawns": [[-560, 230], [560, 230], [-450, 80], [450, 80]]},
	"haunted": {
		"name": "Hollow Manor", "blurb": "Platforms fade and restless ghosts wander.",
		"sky": ["0c0a1e", "3e2a5c"], "body": "2e2740", "trim": "8f7bd1", "style": "haunted", "gravity": 1600.0, "grip": 1.0,
		"solids": [[-680, 300, 520, 400, "solid"], [160, 300, 520, 400, "solid"], [-160, 300, 320, 40, "oneway"]],
		"movers": [], "vanish": [[-520, 140, 240, 22, 8.0, 0.7, 0.0], [280, 140, 240, 22, 8.0, 0.7, 0.5], [-130, 30, 260, 22, 8.0, 0.7, 0.25]],
		"hazards": [{"t": "ghost", "rx": 620, "ry": 150, "y": 60, "period": 13.0, "phase": 0.0}, {"t": "ghost", "rx": 620, "ry": 150, "y": 60, "period": 13.0, "phase": 0.5}],
		"props": [["crate", -600, 270], ["pillar", 600, 240], ["crate", 240, 270]], "spawns": [[-480, 230], [480, 230], [-280, 230], [280, 230]]},
	"desert": {
		"name": "Scarab Sands", "blurb": "Sandstorms push, quicksand holds.",
		"sky": ["d9743a", "ffe2a0"], "body": "b07a43", "trim": "f4cf83", "style": "desert", "gravity": 1700.0, "grip": 0.85,
		"solids": [[-720, 300, 1440, 400, "solid"], [-480, 140, 230, 24, "oneway"], [250, 140, 230, 24, "oneway"], [-120, 0, 240, 24, "oneway"]],
		"movers": [], "vanish": [],
		"hazards": [{"t": "quicksand", "x": -130, "y": 300, "w": 260}, {"t": "wind", "force": 480.0, "period": 14.0, "on": 0.32}, {"t": "falling", "look": "rock", "period": 4.2, "xs": [-600, -360, 0, 360, 600], "floor": 300, "fx": "none", "dmg": 16}],
		"props": [["pillar", -300, 240], ["pillar", 300, 240], ["pillar", -600, 240], ["crate", 600, 270]], "spawns": [[-500, 230], [500, 230], [-380, 80], [380, 80]]},
	"training": {
		"name": "Training Room", "blurb": "Safe floor, spare crates, no hazards.",
		"sky": ["12141f", "2a3050"], "body": "2c3350", "trim": "ffc400", "style": "training", "gravity": 1700.0, "grip": 1.0,
		"solids": [[-800, 300, 1600, 400, "solid"], [-840, -500, 40, 1200, "solid"], [800, -500, 40, 1200, "solid"], [-420, 140, 240, 22, "oneway"], [180, 140, 240, 22, "oneway"]],
		"movers": [], "vanish": [], "hazards": [], "props": [["crate", -600, 270], ["crate", -600, 220], ["barrel", 600, 270]], "spawns": [[-250, 230], [250, 230], [-500, 230], [500, 230]]},
}

static func ids(with_training := false) -> Array:
	var k := ALL.keys()
	if not with_training: k.erase("training")
	return k

static func get_a(id: String) -> Dictionary:
	return ALL.get(id, ALL["volcano"])
