extends Node2D
class_name Bike
## Physics bike: chassis + two wheels on pin joints. Arcade air control.

signal crashed(reason: String)
signal landed(flips: int, dir: int, air: float, perfect: bool)
signal took_off

const WHEEL_R := 21.0
const REAR := Vector2(-46, 18)
const FRONT := Vector2(46, 18)
const L_GROUND := 1      # static ground, props
const L_BIKE := 2
const L_LOOP := 16       # loop back-half collision (toggled)
const LEAN_TORQUE := 68000.0
const DRIVE := 1800.0       # px/s^2 drive acceleration at standstill
# --- feel tuning (2026-12-15): faster, punchier, more air, snappier control ---
const FEEL_SPEED := 1.12    # every bike's top speed
const AIR_RESPONSE := 9.5    # how quickly lean input reaches the flip speed (was 7)
const AIR_SPIN := 1.08
# nitro (filled by stunts, fired from the HUD): faster, harder push, and rocket thrust in the air
const NITRO_SPEED := 1.35
const NITRO_PUSH := 1.7
const NITRO_AIR := 650.0       # flip speed multiplier while leaning
const TAKEOFF_POP := 0.0    # extra upward kick when leaving a ramp at speed
# Air assist: with no lean input the bike turns toward its flight path. Easy mode keeps a strong
# assist (kids hold one button). Classic is the real thing (round 5, 2026-12-19, the user asked for
# levels that holding gas can't beat): the bike keeps the spin the ramp gave it, you lean to land.
const AIR_ASSIST_EASY := 2.0
const AIR_ASSIST_CLASSIC := 0.0
const BRAKE := 1700.0
const ROLL_DRAG := 60.0
const TRAVEL := 24.0        # suspension travel (px)
const SPRING_K := 70.0      # force per px of compression
const SPRING_F0 := 420.0    # preload
const SPRING_C := 10.0      # damping

var def: Dictionary
var rdef: Dictionary
var gravity_scale := 1.0
var world_friction := 1.0

var chassis: RigidBody2D
var rear: RigidBody2D
var front: RigidBody2D
var art: BikeArt
var rider: RiderArt
## Rider pose shared by the crash hitboxes, the rider art and the ragdoll.
var pose := RiderPose.new()
var rider_offset := Vector2.ZERO
var rider_scale := 1.0
var head_shape: CollisionShape2D
var torso_shape: CollisionShape2D

# inputs (set by player controller or bot)
var gas := 0.0
var brake := 0.0
var lean := 0.0

var is_crashed := false
var finished := false
var frozen_input := false
var air_time := 0.0
var airborne := false
var _air_rot := 0.0
var _last_rot := 0.0
var _ground_timer := 0.0
var _rear_touch_t := -1.0
var _front_touch_t := -1.0
var _boost_until := 0.0
var _boost_speed := 0.0
var _t := 0.0
var _crouch := 0.0
var _lean_vis := 0.0
var _drive_vis := 0.0
var speed := 0.0
var rear_on := false
var front_on := false
var _w_air := 0.0
var _w_air_ok := false
var wheelie_t := 0.0
var _land_cool := 0.0
var _max_speed := 1000.0
var _susp_axes := {}   # wheel -> local axis (unit), local top point
const TRICKS := ["superman", "heel", "nohands", "cancan", "nothing", "rocksolid"]
var trick_name := ""
var trick_t := 0.0
var last_trick := ""
var trail: CPUParticles2D
var roost: CPUParticles2D
var exhaust: CPUParticles2D
var flame: CPUParticles2D
var nitro_t := 0.0   # seconds of nitro burn left
var dust_col := Color(0.85, 0.65, 0.42, 0.8)

func setup(bike_def: Dictionary, rider_def: Dictionary, pos: Vector2, gscale := 1.0, fric := 1.0) -> void:
	def = bike_def
	rdef = rider_def
	gravity_scale = gscale
	world_friction = fric
	_max_speed = def.speed * FEEL_SPEED
	position = Vector2.ZERO
	_build(pos)

