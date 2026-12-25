extends RiderArt
class_name SpriteRiderArt
## Rendered rider. Reads the same RiderPose as the classic art (it extends
## RiderArt) and moves rendered limb parts about the pose joints. Never touches
## hitboxes: bike.gd computes those from the pose data.

const FAR_TINT := Color(0.62, 0.62, 0.7)

var _id := ""
var _rest := {}
var _limbs := {}
var _glove: Sprite2D
var _glove_far: Sprite2D
var _boot: Sprite2D
var _head: Sprite2D
var _rest_o := {}
var _face: Face

func setup(d: Dictionary, grip_pos := Vector2(22, -32)) -> void:
	def = d
	grip = grip_pos
	_id = "rider." + d.id
	_rest = ArtRig.rider_rest(RiderPose.new().grip)
	for c in get_children():
		c.free()
	_limbs.clear()
	var r := _rest
	# far arm first (in shadow), then leg, torso, near arm, head: same order as the classic art
	_limbs.far_upper = _add_limb("upper_arm", r.sh, r.el, FAR_TINT)
	_limbs.far_fore = _add_limb("forearm", r.el, r.g, FAR_TINT)
	_glove_far = _fixed("glove", FAR_TINT)
	_limbs.thigh = _add_limb("thigh", r.hip, r.kn)
	_limbs.shin = _add_limb("shin", r.kn, r.pg + Vector2(0, -5))
	_boot = _fixed("boot")
	_limbs.torso = _add_limb("torso", r.hip, r.sh)
	_limbs.upper = _add_limb("upper_arm", r.sh, r.el)
	_limbs.fore = _add_limb("forearm", r.el, r.g)
	_glove = _fixed("glove")
	_head = _fixed("head")
	_face = Face.new()
	_face.art = self
	add_child(_face)
	_update()

func _add_limb(part_name: String, a: Vector2, b: Vector2, tint := Color.WHITE) -> SpriteLimb:
	var l := SpriteLimb.make(_id, part_name, a, b)
	l.modulate = tint
	add_child(l)
	return l

func _fixed(part_name: String, tint := Color.WHITE) -> Sprite2D:
	var s := ArtFactory.sprite(_id, part_name)
	s.modulate = tint
	_rest_o[s] = s.position
	add_child(s)
	return s

func _place(s: Sprite2D, rest_anchor: Vector2, now: Vector2) -> void:
	s.position = _rest_o[s] + (now - rest_anchor)

func _process(delta: float) -> void:
	super._process(delta)
	_update()

func queue_redraw_pose() -> void:
	_update()

func _update() -> void:
	if _head == null:
		return
	var j := pose.visual_joints()
	var r := _rest
	_limbs.far_upper.follow(j.sh_far, j.el_far)
	_limbs.far_fore.follow(j.el_far, j.g_far)
	_place(_glove_far, r.g, j.g_far)
	_limbs.thigh.follow(j.hip, j.kn)
	_limbs.shin.follow(j.kn, j.pg + Vector2(0, -5))
	_place(_boot, r.pg, j.pg)
	_limbs.torso.follow(j.hip, j.sh)
	_limbs.upper.follow(j.sh, j.el)
	_limbs.fore.follow(j.el, j.g)
	_place(_glove, r.g, j.g)
	_place(_head, r.hd, j.hd)
	_face.position = j.hd
	_face.queue_redraw()

func _draw() -> void:
	pass


## Live details on top of the rendered head: Pip's propeller, Nova's scan line and the
## animated bits of costume heads.
class Face extends Node2D:
	var art: SpriteRiderArt
	func _draw() -> void:
		var kind: String = art.def.get("head", "")
		var t := art._t
		match kind:
			"":
				if art.def.id == "pip":
					# the blades swing round: seen from the side they stretch and shrink
					var w := cos(t * 16.0) * 13.0
					var ink := Color("17171f")
					draw_line(Vector2(-w, -20.5), Vector2(w, -20.5), ink, 6.4)
					draw_line(Vector2(-w, -20.5), Vector2(0, -20.5), Color("3ec7ff"), 3.8)
					draw_line(Vector2(0, -20.5), Vector2(w, -20.5), Color("ffe14d"), 3.8)
					draw_circle(Vector2(0, -20.8), 3.0, ink)
					draw_circle(Vector2(0, -20.8), 1.8, Color("ff4d4d"))
				elif art.def.id == "nova":
					var x := 5.0 + fmod(t * 0.7, 1.0) * 10.0
					draw_line(Vector2(x, -5.6), Vector2(x - 0.8, -0.4), Color(1, 1, 1, 0.75), 1.6)
			"skull":
				for i in 5:
					var x := -10.0 + i * 5.0
					var h := 14.0 + 6.0 * sin(t * 14.0 + i * 1.7)
					draw_colored_polygon(PackedVector2Array([Vector2(x - 5, -9), Vector2(x + 1, -9 - h), Vector2(x + 6, -9)]), Color(1.0, 0.48, 0.1, 0.9))
					draw_colored_polygon(PackedVector2Array([Vector2(x - 3, -9), Vector2(x + 1, -9 - h * 0.6), Vector2(x + 4, -9)]), Color(1.0, 0.82, 0.25))
				draw_circle(Vector2(5, -1), 1.3, Color("ff4d6d"))
			"robot":
				draw_circle(Vector2(0, -21.5), 4.4, Color("17171f"))
				draw_circle(Vector2(0, -21.5), 3.1, Color("ff4d6d") if fmod(t, 1.0) < 0.5 else Color("7a1f2f"))
				if fmod(t, 3.2) < 0.14:   # its eyes blink
					draw_rect(Rect2(1.4, -4.4, 12.2, 5.2), Color("0b6d86"))
			"ninja":
				for q in [[-3.2, -8.0, 27.0, 9.0], [-1.6, 3.0, 25.0, 8.0]]:
					var tail := PackedVector2Array([Vector2(-15, q[0]), Vector2(-20, lerpf(q[0], q[1], 0.35) + sin(t * q[3] + 1.4) * 1.8), Vector2(-q[2], q[1] + sin(t * q[3]) * 3.4)])
					draw_polyline(tail, Color("17171f"), 6.6, true)
					draw_polyline(tail, Color("ff3b30"), 4.0, true)
