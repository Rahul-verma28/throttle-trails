extends RefCounted
class_name PropArt
## Rendered obstacle art (assets/art/props/*). A prop keeps its collision shapes
## and logic; it only swaps its drawing for a sprite when rendered art is on.
## Sprites are placed in the prop's own coordinates (rendered around the same
## origin the classic draw code uses), so they cover exactly the same area.

const ASSETS := ["props.core", "props.big"]

static func asset_for(part_name: String) -> String:
	for a in ASSETS:
		if ArtFactory.has_asset(a) and not ArtFactory.part(a, part_name).is_empty():
			return a
	return ""

static func on(part_name: String) -> bool:
	return ArtFactory.rendered_on() and asset_for(part_name) != ""

## Adds the part as a child sprite and returns it, or null in classic mode.
## behind = true draws it under the prop's own _draw (for live flags, text, flames).
static func attach(node: Node, part_name: String, sc := 1.0, behind := false, offset := Vector2.ZERO) -> Sprite2D:
	if not on(part_name):
		return null
	var s := ArtFactory.sprite(asset_for(part_name), part_name)
	s.position = s.position * sc + offset
	s.scale *= sc
	s.set_meta("base_pos", s.position)
	s.set_meta("base_scale", s.scale)
	if behind:
		s.z_index = -1
	node.add_child(s)
	return s
