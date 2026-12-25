extends RefCounted
class_name RiderPose
## The rider's pose, as plain data and maths: no drawing.
##
## One RiderPose is shared by the bike (crash hitboxes), the rider art (classic
## procedural or rendered sprites) and the ragdoll. Art only ever READS it, so a
## new look can never move a hitbox.
##
## Hitboxes use the input lean and the landing crouch only. The visual-only
## acceleration lean (`drive`) and trick poses live in visual_joints().

var lean := 0.0       # -1 back .. 1 forward (smoothed input lean)
var crouch := 0.0     # 0..1 landing squash
var cheer := 0.0      # 0..1 arm up
var drive := 0.0      # -1 braking / wheelie .. 1 hard acceleration (visual only)
var trick := ""       # "", superman, heel, nohands, cancan, nothing, rocksolid (visual only)
var trick_k := 0.0    # 0..1 blend into the trick pose (visual only)
var grip := Vector2(22, -32)
var hip := Vector2(-14, -18)
var peg := Vector2(2, 8)

const THIGH := 20.0
const SHIN := 21.0
const UPPER_ARM := 17.0
const FOREARM := 18.0

# --- hitbox pose ---------------------------------------------------------------
func head_pos() -> Vector2:
	return head_at(lean)

func torso_mid() -> Vector2:
	return (hip + shoulder()) * 0.5

func shoulder(l := INF) -> Vector2:
	if l == INF:
		l = lean
	return hip + Vector2(12 + l * 13 - crouch * 2, -30 + crouch * 7 + maxf(l, 0.0) * 5)

func head_at(l: float) -> Vector2:
	return shoulder(l) + Vector2(6 + l * 5, -17 + crouch * 2)

static func ik(a: Vector2, b: Vector2, l1: float, l2: float, bend: float) -> Vector2:
	var d := b - a
	var dist := clampf(d.length(), 0.01, l1 + l2 - 0.01)
	var cos_a := (l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist)
	var ang := acos(clampf(cos_a, -1.0, 1.0))
	return a + d.normalized().rotated(ang * bend) * l1

# --- drawn pose ----------------------------------------------------------------
## Every joint of the drawn rider in rider space: hip, shoulder, head, grip,
## peg, knee, elbow, plus the far arm. Includes drive lean, tricks and cheer.
func visual_joints() -> Dictionary:
	var vl := clampf(lean + drive * 0.45, -1.2, 1.3)
	var hp0 := hip + Vector2(-drive * 2.0, 0)
	var pg := peg
	var sh := shoulder(vl)
	var hd := head_at(vl)
	var g := grip
	var k := trick_k
	if k > 0.0:
		match trick:
			"superman":
				# body stretched flat behind the bars, legs flying back
				pg = peg.lerp(Vector2(-50, -30), k)
				hp0 = hip.lerp(hip + Vector2(-2, -14), k)
				sh = sh.lerp(hp0 + Vector2(30, -14), k)
				hd = sh + Vector2(8, -12)
			"heel":
				# feet kicked up over the bars, body leaning back
				hp0 = hip.lerp(hip + Vector2(-6, -10), k)
				pg = peg.lerp(hp0 + Vector2(38, -16), k)
				sh = sh.lerp(hp0 + Vector2(-6, -30), k)
				hd = sh + Vector2(2, -17)
			"nohands":
				g = g.lerp(sh + Vector2(-2, -36), k)
			"cancan":
				# one leg swung straight out over the front wheel
				hp0 = hip.lerp(hip + Vector2(-4, -6), k)
				pg = peg.lerp(hp0 + Vector2(40, 4), k)
				sh = sh.lerp(hp0 + Vector2(-2, -31), k)
				hd = sh + Vector2(5, -17)
			"nothing":
				# hands up AND feet off: arms high, legs trailing
				hp0 = hip.lerp(hip + Vector2(0, -8), k)
				g = g.lerp(sh + Vector2(4, -36), k)
				pg = peg.lerp(hp0 + Vector2(-30, 14), k)
			"rocksolid":
				# whole body lifted flat above the bike, hands still on the bars
				hp0 = hip.lerp(hip + Vector2(-10, -38), k)
				sh = sh.lerp(g + Vector2(-4, -12), k)
				hd = sh + Vector2(12, -8)
				pg = peg.lerp(hp0 + Vector2(-40, -4), k)
	var knee := hp0 + Vector2(24, 8 - crouch * 4)
	if cheer > 0.0:
		g = g.lerp(sh + Vector2(6, -34), cheer)
	var sh_far := sh + Vector2(-2, 1)
	var g_far := g + Vector2(-2, 1)
	var el_far := ik(sh_far, g_far, UPPER_ARM, FOREARM, 1.0)
	var bend := 1.0 if k >= 0.5 and trick in ["superman", "rocksolid"] else -1.0
	var kn := ik(hp0, pg, THIGH, SHIN, bend)
	if (kn - knee).length() > 30 and k <= 0.0:
		kn = knee
	var el := ik(sh, g, UPPER_ARM, FOREARM, 1.0)
	return {"hip": hp0, "sh": sh, "hd": hd, "g": g, "pg": pg, "kn": kn, "el": el,
		"sh_far": sh_far, "g_far": g_far, "el_far": el_far}
