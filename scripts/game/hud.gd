extends CanvasLayer
class_name Hud
## In-level HUD, touch controls, pause menu and results screen.

var game: Game
var controls: TouchControls
var root: Control
var time_lbl: Label
var coin_lbl: Label
var target_lbl: Label
var bonus_lbl: Label
var banner_lbl: Label
var start_hint: Control
var pause_layer: Control
var settings_layer: SettingsScreen
var results_layer: Control
var _bonus_total := 0.0
var progress: ProgressTrack
var speed_lines: SpeedLines
var _in_flight := 0
var _combo_lbl: Label
var combo_meter: ComboMeter
var _cd_id := 0
var _label_t := 0.0

func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	speed_lines = SpeedLines.new()
	root.add_child(speed_lines)
	controls = TouchControls.new()
	root.add_child(controls)
	controls.visible = not game.autoplay or OS.get_cmdline_user_args().has("--show-controls")
	# --- top bar ---
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 24
	top.offset_right = -24
	top.offset_top = 16
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	var left := HBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(left)
	left.add_child(UI.pill("", "%d-%d" % [game.world + 1, game.level_idx + 1], 28))
	var cpill := UI.pill("coin", "0", 28)
	coin_lbl = cpill.get_meta("lbl")
	left.add_child(cpill)
	_combo_lbl = UI.label("", 26, Color("ffef8a"), 8)
	left.add_child(_combo_lbl)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_theme_constant_override("separation", -6)
	top.add_child(mid)
	time_lbl = UI.label("0:00.00", 52, Color.WHITE, 14)
	mid.add_child(time_lbl)
	var tg: Array = game.ldef.get("stars", [0, 0])
	target_lbl = UI.label("3 STARS  " + UI.fmt_time(tg[0]), 20, UI.YELLOW, 8)
	mid.add_child(target_lbl)
	progress = ProgressTrack.new()
	progress.custom_minimum_size = Vector2(420, 34)
	progress.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	progress.rider_col = Db.rider(Save.data.rider).get("helmet", UI.ORANGE)
	var lb: LevelBuilder = game.lb
	var span := maxf(1.0, lb.finish_x - lb.start.x)
	for cx in lb.cps:
		progress.cps.append(clampf((cx - lb.start.x) / span, 0.0, 1.0))
	mid.add_child(progress)
	var right := HBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 12)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(right)
	var rb := UI.icon_button("restart", UI.BLUE, 76)
	rb.pressed.connect(func(): game.restart())
	right.add_child(rb)
	var pb := UI.icon_button("pause", UI.PURPLE, 76)
	pb.pressed.connect(func(): show_pause(true))
	right.add_child(pb)
	bonus_lbl = UI.label("", 30, UI.ORANGE, 10)
	bonus_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	bonus_lbl.offset_top = 120
	bonus_lbl.offset_left = -200
	bonus_lbl.offset_right = 200
	root.add_child(bonus_lbl)
	combo_meter = ComboMeter.new()
	combo_meter.set_anchors_preset(Control.PRESET_CENTER_TOP)
	combo_meter.offset_left = -150
	combo_meter.offset_right = 150
	combo_meter.offset_top = 166
	combo_meter.offset_bottom = 226
	combo_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(combo_meter)
	if not game.challenge.is_empty():
		target_lbl.text = "DAILY RACE  beat " + UI.fmt_time(float(game.challenge.target))
		target_lbl.add_theme_color_override("font_color", Color("ff9bf0"))
	banner_lbl = UI.label("", 64, UI.GREEN, 16)
	banner_lbl.set_anchors_preset(Control.PRESET_CENTER)
	banner_lbl.offset_left = -400
	banner_lbl.offset_right = 400
	banner_lbl.offset_top = -170
	banner_lbl.offset_bottom = -90
	banner_lbl.modulate.a = 0.0
	root.add_child(banner_lbl)
	# start hint
	start_hint = UI.label("HOLD  GAS  TO  GO!" if Save.setting("controls") != "easy" else "TAP  TO  GO!", 40, Color.WHITE, 12)
	start_hint.set_anchors_preset(Control.PRESET_CENTER)
	start_hint.offset_left = -400
	start_hint.offset_right = 400
	start_hint.offset_top = -210
	start_hint.offset_bottom = -150
	root.add_child(start_hint)
	var tw := start_hint.create_tween().set_loops()
	tw.tween_property(start_hint, "modulate:a", 0.35, 0.6)
	tw.tween_property(start_hint, "modulate:a", 1.0, 0.6)
	if game.autoplay:
		start_hint.visible = false
	# new riders: name every button until a few seconds into the ride
	if Save.total_stars() < 9 or game.world == 0 and game.level_idx < 2:
		_label_t = 7.0
		controls.label_a = 1.0
	if Save.setting("controls") == "easy":
		# easy mode: any tap on screen starts
		pass

