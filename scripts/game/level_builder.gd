extends RefCounted
class_name LevelBuilder
const LOOP_SCALE := 1.5
## Turns a level's piece list into ground chains, collision and props.
##
## Ground pieces move a cursor (x, y) to the right (y grows downward, so
## "up" heights are given as positive numbers and subtracted).

const STEP := 14.0
const THICK := 70.0

var chains: Array = []          # Array of {pts: PackedVector2Array, mats: Array[String]}
var props: Array = []           # {type, x, gy (height above ground) or y, args}
var cps: Array = []             # checkpoint x positions
var finish_x := 0.0
var start := Vector2(120, 0)
var x := 0.0
var y := 0.0
var _open := false
var _mat := "ground"
var bottom := 0.0
var key := ""                   # "w-l" (1-based), used to look up the coin path
var top := 0.0

func build(pieces: Array) -> void:
	x = 0.0
	y = 0.0
	_new_chain()
	_add_point(Vector2(-600, 0))
	for p in pieces:
		_piece(p)
	bottom = 0.0
	top = 0.0
	for c in chains:
		for pt in c.pts:
			bottom = maxf(bottom, pt.y)
			top = minf(top, pt.y)
	bottom += 900.0

# ---------------------------------------------------------------------------
func _new_chain() -> void:
	chains.append({"pts": PackedVector2Array(), "mats": []})
	_open = true

func _ensure_open() -> void:
	if not _open:
		_new_chain()
		_add_point(Vector2(x, y))

func _add_point(p: Vector2) -> void:
	var c: Dictionary = chains[-1]
	if c.pts.size() > 0 and c.pts[-1].distance_to(p) < 0.5:
		return
	c.pts.append(p)
	c.mats.append(_mat)

func _curve(len: float, f: Callable) -> void:
	# f(t) returns height offset (screen y offset) for t in 0..1
	_ensure_open()
	var n := maxi(2, int(ceil(len / STEP)))
	var x0 := x
	var y0 := y
	for i in range(1, n + 1):
		var t := float(i) / n
		_add_point(Vector2(x0 + len * t, y0 + f.call(t)))
	x = x0 + len
	y = y0 + f.call(1.0)