func _build(pos: Vector2) -> void:
	var mass_k: float = def.mass
	chassis = RigidBody2D.new()
	chassis.name = "Chassis"
	chassis.mass = 1.0 * mass_k
	chassis.gravity_scale = gravity_scale
	chassis.collision_layer = L_BIKE
	chassis.collision_mask = L_GROUND
	chassis.contact_monitor = true
	chassis.max_contacts_reported = 6
	chassis.can_sleep = false
	chassis.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	chassis.center_of_mass = Vector2(0, 4)
	chassis.inertia = 2600.0 * mass_k
	chassis.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	chassis.global_position = pos
	chassis.add_to_group("bike")
	chassis.set_meta("bike", self)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.6
	pm.bounce = 0.0
	chassis.physics_material_override = pm
	# frame shape
	var frame := CollisionShape2D.new()
	var cp := ConvexPolygonShape2D.new()
	cp.points = PackedVector2Array([Vector2(-36, -14), Vector2(30, -20), Vector2(40, -4), Vector2(14, 8), Vector2(-24, 6)])
	frame.shape = cp
	chassis.add_child(frame)
	# rider crash sensors (solid shapes; touching ground = crash)
	torso_shape = CollisionShape2D.new()
	var cap := CapsuleShape2D.new()
	cap.radius = 9.0
	cap.height = 34.0
	torso_shape.shape = cap
	torso_shape.position = Vector2(-6, -34)
	torso_shape.rotation = 0.4
	chassis.add_child(torso_shape)
	head_shape = CollisionShape2D.new()
	var hc := CircleShape2D.new()
	hc.radius = 12.0
	head_shape.shape = hc
	head_shape.position = Vector2(6, -64)
	chassis.add_child(head_shape)
	# art
	art = ArtFactory.bike(def)
	var grip := Vector2(22, -32)
	match def.style:
		"scooter", "pizza": grip = Vector2(22, -34)
		"chopper": grip = Vector2(8, -42)
		"racer": grip = Vector2(24, -26)
	rider = ArtFactory.rider(rdef, grip)
	pose.grip = grip
	rider.pose = pose
	if rdef.get("small", false):
		rider_scale = Vector2(0.88, 0.88).x   # same float32 value the old code read back
		rider_offset = Vector2(-2, -2)
	rider.scale = Vector2(rider_scale, rider_scale)
	rider.position = rider_offset
	chassis.add_child(art)
	chassis.add_child(rider)
	exhaust = Fx.emitter("exhaust")
	exhaust.position = Vector2(-56, -4)
	exhaust.direction = Vector2(-1, -0.3)
	chassis.add_child(exhaust)
	flame = Fx.emitter("flame")
	flame.position = Vector2(-60, -6)
	flame.direction = Vector2(-1, -0.1)
	chassis.add_child(flame)
	if rdef.has("trail"):
		trail = Fx.trail(rdef.trail)
		trail.position = Vector2(-56, 4)
		chassis.add_child(trail)
	chassis.body_shape_entered.connect(_on_chassis_shape)
	add_child(chassis)

	rear = _make_wheel(pos + REAR, true)
	front = _make_wheel(pos + FRONT, false)
	_suspend(rear, REAR, Vector2(0, 1))
	_suspend(front, FRONT, Vector2(-0.28, 1).normalized())
	_last_rot = chassis.rotation
	if "--hitbox" in OS.get_cmdline_user_args():
		var ov := HitboxOverlay.new()
		ov.bike = self
		ov.z_index = 50
		chassis.add_child(ov)

func _make_wheel(p: Vector2, is_rear: bool) -> RigidBody2D:
	var w := RigidBody2D.new()
	w.name = "RearWheel" if is_rear else "FrontWheel"
	w.mass = 0.25 * def.mass
	w.gravity_scale = gravity_scale
	w.collision_layer = L_BIKE
	w.collision_mask = L_GROUND
	w.contact_monitor = true
	w.max_contacts_reported = 4
	w.can_sleep = false
	w.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	w.global_position = p
	w.add_to_group("bike")
	w.add_to_group("wheel")
	w.set_meta("bike", self)
	var pm := PhysicsMaterial.new()
	pm.friction = float(def.grip)
	pm.bounce = 0.02
	w.physics_material_override = pm
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = WHEEL_R
	cs.shape = c
	w.add_child(cs)
	var wa := ArtFactory.wheel(def)
	w.add_child(wa)
	add_child(w)
	return w

