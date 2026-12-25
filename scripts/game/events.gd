extends RefCounted
class_name Events
## Scripted moments: "when the rider reaches here, this happens".
##   chase     giant boulder rolls after the rider until end_dx
##   rockfall  rocks tumble onto the track ahead
##   slowmo    cinematic slow motion if the rider is airborne here
##   blast     row of background TNT goes off as the rider passes (harmless)
##   cam       designer camera zone: zoom over a stretch of track

const OUT := Color(0.09, 0.09, 0.13)

static func make(t: String, a: Array, lb: LevelBuilder, theme: Dictionary) -> Node2D:
	match t:
		"chase":
			var n := Chase.new(); n.lb = lb; n.R = Props._arg(a, 0, 120.0); n.end_dx = Props._arg(a, 1, 2400.0); n.theme = theme
			return n
		"rockfall":
			var n2 := Rockfall.new(); n2.lb = lb; n2.count = int(Props._arg(a, 0, 5)); n2.ahead = Props._arg(a, 1, 700.0); n2.theme = theme
			return n2
		"slowmo":
			return SlowmoGate.new()
		"blast":
			var n3 := Blast.new(); n3.count = int(Props._arg(a, 0, 5)); n3.lb = lb
			return n3
		"cam":
			var n4 := CamArea.new(); n4.len = Props._arg(a, 0, 800.0); n4.zoom = Props._arg(a, 1, 0.8)
			return n4
	return null

static func game() -> Node:
	return Props.game()

## Is the respawn point before this trigger? (then the event re-arms)
static func rearm(x: float) -> bool:
	var g := game()
	return g == null or g.cp_pos.x < x - 20.0

static func tall_trigger(parent: Node, cb: Callable) -> void:
	Props.trigger(parent, Props.rect(50, 1400), Vector2(0, -500), cb)


# =============================================================================
class Chase extends Node2D:
	var lb: LevelBuilder
	var theme: Dictionary
	var R := 120.0
	var end_dx := 2400.0
	var active := false
	var armed := true
	var bx := 0.0
	var by := 0.0
	var vy := 0.0
	var spd := 0.0
	var grounded := true
	var rock: Node2D
	var _rumble := 0.0
	var _dust := 0.0
	var hz: Area2D
	var _last_gy := 0.0

	func _ready() -> void:
		add_to_group("prop_reset")
		add_to_group("camzone")
		z_index = 2
		rock = RockArt.new()
		rock.R = R
		rock.col = theme.get("g_body", Color("8c4526")).lightened(0.15)
		rock.visible = false
		add_child(rock)
		hz = Props.hazard_area(rock, Props.circle(R * 0.9), Vector2.ZERO, "boulder")
		hz.monitoring = false
		Events.tall_trigger(self, func(b, _bb):
			if not b.is_crashed:
				_start(position.x - 950.0))

	func _start(from_x: float) -> void:
		if not armed or active:
			return
		armed = false
		active = true
		bx = from_x
		var gy := lb.ground_y_near(bx)
		_last_gy = gy
		by = gy - R - 260.0
		vy = 0.0
		spd = 700.0
		grounded = false
		rock.visible = true
		rock.modulate.a = 1.0
		_place()
		hz.set_deferred("monitoring", true)
		var g := Events.game()
		if g:
			g.hud.banner("RUN!", Color("ff5a3c"))
			g.shake(10.0)
			Sfx.play("rock", -2.0, 0.6)
			Sfx.vibrate(60)

	func _physics_process(d: float) -> void:
		if not active:
			return
		var g := Events.game()
		if g == null or g.bike == null:
			return
		var dist: float = g.bike.center().x - bx
		# rubber band: menacing but always escapable while the rider keeps the gas on
		var want := clampf(remap(dist, 300.0, 1200.0, 620.0, 1200.0), 600.0, 1250.0)
		var bv: float = g.bike.velocity().x
		if g.state == "crashed":
			want = 950.0
		elif dist < 420.0:
			# right behind you: it only rolls you over if you stop
			want = minf(want, maxf(bv * 0.88, 240.0))
		spd = move_toward(spd, want, 900.0 * d)
		if g.state != "crashed" and dist < 420.0:
			spd = minf(spd, want)
		bx += spd * d
		if g.state != "crashed":
			bx = minf(bx, g.bike.center().x - R * 0.3)   # never overtakes the rider
		var gy: float = lb.ground_y(bx)
		var ny := by
		if gy != INF and by + vy * d >= gy - R - 6.0:
			ny = gy - R
			if not grounded:
				g.shake(9.0)
				Sfx.play("rock", -4.0, 0.55)
				Fx.dust(g.fx_layer, Vector2(bx, gy), theme.get("g_top", Color.TAN), 14, Vector2.UP, 260.0)
			# follow the slope; a sudden step up (pit edge, wall) must not launch it
			var dv := (ny - by) / d
			vy = 0.0 if absf(ny - by) > 30.0 else lerpf(vy, clampf(dv, -900.0, 900.0), 0.5)
			grounded = true
			_last_gy = gy
		else:
			vy += 1500.0 * d
			ny = by + vy * d
			grounded = false
		by = ny
		rock.rotation += spd * d / R
		_place()
		# rumble the screen while it is close
		var near := 1.0 - clampf((absf(dist) - 200.0) / 1000.0, 0.0, 1.0)
		if grounded and near > 0.0:
			g.shake(1.5 + 3.5 * near)
			_rumble -= d
			if _rumble <= 0.0:
				_rumble = 0.32
				Sfx.play("rock", -14.0 + 8.0 * near, randf_range(0.45, 0.6))
		_dust -= d
		if grounded and _dust <= 0.0:
			_dust = 0.08
			Fx.dust(g.fx_layer, Vector2(bx - R * 0.5, by + R), theme.get("g_top", Color.TAN), 3, Vector2(-0.6, -1).normalized(), 160.0)
		if bx > position.x + end_dx or by > lb.bottom or (not grounded and by > _last_gy + 420.0):
			_crumble()

	func _place() -> void:
		rock.position = Vector2(bx, by) - position

	func _crumble() -> void:
		active = false
		hz.set_deferred("monitoring", false)
		var g := Events.game()
		if g:
			Fx.debris(g.fx_layer, Vector2(bx, by), rock.col, 18)
			Fx.dust(g.fx_layer, Vector2(bx, by + R * 0.5), theme.get("g_top", Color.TAN), 18, Vector2.UP, 300.0)
			Sfx.play("boom", -6.0, 0.7)
			g.shake(12.0)
		var t := rock.create_tween()
		t.tween_property(rock, "modulate:a", 0.0, 0.25)
		t.tween_callback(func(): rock.visible = false)

	func cam_zone(c: Vector2, view: Vector2) -> Dictionary:
		if not active or (not grounded and by > _last_gy):
			return {}
		var dist := c.x - bx
		var w := 1.0 - clampf((dist - view.x * 0.55) / (view.x * 0.5), 0.0, 1.0)
		if w <= 0.0:
			return {}
		var mid := Vector2(bx, by).lerp(c, 0.62)
		var fit := clampf(view.x / (absf(dist) + R * 2.0 + 520.0), 0.68, 1.1)
		return {"w": w, "zoom": fit, "focus": mid, "pull": 0.45}

	func reset_prop() -> void:
		if Events.rearm(position.x):
			active = false
			armed = true
			rock.visible = false
			hz.set_deferred("monitoring", false)
		elif active or not armed:
			# respawned inside the chase: send it again from behind the checkpoint
			var g := Events.game()
			if g and g.cp_pos.x < position.x + end_dx - 400.0:
				active = false
				armed = true
				_start(g.cp_pos.x - 1000.0)


