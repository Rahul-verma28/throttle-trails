extends BikeArt
class_name SpriteBikeArt
## Rendered bike frame. Moving parts (swingarm, shock, fork) follow the hub
## positions bike.gd writes into rear_hub / front_hub, like the classic art.
## Small live effects (lunar flame and light, electric glow) are still drawn.

var _id := ""
var _rig := {}
var _swing: SpriteLimb
var _shock_l: SpriteLimb
var _fork_up: SpriteLimb
var _fork_lo: SpriteLimb
var _back: LiveFx
var _front: LiveFx

func setup(d: Dictionary) -> void:
	def = d
	_id = "bike." + d.id
	_rig = ArtRig.style(d.style)
	for c in get_children():
		c.free()
	_back = LiveFx.new()
	_back.art = self
	_back.front = false
	add_child(_back)
	var pivot: Vector2 = _rig.swing_pivot
	_swing = SpriteLimb.make(_id, "swingarm", pivot, REAR)
	add_child(_swing)
	if _rig.has("shock_top") and ArtFactory.part(_id, "shock").size() > 0:
		_shock_l = SpriteLimb.make(_id, "shock", ArtRig.shock_bottom(d.style, REAR), _rig.shock_top)
		add_child(_shock_l)
	var top: Vector2 = _rig.fork_top
	_fork_up = SpriteLimb.make(_id, "fork_upper", top, FRONT, false)
	add_child(_fork_up)
	_fork_lo = SpriteLimb.make(_id, "fork_lower", FRONT, top, false)
	add_child(_fork_lo)
	add_child(ArtFactory.sprite(_id, "frame"))
	_front = LiveFx.new()
	_front.art = self
	_front.front = true
	add_child(_front)
	_update()

func _process(delta: float) -> void:
	flame_t += delta
	_update()

func _update() -> void:
	if _swing == null:
		return
	_swing.follow(_rig.swing_pivot, rear_hub)
	if _shock_l:
		_shock_l.follow(ArtRig.shock_bottom(def.style, rear_hub), _rig.shock_top)
	_fork_up.follow(_rig.fork_top, front_hub)
	_fork_lo.follow(front_hub, _rig.fork_top)
	if def.style in ["lunar", "electric"]:
		_back.queue_redraw()
		_front.queue_redraw()

func _draw() -> void:
	pass


## Live effects drawn behind (flame) or in front (lights) of the rendered frame.
class LiveFx extends Node2D:
	var art: SpriteBikeArt
	var front := false
	func _draw() -> void:
		var st: String = art.def.get("style", "")
		var t := art.flame_t
		if st == "lunar":
			if not front:
				var fl := 10.0 + 8.0 * sin(t * 30.0) + art.throttle * 14.0
				draw_colored_polygon(PackedVector2Array([Vector2(-64, -14), Vector2(-64 - fl, -9), Vector2(-64, -4)]), Color(1.0, 0.6, 0.1, 0.9))
				draw_colored_polygon(PackedVector2Array([Vector2(-64, -12), Vector2(-64 - fl * 0.6, -9), Vector2(-64, -6)]), Color(1.0, 0.95, 0.6))
			else:
				var on := fmod(t, 1.0) < 0.5
				draw_circle(Vector2(-36, -46), 4.5, Color(0.09, 0.09, 0.13))
				draw_circle(Vector2(-36, -46), 3.2, Color(1, 0.3, 0.3) if on else Color(0.5, 0.1, 0.1))
		elif st == "electric" and front:
			var c3: Color = art.def.c3
			var glow := 0.6 + 0.4 * sin(t * 4.0)
			for i in 4:
				draw_rect(Rect2(-13 + i * 7, 0, 5, 8), Color(c3, glow))
