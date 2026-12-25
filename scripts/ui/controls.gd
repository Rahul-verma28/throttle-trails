extends Control
class_name TouchControls
## On-screen buttons with true multi-touch. Fingers can slide between buttons.

var mode := "classic"     # classic | easy
var lefty := false
var btn_scale := 1.0
var buttons: Array = []   # {id, center, r, icon, col}
var touches: Dictionary = {}  # index -> id
var held: Dictionary = {}
var show_buttons := true
var nitro_fill := 0.0     # 0..1 tank, drawn as three segments around the nitro button
var nitro_cost := 0.334
var nitro_burn := 0.0     # >0 while burning (button glows)
var _deny_t := 0.0
var label_a := 0.0        # 0..1: names under the buttons for new riders (faded out by the HUD)
const NAMES := {"lean_back": "LEAN BACK", "lean_fwd": "LEAN FWD", "brake": "BRAKE", "gas": "GAS", "nitro": "NITRO"}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mode = Save.setting("controls")
	lefty = Save.setting("lefty")
	btn_scale = float(Save.setting("btn_scale"))
	resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()

## Settings changed mid-level (pause → settings): pick up mode, side and size again.
func reload() -> void:
	mode = Save.setting("controls")
	lefty = Save.setting("lefty")
	btn_scale = float(Save.setting("btn_scale"))
	release_all()
	_layout()

## Width the buttons were laid out for (size.x can still be 0 on some phones).
var _lay_w := 0.0

func _layout() -> void:
	buttons.clear()
	var w := size.x
	var h := size.y
	if w <= 1.0 or h <= 1.0:
		var vr := get_viewport_rect().size
		w = vr.x
		h = vr.y
	if w <= 0:
		return
	_lay_w = w
	var r := 74.0 * btn_scale
	var pad := 34.0
	var y := h - r - pad
	var left := [["lean_back", "lean_back", UI.BLUE], ["lean_fwd", "lean_fwd", UI.ORANGE]]
	var right := [["brake", "brake", UI.RED], ["gas", "gas", UI.GREEN]]
	if mode == "easy":
		buttons.append({"id": "lean_back", "c": Vector2(pad + r * 1.2, y - 10), "r": r * 1.2, "icon": "lean_back", "col": UI.BLUE})
		buttons.append({"id": "lean_fwd", "c": Vector2(w - pad - r * 1.2, y - 10), "r": r * 1.2, "icon": "lean_fwd", "col": UI.ORANGE})
		# easy rides itself, but timing gates and blade jumps need a way to stop
		var br: float = r * 0.62
		buttons.append({"id": "brake", "c": Vector2(pad + r * 1.2, y - 10 - r * 1.2 - br - 26), "r": br, "icon": "brake", "col": UI.RED})
	else:
		var L := right if lefty else left
		var R := left if lefty else right
		buttons.append({"id": L[0][0], "c": Vector2(pad + r, y), "r": r, "icon": L[0][1], "col": L[0][2]})
		buttons.append({"id": L[1][0], "c": Vector2(pad + r * 3.0 + 26, y), "r": r, "icon": L[1][1], "col": L[1][2]})
		buttons.append({"id": R[0][0], "c": Vector2(w - pad - r * 3.0 - 26, y), "r": r, "icon": R[0][1], "col": R[0][2]})
		buttons.append({"id": R[1][0], "c": Vector2(w - pad - r, y), "r": r, "icon": R[1][1], "col": R[1][2]})
	# nitro: a smaller button above the gas thumb (above "lean forward" in easy mode)
	var anchor := "lean_fwd" if mode == "easy" else "gas"
	for b in buttons:
		if b.id == anchor:
			var nr: float = r * 0.62
			buttons.append({"id": "nitro", "c": b.c + Vector2(0, -b.r - nr - 26), "r": nr, "icon": "nitro", "col": UI.ORANGE})
			break
	queue_redraw()

func set_nitro(fill: float, burn: float) -> void:
	if absf(fill - nitro_fill) > 0.002 or (burn > 0.0) != (nitro_burn > 0.0) or burn > 0.0:
		nitro_fill = fill
		nitro_burn = burn
		queue_redraw()

func deny() -> void:
	_deny_t = 0.35
	queue_redraw()

func _process(delta: float) -> void:
	if _deny_t > 0.0:
		_deny_t -= delta
		queue_redraw()

func _hit(p: Vector2) -> String:
	var best := ""
	var bd := INF
	for b in buttons:
		var d: float = p.distance_to(b.c)
		# generous hit area: 1.35x radius, nearest wins
		if d < b.r * 1.35 and d < bd:
			bd = d
			best = b.id
	return best

func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventScreenTouch:
		var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * (e as InputEventScreenTouch).position
		if e.pressed:
			var id := _hit(p)
			if id != "":
				touches[e.index] = id
				get_viewport().set_input_as_handled()
		else:
			touches.erase(e.index)
		_recount()
	elif e is InputEventScreenDrag:
		# also picks up a finger that slides onto a button (or was held through a pause)
		var p2: Vector2 = get_global_transform_with_canvas().affine_inverse() * (e as InputEventScreenDrag).position
		var id2 := _hit(p2)
		if id2 != "":
			touches[e.index] = id2
			_recount()

