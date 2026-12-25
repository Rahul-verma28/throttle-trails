extends RefCounted
class_name Props
## Factory for every level prop, hazard and trigger.

const OUT := Color(0.09, 0.09, 0.13)
const HAZ_Y := Color("ffcc00")
const HAZ_K := Color("1d1d24")

static func make(d: Dictionary, lb: LevelBuilder, theme: Dictionary, idx: int) -> Node2D:
	var t: String = d.type
	var a: Array = d.get("args", [])
	var px: float = d.x
	var gy: float = lb.ground_y_near(px)
	var py: float = d.y if d.has("y") else gy - float(d.get("gy", 0.0))
	# airborne hazards are placed relative to the track height where they were declared
	if t in ["saw", "ball", "ghost"] and d.has("cy"):
		py = float(d.cy) - float(d.get("gy", 0.0))
	var n: Node2D
	match t:
		"loop": n = Loop.new(); n.setup(d.r, theme)
		"plat": n = Platform.new(); n.setup(d.len, d.kind, d.arg, theme)
		"water": n = Water.new(); n.setup(d.len, theme); py = d.y
		"cp": n = Checkpoint.new(); n.idx = idx
		"finish": n = Finish.new()
		"tnt": n = Tnt.new(); py -= 22
		"crates": n = Node2D.new(); _crates(n, int(_arg(a, 0, 3)), theme)
		"crate": n = Crate.new(); n.setup(_arg(a, 0, 40.0), Color("c98b4a")); py -= _arg(a, 0, 40.0) * 0.5
		"barrel": n = Barrel.new(); py -= 24
		"saw": n = Saw.new(); n.setup(_arg(a, 0, 40.0), Vector2(_arg(a, 1, 0.0), _arg(a, 2, 0.0)), _arg(a, 3, 2.0), _arg(a, 4, 0.0), _arg(a, 5, 0.45), _arg(a, 6, 0.0) > 0.5)
		"ball": n = Wrecker.new(); n.setup(_arg(a, 0, 220.0), _arg(a, 1, 50.0), _arg(a, 2, 2.4))
		"seesaw": n = Seesaw.new(); n.setup(_arg(a, 0, 360.0), theme)
		"boost": n = Boost.new(); n.dir = _tangent(lb, px); n.rotation = n.dir.angle()
		"spring": n = Spring.new(); n.power = _arg(a, 0, 1100.0)
		"breakwall": n = BreakWall.new(); n.setup(_arg(a, 0, 150.0))
		"coins": n = Node2D.new(); _coins(n, lb, px, float(d.get("gy", 60.0)), int(_arg(a, 0, 5)), _arg(a, 1, 60.0), _arg(a, 2, 0.0), idx, float(d.get("cy", 0.0))); py = 0.0; px = 0.0
		"spikes": n = Spikes.new(); n.setup(_arg(a, 0, 120.0))
		"belt": n = Belt.new(); n.setup(_arg(a, 0, 300.0), _arg(a, 1, 300.0))
		"icicle": n = Icicle.new(); n.setup(_arg(a, 0, 260.0), theme)
		"snowball": n = Snowball.new(); n.setup(_arg(a, 0, 46.0)); py -= _arg(a, 0, 46.0)
		"ghost": n = Ghost.new(); n.setup(_arg(a, 0, 80.0), _arg(a, 1, 2.0))
		"pumpkins": n = Node2D.new(); _pumpkins(n, int(_arg(a, 0, 3)))
		"sign": n = Sign.new(); n.text = str(_arg(a, 0, "!"))
		"hint": n = Hint.new(); n.kind = str(_arg(a, 0, "gas"))
		"arrow": n = Sign.new(); n.text = ">"
		"torch": n = Torch.new()
		"stonewheel": n = StoneWheel.new(); n.setup(_arg(a, 0, 170.0), theme)
		"bridge": n = Bridge.new(); n.setup(_arg(a, 0, 360.0), theme)
		"cave": n = Cave.new(); n.setup(lb, px, _arg(a, 0, 900.0), _arg(a, 1, 300.0), theme); px = 0.0; py = 0.0
		"cannon": n = Cannon.new(); n.target = Vector2(_arg(a, 0, 900.0), _arg(a, 1, 0.0))
		"switch": n = Switch.new(); n.gate_dx = _arg(a, 0, 400.0)
		"gate": n = Gate.new()
		"nitro": n = NitroCan.new(); py -= 26
		"botzone": return null   # invisible speed marker for the QA pro bot (BotDriver)
		_:
			n = Events.make(t, a, lb, theme)
			if n == null:
				push_warning("unknown prop " + t)
				return null
	n.position = Vector2(px, py)
	if t in CULL_TYPES:
		# far off screen these stop processing (Game._update_cull); extents cover their reach
		n.add_to_group("cull")
		n.set_meta("cull_r", 300.0 + (float(d.len) if d.has("len") else float(_arg(a, 0, 0.0)) if t in ["belt", "water", "stonewheel"] else 0.0))
	return n

## Props that only animate or wait for the bike nearby: safe to pause while far off screen.
## Not listed (must keep running): loops, the boulder chase, rockfall/blast events, bridges,
## cannons, switches/gates, seesaws, crates, TNT.
const CULL_TYPES := ["saw", "ball", "ghost", "spring", "boost", "belt", "icicle", "snowball", "torch", "hint",
	"water", "stonewheel", "plat", "cp", "nitro"]

static func _arg(a: Array, i: int, def):
	return a[i] if a.size() > i else def

static func _tangent(lb: LevelBuilder, x: float) -> Vector2:
	var y0 := lb.ground_y_near(x - 10)
	var y1 := lb.ground_y_near(x + 10)
	return Vector2(20, y1 - y0).normalized()

static func game() -> Node:
	return Engine.get_main_loop().get_first_node_in_group("game")

static func hazard_area(parent: Node, shape: Shape2D, pos := Vector2.ZERO, reason := "hazard") -> Area2D:
	var ar := Area2D.new()
	ar.collision_layer = 0
	ar.collision_mask = 2
	ar.monitorable = false
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = pos
	ar.add_child(cs)
	parent.add_child(ar)
	ar.body_entered.connect(func(b):
		if b.has_meta("bike"):
			var g := game()
			if g: g.hazard_hit(b.get_meta("bike"), reason))
	return ar

static func trigger(parent: Node, shape: Shape2D, pos: Vector2, cb: Callable, chassis_only := false) -> Area2D:
	var ar := Area2D.new()
	ar.collision_layer = 0
	ar.collision_mask = 2
	ar.monitorable = false
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = pos
	ar.add_child(cs)
	parent.add_child(ar)
	ar.body_entered.connect(func(b):
		if b.has_meta("bike") and (not chassis_only or not b.is_in_group("wheel")):
			cb.call(b.get_meta("bike"), b))
	return ar

static func rect(w: float, h: float) -> RectangleShape2D:
	var r := RectangleShape2D.new()
	r.size = Vector2(w, h)
	return r

static func circle(r: float) -> CircleShape2D:
	var c := CircleShape2D.new()
	c.radius = r
	return c

static func box_poly(n: CanvasItem, r: Rect2, col: Color, outline := 3.0) -> void:
	n.draw_rect(r, col)
	n.draw_rect(r, OUT, false, outline)

static func stripes(n: CanvasItem, r: Rect2, w := 14.0) -> void:
	n.draw_rect(r, HAZ_Y)
	var x := r.position.x - r.size.y
	while x < r.end.x:
		var p := PackedVector2Array([Vector2(x, r.end.y), Vector2(x + w, r.end.y), Vector2(x + w + r.size.y, r.position.y), Vector2(x + r.size.y, r.position.y)])
		var clipped := Geometry2D.intersect_polygons(p, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]))
		for c in clipped:
			n.draw_colored_polygon(c, HAZ_K)
		x += w * 2.0
	n.draw_rect(r, OUT, false, 2.5)

static func _crates(n: Node2D, count: int, theme: Dictionary) -> void:
	# a little pyramid of light crates
	var s := 40.0
	var row := 0
	var placed := 0
	while placed < count:
		var in_row := maxi(1, (count - placed) if row > 0 else mini(count, 3))
		in_row = mini(in_row, 3 - row)
		if in_row <= 0:
			break
		for i in in_row:
			var c := Crate.new()
			c.setup(s, Color("c98b4a"))
			c.position = Vector2((i - (in_row - 1) * 0.5) * (s + 1), -s * 0.5 - row * s)
			n.add_child(c)
			placed += 1
		row += 1

static func _pumpkins(n: Node2D, count: int) -> void:
	for i in count:
		var p := Pumpkin.new()
		p.position = Vector2(i * 48, -20)
		n.add_child(p)

## Coin paths: for each level, the line a bike really rode holding gas (tools/coin_paths.py).
## Coins sit on that line so every coin can be reached; without a path they use the designed height.
static var _paths: Dictionary = {}
static var _paths_loaded := false
const COIN_ABOVE_PATH := 22.0

static func coin_path_y(key: String, x: float) -> float:
	if not _paths_loaded:
		_paths_loaded = true
		if FileAccess.file_exists("res://assets/levels/coin_paths.json"):
			var d = JSON.parse_string(FileAccess.get_file_as_string("res://assets/levels/coin_paths.json"))
			if d is Dictionary:
				_paths = d
	var p: Dictionary = _paths.get(key, {})
	if p.is_empty():
		return INF
	var x0: float = p.x0
	var step: float = p.step
	var ys: Array = p.y
	var f := (x - x0) / step
	if f < 0.0 or f > ys.size() - 1:
		return INF
	var i := int(f)
	var j := mini(i + 1, ys.size() - 1)
	return lerpf(float(ys[i]), float(ys[j]), f - i)

