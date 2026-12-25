extends Node2D
class_name Terrain
## Renders ground chains and builds their collision.

const THICK := 70.0
const CRUST := 30.0
const CRUST_FLIP := 0.0
static var _ao: GradientTexture2D
static var _white: GradientTexture2D

var lb: LevelBuilder
var theme: Dictionary
var ground_shader: Shader = preload("res://shaders/ground.gdshader")
var crust_shader: Shader = preload("res://shaders/crust.gdshader")

func build(builder: LevelBuilder, th: Dictionary) -> void:
	lb = builder
	theme = th
	for c in lb.chains:
		if c.pts.size() >= 2:
			_chain(c)

func _chain(c: Dictionary) -> void:
	var pts: PackedVector2Array = c.pts
	var mats: Array = c.mats
	var bottom := lb.bottom
	# --- visual fill ---
	var poly := PackedVector2Array(pts)
	poly.append(Vector2(pts[-1].x, bottom))
	poly.append(Vector2(pts[0].x, bottom))
	var fill := Polygon2D.new()
	fill.polygon = poly
	fill.color = Color.WHITE
	var mat := ShaderMaterial.new()
	mat.shader = ground_shader
	mat.set_shader_parameter("body", theme.g_body)
	mat.set_shader_parameter("dark", theme.g_dark)
	mat.set_shader_parameter("pattern", ["strata", "pebbles", "ice", "graves", "tiles", "craters"].find(theme.pattern))
	mat.set_shader_parameter("top_y", lb.top)
	var gid := "ground." + str(theme.id)
	if ArtFactory.use_rendered(gid):
		var gp := ArtFactory.part(gid, str(theme.id) + "_tile")
		var gt := ArtFactory.texture(gid) if not gp.is_empty() else null
		if gt != null:
			mat.set_shader_parameter("detail", gt)
			mat.set_shader_parameter("detail_on", 1.0)
			mat.set_shader_parameter("detail_size", gt.get_width() / float(gp.ppu))
	fill.material = mat
	add_child(fill)
	# --- ambient occlusion under the crust, then the textured crust band ---
	var ao := Line2D.new()
	ao.points = _offset(pts, CRUST + 26.0)
	ao.width = 56.0
	ao.texture = _ao_tex()
	ao.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	ao.joint_mode = Line2D.LINE_JOINT_ROUND
	ao.default_color = Color.WHITE
	add_child(ao)
	var crust := Line2D.new()
	crust.points = _offset(pts, CRUST * 0.5)
	crust.width = CRUST
	crust.texture = _white_tex()
	crust.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	crust.joint_mode = Line2D.LINE_JOINT_ROUND
	crust.antialiased = true
	var cm := ShaderMaterial.new()
	cm.shader = crust_shader
	cm.set_shader_parameter("top_col", theme.g_top)
	cm.set_shader_parameter("edge_col", theme.g_edge)
	cm.set_shader_parameter("dark_col", theme.g_dark)
	cm.set_shader_parameter("flip", CRUST_FLIP)
	cm.set_shader_parameter("grain", 0.0 if theme.get("neon", false) else 1.0)
	crust.material = cm
	add_child(crust)
	var lip := Line2D.new()
	lip.points = _offset(pts, 1.5)
	lip.width = 4.0
	lip.default_color = Color(theme.g_top).lightened(0.25)
	lip.joint_mode = Line2D.LINE_JOINT_ROUND
	lip.begin_cap_mode = Line2D.LINE_CAP_ROUND
	lip.end_cap_mode = Line2D.LINE_CAP_ROUND
	lip.antialiased = true
	add_child(lip)
	var sd := SurfaceDeco.new()
	sd.setup(pts, theme)
	add_child(sd)
	if theme.get("neon", false):
		var glow := Line2D.new()
		glow.points = _offset(pts, 2.0)
		glow.width = 22.0
		glow.default_color = Color(theme.g_top, 0.25)
		glow.joint_mode = Line2D.LINE_JOINT_ROUND
		add_child(glow)
	# cliff faces where a chain starts/ends (so gaps read as drops)
	for end in [0, 1]:
		var top: Vector2 = pts[0] if end == 0 else pts[-1]
		var inward := 1.0 if end == 0 else -1.0
		var w := 34.0
		var face := Polygon2D.new()
		face.polygon = PackedVector2Array([top, top + Vector2(w * inward, 0), Vector2(top.x + w * inward, bottom), Vector2(top.x, bottom)])
		var dk := Color(theme.g_dark, 0.85)
		face.vertex_colors = PackedColorArray([dk, Color(dk, 0.0), Color(dk, 0.0), dk])
		add_child(face)
		var edge := Line2D.new()
		edge.points = PackedVector2Array([top + Vector2(inward * 2, 0), Vector2(top.x + inward * 2, bottom)])
		edge.width = 5.0
		edge.default_color = Color(0.09, 0.09, 0.13, 0.7)
		add_child(edge)
	# ice sections get a shiny overlay
	var seg_start := -1
	for i in pts.size():
		var is_ice: bool = mats[i] == "ice"
		if is_ice and seg_start < 0:
			seg_start = maxi(0, i - 1)
		if (not is_ice or i == pts.size() - 1) and seg_start >= 0:
			var sub := pts.slice(seg_start, i + 1)
			if sub.size() >= 2:
				var ice := Line2D.new()
				ice.points = _offset(sub, 7.0)
				ice.width = 16.0
				ice.default_color = Color("bfe8ff")
				ice.antialiased = true
				add_child(ice)
				var shine := Line2D.new()
				shine.points = _offset(sub, 3.0)
				shine.width = 3.0
				shine.default_color = Color(1, 1, 1, 0.9)
				add_child(shine)
			seg_start = -1
	# --- collision ---
	# Straight runs (every flat, every straight incline) become one shape instead of one per
	# 14-unit step: identical surface, far fewer nodes on long levels, and no seams for a wheel
	# to catch on. Curves keep one shape per step.
	var bodies := {}
	var i0 := 0
	for i in range(pts.size() - 1):
		var m: String = mats[i + 1]
		var last := i == pts.size() - 2
		if not last:
			var d0 := (pts[i + 1] - pts[i0]).normalized()
			var d1 := (pts[i + 2] - pts[i + 1]).normalized()
			if mats[i + 2] == m and d0.dot(d1) > 0.99999 and pts[i + 2].x > pts[i + 1].x:
				continue   # the next step carries on in the same straight line
		if not bodies.has(m):
			bodies[m] = _body(m)
		_quad(bodies[m], pts[i0], pts[i + 1])
		i0 = i + 1
	# cliff walls at both ends
	var wb: StaticBody2D = bodies.values()[0] if bodies.size() > 0 else _body("ground")
	_quad(wb, Vector2(pts[0].x, bottom), pts[0] + Vector2(0, 24), 10.0)
	_quad(wb, pts[-1] + Vector2(0, 24), Vector2(pts[-1].x, bottom), 10.0)

