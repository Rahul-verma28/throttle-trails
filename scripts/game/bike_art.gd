extends Node2D
class_name BikeArt
## Draws a bike frame (no wheels) facing +x. Wheel hubs at REAR and FRONT.

const REAR := Vector2(-46, 18)
const FRONT := Vector2(46, 18)
const OUT := Color(0.09, 0.09, 0.13)

var def: Dictionary = {}
var throttle := 0.0
var flame_t := 0.0
var rear_hub := REAR
var front_hub := FRONT

func setup(d: Dictionary) -> void:
	def = d
	queue_redraw()

func _process(delta: float) -> void:
	if def.get("style", "") in ["lunar", "electric"]:
		flame_t += delta
		queue_redraw()

func _poly(pts: PackedVector2Array, col: Color, outline := true, w := 2.5) -> void:
	draw_colored_polygon(pts, col)
	if outline:
		var p2 := pts.duplicate()
		p2.append(pts[0])
		draw_polyline(p2, OUT, w, true)

func _rod(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	draw_line(a, b, OUT, w + 3.0, true)
	draw_circle(a, (w + 3.0) * 0.5, OUT)
	draw_circle(b, (w + 3.0) * 0.5, OUT)
	draw_line(a, b, col, w, true)
	draw_circle(a, w * 0.5, col)
	draw_circle(b, w * 0.5, col)

## Telescopic fork: fixed upper tube from the triple clamp, chrome slider that rides up as the wheel compresses.
func _fork(top: Vector2, hub: Vector2, col: Color) -> void:
	var d := (hub - top)
	var dir := d.normalized()
	var upper_end := top + dir * minf(26.0, d.length() - 6.0)
	_rod(hub, hub - dir * 24.0, 5, Color("e9edf3"))
	draw_line(hub - dir * 22.0, hub - dir * 4.0, Color(1, 1, 1, 0.8), 1.5, true)
	_rod(top, upper_end, 8, col)
	draw_line(top + dir * 3 + Vector2(-dir.y, dir.x) * 2.0, upper_end - dir * 3 + Vector2(-dir.y, dir.x) * 2.0, col.lightened(0.4), 2.0, true)
	draw_circle(hub, 6.0, OUT)
	draw_circle(hub, 3.5, Color("9aa3b2"))

## Coil-over shock between two points.
func _shock(a: Vector2, b: Vector2, spring: Color) -> void:
	_rod(a, b, 4, Color("c9ced9"))
	var d := b - a
	var t := d.normalized()
	var n := Vector2(-t.y, t.x)
	var coils := 6
	var pts := PackedVector2Array()
	for i in coils * 2 + 1:
		var f := 0.18 + 0.64 * i / float(coils * 2)
		pts.append(a + d * f + n * (5.0 if i % 2 == 0 else -5.0))
	draw_polyline(pts, OUT, 5.0, true)
	draw_polyline(pts, spring, 2.8, true)
	draw_circle(a, 3.5, OUT)
	draw_circle(b, 3.5, OUT)

## Finned engine block with a shiny case.
func _engine(r: Rect2) -> void:
	_round_rect(r, 5, Color("3a3f4b"))
	for i in 4:
		var y := r.position.y + 4 + i * (r.size.y - 6) / 4.0
		draw_line(Vector2(r.position.x + 3, y), Vector2(r.end.x - 4, y), Color("5d6576"), 2.0)
	draw_circle(r.position + Vector2(r.size.x * 0.38, r.size.y * 0.72), r.size.y * 0.3, OUT)
	draw_circle(r.position + Vector2(r.size.x * 0.38, r.size.y * 0.72), r.size.y * 0.22, Color("b9c0cc"))
	draw_circle(r.position + Vector2(r.size.x * 0.32, r.size.y * 0.64), r.size.y * 0.07, Color(1, 1, 1, 0.8))

func _round_rect(r: Rect2, rad: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var cs := [r.position + Vector2(rad, rad), Vector2(r.end.x - rad, r.position.y + rad), r.end - Vector2(rad, rad), Vector2(r.position.x + rad, r.end.y - rad)]
	var starts := [PI, PI * 1.5, 0.0, PI * 0.5]
	for i in 4:
		for k in 5:
			var a: float = starts[i] + k * (PI * 0.5) / 4.0
			pts.append(cs[i] + Vector2(cos(a), sin(a)) * rad)
	_poly(pts, col)

func _draw() -> void:
	if def.is_empty():
		return
	var c1: Color = def.c1
	var c2: Color = def.c2
	var c3: Color = def.c3
	var metal := Color("b9c0cc")
	match def.style:
		"scooter", "pizza":
			_draw_scooter(c1, c2, c3, metal)
		"chopper":
			_draw_chopper(c1, c2, c3, metal)
		"racer":
			_draw_racer(c1, c2, c3, metal)
		"electric":
			_draw_electric(c1, c2, c3, metal)
		"lunar":
			_draw_lunar(c1, c2, c3, metal)
		_:
			_draw_dirt(c1, c2, c3, metal)

func _draw_dirt(c1: Color, c2: Color, c3: Color, metal: Color) -> void:
	# swingarm, rear shock, fork
	_rod(rear_hub, Vector2(-8, 6), 7, c3)
	draw_line(rear_hub.lerp(Vector2(-8, 6), 0.15), rear_hub.lerp(Vector2(-8, 6), 0.85), c3.lightened(0.35), 2.0, true)
	_shock(rear_hub.lerp(Vector2(-8, 6), 0.45), Vector2(-16, -14), Color("ffcc00"))
	_fork(Vector2(30, -24), front_hub, Color("f2b318"))
	_rod(Vector2(30, -24), Vector2(20, -32), 4, Color("2b2d36"))  # handlebar
	draw_circle(Vector2(20, -32), 4.0, OUT)
	# exhaust header + muffler with a heat-blued tip
	_rod(Vector2(4, 12), Vector2(-26, -2), 5, Color("c9ced9"))
	_round_rect(Rect2(-48, -10, 26, 12), 5, Color("8b93a3"))
	draw_line(Vector2(-44, -7), Vector2(-26, -7), Color(1, 1, 1, 0.6), 2.0, true)
	_round_rect(Rect2(-54, -8, 8, 8), 3, Color("4a5a7a"))
	# engine
	_engine(Rect2(-12, -2, 26, 20))
	# body / tank
	_poly(PackedVector2Array([Vector2(-30, -12), Vector2(-4, -16), Vector2(22, -22), Vector2(32, -14), Vector2(18, -2), Vector2(-10, 0)]), c1)
	draw_line(Vector2(-2, -12), Vector2(22, -17), c2, 4.0, true)
	draw_line(Vector2(-24, -11), Vector2(-4, -14), c1.lightened(0.45), 2.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(-10, 0), Vector2(18, -2), Vector2(14, -6), Vector2(-8, -4)]), c1.darkened(0.25))
	# rear fender
	_poly(PackedVector2Array([Vector2(-30, -12), Vector2(-74, -6), Vector2(-72, -1), Vector2(-28, -4)]), c1)
	# seat
	_poly(PackedVector2Array([Vector2(-44, -16), Vector2(-6, -19), Vector2(-4, -13), Vector2(-40, -10)]), Color("1f2229"))
	# front fender + plate
	_poly(PackedVector2Array([Vector2(34, -6), Vector2(62, -2), Vector2(60, 3), Vector2(36, 0)]), c1)
	_poly(PackedVector2Array([Vector2(24, -30), Vector2(36, -26), Vector2(34, -12), Vector2(24, -14)]), c2)
	draw_circle(Vector2(30, -21), 3.5, c3)