static func _coins(n: Node2D, lb: LevelBuilder, x0: float, h: float, count: int, spacing: float, arc: float, idx: int, cur_y: float) -> void:
	# over solid ground coins follow the ground; over gaps they follow the declared track height
	var base0 := lb.ground_y(x0)
	var g0 := game()
	for i in count:
		var cx := x0 + i * spacing
		var t := 0.5 if count == 1 else float(i) / (count - 1)
		var g := lb.ground_y(cx)
		var base := g if (g != INF and base0 != INF) else cur_y
		var cy := base - h - arc * sin(PI * t)
		var py := coin_path_y(lb.key, cx)
		if py != INF:
			cy = py - COIN_ABOVE_PATH
		if g0:
			g0.coins_total += 1
		var c := Coin.new()
		c.id = "%d_%d" % [idx, i]
		c.position = Vector2(cx, cy)
		n.add_child(c)


# =============================================================================
class Loop extends Node2D:
	var r := 200.0
	var half_a: StaticBody2D
	var half_b: StaticBody2D
	var phase := 0
	var theme: Dictionary

	func setup(radius: float, th: Dictionary) -> void:
		r = radius
		theme = th
		position.y -= 0  # set by factory (ground at bottom)

	func _ready() -> void:
		half_a = _half(deg_to_rad(80), deg_to_rad(-95))
		half_b = _half(deg_to_rad(-85), deg_to_rad(-258))
		_set_phase(0)
		z_index = -1
		add_to_group("camzone")

	## Frame the whole ring while the rider goes round: bigger loop, wider shot.
	func cam_zone(c: Vector2, view: Vector2) -> Dictionary:
		var ctr := global_position + _center()
		var dx := c.x - ctr.x
		if absf(c.y - ctr.y) > r * 2.5:
			return {}
		var w := minf(smoothstep(-(r + 750.0), -(r + 150.0), dx), 1.0 - smoothstep(r + 80.0, r + 520.0, dx))
		if w <= 0.0:
			return {}
		var fit := minf(view.y / (2.0 * r + 340.0), view.x / (2.0 * r + 760.0))
		return {"w": w, "zoom": minf(fit, 1.15), "focus": ctr + Vector2(r * 0.15, -10.0), "pull": 0.85}

	func _center() -> Vector2:
		return Vector2(0, -r)

	func _half(a0: float, a1: float) -> StaticBody2D:
		var sb := StaticBody2D.new()
		sb.add_to_group("solid")
		var pm := PhysicsMaterial.new()
		pm.friction = 1.0
		sb.physics_material_override = pm
		var n := 26
		var c := _center()
		for i in n:
			var t0: float = lerpf(a0, a1, float(i) / n)
			var t1: float = lerpf(a0, a1, float(i + 1) / n)
			var p0 := c + Vector2(cos(t0), sin(t0)) * r
			var p1 := c + Vector2(cos(t1), sin(t1)) * r
			var q0 := c + Vector2(cos(t0), sin(t0)) * (r + 50)
			var q1 := c + Vector2(cos(t1), sin(t1)) * (r + 50)
			var cs := CollisionShape2D.new()
			var cp := ConvexPolygonShape2D.new()
			cp.points = PackedVector2Array([p0, p1, q1, q0])
			cs.shape = cp
			sb.add_child(cs)
		add_child(sb)
		return sb

	func _set_phase(p: int) -> void:
		phase = p
		half_a.collision_layer = 1 if p == 0 else 0
		half_b.collision_layer = 1 if p == 1 else 0

	func _physics_process(_d: float) -> void:
		var g := Props.game()
		if g == null or g.bike == null or g.bike.chassis == null:
			return
		var bike: Bike = g.bike
		var rel := bike.center() - global_position - _center()
		if phase == 0 and rel.x < -r * 0.05 and rel.y < -r * 0.2:
			_set_phase(1)
		elif phase == 1 and (rel.x > r * 1.25 or rel.x < -r * 1.6):
			_set_phase(0)
		# assist: press the bike onto the track while it is inside the ring
		var dist := rel.length()
		var inside := dist < r + 10 and dist > r * 0.45
		var upper := rel.y < r * 0.35
		if inside and upper and not bike.is_crashed and bike.gas > 0.0:
			var out := rel / maxf(dist, 1.0)
			var tang := Vector2(out.y, -out.x)   # clockwise travel direction
			for b in [bike.chassis, bike.rear, bike.front]:
				b.apply_central_force(out * b.mass * 1500.0 * 1.3 * bike.gravity_scale)
				var vt: float = b.linear_velocity.dot(tang)
				if vt < 620.0:
					b.apply_central_force(tang * b.mass * 2400.0)

	func reset_prop() -> void:
		_set_phase(0)

	func _draw() -> void:
		var c := _center()
		var body: Color = theme.g_body
		var edge: Color = theme.g_edge
		var top: Color = theme.g_top
		draw_arc(c, r + 26, 0, TAU, 64, OUT, 56, true)
		draw_arc(c, r + 26, 0, TAU, 64, body, 50, true)
		draw_arc(c, r + 8, 0, TAU, 64, edge, 14, true)
		draw_arc(c, r + 2, 0, TAU, 64, top, 6, true)
		# support legs
		for sx in [-1.0, 1.0]:
			draw_line(c + Vector2(sx * (r + 20), 0), Vector2(sx * (r + 40), 0), OUT, 12)
			draw_line(c + Vector2(sx * (r + 20), 0), Vector2(sx * (r + 40), 0), body.darkened(0.2), 8)


# =============================================================================
class Platform extends Node2D:
	var len := 300.0
	var kind := "static"
	var arg := 0.0
	var body: AnimatableBody2D
	var theme: Dictionary
	var _t := 0.0
	var _home := Vector2.ZERO
	var _state := 0   # fall: 0 idle, 1 shaking, 2 falling
	var _fall_t := 0.0

	func setup(l: float, k: String, a, th: Dictionary) -> void:
		len = l
		kind = k
		arg = float(a)
		theme = th

	func _ready() -> void:
		add_to_group("prop_reset")
		body = AnimatableBody2D.new()
		body.sync_to_physics = true
		body.add_to_group("solid")
		var cs := CollisionShape2D.new()
		cs.shape = Props.rect(len, 34)
		cs.position = Vector2(len * 0.5, 17)
		body.add_child(cs)
		var art := PlatArt.new()
		art.len = len
		art.theme = theme
		art.kind = kind
		body.add_child(art)
		add_child(body)
		_home = body.position
		if kind == "fall":
			Props.trigger(body, Props.rect(len - 10, 30), Vector2(len * 0.5, -10), func(_b, _bb):
				if _state == 0:
					_state = 1
					_fall_t = 0.0)

	func _physics_process(delta: float) -> void:
		_t += delta
		match kind:
			"movey":
				body.position = _home + Vector2(0, sin(_t * 1.4) * arg)
			"movex":
				body.position = _home + Vector2(sin(_t * 1.2) * arg, 0)
			"fall":
				if _state == 1:
					_fall_t += delta
					body.position = _home + Vector2(randf_range(-2, 2), randf_range(-1, 1))
					if _fall_t > 0.45:
						_state = 2
						_fall_t = 0.0
						Sfx.play("rock", -6.0)
				elif _state == 2:
					_fall_t += delta
					body.position = _home + Vector2(0, 900.0 * _fall_t * _fall_t)
					if _fall_t > 2.0:
						_state = 3

	func reset_prop() -> void:
		_state = 0
		_t = 0.0
		body.position = _home

class PlatArt extends Node2D:
	var len := 300.0
	var theme: Dictionary
	var kind := "static"
	func _draw() -> void:
		var r := Rect2(0, 0, len, 34)
		var col: Color = theme.g_body
		if kind == "fall":
			col = Color("8a7a6a")
		draw_rect(r.grow(2), Color(0.09, 0.09, 0.13))
		draw_rect(r, col)
		draw_rect(Rect2(0, 0, len, 10), theme.g_edge)
		draw_rect(Rect2(0, 0, len, 5), theme.g_top)
		if kind == "fall":
			for i in range(1, int(len / 50)):
				draw_line(Vector2(i * 50, 10), Vector2(i * 50 + 8, 34), Color(0, 0, 0, 0.35), 2)
		if kind.begins_with("move"):
			for i in range(0, int(len / 60)):
				draw_circle(Vector2(30 + i * 60, 22), 4, Color(1, 1, 1, 0.5))


# =============================================================================
class Water extends Node2D:
	var len := 400.0
	var theme: Dictionary
	var _t := 0.0
	func setup(l: float, th: Dictionary) -> void:
		len = l
		theme = th
	func _ready() -> void:
		z_index = 6
		var ar := Props.trigger(self, Props.rect(len + 40, 800), Vector2(len * 0.5, 420), func(b, _bb):
			var g := Props.game()
			if g and not b.is_crashed:
				Fx.splash(g.fx_layer, b.center())
				Sfx.play("splash", -2.0)
				g.hazard_hit(b, "water"))
	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
	func _draw() -> void:
		var pts := PackedVector2Array()
		var n := int(len / 20) + 1
		for i in n + 1:
			var xx := -20.0 + (len + 40) * i / n
			pts.append(Vector2(xx, sin(_t * 2.2 + xx * 0.03) * 5.0))
		var top := pts.duplicate()
		pts.append(Vector2(len + 20, 900))
		pts.append(Vector2(-20, 900))
		draw_colored_polygon(pts, Color(0.12, 0.55, 0.85, 0.82))
		draw_polyline(top, Color(0.85, 0.97, 1.0, 0.9), 5.0, true)
		for i in 6:
			var xx := fmod(_t * 30.0 + i * len / 6.0, len)
			draw_line(Vector2(xx, 30 + i * 9), Vector2(xx + 26, 30 + i * 9), Color(1, 1, 1, 0.25), 3)


