extends Node2D
class_name RiderArt
## Rider sitting on the bike, drawn in chassis space. Pose follows lean/crouch.

const OUT := Color(0.09, 0.09, 0.13)

var def: Dictionary = {}
## Shared pose data (see rider_pose.gd). The bike hands its own RiderPose in, so
## hitboxes and art read the same numbers; menus get a private one.
var pose := RiderPose.new()
var blink := 0.0
var _t := 0.0

# Pose fields forward to the RiderPose so existing callers keep working.
var lean: float:
	get: return pose.lean
	set(v): pose.lean = v
var crouch: float:
	get: return pose.crouch
	set(v): pose.crouch = v
var cheer: float:
	get: return pose.cheer
	set(v): pose.cheer = v
var drive: float:
	get: return pose.drive
	set(v): pose.drive = v
var trick: String:
	get: return pose.trick
	set(v): pose.trick = v
var trick_k: float:
	get: return pose.trick_k
	set(v): pose.trick_k = v
var grip: Vector2:
	get: return pose.grip
	set(v): pose.grip = v
var hip: Vector2:
	get: return pose.hip
	set(v): pose.hip = v
var peg: Vector2:
	get: return pose.peg
	set(v): pose.peg = v

func setup(d: Dictionary, grip_pos := Vector2(22, -32)) -> void:
	def = d
	grip = grip_pos
	queue_redraw()

## Collision uses the input lean only; the drawn pose adds the acceleration lean on top.
func head_pos() -> Vector2:
	return pose.head_pos()

func torso_mid() -> Vector2:
	return pose.torso_mid()

func _shoulder(l := INF) -> Vector2:
	return pose.shoulder(l)

func _head_at(l: float) -> Vector2:
	return pose.head_at(l)

## Tapered, outlined, cel-shaded limb: base, shadow underside, rim light on top.
func _seg(a: Vector2, b: Vector2, wa: float, wb: float, col: Color, outline := true) -> void:
	var d := b - a
	if d.length() < 0.01:
		return
	var t := d.normalized()
	var n := Vector2(-t.y, t.x)
	if n.y < 0.0:
		n = -n  # n points "down" (shadow side)
	var o := 3.0 if outline else 0.0
	if outline:
		draw_colored_polygon(PackedVector2Array([a - n * (wa * 0.5 + o), b - n * (wb * 0.5 + o), b + n * (wb * 0.5 + o), a + n * (wa * 0.5 + o)]), OUT)
		draw_circle(a, wa * 0.5 + o, OUT)
		draw_circle(b, wb * 0.5 + o, OUT)
	draw_colored_polygon(PackedVector2Array([a - n * wa * 0.5, b - n * wb * 0.5, b + n * wb * 0.5, a + n * wa * 0.5]), col)
	draw_circle(a, wa * 0.5, col)
	draw_circle(b, wb * 0.5, col)
	var sh := col.darkened(0.28)
	draw_colored_polygon(PackedVector2Array([a + n * wa * 0.05, b + n * wb * 0.05, b + n * wb * 0.5, a + n * wa * 0.5]), sh)
	draw_line(a - n * wa * 0.28 + t * 2.0, b - n * wb * 0.28 - t * 2.0, col.lightened(0.35), maxf(1.5, wb * 0.16), true)