func _suspend(w: RigidBody2D, rest: Vector2, axis: Vector2) -> void:
	var top := rest - axis * TRAVEL * 0.5
	var j := GrooveJoint2D.new()
	j.position = chassis.position + top
	j.rotation = Vector2(0, 1).angle_to(axis)
	j.length = TRAVEL
	j.initial_offset = TRAVEL * 0.5
	j.disable_collision = true
	add_child(j)
	j.node_a = j.get_path_to(chassis)
	j.node_b = j.get_path_to(w)
	_susp_axes[w] = [axis, top]

func _apply_suspension() -> void:
	var k_mul: float = def.get("susp", 1.0) * maxf(gravity_scale, 0.55)
	for w in [rear, front]:
		var d: Array = _susp_axes[w]
		var axis: Vector2 = (d[0] as Vector2).rotated(chassis.rotation)
		var top_w: Vector2 = chassis.global_transform * (d[1] as Vector2)
		var rel: Vector2 = w.global_position - top_w
		var x: float = clampf(rel.dot(axis), 0.0, TRAVEL)
		var r_top: Vector2 = top_w - chassis.global_position
		var v_top: Vector2 = chassis.linear_velocity + Vector2(-r_top.y, r_top.x) * chassis.angular_velocity
		var v_rel: float = (w.linear_velocity - v_top).dot(axis)
		var f: float
		if airborne:
			# in the air, centre the wheel short of full travel: preloading it against the
			# groove stop makes the joint solver spin the whole bike nose-down
			f = SPRING_K * (TRAVEL * 0.8 - x) * k_mul * def.mass - SPRING_C * v_rel * def.mass
		else:
			f = (SPRING_F0 + SPRING_K * (TRAVEL - x)) * k_mul * def.mass - SPRING_C * v_rel * def.mass
			f = maxf(f, 0.0)
		w.apply_central_force(axis * f)
		chassis.apply_force(-axis * f, r_top)

## Wheel hub positions in chassis space (for drawing forks/swingarm).
func hub_local(w: RigidBody2D) -> Vector2:
	return chassis.global_transform.affine_inverse() * w.global_position

