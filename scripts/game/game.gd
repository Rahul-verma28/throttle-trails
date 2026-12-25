extends Node2D
class_name Game
## One level being played.

signal exit_requested(action: String)

const FLIP_BONUS := 0.5
const RESPAWN_DELAY := 1.1
const COMBO_WINDOW := 2.4   # seconds on the ground before a stunt chain banks
# nitro tank 0..1: stunts and coins fill it, one charge burns NITRO_COST for NITRO_TIME seconds
const NITRO_COST := 0.334
const NITRO_TIME := 1.4
const DAILY_REWARD := 150

var world := 0
var level_idx := 0
var ldef: Dictionary
var theme: Dictionary
var lb: LevelBuilder
var bike: Bike
var ragdoll: Ragdoll
var cam: Camera2D
var fx_layer: Node2D
var props_layer: Node2D
var hud: Hud
var ghost: GhostBike

var _shadow: Node2D
var state := "ready"     # ready | run | crashed | finished | paused
var time := 0.0
var flip_bonus := 0.0
var flips := 0
var crashes := 0
var coins_run: Dictionary = {}
var cp_index := -1
var cp_pos := Vector2.ZERO
var cp_time := 0.0
var _respawn_t := 0.0
var _shake := 0.0
var _pending_flip: Dictionary = {}
var _cam_zoom := 1.3
var _look := Vector2.ZERO
var _zoom_kick := 0.0
var _coin_combo := 0
var _tilt_zero := NAN
var nitro := NITRO_COST   # start with one charge so it's discovered on the first level
var _nitro_was := false
var nitro_used := 0
var _coin_last := -9.0
var _land_pt := Vector2.INF
var _land_t := 0.0
var _wheelie_shown := false
var _rec := PackedFloat32Array()
var _rec_t := 0.0
var _dust_t := 0.0
var autoplay := false
var bot: BotDriver
var _slowmo_t := 0.0
var _finish_shown := false
var _trace := "--trace" in OS.get_cmdline_user_args()
var _trace_t := 0.0
# stunt combo: flips, tricks, wheelies and perfect landings chained together.
# Pays coins only; it never touches the clock, so times and stars are unchanged.
var combo_n := 0
var combo_pts := 0
var combo_t := 0.0
var combo_coins := 0
var best_combo := 0
## Daily race: {"day": int, "target": float}; empty for a normal run.
var challenge: Dictionary = {}
## the line the bike actually rode (bot runs): used to build assets/levels/coin_paths.json
var path_rec := PackedFloat32Array()
var _path_maxx := -INF
var coins_total := 0

func _ready() -> void:
	add_to_group("game")

func setup(w: int, l: int, auto := false) -> void:
	world = w
	level_idx = l
	autoplay = auto
	if auto:
		# bot runs are repeatable: same level, same random numbers, any run order
		seed(hash("qa-%d-%d" % [w, l]))
	ldef = Db.level(w, l)
	theme = Db.worlds[w]
	Fx.quality = int(Save.setting("quality"))
	lb = LevelBuilder.new()
	lb.key = "%d-%d" % [w + 1, l + 1]
	lb.build(ldef.pieces)
	if "--dump" in OS.get_cmdline_user_args():
		for d in lb.props:
			print("PROP %s x=%.0f gy=%s" % [d.type, d.x, d.get("gy", 0)])
		for c in lb.chains:
			print("CHAIN %.0f..%.0f" % [c.pts[0].x, c.pts[-1].x])
	var bd := Backdrop.new()
	bd.build(theme)
	add_child(bd)
	var deco := Deco.new()
	deco.build(lb, theme, w * 100 + l)
	add_child(deco)
	var terrain := Terrain.new()
	terrain.build(lb, theme)
	add_child(terrain)
	props_layer = Node2D.new()
	add_child(props_layer)
	var cpi := 0
	var ci := 0
	for d in lb.props:
		var idx := ci
		if d.type == "cp":
			idx = cpi
			cpi += 1
		var n := Props.make(d, lb, theme, idx)
		ci += 1
		if n:
			props_layer.add_child(n)
	_collect_cull()
	fx_layer = Node2D.new()
	fx_layer.z_index = 10
	add_child(fx_layer)
	cam = Camera2D.new()
	cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS   # physics interpolation needs it (silences a warning per level)
	add_child(cam)
	cam.make_current()
	cp_pos = Vector2(lb.start.x, lb.ground_y(lb.start.x))
	# ghost of the best run
	var gdata = Save.data.ghosts.get(Save.level_key(w, l))
	if gdata is Array and gdata.size() > 9 and Save.setting("ghost") and not autoplay:
		ghost = GhostBike.new()
		ghost.setup(PackedFloat32Array(gdata), Db.bike(Save.data.bike))
		add_child(ghost)
	hud = Hud.new()
	hud.game = self
	add_child(hud)
	_spawn_bike(cp_pos, true)
	cam.global_position = bike.center() + Vector2(220, -40)
	cam.reset_smoothing()
	if autoplay:
		bot = BotDriver.new()
		bot.game = self
		bot.gas_only = OS.get_cmdline_user_args().has("--gas-only")
		bot.pro = OS.get_cmdline_user_args().has("--pro-only")
	Sfx.music("w%d" % (w + 1))
	Save.stat_add("runs", 1)