# =============================================================================
class Checkpoint extends Node2D:
	var idx := 0
	var active := false
	var _raise := 0.0
	var _spr: Sprite2D
	func _ready() -> void:
		_spr = PropArt.attach(self, "checkpoint", 1.0, true)
		Props.trigger(self, Props.rect(60, 1400), Vector2(0, -500), func(b, _bb):
			if not active and not b.is_crashed:
				active = true
				var g := Props.game()
				if g: g.reach_checkpoint(idx, global_position)
				var tw := create_tween()
				tw.tween_property(self, "_raise", 1.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT), true)
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if not _spr:
			draw_line(Vector2(0, 0), Vector2(0, -140), Props.OUT, 7)
			draw_line(Vector2(0, 0), Vector2(0, -140), Color("e6e6ee"), 4)
			draw_circle(Vector2(0, -142), 6, Color("ffd23f"))
		var fy := lerpf(-40.0, -136.0, _raise)
		var col := Color("39c36b") if active else Color("ff4d6d")
		var wave := sin(Time.get_ticks_msec() * 0.008) * 4.0
		var flag := PackedVector2Array([Vector2(2, fy), Vector2(58, fy + 8 + wave), Vector2(56, fy + 30 + wave), Vector2(2, fy + 34)])
		draw_colored_polygon(flag, col)
		flag.append(flag[0])
		draw_polyline(flag, Props.OUT, 2.5, true)
		if not _spr:
			draw_rect(Rect2(-14, -6, 28, 8), Props.OUT)


class Finish extends Node2D:
	var done := false
	var _spr: Sprite2D
	func _ready() -> void:
		Props.trigger(self, Props.rect(50, 1600), Vector2(0, -600), func(b, _bb):
			if not done and not b.is_crashed:
				done = true
				var g := Props.game()
				if g: g.finish_reached(), true)
		z_index = -1
		_spr = PropArt.attach(self, "finish")
	func _draw() -> void:
		if _spr:
			return
		var h := 230.0
		for sx in [-110.0, 110.0]:
			draw_rect(Rect2(sx - 12, -h, 24, h), Props.OUT)
			draw_rect(Rect2(sx - 9, -h, 18, h), Color("f2f2f7"))
			for i in 6:
				draw_rect(Rect2(sx - 9, -h + i * 38, 18, 19), Color("ff4d6d"))
		var banner := Rect2(-130, -h - 10, 260, 56)
		draw_rect(banner.grow(3), Props.OUT)
		# checker banner
		var s := 14.0
		for i in int(banner.size.x / s):
			for j in int(banner.size.y / s):
				draw_rect(Rect2(banner.position + Vector2(i * s, j * s), Vector2(s, s)), Color.WHITE if (i + j) % 2 == 0 else Color("1d1d24"))
		var f := ThemeDB.fallback_font
		draw_rect(Rect2(-74, -h + 2, 148, 32), Color("ffd23f"))
		draw_string(f, Vector2(-74, -h + 28), "FINISH", HORIZONTAL_ALIGNMENT_CENTER, 148, 26, Color("1d1d24"))


# =============================================================================
class Tnt extends RigidBody2D:
	var home: Transform2D
	var dead := false
	var _spr: Sprite2D
	func _ready() -> void:
		add_to_group("prop_reset")
		add_to_group("tnt")
		add_to_group("solid")
		mass = 0.6
		collision_layer = 1
		collision_mask = 1 | 2
		home = global_transform
		var cs := CollisionShape2D.new()
		cs.shape = Props.rect(44, 44)
		add_child(cs)
		_spr = PropArt.attach(self, "tnt")
		contact_monitor = true
		max_contacts_reported = 4
		body_entered.connect(func(b):
			if b.has_meta("bike"):
				blow())
	func blow() -> void:
		if dead:
			return
		dead = true
		var g := Props.game()
		if g: g.explode(global_position, 150.0)
		visible = false
		set_deferred("freeze", true)
		set_deferred("collision_layer", 0)
		set_deferred("collision_mask", 0)
	func reset_prop() -> void:
		dead = false
		visible = true
		freeze = false
		collision_layer = 1
		collision_mask = 3
		PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, home)
		PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
		PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
	func _draw() -> void:
		if _spr:
			return
		var r := Rect2(-22, -22, 44, 44)
		draw_rect(r.grow(2), Props.OUT)
		draw_rect(r, Color("e8352e"))
		draw_rect(Rect2(-22, -8, 44, 16), Color("f5f0e1"))
		draw_string(ThemeDB.fallback_font, Vector2(-22, 6), "TNT", HORIZONTAL_ALIGNMENT_CENTER, 44, 15, Color("1d1d24"))
		draw_line(Vector2(-22, -22), Vector2(22, -22), Color("ff8a80"), 3)


class Crate extends RigidBody2D:
	var s := 40.0
	var col := Color("c98b4a")
	var home: Transform2D
	var _spr: Sprite2D
	func setup(size: float, c: Color) -> void:
		s = size
		col = c
	func _ready() -> void:
		add_to_group("prop_reset")
		add_to_group("solid")
		mass = 0.07 * s / 40.0
		collision_layer = 1
		collision_mask = 1 | 2
		var pm := PhysicsMaterial.new()
		pm.friction = 0.35
		physics_material_override = pm
		var cs := CollisionShape2D.new()
		cs.shape = Props.rect(s, s)
		add_child(cs)
		_spr = PropArt.attach(self, "crate", s / 40.0)
		if _spr and not col.is_equal_approx(Color("c98b4a")):
			var b := Color("c98b4a")
			_spr.modulate = Color(minf(col.r / b.r, 1.0), minf(col.g / b.g, 1.0), minf(col.b / b.b, 1.0))
		home = global_transform
		contact_monitor = true
		max_contacts_reported = 2
		body_entered.connect(_hit)
	var broken := false
	func _hit(b: Node) -> void:
		if broken or not b.has_meta("bike"):
			return
		# crates smash when the bike rams them: satisfying, and they can never jam the track
		if (b as RigidBody2D).linear_velocity.length() > 160.0:
			broken = true
			Sfx.play("wood", -4.0, randf_range(0.9, 1.2))
			Fx.debris(get_parent(), global_position, col, 12)
			Sfx.vibrate(15)
			visible = false
			set_deferred("freeze", true)
			set_deferred("collision_layer", 0)
			set_deferred("collision_mask", 0)
	func reset_prop() -> void:
		broken = false
		visible = true
		freeze = false
		collision_layer = 1
		collision_mask = 1 | 2
		PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, home)
		PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
		PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
	func _draw() -> void:
		if _spr:
			return
		var h := s * 0.5
		var r := Rect2(-h, -h, s, s)
		draw_rect(r.grow(2), Props.OUT)
		draw_rect(r, col)
		draw_rect(r.grow(-5), col.darkened(0.12), false, 4)
		draw_line(Vector2(-h + 5, -h + 5), Vector2(h - 5, h - 5), col.darkened(0.25), 4)


class Barrel extends RigidBody2D:
	var home: Transform2D
	var _spr: Sprite2D
	func _ready() -> void:
		add_to_group("prop_reset")
		add_to_group("solid")
		mass = 0.3
		collision_layer = 1
		collision_mask = 1 | 2
		# low friction: a spinning wheel otherwise "gears" the barrel backwards and jams
		var pm := PhysicsMaterial.new()
		pm.friction = 0.05
		pm.bounce = 0.2
		physics_material_override = pm
		var cs := CollisionShape2D.new()
		cs.shape = Props.circle(24)
		add_child(cs)
		_spr = PropArt.attach(self, "barrel")
		home = global_transform
	func reset_prop() -> void:
		PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, home)
		PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
		PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
	func _draw() -> void:
		if _spr:
			return
		draw_circle(Vector2.ZERO, 26, Props.OUT)
		draw_circle(Vector2.ZERO, 24, Color("2f8fff"))
		draw_arc(Vector2.ZERO, 16, 0, TAU, 20, Color("1d5fb0"), 4)
		draw_circle(Vector2.ZERO, 6, Color("1d5fb0"))


class Pumpkin extends RigidBody2D:
	var home: Transform2D
	var _spr: Sprite2D
	func _ready() -> void:
		add_to_group("prop_reset")
		add_to_group("solid")
		mass = 0.15
		collision_layer = 1
		collision_mask = 1 | 2
		var cs := CollisionShape2D.new()
		cs.shape = Props.circle(20)
		add_child(cs)
		_spr = PropArt.attach(self, "pumpkin")
		home = global_transform
		contact_monitor = true
		max_contacts_reported = 2
		body_entered.connect(_hit)
	var splat := false
	func _hit(b: Node) -> void:
		if splat or not b.has_meta("bike"):
			return
		splat = true
		Sfx.play("land", -2.0, 1.5)
		Sfx.vibrate(15)
		Fx.debris(get_parent(), global_position, Color("ff8a1a"), 14)
		var g := Props.game()
		if g: g.popup("SPLAT!", global_position + Vector2(0, -50), Color("ffb347"), 0.8)
		visible = false
		set_deferred("freeze", true)
		set_deferred("collision_layer", 0)
		set_deferred("collision_mask", 0)
	func reset_prop() -> void:
		splat = false
		visible = true
		freeze = false
		collision_layer = 1
		collision_mask = 1 | 2
		PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, home)
		PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
	func _draw() -> void:
		if _spr:
			return
		draw_circle(Vector2.ZERO, 22, Props.OUT)
		draw_circle(Vector2(-7, 0), 15, Color("ff8a1a"))
		draw_circle(Vector2(7, 0), 15, Color("ff8a1a"))
		draw_circle(Vector2.ZERO, 16, Color("ff9e3d"))
		draw_rect(Rect2(-3, -26, 6, 9), Color("3f7f3a"))
		draw_colored_polygon(PackedVector2Array([Vector2(-10, -6), Vector2(-4, -6), Vector2(-7, -1)]), Color("2a1600"))
		draw_colored_polygon(PackedVector2Array([Vector2(4, -6), Vector2(10, -6), Vector2(7, -1)]), Color("2a1600"))
		draw_arc(Vector2(0, 3), 8, 0.2, PI - 0.2, 8, Color("2a1600"), 3)


