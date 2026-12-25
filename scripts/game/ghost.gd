extends Node2D
class_name GhostBike
## Translucent replay of the best run (samples at 30 Hz: x, y, rot).

var data: PackedFloat32Array
var frames := 0
var art: BikeArt
var wr: WheelArt
var wf: WheelArt

func setup(d: PackedFloat32Array, bdef: Dictionary) -> void:
	data = d
	frames = data.size() / 3
	modulate = Color(0.75, 0.9, 1.0, 0.38)
	z_index = -2
	art = ArtFactory.bike(bdef)
	add_child(art)
	wr = ArtFactory.wheel(bdef)
	wr.position = Bike.REAR
	art.add_child(wr)
	wf = ArtFactory.wheel(bdef)
	wf.position = Bike.FRONT
	art.add_child(wf)
	var lbl := Label.new()
	lbl.text = "BEST"
	lbl.label_settings = UI.ls(18, Color.WHITE, 6)
	lbl.position = Vector2(-30, -150)   # above the rider's helmet, not behind it
	art.add_child(lbl)

func set_time(t: float) -> void:
	if frames < 2:
		return
	var f := t * 30.0
	var i := int(f)
	if i >= frames - 1:
		visible = false
		return
	visible = true
	var k := f - i
	var a := Vector2(data[i * 3], data[i * 3 + 1])
	var b := Vector2(data[i * 3 + 3], data[i * 3 + 4])
	art.position = a.lerp(b, k)
	art.rotation = lerp_angle(data[i * 3 + 2], data[i * 3 + 5], k)
	wr.rotation = t * 30.0
	wf.rotation = t * 30.0
