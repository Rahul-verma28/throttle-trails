extends Node2D
class_name Ragdoll
## Floppy cartoon rider thrown off the bike on a crash.

const OUT := Color(0.09, 0.09, 0.13)

var parts: Dictionary = {}
var def: Dictionary
var _t := 0.0
var head: RigidBody2D
var _rid := ""
var _sprites := false
var _rest := {}
var _s := 1.0

func spawn(rider: RiderArt, xf: Transform2D, vel: Vector2, angvel: float, gscale: float) -> void:
	spawn_pose(rider.pose, rider.def, rider.position, rider.scale.x, xf, vel, angvel, gscale)

## Built from the pose data, so any rider art style gets the same ragdoll.
func spawn_pose(pose: RiderPose, rider_def: Dictionary, offset: Vector2, s: float, xf: Transform2D, vel: Vector2, angvel: float, gscale: float) -> void:
	def = rider_def
	var rxf := xf * Transform2D(0, Vector2(s, s), 0, offset)
	var sh := pose.shoulder()
	var hp := pose.hip
	var hd := pose.head_pos()
	var kn := RiderPose.ik(hp, pose.peg, RiderPose.THIGH, RiderPose.SHIN, -1.0)
	var el := RiderPose.ik(sh, pose.grip, RiderPose.UPPER_ARM, RiderPose.FOREARM, 1.0)
	var suit: Color = def.suit
	_rid = "rider." + str(def.get("id", ""))
	_sprites = ArtFactory.use_rendered(_rid)
	_rest = ArtRig.rider_rest(RiderPose.new().grip)
	_s = s
	parts.torso = _part(rxf * hp, rxf * sh, 9 * s, suit, vel, angvel, gscale, 0.5, ["torso", "hip", "sh"])
	head = _ball(rxf * hd, 13 * s, vel, gscale)
	parts.head = head
	parts.uarm = _part(rxf * sh, rxf * el, 4.5 * s, suit, vel, angvel, gscale, 0.12, ["upper_arm", "sh", "el"])
	parts.farm = _part(rxf * el, rxf * pose.grip, 4.0 * s, suit, vel, angvel, gscale, 0.1, ["forearm", "el", "g", "glove"])
	parts.thigh = _part(rxf * hp, rxf * kn, 6 * s, suit, vel, angvel, gscale, 0.2, ["thigh", "hip", "kn"])
	parts.shin = _part(rxf * kn, rxf * pose.peg, 5 * s, suit, vel, angvel, gscale, 0.16, ["shin", "kn", "pg", "boot"])
	_join(parts.torso, head, rxf * (sh + (hd - sh) * 0.45))
	_join(parts.torso, parts.uarm, rxf * sh)
	_join(parts.uarm, parts.farm, rxf * el)
	_join(parts.torso, parts.thigh, rxf * hp)
	_join(parts.thigh, parts.shin, rxf * kn)

func _part(a: Vector2, b: Vector2, r: float, col: Color, vel: Vector2, angvel: float, gscale: float, m: float, spr := []) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.position = (a + b) * 0.5
	body.rotation = (b - a).angle()
	body.mass = m
	body.gravity_scale = gscale
	body.collision_layer = 32
	body.collision_mask = 1
	body.linear_velocity = vel + Vector2(randf_range(-60, 60), randf_range(-180, -60))
	body.angular_velocity = angvel + randf_range(-4, 4)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.7
	pm.bounce = 0.25
	body.physics_material_override = pm
	var cs := CollisionShape2D.new()
	var cap := CapsuleShape2D.new()
	cap.radius = r
	cap.height = maxf((b - a).length() + r * 2.0, r * 2.2)
	cs.shape = cap
	cs.rotation = PI / 2
	body.add_child(cs)
	if _sprites and spr.size() >= 3:
		_sprite_limb(body, spr, (b - a).length())
	else:
		var art := LimbArt.new()
		art.len = (b - a).length()
		art.r = r
		art.col = col
		body.add_child(art)
	add_child(body)
	return body

