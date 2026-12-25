extends Node2D
## Renders the launcher icons from the in-game art: `--make-icons=<dir>` (needs a window).

var out_dir := ""
var _frames := 0
var vp: SubViewport

func _ready() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(432, 432)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var root := Node2D.new()
	vp.add_child(root)
	root.add_child(Bg.new())
	var holder := Node2D.new()
	holder.position = Vector2(220, 250)
	holder.scale = Vector2(1.9, 1.9)
	holder.rotation = -0.32
	root.add_child(holder)
	var bdef := Db.bike("dusty")
	var art := ArtFactory.bike(bdef)
	holder.add_child(art)
	var r := ArtFactory.rider(Db.rider("max"), Vector2(22, -33))
	r.lean = 0.6
	holder.add_child(r)
	for p in [Bike.REAR, Bike.FRONT]:
		var w := ArtFactory.wheel(bdef)
		w.position = p
		holder.add_child(w)

func _process(_d: float) -> void:
	_frames += 1
	if _frames == 6:
		var img := vp.get_texture().get_image()
		img.save_png(out_dir + "/icon_432.png")
		var i192 := img.duplicate()
		i192.resize(192, 192, Image.INTERPOLATE_LANCZOS)
		i192.save_png(out_dir + "/icon_192.png")
		var i512 := img.duplicate()
		i512.resize(512, 512, Image.INTERPOLATE_LANCZOS)
		i512.save_png(out_dir + "/icon_512.png")
		print("ICONS saved to ", out_dir)
		get_tree().quit()


class Bg extends Node2D:
	func _draw() -> void:
		# sunset sky disc + speed streaks; full-bleed so adaptive masks crop nicely
		var c := Vector2(216, 216)
		for i in 24:
			var t := i / 23.0
			draw_rect(Rect2(0, t * 432, 432, 19), Color("ff9a3c").lerp(Color("ff4d6d"), t))
		draw_circle(c + Vector2(40, -30), 120, Color(1, 0.92, 0.55, 0.9))
		for i in 5:
			var y := 150 + i * 34.0
			draw_line(Vector2(20, y), Vector2(120 - i * 10, y), Color(1, 1, 1, 0.55), 10)
		draw_rect(Rect2(0, 330, 432, 102), Color("7a3a1f"))
		draw_rect(Rect2(0, 330, 432, 14), Color("ffb347"))