# =============================================================================
class Saw extends Node2D:
	var radius := 40.0
	var move := Vector2.ZERO
	var period := 2.0
	var _t := 0.0
	var spin: Node2D
	var _home := Vector2.ZERO
	var _spr: Sprite2D
	var shape := 0.45      # motion curve: < 1 hangs open (up) most of the cycle, > 1 stays down (a crusher)
	var fixed := false     # timing gate: no shift on respawn, the rider must wait for the gap
	func setup(r: float, mv: Vector2, per: float, phase := 0.0, shp := 0.45, fix := false) -> void:
		radius = r
		move = mv
		period = per
		shape = shp
		fixed = fix
		_t = phase * per   # saws in a row are staggered into a wave (see gen_levels.saw_row)
	## A respawn puts the rider back on the same ride to here. Shift the cycle so the next try
	## never meets this hazard at the exact spot of the last crash (that could repeat forever).
	func reset_prop() -> void:
		if not fixed:
			_t += period * 0.382   # golden ratio: retries sweep every timing, never just two
	## 0 = down (blocking), 1 = up (open); dt seconds from now
	func openness(dt := 0.0) -> float:
		return pow(0.5 - 0.5 * cos(TAU * (_t + dt) / period), shape)
	func _ready() -> void:
		add_to_group("prop_reset")
		add_to_group("saw")
		_home = position
		_spr = PropArt.attach(self, "saw", radius / 40.0)
		Props.hazard_area(self, Props.circle(radius * 0.86), Vector2.ZERO, "saw")
	func _physics_process(delta: float) -> void:
		_t += delta
		if move != Vector2.ZERO:
			# hang high, slam down: the blade drops fast and lifts slowly, so about 65% of every
			# cycle is open (round 4: a plain cosine gave ~47%, a coin flip for anyone on the gas)
			position = _home + move * openness()
		rotation += delta * 9.0
	func _draw() -> void:
		if _spr:
			return
		var pts := PackedVector2Array()
		var teeth := 14
		for i in teeth * 2:
			var a := TAU * i / (teeth * 2)
			var rr := radius if i % 2 == 0 else radius * 0.8
			pts.append(Vector2(cos(a + (0.12 if i % 2 == 0 else 0.0)), sin(a + (0.12 if i % 2 == 0 else 0.0))) * rr)
		draw_colored_polygon(pts, Color("aeb5c1"))
		pts.append(pts[0])
		draw_polyline(pts, Props.OUT, 3.0, true)
		# rust and grime on a few teeth
		for i in teeth:
			if i % 3 == 0:
				var a := TAU * (i * 2) / (teeth * 2) + 0.12
				draw_circle(Vector2(cos(a), sin(a)) * radius * 0.9, radius * 0.07, Color(0.55, 0.22, 0.12, 0.85))
		# brushed-metal radial gradient
		for k in 6:
			var f := 0.86 - k * 0.07
			draw_circle(Vector2.ZERO, radius * f, Color("8d95a3").lerp(Color("eef1f6"), k / 5.0))
		# motion-blur spin arcs
		for k in 3:
			var a0 := TAU * k / 3.0
			draw_arc(Vector2.ZERO, radius * 0.7, a0, a0 + 1.4, 12, Color(1, 1, 1, 0.45), 3.0, true)
			draw_arc(Vector2.ZERO, radius * 0.52, a0 + 0.6, a0 + 1.6, 10, Color(0.3, 0.33, 0.4, 0.4), 2.0, true)
		draw_circle(Vector2.ZERO, radius * 0.3, Props.OUT)
		draw_circle(Vector2.ZERO, radius * 0.25, Color("e8352e"))
		draw_circle(Vector2.ZERO, radius * 0.1, Props.OUT)
		for i in 3:
			var a := TAU * i / 3
			draw_line(Vector2(cos(a), sin(a)) * radius * 0.12, Vector2(cos(a), sin(a)) * radius * 0.24, Color("ffcc00"), 3)


class Wrecker extends Node2D:
	var rope := 220.0
	var amp := 50.0
	var period := 2.4
	var ball: Node2D
	var _t := 0.0
	var _spr: Sprite2D
	func setup(r: float, a: float, p: float) -> void:
		rope = r
		amp = deg_to_rad(a)
		period = p
	## A respawn puts the rider back on the same ride to here. Shift the cycle so the next try
	## never meets this hazard at the exact spot of the last crash (that could repeat forever).
	func reset_prop() -> void:
		_t += period * 0.382   # golden ratio: retries sweep every timing, never just two
	func _ready() -> void:
		add_to_group("prop_reset")
		ball = Node2D.new()
		add_child(ball)
		Props.hazard_area(ball, Props.circle(38), Vector2.ZERO, "ball")
		_spr = PropArt.attach(ball, "wreck_ball")
		if _spr:
			PropArt.attach(self, "wreck_beam")
		position.y -= rope + 120   # pivot above the ground
	func _physics_process(delta: float) -> void:
		_t += delta
		var th := amp * sin(TAU * _t / period)
		ball.position = Vector2(sin(th), cos(th)) * rope
		queue_redraw()
	func _draw() -> void:
		if not _spr:
			draw_rect(Rect2(-60, -14, 120, 14), Props.OUT)
			draw_rect(Rect2(-56, -12, 112, 10), Color("6b7280"))
		var b := ball.position if ball else Vector2(0, rope)
		var n := int(rope / 16)
		for i in n:
			var p := b * (float(i) / n)
			draw_circle(p, 5, Props.OUT)
			draw_circle(p, 3, Color("9aa3b2"))
		if _spr:
			return
		draw_circle(b, 42, Props.OUT)
		draw_circle(b, 39, Color("3a3f4b"))
		draw_circle(b + Vector2(-12, -12), 10, Color(1, 1, 1, 0.18))
		for a in [0.0, PI / 2, PI, PI * 1.5]:
			var d := Vector2(cos(a), sin(a))
			draw_colored_polygon(PackedVector2Array([b + d * 36 + d.orthogonal() * 8, b + d * 52, b + d * 36 - d.orthogonal() * 8]), Color("c9ced9"))