func _unhandled_input(e: InputEvent) -> void:
	if game.state == "ready" and Save.setting("controls") == "easy" and e is InputEventScreenTouch and e.pressed:
		game.state = "run"
		on_start()
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		show_pause(pause_layer == null)

func on_start() -> void:
	banner("GO!", UI.GREEN)
	if start_hint:
		start_hint.queue_free()
		start_hint = null

func update_hud(t: float, coins: int) -> void:
	if _label_t > 0.0 and game.state != "ready":
		_label_t -= get_process_delta_time()
		var a := clampf(_label_t / 1.5, 0.0, 1.0)
		if absf(a - controls.label_a) > 0.01:
			controls.label_a = a
			controls.queue_redraw()
	time_lbl.text = UI.fmt_time(t)
	coin_lbl.text = str(maxi(0, coins - _in_flight))
	if game.bike and game.bike.chassis:
		var lb: LevelBuilder = game.lb
		var f := (game.bike.center().x - lb.start.x) / maxf(1.0, lb.finish_x - lb.start.x)
		progress.set_progress(clampf(f, 0.0, 1.0), game.cp_index)
		var spd: float = game.bike.velocity().length()
		var boosting: bool = game.bike._t < game.bike._boost_until or game.bike.nitro_t > 0.0
		controls.set_nitro(game.nitro, game.bike.nitro_t)
		speed_lines.amount = clampf((spd - 1050.0) / 500.0, 0.0, 1.0) if game.state == "run" else 0.0
		if boosting and game.state == "run":
			speed_lines.amount = maxf(speed_lines.amount, 0.85)

## Nitro pressed with an empty tank: the button shakes.
func nitro_empty() -> void:
	controls.deny()
	Sfx.play("error", -10.0)

