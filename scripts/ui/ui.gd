extends RefCounted
class_name UI
## Shared look: Fredoka font, candy buttons, soft panels, pills and one icon set.
## Round 4 restyle after the Whisker Grid look: a face on a darker lip of its own colour (no black
## outlines), a gloss strip, springy presses, and icons that are all drawn the same way.

const OUT := Color(0.09, 0.09, 0.13)
const ORANGE := Color("ff7a1a")
const YELLOW := Color("ffd23f")
const GREEN := Color("39c36b")
const BLUE := Color("2f8fff")
const RED := Color("ff4d6d")
const PURPLE := Color("8a5cff")
const DARK := Color("1d1f2b")
const PANEL := Color("272a3a")
const INK := Color("3a2d3f")
const CREAM := Color("fff8ee")

static var _font: Font
static var _body: Font

static func font() -> Font:
	if _font == null:
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/Fredoka.ttf")
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
		_font = f
	return _font

static func body_font() -> Font:
	if _body == null:
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/Nunito.ttf")
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 800}
		_body = f
	return _body

static func ls(size: int, col := Color.WHITE, outline := 0, out_col := OUT, body := false) -> LabelSettings:
	var s := LabelSettings.new()
	s.font = body_font() if body else font()
	s.font_size = size
	s.font_color = col
	if outline > 0:
		s.outline_size = outline
		s.outline_color = out_col
	return s

