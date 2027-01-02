extends Node
## Screen router + command-line QA hooks.

var screen: Node
var args: Dictionary = {}
var _shot_dir := ""
var _shot_every := 0.0
var _shot_t := 0.0
var _shot_n := 0
var _qa_queue: Array = []
var _qa_results: Array = []
var _qa_timeout := 0.0
var cur_world := 0
var _perf: Dictionary = {}

func _ready() -> void:
	# Android Back steps back through the menus instead of killing the game
	get_tree().set_quit_on_go_back(false)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_shot_dir = args.get("shots", "")
	_shot_every = float(args.get("shot-every", "1.0"))
	if args.has("art"):
		# --art=classic | rendered : force the art style (tools, screenshots, A/B checks)
		ArtFactory.force_mode = args.art
	if args.has("rider"):
		Save.data.rider = args.rider
	if args.has("bike"):
		Save.data.bike = args.bike
	if args.has("rider-sheet"):
		var rs := preload("res://scripts/tools/rider_sheet.gd").new()
		rs.out = args["rider-sheet"]
		add_child(rs)
		return
	if args.has("make-icons"):
		var im := preload("res://scripts/tools/icon_maker.gd").new()
		im.out_dir = args["make-icons"]
		add_child(im)
		return
	if args.has("qa"):
		# --qa=all or --qa=1 (world) : run the bot over levels and print results
		var which: String = args.qa
		# --qa=W-L runs a single level (a fresh process per level is fully repeatable)
		for w in Db.worlds.size():
			for l in Db.level_count(w):
				if which == "all" or str(w + 1) == which or "%d-%d" % [w + 1, l + 1] == which:
					_qa_queue.append([w, l])
		_next_qa()
		return
	if args.has("preview"):
		var pp: PackedStringArray = args.preview.split("-")
		_preview(int(pp[0]) - 1, int(pp[1]) - 1)
		return
	if args.has("level"):
		var p: PackedStringArray = args.level.split("-")
		start_level(int(p[0]) - 1, int(p[1]) - 1, args.has("autoplay"))
		return
	match args.get("screen", ""):
		"worlds": show_worlds()
		"levels": show_levels(int(args.get("w", "1")) - 1)
		"garage": show_garage(args.get("tab", "bikes"))
		"riders": show_garage("riders")
		"settings": show_settings()
		_: show_home()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		# a call, a notification shade or the home button: pause the ride instead of letting it crash
		if screen is Game and not screen.autoplay and screen.state in ["run", "crashed"]:
			screen.hud.show_pause(true)

func _on_back() -> void:
	if screen is Game:
		screen.hud.on_back()
	elif screen is HomeScreen:
		if not screen.close_popup():
			screen.confirm_quit()
	elif screen is LevelSelect:
		Sfx.play("back")
		show_worlds()
	elif screen != null:
		Sfx.play("back")
		show_home()

func _clear() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	if screen:
		# leave the "game" group now: the new level is built this same frame and its
		# props look the game up by group (the old one lingers until the frame ends)
		if screen.is_in_group("game"):
			screen.remove_from_group("game")
		# take a level out of the physics world in one controlled step before freeing it:
		# stop its processing and remove it from the tree now, so no physics callback, tween or
		# timer can reach a half-freed node (freeing a live level crashed Godot now and then).
		# Not allowed inside a physics callback: there the plain queue_free path is used.
		if screen is Game and not Engine.is_in_physics_frame():
			screen.process_mode = Node.PROCESS_MODE_DISABLED
			remove_child(screen)
		screen.queue_free()
		screen = null

func show_home() -> void:
	_clear()
	screen = HomeScreen.new()
	screen.main = self
	add_child(screen)
	Sfx.music("menu")

func show_levels(w: int) -> void:
	_clear()
	cur_world = w
	screen = LevelSelect.new()
	screen.main = self
	screen.world = w
	add_child(screen)
	Sfx.music("menu")

func show_worlds() -> void:
	_clear()
	screen = WorldSelect.new()
	screen.main = self
	add_child(screen)
	Sfx.music("menu")

