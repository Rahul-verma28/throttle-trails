extends WheelArt
class_name SpriteWheelArt
## Rendered wheel. Rotates with its parent body like WheelArt; above a spin
## speed it cross-fades to a motion-blurred render.

var asset := ""
var _sharp: Sprite2D
var _blur: Sprite2D
var _last_rot := 0.0
var _spin := 0.0

func setup(r: float, rim_col: Color, hub_col: Color, studded := false) -> void:
	super.setup(r, rim_col, hub_col, studded)
	for c in get_children():
		c.free()
	_sharp = ArtFactory.sprite(asset, "wheel")
	_blur = ArtFactory.sprite(asset, "wheel_blur")
	_blur.modulate.a = 0.0
	add_child(_sharp)
	add_child(_blur)

func _process(delta: float) -> void:
	if delta <= 0.0 or _blur == null:
		return
	var r := global_rotation
	var w := absf(wrapf(r - _last_rot, -PI, PI)) / delta
	_last_rot = r
	_spin = lerpf(_spin, w, minf(1.0, delta * 10.0))
	var k := clampf((_spin - 9.0) / 12.0, 0.0, 1.0)
	_blur.modulate.a = k
	_sharp.modulate.a = 1.0 - k * 0.85

func _draw() -> void:
	pass