func _draw_scooter(c1: Color, c2: Color, c3: Color, metal: Color) -> void:
	_fork(Vector2(30, -26), front_hub, metal)
	_rod(Vector2(30, -26), Vector2(22, -34), 4, c3)
	_rod(rear_hub, Vector2(-26, 8), 6, c3)
	# body: round back, low floor, tall front shield
	_poly(PackedVector2Array([Vector2(-62, -2), Vector2(-56, -18), Vector2(-30, -22), Vector2(-14, -10), Vector2(10, -8), Vector2(22, -34), Vector2(32, -30), Vector2(26, 8), Vector2(-10, 10), Vector2(-50, 8)]), c1)
	draw_line(Vector2(-54, -10), Vector2(-24, -14), c2, 4.0, true)
	_poly(PackedVector2Array([Vector2(-50, -20), Vector2(-14, -22), Vector2(-14, -16), Vector2(-48, -14)]), Color("1f2229"))
	_poly(PackedVector2Array([Vector2(34, -8), Vector2(58, -4), Vector2(56, 1), Vector2(34, -2)]), c1)
	draw_circle(Vector2(30, -26), 4.0, Color("fff6c4"))
	if def.style == "pizza":
		# delivery box with a pizza logo
		_round_rect(Rect2(-74, -50, 36, 30), 4, c2)
		draw_circle(Vector2(-56, -35), 9.0, Color("e8352e"))
		draw_circle(Vector2(-56, -35), 6.5, Color("ffcf6e"))
		for p in [Vector2(-59, -37), Vector2(-53, -33), Vector2(-55, -39)]:
			draw_circle(p, 1.8, Color("c0281f"))

func _draw_chopper(c1: Color, c2: Color, c3: Color, metal: Color) -> void:
	_rod(rear_hub, Vector2(-14, 8), 6, metal)
	_fork(Vector2(22, -36), front_hub, metal)   # long raked fork
	_rod(Vector2(22, -36), Vector2(6, -44), 4, metal)  # ape bars
	_rod(Vector2(2, 14), Vector2(-56, 6), 6, metal)
	_round_rect(Rect2(-14, -2, 30, 20), 6, Color("4a4f5c"))
	draw_circle(Vector2(1, 8), 7.0, metal)
	_poly(PackedVector2Array([Vector2(-14, -10), Vector2(4, -22), Vector2(22, -20), Vector2(20, -8), Vector2(-4, -2)]), c1)
	draw_line(Vector2(2, -18), Vector2(18, -16), c3, 3.0, true)
	_poly(PackedVector2Array([Vector2(-44, -4), Vector2(-14, -12), Vector2(-10, -6), Vector2(-40, 2)]), Color("2a1d16"))
	_poly(PackedVector2Array([Vector2(-38, -8), Vector2(-70, -2), Vector2(-68, 4), Vector2(-36, 0)]), c1)
	_rod(Vector2(-44, -6), Vector2(-48, -28), 3, metal)  # sissy bar