func _limb(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	draw_line(a, b, OUT, w + 3.5, true)
	draw_circle(a, (w + 3.5) * 0.5, OUT)
	draw_circle(b, (w + 3.5) * 0.5, OUT)
	draw_line(a, b, col, w, true)
	draw_circle(a, w * 0.5, col)
	draw_circle(b, w * 0.5, col)

static func ik(a: Vector2, b: Vector2, l1: float, l2: float, bend: float) -> Vector2:
	return RiderPose.ik(a, b, l1, l2, bend)

func _process(delta: float) -> void:
	_t += delta
	if def.get("head", "") == "skull":
		queue_redraw()
	blink -= delta
	if blink < -0.12:
		blink = randf_range(2.0, 4.5)

func _draw() -> void:
	if def.is_empty():
		return
	var suit: Color = def.suit
	var suit2: Color = def.suit2
	var dark := suit.darkened(0.3)
	var boot := Color("2a2d38")
	var glove := Color("2b2d36") if suit.get_luminance() > 0.25 else suit2
	var j := pose.visual_joints()
	var hip_d: Vector2 = j.hip
	var pg: Vector2 = j.pg
	var sh: Vector2 = j.sh
	var hd: Vector2 = j.hd
	var g: Vector2 = j.g
	var kn: Vector2 = j.kn
	# far arm (in shadow)
	var el_far: Vector2 = j.el_far
	_seg(j.sh_far, el_far, 9, 7, dark)
	_seg(el_far, j.g_far, 7, 6, dark)
	draw_circle(j.g_far, 6.0, OUT)
	draw_circle(j.g_far, 4.0, glove.darkened(0.3))
	# leg: thigh, shin with knee guard, chunky boot
	_seg(hip_d, kn, 14, 11, suit)
	_seg(kn, pg + Vector2(0, -5), 11, 9, suit)
	var sd := (pg - kn).normalized()
	_seg(kn + sd * 1.0, kn + sd * 10.0, 9, 7, suit2, false)  # knee guard
	var bt := PackedVector2Array([pg + Vector2(-6, -11), pg + Vector2(5, -10), pg + Vector2(7, -2), pg + Vector2(14, 0), pg + Vector2(14, 5), pg + Vector2(-7, 5)])
	var bo := PackedVector2Array(bt)
	bo.append(bt[0])
	draw_colored_polygon(bt, boot)
	draw_polyline(bo, OUT, 3.0, true)
	draw_rect(Rect2(pg + Vector2(-7, 2), Vector2(21, 3)), Color("111318"))
	draw_line(pg + Vector2(-4, -8), pg + Vector2(4, -7), Color(1, 1, 1, 0.35), 2.0, true)
	# torso: tapered jersey with chest protector, stripe and number panel
	var dir := (sh - hip_d).normalized()
	var side := Vector2(-dir.y, dir.x)
	if side.x > 0.0:
		side = -side  # side points to the rider's back
	var chest := sh - dir * 7.0
	var tor := PackedVector2Array([hip_d + side * 8 - dir * 3, hip_d - side * 8 - dir * 3, chest - side * 11, sh - side * 7 + dir * 4, sh + side * 8 + dir * 4, chest + side * 10])
	var to := PackedVector2Array(tor)
	to.append(tor[0])
	draw_colored_polygon(tor, suit)
	draw_polyline(to, OUT, 3.0, true)
	draw_circle(sh, 8.5, OUT)
	draw_circle(sh, 6.0, suit)
	draw_colored_polygon(PackedVector2Array([hip_d + side * 8 - dir * 3, hip_d + side * 1 - dir * 3, chest + side * 2, chest + side * 10]), suit.darkened(0.25))
	draw_line(hip_d - side * 5 + dir * 2, chest - side * 8, suit.lightened(0.3), 2.0, true)
	draw_line(hip_d - side * 1 + dir * 4, chest - side * 2, suit2, 4.0, true)
	draw_colored_polygon(PackedVector2Array([chest - side * 9 + dir * 2, chest - side * 2 + dir * 5, chest - side * 1 - dir * 8, chest - side * 8 - dir * 9]), suit2.darkened(0.1))
	var mid := (hip_d + sh) * 0.5
	if def.design == "flame":
		draw_colored_polygon(PackedVector2Array([mid - dir * 8, mid + side * 6, mid + dir * 10, mid - side * 2]), Color("ffb000"))
	draw_line(hip_d + side * 9 - dir * 1, hip_d - side * 9 - dir * 1, OUT, 4.0, true)  # belt
	# near arm with elbow pad and glove
	var el: Vector2 = j.el
	_seg(sh, el, 10, 8, suit)
	_seg(el, g, 8, 7, suit)
	draw_circle(el, 4.5, OUT)
	draw_circle(el, 3.0, suit.darkened(0.2))
	draw_circle(g, 6.5, OUT)
	draw_circle(g, 4.8, glove)
	draw_circle(g + Vector2(-1.5, -1.5), 1.6, glove.lightened(0.4))
	if def.has("head"):
		_draw_head(hd, def.head)
		return
	# helmet
	var helm: Color = def.helmet
	var helm2: Color = def.helm2
	var r := 13.0
	draw_circle(hd, r + 3.0, OUT)
	draw_circle(hd, r, helm)
	# shadow on the lower back, highlight on top
	draw_arc(hd, r - 3.0, PI * 0.55, PI * 1.05, 10, helm.darkened(0.25), 6.0, true)
	draw_arc(hd + Vector2(-2, -2), r - 4.0, PI * 1.25, PI * 1.6, 8, Color(1, 1, 1, 0.45), 2.5, true)
	# chin guard
	draw_colored_polygon(PackedVector2Array([hd + Vector2(3, 3), hd + Vector2(15, 4), hd + Vector2(12, 12), hd + Vector2(2, 12)]), helm.darkened(0.15))
	match def.design:
		"stripe", "tiger":
			draw_arc(hd, r - 3.0, PI * 1.05, PI * 1.85, 10, helm2, 4.0, true)
			if def.design == "tiger":
				for i in 3:
					var a := PI * (1.15 + i * 0.22)
					draw_line(hd + Vector2(cos(a), sin(a)) * (r - 8), hd + Vector2(cos(a), sin(a)) * r, OUT, 2.5, true)
		"star":
			_star(hd + Vector2(-5, -5), 5.0, helm2)
		"dots":
			for p in [Vector2(-6, -6), Vector2(-1, -10), Vector2(-9, 0)]:
				draw_circle(hd + p, 2.6, helm2)
		"flame":
			draw_colored_polygon(PackedVector2Array([hd + Vector2(-12, 2), hd + Vector2(-4, -12), hd + Vector2(-2, -4), hd + Vector2(4, -13), hd + Vector2(6, -2)]), Color("ffb000"))
		"bolt":
			draw_colored_polygon(PackedVector2Array([hd + Vector2(-8, -10), hd + Vector2(0, -10), hd + Vector2(-3, -4), hd + Vector2(3, -4), hd + Vector2(-8, 6), hd + Vector2(-5, -1), hd + Vector2(-10, -1)]), helm2)
		"astro":
			draw_arc(hd, r + 0.5, 0, TAU, 24, helm2, 2.5, true)
	# motocross peak over the goggles
	var peak := PackedVector2Array([hd + Vector2(-2, -11), hd + Vector2(20, -10), hd + Vector2(17, -5), hd + Vector2(2, -6)])
	var pk := PackedVector2Array(peak)
	pk.append(peak[0])
	draw_colored_polygon(peak, helm2)
	draw_polyline(pk, OUT, 2.5, true)
	# goggles: strap, frame, tinted lens with a glint
	draw_line(hd + Vector2(-12, -2), hd + Vector2(2, -2), OUT, 4.0, true)
	var vis: Color = def.visor
	draw_colored_polygon(PackedVector2Array([hd + Vector2(0, -6), hd + Vector2(15, -5), hd + Vector2(15, 3), hd + Vector2(1, 3)]), OUT)
	draw_colored_polygon(PackedVector2Array([hd + Vector2(2, -4), hd + Vector2(13, -3.5), hd + Vector2(13, 1.5), hd + Vector2(3, 1.5)]), vis)
	draw_line(hd + Vector2(4, -3), hd + Vector2(8, -3), Color(1, 1, 1, 0.7), 1.6, true)
	if blink > 0.0:
		draw_circle(hd + Vector2(6, -0.5), 1.6, Color.WHITE)
		draw_circle(hd + Vector2(10.5, 0), 1.6, Color.WHITE)
	else:
		draw_line(hd + Vector2(4.5, 0), hd + Vector2(12, 0.5), Color.WHITE, 1.2)

func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2 + i * PI / 5
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)


