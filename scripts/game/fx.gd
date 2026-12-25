extends RefCounted
class_name Fx
## One-shot particle effects (CPUParticles2D so they run on every renderer).

static var quality := 1

static func _base(parent: Node, pos: Vector2, amount: int, life: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = maxi(2, int(amount * (0.5 if quality == 0 else 1.0)))
	p.lifetime = life
	p.position = pos
	p.local_coords = false
	parent.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p

## Rendered particle texture (white, tinted by the colour ramp). k is how much
## of the old square size the shape should span; does nothing in classic art.
static func _skin(p: CPUParticles2D, kind: String, k := 1.8) -> void:
	if not ArtFactory.rendered_on():
		return
	var t := ArtFactory.texture("fx." + kind)
	if t == null:
		return
	p.texture = t
	var f := k / float(t.get_width())
	p.scale_amount_min *= f
	p.scale_amount_max *= f

## Rendered flipbook (tools/blender/tt_flip.py) played once at pos; frames are drawn at the
## effect's game size times `size`. Returns false when there is no rendered art (classic mode).
static func flip(parent: Node, pos: Vector2, name: String, size := 1.0, fps := 18.0, tint := Color.WHITE, z := 5) -> bool:
	if not ArtFactory.rendered_on() or not ArtFactory.has_asset("flip." + name):
		return false
	var d := ArtFactory.part("flip." + name, name)
	var tex := ArtFactory.texture("flip." + name)
	if d.is_empty() or tex == null:
		return false
	var n: int = d.frames
	var s := Sprite2D.new()
	s.texture = tex
	s.hframes = n
	s.centered = false
	s.z_index = z
	s.modulate = tint
	var k: float = size / float(d.ppu)
	s.scale = Vector2(k, k)
	s.position = pos + d.origin * size
	parent.add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "frame", n - 1, n / fps).from(0)
	tw.tween_callback(s.queue_free)
	return true

static func _fade(c: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, c)
	g.set_color(1, Color(c, 0.0))
	return g

static func _shrink() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0.2))
	return c

static func dust(parent: Node, pos: Vector2, col: Color, amount := 10, dir := Vector2.UP, speed := 120.0) -> void:
	var p := _base(parent, pos, amount, 0.6)
	p.direction = dir
	p.spread = 50.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, 120)
	p.scale_amount_min = 5.0
	p.scale_amount_max = 11.0
	p.scale_amount_curve = _shrink()
	p.color_ramp = _fade(col)
	p.damping_min = 60.0
	p.damping_max = 120.0
	_skin(p, "puff", 1.9)

static func sparks(parent: Node, pos: Vector2, amount := 16) -> void:
	var p := _base(parent, pos, amount, 0.45)
	p.direction = Vector2.UP
	p.spread = 180.0
	p.initial_velocity_min = 180.0
	p.initial_velocity_max = 420.0
	p.gravity = Vector2(0, 900)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	p.color_ramp = _fade(Color(1.0, 0.85, 0.3))
	_skin(p, "spark", 2.6)

static func explosion(parent: Node, pos: Vector2) -> void:
	# rendered fireball flipbook; the particle fireball gets lighter when it's there
	var has_flip := flip(parent, pos, "boom", 1.25, 16.0)
	# fireball
	var p := _base(parent, pos, 12 if has_flip else 26, 0.7)
	p.spread = 180.0
	p.initial_velocity_min = 120.0
	p.initial_velocity_max = 380.0
	p.damping_min = 300.0
	p.damping_max = 500.0
	p.gravity = Vector2(0, -60)
	p.scale_amount_min = 14.0
	p.scale_amount_max = 30.0
	p.scale_amount_curve = _shrink()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 0.75), Color(1, 0.6, 0.1), Color(0.8, 0.2, 0.05, 0.9), Color(0.2, 0.2, 0.2, 0.0)])
	p.color_ramp = g
	_skin(p, "puff", 1.7)
	# smoke
	var s := _base(parent, pos, 14, 1.4)
	s.explosiveness = 0.6
	s.spread = 180.0
	s.initial_velocity_min = 40.0
	s.initial_velocity_max = 140.0
	s.gravity = Vector2(0, -80)
	s.damping_min = 40.0
	s.damping_max = 80.0
	s.scale_amount_min = 18.0
	s.scale_amount_max = 34.0
	s.color_ramp = _fade(Color(0.25, 0.24, 0.27, 0.8))
	_skin(s, "puff", 1.6)
	sparks(parent, pos, 22)