func _recount() -> void:
	var before := held.duplicate()
	held.clear()
	for k in touches:
		held[touches[k]] = true
	if before.size() != held.size() or before.keys() != held.keys():
		if held.size() > before.size():
			Sfx.vibrate(8)
		queue_redraw()

func release_all() -> void:
	touches.clear()
	held.clear()
	queue_redraw()

func is_down(id: String) -> bool:
	return held.has(id)

func _draw() -> void:
	if not show_buttons:
		return
	for b in buttons:
		var down := held.has(b.id)
		var c: Vector2 = b.c
		var r: float = b.r * (0.93 if down else 1.0)
		var col: Color = b.col
		if b.id == "nitro":
			_draw_nitro(b, down)
			continue
		# candy button, translucent so the track stays visible: lip, face, gloss; the face sinks when held
		draw_circle(c + Vector2(0, 11), r, Color(0, 0, 0, 0.16))
		draw_circle(c + Vector2(0, 7), r, Color(UI.lip(col), 0.75))
		var fc := c + Vector2(0, 5.0 if down else 0.0)
		draw_circle(fc, r, Color(col, 0.9 if down else 0.66))
		draw_arc(fc, r * 0.8, PI * 1.18, PI * 1.82, 18, Color(1, 1, 1, 0.26), r * 0.1, true)
		_icon(b.icon, fc, r * 0.62)
	if label_a > 0.01:
		var f := UI.font()
		for b in buttons:
			var t: String = NAMES.get(b.id, "")
			if t == "":
				continue
			var fs := 22
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
			var at: Vector2 = b.c + Vector2(-w * 0.5, -b.r - 14.0)
			if b.id == "nitro":
				at = b.c + Vector2(-w * 0.5, -b.r - 12.0)
			elif _has_nitro_above(b):
				# the nitro button sits right above this one and the brake right beside it:
				# put the name in the gap between them, up and towards the middle
				var inward := -1.0 if b.c.x > _lay_w * 0.5 else 1.0
				var d: float = (b.r + 6.0) * 0.707
				at = b.c + Vector2(d * inward - (w if inward < 0 else 0.0), -d + 6.0)
			draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(UI.OUT, label_a))
			draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, label_a))

func _has_nitro_above(b: Dictionary) -> bool:
	for o in buttons:
		if o.id == "nitro" and absf(o.c.x - b.c.x) < 2.0:
			return true
	return false

func _draw_nitro(b: Dictionary, down: bool) -> void:
	var c: Vector2 = b.c + (Vector2(sin(_deny_t * 60.0) * 6.0, 0) if _deny_t > 0.0 else Vector2.ZERO)
	var r: float = b.r * (0.93 if down else 1.0)
	var ready := nitro_fill >= nitro_cost - 0.001
	var burning := nitro_burn > 0.0
	draw_circle(c + Vector2(0, 5), r + 9, Color(0, 0, 0, 0.25))
	draw_circle(c, r + 9, Color(UI.OUT, 0.6))
	# three tank segments around the button
	for k in 3:
		var a0 := -PI * 0.5 + TAU * k / 3.0 + 0.09
		var a1 := -PI * 0.5 + TAU * (k + 1) / 3.0 - 0.09
		draw_arc(c, r + 3, a0, a1, 18, Color(1, 1, 1, 0.18), 7, true)
		var f := clampf((nitro_fill - nitro_cost * k) / nitro_cost, 0.0, 1.0)
		if f > 0.0:
			draw_arc(c, r + 3, a0, lerpf(a0, a1, f), 18, Color("ffd23f") if f >= 1.0 else Color("ff9a3c"), 7, true)
	var col := Color("ff7a1a") if ready or burning else Color(0.5, 0.5, 0.55)
	draw_circle(c, r - 3, Color(col, 0.95 if burning else (0.8 if ready else 0.45)))
	if burning:
		draw_circle(c, r - 3, Color(1, 1, 0.7, 0.25 + 0.2 * sin(Time.get_ticks_msec() * 0.03)))
	# flame icon
	var s := r * 0.55
	var fl := PackedVector2Array([c + Vector2(0, -s * 1.1), c + Vector2(s * 0.55, -s * 0.1), c + Vector2(s * 0.45, s * 0.55),
		c + Vector2(0, s * 0.85), c + Vector2(-s * 0.45, s * 0.55), c + Vector2(-s * 0.55, -s * 0.1), c + Vector2(-s * 0.15, -s * 0.45)])
	# same soft shade as the other glyphs, no black outline
	var sh := PackedVector2Array()
	for v in fl:
		sh.append(v + Vector2(0, s * 0.16))
	draw_colored_polygon(sh, Color(0, 0, 0, 0.22))
	draw_colored_polygon(fl, Color.WHITE if ready or burning else Color(1, 1, 1, 0.6))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.2), c + Vector2(s * 0.25, s * 0.35), c + Vector2(0, s * 0.6), c + Vector2(-s * 0.25, s * 0.35)]), Color("ffd23f"))

func _icon(kind: String, c: Vector2, r: float) -> void:
	# same glyphs as the menus (UI.glyph), a touch larger, with the same soft shade
	UI.glyph(self, kind, c + Vector2(0, r * 0.1), r * 1.25, Color(0, 0, 0, 0.25))
	UI.glyph(self, kind, c, r * 1.25, Color.WHITE)