func _spawn_bike(at: Vector2, first := false) -> void:
	if bike:
		bike.queue_free()
	bike = Bike.new()
	add_child(bike)
	move_child(bike, props_layer.get_index() + 1)
	var bdef := Db.bike(Save.data.bike)
	if not autoplay:
		bdef = Db.bike_upgraded(bdef)   # QA bots ride stock bikes so results stay comparable
	var rdef := Db.rider(Save.data.rider)
	var gy := lb.ground_y_near(at.x)
	bike.setup(bdef, rdef, Vector2(at.x, gy - 42), theme.gravity, theme.friction)
	bike.dust_col = _dust_col()
	bike.crashed.connect(_on_crash, CONNECT_DEFERRED)
	if _shadow == null:
		_shadow = BikeShadow.new()
		_shadow.game = self
		add_child(_shadow)
		move_child(_shadow, props_layer.get_index() + 1)
	bike.landed.connect(_on_landed)
	Sfx.engine(true, bdef.style)
	if not first:
		bike.frozen_input = false

# --------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if bike == null:
		return
	_read_input()
	if state == "ready" and (bike.gas > 0 or bike.brake > 0 or bike.lean != 0):
		state = "run"
		hud.on_start()
	if state == "run" or state == "crashed":
		time += delta
	if state == "run":
		_rec_t += delta
		if _rec_t >= 1.0 / 30.0:
			_rec_t -= 1.0 / 30.0
			var c := bike.center()
			_rec.append_array(PackedFloat32Array([c.x, c.y, bike.chassis.rotation]))
		if autoplay and not bike.is_crashed and bike.center().x > _path_maxx + 12.0:
			_path_maxx = bike.center().x
			path_rec.append_array(PackedFloat32Array([bike.center().x, bike.center().y]))
		if bike.center().y > lb.bottom - 200.0:
			hazard_hit(bike, "fell")
		if bike.wheelie_t > 1.4 and not _wheelie_shown:
			_wheelie_shown = true
			popup("WHEELIE!", bike.center() + Vector2(0, -110), UI.YELLOW)
		elif bike.wheelie_t == 0.0:
			_wheelie_shown = false
		if _wheelie_shown and bike.wheelie_t > 1.4 and not bike.has_meta("wheelie_combo"):
			bike.set_meta("wheelie_combo", true)
			_combo_add(1)
		elif bike.wheelie_t == 0.0 and bike.has_meta("wheelie_combo"):
			bike.remove_meta("wheelie_combo")
		_combo_tick(delta)
		# confirm pending flip award once the landing is clean
		if not _pending_flip.is_empty():
			_pending_flip.t -= delta
			if _pending_flip.t <= 0.0:
				_award_flip(_pending_flip)
				_pending_flip = {}
		_wheel_dust(delta)
		_stuck_check(delta)
	if state == "crashed":
		_respawn_t -= delta
		if _respawn_t <= 0.0:
			respawn()
	if ghost:
		ghost.set_time(time)
	_update_camera(delta)
	if _trace:
		_trace_t += delta
		if _trace_t > 0.25:
			_trace_t = 0.0
			var c := bike.center()
			print("T %.2f st=%s pos=(%.0f,%.0f) rot=%.2f v=(%.0f,%.0f) wR=%.1f rear=%s front=%s air=%s gas=%.0f lean=%.0f" % [time, state, c.x, c.y, bike.chassis.rotation, bike.velocity().x, bike.velocity().y, bike.rear.angular_velocity, bike.rear_on, bike.front_on, bike.airborne, bike.gas, bike.lean])
			if bike.velocity().length() < 30.0 and state == "run":
				for bb in [bike.chassis, bike.rear, bike.front]:
					var names := []
					for o in bb.get_colliding_bodies():
						names.append("%s(%s) at %s" % [o.name, o.get_class(), o.global_position])
					print("   ", bb.name, " ", bb.global_position, " -> ", names)

func _read_input() -> void:
	if autoplay and bot:
		bot.drive(bike)
		return
	var c: TouchControls = hud.controls
	var gas := Input.is_action_pressed("ui_up") or Input.is_key_pressed(KEY_W) or c.is_down("gas")
	var brk := Input.is_action_pressed("ui_down") or Input.is_key_pressed(KEY_S) or c.is_down("brake")
	var lb_ := Input.is_action_pressed("ui_left") or Input.is_key_pressed(KEY_A) or c.is_down("lean_back")
	var lf := Input.is_action_pressed("ui_right") or Input.is_key_pressed(KEY_D) or c.is_down("lean_fwd")
	var easy: bool = Save.setting("controls") == "easy"
	if easy and state != "finished":
		gas = (state != "ready" or lb_ or lf) and not brk
	bike.gas = 1.0 if gas else 0.0
	bike.brake = 1.0 if brk and not gas else 0.0
	var l := (1.0 if lf else 0.0) - (1.0 if lb_ else 0.0)
	if Save.setting("tilt") and l == 0.0:
		l = tilt_lean()
	bike.lean = l
	var nit := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_SHIFT) or c.is_down("nitro")
	if nit and not _nitro_was:
		fire_nitro()
	_nitro_was = nit
	if Input.is_key_pressed(KEY_R) and state != "finished":
		restart()

## Steering-wheel tilt: turn the phone like a wheel. Right side down leans forward, left side down
## leans back. Godot hands us gravity already turned to the screen (x along the long side), so the
## sideways part is gravity.x; tipping the top towards or away from you (gravity.y / z) is ignored.
## However the phone is held before the run starts counts as "straight" (within reason).
func reset_tilt() -> void:
	_tilt_zero = NAN

func tilt_lean() -> float:
	var g := Input.get_gravity()
	if g.length() < 1.0:
		g = Input.get_accelerometer()
	if g.length() < 1.0:
		return 0.0
	var s := clampf(g.x / g.length(), -1.0, 1.0)   # sin of the roll angle
	if state == "ready" or is_nan(_tilt_zero):
		var z := clampf(s, -0.2, 0.2)
		_tilt_zero = z if is_nan(_tilt_zero) else lerpf(_tilt_zero, z, 0.15)
	var d := s - _tilt_zero
	var dead := 0.07      # ~4 degrees does nothing
	var full := 0.34 / clampf(float(Save.setting("tilt_sens")), 0.5, 2.0)   # ~20 degrees is full lean at MID
	if absf(d) < dead:
		return 0.0
	return signf(d) * clampf((absf(d) - dead) / (full - dead), 0.0, 1.0)

