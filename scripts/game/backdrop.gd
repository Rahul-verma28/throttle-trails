extends Node2D
class_name Backdrop
## Sky (screen space) + four parallax silhouette layers with atmospheric haze + clouds.

const W := 2600.0

var theme: Dictionary

func build(th: Dictionary) -> void:
	theme = th
	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -20
	add_child(sky_layer)
	var sky := SkyView.new()
	sky.th = theme
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_layer.add_child(sky)
	var scales := [0.06, 0.14, 0.27, 0.45]
	var bases := [150.0, 230.0, 310.0, 400.0]
	var cols := layer_colors(theme)
	for i in 4:
		var px := Parallax2D.new()
		px.scroll_scale = Vector2(scales[i], scales[i] * 0.5)
		px.repeat_size = Vector2(W, 0)
		px.repeat_times = 3
		px.z_index = -60 + i * 4
		var s := Silhouette.new()
		s.theme = theme
		s.layer = i
		s.base = bases[i]
		s.col = cols[i]
		# rendered layer (tools/blender/tt_backdrop.py) when available, else the drawn silhouette
		var aid := "backdrop.%s_L%d" % [theme.id, i]
		if ArtFactory.use_rendered(aid):
			var pd := ArtFactory.part(aid, "%s_L%d" % [theme.id, i])
			var bt := ArtFactory.texture(aid) if not pd.is_empty() else null
			if bt != null:
				s.tex = bt
				s.tex_origin = pd.origin
				s.tex_size = Vector2(bt.get_width(), bt.get_height()) / pd.ppu
		px.add_child(s)
		add_child(px)
		if i == 0:
			var cl := Parallax2D.new()
			cl.scroll_scale = Vector2(0.06, 0.03)
			cl.repeat_size = Vector2(W, 0)
			cl.repeat_times = 3
			cl.autoscroll = Vector2(-12, 0)
			cl.z_index = -62
			var c := Clouds.new()
			c.theme = theme
			cl.add_child(c)
			add_child(cl)


## Far-to-near silhouette colours: far layers melt into the horizon haze, near ones are dark and crisp.
static func layer_colors(th: Dictionary) -> Array:
	var hz: Color = th.sky[1]
	var l: Array = th.layers
	return [(l[0] as Color).lerp(hz, 0.6), (l[0] as Color).lerp(hz, 0.32), (l[1] as Color).lerp(hz, 0.16), (l[2] as Color).lerp(hz, 0.04)]

static var _bloom: GradientTexture2D

static func bloom_tex() -> GradientTexture2D:
	if _bloom == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.18, 0.45, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.0)])
		_bloom = GradientTexture2D.new()
		_bloom.gradient = g
		_bloom.fill = GradientTexture2D.FILL_RADIAL
		_bloom.fill_from = Vector2(0.5, 0.5)
		_bloom.fill_to = Vector2(1.0, 0.5)
		_bloom.width = 256
		_bloom.height = 256
	return _bloom