## A collected coin flies from the world into the HUD counter.
func coin_fly(world_pos: Vector2, combo: int) -> void:
	var from: Vector2 = game.get_viewport().get_canvas_transform() * world_pos
	var to := coin_lbl.global_position + Vector2(-26, coin_lbl.size.y * 0.5)
	var c := UI.coin_icon(30)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = from - Vector2(15, 15)
	root.add_child(c)
	_in_flight += 1
	var ctrl := from.lerp(to, 0.5) + Vector2(0, 120)
	var tw := c.create_tween()
	tw.tween_method(func(k: float):
		var a := from.lerp(ctrl, k)
		var b := ctrl.lerp(to, k)
		c.position = a.lerp(b, k) - Vector2(15, 15)
		c.scale = Vector2.ONE * lerpf(1.3, 0.8, k), 0.0, 1.0, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		c.queue_free()
		_in_flight = maxi(0, _in_flight - 1)
		coin_lbl.pivot_offset = coin_lbl.size * 0.5
		coin_lbl.scale = Vector2(1.45, 1.45)
		var t2 := coin_lbl.create_tween()
		t2.tween_property(coin_lbl, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	if combo >= 3:
		_combo_lbl.text = "x%d" % combo
		_combo_lbl.modulate.a = 1.0
		_combo_lbl.pivot_offset = Vector2(0, 16)
		_combo_lbl.scale = Vector2(1.3, 1.3)
		var t3 := _combo_lbl.create_tween()
		t3.tween_property(_combo_lbl, "scale", Vector2.ONE, 0.15)
		t3.tween_interval(0.9)
		t3.tween_property(_combo_lbl, "modulate:a", 0.0, 0.3)

func flip_toast(n: int, sec: float) -> void:
	_bonus_total += sec
	bonus_lbl.text = "-%.1fs FLIP BONUS" % sec
	bonus_lbl.modulate.a = 1.0
	bonus_lbl.pivot_offset = Vector2(200, 20)
	bonus_lbl.scale = Vector2(1.4, 1.4)
	var t := bonus_lbl.create_tween()
	t.tween_property(bonus_lbl, "scale", Vector2.ONE, 0.2)
	t.tween_interval(0.9)
	t.tween_property(bonus_lbl, "modulate:a", 0.0, 0.4)
	var t2 := time_lbl.create_tween()
	time_lbl.modulate = UI.ORANGE
	t2.tween_property(time_lbl, "modulate", Color.WHITE, 0.6)
	var _n := n

func combo_update(n: int, pts: int, left: float) -> void:
	combo_meter.n = n
	combo_meter.pts = pts
	combo_meter.left = left
	if n >= 2 and combo_meter.shown < 1.0:
		combo_meter.pop()
	combo_meter.queue_redraw()

func combo_banked(v: int) -> void:
	combo_meter.finish("+%d" % v, UI.YELLOW)

func combo_lost() -> void:
	combo_meter.finish("COMBO LOST", UI.RED)

func banner(text: String, col: Color) -> void:
	banner_lbl.text = text
	banner_lbl.label_settings = UI.ls(60, col, 16)
	banner_lbl.pivot_offset = Vector2(400, 40)
	banner_lbl.scale = Vector2(0.5, 0.5)
	banner_lbl.modulate.a = 1.0
	var t := banner_lbl.create_tween()
	t.tween_property(banner_lbl, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.8)
	t.tween_property(banner_lbl, "modulate:a", 0.0, 0.35)

## Android Back: pause, resume, or leave the results screen.
func on_back() -> void:
	if settings_layer:
		settings_layer.close()
	elif results_layer:
		game.exit_requested.emit("levels")
	elif pause_layer:
		show_pause(false)
	elif game.state != "finished":
		show_pause(true)

func on_crash() -> void:
	pass

func on_respawn() -> void:
	pass

# --------------------------------------------------------------------------
func _dim() -> ColorRect:
	var d := ColorRect.new()
	d.color = Color(0.05, 0.05, 0.1, 0.6)
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	return d

func show_pause(on: bool) -> void:
	if game.state == "finished":
		return
	if on and pause_layer == null:
		_cd_id += 1   # cancels a resume countdown still running
		game.pause(true)
		Sfx.play("select")
		pause_layer = _dim()
		root.add_child(pause_layer)
		var p := UI.panel()
		p.set_anchors_preset(Control.PRESET_CENTER)
		pause_layer.add_child(p)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 16)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		p.add_child(v)
		v.add_child(UI.label("PAUSED", 56, UI.YELLOW, 14))
		v.add_child(UI.label("%d-%d  %s" % [game.world + 1, game.level_idx + 1, String(game.ldef.get("name", ""))], 24, Color("c9cee0"), 6))
		var b1 := UI.icon_text_button("play", "RESUME", UI.GREEN, Vector2(560, 88))
		b1.pressed.connect(func(): show_pause(false))
		v.add_child(b1)
		var nav := HBoxContainer.new()
		nav.alignment = BoxContainer.ALIGNMENT_CENTER
		nav.add_theme_constant_override("separation", 14)
		v.add_child(nav)
		for d in [["RESTART", "restart", UI.BLUE, func(): game.restart()],
				["LEVELS", "grid", UI.PURPLE, func(): game.exit_requested.emit("levels")],
				["HOME", "home", UI.ORANGE, func(): game.exit_requested.emit("home")],
				["SETTINGS", "gear", Color("5a6178"), func(): _open_settings()]] \
				+ ([["CHECKPOINT", "flag", UI.GREEN, func(): show_pause(false); game.back_to_checkpoint()]] if game.cp_index >= 0 else []):
			var col := VBoxContainer.new()
			col.add_theme_constant_override("separation", 4)
			var ib := UI.icon_button(d[1], d[2], 92)
			ib.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			ib.pressed.connect(d[3])
			col.add_child(ib)
			col.add_child(UI.label(d[0], 20, Color.WHITE, 6))
			col.custom_minimum_size = Vector2(128, 0)
			nav.add_child(col)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 16)
		v.add_child(row)
		row.add_child(_toggle("SOUND", "sound"))
		row.add_child(_toggle("MUSIC", "music"))
		await get_tree().process_frame
		UI.keep_centered(p, root)
		UI.pop_in(p)
	elif not on and pause_layer:
		pause_layer.queue_free()
		pause_layer = null
		if game.state == "run" and not game.autoplay:
			_resume_countdown()
		else:
			game.pause(false)