## Off-screen culling: props far outside the camera stop processing (no per-frame redraws,
## group lookups or physics) until the camera gets near. Round 4 levels are 2-3x longer, so a
## level holds hundreds of coins and hazards; only the few on screen need to run.
var _cull: Array = []      # [node, x0, x1]
var _cull_t := 0.0

func _collect_cull() -> void:
	_cull.clear()
	for n in get_tree().get_nodes_in_group("cull"):
		if not is_ancestor_of(n):
			continue
		var x: float = (n as Node2D).global_position.x
		_cull.append([n, x - 300.0, x + float(n.get_meta("cull_r", 300.0))])

func _update_cull() -> void:
	var vp := get_viewport_rect().size
	var half := vp.x * 0.5 / maxf(cam.zoom.x, 0.2)
	var a := cam.global_position.x - half - 700.0
	var b := cam.global_position.x + half + 1100.0
	for e in _cull:
		var n: Node = e[0]
		if not is_instance_valid(n):
			continue
		var want := Node.PROCESS_MODE_INHERIT if (e[2] >= a and e[1] <= b) else Node.PROCESS_MODE_DISABLED
		if n.process_mode != want:
			n.process_mode = want

func _process(delta: float) -> void:
	if bike == null or bike.chassis == null:
		return
	_cull_t -= delta
	if _cull_t <= 0.0:
		_cull_t = 0.2
		_update_cull()
	_shake = move_toward(_shake, 0.0, delta * 30.0)
	cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	if _slowmo_t > 0.0:
		_slowmo_t -= delta / maxf(Engine.time_scale, 0.05)
		if _slowmo_t <= 0.0:
			Engine.time_scale = 1.0
	hud.update_hud(time - flip_bonus, coins_run.size())

## Camera runs on the physics tick so it is interpolated together with the bike.
## Layers, strongest last: speed framing -> jump framing (predicted landing) ->
## camera zones (loops, chases, designer "cam" pieces) -> finish / crash shots.
func _update_camera(delta: float) -> void:
	if bike == null or bike.chassis == null:
		return
	var c := bike.center()
	var v := bike.velocity()
	var spd := v.length()
	var vp := get_viewport_rect().size
	var base := clampf(vp.y / 720.0, 0.75, 1.4)
	var view := vp / base          # world units visible at zoom 1
	# 1. speed framing: look ahead of travel, keep the ground in the lower third
	var want_look := Vector2(clampf(v.x * 0.30, -220, 360) + 120, clampf(v.y * 0.20, -120, 200) - 80)
	var want_zoom := lerpf(1.28, 1.0, clampf((spd - 250.0) / 850.0, 0.0, 1.0))
	var focus := c
	var follow := 7.0
	# 2. jump framing: frame takeoff and the predicted landing together
	_land_t -= delta
	if bike.airborne and state == "run":
		if _land_t <= 0.0:
			_land_t = 0.05
			_land_pt = _predict_landing(c, v)
		var w := clampf((bike.air_time - 0.12) / 0.3, 0.0, 1.0)
		if w > 0.0 and _land_pt != Vector2.INF:
			var span := _land_pt - c
			var fit := minf(view.x / (absf(span.x) + 560.0), view.y / (absf(span.y) + 460.0))
			want_zoom = lerpf(want_zoom, minf(want_zoom, clampf(fit, 0.6, 1.15)), w)
			focus = focus.lerp(c + span * 0.5, 0.55 * w)
			want_look = want_look.lerp(Vector2(60, -40), w)
		elif w > 0.0:
			# no landing in sight (huge air or a gap): pull back and look down
			want_zoom = minf(want_zoom, lerpf(1.0, 0.72, w))
			want_look.y += 80.0 * w
	else:
		_land_pt = Vector2.INF
	# 3. camera zones: anything in group "camzone" can claim the shot
	for z in get_tree().get_nodes_in_group("camzone"):
		var r: Dictionary = z.cam_zone(c, view)
		var zw: float = r.get("w", 0.0)
		if zw <= 0.0:
			continue
		if r.has("zoom"):
			want_zoom = lerpf(want_zoom, r.zoom, zw)
		if r.has("focus"):
			focus = focus.lerp(r.focus, zw * float(r.get("pull", 1.0)))
			want_look = want_look.lerp(Vector2.ZERO, zw * float(r.get("pull", 1.0)))
	# 4. crash and finish shots
	if state == "crashed" and ragdoll:
		focus = ragdoll.head_pos().lerp(c, 0.3)
		want_look = Vector2(0, -30)
		want_zoom = maxf(want_zoom, 1.25)
	elif state == "finished":
		focus = c + Vector2(30, -50)
		want_look = Vector2.ZERO
		want_zoom = 1.6
		follow = 3.0
	_look = _look.lerp(want_look, 1.0 - exp(-delta * 2.2))
	_zoom_kick = move_toward(_zoom_kick, 0.0, delta * 0.25)
	_cam_zoom = lerpf(_cam_zoom, want_zoom, 1.0 - exp(-delta * (1.1 if state == "finished" else 1.8)))
	cam.zoom = Vector2.ONE * maxf(0.5, _cam_zoom - _zoom_kick) * base
	cam.global_position = cam.global_position.lerp(focus + _look, 1.0 - exp(-delta * follow))

