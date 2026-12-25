extends Node2D
class_name SpriteLimb
## One rendered part that follows a bone from joint A to joint B.
##
## The part was rendered in the rest pose (A0 -> B0). Each frame the holder is
## put at A, turned to the bone angle and optionally stretched along the bone,
## while the image inside keeps its rest offset, so it lines up exactly at rest.

var a0 := Vector2.ZERO
var b0 := Vector2.RIGHT
var stretch := true
var spr: Sprite2D

static func make(asset_id: String, part_name: String, rest_a: Vector2, rest_b: Vector2, do_stretch := true) -> SpriteLimb:
	var l := SpriteLimb.new()
	l.a0 = rest_a
	l.b0 = rest_b
	l.stretch = do_stretch
	l.spr = ArtFactory.sprite(asset_id, part_name)
	var th0 := (rest_b - rest_a).angle()
	l.spr.position = (l.spr.position - rest_a).rotated(-th0)
	l.spr.rotation = -th0
	l.add_child(l.spr)
	l.follow(rest_a, rest_b)
	return l

func follow(a: Vector2, b: Vector2) -> void:
	position = a
	var d := b - a
	rotation = d.angle()
	if stretch:
		var r0 := (b0 - a0).length()
		scale = Vector2(d.length() / r0 if r0 > 0.01 else 1.0, 1.0)
