extends Node2D
class_name Deco
## Non-colliding scenery planted along the track (behind the bike).

var items: Array = []   # [type, pos, scale, flip]
var theme: Dictionary

func build(lb: LevelBuilder, th: Dictionary, seed_v: int) -> void:
	theme = th
	z_index = -5
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 31 + 7
	var kinds := {
		"cactus": ["cactus", "rock", "bush", "skull"],
		"palm": ["palm", "umbrella", "rock", "shell"],
		"pine": ["pine", "pine", "snowman", "rock"],
		"deadtree": ["deadtree", "tomb", "pumpkin", "lamp"],
		"antenna": ["antenna", "vent", "billboard", "tank"],
		"dish": ["dish", "flag", "rock", "crystal"],
	}
	var pool: Array = kinds.get(th.deco, ["rock"])
	for c in lb.chains:
		var pts: PackedVector2Array = c.pts
		if pts.size() < 2:
			continue
		var x := pts[0].x + rng.randf_range(60, 200)
		while x < pts[-1].x - 40:
			var y := lb.ground_y(x)
			if y != INF:
				# only on gentle ground
				var y2 := lb.ground_y(x + 30)
				if y2 != INF and absf(y2 - y) < 12:
					items.append([pool[rng.randi() % pool.size()], Vector2(x, y + 6), rng.randf_range(0.75, 1.2), rng.randf() < 0.5])
			x += rng.randf_range(260, 620)
	_sprites()
	queue_redraw()

const PART := {"rock": "deco_rock", "pumpkin": "deco_pumpkin"}
var _rendered := false

## Rendered scenery: one sprite per item, same spot, scale and flip as the classic drawing.
func _sprites() -> void:
	if not PropArt.on("cactus"):
		return
	_rendered = true
	var rock_col := Color(theme.g_dark).lerp(Color.GRAY, 0.3).lightened(0.3)
	for it in items:
		var part: String = PART.get(it[0], it[0])
		if not PropArt.on(part):
			continue
		var holder := Node2D.new()
		holder.position = it[1]
		holder.scale = Vector2(-it[2] if it[3] else it[2], it[2])
		add_child(holder)
		var sp := PropArt.attach(holder, part)
		if it[0] == "rock":
			sp.modulate = rock_col

