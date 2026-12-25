extends Node
## Static game data: bikes, riders, worlds. Levels live in scripts/levels/wN.gd.


# speed: top speed px/s, accel: drive torque, grip: tyre friction,
# flip: air spin speed (rad/s), lean: ground lean torque, mass: chassis mass
# prices x5 (bikes) / x4 (riders), round 5 2026-12-20: the user wants them hard to earn
var bikes: Array = [
	{"id": "dusty", "name": "Dusty", "price": 0, "style": "dirt",
		"desc": "Trusty dirt bike. Good at everything.",
		"speed": 1000.0, "accel": 1.0, "grip": 1.15, "flip": 6.2, "mass": 1.0, "susp": 1.0,
		"c1": Color("ff7a1a"), "c2": Color("ffffff"), "c3": Color("2b2d3a")},
	{"id": "zippy", "name": "Zippy", "price": 3000, "style": "scooter",
		"desc": "Tiny scooter. Flips super fast, not so fast on the ground.",
		"speed": 900.0, "accel": 1.15, "grip": 1.1, "flip": 7.6, "mass": 0.8, "susp": 0.9,
		"c1": Color("3ec7ff"), "c2": Color("ffe14d"), "c3": Color("27324a")},
	{"id": "pizza", "name": "Pizza Rocket", "price": 6000, "style": "pizza",
		"desc": "Hot pizza delivery! Extra grip for steep hills.",
		"speed": 1000.0, "accel": 1.1, "grip": 1.35, "flip": 6.4, "mass": 1.0, "susp": 1.0,
		"c1": Color("e8352e"), "c2": Color("ffd23f"), "c3": Color("3a2a24")},
	{"id": "thunder", "name": "Thunder", "price": 10000, "style": "chopper",
		"desc": "Heavy chopper. Very fast and stable, slow flips.",
		"speed": 1160.0, "accel": 1.05, "grip": 1.2, "flip": 5.2, "mass": 1.35, "susp": 1.1,
		"c1": Color("2d2f3d"), "c2": Color("c9ced9"), "c3": Color("ff4b3e")},
	{"id": "frosty", "name": "Frosty", "price": 14000, "style": "snow",
		"desc": "Studded tyres. Grips on ice like it's sand.",
		"speed": 1040.0, "accel": 1.05, "grip": 1.6, "flip": 6.2, "mass": 1.05, "susp": 1.0,
		"c1": Color("e9f6ff"), "c2": Color("2f8fff"), "c3": Color("1d2a44")},
	{"id": "bolt", "name": "Bolt", "price": 18000, "style": "electric",
		"desc": "Electric. Instant power, quiet hum.",
		"speed": 1100.0, "accel": 1.35, "grip": 1.3, "flip": 6.6, "mass": 0.95, "susp": 1.0,
		"c1": Color("b6ff3b"), "c2": Color("1b1f2a"), "c3": Color("00e0ff")},
	{"id": "comet", "name": "Comet", "price": 24000, "style": "racer",
		"desc": "Race bike. Highest top speed in the game.",
		"speed": 1260.0, "accel": 1.2, "grip": 1.2, "flip": 6.0, "mass": 1.1, "susp": 1.0,
		"c1": Color("7b3cff"), "c2": Color("ffffff"), "c3": Color("ff3c8e")},
	{"id": "lunar", "name": "Lunar Hopper", "price": 30000, "style": "lunar",
		"desc": "Space bike. Floaty jumps and the fastest flips.",
		"speed": 1120.0, "accel": 1.2, "grip": 1.3, "flip": 8.2, "mass": 0.9, "susp": 1.15,
		"c1": Color("dfe6ee"), "c2": Color("ffb000"), "c3": Color("3b4a63")},
]