## Ballistic preview of the bike's flight; returns where it meets solid ground.
func _predict_landing(p: Vector2, v: Vector2) -> Vector2:
	var g := 1500.0 * bike.gravity_scale
	var space := get_world_2d().direct_space_state
	var ex: Array[RID] = [bike.chassis.get_rid(), bike.rear.get_rid(), bike.front.get_rid()]
	var dt := 1.0 / 14.0
	for i in 36:
		var nv := v + Vector2(0, g * dt)
		var np := p + (v + nv) * 0.5 * dt
		var q := PhysicsRayQueryParameters2D.create(p + Vector2(0, 30), np + Vector2(0, 30), 1, ex)
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and hit.normal.y < -0.3:
			return hit.position
		if np.y > lb.bottom:
			return Vector2.INF
		p = np
		v = nv
	return Vector2.INF

## Short zoom-out punch (boosts, springs).
## Positive pulls out, negative pushes in.
func zoom_kick(a: float) -> void:
	if absf(a) > absf(_zoom_kick):
		_zoom_kick = a

func _wheel_dust(delta: float) -> void:
	_dust_t -= delta
	if _dust_t > 0.0 or bike.is_crashed:
		return
	var slip := absf(bike.rear.angular_velocity * Bike.WHEEL_R - bike.speed)
	if bike.rear_on and (slip > 220.0 or (bike.gas > 0 and absf(bike.speed) > 500.0)):
		_dust_t = 0.06 if Fx.quality > 0 else 0.15
		var p := bike.rear.global_position + Vector2(0, Bike.WHEEL_R - 4).rotated(bike.chassis.rotation)
		var col := _dust_col()
		Fx.dust(fx_layer, p, col, 3, Vector2(-1, -0.6).rotated(bike.chassis.rotation), 160.0)

func _dust_col() -> Color:
	match theme.fx:
		"snow": return Color(1, 1, 1, 0.85)
		"sand": return Color(1.0, 0.92, 0.7, 0.75)
		"moondust": return Color(0.85, 0.86, 0.95, 0.6)
		"sparks": return Color(1.0, 0.5, 0.95, 0.6)
		"leaves": return Color(0.45, 0.35, 0.3, 0.6)
	return Color(0.85, 0.65, 0.42, 0.7)

func shake(a: float) -> void:
	_shake = maxf(_shake, a)

func slowmo(scale: float, dur: float) -> void:
	Engine.time_scale = scale
	_slowmo_t = dur

# --------------------------------------------------------------------------
func _on_landed(nflips: int, dir: int, air: float, perfect: bool) -> void:
	if state != "run":
		return
	Save.stat_add("air_time", air)
	var p := bike.center()
	Fx.dust(fx_layer, p + Vector2(0, 40), _dust_col(), 8 if air > 0.6 else 4, Vector2.UP, 200.0)
	if air > 0.6:
		# rendered dust wave rolling out both ways; bigger for bigger air
		Fx.flip(fx_layer, p + Vector2(0, 44), "dustring", clampf(0.7 + air * 0.35, 0.8, 1.5), 20.0, _dust_col().lightened(0.25), 3)
		shake(clampf(air * 4.5, 2.5, 9.0))
		Sfx.vibrate(20)
	if nflips > 0:
		_pending_flip = {"n": nflips, "dir": dir, "t": 0.28, "perfect": perfect}
	elif perfect and air > 0.7:
		popup("PERFECT!", p + Vector2(0, -100), UI.GREEN, 0.8)
		_combo_add(1)
	if perfect and air > 0.7:
		# clean landings reward you with a little burst of speed
		var v := bike.velocity()
		if v.x > 200.0:
			bike.boost(minf(v.length() * 1.12, bike._max_speed * 1.2), 0.45, v.normalized())
			zoom_kick(0.06)
	if bike.last_trick != "":
		var tname: String = {"superman": "SUPERMAN!", "heel": "HEEL CLICKER!", "nohands": "NO HANDS!", "cancan": "CAN-CAN!",
			"nothing": "NOTHING!", "rocksolid": "ROCK SOLID!"}.get(bike.last_trick, "TRICK!")
		flip_bonus += 0.3
		Save.stat_add("tricks", 1)
		popup(tname + "  -0.3s", p + Vector2(0, -150), UI.YELLOW, 0.9)
		_combo_add(2)
		Sfx.play("ding", -4.0, 1.25)
		bike.last_trick = ""

# --- nitro --------------------------------------------------------------------
func nitro_add(x: float) -> void:
	var before := nitro
	nitro = clampf(nitro + x, 0.0, 1.0)
	# a fresh charge just became ready
	if floori(before / NITRO_COST) < floori(nitro / NITRO_COST) and not autoplay:
		Sfx.play("ding", -8.0, 1.6)

func fire_nitro() -> void:
	if state != "run" or bike == null or bike.is_crashed or bike.nitro_t > 0.0:
		return
	if nitro < NITRO_COST - 0.001:
		hud.nitro_empty()
		return
	nitro -= NITRO_COST
	nitro_used += 1
	bike.nitro_t = NITRO_TIME
	Sfx.play("boost", -3.0)
	Sfx.vibrate(25)
	zoom_kick(0.09)
	shake(3.0)
	popup("NITRO!", bike.center() + Vector2(0, -110), UI.ORANGE, 0.9)

# --- stunt combo ------------------------------------------------------------
func _combo_add(pts: int) -> void:
	if state != "run":
		return
	nitro_add(0.08 + 0.05 * pts)
	combo_n += 1
	combo_pts += pts
	combo_t = COMBO_WINDOW
	best_combo = maxi(best_combo, combo_n)
	hud.combo_update(combo_n, combo_pts, 1.0)
	if combo_n >= 2:
		Sfx.play("ding", -10.0, 1.0 + 0.06 * mini(combo_n, 10))