class RockArt extends Node2D:
	var R := 120.0
	var col := Color("b0623a")
	var _spr: Sprite2D
	func _ready() -> void:
		_spr = PropArt.attach(self, "rock", R / 60.0)
		if _spr:
			_spr.modulate = col.lightened(0.1)
	func _draw() -> void:
		if _spr:
			return
		var pts := PackedVector2Array()
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 14:
			var a := TAU * i / 14.0
			pts.append(Vector2(cos(a), sin(a)) * R * rng.randf_range(0.9, 1.04))
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_colored_polygon(pts, col)
		# lit top-left, shaded bottom-right
		var shade := PackedVector2Array()
		for p in pts:
			shade.append(p * 0.82 + Vector2(R * 0.14, R * 0.14))
		draw_colored_polygon(shade, col.darkened(0.28))
		var lit := PackedVector2Array()
		for p in pts:
			lit.append(p * 0.55 + Vector2(-R * 0.22, -R * 0.22))
		draw_colored_polygon(lit, col.lightened(0.18))
		# cracks and pits
		draw_polyline(PackedVector2Array([Vector2(-R * 0.6, -R * 0.1), Vector2(-R * 0.2, R * 0.05), Vector2(R * 0.1, -R * 0.25), Vector2(R * 0.5, -R * 0.15)]), col.darkened(0.5), 5, true)
		draw_polyline(PackedVector2Array([Vector2(-R * 0.1, R * 0.35), Vector2(R * 0.2, R * 0.55)]), col.darkened(0.5), 4, true)
		for q in [Vector2(R * 0.35, R * 0.3), Vector2(-R * 0.45, R * 0.4), Vector2(R * 0.05, -R * 0.55)]:
			draw_circle(q, R * 0.09, col.darkened(0.4))
			draw_circle(q + Vector2(-2, -2), R * 0.05, col.darkened(0.15))
		draw_polyline(outline, OUT, 6, true)