func show_garage(tab := "bikes") -> void:
	_clear()
	screen = Garage.new()
	screen.main = self
	screen.tab = tab
	add_child(screen)
	Sfx.music("menu")

func show_settings() -> void:
	_clear()
	screen = SettingsScreen.new()
	screen.main = self
	add_child(screen)

func start_level(w: int, l: int, auto := false, challenge := {}) -> void:
	_clear()
	cur_world = w
	var g := Game.new()
	g.challenge = challenge
	screen = g
	add_child(g)
	g.setup(w, l, auto)
	g.exit_requested.connect(func(action: String): _on_game_exit(action, w, l, challenge))

## Daily race: one level picked from the date, same for everyone that day,
## among levels you've already finished. Beat its 3-star time for a bonus.
static func daily_race() -> Dictionary:
	var day := int(Time.get_unix_time_from_system() / 86400.0)
	# the pick is stored for the day, so finishing more levels doesn't change it
	var saved: Dictionary = Save.data.get("daily_pick", {})
	var pick: Array = []
	if int(saved.get("day", -1)) == day:
		pick = [int(saved.w), int(saved.l)]
	else:
		var pool: Array = []
		for w in Db.worlds.size():
			for l in Db.level_count(w):
				if Save.stars(w, l) > 0:
					pool.append([w, l])
		if pool.is_empty():
			return {}
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("daily-%d" % day)
		pick = pool[rng.randi() % pool.size()]
		Save.data["daily_pick"] = {"day": day, "w": pick[0], "l": pick[1]}
		Save.save_game()
	var ld: Dictionary = Db.level(pick[0], pick[1])
	var tg: Array = ld.get("stars", [0.0, 0.0])
	return {"day": day, "w": pick[0], "l": pick[1], "target": float(tg[0]),
		"done": int(Save.data.get("daily_race", -1)) == day}

func _on_game_exit(action: String, w: int, l: int, challenge := {}) -> void:
	if Ads.busy():
		return
	match action:
		"restart":
			start_level(w, l, false, challenge)
		"next":
			var nl := l + 1
			var nw := w
			if nl >= Db.level_count(w):
				nl = 0
				nw += 1
			await Ads.maybe_break(w, l)
			if nw < Db.worlds.size() and Save.is_level_unlocked(nw, nl):
				start_level(nw, nl)
			else:
				show_worlds()
		"levels":
			show_levels(w)
		_:
			show_home()

# --- level preview: zoomed-out screenshots of a whole level ---------------------
func _preview(w: int, l: int) -> void:
	start_level(w, l, false)
	var g: Game = screen
	g.hud.visible = false
	g.set_physics_process(false)
	g.bike.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	var z := 0.3
	var vw := 1280.0 / z
	var x := -300.0 + vw * 0.5
	var i := 0
	while x - vw * 0.5 < g.lb.finish_x + 600:
		var gy := g.lb.ground_y_near(x)
		g.cam.zoom = Vector2(z, z)
		g.cam.global_position = Vector2(x, gy - 300)
		g.cam.reset_physics_interpolation()
		for k in 4:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/prev_%d-%d_%d.png" % [args.get("out", "."), w + 1, l + 1, i])
		i += 1
		x += vw * 0.92
	quit_game()

## Quit cleanly: free the current screen first and let the physics server drop its bodies.
## Quitting with a level still in the tree crashed Godot 4.7 on shutdown (segfault after
## the last QA line; seen on most QA runs).
var _quitting := false
func quit_game() -> void:
	if _quitting:
		return
	_quitting = true
	Sfx.shutdown()
	_clear()
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().process_frame
	get_tree().quit()