## 3-2-1 before the ride carries on, so a pause in mid-air doesn't throw you straight back in.
func _resume_countdown() -> void:
	_cd_id += 1
	var id := _cd_id
	for n in ["3", "2", "1"]:
		banner(n, UI.YELLOW)
		Sfx.play("tap", -6.0)
		await get_tree().create_timer(0.36).timeout
		if id != _cd_id or pause_layer != null:
			return
	banner_lbl.modulate.a = 0.0
	game.pause(false)

func _open_settings() -> void:
	if settings_layer:
		return
	Sfx.play("select")
	pause_layer.visible = false
	settings_layer = SettingsScreen.new()
	settings_layer.overlay = true
	settings_layer.music_track = "w%d" % (game.world + 1)
	settings_layer.on_close = func():
		settings_layer = null
		controls.reload()
		game.reset_tilt()
		# rebuild the pause panel so its sound/music toggles show the new values
		if pause_layer:
			pause_layer.queue_free()
			pause_layer = null
			game.pause(false)
			show_pause(true)
	root.add_child(settings_layer)

func _toggle(text: String, key: String) -> Button:
	var on: bool = Save.setting(key)
	var b := UI.button(text + (" ON" if on else " OFF"), UI.GREEN if on else Color("6b6f80"), Vector2(162, 64), 24)
	b.pressed.connect(func():
		Save.set_setting(key, not Save.setting(key))
		var now: bool = Save.setting(key)
		b.text = text + (" ON" if now else " OFF")
		var sb: StyleBoxFlat = b.get_theme_stylebox("normal").duplicate()
		sb.bg_color = UI.GREEN if now else Color("6b6f80")
		b.add_theme_stylebox_override("normal", sb)
		if key == "music":
			if now: Sfx.music("w%d" % (game.world + 1))
			else: Sfx.music_stop())
	return b