# =============================================================================
class Rockfall extends Node2D:
	var lb: LevelBuilder
	var theme: Dictionary
	var count := 5
	var ahead := 700.0
	var armed := true
	var rocks: Array = []

	func _ready() -> void:
		add_to_group("prop_reset")
		Events.tall_trigger(self, func(b, _bb):
			if not b.is_crashed:
				_fire())

	func _fire() -> void:
		if not armed:
			return
		armed = false
		var g := Events.game()
		if g:
			g.hud.banner("ROCKFALL!", Color("ffb13c"))
			g.shake(7.0)
			Sfx.play("rock", -2.0, 0.7)
		for i in count:
			get_tree().create_timer(0.1 * i, false).timeout.connect(_drop.bind(i))

	func _drop(i: int) -> void:
		var rx := position.x + ahead + i * 110.0 + randf_range(-30, 30)
		var gy := lb.ground_y_near(rx)
		var rb := RigidBody2D.new()
		rb.add_to_group("solid")
		rb.collision_layer = 1
		rb.collision_mask = 1 | 2
		rb.mass = 2.5
		var pm := PhysicsMaterial.new()
		pm.friction = 0.8
		pm.bounce = 0.25
		rb.physics_material_override = pm
		var r := randf_range(16.0, 24.0)
		var cs := CollisionShape2D.new()
		cs.shape = Props.circle(r)
		rb.add_child(cs)
		var art := RockArt.new()
		art.R = r
		art.col = theme.get("g_body", Color("8c4526")).lightened(0.2)
		rb.add_child(art)
		rb.position = Vector2(rx, gy - 380.0 - i * 30.0) - position
		rb.linear_velocity = Vector2(randf_range(-60, 20), 0)
		rb.angular_velocity = randf_range(-6, 6)
		add_child(rb)
		rocks.append(rb)
		rb.body_entered.connect(func(_b): pass)
		# weakref: the rock may already be gone (reset / level exit) when the timer fires
		var wr: WeakRef = weakref(rb)
		get_tree().create_timer(14.0, false).timeout.connect(func():
			var o = wr.get_ref()
			if o:
				o.queue_free())

	func reset_prop() -> void:
		if Events.rearm(position.x):
			armed = true
			for r in rocks:
				if is_instance_valid(r):
					r.queue_free()
			rocks.clear()


# =============================================================================
class SlowmoGate extends Node2D:
	var armed := true
	func _ready() -> void:
		add_to_group("prop_reset")
		Events.tall_trigger(self, func(b, _bb):
			if armed and b.airborne and not b.is_crashed:
				armed = false
				var g := Events.game()
				if g:
					g.slowmo(0.32, 0.6)
					g.zoom_kick(-0.18)
					Sfx.play("spring", -10.0, 0.5))

	func reset_prop() -> void:
		if Events.rearm(position.x):
			armed = true


# =============================================================================
class Blast extends Node2D:
	var count := 5
	var lb: LevelBuilder
	var armed := true
	var _xs: Array = []
	var _alive: Array = []

	func _ready() -> void:
		add_to_group("prop_reset")
		z_index = -3
		for i in count:
			var x := 260.0 + i * 170.0
			_xs.append(Vector2(x, lb.ground_y_near(position.x + x) - position.y - 26.0))
			_alive.append(true)
		Events.tall_trigger(self, func(_b, _bb): _fire())

	func _fire() -> void:
		if not armed:
			return
		armed = false
		for i in count:
			get_tree().create_timer(0.1 + 0.17 * i, false).timeout.connect(_pop.bind(i))

	func _pop(i: int) -> void:
		_alive[i] = false
		queue_redraw()
		var g := Events.game()
		if g == null:
			return
		var at: Vector2 = position + _xs[i]
		Fx.explosion(g.fx_layer, at + Vector2(0, -20))
		Fx.debris(g.fx_layer, at, Color("d23b2f"), 8)
		Sfx.play("boom", -9.0, randf_range(0.85, 1.1))
		g.shake(6.0)

	func reset_prop() -> void:
		if Events.rearm(position.x):
			armed = true
			for i in count:
				_alive[i] = true
			queue_redraw()

	func _draw() -> void:
		for i in count:
			var p: Vector2 = _xs[i]
			if _alive[i]:
				var r := Rect2(p + Vector2(-20, -26), Vector2(40, 52))
				draw_rect(r.grow(3), OUT)
				draw_rect(r, Color("c8302a"))
				draw_rect(Rect2(r.position + Vector2(0, 10), Vector2(40, 6)), Color("ffcc00"))
				draw_rect(Rect2(r.position + Vector2(0, 36), Vector2(40, 6)), Color("ffcc00"))
				draw_rect(Rect2(r.position + Vector2(4, 2), Vector2(8, 48)), Color(1, 1, 1, 0.18))
			else:
				# scorch mark
				draw_circle(p + Vector2(0, 26), 26, Color(0, 0, 0, 0.28))


# =============================================================================
class CamArea extends Node2D:
	var len := 800.0
	var zoom := 0.8
	func _ready() -> void:
		add_to_group("camzone")
	func cam_zone(c: Vector2, _view: Vector2) -> Dictionary:
		var dx := c.x - position.x
		var w := minf(clampf((dx + 300.0) / 300.0, 0.0, 1.0), clampf((len + 300.0 - dx) / 300.0, 0.0, 1.0))
		return {"w": w, "zoom": zoom} if w > 0.0 else {}