func _combo_tick(delta: float) -> void:
	if combo_n == 0:
		return
	# the clock only runs while you're on the ground: keep flipping to keep the chain alive
	if not bike.airborne:
		combo_t -= delta
	hud.combo_update(combo_n, combo_pts, clampf(combo_t / COMBO_WINDOW, 0.0, 1.0))
	if combo_t <= 0.0:
		_combo_bank()

func combo_value() -> int:
	return combo_pts * combo_n if combo_n >= 2 else 0

func _combo_bank() -> void:
	var v := combo_value()
	if v > 0:
		combo_coins += v
		popup("COMBO x%d  +%d" % [combo_n, v], bike.center() + Vector2(0, -170), UI.YELLOW, 1.0 + 0.05 * mini(combo_n, 6))
		Sfx.play("coin", -4.0, 1.3)
		hud.combo_banked(v)
	else:
		hud.combo_update(0, 0, 0.0)
	combo_n = 0
	combo_pts = 0
	combo_t = 0.0

func _combo_lose() -> void:
	if combo_n >= 2:
		hud.combo_lost()
	else:
		hud.combo_update(0, 0, 0.0)
	combo_n = 0
	combo_pts = 0
	combo_t = 0.0

func _award_flip(f: Dictionary) -> void:
	if bike.is_crashed:
		return
	var n: int = f.n
	flips += n
	flip_bonus += FLIP_BONUS * n
	Save.stat_add("flips", n)
	var name := "BACKFLIP" if f.dir < 0 else "FRONTFLIP"
	var mult: String = ["", "", "DOUBLE ", "TRIPLE ", "QUAD ", "MEGA "][mini(n, 5)]
	var txt := "%s%s!" % [mult, name]
	popup(txt, bike.center() + Vector2(0, -120), UI.ORANGE if f.dir < 0 else UI.PURPLE, 1.1 + 0.15 * n)
	hud.flip_toast(n, FLIP_BONUS * n)
	Sfx.play("ding", -2.0, 1.0 + 0.08 * (n - 1))
	Sfx.vibrate(18)
	_combo_add(2 * n + (1 if f.perfect else 0))
	if f.perfect:
		popup("PERFECT!", bike.center() + Vector2(0, -70), UI.GREEN, 0.8)
	if n >= 2:
		slowmo(0.55, 0.35)

## A human can end up where no crash fires: bike on its back with the helmet clear of the ground,
## or wedged with both wheels hanging. After a moment of that, treat it as a crash (back to the
## checkpoint) instead of leaving them to restart the whole level.
var _stuck_t := 0.0
func _stuck_check(delta: float) -> void:
	if bike.is_crashed or bike.frozen_input:
		_stuck_t = 0.0
		return
	var slow := bike.velocity().length() < 40.0
	var upside := absf(wrapf(bike.chassis.rotation, -PI, PI)) > 1.9
	var hanging := not (bike.rear_on or bike.front_on)
	if slow and (upside or hanging):
		_stuck_t += delta
	else:
		_stuck_t = 0.0
	if _stuck_t > 1.5:
		_stuck_t = 0.0
		bike.crash("stuck")

## Pause menu "checkpoint": put the bike back on the last checkpoint (timer keeps running).
func back_to_checkpoint() -> void:
	if state != "run" and state != "crashed":
		return
	_pending_flip = {}
	_combo_lose()
	respawn()

func hazard_hit(b: Bike, reason: String) -> void:
	if b != bike or state != "run":
		return
	b.crash(reason)

func _on_crash(reason: String) -> void:
	if state != "run":
		return
	state = "crashed"
	crashes += 1
	if _trace or autoplay:
		print("CRASH %s at (%.0f,%.0f) rot=%.2f v=(%.0f,%.0f) air=%.2f" % [reason, bike.center().x, bike.center().y, bike.chassis.rotation, bike.velocity().x, bike.velocity().y, bike.air_time])
	Save.stat_add("crashes", 1)
	_pending_flip = {}
	_combo_lose()
	_respawn_t = RESPAWN_DELAY
	Sfx.play("crash", 0.0)
	if reason != "water":
		Sfx.play("metal", -6.0)
	Sfx.vibrate(120)
	Sfx.engine(false)
	shake(10.0)
	if reason in ["saw", "head", "spikes", "ball"]:
		Fx.sparks(fx_layer, bike.center() + Vector2(0, 20), 22)
	if reason != "water" and reason != "fell":
		ragdoll = Ragdoll.new()
		add_child(ragdoll)
		ragdoll.spawn_pose(bike.pose, bike.rdef, bike.rider_offset, bike.rider_scale, bike.chassis.global_transform, bike.velocity() * 0.9, bike.chassis.angular_velocity, bike.gravity_scale)
		Fx.stars_ring(fx_layer, bike.center() + Vector2(0, -50))
		# bits of the bike fly off (visual only) and time dips for a beat
		var bc: Color = Color(bike.def.get("c1", Color.ORANGE))
		Fx.debris(fx_layer, bike.center(), bc, 7)
		Fx.debris(fx_layer, bike.center() + Vector2(0, 20), Color(0.2, 0.2, 0.24), 5)
		Fx.dust(fx_layer, bike.center() + Vector2(0, 30), _dust_col(), 12, Vector2.UP, 220.0)
		if not autoplay:
			slowmo(0.35, 0.28)
			zoom_kick(0.1)
	var words := ["OUCH!", "OOPS!", "WHOA!", "BONK!", "YIKES!"]
	popup(words[randi() % words.size()], bike.center() + Vector2(0, -100), UI.RED, 1.0)
	hud.on_crash()