class Seesaw extends Node2D:
	var len := 360.0
	var plank: RigidBody2D
	var theme: Dictionary
	var home: Transform2D
	func setup(l: float, th: Dictionary) -> void:
		len = l
		theme = th
	func _ready() -> void:
		add_to_group("prop_reset")
		var pivot := StaticBody2D.new()
		pivot.position = Vector2(0, -36)
		var pcs := CollisionShape2D.new()
		pcs.shape = Props.circle(8)
		pivot.add_child(pcs)
		pivot.collision_layer = 0
		add_child(pivot)
		plank = RigidBody2D.new()
		plank.add_to_group("solid")
		plank.position = Vector2(0, -46)
		plank.mass = 1.2
		plank.collision_layer = 1
		plank.collision_mask = 1 | 2
		plank.rotation = deg_to_rad(-15)
		plank.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
		plank.center_of_mass = Vector2(-len * 0.22, 0)
		var pm := PhysicsMaterial.new()
		pm.friction = 1.0
		plank.physics_material_override = pm
		var cs := CollisionShape2D.new()
		# tapered ends so a wheel rolls up onto the plank instead of hitting its edge
		var cp := ConvexPolygonShape2D.new()
		cp.points = PlankArt.shape_pts(len)
		cs.shape = cp
		plank.add_child(cs)
		var art := PlankArt.new()
		art.len = len
		plank.add_child(art)
		add_child(plank)
		var j := PinJoint2D.new()
		j.position = Vector2(0, -46)
		add_child(j)
		j.node_a = j.get_path_to(pivot)
		j.node_b = j.get_path_to(plank)
		j.angular_limit_enabled = true
		j.angular_limit_lower = deg_to_rad(-20)
		j.angular_limit_upper = deg_to_rad(20)
		home = plank.global_transform
		z_index = -1
	func reset_prop() -> void:
		PhysicsServer2D.body_set_state(plank.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, home)
		PhysicsServer2D.body_set_state(plank.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
		PhysicsServer2D.body_set_state(plank.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([Vector2(-34, 0), Vector2(34, 0), Vector2(0, -52)]), Props.OUT)
		draw_colored_polygon(PackedVector2Array([Vector2(-28, -3), Vector2(28, -3), Vector2(0, -46)]), Color("6b7280"))

class PlankArt extends Node2D:
	var len := 360.0
	static func shape_pts(l: float) -> PackedVector2Array:
		var h := l * 0.5
		return PackedVector2Array([Vector2(-h, 9), Vector2(-h + 56, -9), Vector2(h - 56, -9), Vector2(h, 9)])
	func _draw() -> void:
		var pts := shape_pts(len)
		var outline := PackedVector2Array(pts)
		outline.append(pts[0])
		draw_colored_polygon(pts, Color("c98b4a"))
		draw_polyline(outline, Props.OUT, 4)
		for i in range(1, int(len / 60)):
			var x := -len * 0.5 + i * 60
			if absf(x) < len * 0.5 - 56:
				draw_line(Vector2(x, -9), Vector2(x, 9), Color("8f5f2f"), 2)
		draw_circle(Vector2.ZERO, 6, Props.OUT)
		draw_circle(Vector2.ZERO, 3, Color("ffd23f"))


class Boost extends Node2D:
	var dir := Vector2.RIGHT
	var _t := 0.0
	var _cool := 0.0
	var _spr: Sprite2D
	func _ready() -> void:
		_spr = PropArt.attach(self, "boost", 1.0, true)
		Props.trigger(self, Props.rect(120, 60), Vector2(0, -26), func(b, _bb):
			if _cool <= 0.0 and not b.is_crashed:
				_cool = 0.6
				b.boost(maxf(b._max_speed * 1.45, 1300.0), 1.4, dir)
				Sfx.play("boost", -4.0)
				Sfx.vibrate(30)
				var g := Props.game()
				if g:
					g.popup("BOOST!", b.center() + Vector2(0, -90), Color("00e0ff"))
					g.zoom_kick(0.16)
					g.shake(4.0))
	func _process(delta: float) -> void:
		_t += delta
		_cool -= delta
		queue_redraw()
	func _draw() -> void:
		if not _spr:
			draw_rect(Rect2(-62, -8, 124, 10), Props.OUT)
			draw_rect(Rect2(-60, -7, 120, 8), Color("1b2a44"))
		for i in 4:
			var ph := fmod(_t * 3.0 + i * 0.25, 1.0)
			var xx := -48 + i * 30
			var c := Color(0.0, 0.9, 1.0, 0.4 + 0.6 * (1.0 - ph))
			draw_polyline(PackedVector2Array([Vector2(xx, -6), Vector2(xx + 12, -3), Vector2(xx, 0)]), c, 4.0, true)


class Spring extends Node2D:
	var power := 1100.0
	var _squash := 0.0
	var _cool := 0.0
	var _spr: Sprite2D
	var _top: Sprite2D
	func _ready() -> void:
		_spr = PropArt.attach(self, "spring_base", 1.0, true)
		if _spr:
			_top = PropArt.attach(self, "spring_top")
		Props.trigger(self, Props.rect(80, 40), Vector2(0, -26), func(b, _bb):
			if _cool <= 0.0 and not b.is_crashed:
				_cool = 0.5
				var v: Vector2 = b.velocity()
				b.launch(Vector2(maxf(v.x, 380.0), -power))
				_squash = 1.0
				Sfx.play("spring", -2.0)
				Sfx.vibrate(25)
				var g := Props.game()
				if g: g.zoom_kick(0.12))
	func _process(delta: float) -> void:
		_squash = move_toward(_squash, 0.0, delta * 3.0)
		_cool -= delta
		queue_redraw()
	func _draw() -> void:
		var h := 26.0 + 18.0 * _squash
		if not _spr:
			draw_rect(Rect2(-38, -8, 76, 8), Props.OUT)
		var pts := PackedVector2Array()
		for i in 7:
			pts.append(Vector2(-18 if i % 2 == 0 else 18, -8 - h * i / 6.0))
		draw_polyline(pts, Props.OUT, 7, true)
		draw_polyline(pts, Color("c9ced9"), 4, true)
		if _top:
			_top.position = (_top.get_meta("base_pos") as Vector2) + Vector2(0, -h - 12)
			return
		var top := Rect2(-40, -8 - h - 10, 80, 12)
		Props.stripes(self, top, 10)


## Rides you in, swings up and fires you on an arc that lands at `target` (from its own
## position). The arc is worked out from the world's gravity, so it lands on the moon too.
class Cannon extends Node2D:
	var target := Vector2(900, 0)
	const PIVOT := Vector2(0, -36)
	const REST := -0.18
	var _aim := REST
	var _want := REST
	var _hold := -1.0
	var _bike: Bike
	var _cool := 0.0
	var _recoil := 0.0
	var _base: Sprite2D
	var _barrel: Sprite2D
	func _ready() -> void:
		z_index = 4   # in front of the bike, so it looks loaded into the barrel
		_barrel = PropArt.attach(self, "cannon_barrel")
		_base = PropArt.attach(self, "cannon_base")
		if _barrel:
			_barrel.position = PIVOT + (_barrel.get_meta("base_pos") as Vector2)
		Props.trigger(self, Props.rect(150, 120), Vector2(10, -60), func(b, _bb):
			if _hold < 0.0 and _cool <= 0.0 and not b.is_crashed:
				_bike = b
				_hold = 0.45
				b.frozen_input = true
				_want = _launch_velocity(b).angle()
				Sfx.play("metal", -8.0))
		add_to_group("prop_reset")
	func reset_prop() -> void:
		_hold = -1.0
		_cool = 0.0
		_want = REST
	func _launch_velocity(b: Bike) -> Vector2:
		var g: float = float(ProjectSettings.get_setting("physics/2d/default_gravity", 1500.0)) * b.gravity_scale
		var from: Vector2 = b.center() - global_position
		var d: Vector2 = target - from
		var vx := clampf(d.x / 1.05, 620.0, 1100.0)
		var t := d.x / vx
		return Vector2(vx, (d.y - 0.5 * g * t * t) / t)
	func _physics_process(delta: float) -> void:
		_cool -= delta
		_recoil = move_toward(_recoil, 0.0, delta * 3.0)
		if _hold >= 0.0:
			if not is_instance_valid(_bike) or _bike.chassis == null or _bike.is_crashed:
				_hold = -1.0
				return
			# keep the bike parked in the breech while the barrel swings up
			_bike.launch(Vector2.ZERO)
			_bike.chassis.angular_velocity = 0.0
			_hold -= delta
			if _hold < 0.0:
				var v := _launch_velocity(_bike)
				_bike.frozen_input = false
				_bike.launch(v)
				_cool = 1.0
				_recoil = 1.0
				var muzzle := global_position + PIVOT + Vector2.from_angle(_aim) * 110.0
				var g := Props.game()
				if g:
					Fx.flip(g.fx_layer, muzzle, "boom", 0.6, 22.0)
					Fx.dust(g.fx_layer, muzzle, Color(0.85, 0.85, 0.85, 0.8), 14, Vector2.from_angle(_aim), 300.0)
					g.shake(6.0)
					g.zoom_kick(0.12)
				Sfx.play("boom", -4.0)
				Sfx.vibrate(40)
				_want = REST
	func _process(delta: float) -> void:
		_aim = lerp_angle(_aim, _want, 1.0 - exp(-delta * 9.0))
		if _barrel:
			_barrel.rotation = _aim
			_barrel.position = PIVOT + ((_barrel.get_meta("base_pos") as Vector2) - Vector2(_recoil * 14.0, 0)).rotated(_aim)
		queue_redraw()
	func _draw() -> void:
		if _barrel:
			return
		draw_set_transform(PIVOT, _aim, Vector2.ONE)
		draw_rect(Rect2(-26 - _recoil * 14.0, -22, 130, 44), Props.OUT)
		draw_rect(Rect2(-22 - _recoil * 14.0, -18, 122, 36), Color("3a3f4b"))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		draw_colored_polygon(PackedVector2Array([Vector2(-46, 0), Vector2(40, 0), Vector2(30, -26), Vector2(6, -40), Vector2(-14, -40), Vector2(-38, -22)]), Color("a0612f"))
		for x in [-24, 22]:
			draw_circle(Vector2(x, -12), 15, Props.OUT)
			draw_circle(Vector2(x, -12), 12, Color("7a4a24"))


## Floor switch: ride over it and the gate `gate_dx` further on lifts out of the way.
class Switch extends Node2D:
	var gate_dx := 400.0
	var pressed := false
	var _cap: Sprite2D
	var _gate: Gate
	func _ready() -> void:
		# cap first, then the base over its lower half: the dome pops up out of the plate
		_cap = PropArt.attach(self, "switch_cap")
		PropArt.attach(self, "switch_base")
		_gate = Gate.new()
		_gate.position = Vector2(gate_dx, 0)
		_gate.sw = self
		add_child(_gate)
		Props.trigger(self, Props.rect(110, 90), Vector2(0, -40), func(b, _bb):
			if not pressed and not b.is_crashed:
				press())
		add_to_group("prop_reset")
	func press() -> void:
		pressed = true
		_gate.open()
		Sfx.play("tap", -2.0)
		Sfx.vibrate(15)
		queue_redraw()
	func reset_prop() -> void:
		# the gate stays open after a respawn: no need to ride the switch twice
		pass
	func _draw() -> void:
		var h := 2.0 if pressed else 9.0
		if _cap:
			_cap.position = Vector2(0, -8 - h * 0.6)
			_cap.scale = (_cap.get_meta("base_scale") as Vector2) * Vector2(1.0, 0.6 if pressed else 1.0)
		else:
			draw_rect(Rect2(-34, -8, 68, 10), Props.OUT)
			draw_circle(Vector2(0, -8 - h * 0.5), 18, Props.OUT)
			draw_circle(Vector2(0, -8 - h * 0.5), 15, Color("ff3b3b"))
		# arrow pointing at the gate so kids get the link
		var col := Color("39c36b") if pressed else Color("ffcc00")
		for k in 3:
			var x := 50.0 + k * 22.0
			draw_colored_polygon(PackedVector2Array([Vector2(x, -12), Vector2(x + 12, -6), Vector2(x, 0)]), Color(col, 0.85))


class Gate extends StaticBody2D:
	var sw: Switch
	var _open_k := 0.0
	var _opening := false
	var _stuck := 0.0
	var _cs: CollisionShape2D
	var _spr: Sprite2D
	var _lamp := Color("ff3b3b")
	func _ready() -> void:
		collision_layer = 1
		_cs = CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(30, 230)
		_cs.shape = r
		_cs.position = Vector2(0, -115)
		add_child(_cs)
		_spr = PropArt.attach(self, "gate")
	func open() -> void:
		if _opening:
			return
		_opening = true
		_lamp = Color("39c36b")
		_cs.set_deferred("disabled", true)
	func _physics_process(delta: float) -> void:
		if _opening:
			return
		# never a soft-lock: if someone missed the switch and sits against the gate, let them through
		var g := Props.game()
		if g and g.bike and g.bike.chassis and not g.bike.is_crashed:
			var d: Vector2 = g.bike.center() - global_position
			if absf(d.x) < 130.0 and absf(d.y + 60.0) < 160.0 and g.bike.velocity().length() < 60.0:
				_stuck += delta
				if _stuck > 2.0:
					open()
			else:
				_stuck = 0.0
	func _process(delta: float) -> void:
		if _opening and _open_k < 1.0:
			_open_k = minf(1.0, _open_k + delta * 2.6)
			queue_redraw()
	func _draw() -> void:
		var lift := -235.0 * (1.0 - pow(1.0 - _open_k, 3.0))
		if _spr:
			_spr.position = (_spr.get_meta("base_pos") as Vector2) + Vector2(0, lift)
		else:
			draw_rect(Rect2(-15, -230 + lift, 30, 230), Props.OUT)
			draw_rect(Rect2(-12, -227 + lift, 24, 224), Color("5a6272"))
		# post and lamp beside the gate
		draw_rect(Rect2(-26, -250, 52, 14), Props.OUT)
		draw_circle(Vector2(0, -258), 10, Props.OUT)
		draw_circle(Vector2(0, -258), 7, _lamp)


## Nitro refill can: one full charge.
class NitroCan extends Node2D:
	var taken := false
	var _t := 0.0
	var _spr: Sprite2D
	func _ready() -> void:
		_spr = PropArt.attach(self, "nitro_can")
		Props.trigger(self, Props.circle(40), Vector2.ZERO, func(_b, _bb):
			if not taken:
				taken = true
				var g := Props.game()
				if g:
					g.nitro_add(Game.NITRO_COST)
					g.popup("+NITRO", global_position + Vector2(0, -50), UI.ORANGE, 0.8)
				Sfx.play("powerup", -3.0)
				var tw := create_tween()
				tw.tween_property(self, "scale", Vector2(1.6, 1.6), 0.18)
				tw.parallel().tween_property(self, "modulate:a", 0.0, 0.18)
				tw.tween_callback(func(): visible = false))
		add_to_group("prop_reset")
	func reset_prop() -> void:
		pass
	func _process(delta: float) -> void:
		_t += delta
		if _spr:
			_spr.position = (_spr.get_meta("base_pos") as Vector2) + Vector2(0, sin(_t * 3.0) * 5.0)
			_spr.rotation = sin(_t * 2.0) * 0.12
		else:
			queue_redraw()
	func _draw() -> void:
		if _spr:
			return
		var o := Vector2(0, sin(_t * 3.0) * 5.0)
		draw_rect(Rect2(o + Vector2(-15, -22), Vector2(30, 42)), Props.OUT)
		draw_rect(Rect2(o + Vector2(-12, -19), Vector2(24, 36)), Color("ff5a1f"))


class BreakWall extends Node2D:
	var h := 150.0
	var body: StaticBody2D
	var broken := false
	func setup(height: float) -> void:
		h = height
	func _ready() -> void:
		add_to_group("prop_reset")
		body = StaticBody2D.new()
		body.add_to_group("solid")
		var cs := CollisionShape2D.new()
		cs.shape = Props.rect(28, h)
		cs.position = Vector2(0, -h * 0.5)
		body.add_child(cs)
		add_child(body)
		Props.trigger(self, Props.rect(70, h), Vector2(-50, -h * 0.5), func(b, _bb):
			if not broken and b.velocity().length() > 420.0:
				smash(b))
	func smash(_b) -> void:
		broken = true
		body.set_deferred("collision_layer", 0)
		visible = true
		var g := Props.game()
		if g:
			Fx.debris(g.fx_layer, global_position + Vector2(0, -h * 0.5), Color("c98b4a"), 14)
			Fx.dust(g.fx_layer, global_position + Vector2(0, -h * 0.3), Color(0.8, 0.7, 0.6, 0.7), 12)
			g.shake(8.0)
			g.popup("SMASH!", global_position + Vector2(0, -h - 20), Color("ffb000"))
		Sfx.play("wood", 0.0)
		Sfx.vibrate(40)
		queue_redraw()
	func reset_prop() -> void:
		broken = false
		body.collision_layer = 1
		queue_redraw()
	func _draw() -> void:
		if broken:
			draw_rect(Rect2(-14, -16, 28, 16), Color("8f5f2f"))
			return
		var r := Rect2(-14, -h, 28, h)
		draw_rect(r.grow(2), Props.OUT)
		draw_rect(r, Color("c98b4a"))
		var y := -h
		while y < 0:
			draw_line(Vector2(-14, y), Vector2(14, y), Color("8f5f2f"), 3)
			y += 24
		draw_line(Vector2(-6, -h), Vector2(-6, 0), Color("8f5f2f"), 2)


class Spikes extends Node2D:
	var len := 120.0
	var _rendered := false
	func setup(l: float) -> void:
		len = l
	func _ready() -> void:
		Props.hazard_area(self, Props.rect(len - 10, 18), Vector2(len * 0.5, -10), "spikes")
		if PropArt.on("spike"):
			_rendered = true
			var n := int(len / 20)
			for i in n:
				var x0 := i * len / n
				var k := (len / n) / 20.0
				var sp := PropArt.attach(self, "spike")
				sp.scale.x *= k
				sp.position.x = x0 + sp.position.x * k
	func _draw() -> void:
		var n := 0 if _rendered else int(len / 20)
		for i in n:
			var x0 := i * len / n
			var x1 := (i + 1) * len / n
			var tri := PackedVector2Array([Vector2(x0, 0), Vector2((x0 + x1) * 0.5, -26), Vector2(x1, 0)])
			draw_colored_polygon(tri, Color("c9ced9"))
			tri.append(tri[0])
			draw_polyline(tri, Props.OUT, 2.0, true)
		Props.stripes(self, Rect2(0, -4, len, 10), 8)


class Belt extends Node2D:
	var len := 300.0
	var spd := 300.0
	var _t := 0.0
	func setup(l: float, s: float) -> void:
		len = l
		spd = s
	func _ready() -> void:
		var sb := StaticBody2D.new()
		sb.add_to_group("solid")
		sb.constant_linear_velocity = Vector2(spd, 0)
		sb.collision_layer = 1
		# flush with the ground, bevelled ends: wheels roll straight onto it
		var cs := CollisionShape2D.new()
		var cp := ConvexPolygonShape2D.new()
		cp.points = PackedVector2Array([Vector2(0, 1), Vector2(24, -3), Vector2(len - 24, -3), Vector2(len, 1), Vector2(len, 24), Vector2(0, 24)])
		cs.shape = cp
		sb.add_child(cs)
		add_child(sb)
	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
	func _draw() -> void:
		var r := Rect2(0, -4, len, 22)
		draw_rect(r.grow(2), Props.OUT)
		draw_rect(r, Color("2b2d3a"))
		var step := 34.0
		var off := fmod(_t * spd, step)
		var xx := -step + off
		while xx < len:
			if xx > 0 and xx < len - 14:
				var c := Color("ffcc00") if spd > 0 else Color("ff4d6d")
				var s := signf(spd)
				draw_polyline(PackedVector2Array([Vector2(xx, 1), Vector2(xx + 7 * s, 7), Vector2(xx, 13)]), c, 3.0, true)
			xx += step
		draw_circle(Vector2(10, 7), 8, Color("6b7280"))
		draw_circle(Vector2(len - 10, 7), 8, Color("6b7280"))


class Icicle extends Node2D:
	var height := 260.0
	var theme: Dictionary
	var falling := false
	var drop: Node2D
	var _v := 0.0
	var _spr: Sprite2D
	func setup(h: float, th: Dictionary) -> void:
		height = h
		theme = th
	func _ready() -> void:
		add_to_group("prop_reset")
		drop = Node2D.new()
		add_child(drop)
		Props.hazard_area(drop, Props.rect(16, 50), Vector2(0, -height + 40), "icicle")
		_spr = PropArt.attach(drop, "icicle", 1.0, false, Vector2(0, -height - 28))
	func _physics_process(delta: float) -> void:
		var g := Props.game()
		if not falling and g and g.bike and g.bike.chassis:
			var dx: float = global_position.x - g.bike.center().x
			if dx < 140.0 and dx > -40.0:
				falling = true
				Sfx.play("snow", 0.0, 1.4)
		if falling and drop.position.y < height + 40:
			_v += 2200.0 * delta
			drop.position.y += _v * delta
			queue_redraw()
	func reset_prop() -> void:
		falling = false
		_v = 0.0
		drop.position = Vector2.ZERO
		queue_redraw()
	func _draw() -> void:
		# overhead ledge
		var ly := -height - 30
		draw_rect(Rect2(-70, ly - 30, 140, 34), Props.OUT)
		draw_rect(Rect2(-68, ly - 28, 136, 30), theme.get("g_body", Color.SKY_BLUE))
		draw_rect(Rect2(-68, ly - 28, 136, 8), Color.WHITE)
		for sx in [-44.0, 40.0]:
			draw_colored_polygon(PackedVector2Array([Vector2(sx - 8, ly + 2), Vector2(sx + 8, ly + 2), Vector2(sx, ly + 26)]), Color("dff3ff"))
		if _spr:
			return
		var y0 := ly + 2 + (drop.position.y if drop else 0.0)
		var tri := PackedVector2Array([Vector2(-12, y0), Vector2(12, y0), Vector2(0, y0 + 64)])
		draw_colored_polygon(tri, Color("bfe8ff"))
		tri.append(tri[0])
		draw_polyline(tri, Color("4a7fb0"), 2.5, true)


class Snowball extends RigidBody2D:
	var r := 46.0
	var _spr: Sprite2D
	var home: Transform2D
	var released := false
	func setup(radius: float) -> void:
		r = radius
	func _ready() -> void:
		add_to_group("prop_reset")
		_spr = PropArt.attach(self, "snowball", r / 46.0)
		add_to_group("solid")
		mass = 2.0
		collision_layer = 1
		collision_mask = 1 | 2
		freeze = true
		freeze_mode = RigidBody2D.FREEZE_MODE_KINEMATIC
		var cs := CollisionShape2D.new()
		cs.shape = Props.circle(r)
		add_child(cs)
		home = global_transform
		contact_monitor = true
		max_contacts_reported = 2
		body_entered.connect(_hit)
	var burst := false
	func _hit(b: Node) -> void:
		if burst or not b.has_meta("bike"):
			return
		burst = true
		var bike = b.get_meta("bike")
		Sfx.play("snow", 2.0, 0.8)
		Sfx.vibrate(30)
		Fx.dust(get_parent(), global_position, Color("f4fbff"), 30, Vector2.UP, 260.0)
		var g := Props.game()
		if g: g.popup("POOF!", global_position + Vector2(0, -r - 30), Color("cfe6ff"), 0.9)
		# soft hit: bleed some speed
		for body in [bike.chassis, bike.rear, bike.front]:
			body.linear_velocity *= 0.6
		visible = false
		set_deferred("freeze", true)
		set_deferred("collision_layer", 0)
		set_deferred("collision_mask", 0)
	func _physics_process(_d: float) -> void:
		var g := Props.game()
		if not released and g and g.bike and g.bike.chassis:
			if global_position.x - g.bike.center().x < 700.0:
				released = true
				freeze = false
				apply_central_impulse(Vector2(-260, 0) * mass)
	func reset_prop() -> void:
		released = false
		burst = false
		visible = true
		collision_layer = 1
		collision_mask = 1 | 2
		freeze = true
		PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, home)
		PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
		PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
	func _draw() -> void:
		if _spr:
			return
		draw_circle(Vector2.ZERO, r + 2, Color("4a7fb0"))
		draw_circle(Vector2.ZERO, r, Color("f4fbff"))
		draw_circle(Vector2(-r * 0.3, -r * 0.3), r * 0.3, Color.WHITE)
		draw_arc(Vector2.ZERO, r * 0.7, 0.5, 2.0, 8, Color("cfe6ff"), 4)