## Rendered limb on a ragdoll body: the rest bone is mapped onto the body's
## x axis, centred, so it lines up with the capsule.
func _sprite_limb(body: Node2D, spr: Array, length: float) -> void:
	var holder := Node2D.new()
	holder.scale = Vector2(_s, _s)
	body.add_child(holder)
	var a0: Vector2 = _rest[spr[1]]
	var b0: Vector2 = _rest[spr[2]]
	if spr[0] == "shin":
		b0 += Vector2(0, -5)
	var l := SpriteLimb.make(_rid, spr[0], a0, b0)
	var half := length / _s * 0.5
	l.follow(Vector2(-half, 0), Vector2(half, 0))
	holder.add_child(l)
	if spr.size() > 3:
		# glove / boot ride at the far end of the bone, kept upright to the limb
		var sp := ArtFactory.sprite(_rid, spr[3])
		var th0 := (b0 - a0).angle()
		sp.position = (sp.position - b0).rotated(-th0) + Vector2(half, 0)
		sp.rotation = -th0
		holder.add_child(sp)

func _ball(p: Vector2, r: float, vel: Vector2, gscale: float) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.position = p
	body.mass = 0.15
	body.gravity_scale = gscale
	body.collision_layer = 32
	body.collision_mask = 1
	body.linear_velocity = vel + Vector2(0, -150)
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.35
	body.physics_material_override = pm
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = r
	cs.shape = c
	body.add_child(cs)
	if _sprites:
		var sp := ArtFactory.sprite(_rid, "head")
		sp.position = (sp.position - _rest.hd) * _s
		sp.scale *= _s
		body.add_child(sp)
	var art := HeadArt.new()
	art.def = def
	art.r = r
	art.draw_head = not _sprites
	body.add_child(art)
	add_child(body)
	return body

func _join(a: RigidBody2D, b: RigidBody2D, at: Vector2) -> void:
	var j := PinJoint2D.new()
	j.position = at
	j.disable_collision = true
	j.softness = 0.2
	add_child(j)
	j.node_a = j.get_path_to(a)
	j.node_b = j.get_path_to(b)

func head_pos() -> Vector2:
	return head.global_position if head else global_position


class LimbArt extends Node2D:
	var len := 20.0
	var r := 5.0
	var col := Color.BLUE
	func _draw() -> void:
		var a := Vector2(-len * 0.5, 0)
		var b := Vector2(len * 0.5, 0)
		draw_line(a, b, Ragdoll.OUT, r * 2 + 3.5, true)
		draw_circle(a, r + 1.75, Ragdoll.OUT)
		draw_circle(b, r + 1.75, Ragdoll.OUT)
		draw_line(a, b, col, r * 2, true)
		draw_circle(a, r, col)
		draw_circle(b, r, col)

class HeadArt extends Node2D:
	var def: Dictionary
	var r := 13.0
	var _t := 0.0
	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
	var draw_head := true
	func _draw() -> void:
		if draw_head:
			draw_circle(Vector2.ZERO, r + 2, Ragdoll.OUT)
			draw_circle(Vector2.ZERO, r, def.helmet)
			draw_colored_polygon(PackedVector2Array([Vector2(1, -6), Vector2(13, -4), Vector2(13, 3), Vector2(2, 3)]), def.visor)
		# dizzy eyes (x x)
		for e in [Vector2(6, -1), Vector2(10.5, -1)]:
			draw_line(e + Vector2(-1.6, -1.6), e + Vector2(1.6, 1.6), Color.WHITE, 1.3)
			draw_line(e + Vector2(-1.6, 1.6), e + Vector2(1.6, -1.6), Color.WHITE, 1.3)
		# orbiting stars (drawn upright)
		draw_set_transform(Vector2.ZERO, -get_parent().rotation, Vector2.ONE)
		for i in 3:
			var a := _t * 5.0 + i * TAU / 3.0
			var p := Vector2(cos(a) * 20, -r - 10 + sin(a) * 5)
			_star(p, 5.0, Color("ffd23f"))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	func _star(c: Vector2, rr: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 10:
			var a := -PI / 2 + i * PI / 5
			var q := rr if i % 2 == 0 else rr * 0.45
			pts.append(c + Vector2(cos(a), sin(a)) * q)
		draw_colored_polygon(pts, col)