func respawn() -> void:
	if ragdoll:
		ragdoll.queue_free()
		ragdoll = null
	get_tree().call_group("prop_reset", "reset_prop")
	for p in props_layer.get_children():
		if p is Props.Loop:
			p.reset_prop()
	var at := cp_pos
	_spawn_bike(at)
	if _trace or autoplay:
		print("RESPAWN at ", at, " bike=", bike.center(), " cp=", cp_index)
	state = "run"
	_wheelie_shown = false
	hud.on_respawn()
	_look = Vector2.ZERO
	_land_pt = Vector2.INF
	# cut straight to the checkpoint instead of sliding back across the level
	cam.global_position = bike.center() + Vector2(120, -80)
	cam.reset_smoothing()
	# "Back to checkpoint" from the pause menu runs while the tree is paused (3-2-1 countdown);
	# a paused Camera2D does not refresh its view, so push it now or the countdown shows the old spot.
	cam.force_update_scroll()
	_update_cull()   # wake the props around the checkpoint now, not up to 0.2 s later

func restart() -> void:
	Engine.time_scale = 1.0
	exit_requested.emit("restart")

func reach_checkpoint(idx: int, pos: Vector2) -> void:
	if idx <= cp_index:
		return
	cp_index = idx
	cp_pos = pos + Vector2(40, 0)
	cp_time = time
	Sfx.play("checkpoint", -3.0)
	Sfx.vibrate(15)
	hud.banner("CHECKPOINT", UI.GREEN)

func collect_coin(id: String, pos: Vector2) -> void:
	coins_run[id] = true
	# chained coins climb in pitch, like a scale
	_coin_combo = _coin_combo + 1 if time - _coin_last < 0.7 else 1
	_coin_last = time
	Sfx.play("coin", -6.0, 1.0 + 0.045 * mini(_coin_combo - 1, 14))
	Fx.stars_ring(fx_layer, pos)
	hud.coin_fly(pos, _coin_combo)
	nitro_add(0.012)

func is_coin_banked(id: String) -> bool:
	var rec := Save.level_rec(world, level_idx)
	return id in rec.get("coins", [])

func explode(pos: Vector2, radius: float) -> void:
	Fx.explosion(fx_layer, pos)
	Sfx.play("boom", 0.0, randf_range(0.9, 1.1))
	Sfx.vibrate(90)
	shake(16.0)
	if bike and not bike.is_crashed and bike.center().distance_to(pos) < radius + 50.0:
		for b in [bike.chassis, bike.rear, bike.front]:
			var d: Vector2 = (b.global_position - pos)
			b.apply_central_impulse(d.normalized() * 600.0 * b.mass + Vector2(0, -300) * b.mass)
		hazard_hit(bike, "boom")
	for n in get_tree().get_nodes_in_group("solid"):
		if n is RigidBody2D and not n.has_meta("bike"):
			var d2: Vector2 = n.global_position - pos
			if d2.length() < radius * 1.8:
				n.apply_central_impulse(d2.normalized() * 900.0 * n.mass * (1.0 - d2.length() / (radius * 1.8)) + Vector2(0, -400) * n.mass)
	# chain reaction
	for t in get_tree().get_nodes_in_group("tnt"):
		if not t.dead and t.global_position.distance_to(pos) < radius * 1.3:
			var tt: Tween = t.create_tween()   # dies with the crate if the level is left first
			tt.tween_interval(0.15)
			tt.tween_callback(t.blow)