class Ghost extends Node2D:
	var amp := 80.0
	var period := 2.0
	var _t := 0.0
	var _home := Vector2.ZERO
	func setup(a: float, p: float) -> void:
		amp = a
		period = p
	## A respawn puts the rider back on the same ride to here. Shift the cycle so the next try
	## never meets this hazard at the exact spot of the last crash (that could repeat forever).
	func reset_prop() -> void:
		_t += period * 0.382   # golden ratio: retries sweep every timing, never just two
	# a ghost is a timing gate too: the QA pro bot reads it like a crusher saw (BotDriver)
	var fixed := true
	var move := Vector2(0, 1)
	## 1 = floating at the top of its bob (safe to ride under), 0 = at the bottom; dt s from now
	func openness(dt := 0.0) -> float:
		return 0.5 - 0.5 * sin(TAU * (_t + dt) / period)
	func _ready() -> void:
		add_to_group("prop_reset")
		add_to_group("saw")
		_home = position
		Props.hazard_area(self, Props.circle(26), Vector2.ZERO, "ghost")
		z_index = 4
	func _physics_process(delta: float) -> void:
		_t += delta
		position = _home + Vector2(sin(_t * 1.3) * 16.0, sin(TAU * _t / period) * amp)
		queue_redraw()
	func _draw() -> void:
		var pts := PackedVector2Array()
		for i in 13:
			var a := PI + PI * i / 12.0
			pts.append(Vector2(cos(a), sin(a)) * 28)
		for i in 7:
			var xx := 28.0 - i * (56.0 / 6.0)
			pts.append(Vector2(xx, 24 + (8 if i % 2 == 0 else 0) + sin(_t * 8 + i) * 3))
		draw_colored_polygon(pts, Color(0.95, 0.97, 1.0, 0.92))
		pts.append(pts[0])
		draw_polyline(pts, Color(0.4, 0.3, 0.6), 2.5, true)
		draw_circle(Vector2(-9, -4), 5, Color("1c1230"))
		draw_circle(Vector2(9, -4), 5, Color("1c1230"))
		draw_circle(Vector2(0, 9), 4, Color("1c1230"))