static func label(text: String, size := 28, col := Color.WHITE, outline := 0, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.label_settings = ls(size, col, outline)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func box(col: Color, radius := 22, border := 0, border_col := OUT, shadow := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(radius)
	if border > 0:
		s.set_border_width_all(border)
		s.border_color = border_col
	if shadow > 0:
		s.shadow_color = Color(0, 0, 0, 0.28)
		s.shadow_size = 0
		s.shadow_offset = Vector2(0, shadow)
		s.expand_margin_bottom = 0
	s.anti_aliasing = true
	return s

## The darker "lip" under a face: same hue, deeper, never black.
static func lip(col: Color) -> Color:
	return Color.from_hsv(col.h, minf(1.0, col.s * 1.08 + 0.04), col.v * 0.64, col.a)

static func panel(col := PANEL, radius := 32) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 10
	sb.border_width_bottom = 8
	sb.border_color = Color(col.darkened(0.42), col.a)
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 18
	sb.shadow_offset = Vector2(0, 10)
	sb.anti_aliasing = true
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 22
	sb.content_margin_bottom = 26
	p.add_theme_stylebox_override("panel", sb)
	return p

static func _face(col: Color, lip_px: int, sink: int, shadow: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(26)
	sb.corner_detail = 10
	sb.border_width_bottom = lip_px
	sb.border_color = lip(col)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 4 + sink
	sb.content_margin_bottom = 4
	if shadow:
		sb.shadow_color = Color(0, 0, 0, 0.26)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 5)
	sb.anti_aliasing = true
	return sb

const LIP := 10
const SINK := 7

## Candy button: coloured face on a darker lip of its own colour, gloss along the top,
## sinks into the lip when pressed and springs back on release.
static func button(text: String, col := ORANGE, size := Vector2(240, 84), font_size := 34) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _face(col, LIP, 0, true))
	b.add_theme_stylebox_override("hover", _face(col.lightened(0.06), LIP, 0, true))
	b.add_theme_stylebox_override("pressed", _face(col.darkened(0.06), 3, SINK, false))
	b.add_theme_stylebox_override("hover_pressed", _face(col.darkened(0.06), 3, SINK, false))
	b.add_theme_stylebox_override("disabled", _face(Color("7a7f92"), 6, 0, false))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", font_size)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.7))
	# a thin outline a lot darker than the face keeps white text readable on every colour
	b.add_theme_constant_override("outline_size", 8)
	b.add_theme_color_override("font_outline_color", col.darkened(0.58))
	b.set_meta("face", col)
	b.draw.connect(_gloss.bind(b))
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	b.button_down.connect(func():
		Sfx.play("tap", -4.0)
		_press_tween(b, 0.95, 0.06))
	b.button_up.connect(func(): _press_tween(b, 1.0, 0.28))
	return b

static func _press_tween(b: Button, to: float, t: float) -> void:
	if b.has_meta("press_tw"):
		var old: Tween = b.get_meta("press_tw")
		if old and old.is_valid():
			old.kill()
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(to, to), t).set_trans(Tween.TRANS_BACK if to >= 1.0 else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	b.set_meta("press_tw", tw)

## Light catching the top of the face.
static func _gloss(b: Button) -> void:
	if b.disabled or b.get_draw_mode() == BaseButton.DRAW_PRESSED or b.size.y < 40:
		return
	var inset := clampf(b.size.x * 0.14, 10.0, 22.0)
	var h := clampf(b.size.y * 0.1, 5.0, 10.0)
	var r := Rect2(Vector2(inset, 6), Vector2(b.size.x - inset * 2.0, h))
	if r.size.x <= 0:
		return
	b.draw_style_box(_rr(Color(1, 1, 1, 0.2), int(h * 0.5)), r)

static var _rr_box: StyleBoxFlat
## Shared rounded-rect stylebox for drawing (avoids allocating one per draw call).
static func _rr(col: Color, radius: int) -> StyleBoxFlat:
	if _rr_box == null:
		_rr_box = StyleBoxFlat.new()
		_rr_box.anti_aliasing = true
		_rr_box.corner_detail = 8
	_rr_box.bg_color = col
	_rr_box.set_corner_radius_all(radius)
	return _rr_box

static func icon_button(icon: String, col := BLUE, s := 86.0) -> Button:
	var b := button("", col, Vector2(s, s), 30)
	var ic := Icon.new()
	ic.kind = icon
	ic.hole = col
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = s * 0.13
	ic.offset_right = -s * 0.13
	ic.offset_top = s * 0.1
	ic.offset_bottom = -s * 0.1 - LIP
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	# the glyph sinks with the face
	b.button_down.connect(func(): ic.position.y += SINK - 3)
	b.button_up.connect(func(): ic.position.y -= SINK - 3)
	return b

## A text button with an icon on its left (play, bike, gift ...). The text centres in the space
## to the right of the icon; the icon sinks with the face when pressed.
static func icon_text_button(icon: String, text: String, col := ORANGE, size := Vector2(240, 84), font_size := 34) -> Button:
	var b := button(text, col, size, font_size)
	var s := roundf((size.y - LIP) * 0.78)
	var ic := Icon.new()
	ic.kind = icon
	ic.hole = col
	ic.position = Vector2(roundf(size.y * 0.14), roundf((size.y - LIP - s) * 0.5))
	ic.size = Vector2(s, s)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb: StyleBox = b.get_theme_stylebox(st)
		if sb:
			sb = sb.duplicate()
			sb.content_margin_left = ic.position.x + s + 4.0
			sb.content_margin_right = roundf(size.y * 0.2)
			b.add_theme_stylebox_override(st, sb)
	b.button_down.connect(func(): ic.position.y += SINK - 3)
	b.button_up.connect(func(): ic.position.y -= SINK - 3)
	return b

## Let a finger drag anywhere in a scroll list scroll it, even when the drag starts on a button or a
## card (those swallow the touch, so the list used to stay put: achievements, worlds, shop). A drag
## past a small dead zone cancels the button press. Call after the list content is built.
static func drag_scroll(sc: ScrollContainer) -> void:
	for n in sc.find_children("*", "Control", true, false):
		var c: Control = n
		if c.mouse_filter == Control.MOUSE_FILTER_STOP and not c.has_meta("drag_fwd"):
			c.set_meta("drag_fwd", true)
			c.gui_input.connect(_drag_fwd.bind(sc, c))

## Turn a press into "not a tap" once the finger starts dragging: the release won't fire pressed.
static func cancel_press(b: BaseButton) -> void:
	if b.disabled:
		return   # greyed out already (MAX): must stay that way
	var had := b.has_theme_stylebox_override("disabled")
	var old := b.get_theme_stylebox("disabled")
	# keep the normal face for the one frame it is off, so nothing flashes grey
	b.add_theme_stylebox_override("disabled", b.get_theme_stylebox("normal"))
	b.disabled = true
	(func():
		if is_instance_valid(b):
			b.disabled = false
			if had:
				b.add_theme_stylebox_override("disabled", old)
			else:
				b.remove_theme_stylebox_override("disabled")).call_deferred()

static func _drag_fwd(e: InputEvent, sc: ScrollContainer, c: Control) -> void:
	# mouse events only: on phones touches arrive as emulated mouse events as well
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			c.set_meta("drag0", e.global_position)
			c.set_meta("dragging", false)
			c.set_meta("drag_v", Vector2.ZERO)
			_stop_glide(sc)   # a finger down catches a gliding list
		else:
			c.remove_meta("drag0")
			if c.get_meta("dragging", false) and Time.get_ticks_msec() - int(c.get_meta("drag_ms", 0)) < 90:
				_glide(sc, c.get_meta("drag_v", Vector2.ZERO))
	elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) and c.has_meta("drag0"):
		var moved: float = (e.global_position - c.get_meta("drag0")).length()
		if not c.get_meta("dragging", false) and moved > 16.0:
			c.set_meta("dragging", true)
			c.set_meta("drag_ms", Time.get_ticks_msec())
			if c is BaseButton:
				cancel_press(c)
		if c.get_meta("dragging", false):
			var now := Time.get_ticks_msec()
			var dt := maxf(float(now - int(c.get_meta("drag_ms", now))) / 1000.0, 0.008)
			var v: Vector2 = c.get_meta("drag_v", Vector2.ZERO)
			c.set_meta("drag_v", v.lerp(e.relative / dt, 0.4))
			c.set_meta("drag_ms", now)
			if sc.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				sc.scroll_vertical -= int(round(e.relative.y))
			if sc.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				sc.scroll_horizontal -= int(round(e.relative.x))
			c.accept_event()

