extends RefCounted
class_name ArtRig
## The "rig contract" between the game and the Blender art pipeline.
##
## Anchor points per bike style, in chassis space (game units, y down). They are
## the same numbers the classic BikeArt draws with. `scripts/tools/dump_rig.gd`
## writes them, plus the rider's rest pose from RiderPose, to
## assets/art/rig.json; tools/blender reads that file and models every part in
## exactly these coordinates, so rendered art lines up with the physics.

const REAR := Vector2(-46, 18)
const FRONT := Vector2(46, 18)
const WHEEL_R := 21.0
## Rendered atlases are drawn at this many pixels per game unit.
const PX_PER_UNIT := 4.0

const STYLES := {
	"dirt": {"swing_pivot": Vector2(-8, 6), "shock_top": Vector2(-16, -14), "fork_top": Vector2(30, -24), "grip": Vector2(22, -32)},
	"snow": {"swing_pivot": Vector2(-8, 6), "shock_top": Vector2(-16, -14), "fork_top": Vector2(30, -24), "grip": Vector2(22, -32)},
	"scooter": {"swing_pivot": Vector2(-26, 8), "fork_top": Vector2(30, -26), "grip": Vector2(22, -34)},
	"pizza": {"swing_pivot": Vector2(-26, 8), "fork_top": Vector2(30, -26), "grip": Vector2(22, -34)},
	"chopper": {"swing_pivot": Vector2(-14, 8), "fork_top": Vector2(22, -36), "grip": Vector2(8, -42)},
	"racer": {"swing_pivot": Vector2(-6, 6), "shock_top": Vector2(-14, -12), "fork_top": Vector2(28, -16), "grip": Vector2(24, -26)},
	"electric": {"swing_pivot": Vector2(-10, 6), "shock_top": Vector2(-18, -12), "fork_top": Vector2(28, -24), "grip": Vector2(22, -32)},
	"lunar": {"swing_pivot": Vector2(-10, 4), "shock_top": Vector2(-18, -12), "fork_top": Vector2(28, -22), "grip": Vector2(22, -32)},
}

## Length of the fixed upper fork tube and the sliding lower leg.
const FORK_UPPER := 26.0
const FORK_LOWER := 24.0

static func style(s: String) -> Dictionary:
	return STYLES.get(s, STYLES.dirt)

static func grip_for(s: String) -> Vector2:
	return style(s).grip

## Where the shock meets the swingarm, for a given rear hub position.
static func shock_bottom(s: String, rear_hub: Vector2) -> Vector2:
	return rear_hub.lerp(style(s).swing_pivot, 0.45)

## Rest pose of the rider (lean 0, no crouch, no trick) for a grip point.
static func rider_rest(grip: Vector2) -> Dictionary:
	var p := RiderPose.new()
	p.grip = grip
	return p.visual_joints()