func _draw_racer(c1: Color, c2: Color, c3: Color, metal: Color) -> void:
	_rod(rear_hub, Vector2(-6, 6), 7, c3)
	_shock(rear_hub.lerp(Vector2(-6, 6), 0.45), Vector2(-14, -12), Color("ffcc00"))
	_fork(Vector2(28, -16), front_hub, Color("e0b000"))
	_round_rect(Rect2(-10, -4, 26, 18), 5, Color("3a3f4b"))
	_rod(Vector2(6, 14), Vector2(-46, -8), 5, metal)
	# full fairing
	_poly(PackedVector2Array([Vector2(-60, -16), Vector2(-26, -14), Vector2(0, -24), Vector2(26, -30), Vector2(46, -16), Vector2(40, 4), Vector2(16, 10), Vector2(-6, 6), Vector2(-36, -6)]), c1)
	_poly(PackedVector2Array([Vector2(22, -30), Vector2(36, -34), Vector2(42, -22), Vector2(30, -22)]), Color(0.6, 0.85, 1.0, 0.85))
	draw_line(Vector2(-50, -12), Vector2(34, -20), c3, 4.0, true)
	draw_line(Vector2(-6, 0), Vector2(30, -4), c2, 3.0, true)
	draw_string(ThemeDB.fallback_font, Vector2(4, -6), "7", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, c2)
	_poly(PackedVector2Array([Vector2(-48, -20), Vector2(-20, -20), Vector2(-22, -14), Vector2(-46, -14)]), Color("1f2229"))

func _draw_electric(c1: Color, c2: Color, c3: Color, metal: Color) -> void:
	_rod(rear_hub, Vector2(-10, 6), 6, c2)
	_shock(rear_hub.lerp(Vector2(-10, 6), 0.45), Vector2(-18, -12), c3)
	_fork(Vector2(28, -24), front_hub, c2)
	_rod(Vector2(28, -24), Vector2(18, -32), 4, c2)
	# battery block that glows
	var glow := 0.6 + 0.4 * sin(flame_t * 4.0)
	_round_rect(Rect2(-18, -6, 34, 20), 6, c2)
	for i in 4:
		draw_rect(Rect2(-13 + i * 7, 0, 5, 8), Color(c3, glow))
	_poly(PackedVector2Array([Vector2(-50, -16), Vector2(-4, -18), Vector2(24, -26), Vector2(32, -18), Vector2(14, -6), Vector2(-24, -8)]), c1)
	draw_line(Vector2(-40, -13), Vector2(24, -21), c3, 3.0, true)
	_poly(PackedVector2Array([Vector2(-48, -19), Vector2(-10, -21), Vector2(-8, -16), Vector2(-44, -14)]), Color("1f2229"))
	_poly(PackedVector2Array([Vector2(-36, -12), Vector2(-70, -8), Vector2(-68, -3), Vector2(-34, -6)]), c1)

func _draw_lunar(c1: Color, c2: Color, c3: Color, metal: Color) -> void:
	_rod(rear_hub, Vector2(-10, 4), 6, c3)
	_shock(rear_hub.lerp(Vector2(-10, 4), 0.45), Vector2(-18, -12), Color("ff7a1a"))
	_fork(Vector2(28, -22), front_hub, c3)
	_rod(Vector2(28, -22), Vector2(18, -32), 4, c3)
	# thruster with a flame when on throttle
	var fl := 10.0 + 8.0 * sin(flame_t * 30.0) + throttle * 14.0
	draw_colored_polygon(PackedVector2Array([Vector2(-60, -14), Vector2(-60 - fl, -9), Vector2(-60, -4)]), Color(1.0, 0.6, 0.1, 0.9))
	draw_colored_polygon(PackedVector2Array([Vector2(-60, -12), Vector2(-60 - fl * 0.6, -9), Vector2(-60, -6)]), Color(1.0, 0.95, 0.6))
	_round_rect(Rect2(-64, -18, 18, 18), 5, metal)
	_poly(PackedVector2Array([Vector2(-48, -14), Vector2(-4, -20), Vector2(24, -24), Vector2(34, -14), Vector2(16, 2), Vector2(-20, 0)]), c1)
	draw_line(Vector2(-40, -10), Vector2(26, -18), c2, 4.0, true)
	_poly(PackedVector2Array([Vector2(-44, -18), Vector2(-8, -22), Vector2(-6, -16), Vector2(-40, -13)]), Color("1f2229"))
	_rod(Vector2(-30, -14), Vector2(-36, -44), 2, metal)
	draw_circle(Vector2(-36, -46), 4.0, Color(1, 0.3, 0.3) if fmod(flame_t, 1.0) < 0.5 else Color(0.5, 0.1, 0.1))