# --------------------------------------------------------------------------
func show_results(r: Dictionary) -> void:
	controls.visible = false
	if game.autoplay and not "--show-results" in OS.get_cmdline_user_args():
		return
	results_layer = _dim()
	root.add_child(results_layer)
	var p := UI.panel(UI.PANEL)
	p.custom_minimum_size = Vector2(620, 0)
	results_layer.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var title := "LEVEL COMPLETE!" if not r.new_best else "NEW BEST TIME!"
	v.add_child(UI.label(title, 48, UI.YELLOW, 14))
	# stars
	var srow := HBoxContainer.new()
	srow.alignment = BoxContainer.ALIGNMENT_CENTER
	srow.add_theme_constant_override("separation", 18)
	srow.custom_minimum_size = Vector2(0, 110)
	v.add_child(srow)
	var stars: Array = []
	for i in 3:
		var s := UI.star_icon(96, false)
		srow.add_child(s)
		stars.append(s)
	var big := UI.label(UI.fmt_time(r.time), 60, Color.WHITE, 14)
	v.add_child(big)
	var tg: Array = r.targets
	var info := "Ride %s   Flips %d   Stunt bonus -%.1fs   Crashes %d" % [UI.fmt_time(r.raw), r.flips, r.bonus, r.crashes]
	var il := UI.label(info, 22, Color("c9cee0"), 0)
	v.add_child(il)
	var tl := UI.label("2 stars %s   3 stars %s   Best %s" % [UI.fmt_time(tg[1]), UI.fmt_time(tg[0]), UI.fmt_time(r.best)], 22, Color("c9cee0"), 0)
	v.add_child(tl)
	if int(r.get("combo_coins", 0)) > 0:
		v.add_child(UI.label("Stunt combos +%d   (best chain x%d)" % [r.combo_coins, r.best_combo], 24, UI.YELLOW, 6))
	if r.get("daily", false):
		var dt := "DAILY RACE WON!  +%d" % Game.DAILY_REWARD if r.daily_won else "Daily race: beat %s to win" % UI.fmt_time(r.daily_target)
		v.add_child(UI.label(dt, 28 if r.daily_won else 22, Color("ff9bf0"), 8))
	var mcard: MysteryCard = null
	if r.get("m_target", "") != "":
		mcard = MysteryCard.new()
		mcard.bike_def = Db.bike(r.m_target)
		mcard.progress = r.m_before
		mcard.custom_minimum_size = Vector2(560, 96)
		v.add_child(mcard)
	var crow := HBoxContainer.new()
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	crow.add_child(UI.coin_icon(40))
	var cl := UI.label("+0", 40, UI.YELLOW, 10)
	crow.add_child(cl)
	v.add_child(crow)
	if not game.autoplay:
		Ads.level_finished()
	if int(r.reward) > 0 and Ads.rewarded_ready():
		crow.add_theme_constant_override("separation", 14)
		var bx := UI.icon_text_button("play", "AD: x2 COINS", UI.PURPLE, Vector2(280, 68), 26)
		crow.add_child(bx)
		bx.pressed.connect(func():
			bx.disabled = true
			var ok: bool = await Ads.rewarded()
			if not is_instance_valid(bx):
				return
			bx.visible = false
			if ok:
				Save.add_coins(r.reward)
				Save.save_game()
				cl.text = "+%d" % (int(r.reward) * 2)
				Sfx.play("unlock", -4.0))
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 16)
	v.add_child(brow)
	var bh := UI.icon_button("home", UI.ORANGE, 84)
	bh.pressed.connect(func(): game.exit_requested.emit("home"))
	brow.add_child(bh)
	var bl := UI.icon_button("grid", UI.PURPLE, 84)
	bl.pressed.connect(func(): game.exit_requested.emit("levels"))
	brow.add_child(bl)
	var br := UI.icon_text_button("restart", "RETRY", UI.BLUE, Vector2(210, 84), 32)
	br.pressed.connect(func(): game.restart())
	brow.add_child(br)
	var has_next := game.level_idx < Db.level_count(game.world) - 1 or game.world < Db.worlds.size() - 1
	if has_next:
		var bn := UI.icon_text_button("next", "NEXT", UI.GREEN, Vector2(220, 84), 32)
		bn.pressed.connect(func(): game.exit_requested.emit("next"))
		brow.add_child(bn)
	await get_tree().process_frame
	UI.keep_centered(p, root)
	UI.pop_in(p)
	# animate stars and coins
	var t := create_tween()
	t.tween_interval(0.45)
	for i in r.stars:
		var s: UI.Icon = stars[i]
		t.tween_callback(func():
			s.kind = "star"
			s.queue_redraw()
			s.pivot_offset = s.size * 0.5
			s.scale = Vector2(1.6, 1.6)
			var st := s.create_tween()
			st.tween_property(s, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			Sfx.play("star", -2.0, 1.0 + i * 0.12)
			Sfx.vibrate(25))
		t.tween_interval(0.32)
	var reward: int = r.reward
	t.tween_method(func(x: float): cl.text = "+%d" % int(x), 0.0, float(reward), 0.6)
	if r.stars == 3 and r.old_stars < 3:
		t.tween_callback(func(): Sfx.play("win3", -4.0))
	if mcard:
		t.tween_method(func(x: float): mcard.progress = x; mcard.queue_redraw(), float(r.m_before), float(r.m_after), 0.7)
		if r.m_unlocked:
			t.tween_callback(func():
				Sfx.play("unlock", -1.0)
				Sfx.vibrate(60)
				banner("NEW BIKE: %s!" % mcard.bike_def.name.to_upper(), UI.GREEN))
			t.tween_method(func(x: float): mcard.door = x; mcard.queue_redraw(), 1.0, 0.0, 0.8)
	var ach: Array = Save.data.get("ach_new", [])
	if ach.size() > 0:
		Save.data.erase("ach_new")
		t.tween_callback(func():
			for id in ach:
				for a in Achievements.LIST:
					if a.id == id:
						banner("%s  +%d" % [a.name, a.reward], UI.YELLOW)
						Sfx.play("unlock", -3.0))



## Garage door that rolls up over the next mystery bike as the meter fills.
class MysteryCard extends Control:
	var bike_def: Dictionary
	var progress := 0.0
	var door := 1.0
	var _art: Node2D
	var _bike: BikeArt
	func _ready() -> void:
		_art = Node2D.new()
		_art.position = Vector2(80, 58)
		_art.scale = Vector2(0.62, 0.62)
		add_child(_art)
		_bike = ArtFactory.bike(bike_def)
		_art.add_child(_bike)
		for p in [Bike.REAR, Bike.FRONT]:
			var w := ArtFactory.wheel(bike_def)
			w.position = p
			_art.add_child(w)
		var dl := DoorLayer.new()
		dl.card = self
		add_child(dl)
	func _process(_d: float) -> void:
		# silhouette until revealed
		_art.modulate = Color(0.05, 0.05, 0.1) if door > 0.02 else Color.WHITE
	func _draw() -> void:
		var box := Rect2(10, 4, 140, 88)
		draw_rect(box.grow(3), UI.OUT)
		draw_rect(box, Color("39405a"))
		var f := UI.font()
		var title: String = "MYSTERY BIKE" if door > 0.02 else str(bike_def.name).to_upper()
		draw_string(f, Vector2(170, 34), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
		var bar := Rect2(170, 50, 370, 28)
		draw_rect(bar.grow(3), UI.OUT)
		draw_rect(bar, Color(0, 0, 0, 0.4))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(progress, 0.0, 1.0), bar.size.y)), UI.GREEN)
		draw_string(f, bar.position + Vector2(bar.size.x * 0.5 - 24, 22), "%d%%" % int(round(progress * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
		for c in get_children():
			if c is Node2D:
				c.queue_redraw()


## Drawn after the bike so the door covers it.
class DoorLayer extends Node2D:
	var card: MysteryCard
	func _draw() -> void:
		var box := Rect2(10, 4, 140, 88)
		var dh := box.size.y * card.door
		if dh <= 1.0:
			return
		# door is mostly closed but shows the bottom strip of the silhouette as progress grows
		dh *= lerpf(1.0, 0.55, clampf(card.progress, 0.0, 1.0))
		draw_rect(Rect2(box.position, Vector2(box.size.x, dh)), Color("6b7a99"))
		var y := box.position.y + 8.0
		while y < box.position.y + dh:
			draw_line(Vector2(box.position.x, y), Vector2(box.end.x, y), Color("4a5675"), 3)
			y += 11.0
		draw_rect(Rect2(box.position.x, box.position.y + dh - 6, box.size.x, 6), Color("ffd23f"))


## Track progress: rider helmet slides toward the finish flag past checkpoint pips.
class ProgressTrack extends Control:
	var frac := 0.0
	var cps: Array = []
	var reached := -1
	var rider_col := Color.ORANGE
	func set_progress(f: float, cp: int) -> void:
		if absf(f - frac) > 0.001 or cp != reached:
			frac = f
			reached = cp
			queue_redraw()
	func _draw() -> void:
		var x0 := 14.0
		var x1 := size.x - 30.0
		var y := size.y * 0.5
		draw_line(Vector2(x0, y), Vector2(x1, y), UI.OUT, 14, true)
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(1, 1, 1, 0.25), 8, true)
		var fx := lerpf(x0, x1, frac)
		draw_line(Vector2(x0, y), Vector2(fx, y), UI.GREEN, 8, true)
		for i in cps.size():
			var cx := lerpf(x0, x1, cps[i])
			draw_circle(Vector2(cx, y), 8, UI.OUT)
			draw_circle(Vector2(cx, y), 5.5, UI.GREEN if i <= reached else Color(0.85, 0.85, 0.9))
		# finish flag
		draw_line(Vector2(x1 + 4, y + 10), Vector2(x1 + 4, y - 15), UI.OUT, 4)
		for r in 2:
			for c in 3:
				var col := Color.WHITE if (r + c) % 2 == 0 else UI.OUT
				draw_rect(Rect2(x1 + 6 + c * 6, y - 15 + r * 6, 6, 6), col)
		draw_rect(Rect2(x1 + 6, y - 15, 18, 12), UI.OUT, false, 2)
		# rider helmet
		draw_circle(Vector2(fx, y), 12, UI.OUT)
		draw_circle(Vector2(fx, y), 9, rider_col)
		draw_rect(Rect2(fx + 1, y - 3, 8, 5), Color(0.15, 0.2, 0.3))


## Streaks that rush past at top speed and during boosts.
class SpeedLines extends Control:
	var amount := 0.0
	var _shown := 0.0
	var _lines: Array = []
	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in 22:
			_lines.append(_new_line(true))
	func _new_line(anywhere: bool) -> Dictionary:
		var s := get_viewport_rect().size if is_inside_tree() else Vector2(1600, 720)
		return {"x": randf_range(0, s.x) if anywhere else s.x + randf_range(0, 300), "y": randf_range(40, s.y - 40), "len": randf_range(80, 260), "sp": randf_range(2200, 3600), "w": randf_range(2, 5)}
	func _process(delta: float) -> void:
		_shown = move_toward(_shown, amount, delta * 3.0)
		if _shown <= 0.01:
			if visible:
				visible = false
			return
		visible = true
		for i in _lines.size():
			var l: Dictionary = _lines[i]
			l.x -= l.sp * delta
			if l.x + l.len < 0:
				_lines[i] = _new_line(false)
		queue_redraw()
	func _draw() -> void:
		var s := size
		for l in _lines:
			# keep the centre clear so the bike stays readable
			var cy := absf(l.y - s.y * 0.5) / (s.y * 0.5)
			var a := _shown * 0.45 * clampf(cy * 1.6 - 0.2, 0.0, 1.0)
			if a <= 0.01:
				continue
			draw_line(Vector2(l.x, l.y), Vector2(l.x + l.len, l.y), Color(1, 1, 1, a), l.w, true)


## Stunt-chain meter under the timer: "COMBO x3", the coins it's worth, and a
## bar that drains while you're on the ground.
class ComboMeter extends Control:
	var n := 0
	var pts := 0
	var left := 0.0
	var shown := 0.0
	var _msg := ""
	var _msg_col := Color.WHITE
	var _tw: Tween
	func pop() -> void:
		_msg = ""
		if _tw:
			_tw.kill()
		shown = 1.0
		modulate.a = 1.0
		pivot_offset = size * 0.5
		scale = Vector2(1.3, 1.3)
		_tw = create_tween()
		_tw.tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	func finish(msg: String, col: Color) -> void:
		_msg = msg
		_msg_col = col
		n = 0
		queue_redraw()
		if _tw:
			_tw.kill()
		_tw = create_tween()
		_tw.tween_interval(0.7)
		_tw.tween_property(self, "modulate:a", 0.0, 0.35)
		_tw.tween_callback(func(): shown = 0.0; _msg = ""; queue_redraw())
	func _draw() -> void:
		var f := UI.font()
		var w := size.x
		if _msg != "":
			_text(f, _msg, 34, _msg_col, 30)
			return
		if n < 2:
			return
		_text(f, "COMBO x%d   %d" % [n, pts * n], 30, Color("ffef8a"), 28)
		var bar := Rect2(w * 0.5 - 110, 42, 220, 10)
		draw_rect(bar.grow(3), UI.OUT)
		draw_rect(bar, Color(1, 1, 1, 0.18))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * left, bar.size.y)), UI.ORANGE if left > 0.3 else UI.RED)
	func _text(f: Font, t: String, sz: int, col: Color, y: float) -> void:
		for o in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(2, 2)]:
			draw_string(f, Vector2(0, y) + o, t, HORIZONTAL_ALIGNMENT_CENTER, size.x, sz, UI.OUT)
		draw_string(f, Vector2(0, y), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, sz, col)
