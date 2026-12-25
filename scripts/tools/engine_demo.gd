extends Node
## Plays every engine through the same short ride, for recording and checking the sound:
##   godot --path . --resolution 64x64 --fixed-fps 30 --write-movie OUT.avi res://scripts/tools/engine_demo.tscn
const RIDE := 10.0
var _t := 0.0
var _i := -1
var _v := 0.0

func _process(delta: float) -> void:
	var styles := ["dirt", "scooter", "chopper", "racer", "electric"]
	var i := int(_t / RIDE)
	if i >= styles.size():
		Sfx.shutdown()
		get_tree().quit()
		return
	if i != _i:
		_i = i
		_v = 0.0
		Sfx.engine(true, styles[i])
	var t := fmod(_t, RIDE)
	# 1.5 s idle, flat out for 5 s, a jump with the gas held, then coast down
	var gas := 1.0 if t > 1.5 and t < 7.6 else 0.0
	var air := t > 6.5 and t < 7.6
	if not air:
		_v = move_toward(_v, 1.0 if gas > 0.0 else 0.0, delta * (0.42 * (1.15 - _v) if gas > 0.0 else 0.33))
	Sfx.engine_set(_v, gas, air)
	if t > RIDE - 0.25:
		Sfx.engine(false)
	_t += delta