class SkyView extends Control:
	var th: Dictionary
	var _t := 0.0
	var stars: Array = []
	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 99
		for i in 90:
			stars.append([Vector2(rng.randf(), rng.randf() * 0.7), rng.randf_range(0.8, 2.2), rng.randf() * TAU])
	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
	func _draw() -> void:
		var s := size
		var top: Color = th.sky[0]
		var bot: Color = th.sky[1]
		var mid: Color = th.get("sky_mid", top.lerp(bot, 0.5))
		var my := s.y * 0.42
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, my), Vector2(0, my)]),
			PackedColorArray([top, top, mid, mid]))
		draw_polygon(PackedVector2Array([Vector2(0, my), Vector2(s.x, my), Vector2(s.x, s.y), Vector2(0, s.y)]),
			PackedColorArray([mid, mid, bot, bot]))
		if th.get("night", false):
			for st in stars:
				var a: float = 0.5 + 0.5 * sin(_t * 2.0 + st[2])
				draw_circle(Vector2(st[0].x * s.x, st[0].y * s.y), st[1], Color(1, 1, 1, 0.35 + 0.6 * a))
		var sp: Vector2 = th.sun_pos * s
		var sc: Color = th.sun
		if th.get("planet", false):
			draw_circle(sp, 90, Color(sc, 0.15))
			draw_circle(sp, 70, Color("4f8fe8"))
			draw_circle(sp + Vector2(-18, -10), 26, Color("62c46f"))
			draw_circle(sp + Vector2(22, 20), 18, Color("62c46f"))
			draw_arc(sp, 70, 0, TAU, 48, Color(1, 1, 1, 0.5), 4, true)
		elif th.get("moon", false):
			draw_circle(sp, 110, Color(sc, 0.08))
			draw_circle(sp, 64, sc)
			draw_circle(sp + Vector2(-18, -12), 11, Color(0.85, 0.8, 0.6, 0.5))
			draw_circle(sp + Vector2(20, 16), 8, Color(0.85, 0.8, 0.6, 0.5))
		elif th.get("neon", false):
			# synthwave sun with stripes
			for i in 3:
				draw_circle(sp, 120 + i * 30, Color(sc, 0.06))
			draw_circle(sp, 110, sc)
			for i in 6:
				var yy := sp.y + 10 + i * 17
				draw_rect(Rect2(sp.x - 120, yy, 240, 4 + i * 1.5), top.lerp(bot, 0.6))
		else:
			# big soft sun: wide bloom, slow light rays, bright disc
			var bt := Backdrop.bloom_tex()
			var bs := s.y * 1.5
			draw_texture_rect(bt, Rect2(sp - Vector2(bs, bs) * 0.5, Vector2(bs, bs)), false, Color(sc, 0.55))
			for i in 12:
				var a := TAU * i / 12.0 + _t * 0.03
				var d := Vector2(cos(a), sin(a))
				var t := Vector2(-d.y, d.x)
				draw_colored_polygon(PackedVector2Array([sp + d * 90 + t * 10, sp + d * 90 - t * 10, sp + d * 520 - t * 46, sp + d * 520 + t * 46]),
					Color(sc, 0.05))
			draw_texture_rect(bt, Rect2(sp - Vector2(230, 230), Vector2(460, 460)), false, Color(sc, 0.8))
			draw_circle(sp, 84, Color(sc, 0.35))
			draw_circle(sp, 72, sc)
			draw_circle(sp + Vector2(-14, -14), 46, Color(1, 1, 1, 0.25))