class Coin extends Node2D:
	var id := ""
	var taken := false
	var _t := 0.0
	var _spr: Sprite2D
	func _ready() -> void:
		add_to_group("cull")
		var g := Props.game()
		if g and g.is_coin_banked(id):
			modulate.a = 0.35   # already banked on a previous run: still collectable for fun
		Props.trigger(self, Props.circle(30), Vector2.ZERO, func(_b, _bb):
			if not taken:
				taken = true
				var gg := Props.game()
				if gg: gg.collect_coin(id, global_position)
				var tw := create_tween()
				tw.tween_property(self, "position:y", position.y - 40, 0.25)
				tw.parallel().tween_property(self, "modulate:a", 0.0, 0.25)
				tw.tween_callback(func(): visible = false))
		_t = randf() * 3.0
		_spr = PropArt.attach(self, "coin")
	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
	## coin magnet: coins close to the bike fly to it, so a near miss still counts
	const MAGNET := 160.0
	func _physics_process(delta: float) -> void:
		if taken:
			return
		var g := Props.game()
		if g == null or g.bike == null or g.bike.chassis == null or g.bike.is_crashed:
			return
		var to: Vector2 = g.bike.center() + Vector2(0, -24) - global_position
		if to.length() < MAGNET:
			global_position += to.normalized() * minf(to.length(), (500.0 + (MAGNET - to.length()) * 12.0) * delta)
	func _draw() -> void:
		var sx := absf(cos(_t * 3.0))
		var w := 15.0 * maxf(sx, 0.15)
		if _spr:
			var k := maxf(sx, 0.15)
			_spr.scale.x = (_spr.get_meta("base_scale") as Vector2).x * k
			_spr.position.x = (_spr.get_meta("base_pos") as Vector2).x * k
			if w > 12:
				draw_circle(Vector2(-6, -7), 2.2, Color(1, 1, 1, 0.85))
			return
		draw_set_transform(Vector2.ZERO, 0, Vector2(maxf(sx, 0.15), 1))
		draw_circle(Vector2.ZERO, 17, Props.OUT)
		draw_circle(Vector2.ZERO, 15, Color("ffc107"))
		draw_circle(Vector2.ZERO, 10, Color("ffdf5e"))
		draw_rect(Rect2(-2.5, -6, 5, 12), Color("e0a000"))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		if w > 12:
			draw_circle(Vector2(-6, -7), 2.5, Color(1, 1, 1, 0.8))


class Sign extends Node2D:
	var text := "!"
	var _spr: Sprite2D
	func _ready() -> void:
		z_index = -1
		_spr = PropArt.attach(self, "sign", 1.0, true)
	func _draw() -> void:
		if not _spr:
			draw_rect(Rect2(-4, -80, 8, 80), Props.OUT)
			draw_rect(Rect2(-2, -80, 4, 80), Color("8f5f2f"))
			var r := Rect2(-34, -110, 68, 44)
			draw_rect(r.grow(3), Props.OUT)
			draw_rect(r, Color("ffd23f"))
		if text == ">":
			draw_colored_polygon(PackedVector2Array([Vector2(-18, -98), Vector2(4, -98), Vector2(4, -106), Vector2(22, -88), Vector2(4, -70), Vector2(4, -78), Vector2(-18, -78)]), Props.OUT)
		else:
			draw_string(ThemeDB.fallback_font, Vector2(-34, -79), text, HORIZONTAL_ALIGNMENT_CENTER, 68, 26, Props.OUT)


class Hint extends Node2D:
	## Wordless tutorial bubble: shows which button to press.
	var kind := "gas"
	var _t := 0.0
	func _ready() -> void:
		z_index = 5
	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
	func _draw() -> void:
		var bob := sin(_t * 4.0) * 6.0
		var c := Vector2(0, -170 + bob)
		draw_circle(c, 46, Props.OUT)
		draw_circle(c, 43, Color(1, 1, 1, 0.95))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-10, 40), c + Vector2(10, 40), c + Vector2(0, 62)]), Color.WHITE)
		var col := Color("39c36b")
		match kind:
			"gas":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-14, -20), c + Vector2(20, 0), c + Vector2(-14, 20)]), col)
			"brake":
				draw_colored_polygon(PackedVector2Array([c + Vector2(14, -20), c + Vector2(-20, 0), c + Vector2(14, 20)]), Color("ff4d6d"))
			"back", "flip":
				draw_arc(c, 22, PI * 0.1, PI * 1.6, 16, Color("2f8fff"), 7, true)
				var tip := c + Vector2(cos(PI * 0.1), sin(PI * 0.1)) * 22
				draw_colored_polygon(PackedVector2Array([tip + Vector2(-10, -4), tip + Vector2(10, -4), tip + Vector2(0, -16)]), Color("2f8fff"))
				if kind == "flip":
					draw_string(ThemeDB.fallback_font, c + Vector2(-30, 38), "FLIP!", HORIZONTAL_ALIGNMENT_CENTER, 60, 16, Props.OUT)
			"fwd":
				draw_arc(c, 22, PI * 1.4, PI * 2.9, 16, Color("ff8a1a"), 7, true)
				var tip2 := c + Vector2(cos(PI * 2.9), sin(PI * 2.9)) * 22
				draw_colored_polygon(PackedVector2Array([tip2 + Vector2(-10, -4), tip2 + Vector2(10, -4), tip2 + Vector2(0, -16)]), Color("ff8a1a"))



# =============================================================================
## Wall torch with a flickering flame and warm glow (pure decoration).
class Torch extends Node2D:
	var _t := randf() * 10.0
	var _spr: Sprite2D
	func _ready() -> void:
		z_index = -2
		_spr = PropArt.attach(self, "torch", 1.0, true)
	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
	func _draw() -> void:
		var top := Vector2(0, -150)
		var glow := 0.85 + 0.15 * sin(_t * 11.0) * sin(_t * 7.3)
		draw_circle(top + Vector2(0, -14), 70 * glow, Color(1.0, 0.6, 0.2, 0.10))
		draw_circle(top + Vector2(0, -14), 40 * glow, Color(1.0, 0.7, 0.3, 0.16))
		if not _spr:
			draw_line(Vector2(0, 0), top + Vector2(0, 6), Props.OUT, 9)
			draw_line(Vector2(0, 0), top + Vector2(0, 6), Color("6b4a2b"), 5)
			draw_rect(Rect2(top + Vector2(-9, -2), Vector2(18, 12)), Props.OUT)
			draw_rect(Rect2(top + Vector2(-7, 0), Vector2(14, 8)), Color("8a8f9c"))
		var h := 30.0 + 6.0 * sin(_t * 13.0)
		var sway := 3.0 * sin(_t * 5.0)
		draw_colored_polygon(PackedVector2Array([top + Vector2(-9, 0), top + Vector2(sway, -h), top + Vector2(9, 0)]), Color("ff7a1a"))
		draw_colored_polygon(PackedVector2Array([top + Vector2(-5, 0), top + Vector2(sway * 0.6, -h * 0.62), top + Vector2(5, 0)]), Color("ffd23f"))