# --- QA -----------------------------------------------------------------------
func _next_qa() -> void:
	if _qa_queue.is_empty():
		print("QA_DONE")
		for r in _qa_results:
			print(r)
		quit_game()
		return
	var wl: Array = _qa_queue.pop_front()
	_qa_timeout = 800.0   # round 5: Moon levels run 2+ min with gate waits, plus respawns
	if args.has("perf"):
		# --perf: leak check. Free the last level, let two frames pass so queue_free runs,
		# then count what is still alive. A leak shows up as numbers that grow level by level.
		_clear()
		await get_tree().process_frame
		await get_tree().process_frame
		print("PERF before %d-%d nodes=%d objects=%d resources=%d orphans=%d mem=%.1fMB" % [wl[0] + 1, wl[1] + 1,
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT),
			Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
		_perf = {"n": 0, "proc": 0.0, "phys": 0.0, "proc_max": 0.0, "phys_max": 0.0}
		var t0 := Time.get_ticks_usec()
		start_level(wl[0], wl[1], true)
		print("PERF build %d-%d %.1f ms nodes=%d" % [wl[0] + 1, wl[1] + 1, (Time.get_ticks_usec() - t0) / 1000.0,
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		return
	start_level(wl[0], wl[1], true)

func _process(delta: float) -> void:
	if _shot_dir != "":
		_shot_t += delta
		if _shot_t >= _shot_every:
			_shot_t = 0.0
			var img := get_viewport().get_texture().get_image()
			if img:
				img.save_png("%s/shot_%03d.png" % [_shot_dir, _shot_n])
				_shot_n += 1
	if args.has("perf") and screen is Game and not _perf.is_empty():
		# CPU time per frame spent in scripts/processing and in physics, in ms
		var pr := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		var ph := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		_perf.n += 1
		_perf.proc += pr
		_perf.phys += ph
		if _perf.n > 30:
			_perf.proc_max = maxf(_perf.proc_max, pr)
			_perf.phys_max = maxf(_perf.phys_max, ph)
	if args.has("qa") and screen is Game:
		var g: Game = screen
		_qa_timeout -= delta * Engine.time_scale
		if g.state == "finished" or _qa_timeout <= 0.0 or g.crashes > 40:
			var line := "QA %d-%d %s time=%.2f raw=%.2f flips=%d crashes=%d coins=%d/%d" % [g.world + 1, g.level_idx + 1, "OK" if g.state == "finished" else "FAIL", g.time - g.flip_bonus, g.time, g.flips, g.crashes, g.coins_run.size(), g.coins_total]
			if not _perf.is_empty() and _perf.n > 0:
				print("PERF run %d-%d frames=%d proc avg %.2f max %.2f ms, physics avg %.2f max %.2f ms, nodes=%d" % [g.world + 1, g.level_idx + 1,
					_perf.n, _perf.proc / _perf.n, _perf.proc_max, _perf.phys / _perf.n, _perf.phys_max, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
			if args.has("rec-path") and g.state == "finished":
				var arr := []
				for v in g.path_rec:
					arr.append(int(round(v)))
				print("COINPATH %d-%d %s" % [g.world + 1, g.level_idx + 1, JSON.stringify(arr)])
			if g.state != "finished" and g.bike:
				line += " stuck_x=%.0f/%.0f" % [g.bike.center().x, g.lb.finish_x]
			if args.has("coin-miss"):
				# every coin the bot didn't get, with how far it sat above (-) or below (+) the bot's path
				for c in g.find_children("*", "Node2D", true, false):
					if c is Props.Coin and not c.taken:
						var px: float = c.global_position.x
						var py := INF
						for k in range(0, g.path_rec.size() - 2, 2):
							if g.path_rec[k] <= px and g.path_rec[k + 2] >= px:
								var t := (px - g.path_rec[k]) / maxf(g.path_rec[k + 2] - g.path_rec[k], 0.001)
								py = lerpf(g.path_rec[k + 1], g.path_rec[k + 3], t)
								break
						print("MISS %d-%d id=%s at (%.0f,%.0f) path_dy=%s" % [g.world + 1, g.level_idx + 1, c.id, px, c.global_position.y, "%.0f" % (c.global_position.y - py) if py != INF else "none"])
			print(line)
			_qa_results.append(line)
			_next_qa()
	if args.has("quit-after"):
		if Time.get_ticks_msec() > float(args["quit-after"]) * 1000.0:
			quit_game()