static func _stop_glide(sc: ScrollContainer) -> void:
	if sc.has_meta("glide"):
		var old: Tween = sc.get_meta("glide")
		if old and old.is_valid():
			old.kill()
		sc.remove_meta("glide")

## Keep rolling after the finger lifts, slowing to a stop.
static func _glide(sc: ScrollContainer, v: Vector2) -> void:
	v = v.limit_length(4000.0)
	var horiz := sc.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED
	var speed := v.x if horiz else v.y
	if absf(speed) < 150.0:
		return
	var prop := "scroll_horizontal" if horiz else "scroll_vertical"
	var bar: ScrollBar = sc.get_h_scroll_bar() if horiz else sc.get_v_scroll_bar()
	var to := clampi(int(sc.get(prop)) - int(speed * 0.22), 0, int(maxf(0.0, bar.max_value - bar.page)))
	_stop_glide(sc)
	var tw := sc.create_tween()
	tw.tween_property(sc, prop, to, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	sc.set_meta("glide", tw)

static func coin_icon(size := 34.0) -> Control:
	var c := Icon.new()
	c.kind = "coin"
	c.custom_minimum_size = Vector2(size, size)
	return c

static func star_icon(size := 34.0, filled := true) -> Control:
	var c := Icon.new()
	c.kind = "star" if filled else "star_empty"
	c.custom_minimum_size = Vector2(size, size)
	return c

## Counter pill: cream pill, icon, ink number. The label is in get_meta("lbl").
static func pill(icon: String, text: String, fs := 30) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = CREAM
	sb.set_corner_radius_all(40)
	sb.corner_detail = 10
	sb.border_width_bottom = 5
	sb.border_color = Color("dccbb4")
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 4)
	sb.anti_aliasing = true
	sb.content_margin_left = 10 if icon != "" else 20
	sb.content_margin_right = 20
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# hug the content: a pill never stretches to the height of its row
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	if icon != "":
		var ic := Icon.new()
		ic.kind = icon
		ic.custom_minimum_size = Vector2(fs + 8, fs + 8)
		h.add_child(ic)
		p.set_meta("icon", ic)
	var l := label(text, fs, INK, 0)
	h.add_child(l)
	p.set_meta("lbl", l)
	return p

## Centre a popup panel in its parent now and whenever either changes size
## (rotation, split screen, browser resize, or the panel growing).
static func keep_centered(p: Control, parent: Control) -> void:
	var fit := func():
		if is_instance_valid(p) and is_instance_valid(parent):
			p.position = (parent.size - p.size) * 0.5
	fit.call()
	parent.resized.connect(fit)
	p.resized.connect(fit)
	# the parent outlives the popup (pause menu, settings, results): drop the connection with the
	# popup, or every opening leaves one more callback on the parent holding a freed popup
	p.tree_exiting.connect(func():
		if is_instance_valid(parent) and parent.resized.is_connected(fit):
			parent.resized.disconnect(fit))