var riders: Array = [
	{"id": "max", "name": "Max", "price": 0, "suit": Color("1f6fff"), "suit2": Color("ffffff"), "helmet": Color("ff7a1a"), "helm2": Color("ffffff"), "visor": Color("1c2433"), "skin": Color("f1c27d"), "design": "stripe", "small": false},
	{"id": "luna", "name": "Luna", "price": 1200, "suit": Color("9b4dff"), "suit2": Color("ffd1f5"), "helmet": Color("ff6fcf"), "helm2": Color("ffffff"), "visor": Color("2a1d3a"), "skin": Color("c68642"), "design": "star", "small": false},
	{"id": "pip", "name": "Pip", "price": 2000, "suit": Color("39c36b"), "suit2": Color("ffe14d"), "helmet": Color("ffe14d"), "helm2": Color("39c36b"), "visor": Color("1c3326"), "skin": Color("ffdbac"), "design": "dots", "small": true},
	{"id": "rocco", "name": "Rocco", "price": 3200, "suit": Color("2b2b2b"), "suit2": Color("ff3b30"), "helmet": Color("ff3b30"), "helm2": Color("111111"), "visor": Color("ffcc00"), "skin": Color("8d5524"), "design": "flame", "small": false},
	{"id": "kiko", "name": "Kiko", "price": 4400, "suit": Color("ff8a00"), "suit2": Color("1b1b1b"), "helmet": Color("ffffff"), "helm2": Color("ff8a00"), "visor": Color("ff4d6d"), "skin": Color("e0ac69"), "design": "tiger", "small": false},
	{"id": "nova", "name": "Nova", "price": 6000, "suit": Color("00c2c7"), "suit2": Color("ffffff"), "helmet": Color("20233a"), "helm2": Color("00f0ff"), "visor": Color("00f0ff"), "skin": Color("f1c27d"), "design": "bolt", "small": false},
	{"id": "bruno", "name": "Bruno", "price": 8800, "suit": Color("7a4a2a"), "suit2": Color("f4d35e"), "helmet": Color("f4d35e"), "helm2": Color("7a4a2a"), "visor": Color("2a1d10"), "skin": Color("c68642"), "design": "stripe", "small": false},
	{"id": "zed", "name": "Captain Zed", "price": 12000, "suit": Color("f2f4f7"), "suit2": Color("ff6b00"), "helmet": Color("f2f4f7"), "helm2": Color("ff6b00"), "visor": Color("ffd166"), "skin": Color("ffdbac"), "design": "astro", "small": false},
	# character riders: costume heads + bike trails
	{"id": "bones", "name": "Bones", "price": 14400, "suit": Color("2b2d36"), "suit2": Color("f4f1e8"), "helmet": Color("f4f1e8"), "helm2": Color("f4f1e8"), "visor": Color("111111"), "skin": Color("f4f1e8"), "design": "stripe", "small": false, "head": "skull", "trail": "fire"},
	{"id": "jack", "name": "Jack O'Speed", "price": 10400, "suit": Color("3f2a5a"), "suit2": Color("ff8a1a"), "helmet": Color("ff8a1a"), "helm2": Color("3f7f3a"), "visor": Color("2a1600"), "skin": Color("ff8a1a"), "design": "stripe", "small": false, "head": "pumpkin", "trail": "embers"},
	{"id": "zorp", "name": "Zorp", "price": 16800, "suit": Color("5b2bd6"), "suit2": Color("b6ff4d"), "helmet": Color("7ed957"), "helm2": Color("b6ff4d"), "visor": Color("111111"), "skin": Color("7ed957"), "design": "stripe", "small": true, "head": "alien", "trail": "sparkle"},
	{"id": "robo", "name": "Robo-7", "price": 19200, "suit": Color("6b7280"), "suit2": Color("00f0ff"), "helmet": Color("b8c2cc"), "helm2": Color("00f0ff"), "visor": Color("00f0ff"), "skin": Color("b8c2cc"), "design": "stripe", "small": false, "head": "robot", "trail": "sparks"},
	{"id": "kage", "name": "Kage", "price": 12800, "suit": Color("23252e"), "suit2": Color("ff3b30"), "helmet": Color("23252e"), "helm2": Color("ff3b30"), "visor": Color("111111"), "skin": Color("f1c27d"), "design": "stripe", "small": false, "head": "ninja", "trail": "smoke"},
	{"id": "jolly", "name": "Jolly Nick", "price": 9600, "suit": Color("e63946"), "suit2": Color("ffffff"), "helmet": Color("e63946"), "helm2": Color("ffffff"), "visor": Color("111111"), "skin": Color("ffdbac"), "design": "stripe", "small": false, "head": "jolly", "trail": "snow"},
	{"id": "clucky", "name": "Clucky", "price": 7200, "suit": Color("ffd23f"), "suit2": Color("ffffff"), "helmet": Color("ffffff"), "helm2": Color("e63946"), "visor": Color("111111"), "skin": Color("ffffff"), "design": "stripe", "small": true, "head": "chicken", "trail": "feathers"},
	{"id": "lance", "name": "Sir Lance", "price": 22000, "suit": Color("8a94a3"), "suit2": Color("e63946"), "helmet": Color("c0c7d1"), "helm2": Color("e63946"), "visor": Color("111111"), "skin": Color("c0c7d1"), "design": "stripe", "small": false, "head": "knight", "trail": "rainbow"},
]

