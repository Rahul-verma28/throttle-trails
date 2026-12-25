extends Node2D
class_name WheelArt
## Tyre with tread, rim and spokes. Rotates with its parent wheel body.

var radius := 21.0
var rim := Color("c9ced9")
var hub := Color("ff7a1a")
var studs := false

func setup(r: float, rim_col: Color, hub_col: Color, studded := false) -> void:
	radius = r
	rim = rim_col
	hub = hub_col
	studs = studded
	queue_redraw()

func _draw() -> void:
	var tyre := Color("1d1e25")
	var out := Color(0.05, 0.05, 0.07)
	# chunky knobs sticking out of the tyre
	for i in 18:
		var a := TAU * i / 18.0
		var d := Vector2(cos(a), sin(a))
		var t := Vector2(-d.y, d.x)
		var c := d * (radius - 1.0)
		var w := 3.2 if i % 2 == 0 else 2.4
		var pts := PackedVector2Array([c - t * w, c + t * w, c + t * (w - 0.6) + d * 4.0, c - t * (w - 0.6) + d * 4.0])
		draw_colored_polygon(pts, out if not studs else Color("dfe8f5"))
	draw_circle(Vector2.ZERO, radius + 1.0, out)
	draw_circle(Vector2.ZERO, radius - 0.5, tyre)
	# sidewall sheen
	draw_arc(Vector2.ZERO, radius - 3.0, PI * 1.1, PI * 1.6, 10, Color(1, 1, 1, 0.12), 3.0, true)
	draw_arc(Vector2.ZERO, radius - 5.5, 0, TAU, 32, Color("2c2e38"), 2.0, true)
	# metallic rim: dark rim body, bright lip, shaded underside
	draw_circle(Vector2.ZERO, radius * 0.7, out)
	draw_circle(Vector2.ZERO, radius * 0.66, rim)
	draw_arc(Vector2.ZERO, radius * 0.62, PI * 0.1, PI * 0.9, 12, rim.darkened(0.35), 2.5, true)
	draw_arc(Vector2.ZERO, radius * 0.62, PI * 1.1, PI * 1.9, 12, rim.lightened(0.5), 1.8, true)
	draw_circle(Vector2.ZERO, radius * 0.56, Color(0.1, 0.1, 0.14))
	# laced spokes
	for i in 12:
		var a := TAU * i / 12.0
		var a2 := a + (0.35 if i % 2 == 0 else -0.35)
		draw_line(Vector2(cos(a2), sin(a2)) * 4.5, Vector2(cos(a), sin(a)) * radius * 0.57, Color("d5dae3"), 1.3, true)
	# brake disc
	draw_circle(Vector2.ZERO, 7.5, Color("8b93a3"))
	for i in 6:
		var a := TAU * i / 6.0
		draw_circle(Vector2(cos(a), sin(a)) * 5.4, 1.1, Color(0.1, 0.1, 0.14))
	draw_circle(Vector2.ZERO, 4.0, hub)
	draw_circle(Vector2.ZERO, 1.6, Color(0.1, 0.1, 0.12))