func _piece(p: Array) -> void:
	var kind: String = p[0]
	match kind:
		"flat":
			_curve(p[1], func(_t): return 0.0)
		"slope":   # smooth s-curve up (positive h) or down
			var h: float = p[2]
			_curve(p[1], func(t): return -h * (0.5 - 0.5 * cos(PI * t)))
		"line":    # straight incline
			var h2: float = p[2]
			_curve(p[1], func(t): return -h2 * t)
		"ramp":    # concave kicker that ends at a lip (usually followed by a gap)
			var h3: float = p[2]
			var e: float = p[3] if p.size() > 3 else 1.6
			_curve(p[1], func(t): return -h3 * pow(t, e))
		"hill":
			var h4: float = p[2]
			_curve(p[1], func(t): return -h4 * sin(PI * t))
		"bumps":
			var n: int = p[1]
			for i in n:
				_piece(["hill", p[2], p[3]])
		"valley":
			var h5: float = p[2]
			_curve(p[1], func(t): return h5 * sin(PI * t))
		"stairs":  # n, step width, step height (+ up / - down)
			var n2: int = p[1]
			for i in n2:
				# sloped riser (wheels can't climb a sheer step taller than their radius)
				_ensure_open()
				var rw := minf(48.0, p[2] * 0.45)
				y -= p[3]
				_add_point(Vector2(x + rw, y))
				_add_point(Vector2(x + p[2], y))
				x += p[2]
		"wall":    # vertical step
			_ensure_open()
			y -= p[1]
			_add_point(Vector2(x, y))
		"gap":
			_close_chain()
			x += p[1]
			y -= (p[2] if p.size() > 2 else 0.0)
		"mat":
			_mat = p[1]
			if chains.size() > 0 and chains[-1].pts.size() > 0:
				chains[-1].mats[-1] = _mat
		"loop":
			# loops are built 1.5x the size the level files ask for: the camera zooms out to fit them
			var r: float = p[1] * LOOP_SCALE
			_piece(["flat", r * 0.6])
			props.append({"type": "loop", "x": x + r * 0.9, "y": y, "r": r})
			_piece(["flat", r * 2.4])
		"halfpipe":  # down into a bowl and back up: len, depth
			_piece(["valley", p[1], p[2]])
		"plat":  # floating platform: len, rise, kind, extra
			_close_chain()
			var len: float = p[1]
			y -= p[2]
			props.append({"type": "plat", "x": x, "y": y, "len": len, "kind": p[3] if p.size() > 3 else "static", "arg": p[4] if p.size() > 4 else 0.0})
			x += len
		"water":   # gap with water: len, depth below current ground
			_close_chain()
			props.append({"type": "water", "x": x, "y": y + p[2], "len": p[1]})
			x += p[1]
		"bridge":  # collapsing plank bridge over a gap: len
			_close_chain()
			props.append({"type": "bridge", "x": x, "y": y, "args": [p[1]]})
			x += p[1]
		"wheelgap":  # giant turning stone wheel filling a gap: radius
			_close_chain()
			var wr: float = p[1]
			props.append({"type": "stonewheel", "x": x + wr + 10.0, "y": y + wr - 6.0, "args": [wr]})
			x += wr * 2.0 + 20.0
		"cannon":  # cannon on a pad, then a gap of len p[1] dropping p[2] (+ up / - down), then a landing
			_piece(["flat", 240])
			var cx := x - 110.0
			var cy := y
			_close_chain()
			x += p[1]
			y -= (p[2] if p.size() > 2 else 0.0)
			# aim well onto the landing, not at its edge
			props.append({"type": "cannon", "x": cx, "y": cy, "args": [x + 280.0 - cx, y - cy]})
			_piece(["flat", 800])
		"switchgate":  # floor switch, then a gate p[1] further on: ride the switch to open it
			var sx := x + 120.0
			_piece(["flat", p[1] + 360.0])
			props.append({"type": "switch", "x": sx, "y": ground_y(sx), "args": [p[1]]})
		"cp":
			cps.append(x + (p[1] if p.size() > 1 else 0.0))
			props.append({"type": "cp", "x": x + (p[1] if p.size() > 1 else 0.0), "gy": 0.0})
		"finish":
			finish_x = x + (p[1] if p.size() > 1 else 0.0)
			props.append({"type": "finish", "x": finish_x, "gy": 0.0})
		"end":
			_piece(["flat", 900])
			_close_chain()
		_:
			# prop: [type, dx, gy, ...args]
			var d := {"type": kind, "x": x + (p[1] if p.size() > 1 else 0.0), "gy": (p[2] if p.size() > 2 else 0.0), "args": p.slice(3), "cy": y}
			props.append(d)

func _close_chain() -> void:
	_open = false

# ---------------------------------------------------------------------------
## Height of the top ground surface at x (smallest y). INF if none.
## Chain points run left to right (x never decreases; a wall repeats an x), so a binary search
## finds the segment: O(log n) instead of scanning every point. Called per physics frame by the
## bot and the boulder/rockfall events, and once per prop, coin and decoration while building.
func ground_y(px: float) -> float:
	var best := INF
	for c in chains:
		var pts: PackedVector2Array = c.pts
		var n := pts.size()
		if n < 2 or px < pts[0].x - 0.1 or px > pts[n - 1].x + 0.1:
			continue
		var lo := 0
		var hi := n - 1
		while hi - lo > 1:
			var mid := (lo + hi) >> 1
			if pts[mid].x <= px:
				lo = mid
			else:
				hi = mid
		for i in range(maxi(0, lo - 2), mini(n - 1, lo + 3)):
			var a := pts[i]
			var b := pts[i + 1]
			if (px >= a.x and px <= b.x) and b.x - a.x > 0.01:
				var t := (px - a.x) / (b.x - a.x)
				best = minf(best, lerpf(a.y, b.y, t))
	return best

## Fallback height for props placed above gaps: height of the nearest chain end
## (over a gap the nearest ground point is always the end of some chain).
func ground_y_near(px: float) -> float:
	var gy := ground_y(px)
	if gy != INF:
		return gy
	var best := INF
	var by := 0.0
	for c in chains:
		var pts: PackedVector2Array = c.pts
		if pts.is_empty():
			continue
		for pt in [pts[0], pts[pts.size() - 1]]:
			var d := absf(pt.x - px)
			if d < best:
				best = d
				by = pt.y
	return by