# Worlds. sky = [top, horizon], layers = far..near silhouette colours.
var worlds: Array = [
	{"id": "canyon", "name": "Sunrise Canyon", "unlock": 0,
		"sky": [Color("b83a1b"), Color("ffcf6a")], "sky_mid": Color("f2762a"), "sun": Color("fff0b0"), "sun_pos": Vector2(0.7, 0.3),
		"layers": [Color("f09a5c"), Color("d06d3c"), Color("a64d2a")], "shape": "mesa",
		"g_top": Color("ffd27a"), "g_edge": Color("e0943f"), "g_body": Color("8c4526"), "g_dark": Color("4a2112"), "pattern": "strata",
		"gravity": 1.0, "friction": 1.0, "fx": "dust", "deco": "cactus", "music": 0, "night": false},
	{"id": "bay", "name": "Palm Bay", "unlock": 40,
		"sky": [Color("1a8fe0"), Color("d6f6ff")], "sky_mid": Color("5cc8ff"), "sun": Color("ffffff"), "sun_pos": Vector2(0.25, 0.18),
		"layers": [Color("8fd6e8"), Color("5ec0a8"), Color("3aa58a")], "shape": "islands",
		"g_top": Color("ffe7a8"), "g_edge": Color("e9c272"), "g_body": Color("d9a45e"), "g_dark": Color("b17d40"), "pattern": "pebbles",
		"gravity": 1.0, "friction": 1.0, "fx": "sand", "deco": "palm", "music": 1, "night": false, "water": true},
	{"id": "frost", "name": "Frostbite Peaks", "unlock": 80,
		"sky": [Color("3d7fd0"), Color("f3e6ff")], "sky_mid": Color("8fb8ee"), "sun": Color("ffffff"), "sun_pos": Vector2(0.7, 0.2),
		"layers": [Color("c9dcf2"), Color("9fbde0"), Color("7c9cc8")], "shape": "peaks",
		"g_top": Color("ffffff"), "g_edge": Color("cfe6ff"), "g_body": Color("8fb3d9"), "g_dark": Color("5f84b0"), "pattern": "ice",
		"gravity": 1.0, "friction": 0.85, "fx": "snow", "deco": "pine", "music": 2, "night": false, "snowfall": true},
	{"id": "spooky", "name": "Spooky Hollow", "unlock": 125,
		"sky": [Color("120a28"), Color("c0507a")], "sky_mid": Color("4a2a72"), "sun": Color("fff6c9"), "sun_pos": Vector2(0.75, 0.2),
		"layers": [Color("3a2a5c"), Color("2a1d45"), Color("1c1230")], "shape": "spooky",
		"g_top": Color("6bbf59"), "g_edge": Color("3f7f3a"), "g_body": Color("3b2c4f"), "g_dark": Color("251a33"), "pattern": "graves",
		"gravity": 1.0, "friction": 1.0, "fx": "leaves", "deco": "deadtree", "music": 3, "night": true, "moon": true},
	{"id": "neon", "name": "Neon Rooftops", "unlock": 165,
		"sky": [Color("070a22"), Color("ff4fa8")], "sky_mid": Color("3a1d6b"), "sun": Color("ff5fd2"), "sun_pos": Vector2(0.5, 0.35),
		"layers": [Color("2a1f5c"), Color("1e1747"), Color("141033")], "shape": "city",
		"g_top": Color("ff3fd8"), "g_edge": Color("00f0ff"), "g_body": Color("27264a"), "g_dark": Color("17162e"), "pattern": "tiles",
		"gravity": 1.0, "friction": 1.0, "fx": "sparks", "deco": "antenna", "music": 4, "night": true, "neon": true},
	{"id": "moon", "name": "Moon Base", "unlock": 205,
		"sky": [Color("05060f"), Color("1d2350")], "sun": Color("8ec5ff"), "sun_pos": Vector2(0.2, 0.25),
		"layers": [Color("3b3f5a"), Color("2c2f46"), Color("202235")], "shape": "craters",
		"g_top": Color("d9dbe6"), "g_edge": Color("aeb2c4"), "g_body": Color("8a8ea3"), "g_dark": Color("5c6075"), "pattern": "craters",
		"gravity": 0.55, "friction": 1.0, "fx": "moondust", "deco": "dish", "music": 5, "night": true, "stars": true, "planet": true},
]