# --------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if chassis == null:
		return
	_t += delta
	_land_cool -= delta
	var g_in := gas
	var b_in := brake
	var l_in := lean
	var nitro_on := nitro_t > 0.0 and not is_crashed and not finished and not frozen_input
	if nitro_on:
		nitro_t -= delta
		g_in = 1.0
		b_in = 0.0
	if is_crashed or finished or frozen_input:
		g_in = 0.0
		l_in = 0.0
		b_in = 1.0 if finished else 0.0
		nitro_t = 0.0

	_apply_suspension()
	rear_on = _touching(rear)
	front_on = _touching(front)
	if rear_on and _rear_touch_t < 0.0:
		_rear_touch_t = _t
	if front_on and _front_touch_t < 0.0:
		_front_touch_t = _t
	var any_on := rear_on or front_on

	var fwd := Vector2.RIGHT.rotated(chassis.rotation)
	var vel := chassis.linear_velocity
	speed = vel.dot(fwd)

	# --- drive ---------------------------------------------------------
	var top: float = _max_speed
	if _t < _boost_until:
		top = maxf(top, _boost_speed)
	if nitro_on:
		top *= NITRO_SPEED
	var w_rear := rear.angular_velocity
	var total_m: float = chassis.mass + rear.mass + front.mass
	var g: float = 1500.0 * gravity_scale
	var tan_r := _ground_tangent(rear) if rear_on else Vector2.ZERO
	var tan_f := _ground_tangent(front) if front_on else Vector2.ZERO
	var tan_g := tan_r if rear_on else tan_f
	var v_along := vel.dot(tan_g) if any_on else speed
	if g_in > 0.0:
		# wheel spin (visual + a little real traction)
		var target := top / WHEEL_R
		var wt := clampf((target - w_rear) * 400.0, -9000.0, 9000.0)
		rear.apply_torque(wt)
		if rear_on:
			# arcade drive: push along the ground, fading out near top speed
			var k := clampf(1.0 - pow(maxf(v_along, 0.0) / top, 2.0), 0.0, 1.0)
			var f: float = DRIVE * float(def.accel) * total_m * maxf(gravity_scale, 0.6) * (0.25 + 0.75 * k)
			if v_along > top:
				f = 0.0
			chassis.apply_central_force(tan_r * f * (NITRO_PUSH if nitro_on else 1.0))
			# reaction torque lifts the nose a little on hard acceleration
			# (based on the original drive strength: the extra push must not flip the bike over backwards)
			chassis.apply_torque(-f * (1500.0 / DRIVE) * 6.0 * (1.0 if front_on else 0.4))
		if nitro_on and not any_on and speed < top:
			# rocket thrust along the bike in the air (no spin: it pushes through the centre)
			for b in [chassis, rear, front]:
				b.apply_central_force(fwd * NITRO_AIR * b.mass)
	elif b_in > 0.0:
		for w in [rear, front]:
			w.apply_torque(clampf(-w.angular_velocity * 900.0, -14000.0, 14000.0))
		if any_on:
			if v_along > 40.0:
				chassis.apply_central_force(-tan_g * BRAKE * total_m)
			elif v_along > -260.0 and not finished:
				# reverse slowly
				chassis.apply_central_force(-tan_g * DRIVE * 0.35 * total_m)
				rear.apply_torque(clampf((-260.0 / WHEEL_R - w_rear) * 300.0, -6000.0, 6000.0))
	else:
		# rolling: wheel follows ground speed, mild drag
		if rear_on:
			rear.apply_torque(clampf((speed / WHEEL_R - w_rear) * 200.0, -5000.0, 5000.0))
		if any_on:
			chassis.apply_central_force(-tan_g * clampf(v_along, -1, 1) * ROLL_DRAG * total_m)
	# --- lean / air control ---------------------------------------------
	if any_on:
		_w_air_ok = false
		_ground_timer += delta
		if airborne and _ground_timer > 0.05:
			_on_land()
		if l_in != 0.0:
			chassis.apply_torque(l_in * LEAN_TORQUE * def.mass)
		# keep it lively but stop endless wobble
		chassis.angular_velocity *= exp(-delta * 1.2)
	else:
		# a wheel clipped an edge mid-jump (too briefly to count as a landing): that kick is
		# a lip spin too, so cap it the same way as at takeoff when the player isn't leaning
		if airborne and _ground_timer > 0.0 and l_in == 0.0 and not is_crashed:
			chassis.angular_velocity = clampf(chassis.angular_velocity, -1.2, 1.2)
		_ground_timer = 0.0
		if not airborne:
			airborne = true
			air_time = 0.0
			_air_rot = 0.0
			_rear_touch_t = -1.0
			_front_touch_t = -1.0
			took_off.emit()
			# a little extra pop off ramps: bigger, floatier jumps
			if not is_crashed and vel.y < -150.0 and speed > 450.0:
				for b in [chassis, rear, front]:
					b.linear_velocity.y -= TAKEOFF_POP
			# lips pitch the nose down as the front wheel leaves first: cap that spin
			if l_in == 0.0 and not is_crashed:
				chassis.angular_velocity = clampf(chassis.angular_velocity, -1.2, 1.2)
		air_time += delta
		# In free flight nothing outside the bike can spin it, so carry our own spin forward:
		# a suspension spring left squashed by a lip would otherwise keep tipping the nose
		# (the bike is re-set as one rigid body every frame, so the spring never relaxes).
		var w := _w_air if _w_air_ok else chassis.angular_velocity
		if l_in != 0.0 and not is_crashed:
			var target_w: float = l_in * def.flip * AIR_SPIN
			w = move_toward(w, target_w, def.flip * AIR_RESPONSE * delta)
		elif not is_crashed:
			# arcade assist: with no lean the bike lines up with its flight path,
			# so holding gas alone gets kids over jumps. Mid-flip it rolls to the nearest upright.
			var path := clampf((chassis.linear_velocity.angle() if chassis.linear_velocity.length() > 120.0 else 0.0) * 0.5, -0.45, 0.45)
			var err := wrapf(path - chassis.rotation, -PI, PI)
			var strength := AIR_ASSIST_EASY if Save.setting("controls") == "easy" else AIR_ASSIST_CLASSIC
			var want := clampf(err * 3.0, -3.5, 3.5)
			w = move_toward(w, want, 5.0 * strength * delta)
		else:
			w *= exp(-delta * 1.4)
		_rigid_spin(w)
		_w_air = w
		_w_air_ok = true
	# rotation accumulation while airborne
	var dr := wrapf(chassis.rotation - _last_rot, -PI, PI)
	_last_rot = chassis.rotation
	if airborne:
		_air_rot += dr

	# wheelie tracker
	if rear_on and not front_on and gas > 0.0 and speed > 150.0:
		wheelie_t += delta
	else:
		wheelie_t = 0.0

	# soft top-speed limiter (lets slopes go a bit faster)
	var lim := top * 1.35
	if vel.length() > lim:
		var k := lim / vel.length()
		for b in [chassis, rear, front]:
			b.linear_velocity *= lerpf(1.0, k, 0.25)

	# tricks: let go of lean during big air and the rider shows off
	if airborne and not is_crashed and air_time > 0.3 and absf(l_in) < 0.1 and absf(chassis.angular_velocity) < 3.5 and not _ground_near():
		if trick_name == "":
			trick_name = TRICKS[randi() % TRICKS.size()]
			trick_t = 0.0
		trick_t += delta
		pose.trick = trick_name
		pose.trick_k = move_toward(pose.trick_k, 1.0, delta * 5.0)
	else:
		pose.trick_k = move_toward(pose.trick_k, 0.0, delta * 8.0)
	if trail:
		trail.emitting = not is_crashed and vel.length() > 140.0
	# rooster tail of dirt off the rear tyre while driving hard on the ground
	if roost == null:
		roost = Fx.emitter("roost", dust_col)
		add_child(roost)
	var dig := rear_on and g_in > 0.0 and not is_crashed and speed > 40.0
	roost.emitting = dig
	if dig:
		var tr := _ground_tangent(rear)
		var nr := Vector2(tr.y, -tr.x)
		roost.global_position = rear.global_position - nr * (WHEEL_R - 2.0)
		roost.direction = (-tr * 1.0 + nr * 0.75).normalized()
	exhaust.emitting = g_in > 0.0 and not is_crashed and not nitro_on
	flame.emitting = nitro_on
	# visuals
	_lean_vis = lerpf(_lean_vis, l_in, 1.0 - exp(-delta * 12.0))
	_crouch = move_toward(_crouch, 0.0, delta * 3.0)
	var drv := 0.0
	if not airborne:
		drv = g_in * 0.7 * clampf(1.0 - speed / maxf(top, 1.0), 0.25, 1.0) - b_in * 0.6
		if wheelie_t > 0.1:
			drv = -0.6
	_drive_vis = lerpf(_drive_vis, drv, 1.0 - exp(-delta * 5.0))
	if rider.visible:
		pose.lean = _lean_vis
		pose.drive = _drive_vis
		pose.crouch = _crouch
		rider.queue_redraw()
		# hitboxes come from the pose data, never from the art
		head_shape.position = rider_offset + pose.head_pos() * rider_scale
		torso_shape.position = rider_offset + pose.torso_mid() * rider_scale
	art.throttle = g_in
	art.rear_hub = hub_local(rear)
	art.front_hub = hub_local(front)
	art.queue_redraw()
	# engine sound
	var rpm := clampf(absf(rear.angular_velocity) * WHEEL_R / maxf(_max_speed, 1.0), 0.0, 1.2)
	Sfx.engine_set(rpm, 1.0 if nitro_t > 0.0 else g_in, not any_on)