func _draw() -> void:
	var o := Color(0.09, 0.09, 0.13)
	for it in items:
		var t: String = it[0]
		var p: Vector2 = it[1]
		var s: float = it[2]
		draw_set_transform(p, 0, Vector2(-s if it[3] else s, s))
		if _rendered:
			# only the soft glows stay live; the objects themselves are sprites
			if t == "lamp":
				draw_circle(Vector2(0, -116), 24, Color(1, 0.85, 0.4, 0.22))
			elif t == "antenna":
				draw_circle(Vector2(0, -134), 12, Color(1, 0.25, 0.85, 0.2))
			continue
		match t:
			"cactus":
				var g := Color("4caf50")
				_pl([Vector2(0, 0), Vector2(0, -90)], 20, g, o)
				_pl([Vector2(0, -40), Vector2(-26, -40), Vector2(-26, -66)], 12, g, o)
				_pl([Vector2(0, -55), Vector2(22, -55), Vector2(22, -78)], 12, g, o)
				draw_line(Vector2(-4, -80), Vector2(-4, -10), g.lightened(0.25), 3)
			"rock":
				var rc := Color(theme.g_dark).lerp(Color.GRAY, 0.3)
				var pts := PackedVector2Array([Vector2(-34, 2), Vector2(-26, -22), Vector2(-4, -34), Vector2(22, -26), Vector2(34, 2)])
				_poly(pts, rc, o)
				draw_line(Vector2(-14, -20), Vector2(8, -26), rc.lightened(0.25), 4)
			"bush":
				for q in [Vector2(-16, -12), Vector2(0, -20), Vector2(16, -12)]:
					draw_circle(q, 17, o)
				for q in [Vector2(-16, -12), Vector2(0, -20), Vector2(16, -12)]:
					draw_circle(q, 14, Color("8bc34a"))
			"skull":
				draw_circle(Vector2(0, -12), 13, o)
				draw_circle(Vector2(0, -12), 11, Color("f5f0e1"))
				draw_circle(Vector2(-4, -13), 3, o)
				draw_circle(Vector2(4, -13), 3, o)
			"palm":
				var trunk := Color("a0703d")
				_pl([Vector2(0, 0), Vector2(8, -60), Vector2(20, -120), Vector2(30, -170)], 14, trunk, o)
				var top := Vector2(30, -170)
				for a in [-2.8, -2.2, -1.5, -0.8, -0.2]:
					var d := Vector2(cos(a), sin(a))
					_pl([top, top + d * 50 + Vector2(0, -8), top + d * 95 + Vector2(0, 22)], 12, Color("2e9e4f"), o)
				draw_circle(top + Vector2(-4, 6), 7, Color("6b3f1d"))
				draw_circle(top + Vector2(6, 8), 7, Color("6b3f1d"))
			"umbrella":
				draw_line(Vector2(0, 0), Vector2(0, -90), o, 6)
				var cols := [Color("ff4d6d"), Color.WHITE]
				for i in 6:
					var a0 := PI + PI * i / 6.0
					var a1 := PI + PI * (i + 1) / 6.0
					draw_colored_polygon(PackedVector2Array([Vector2(0, -100), Vector2(0, -90) + Vector2(cos(a0), sin(a0) * 0.45) * 70, Vector2(0, -90) + Vector2(cos(a1), sin(a1) * 0.45) * 70]), cols[i % 2])
			"shell":
				_poly(PackedVector2Array([Vector2(-14, 0), Vector2(0, -20), Vector2(14, 0)]), Color("ffb3c1"), o)
			"pine":
				draw_rect(Rect2(-7, -20, 14, 22), Color("6b3f1d"))
				for i in 3:
					var w := 54.0 - i * 12.0
					var y0 := -18.0 - i * 34.0
					_poly(PackedVector2Array([Vector2(-w, y0), Vector2(0, y0 - 56), Vector2(w, y0)]), Color("2f6f4f"), o)
					draw_colored_polygon(PackedVector2Array([Vector2(-w * 0.5, y0 - 28), Vector2(0, y0 - 56), Vector2(w * 0.5, y0 - 28)]), Color.WHITE)
			"snowman":
				for q in [[Vector2(0, -22), 24.0], [Vector2(0, -62), 18.0], [Vector2(0, -92), 13.0]]:
					draw_circle(q[0], q[1] + 2.5, o)
					draw_circle(q[0], q[1], Color.WHITE)
				draw_colored_polygon(PackedVector2Array([Vector2(2, -92), Vector2(20, -89), Vector2(2, -86)]), Color("ff8a1a"))
				draw_circle(Vector2(-4, -96), 2.5, o)
				draw_circle(Vector2(5, -96), 2.5, o)
				draw_rect(Rect2(-12, -116, 24, 14), o)
			"deadtree":
				var tc := Color("3b2a45")
				_pl([Vector2(0, 0), Vector2(4, -70), Vector2(-6, -140)], 14, tc, o)
				_pl([Vector2(2, -60), Vector2(36, -96), Vector2(50, -92)], 7, tc, o)
				_pl([Vector2(-2, -100), Vector2(-36, -128)], 6, tc, o)
			"tomb":
				var r := Rect2(-20, -50, 40, 52)
				draw_rect(r.grow(3), o)
				draw_rect(r, Color("9aa3b2"))
				draw_circle(Vector2(0, -50), 23, o)
				draw_circle(Vector2(0, -50), 20, Color("9aa3b2"))
				draw_line(Vector2(-8, -42), Vector2(8, -42), o, 3)
				draw_line(Vector2(0, -50), Vector2(0, -30), o, 3)
			"pumpkin":
				draw_circle(Vector2(0, -18), 22, o)
				draw_circle(Vector2(-8, -18), 15, Color("ff8a1a"))
				draw_circle(Vector2(8, -18), 15, Color("ff8a1a"))
				draw_circle(Vector2(0, -18), 16, Color("ff9e3d"))
				draw_colored_polygon(PackedVector2Array([Vector2(-10, -24), Vector2(-4, -24), Vector2(-7, -18)]), Color("ffe066"))
				draw_colored_polygon(PackedVector2Array([Vector2(4, -24), Vector2(10, -24), Vector2(7, -18)]), Color("ffe066"))
			"lamp":
				draw_line(Vector2(0, 0), Vector2(0, -110), o, 6)
				draw_circle(Vector2(0, -116), 22, Color(1, 0.85, 0.4, 0.25))
				draw_circle(Vector2(0, -116), 9, Color("ffe066"))
			"antenna":
				draw_line(Vector2(0, 0), Vector2(0, -130), o, 5)
				draw_line(Vector2(-20, -90), Vector2(20, -90), o, 4)
				draw_line(Vector2(-14, -110), Vector2(14, -110), o, 4)
				draw_circle(Vector2(0, -134), 5, Color("ff3fd8"))
			"vent":
				draw_rect(Rect2(-22, -40, 44, 42), o)
				draw_rect(Rect2(-19, -37, 38, 36), Color("5a5f78"))
				for i in 4:
					draw_line(Vector2(-16, -30 + i * 8), Vector2(16, -30 + i * 8), o, 2)
			"billboard":
				draw_line(Vector2(-30, 0), Vector2(-30, -80), o, 5)
				draw_line(Vector2(30, 0), Vector2(30, -80), o, 5)
				draw_rect(Rect2(-60, -140, 120, 64), o)
				draw_rect(Rect2(-56, -136, 112, 56), Color("ff3fd8"))
				draw_string(UI.font(), Vector2(-56, -98), "ZOOM", HORIZONTAL_ALIGNMENT_CENTER, 112, 30, Color("00f0ff"))
			"tank":
				draw_rect(Rect2(-30, -70, 60, 60), o)
				draw_rect(Rect2(-27, -67, 54, 54), Color("6b4f3a"))
				draw_line(Vector2(-24, -10), Vector2(-24, 0), o, 5)
				draw_line(Vector2(24, -10), Vector2(24, 0), o, 5)
			"dish":
				draw_line(Vector2(0, 0), Vector2(0, -50), o, 6)
				draw_arc(Vector2(0, -70), 34, PI * 0.1, PI * 0.9, 16, o, 10)
				draw_arc(Vector2(0, -70), 34, PI * 0.1, PI * 0.9, 16, Color("dfe6ee"), 6)
				draw_line(Vector2(0, -60), Vector2(0, -90), o, 3)
			"flag":
				draw_line(Vector2(0, 0), Vector2(0, -100), o, 4)
				draw_rect(Rect2(2, -100, 46, 28), Color("ff6b00"))
				draw_circle(Vector2(25, -86), 7, Color.WHITE)
			"crystal":
				_poly(PackedVector2Array([Vector2(-10, 0), Vector2(-14, -30), Vector2(0, -56), Vector2(12, -28), Vector2(10, 0)]), Color("7ad7ff"), o)
				_poly(PackedVector2Array([Vector2(8, 0), Vector2(18, -22), Vector2(26, 0)]), Color("b18cff"), o)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _pl(p: Array, w: float, c: Color, o: Color) -> void:
	var pts := PackedVector2Array(p)
	draw_polyline(pts, o, w + 5, true)
	for q in pts:
		draw_circle(q, (w + 5) * 0.5, o)
	draw_polyline(pts, c, w, true)
	for q in pts:
		draw_circle(q, w * 0.5, c)

func _poly(pts: PackedVector2Array, c: Color, o: Color) -> void:
	draw_colored_polygon(pts, c)
	var q := pts.duplicate()
	q.append(pts[0])
	draw_polyline(q, o, 3, true)