func _body(m: String) -> StaticBody2D:
	var sb := StaticBody2D.new()
	sb.add_to_group("solid")
	sb.add_to_group("ground")
	sb.collision_layer = 1
	sb.collision_mask = 0
	var pm := PhysicsMaterial.new()
	var f: float = theme.get("friction", 1.0)
	if m == "ice":
		f = 0.12
	pm.friction = f
	sb.physics_material_override = pm
	sb.set_meta("mat", m)
	add_child(sb)
	return sb

func _quad(sb: StaticBody2D, a: Vector2, b: Vector2, thick := THICK) -> void:
	var t := b - a
	if t.length() < 0.5:
		return
	# vertical steps get a thin slab, otherwise the slab pokes up through the ground behind a drop
	if absf(t.x) < absf(t.y) * 0.35:
		thick = minf(thick, 8.0)
	var n := Vector2(-t.y, t.x).normalized() * thick  # inward (into the ground)
	var cs := CollisionShape2D.new()
	var cp := ConvexPolygonShape2D.new()
	cp.points = PackedVector2Array([a, b, b + n, a + n])
	cs.shape = cp
	sb.add_child(cs)

static func _offset(pts: PackedVector2Array, d: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size():
		var a := pts[maxi(i - 1, 0)]
		var b := pts[mini(i + 1, pts.size() - 1)]
		var t := (b - a).normalized()
		var n := Vector2(-t.y, t.x)
		out.append(pts[i] + n * d)
	return out


static func _ao_tex() -> GradientTexture2D:
	if _ao == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.22), Color(0, 0, 0, 0.55)])
		_ao = GradientTexture2D.new()
		_ao.gradient = g
		_ao.width = 4
		_ao.height = 64
		_ao.fill_from = Vector2(0, 1)
		_ao.fill_to = Vector2(0, 0)
	return _ao