static func debris(parent: Node, pos: Vector2, col: Color, amount := 10) -> void:
	var p := _base(parent, pos, amount, 1.1)
	p.spread = 180.0
	p.direction = Vector2.UP
	p.initial_velocity_min = 150.0
	p.initial_velocity_max = 420.0
	p.gravity = Vector2(0, 1300)
	p.angular_velocity_min = -720.0
	p.angular_velocity_max = 720.0
	p.scale_amount_min = 5.0
	p.scale_amount_max = 10.0
	p.color = col
	_skin(p, "chunk", 2.2)

static func splash(parent: Node, pos: Vector2) -> void:
	var p := _base(parent, pos, 30, 0.9)
	p.direction = Vector2.UP
	p.spread = 35.0
	p.initial_velocity_min = 220.0
	p.initial_velocity_max = 520.0
	p.gravity = Vector2(0, 1300)
	p.scale_amount_min = 4.0
	p.scale_amount_max = 9.0
	p.color_ramp = _fade(Color(0.85, 0.97, 1.0))
	_skin(p, "drop", 2.6)

static func confetti(parent: Node, pos: Vector2) -> void:
	for c in [Color("ff4d6d"), Color("ffd23f"), Color("3ec7ff"), Color("39c36b"), Color("b06bff")]:
		var p := _base(parent, pos, 14, 2.2)
		p.explosiveness = 0.95
		p.direction = Vector2(0, -1)
		p.spread = 60.0
		p.initial_velocity_min = 380.0
		p.initial_velocity_max = 760.0
		p.gravity = Vector2(0, 500)
		p.damping_min = 80.0
		p.damping_max = 140.0
		p.angular_velocity_min = -540.0
		p.angular_velocity_max = 540.0
		p.scale_amount_min = 5.0
		p.scale_amount_max = 9.0
		p.color = c
		_skin(p, "paper", 2.4)

static func stars_ring(parent: Node, pos: Vector2) -> void:
	var p := _base(parent, pos, 12, 0.7)
	p.spread = 180.0
	p.initial_velocity_min = 90.0
	p.initial_velocity_max = 160.0
	p.damping_min = 120.0
	p.damping_max = 200.0
	p.scale_amount_min = 3.0
	p.scale_amount_max = 6.0
	p.color_ramp = _fade(Color(1.0, 0.92, 0.4))
	_skin(p, "star", 2.6)


## Continuous rider trail (fire, sparkle, snow, ...). Emits in world space.
static func trail(kind: String) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.local_coords = false
	p.amount = 40 if quality > 0 else 18
	p.lifetime = 0.7
	p.direction = Vector2.LEFT
	p.spread = 25.0
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 90.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 6.0
	p.scale_amount_max = 11.0
	p.scale_amount_curve = _shrink()
	p.z_index = -1
	var c1 := Color.WHITE
	var c2 := Color(1, 1, 1, 0)
	match kind:
		"fire":
			c1 = Color("ffd23f"); c2 = Color(1.0, 0.2, 0.05, 0.0)
			p.gravity = Vector2(0, -260)
			p.scale_amount_max = 11.0
		"embers":
			c1 = Color("ffb347"); c2 = Color(1.0, 0.35, 0.0, 0.0)
			p.gravity = Vector2(0, -120)
			p.scale_amount_min = 2.5; p.scale_amount_max = 4.5
		"sparkle":
			c1 = Color("b6ff4d"); c2 = Color(0.6, 1.0, 1.0, 0.0)
			p.spread = 70.0
			p.scale_amount_min = 2.5; p.scale_amount_max = 5.0
		"sparks":
			c1 = Color("00f0ff"); c2 = Color(1.0, 1.0, 1.0, 0.0)
			p.gravity = Vector2(0, 600)
			p.initial_velocity_max = 200.0
			p.scale_amount_min = 2.0; p.scale_amount_max = 3.5
		"smoke":
			c1 = Color(0.35, 0.35, 0.4, 0.7); c2 = Color(0.2, 0.2, 0.25, 0.0)
			p.gravity = Vector2(0, -60)
			p.scale_amount_min = 8.0; p.scale_amount_max = 14.0
			p.lifetime = 0.8
		"snow":
			c1 = Color.WHITE; c2 = Color(0.85, 0.92, 1.0, 0.0)
			p.gravity = Vector2(0, 120)
			p.spread = 60.0
			p.scale_amount_min = 3.0; p.scale_amount_max = 6.0
		"feathers":
			c1 = Color("fff7e6"); c2 = Color(1.0, 0.95, 0.85, 0.0)
			p.gravity = Vector2(0, 90)
			p.amount = 8
			p.lifetime = 1.1
			p.angular_velocity_min = -200.0; p.angular_velocity_max = 200.0
			p.scale_amount_min = 5.0; p.scale_amount_max = 8.0
		"rainbow":
			var g := Gradient.new()
			g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
			g.colors = PackedColorArray([Color("ff4d6d"), Color("ffb000"), Color("ffe14d"), Color("39c36b"), Color("2f8fff"), Color(0.55, 0.36, 1.0, 0.0)])
			p.color_ramp = g
			p.scale_amount_min = 6.0; p.scale_amount_max = 9.0
			p.spread = 6.0
			_skin(p, "star", 2.4)
			return p
	p.color_ramp = _fade(c1)
	var g2 := Gradient.new()
	g2.offsets = PackedFloat32Array([0.0, 1.0])
	g2.colors = PackedColorArray([c1, c2])
	p.color_ramp = g2
	var tex: String = {"fire": "puff", "embers": "spark", "sparkle": "star", "sparks": "spark", "smoke": "puff", "snow": "puff", "feathers": "paper"}.get(kind, "puff")
	_skin(p, tex, 2.4 if tex in ["spark", "star", "paper"] else 1.8)
	return p