static func pop_in(n: Control, delay := 0.0) -> void:
	n.pivot_offset = n.size * 0.5
	n.scale = Vector2(0.6, 0.6)
	n.modulate.a = 0.0
	var t := n.create_tween()
	t.tween_interval(delay)
	t.tween_property(n, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(n, "modulate:a", 1.0, 0.2)

static func fmt_time(t: float) -> String:
	t = maxf(t, 0.0)
	var m := int(t / 60.0)
	var s := t - m * 60.0
	return "%d:%05.2f" % [m, s]


## One icon set, drawn in code so it stays crisp at any size: white glyphs, rounded strokes of
## one weight, a soft shade underneath. Coins and stars keep their gold. Used by every menu
## button (UI.Icon) and by the in-ride touch buttons (UI.glyph).
class Icon extends Control:
	var kind := "play"
	var col := Color.WHITE
	## colour of cut-outs (gear hole, door, keyhole): the face colour under the icon
	var hole := Color("2a2d40")
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		if kind not in ["coin", "star", "star_empty"]:
			UI.glyph(self, kind, c + Vector2(0, r * 0.09), r, Color(0, 0, 0, 0.2), Color(0, 0, 0, 0))
		UI.glyph(self, kind, c, r, col, hole)

static func _stroke(ci: CanvasItem, pts: PackedVector2Array, w: float, col: Color) -> void:
	ci.draw_polyline(pts, col, w, true)
	for q in pts:
		ci.draw_circle(q, w * 0.5, col)

static func _arc_pts(c: Vector2, rad: float, a0: float, a1: float, n := 20) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	return pts

static func _head(ci: CanvasItem, tip: Vector2, dir: Vector2, s: float, col: Color) -> void:
	var d := dir.normalized()
	var n := Vector2(-d.y, d.x)
	var tri := PackedVector2Array([tip + d * s * 0.55, tip - d * s * 0.45 + n * s * 0.62, tip - d * s * 0.45 - n * s * 0.62])
	ci.draw_colored_polygon(tri, col)
	var q := tri.duplicate()
	q.append(tri[0])
	ci.draw_polyline(q, col, s * 0.18, true)

static func _soft_poly(ci: CanvasItem, pts: PackedVector2Array, col: Color, round_w: float) -> void:
	ci.draw_colored_polygon(pts, col)
	var q := pts.duplicate()
	q.append(pts[0])
	_stroke(ci, q, round_w, col)

static func _rbox(ci: CanvasItem, rc: Rect2, radius: float, col: Color) -> void:
	ci.draw_style_box(_rr(col, int(radius)), rc)

static func _star_pts(c: Vector2, ro: float, ri: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2 + i * PI / 5
		pts.append(c + Vector2(cos(a), sin(a)) * (ro if i % 2 == 0 else ri))
	return pts

## Draw glyph `kind` centred on c in a circle of radius r.
static func glyph(ci: CanvasItem, kind: String, c: Vector2, r: float, col: Color, hole := Color(0, 0, 0, 0)) -> void:
	var w := maxf(2.5, r * 0.2)
	var V := func(x: float, y: float) -> Vector2: return c + Vector2(x, y) * r
	match kind:
		"play", "gas", "next_tri":
			_soft_poly(ci, PackedVector2Array([V.call(-0.3, -0.44), V.call(0.48, 0.0), V.call(-0.3, 0.44)]), col, w * 0.7)
		"brake":
			_soft_poly(ci, PackedVector2Array([V.call(0.3, -0.44), V.call(-0.48, 0.0), V.call(0.3, 0.44)]), col, w * 0.7)
		"pause":
			_stroke(ci, PackedVector2Array([V.call(-0.22, -0.34), V.call(-0.22, 0.34)]), r * 0.26, col)
			_stroke(ci, PackedVector2Array([V.call(0.22, -0.34), V.call(0.22, 0.34)]), r * 0.26, col)
		"restart":
			var a0 := -PI * 0.3
			var a1 := PI * 1.25
			_stroke(ci, _arc_pts(c, r * 0.4, a0, a1), w, col)
			var tip := c + Vector2(cos(a0), sin(a0)) * r * 0.4
			_head(ci, tip, Vector2(sin(a0), -cos(a0)), r * 0.42, col)
		"home":
			_soft_poly(ci, PackedVector2Array([V.call(-0.56, -0.02), V.call(0.0, -0.52), V.call(0.56, -0.02)]), col, w * 0.6)
			_rbox(ci, Rect2(V.call(-0.38, -0.1), Vector2(0.76, 0.56) * r), r * 0.1, col)
			if hole.a > 0.0:
				_rbox(ci, Rect2(V.call(-0.11, 0.14), Vector2(0.22, 0.32) * r), r * 0.08, hole)
		"back":
			_stroke(ci, PackedVector2Array([V.call(0.14, -0.38), V.call(-0.22, 0.0), V.call(0.14, 0.38)]), r * 0.26, col)
		"next":
			_stroke(ci, PackedVector2Array([V.call(-0.14, -0.38), V.call(0.22, 0.0), V.call(-0.14, 0.38)]), r * 0.26, col)
		"grid":
			for gy in 2:
				for gx in 2:
					_rbox(ci, Rect2(V.call(-0.44 + gx * 0.5, -0.44 + gy * 0.5), Vector2(0.38, 0.38) * r), r * 0.1, col)
		"flag":
			_stroke(ci, PackedVector2Array([V.call(-0.34, -0.46), V.call(-0.34, 0.48)]), r * 0.16, col)
			_soft_poly(ci, PackedVector2Array([V.call(-0.3, -0.46), V.call(0.08, -0.52), V.call(0.46, -0.38), V.call(0.46, 0.02),
				V.call(0.08, -0.1), V.call(-0.3, -0.04)]), col, w * 0.5)
		"gear":
			for i in 8:
				var a := TAU * i / 8.0
				ci.draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.5, r * 0.15, col)
			ci.draw_circle(c, r * 0.45, col)
			if hole.a > 0.0:
				ci.draw_circle(c, r * 0.17, hole)
		"coin":
			var gold := Color("ffc21a")
			ci.draw_circle(c + Vector2(0, r * 0.1), r * 0.92, gold.darkened(0.3))
			ci.draw_circle(c, r * 0.92, gold)
			ci.draw_circle(c, r * 0.68, gold.lightened(0.2))
			ci.draw_colored_polygon(_star_pts(c, r * 0.44, r * 0.2), gold.darkened(0.12))
		"star", "star_empty":
			var ro := r * 0.92
			if kind == "star":
				ci.draw_colored_polygon(_star_pts(c + Vector2(0, r * 0.08), ro, ro * 0.5), Color("e09a00"))
				_soft_poly(ci, _star_pts(c, ro, ro * 0.5), YELLOW, r * 0.14)
				ci.draw_colored_polygon(_star_pts(c + Vector2(-r * 0.04, -r * 0.06), ro * 0.42, ro * 0.21), Color(1, 1, 1, 0.35))
			else:
				_soft_poly(ci, _star_pts(c, ro, ro * 0.5), Color(0, 0, 0, 0.3), r * 0.14)
		"lock":
			_stroke(ci, _arc_pts(c + Vector2(0, -r * 0.12), r * 0.27, PI, TAU, 12), r * 0.15, col)
			_stroke(ci, PackedVector2Array([V.call(-0.27, -0.12), V.call(-0.27, 0.0)]), r * 0.15, col)
			_stroke(ci, PackedVector2Array([V.call(0.27, -0.12), V.call(0.27, 0.0)]), r * 0.15, col)
			_rbox(ci, Rect2(V.call(-0.44, -0.06), Vector2(0.88, 0.56) * r), r * 0.14, col)
			if hole.a > 0.0:
				ci.draw_circle(V.call(0, 0.16), r * 0.09, hole)
		"lean_back", "lean_fwd":
			var back := kind == "lean_back"
			var la0 := PI * 0.3 if back else PI * 1.2
			var la1 := PI * 1.7 if back else PI * 2.6
			_stroke(ci, _arc_pts(c, r * 0.42, la0, la1), w, col)
			var ta := la0 if back else la1
			var tip2 := c + Vector2(cos(ta), sin(ta)) * r * 0.42
			var tdir := Vector2(sin(ta), -cos(ta)) if back else Vector2(-sin(ta), cos(ta))
			_head(ci, tip2, tdir, r * 0.44, col)
		"bike":
			ci.draw_arc(V.call(-0.44, 0.2), r * 0.24, 0, TAU, 24, col, r * 0.13, true)
			ci.draw_arc(V.call(0.44, 0.2), r * 0.24, 0, TAU, 24, col, r * 0.13, true)
			_stroke(ci, PackedVector2Array([V.call(-0.44, 0.2), V.call(-0.06, -0.12), V.call(0.44, 0.2)]), r * 0.13, col)
			_stroke(ci, PackedVector2Array([V.call(0.18, -0.38), V.call(0.44, 0.2)]), r * 0.13, col)
			_stroke(ci, PackedVector2Array([V.call(-0.24, -0.16), V.call(0.06, -0.16)]), r * 0.15, col)
		"rider":
			ci.draw_circle(V.call(0, -0.08), r * 0.42, col)
			if hole.a > 0.0:
				_rbox(ci, Rect2(V.call(0.0, -0.2), Vector2(0.4, 0.2) * r), r * 0.08, hole)
			_rbox(ci, Rect2(V.call(-0.46, 0.3), Vector2(0.92, 0.22) * r), r * 0.1, col)
		"trophy":
			_soft_poly(ci, PackedVector2Array([V.call(-0.34, -0.46), V.call(0.34, -0.46), V.call(0.26, 0.0), V.call(0.0, 0.1), V.call(-0.26, 0.0)]), col, w * 0.5)
			_stroke(ci, _arc_pts(V.call(-0.34, -0.26), r * 0.16, PI * 0.5, PI * 1.5, 10), r * 0.1, col)
			_stroke(ci, _arc_pts(V.call(0.34, -0.26), r * 0.16, -PI * 0.5, PI * 0.5, 10), r * 0.1, col)
			_stroke(ci, PackedVector2Array([V.call(0, 0.06), V.call(0, 0.3)]), r * 0.14, col)
			_rbox(ci, Rect2(V.call(-0.3, 0.28), Vector2(0.6, 0.18) * r), r * 0.06, col)
		"gift":
			_rbox(ci, Rect2(V.call(-0.42, -0.08), Vector2(0.84, 0.56) * r), r * 0.1, col)
			_rbox(ci, Rect2(V.call(-0.5, -0.3), Vector2(1.0, 0.24) * r), r * 0.08, col)
			if hole.a > 0.0:
				ci.draw_rect(Rect2(V.call(-0.07, -0.3), Vector2(0.14, 0.78) * r), hole)
			_stroke(ci, _arc_pts(V.call(-0.16, -0.42), r * 0.13, 0.0, TAU, 14), r * 0.09, col)
			_stroke(ci, _arc_pts(V.call(0.16, -0.42), r * 0.13, 0.0, TAU, 14), r * 0.09, col)
		"sound":
			_soft_poly(ci, PackedVector2Array([V.call(-0.46, -0.14), V.call(-0.24, -0.14), V.call(0.02, -0.38), V.call(0.02, 0.38),
				V.call(-0.24, 0.14), V.call(-0.46, 0.14)]), col, w * 0.5)
			_stroke(ci, _arc_pts(V.call(0.02, 0), r * 0.22, -PI * 0.3, PI * 0.3, 8), r * 0.1, col)
			_stroke(ci, _arc_pts(V.call(0.02, 0), r * 0.4, -PI * 0.3, PI * 0.3, 10), r * 0.1, col)
		"music":
			_stroke(ci, PackedVector2Array([V.call(0.12, 0.3), V.call(0.12, -0.42), V.call(0.42, -0.3)]), r * 0.13, col)
			ci.draw_set_transform(V.call(-0.04, 0.3), -0.35, Vector2(1.25, 0.95))
			ci.draw_circle(Vector2.ZERO, r * 0.18, col)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"ghost":
			var gp := _arc_pts(V.call(0, -0.08), r * 0.38, PI, TAU, 14)
			gp.append(V.call(0.38, 0.42))
			gp.append(V.call(0.19, 0.3))
			gp.append(V.call(0.0, 0.42))
			gp.append(V.call(-0.19, 0.3))
			gp.append(V.call(-0.38, 0.42))
			_soft_poly(ci, gp, col, w * 0.4)
			if hole.a > 0.0:
				ci.draw_circle(V.call(-0.14, -0.08), r * 0.08, hole)
				ci.draw_circle(V.call(0.14, -0.08), r * 0.08, hole)
		"check":
			_stroke(ci, PackedVector2Array([V.call(-0.38, 0.02), V.call(-0.1, 0.3), V.call(0.4, -0.28)]), r * 0.22, col)
		"close":
			_stroke(ci, PackedVector2Array([V.call(-0.3, -0.3), V.call(0.3, 0.3)]), r * 0.22, col)
			_stroke(ci, PackedVector2Array([V.call(0.3, -0.3), V.call(-0.3, 0.3)]), r * 0.22, col)
		"plus":
			_stroke(ci, PackedVector2Array([V.call(0, -0.36), V.call(0, 0.36)]), r * 0.22, col)
			_stroke(ci, PackedVector2Array([V.call(-0.36, 0), V.call(0.36, 0)]), r * 0.22, col)