func _rigid_spin(w: float) -> void:
	# rotate the whole bike as one rigid body around the combined centre of mass
	var bodies := [chassis, rear, front]
	var m := 0.0
	var cm := Vector2.ZERO
	var vcm := Vector2.ZERO
	for b in bodies:
		m += b.mass
		cm += b.global_position * b.mass
		vcm += b.linear_velocity * b.mass
	cm /= m
	vcm /= m
	for b in bodies:
		var r: Vector2 = b.global_position - cm
		b.linear_velocity = vcm + Vector2(-r.y, r.x) * w
	chassis.angular_velocity = w

## Ground direction under a wheel (pointing forward along the bike).
func _ground_tangent(w: RigidBody2D) -> Vector2:
	var down := Vector2(0, 1).rotated(chassis.rotation)
	var q := PhysicsRayQueryParameters2D.create(w.global_position, w.global_position + down * (WHEEL_R + 14.0), 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	var n: Vector2 = hit.normal if hit else -down
	var t := Vector2(-n.y, n.x)
	if t.dot(Vector2.RIGHT.rotated(chassis.rotation)) < 0.0:
		t = -t
	return t

func _touching(w: RigidBody2D) -> bool:
	return w.get_contact_count() > 0

func _ground_near() -> bool:
	if chassis.linear_velocity.y < 0.0:
		return false
	var q := PhysicsRayQueryParameters2D.create(chassis.global_position, chassis.global_position + Vector2(0, 200), 1)
	q.exclude = [chassis.get_rid(), rear.get_rid(), front.get_rid()]
	return not get_world_2d().direct_space_state.intersect_ray(q).is_empty()

func _on_land() -> void:
	airborne = false
	last_trick = trick_name if trick_t >= 0.4 else ""
	trick_name = ""
	trick_t = 0.0
	var air := air_time
	var turns := absf(_air_rot) / TAU
	var flips := int(floor(turns + 0.12))
	var dir := -1 if _air_rot < 0.0 else 1   # -1 = backflip
	var perfect := false
	if _rear_touch_t > 0.0 and _front_touch_t > 0.0 and absf(_rear_touch_t - _front_touch_t) < 0.14 and air > 0.45:
		perfect = true
	if air > 0.25:
		_crouch = clampf(air * 0.9, 0.3, 1.0)
		if _land_cool <= 0.0:
			Sfx.play("land", -6.0 + minf(air * 4.0, 6.0), randf_range(0.9, 1.1))
			_land_cool = 0.25
	if air > 0.2 or flips > 0:
		landed.emit(flips, dir, air, perfect)

func boost(to_speed: float, dur: float, dir: Vector2) -> void:
	_boost_until = _t + dur
	_boost_speed = to_speed
	for b in [chassis, rear, front]:
		var v: Vector2 = b.linear_velocity
		var along := v.dot(dir)
		if along < to_speed:
			b.linear_velocity = v + dir * (to_speed - along)

func launch(v: Vector2) -> void:
	for b in [chassis, rear, front]:
		b.linear_velocity = v

func _on_chassis_shape(_rid: RID, body: Node, _bsi: int, local_shape: int) -> void:
	if is_crashed or finished:
		return
	var owner_id := chassis.shape_find_owner(local_shape)
	var sh := chassis.shape_owner_get_owner(owner_id)
	if sh == head_shape or sh == torso_shape:
		if body and (body.is_in_group("solid") or body is StaticBody2D or body is RigidBody2D or body is AnimatableBody2D):
			crash("head")

func crash(reason := "hit") -> void:
	if is_crashed or finished:
		return
	is_crashed = true
	rider.visible = false
	head_shape.set_deferred("disabled", true)
	torso_shape.set_deferred("disabled", true)
	crashed.emit(reason)

func center() -> Vector2:
	return chassis.global_position if chassis else global_position

func velocity() -> Vector2:
	return chassis.linear_velocity if chassis else Vector2.ZERO

func gravity_scale_drive() -> float:
	# low gravity worlds have less traction; keep drive torque matched
	return clampf(gravity_scale, 0.5, 1.0)

func set_gravity_scale(g: float) -> void:
	gravity_scale = g
	for b in [chassis, rear, front]:
		b.gravity_scale = g


## Debug overlay (--hitbox): draws the real crash shapes and wheel circles over
## the art, so every new art piece can be checked against the physics.
class HitboxOverlay extends Node2D:
	var bike
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if bike == null or not bike.rider.visible:
			return
		var c := Color(1, 0.1, 0.4, 0.9)
		var hs: CircleShape2D = bike.head_shape.shape
		draw_arc(bike.head_shape.position, hs.radius, 0, TAU, 24, c, 1.5)
		var ts: CapsuleShape2D = bike.torso_shape.shape
		draw_set_transform(bike.torso_shape.position, bike.torso_shape.rotation)
		draw_rect(Rect2(-ts.radius, -ts.height * 0.5 + ts.radius, ts.radius * 2, ts.height - ts.radius * 2), c, false, 1.5)
		draw_arc(Vector2(0, -ts.height * 0.5 + ts.radius), ts.radius, PI, TAU, 12, c, 1.5)
		draw_arc(Vector2(0, ts.height * 0.5 - ts.radius), ts.radius, 0, PI, 12, c, 1.5)
		draw_set_transform(Vector2.ZERO)
		for w in [bike.rear, bike.front]:
			draw_arc(bike.hub_local(w), WHEEL_R, 0, TAU, 32, Color(0.2, 1, 0.4, 0.9), 1.5)
