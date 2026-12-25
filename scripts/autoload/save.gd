extends Node
## Player progress and settings. Atomic write with a backup copy.

const PATH := "user://save.json"
const BAK := "user://save.bak.json"
## Bumped when the level layouts change: times, ghosts and picked-up coin ids recorded on the old
## layouts no longer mean anything (round 4, 2026-12-19: 12 longer levels per world).
const LAYOUT := 4   # 4: every world rebuilt, skill obstacles (round 5, 2026-12-19); 3: world 1 as 40 levels

var data: Dictionary = {}

func _defaults() -> Dictionary:
	return {
		"v": 1,
		"layout": LAYOUT,      # level layout generation; see _migrate
		"coins": 0,
		"bike": "dusty",
		"rider": "max",
		"owned_bikes": ["dusty"],
		"owned_riders": ["max"],
		"levels": {},          # "w-l": {"stars":int, "best":float, "coins":[ids]}
		"ghosts": {},          # "w-l": PackedFloat32Array as Array (x,y,rot per sample)
		"stats": {"flips": 0, "crashes": 0, "runs": 0, "finishes": 0, "coins_total": 0, "distance": 0.0, "air_time": 0.0},
		"ach": [],
		"daily_day": -1,
		"daily_streak": 0,
		"daily_race": -1,      # day number the daily race was last won
		"mystery": 0.0,
		"upgrades": {},        # bike id -> {"Speed": lvl, "Power": lvl, "Grip": lvl, "Flip": lvl}
		"settings": {"sound": true, "music": true, "vibrate": true, "controls": "classic", "lefty": false, "btn_scale": 1.0, "ghost": true, "quality": 1, "tilt": false, "tilt_sens": 1.0, "art": "rendered"},
		"seen_tutorial": false,
	}

func _ready() -> void:
	load_game()

func load_game() -> void:
	data = _defaults()
	var loaded = _read(PATH)
	if loaded == null:
		loaded = _read(BAK)
	if loaded is Dictionary:
		_merge(data, loaded)
		if not loaded.has("layout") or int(loaded.layout) < LAYOUT:
			_migrate()

## Old layouts -> new: keep stars and "finished" (so nothing earned is lost or re-locked),
## drop best times, ghost replays and coin ids, which belonged to the old tracks.
func _migrate() -> void:
	for k in data.levels.keys():
		var r: Dictionary = data.levels[k]
		if r.has("best"):
			r.erase("best")
			r["done"] = true
		r.erase("coins")
	data.ghosts = {}
	data.erase("daily_pick")
	data.layout = LAYOUT
	save_game()

func _merge(dst: Dictionary, src: Dictionary) -> void:
	for k in src.keys():
		if dst.has(k) and dst[k] is Dictionary and src[k] is Dictionary and k != "levels" and k != "ghosts":
			_merge(dst[k], src[k])
		else:
			dst[k] = src[k]

func _read(p: String):
	if not FileAccess.file_exists(p):
		return null
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return null
	var j = JSON.parse_string(f.get_as_text())
	return j

func save_game() -> void:
	var txt := JSON.stringify(data)
	var tmp := PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(txt)
	f.close()
	if FileAccess.file_exists(PATH):
		DirAccess.copy_absolute(PATH, BAK)
	DirAccess.rename_absolute(tmp, PATH)

# --- helpers ---------------------------------------------------------------
func setting(k: String):
	if k == "controls":
		# QA: --controls=classic|easy overrides the save for this run (never written back)
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--controls="):
				return a.trim_prefix("--controls=")
	return data.settings.get(k)

func set_setting(k: String, v) -> void:
	data.settings[k] = v
	save_game()

func level_key(w: int, l: int) -> String:
	return "%d-%d" % [w, l]

func level_rec(w: int, l: int) -> Dictionary:
	return data.levels.get(level_key(w, l), {})

func stars(w: int, l: int) -> int:
	return int(level_rec(w, l).get("stars", 0))

func total_stars() -> int:
	var t := 0
	for k in data.levels.keys():
		t += int(data.levels[k].get("stars", 0))
	return t

func world_stars(w: int) -> int:
	var t := 0
	for l in range(Db.level_count(w)):
		t += stars(w, l)
	return t

func is_level_unlocked(w: int, l: int) -> bool:
	if not is_world_unlocked(w):
		return false
	if l == 0:
		return true
	return level_done(w, l - 1)

## Finished at least once. "done" survives a layout change (round 4 rebuilt every level),
## "best" is a time on the current layout.
func level_done(w: int, l: int) -> bool:
	var r := level_rec(w, l)
	return r.has("best") or bool(r.get("done", false))

func is_world_unlocked(w: int) -> bool:
	return total_stars() >= int(Db.worlds[w].unlock)

func add_coins(n: int) -> void:
	data.coins = int(data.coins) + n
	if n > 0:
		data.stats.coins_total = int(data.stats.coins_total) + n

func stat_add(k: String, v) -> void:
	data.stats[k] = data.stats.get(k, 0) + v

func has_ach(id: String) -> bool:
	return id in data.ach