## Costume heads for the character riders.
func _draw_head(hd: Vector2, kind: String) -> void:
	var r := 13.0
	match kind:
		"skull":
			# flaming hair first (behind)
			for i in 5:
				var x := -10.0 + i * 5.0
				var h := 14.0 + 6.0 * sin(_t * 14.0 + i * 1.7)
				draw_colored_polygon(PackedVector2Array([hd + Vector2(x - 5, -6), hd + Vector2(x + 1, -6 - h), hd + Vector2(x + 6, -6)]), Color("ff7a1a"))
				draw_colored_polygon(PackedVector2Array([hd + Vector2(x - 3, -6), hd + Vector2(x + 1, -6 - h * 0.6), hd + Vector2(x + 4, -6)]), Color("ffd23f"))
			draw_circle(hd, r + 2, OUT)
			draw_circle(hd, r, Color("f4f1e8"))
			draw_rect(Rect2(hd + Vector2(2, 6), Vector2(11, 8)), Color("f4f1e8"))
			draw_circle(hd + Vector2(5, -1), 3.6, OUT)
			draw_circle(hd + Vector2(11, -1), 3.2, OUT)
			draw_circle(hd + Vector2(5, -1), 1.3, Color("ff4d6d"))
			for i in 4:
				draw_line(hd + Vector2(3 + i * 3, 9), hd + Vector2(3 + i * 3, 13), OUT, 1.5)
		"pumpkin":
			draw_circle(hd, r + 3, OUT)
			for dx in [-6.0, 0.0, 6.0]:
				draw_circle(hd + Vector2(dx, 0), r - 2, Color("ff8a1a").darkened(0.08 if dx != 0.0 else 0.0))
			draw_rect(Rect2(hd + Vector2(-2, -r - 6), Vector2(5, 8)), Color("3f7f3a"))
			draw_colored_polygon(PackedVector2Array([hd + Vector2(2, -5), hd + Vector2(8, -5), hd + Vector2(5, 0)]), Color("2a1600"))
			draw_colored_polygon(PackedVector2Array([hd + Vector2(9, -5), hd + Vector2(14, -5), hd + Vector2(12, 0)]), Color("2a1600"))
			draw_colored_polygon(PackedVector2Array([hd + Vector2(1, 4), hd + Vector2(14, 4), hd + Vector2(12, 9), hd + Vector2(9, 6), hd + Vector2(6, 9), hd + Vector2(3, 7)]), Color("2a1600"))
		"alien":
			draw_line(hd + Vector2(-4, -12), hd + Vector2(-8, -24), OUT, 2.5)
			draw_line(hd + Vector2(4, -12), hd + Vector2(6, -25), OUT, 2.5)
			draw_circle(hd + Vector2(-8, -24), 3.5, Color("b6ff4d"))
			draw_circle(hd + Vector2(6, -25), 3.5, Color("b6ff4d"))
			draw_circle(hd, r + 2, OUT)
			draw_circle(hd, r, Color("7ed957"))
			draw_circle(hd + Vector2(0, 5), r - 3, Color("7ed957"))
			draw_set_transform(hd + Vector2(5, -1), -0.4, Vector2(1.0, 0.6))
			draw_circle(Vector2.ZERO, 5.5, OUT)
			draw_set_transform(hd + Vector2(12, 0), 0.4, Vector2(1.0, 0.6))
			draw_circle(Vector2.ZERO, 4.5, OUT)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			draw_circle(hd + Vector2(4, -2), 1.4, Color.WHITE)
		"robot":
			draw_line(hd + Vector2(0, -r), hd + Vector2(0, -r - 9), OUT, 3)
			draw_circle(hd + Vector2(0, -r - 10), 3.5, Color("ff4d6d") if fmod(_t, 1.0) < 0.5 else Color("7a1f2f"))
			draw_rect(Rect2(hd - Vector2(r + 2, r + 2), Vector2(2 * r + 4, 2 * r + 4)), OUT)
			draw_rect(Rect2(hd - Vector2(r, r), Vector2(2 * r, 2 * r)), Color("b8c2cc"))
			draw_rect(Rect2(hd + Vector2(-2, -5), Vector2(15, 7)), Color("1c2433"))
			draw_rect(Rect2(hd + Vector2(0, -3), Vector2(11, 3)), Color("00f0ff"))
			for i in 3:
				draw_circle(hd + Vector2(-8, -6 + i * 6), 1.6, Color("6b7280"))
		"ninja":
			draw_line(hd + Vector2(-r, -3), hd + Vector2(-r - 12, -8 + sin(_t * 9.0) * 3.0), Color("ff3b30"), 4)
			draw_line(hd + Vector2(-r, -1), hd + Vector2(-r - 10, 3 + sin(_t * 8.0) * 3.0), Color("ff3b30"), 4)
			draw_circle(hd, r + 2, OUT)
			draw_circle(hd, r, Color("23252e"))
			draw_rect(Rect2(hd + Vector2(-r, -5), Vector2(2 * r, 3)), Color("ff3b30"))
			draw_rect(Rect2(hd + Vector2(1, -2), Vector2(12, 6)), Color("f1c27d"))
			draw_circle(hd + Vector2(5, 1), 1.6, OUT)
			draw_circle(hd + Vector2(10, 1), 1.6, OUT)
		"jolly":
			draw_circle(hd, r + 2, OUT)
			draw_circle(hd, r, Color("ffdbac"))
			draw_colored_polygon(PackedVector2Array([hd + Vector2(-2, 2), hd + Vector2(15, 2), hd + Vector2(10, 16), hd + Vector2(0, 14)]), Color.WHITE)
			draw_colored_polygon(PackedVector2Array([hd + Vector2(-14, -4), hd + Vector2(12, -6), hd + Vector2(-12, -26)]), Color("e63946"))
			draw_rect(Rect2(hd + Vector2(-15, -7), Vector2(28, 6)), Color.WHITE)
			draw_circle(hd + Vector2(-12, -26), 4, Color.WHITE)
			draw_circle(hd + Vector2(6, -1), 1.7, OUT)
			draw_circle(hd + Vector2(11, -1), 1.7, OUT)
			draw_circle(hd + Vector2(12, 3), 2.4, Color("ff8a8a"))
		"chicken":
			for i in 3:
				draw_circle(hd + Vector2(-4 + i * 5, -r - 2), 4, Color("e63946"))
			draw_circle(hd, r + 2, OUT)
			draw_circle(hd, r, Color.WHITE)
			draw_colored_polygon(PackedVector2Array([hd + Vector2(10, -2), hd + Vector2(21, 1), hd + Vector2(10, 4)]), Color("ffb000"))
			draw_circle(hd + Vector2(12, 7), 3, Color("e63946"))
			draw_circle(hd + Vector2(6, -4), 2.2, OUT)
		"knight":
			var plume := PackedVector2Array([hd + Vector2(-4, -r), hd + Vector2(-16, -r - 12), hd + Vector2(-20, -r - 4), hd + Vector2(-8, -r + 3)])
			draw_colored_polygon(plume, Color("e63946"))
			draw_circle(hd, r + 2, OUT)
			draw_circle(hd, r, Color("c0c7d1"))
			draw_rect(Rect2(hd + Vector2(-r, -2), Vector2(2 * r, 14)), Color("aab3bf"))
			for i in 3:
				draw_line(hd + Vector2(2, -3 + i * 4), hd + Vector2(13, -3 + i * 4), OUT, 2)
			draw_arc(hd, r, PI, TAU, 16, Color("e9eef5"), 2)