func popup(text: String, pos: Vector2, col: Color, scale := 1.0) -> void:
	var l := Label.new()
	l.text = text
	l.label_settings = UI.ls(int(40 * scale), col, 12)
	l.position = pos - Vector2(200, 30)
	l.size = Vector2(400, 60)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.pivot_offset = Vector2(200, 30)
	l.z_index = 20
	l.scale = Vector2(0.4, 0.4)
	fx_layer.add_child(l)
	var t := l.create_tween()
	t.tween_property(l, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(l, "position:y", l.position.y - 70, 1.0)
	t.tween_property(l, "modulate:a", 0.0, 0.3)
	t.tween_callback(l.queue_free)

func finish_reached() -> void:
	if state != "run":
		return
	state = "finished"
	bike.finished = true
	Sfx.engine(false)
	Sfx.play("finish", -2.0)
	Sfx.vibrate(60)
	Fx.flip(fx_layer, bike.center() + Vector2(0, -40), "burst", 1.7, 16.0, Color(1, 1, 1, 0.95), 6)
	Fx.confetti(fx_layer, bike.center() + Vector2(120, -40))
	Fx.confetti(fx_layer, bike.center() + Vector2(380, -40))
	var fc := [UI.YELLOW, Color("ff4fa8"), UI.BLUE, UI.GREEN, UI.ORANGE]
	for i in 6:
		var at := bike.center() + Vector2(randf_range(-80, 520), randf_range(-420, -260))
		var cc: Color = fc[i % fc.size()]
		var ft := create_tween()   # bound to the level: Next/Home before the last one fires is safe
		ft.tween_interval(0.15 + i * 0.28)
		ft.tween_callback(func():
			Fx.firework(fx_layer, at, cc)
			Sfx.play("boom", -18.0, randf_range(1.6, 2.0)))
	bike.rider.cheer = 1.0
	bike.rider.queue_redraw()
	slowmo(0.45, 0.5)
	_combo_bank()
	var final_t := maxf(0.0, time - flip_bonus)
	# bot runs must never touch the player's real progress
	var snapshot: Dictionary = Save.data.duplicate(true) if autoplay else {}
	var res := _save_result(final_t)
	if autoplay:
		Save.data = snapshot
		Save.save_game()
	if autoplay:
		print("AUTOPLAY_RESULT level=%d-%d time=%.2f raw=%.2f flips=%d crashes=%d finished=1" % [world + 1, level_idx + 1, final_t, time, flips, crashes])
	var rt := create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	rt.tween_interval(1.1)
	rt.tween_callback(func(): hud.show_results(res))

func _save_result(final_t: float) -> Dictionary:
	var key := Save.level_key(world, level_idx)
	var rec: Dictionary = Save.data.levels.get(key, {}).duplicate()
	var stars := 1
	var tg: Array = ldef.get("stars", [0.0, 0.0])
	if final_t <= tg[1]:
		stars = 2
	if final_t <= tg[0]:
		stars = 3
	var old_stars := int(rec.get("stars", 0))
	var old_best := float(rec.get("best", INF))
	var new_best := final_t < old_best
	var banked: Array = rec.get("coins", [])
	var new_coins := 0
	var replay_coins := 0
	for id in coins_run.keys():
		if id in banked:
			replay_coins += 1
		else:
			banked.append(id)
			new_coins += 1
	var reward := new_coins * 5 + replay_coins + 20 + maxi(0, stars - old_stars) * 100 + combo_coins
	var daily_won := false
	if not challenge.is_empty() and final_t <= float(challenge.target) and int(Save.data.get("daily_race", -1)) != int(challenge.day):
		daily_won = true
		reward += DAILY_REWARD
		if not autoplay:
			Save.data.daily_race = int(challenge.day)
			Save.stat_add("daily_races", 1)
	if not autoplay and best_combo > int(Save.data.stats.get("best_combo", 0)):
		Save.data.stats["best_combo"] = best_combo
	rec.stars = maxi(stars, old_stars)
	rec.best = minf(final_t, old_best)
	rec.coins = banked
	# mystery bike: every finish fills the garage-door meter toward the next locked bike
	var m_target := _mystery_target()
	var m_before := float(Save.data.get("mystery", 0.0))
	var m_after := minf(1.0, m_before + (0.25 if old_stars == 0 else 0.06))
	var m_unlocked := m_target != "" and m_after >= 1.0
	if m_target != "" and not autoplay:
		if m_unlocked:
			Save.data.owned_bikes.append(m_target)
			Save.data.mystery = 0.0
		else:
			Save.data.mystery = m_after
	if not autoplay:
		Save.data.levels[key] = rec
		Save.add_coins(reward)
		Save.stat_add("finishes", 1)
		if new_best and _rec.size() > 0:
			var arr := []
			for v in _rec:
				arr.append(snappedf(v, 0.1))
			Save.data.ghosts[key] = arr
		Achievements.check()
		Save.save_game()
	return {"time": final_t, "raw": time, "flips": flips, "bonus": flip_bonus, "crashes": crashes,
		"stars": stars, "old_stars": old_stars, "best": rec.best, "new_best": new_best and old_best < INF,
		"reward": reward, "coins_picked": coins_run.size(), "targets": tg,
		"combo_coins": combo_coins, "best_combo": best_combo,
		"daily": not challenge.is_empty(), "daily_won": daily_won, "daily_target": float(challenge.get("target", 0.0)),
		"m_target": m_target, "m_before": m_before, "m_after": m_after, "m_unlocked": m_unlocked}

func _mystery_target() -> String:
	var best := ""
	var best_price := INF
	for b in Db.bikes:
		if not (b.id in Save.data.owned_bikes) and float(b.price) < best_price:
			best_price = float(b.price)
			best = b.id
	return best

func pause(on: bool) -> void:
	if state == "finished":
		return
	get_tree().paused = on
	Sfx.engine(not on and state == "run")
	hud.controls.release_all()

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	Sfx.engine(false)
	if get_tree():
		get_tree().paused = false


# =============================================================================
## Soft contact shadow under the bike, shrinking and fading with height.
class BikeShadow extends Node2D:
	var game: Game
	var _hit := Vector2.ZERO
	var _h := INF
	func _physics_process(_d: float) -> void:
		var b: Bike = game.bike
		if b == null or b.chassis == null:
			_h = INF
			return
		var from := b.center()
		var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 900), 1)
		q.exclude = [b.chassis.get_rid(), b.rear.get_rid(), b.front.get_rid()]
		var r := get_world_2d().direct_space_state.intersect_ray(q)
		if r.is_empty():
			_h = INF
		else:
			_hit = r.position
			_h = r.position.y - from.y
		queue_redraw()
	func _draw() -> void:
		if _h == INF:
			return
		var k := clampf(1.0 - (_h - 40.0) / 500.0, 0.15, 1.0)
		draw_set_transform(_hit + Vector2(0, 2), 0, Vector2(1.0, 0.22))
		draw_circle(Vector2.ZERO, 70.0 * (0.6 + 0.4 * k), Color(0, 0, 0, 0.16 * k))
		draw_circle(Vector2.ZERO, 48.0 * (0.6 + 0.4 * k), Color(0, 0, 0, 0.18 * k))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


