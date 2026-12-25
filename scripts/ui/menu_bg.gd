extends Node2D
class_name MenuBg
## Living menu background: world backdrop scrolling past a "treadmill" bike.

var theme: Dictionary
var cam: Camera2D
var ground: Node2D
var showcase: Node2D
var bike_art: BikeArt
var rider_art: RiderArt
var wheels: Array = []
var speed := 120.0
var show_bike := true
var bike_pos := Vector2(380, 560)
var bike_scale := 2.0
var _t := 0.0

func build(th: Dictionary, with_bike := true) -> void:
	theme = th
	show_bike = with_bike
	var bd := Backdrop.new()
	bd.build(theme)
	add_child(bd)
	cam = Camera2D.new()
	cam.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	cam.position = Vector2(0, -360)
	add_child(cam)
	cam.make_current()
	ground = Ground.new()
	ground.theme = theme
	add_child(ground)
	showcase = Node2D.new()
	add_child(showcase)
	if show_bike:
		refresh_bike()

func refresh_bike() -> void:
	for c in showcase.get_children():
		c.queue_free()
	wheels.clear()
	var bdef := Db.bike(Save.data.bike)
	var rdef := Db.rider(Save.data.rider)
	var root := Node2D.new()
	root.scale = Vector2(bike_scale, bike_scale)
	showcase.add_child(root)
	bike_art = ArtFactory.bike(bdef)
	root.add_child(bike_art)
	rider_art = ArtFactory.rider(rdef, Vector2(8, -42) if bdef.style == "chopper" else (Vector2(24, -26) if bdef.style == "racer" else Vector2(22, -33)))
	if rdef.get("small", false):
		rider_art.scale = Vector2(0.88, 0.88)
		rider_art.position = Vector2(-2, -2)
	root.add_child(rider_art)
	for p in [Bike.REAR, Bike.FRONT]:
		var w := ArtFactory.wheel(bdef)
		w.position = p
		root.add_child(w)
		wheels.append(w)

func _process(delta: float) -> void:
	_t += delta
	var vp := get_viewport_rect().size
	cam.position.x += speed * delta
	cam.zoom = Vector2.ONE * (vp.y / 720.0)
	ground.position.x = cam.position.x
	ground.scroll = cam.position.x
	ground.queue_redraw()
	showcase.position = Vector2(cam.position.x + bike_pos.x, 283.0 - 39.0 * bike_scale)
	if show_bike and bike_art:
		showcase.position.y += sin(_t * 9.0) * 1.5
		showcase.rotation = sin(_t * 2.3) * 0.015
		for w in wheels:
			w.rotation += speed / Bike.WHEEL_R * delta
		bike_art.throttle = 0.5
		rider_art.queue_redraw()


class Ground extends Node2D:
	var theme: Dictionary
	var scroll := 0.0
	func _draw() -> void:
		var top := 600.0 - 360.0 + 39.0 * 0.0
		var y := 643.0 - 360.0
		var w := 4000.0
		draw_rect(Rect2(-200, y, w, 1200), theme.g_body)
		draw_rect(Rect2(-200, y, w, 24), theme.g_edge)
		draw_rect(Rect2(-200, y, w, 8), theme.g_top)
		var step := 90.0
		var off := fmod(scroll, step)
		var x := -200.0 - off
		while x < w:
			draw_rect(Rect2(x, y + 50, 26, 8), Color(theme.g_dark, 0.5))
			draw_rect(Rect2(x + 45, y + 90, 18, 6), Color(theme.g_dark, 0.35))
			x += step
		var _t := top