func bike(id: String) -> Dictionary:
	for b in bikes:
		if b.id == id:
			return b
	return bikes[0]

func rider(id: String) -> Dictionary:
	for r in riders:
		if r.id == id:
			return r
	return riders[0]

## Level data, built once per world and kept: the world scripts build every level's piece list
## on each call (world 1 alone is 40 levels), so menus and the daily race must not re-run them.
## Treat the returned dictionaries as read-only.
var _levels := {}

func levels(w: int) -> Array:
	if not _levels.has(w):
		var path := "res://scripts/levels/w%d.gd" % (w + 1)
		# --test-levels: world 1 loads the generator's obstacle test file (tools/gen_levels.py --test)
		if w == 0 and OS.get_cmdline_user_args().has("--test-levels"):
			path = "res://scripts/levels/wtest.gd"
		var script: GDScript = load(path)
		_levels[w] = script.levels()
	return _levels[w]

## Levels in a world (round 4: world 1 has 40, the others 12 until they are expanded).
func level_count(w: int) -> int:
	return levels(w).size()

func level(w: int, l: int) -> Dictionary:
	return levels(w)[l]

## Bike stat bars (0..1) for the garage.
# --- garage upgrades: each stat has UPGRADE_MAX levels per bike, bought with coins ----------
const UPGRADE_MAX := 4
## bar name -> [bike field, gain per level]
const UPGRADES := {"Speed": ["speed", 0.03], "Power": ["accel", 0.05], "Grip": ["grip", 0.035], "Flip": ["flip", 0.05]}

func upgrade_level(id: String, stat: String) -> int:
	var all: Dictionary = Save.data.get("upgrades", {})
	return int(all.get(id, {}).get(stat, 0))

func upgrade_cost(b: Dictionary, stat: String) -> int:
	var lvl := upgrade_level(b.id, stat)
	return int(round((150.0 + float(b.price) * 0.06) * (lvl + 1) / 10.0)) * 10

func buy_upgrade(b: Dictionary, stat: String) -> bool:
	var lvl := upgrade_level(b.id, stat)
	var cost := upgrade_cost(b, stat)
	if lvl >= UPGRADE_MAX or int(Save.data.coins) < cost:
		return false
	Save.data.coins = int(Save.data.coins) - cost
	if not Save.data.has("upgrades"):
		Save.data["upgrades"] = {}
	var mine: Dictionary = Save.data.upgrades.get(b.id, {})
	mine[stat] = lvl + 1
	Save.data.upgrades[b.id] = mine
	Save.save_game()
	return true

## The bike as it rides with the player's upgrades on it.
func bike_upgraded(b: Dictionary) -> Dictionary:
	var d := b.duplicate()
	for stat in UPGRADES:
		var key: String = UPGRADES[stat][0]
		d[key] = float(b[key]) * (1.0 + float(UPGRADES[stat][1]) * upgrade_level(b.id, stat))
	return d

func bike_bars(b: Dictionary) -> Dictionary:
	return {
		"Speed": inverse_lerp(850.0, 1300.0, b.speed),
		"Power": inverse_lerp(0.9, 1.4, b.accel),
		"Grip": inverse_lerp(1.0, 1.65, b.grip),
		"Flip": inverse_lerp(4.8, 8.4, b.flip),
	}