class BotDriver extends RefCounted:
	## Autopilot used for QA. gas_only: holds gas, nothing else (what a level must NOT be beatable
	## with, past the first ones). Default ("lean"): full gas, keeps the bike level. pro: also
	## brakes to the speed the level asks for (botzone markers) and waits at timing gates, i.e.
	## what a skilled player does; every level must be finished by the pro bot.
	var game: Game
	var gas_only := false
	var pro := false
	var _zones: Array = []     # [x0, x1, vmax]
	var _zones_ok := false
	var _commit: Node2D = null
	var _loops: Array = []
	const ACCEL := 1300.0      # rough launch acceleration from a standstill (px/s^2)
	func _window_ok(gate: Node2D, t0: float, t1: float) -> bool:
		var t := t0
		while t <= t1:
			if gate.openness(t) < 0.7:
				return false
			t += 0.04
		return true
	func _speed_rules(b: Bike) -> void:
		if not _zones_ok:
			_zones_ok = true
			for d in game.lb.props:
				if d.type == "botzone":
					var a: Array = d.get("args", [])
					_zones.append([float(d.x), float(d.x) + float(a[0]), float(a[1])])
		var x := b.center().x
		var v := b.velocity().x
		# 1) timing gates: fixed-timing saws ahead. Cross only when the blade is up for the whole pass.
		_gate_rules(b, x, v)
		# 2) speed zones always cap it (a gate just past a blade jump must not skip the braking)
		_zone_limit(b, x, v)
	func _gate_rules(b: Bike, x: float, v: float) -> void:
		if _commit != null:
			if is_instance_valid(_commit) and x < _commit.global_position.x + 130.0:
				b.gas = 1.0
				b.brake = 0.0
				return
			_commit = null
		var gate: Node2D = null
		for s in game.get_tree().get_nodes_in_group("saw"):
			if s.fixed and s.move != Vector2.ZERO and s.global_position.x - x > 40.0 and s.global_position.x - x < 1100.0:
				if gate == null or s.global_position.x < gate.global_position.x:
					gate = s
		if gate == null or b.airborne:
			return
		var dx: float = gate.global_position.x - x
		var stop_line := dx - 250.0
		if v > 60.0:
			# moving: will we be under the blade only while it is up, holding gas from here?
			var vv := maxf(v, 300.0)
			var vfast := minf(vv + 450.0, 1300.0)
			if _window_ok(gate, (dx - 100.0) / vfast, (dx + 110.0) / vv + 0.05):
				if dx - 100.0 < v * 0.5 + 60.0:
					_commit = gate
				return
			b.gas = 0.0
			b.brake = 1.0 if stop_line < v * v / (2.0 * 1500.0) + 40.0 else 0.0
			return
		# stopped at the line: launch when the whole crossing from a standstill fits the window
		var t_in := sqrt(2.0 * maxf(dx - 100.0, 1.0) / ACCEL)
		var t_out := sqrt(2.0 * (dx + 110.0) / ACCEL) + 0.05
		if _window_ok(gate, t_in, t_out):
			_commit = gate
			b.gas = 1.0
			b.brake = 0.0
		else:
			b.gas = 0.0
			b.brake = 1.0
	## speed zones: brake ahead of time so the bike enters each zone at or under its limit
	func _zone_limit(b: Bike, x: float, v: float) -> void:
		var vmax := INF
		for z in _zones:
			var lead := maxf(v, 0.0) * maxf(v, 0.0) / (2.0 * 1300.0) + 40.0
			if x + lead >= z[0] and x <= z[1]:
				vmax = minf(vmax, z[2])
		if vmax < INF and not b.airborne:
			if v > vmax + 25.0:
				b.gas = 0.0
				b.brake = 1.0
			elif v > vmax - 30.0:
				b.gas = 0.0
				b.brake = 0.0
	var _was_air := false
	var _air_x := 0.0
	var _air_v := 0.0
	func drive(b: Bike) -> void:
		if b.chassis == null:
			return
		if b.airborne != _was_air and OS.get_cmdline_user_args().has("--log-air"):
			if b.airborne:
				_air_x = b.center().x
				_air_v = b.velocity().x
			else:
				print("AIR %d %d %d" % [_air_x, _air_v, b.center().x - _air_x])
		_was_air = b.airborne
		b.gas = 1.0
		b.brake = 0.0
		# QA for nitro: fire every charge as soon as it's ready, on the ground
		if OS.get_cmdline_user_args().has("--bot-nitro") and not b.airborne and game.nitro >= Game.NITRO_COST:
			game.fire_nitro()
		if gas_only:
			b.lean = 0.0
			if OS.get_cmdline_user_args().has("--air-nogas") and b.airborne:
				b.gas = 0.0
			return
		var x := b.center().x
		var lbd := game.lb
		if _loops.is_empty():
			_loops.append(Vector2(-INF, 0))
			for d in lbd.props:
				if d.type == "loop":
					_loops.append(Vector2(float(d.x), float(d.r)))
		for lp in _loops:
			if absf(x - lp.x) < lp.y * 1.3:
				b.lean = 0.0
				if pro:
					_speed_rules(b)
				return
		var ahead := 60.0 + clampf(b.velocity().x * 0.25, 0, 260)
		var y0 := lbd.ground_y_near(x + ahead - 50)
		var y1 := lbd.ground_y_near(x + ahead + 50)
		# a pit ahead is not a slope to lean into: it used to read the drop as a cliff and lean
		# forward on the ramp lip, killing its speed (the old 1-7 failure)
		var slope := clampf(atan2(y1 - y0, 100.0), -0.75, 0.55)
		var rot := b.chassis.rotation
		var w := b.chassis.angular_velocity
		if b.airborne:
			var err := wrapf(slope - rot, -PI, PI) - w * 0.22
			b.lean = 0.0 if absf(err) < 0.06 else signf(err)
		else:
			var err2 := wrapf(slope - rot, -PI, PI)
			if err2 > 0.45:
				b.lean = 1.0
			elif err2 < -0.5 and rot > -0.6:
				# pull up for a steeper slope, but never while already pointing steeply up:
				# that stood the bike on its tail at ramp lips and dropped it into the gap
				b.lean = -1.0
			else:
				b.lean = 0.0
		if pro:
			_speed_rules(b)