## One firework shell: radial burst of glowing sparks that droop and fade.
static func firework(parent: Node, pos: Vector2, col: Color) -> void:
	var p := _base(parent, pos, 46 if quality > 0 else 22, 1.1)
	p.direction = Vector2.UP
	p.spread = 180.0
	p.initial_velocity_min = 260.0
	p.initial_velocity_max = 330.0
	p.damping_min = 160.0
	p.damping_max = 220.0
	p.gravity = Vector2(0, 160)
	p.scale_amount_min = 4.0
	p.scale_amount_max = 7.0
	p.scale_amount_curve = _shrink()
	p.color_ramp = _fade(col.lightened(0.3))
	var core := _base(parent, pos, 1, 0.35)
	core.scale_amount_min = 60.0
	core.scale_amount_max = 60.0
	core.color_ramp = _fade(Color(col, 0.5))
	_skin(p, "spark", 2.6)
	_skin(core, "puff", 1.6)

## Continuous emitter (world space) the bike moves around: rooster tail, exhaust smoke.
static func emitter(kind: String, col := Color.WHITE) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.local_coords = false
	p.emitting = false
	p.scale_amount_curve = _shrink()
	match kind:
		"roost":
			p.amount = 34 if quality > 0 else 16
			p.lifetime = 0.55
			p.spread = 16.0
			p.initial_velocity_min = 220.0
			p.initial_velocity_max = 420.0
			p.gravity = Vector2(0, 1300)
			p.scale_amount_min = 3.0
			p.scale_amount_max = 7.0
			p.color_ramp = _fade(col)
			p.z_index = 1
		"flame":
			# nitro burner: hot white-yellow core fading to orange and red
			p.amount = 40 if quality > 0 else 20
			p.lifetime = 0.4
			p.spread = 9.0
			p.initial_velocity_min = 320.0
			p.initial_velocity_max = 520.0
			p.gravity = Vector2.ZERO
			p.damping_min = 300.0
			p.damping_max = 500.0
			p.scale_amount_min = 11.0
			p.scale_amount_max = 19.0
			var fg := Gradient.new()
			fg.offsets = PackedFloat32Array([0.0, 0.2, 0.55, 1.0])
			fg.colors = PackedColorArray([Color(1, 1, 0.9, 1), Color(1, 0.85, 0.25, 1), Color(1, 0.4, 0.1, 0.85), Color(0.6, 0.1, 0.2, 0.0)])
			p.color_ramp = fg
			p.z_index = 2
		"exhaust":
			p.amount = 10 if quality > 0 else 5
			p.lifetime = 0.8
			p.spread = 20.0
			p.initial_velocity_min = 30.0
			p.initial_velocity_max = 60.0
			p.gravity = Vector2(0, -70)
			p.scale_amount_min = 5.0
			p.scale_amount_max = 9.0
			var c := Curve.new()
			c.add_point(Vector2(0, 0.5))
			c.add_point(Vector2(1, 1.6))
			p.scale_amount_curve = c
			p.color_ramp = _fade(Color(0.55, 0.55, 0.6, 0.5))
			p.z_index = -1
	_skin(p, "puff", 1.8)
	return p