class Silhouette extends Node2D:
	var theme: Dictionary
	var layer := 0
	var base := 200.0
	var col := Color.GRAY
	var tex: Texture2D
	var tex_origin := Vector2.ZERO
	var tex_size := Vector2.ZERO
	func _draw() -> void:
		if tex != null:
			_draw_rendered()
			return
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + layer * 77 + hash(theme.id)
		var W := Backdrop.W
		var shape: String = theme.shape
		var h_mul := 1.0 + layer * 0.15
		var pts := PackedVector2Array()
		match shape:
			"mesa":
				var x := 0.0
				pts.append(Vector2(0, base))
				while x < W:
					var w := rng.randf_range(160, 420)
					var h := rng.randf_range(90, 260) * h_mul
					var flat := rng.randf() < 0.6
					if flat:
						pts.append(Vector2(x + 30, base - h))
						pts.append(Vector2(x + w - 30, base - h))
					else:
						pts.append(Vector2(x + w * 0.5, base - h * 0.6))
					pts.append(Vector2(x + w, base - rng.randf_range(0, 30)))
					x += w
			"peaks":
				var x := 0.0
				pts.append(Vector2(0, base))
				while x < W:
					var w := rng.randf_range(200, 420)
					var h := rng.randf_range(160, 380) * h_mul
					pts.append(Vector2(x + w * 0.5, base - h))
					pts.append(Vector2(x + w, base - rng.randf_range(0, 60)))
					x += w
			"islands":
				if layer == 0:
					pts.append(Vector2(0, base))
					for i in 40:
						var xx := W * i / 39.0
						pts.append(Vector2(xx, base - 40 - sin(i * 0.9) * 30 - rng.randf_range(0, 40)))
				else:
					pts.append(Vector2(0, base))
					var x := 0.0
					while x < W:
						var w := rng.randf_range(260, 520)
						var h := rng.randf_range(60, 150) * h_mul
						for k in 9:
							var t := k / 8.0
							pts.append(Vector2(x + w * t, base - h * sin(PI * t)))
						x += w + rng.randf_range(0, 200)
						pts.append(Vector2(x, base))
			"city":
				var x := 0.0
				pts.append(Vector2(0, base))
				while x < W:
					var w := rng.randf_range(80, 180)
					var h := rng.randf_range(140, 420) * h_mul
					pts.append(Vector2(x, base - h))
					pts.append(Vector2(x + w, base - h))
					pts.append(Vector2(x + w, base - rng.randf_range(40, 100)))
					x += w + rng.randf_range(0, 20)
			"spooky":
				pts.append(Vector2(0, base))
				for i in 33:
					var xx := W * i / 32.0
					pts.append(Vector2(xx, base - 80 * h_mul - sin(i * 0.7 + layer) * 50 - rng.randf_range(0, 30)))
			_:  # craters / moon hills
				pts.append(Vector2(0, base))
				for i in 41:
					var xx := W * i / 40.0
					pts.append(Vector2(xx, base - 60 * h_mul - sin(i * 0.5 + layer * 2.0) * 40 - rng.randf_range(0, 18)))
		pts.append(Vector2(W, base))
		var ridge := pts.duplicate()
		pts.append(Vector2(W, 3000))
		pts.append(Vector2(0, 3000))
		draw_colored_polygon(pts, col)
		# atmospheric haze pooling at the foot of the layer
		if layer < 3:
			var hz: Color = theme.sky[1]
			var a0 := Color(hz, 0.0)
			var a1 := Color(hz, [0.45, 0.32, 0.2][layer])
			draw_polygon(PackedVector2Array([Vector2(0, base - 260), Vector2(W, base - 260), Vector2(W, base + 120), Vector2(0, base + 120)]),
				PackedColorArray([a0, a0, a1, a1]))
			draw_rect(Rect2(0, base + 120, W, 2900), a1)
		# warm rim light along the ridge line, facing the sun
		if layer >= 1:
			var sun: Color = theme.sun
			var rim := Color(col.lerp(sun, 0.65), [0.0, 0.35, 0.55, 0.75][layer])
			draw_polyline(ridge, rim, 2.0 + layer, true)
		# details
		var detail := col.lightened(0.12)
		match shape:
			"peaks":
				# snow caps
				for i in range(1, pts.size() - 3):
					var p := pts[i]
					if p.y < base - 150:
						var l := pts[i - 1]
						var r := pts[i + 1]
						var a := p.lerp(l, 0.25)
						var b := p.lerp(r, 0.25)
						draw_colored_polygon(PackedVector2Array([p, b, b.lerp(a, 0.5) + Vector2(0, 12), a]), Color(1, 1, 1, 0.9))
			"city":
				var wc := Color(1.0, 0.85, 0.45, 0.6) if layer == 2 else Color(0.6, 0.8, 1.0, 0.35)
				for i in range(1, pts.size() - 4, 3):
					var x0 := pts[i].x
					var x1 := pts[i + 1].x
					var y0 := pts[i].y
					var yy := y0 + 14
					while yy < base - 20:
						var xx := x0 + 10
						while xx < x1 - 14:
							if rng.randf() < 0.45:
								draw_rect(Rect2(xx, yy, 8, 10), wc)
							xx += 18
						yy += 22
					if layer == 2 and rng.randf() < 0.3:
						draw_line(Vector2((x0 + x1) * 0.5, y0), Vector2((x0 + x1) * 0.5, y0 - 50), col, 4)
						draw_circle(Vector2((x0 + x1) * 0.5, y0 - 52), 4, Color("ff3fd8"))
			"spooky":
				if layer >= 1:
					for k in 5:
						var tx := rng.randf_range(0, W)
						_dead_tree(Vector2(tx, base - 60), rng.randf_range(0.6, 1.2) * (0.7 + layer * 0.3), col)
					if layer == 1:
						_house(Vector2(rng.randf_range(200, W - 200), base - 90), col)
			"islands":
				if layer >= 2:
					for k in 6:
						_palm(Vector2(rng.randf_range(0, W), base - rng.randf_range(40, 120)), col.darkened(0.1))
			"mesa":
				if layer >= 2:
					for k in 8 if layer == 2 else 6:
						_cactus(Vector2(rng.randf_range(0, W), base - 10), rng.randf_range(0.6, 1.0) * (1.0 + (layer - 2) * 0.5), col.darkened(0.08))
				if layer == 3:
					for k in 4:
						_hoodoo(Vector2(rng.randf_range(0, W), base + 10), rng.randf_range(0.8, 1.3), col, theme.sun)
			_:
				if shape == "craters":
					for k in 10:
						var c := Vector2(rng.randf_range(0, W), base + rng.randf_range(20, 200))
						draw_circle(c, rng.randf_range(16, 40), col.darkened(0.15))
		var _d := detail

	## Rendered strip: the image, solid layer colour below it, then the same haze as the drawn layers.
	func _draw_rendered() -> void:
		var W := Backdrop.W
		draw_texture_rect(tex, Rect2(tex_origin, tex_size), false)
		var bottom := tex_origin.y + tex_size.y - 1.0
		draw_rect(Rect2(0, bottom, W, 3000), col)
		if layer < 3:
			var hz: Color = theme.sky[1]
			var a0 := Color(hz, 0.0)
			var a1 := Color(hz, [0.45, 0.32, 0.2][layer])
			draw_polygon(PackedVector2Array([Vector2(0, base - 260), Vector2(W, base - 260), Vector2(W, base + 120), Vector2(0, base + 120)]),
				PackedColorArray([a0, a0, a1, a1]))
			draw_rect(Rect2(0, base + 120, W, 2900), a1)

	func _dead_tree(p: Vector2, s: float, c: Color) -> void:
		draw_line(p, p + Vector2(0, -120) * s, c, 10 * s)
		draw_line(p + Vector2(0, -70) * s, p + Vector2(-40, -110) * s, c, 6 * s)
		draw_line(p + Vector2(0, -90) * s, p + Vector2(36, -140) * s, c, 5 * s)
		draw_line(p + Vector2(-20, -90) * s, p + Vector2(-30, -130) * s, c, 3 * s)

	func _house(p: Vector2, c: Color) -> void:
		draw_rect(Rect2(p + Vector2(-60, -90), Vector2(120, 100)), c)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-74, -88), p + Vector2(0, -160), p + Vector2(74, -88)]), c)
		draw_rect(Rect2(p + Vector2(20, -150), Vector2(18, 40)), c)
		draw_rect(Rect2(p + Vector2(-36, -64), Vector2(18, 20)), Color(1.0, 0.8, 0.3, 0.8))
		draw_rect(Rect2(p + Vector2(16, -64), Vector2(18, 20)), Color(1.0, 0.8, 0.3, 0.8))

	func _palm(p: Vector2, c: Color) -> void:
		var top := p + Vector2(30, -150)
		draw_polyline(PackedVector2Array([p, p + Vector2(10, -60), p + Vector2(22, -110), top]), c, 9, true)
		for a in [-2.6, -2.0, -1.2, -0.5, 0.1]:
			var d := Vector2(cos(a), sin(a))
			draw_polyline(PackedVector2Array([top, top + d * 40 + Vector2(0, -6), top + d * 80 + Vector2(0, 18)]), c, 8, true)

	## Tall balanced-rock spire for the nearest canyon layer, with a sunlit edge.
	func _hoodoo(p: Vector2, s: float, c: Color, sun: Color) -> void:
		var body := PackedVector2Array([p + Vector2(-46, 0) * s, p + Vector2(-30, -120) * s, p + Vector2(-38, -170) * s,
			p + Vector2(-20, -230) * s, p + Vector2(18, -236) * s, p + Vector2(30, -180) * s, p + Vector2(24, -110) * s, p + Vector2(44, 0) * s])
		draw_colored_polygon(body, c)
		var cap := PackedVector2Array([p + Vector2(-44, -228) * s, p + Vector2(-34, -262) * s, p + Vector2(30, -266) * s, p + Vector2(46, -236) * s])
		draw_colored_polygon(cap, c.darkened(0.1))
		draw_polyline(PackedVector2Array([body[4], body[5], body[6], body[7]]), Color(c.lerp(sun, 0.6), 0.7), 3.0, true)
		draw_polyline(PackedVector2Array([cap[1], cap[2], cap[3]]), Color(c.lerp(sun, 0.7), 0.8), 3.0, true)
		for k in 3:
			var y := (-60.0 - k * 50.0) * s
			draw_line(p + Vector2(-28, y) * Vector2(s, 1), p + Vector2(20, y - 6) * Vector2(s, 1), c.darkened(0.18), 3.0)

	func _cactus(p: Vector2, s: float, c: Color) -> void:
		draw_line(p, p + Vector2(0, -90) * s, c, 16 * s)
		draw_polyline(PackedVector2Array([p + Vector2(0, -40) * s, p + Vector2(-26, -40) * s, p + Vector2(-26, -70) * s]), c, 10 * s)
		draw_polyline(PackedVector2Array([p + Vector2(0, -55) * s, p + Vector2(24, -55) * s, p + Vector2(24, -80) * s]), c, 10 * s)


class Clouds extends Node2D:
	var theme: Dictionary
	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var night: bool = theme.get("night", false)
		var c := Color(1, 1, 1, 0.85) if not night else Color(0.7, 0.7, 0.9, 0.12)
		if theme.get("stars", false):
			return
		for i in 7:
			var p := Vector2(rng.randf_range(0, Backdrop.W), rng.randf_range(-420, -120))
			var s := rng.randf_range(0.7, 1.4)
			for k in 5:
				draw_circle(p + Vector2((k - 2) * 34 * s, -absf(k - 2.0) * -6.0 * s - (18 if k == 2 else 0) * s), (28 + (12 if k == 2 else 0)) * s, c)
			draw_rect(Rect2(p + Vector2(-70 * s, 0), Vector2(140 * s, 22 * s)), c)