## Giant slowly turning stone wheel; its top bridges a gap and carries the bike forward.
class StoneWheel extends AnimatableBody2D:
	var r := 170.0
	var theme: Dictionary
	var spin := 0.35
	var _spr: Sprite2D
	func setup(radius: float, th: Dictionary) -> void:
		r = radius
		theme = th
	func _ready() -> void:
		add_to_group("solid")
		collision_layer = 1
		sync_to_physics = false
		var cs := CollisionShape2D.new()
		cs.shape = Props.circle(r)
		add_child(cs)
		_spr = PropArt.attach(self, "stonewheel", r / 170.0)
		var pm := PhysicsMaterial.new()
		pm.friction = 1.0
		physics_material_override = pm
		constant_angular_velocity = spin
		z_index = -1
	func _physics_process(delta: float) -> void:
		rotation += spin * delta
	func _draw() -> void:
		if _spr:
			return
		var stone := Color("8a8f9c")
		draw_circle(Vector2.ZERO, r + 4, Props.OUT)
		draw_circle(Vector2.ZERO, r, stone)
		draw_circle(Vector2.ZERO, r * 0.82, stone.darkened(0.12))
		for i in 10:
			var a := TAU * i / 10.0
			draw_line(Vector2(cos(a), sin(a)) * r * 0.82, Vector2(cos(a), sin(a)) * r, Props.OUT, 3)
		for i in 6:
			var a2 := TAU * i / 6.0 + 0.3
			var p := Vector2(cos(a2), sin(a2)) * r * 0.5
			draw_circle(p, r * 0.13, stone.darkened(0.25))
		draw_circle(Vector2.ZERO, r * 0.16, Props.OUT)
		draw_circle(Vector2.ZERO, r * 0.11, Color("c9a227"))


## Wooden bridge that collapses plank by plank behind the bike, dropping boulders.
class Bridge extends Node2D:
	var len := 360.0
	var theme: Dictionary
	var planks: Array = []
	var homes: Array = []
	var rocks: Array = []
	var triggered := false
	func setup(l: float, th: Dictionary) -> void:
		len = l
		theme = th
	func _ready() -> void:
		add_to_group("prop_reset")
		var n := int(len / 45.0)
		var w := len / n
		for i in n:
			var pl := RigidBody2D.new()
			pl.add_to_group("solid")
			pl.collision_layer = 1
			pl.collision_mask = 1
			pl.freeze = true
			pl.freeze_mode = RigidBody2D.FREEZE_MODE_KINEMATIC
			pl.mass = 0.3
			pl.position = Vector2(w * (i + 0.5), 8)
			var cs := CollisionShape2D.new()
			cs.shape = Props.rect(w - 2, 16)
			pl.add_child(cs)
			var art := PlankBit.new()
			art.w = w - 2
			pl.add_child(art)
			add_child(pl)
			planks.append(pl)
			homes.append(pl.transform)
		Props.trigger(self, Props.rect(len, 60), Vector2(len * 0.5, -30), func(_b, _bb): _collapse())
	func _collapse() -> void:
		if triggered:
			return
		triggered = true
		Sfx.play("wood", -6.0, 0.8)
		for i in planks.size():
			var pl: RigidBody2D = planks[i]
			# delays live on the plank itself: a respawn that rebuilds the bridge frees the plank and
			# its pending delay with it (a scene-tree timer would fire into a freed plank)
			var tw := pl.create_tween()
			tw.tween_interval(0.3 + i * 0.1)
			tw.tween_callback(func():
				if triggered:
					pl.freeze = false
					pl.apply_torque_impulse(randf_range(-300, 300)))
		for k in 4:
			var rk := RigidBody2D.new()
			rk.collision_layer = 0
			rk.collision_mask = 0
			rk.mass = 0.5
			rk.position = Vector2(len * (0.2 + 0.2 * k), -420 - k * 40)
			rk.add_child(RockBit.new())
			add_child(rk)
			rocks.append(rk)
			var rt := rk.create_tween()
			rt.tween_interval(0.5 + 0.12 * k)
			rt.tween_callback(Sfx.play.bind("rock", -10.0))
	func reset_prop() -> void:
		triggered = false
		for i in planks.size():
			var pl: RigidBody2D = planks[i]
			pl.freeze = true
			PhysicsServer2D.body_set_state(pl.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, global_transform * homes[i])
			PhysicsServer2D.body_set_state(pl.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
			PhysicsServer2D.body_set_state(pl.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
		for rk in rocks:
			if is_instance_valid(rk):
				rk.queue_free()
		rocks.clear()
	func _draw() -> void:
		# rope rails
		draw_line(Vector2(0, -50), Vector2(len, -50), Color("6b4a2b"), 4)
		draw_line(Vector2(0, -52), Vector2(0, 10), Props.OUT, 8)
		draw_line(Vector2(len, -52), Vector2(len, 10), Props.OUT, 8)

class PlankBit extends Node2D:
	var w := 40.0
	func _draw() -> void:
		draw_rect(Rect2(-w * 0.5 - 2, -10, w + 4, 20), Props.OUT)
		draw_rect(Rect2(-w * 0.5, -8, w, 16), Color("b07a45"))
		draw_line(Vector2(-w * 0.5 + 4, -2), Vector2(w * 0.5 - 4, -2), Color("8a5a2b"), 2)

class RockBit extends Node2D:
	func _draw() -> void:
		draw_circle(Vector2.ZERO, 26, Props.OUT)
		draw_circle(Vector2.ZERO, 23, Color("8a7a66"))
		draw_circle(Vector2(-7, -7), 8, Color("a8987f"))


## Rock ceiling over a stretch of track: a cave you ride through.
class Cave extends Node2D:
	var theme: Dictionary
	func setup(lb: LevelBuilder, x0: float, l: float, clear: float, th: Dictionary) -> void:
		theme = th
		z_index = 2
		var top := PackedVector2Array()
		var x := x0
		while x <= x0 + l:
			var gy := lb.ground_y_near(x)
			var wob := 18.0 * sin(x * 0.013) + 10.0 * sin(x * 0.041)
			# the ceiling arches up into a rounded mouth at both ends instead of stopping in a wall
			var e := clampf(minf(x - x0, x0 + l - x) / 240.0, 0.0, 1.0)
			var rise := (1.0 - e * e * (3.0 - 2.0 * e)) * 160.0
			top.append(Vector2(x, gy - clear + wob - rise))
			x += 40.0
		# dark rock wall behind the track so it reads as a tunnel
		var back := PackedVector2Array(top)
		for i in range(top.size() - 1, -1, -1):
			back.append(Vector2(top[i].x, lb.ground_y_near(top[i].x) + 30.0))
		var bw := Polygon2D.new()
		bw.polygon = back
		bw.color = Color.WHITE
		# fade the darkness in over the mouth instead of a hard vertical edge
		var dark := (theme.g_body as Color).darkened(0.62)
		var vc := PackedColorArray()
		for q in back:
			var e2 := clampf(minf(q.x - x0, x0 + l - q.x) / 260.0, 0.0, 1.0)
			vc.append(Color(dark, e2 * e2 * (3.0 - 2.0 * e2)))
		bw.vertex_colors = vc
		bw.z_as_relative = false
		bw.z_index = -4
		add_child(bw)
		# hillside over the mouths: the rock slopes away up and out instead of a sheer cut
		var outline := PackedVector2Array()
		var t0 := top[0]
		var t1 := top[-1]
		for k in [[-330.0, -1500.0], [-250.0, -560.0], [-150.0, -240.0], [-60.0, -70.0]]:
			outline.append(t0 + Vector2(k[0], k[1]))
		outline.append_array(top)
		for k in [[60.0, -70.0], [150.0, -240.0], [250.0, -560.0], [330.0, -1500.0]]:
			outline.append(t1 + Vector2(k[0], k[1]))
		var poly := PackedVector2Array(outline)
		poly.append(Vector2(t1.x + 330.0, t1.y - 1700))
		poly.append(Vector2(t0.x - 330.0, t0.y - 1700))
		var fill := Polygon2D.new()
		fill.polygon = poly
		fill.color = (theme.g_body as Color).darkened(0.25)
		add_child(fill)
		var edge := Line2D.new()
		edge.points = outline
		edge.width = 18
		edge.default_color = (theme.g_edge as Color).darkened(0.1)
		edge.joint_mode = Line2D.LINE_JOINT_ROUND
		add_child(edge)
		# stalactites
		for i in range(1, top.size() - 1, 3):
			var p := top[i]
			var st := Polygon2D.new()
			st.polygon = PackedVector2Array([p + Vector2(-12, -4), p + Vector2(12, -4), p + Vector2(0, 26 + (i % 4) * 8)])
			st.color = (theme.g_body as Color).darkened(0.35)
			add_child(st)
		var sb := StaticBody2D.new()
		sb.add_to_group("solid")
		sb.collision_layer = 1
		for i in range(top.size() - 1):
			var cs := CollisionShape2D.new()
			var cp := ConvexPolygonShape2D.new()
			cp.points = PackedVector2Array([top[i], top[i + 1], top[i + 1] + Vector2(0, -60), top[i] + Vector2(0, -60)])
			cs.shape = cp
			sb.add_child(cs)
		add_child(sb)