static func _white_tex() -> GradientTexture2D:
	if _white == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color.WHITE, Color.WHITE])
		_white = GradientTexture2D.new()
		_white.gradient = g
		_white.width = 4
		_white.height = 4
	return _white


## Grass tufts, pebbles and small stones sitting on the surface.
class SurfaceDeco extends Node2D:
	var items: Array = []
	var theme: Dictionary
	func setup(pts: PackedVector2Array, th: Dictionary) -> void:
		theme = th
		var rng := RandomNumberGenerator.new()
		rng.seed = int(pts[0].x * 13.0 + pts[0].y)
		var id: String = th.id
		var grass := id in ["canyon", "bay", "spooky"]
		for i in range(pts.size() - 1):
			var a := pts[i]
			var b := pts[i + 1]
			var seg := b - a
			var l := seg.length()
			if l < 8.0 or absf(seg.y) > absf(seg.x) * 0.9:
				continue
			var t := seg / l
			var n := Vector2(t.y, -t.x)  # outward (up)
			var d := rng.randf_range(10, 60)
			while d < l:
				var p := a + t * d
				var r := rng.randf()
				if grass and r < 0.32:
					items.append(["grass", p + n * 1.0, rng.randf_range(0.7, 1.3), t.angle()])
				elif r < 0.55 and id != "neon":
					items.append(["stone", p + n * 1.5, rng.randf_range(2.5, 6.0), t.angle()])
				d += rng.randf_range(30, 110)
		queue_redraw()
	func _draw() -> void:
		var gc1: Color
		var gc2: Color
		match theme.id:
			"canyon":
				gc1 = Color("b8973a"); gc2 = Color("e3c060")
			"spooky":
				gc1 = Color("2f6b2f"); gc2 = Color("6bbf59")
			_:
				gc1 = Color("5c9a3a"); gc2 = Color("9fd45a")
		var stone: Color = (theme.g_edge as Color).darkened(0.35)
		for it in items:
			var p: Vector2 = it[1]
			draw_set_transform(p, it[3], Vector2.ONE)
			if it[0] == "grass":
				var s: float = it[2]
				for k in 5:
					var x := (k - 2) * 2.6 * s
					var h := (7.0 + (2 - absf(k - 2)) * 3.5) * s
					var lean := (k - 2) * 1.8 * s
					draw_colored_polygon(PackedVector2Array([Vector2(x - 1.6, 1), Vector2(x + lean, -h), Vector2(x + 1.6, 1)]), gc1 if k % 2 == 0 else gc2)
			else:
				var r: float = it[2]
				draw_set_transform(p, it[3], Vector2(1.0, 0.65))
				draw_circle(Vector2(0, -r * 0.4), r + 1.2, Color(0.09, 0.09, 0.13, 0.85))
				draw_circle(Vector2(0, -r * 0.4), r, stone)
				draw_circle(Vector2(-r * 0.3, -r * 0.8), r * 0.45, stone.lightened(0.35))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
