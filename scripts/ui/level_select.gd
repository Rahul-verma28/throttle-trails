extends Control
class_name LevelSelect
## The level map: one long road through every world. Drag or fling it to look around; each world runs into
## the next through a gate, and the scenery changes as you cross. Only the stops, road pieces and gates near
## the screen exist at any time, so 200 levels cost no more than a dozen.

const STEP := 176.0      # distance between stops, in a 720-high design space
const GAP := 640.0       # last stop of a world to the first of the next (the gate stands halfway)
const EDGE := 330.0      # road before the first stop and after the last
const CHUNK := 8         # stops per piece of road
const MARGIN := 420.0    # how far off screen things are built, so they never pop into view

var main
var world := 0           # the world in the middle of the screen
var tab := ""
var ui: Control
var bg: MenuBg
var _strip: Control      # everything that scrolls, in design units
var _roads: Control
var _things: Control
var _veil: ColorRect
var _title: Label
var _sub: Label
var _pill: PanelContainer
var _prev_btn: Button
var _next_btn: Button
var _find_btn: Button
var _hint: Label
var _hint_tw: Tween
var _veil_tw: Tween

var _ox: Array[float] = []             # x of the first stop of each world
var _pts := PackedVector2Array()       # the whole road: stops, gates and both ends
var _pt_world: Array[int] = []
var _first_pt: Array[int] = []         # index in _pts of each world's first stop
var _width := 0.0
var _live := {}                        # key -> node, for whatever is near the screen
var _home := Vector2i(-1, -1)          # where the rider waits

var _x := 0.0            # left edge of the view, design units
var _v := 0.0            # fling speed
var _goto := -1.0
var _down := false
var _dragging := false
var _src: Control        # what the finger landed on (kept alive while dragging)
var _down_x := 0.0
var _last_x := 0.0
var _last_ms := 0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_lay_out()
	_set_bg()
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)
	_veil = ColorRect.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.color = Color(0, 0, 0, 0)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_veil)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.05, 0.12, 0.25)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_touch.bind(dim))
	ui.add_child(dim)
	_strip = Control.new()
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_strip)
	_roads = Control.new()
	_roads.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_child(_roads)
	_things = Control.new()
	_things.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_child(_things)
	_build_hud()
	# have the neighbouring worlds' scenery ready before anyone scrolls there
	for w in Db.worlds.size():
		for i in 4:
			ArtFactory.warm("backdrop.%s_L%d" % [Db.worlds[w].id, i])
	var cur := _current(world)
	_home = Vector2i(world, cur)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var focus := cur if cur >= 0 else Db.level_count(world) - 1
	if not Save.is_world_unlocked(world):
		focus = 0
	_x = _clamp_x(_stop_pos(world, focus).x - _view_w() * 0.5)
	_place()
	_refresh(true)

func _build_hud() -> void:
	var back := UI.icon_button("back", UI.PURPLE, 80)
	back.position = Vector2(28, 20)
	back.pressed.connect(func(): Sfx.play("back"); main.show_worlds())
	ui.add_child(back)
	_title = UI.label("", 46, Color.WHITE, 14)
	_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title.offset_left = -500
	_title.offset_right = 500
	_title.offset_top = 14
	_title.offset_bottom = 76
	ui.add_child(_title)
	_sub = UI.label("", 22, UI.YELLOW, 8)
	_sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_sub.offset_left = -300
	_sub.offset_right = 300
	_sub.offset_top = 72
	_sub.offset_bottom = 104
	ui.add_child(_sub)
	var sh := HBoxContainer.new()
	sh.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	sh.offset_left = -260
	sh.offset_right = -30
	sh.offset_top = 30
	sh.alignment = BoxContainer.ALIGNMENT_END
	_pill = UI.pill("star", "", 30)
	sh.add_child(_pill)
	ui.add_child(sh)
	# jump buttons sit on the ground strip, clear of the road
	_prev_btn = UI.icon_button("back", UI.ORANGE, 72)
	_prev_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_prev_btn.offset_left = 28
	_prev_btn.offset_top = -88
	_prev_btn.pressed.connect(func(): _jump(-1))
	ui.add_child(_prev_btn)
	_next_btn = UI.icon_button("next", UI.ORANGE, 72)
	_next_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_next_btn.offset_left = -100
	_next_btn.offset_right = -28
	_next_btn.offset_top = -88
	_next_btn.pressed.connect(func(): _jump(1))
	ui.add_child(_next_btn)
	_find_btn = UI.icon_text_button("bike", "MY LEVEL", UI.GREEN, Vector2(230, 66), 26)
	_find_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_find_btn.offset_left = -115
	_find_btn.offset_right = 115
	_find_btn.offset_top = -82
	_find_btn.visible = false
	_find_btn.pressed.connect(func(): Sfx.play("select"); _goto = _clamp_x(_stop_pos(_home.x, _home.y).x - _view_w() * 0.5))
	ui.add_child(_find_btn)
	_hint = UI.label("", 28, Color.WHITE, 10)
	_hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hint.offset_left = -500
	_hint.offset_right = 500
	_hint.offset_top = 112
	_hint.offset_bottom = 152
	_hint.modulate.a = 0.0
	ui.add_child(_hint)
	_header()

func _header() -> void:
	_title.text = String(Db.worlds[world].name).to_upper()
	var n := Db.level_count(world)
	var done := 0
	for l in n:
		if Save.level_done(world, l):
			done += 1
	_sub.text = "WORLD %d   -   %d / %d LEVELS" % [world + 1, done, n]
	(_pill.get_meta("lbl") as Label).text = "%d / %d" % [Save.world_stars(world), n * 3]

# --- the road -------------------------------------------------------------------
func _lay_out() -> void:
	var x := EDGE
	_pts.append(Vector2(-200, 470))
	_pt_world.append(0)
	for w in Db.worlds.size():
		_ox.append(x)
		_first_pt.append(_pts.size())
		var n := Db.level_count(w)
		for l in n:
			_pts.append(_stop_pos(w, l))
			_pt_world.append(w)
		x += (n - 1) * STEP
		if w < Db.worlds.size() - 1:
			_pts.append(Vector2(x + GAP * 0.5, 450))
			_pt_world.append(w)
			x += GAP
	_width = x + EDGE
	_pts.append(Vector2(_width + 200, 470))
	_pt_world.append(Db.worlds.size() - 1)

func _stop_pos(w: int, l: int) -> Vector2:
	var a := l * 0.92 + w * 1.7
	return Vector2(_ox[w] + l * STEP, 425.0 + 112.0 * sin(a) + 26.0 * sin(l * 2.3 + w))

func _current(w: int) -> int:
	for l in Db.level_count(w):
		if Save.is_level_unlocked(w, l) and not Save.level_done(w, l):
			return l
	return -1

# --- scrolling --------------------------------------------------------------------
func _k() -> float:
	return maxf(0.1, ui.size.y / 720.0)

func _view_w() -> float:
	return ui.size.x / _k()

func _clamp_x(x: float) -> float:
	return clampf(x, 0.0, maxf(0.0, _width - _view_w()))

func _jump(dir: int) -> void:
	Sfx.play("select")
	var from := _goto if _goto >= 0.0 else _x
	_goto = _clamp_x(from + dir * _view_w() * 0.8)

## Drags may start anywhere: on the scenery, a level stop or a gate. A drag never counts as a tap.
func _touch(e: InputEvent, src: Control) -> void:
	# mouse events only: touches arrive as emulated mouse events too, and would count twice
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_down = true
				_dragging = false
				_src = src
				_v = 0.0
				_goto = -1.0
				_down_x = e.global_position.x
				_last_x = _down_x
				_last_ms = Time.get_ticks_msec()
			else:
				if not _dragging or Time.get_ticks_msec() - _last_ms > 90:
					_v = 0.0   # held still before letting go: no fling
				_down = false
				_dragging = false
				_src = null
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_goto = _clamp_x((_goto if _goto >= 0.0 else _x) + (260.0 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -260.0))
	elif e is InputEventMouseMotion and _down and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var gx: float = e.global_position.x
		if not _dragging and absf(gx - _down_x) > 14.0:
			_dragging = true
			if _src is BaseButton:
				UI.cancel_press(_src)
		if _dragging:
			var now := Time.get_ticks_msec()
			var dx := (_last_x - gx) / _k()
			var free := _clamp_x(_x) == _x
			_x += dx if free else dx * 0.35    # past the end the road pulls back
			_v = lerpf(_v, dx / maxf((now - _last_ms) / 1000.0, 0.008), 0.45)
			_last_ms = now
		_last_x = gx

func _process(delta: float) -> void:
	ArtFactory.warm_poll()
	if _strip == null or _live.is_empty():
		return
	var was := _x
	if not _dragging:
		if _goto >= 0.0:
			_x = lerpf(_x, _goto, 1.0 - exp(-delta * 9.0))
			if absf(_x - _goto) < 0.5:
				_x = _goto
				_goto = -1.0
		else:
			_v = clampf(_v, -5200.0, 5200.0)
			_x += _v * delta
			_v *= exp(-delta * 2.6)
			if absf(_v) < 8.0:
				_v = 0.0
			var c := _clamp_x(_x)
			if c != _x:
				_v = 0.0
				_x = lerpf(_x, c, 1.0 - exp(-delta * 12.0))
				if absf(_x - c) < 0.5:
					_x = c
	if _x != was or _dragging:
		_place()
	_refresh(false)

func _place() -> void:
	var k := _k()
	_strip.scale = Vector2(k, k)
	_strip.position.x = -_x * k
	bg.cam.position.x = _x + 400.0
	var mid := _x + _view_w() * 0.5
	var w := 0
	while w < _ox.size() - 1 and mid > _ox[w + 1] - GAP * 0.5:
		w += 1
	if w != world:
		world = w
		main.cur_world = w
		_header()
		_cross()
	_prev_btn.visible = _x > 4.0
	_next_btn.visible = _x < _width - _view_w() - 4.0
	if _home.y >= 0:
		var hx := _stop_pos(_home.x, _home.y).x
		_find_btn.visible = hx < _x - 40.0 or hx > _x + _view_w() + 40.0

## Crossing a gate: a quick wash of the new world's sky hides the scenery change.
func _cross() -> void:
	if _veil_tw:
		_veil_tw.kill()
	_veil.color = Color(Db.worlds[world].sky[1], _veil.color.a)
	_veil_tw = create_tween()
	_veil_tw.tween_property(_veil, "color:a", 1.0, 0.12)
	_veil_tw.tween_callback(_set_bg)
	_veil_tw.tween_property(_veil, "color:a", 0.0, 0.3)

func _set_bg() -> void:
	if bg:
		if bg.theme == Db.worlds[world]:
			return
		bg.queue_free()
	bg = MenuBg.new()
	add_child(bg)
	move_child(bg, 0)
	bg.build(Db.worlds[world], false)
	bg.speed = 0.0
	bg.cam.position.x = _x + 400.0

# --- only what's near the screen exists -----------------------------------------------
func _refresh(first: bool) -> void:
	var a := _x - MARGIN
	var b := _x + _view_w() + MARGIN
	var want := {}
	var budget := 1000 if first else 2     # spread the building over frames so a fast fling stays smooth
	var i := 0
	while i < _pts.size() - 1:
		var j := mini(i + CHUNK, _pts.size() - 1)
		if _pts[j].x > a - 200.0 and _pts[i].x < b + 200.0:
			var key := "r%d" % i
			want[key] = true
			if not _live.has(key):
				var r := RoadPiece.new()
				r.map = self
				r.from = i
				r.to = j
				_roads.add_child(r)
				_live[key] = r
		i = j
	for w in _ox.size():
		var n := Db.level_count(w)
		var l0 := clampi(int(ceil((a - _ox[w]) / STEP)), 0, n)
		var l1 := clampi(int(floor((b - _ox[w]) / STEP)) + 1, 0, n)
		for l in range(l0, l1):
			var key := "s%d-%d" % [w, l]
			want[key] = true
			if _live.has(key) or budget <= 0:
				continue
			budget -= 1
			var st := _stop(w, l)
			st.position = _stop_pos(w, l) - st.custom_minimum_size * 0.5
			_things.add_child(st)
			_live[key] = st
			if first:
				UI.pop_in(st, 0.02 * (l - l0))
			if Vector2i(w, l) == _home:
				var m := RiderMarker.new()
				m.rider = Db.rider(Save.data.rider)
				m.base = _stop_pos(w, l) + Vector2(0, -80)
				m.z_index = 1
				_things.add_child(m)
				_live["m%d-%d" % [w, l]] = m
		if want.has("s%d-%d" % [_home.x, _home.y]):
			want["m%d-%d" % [_home.x, _home.y]] = true
		if w > 0:
			var gx := _ox[w] - GAP * 0.5
			if gx > a - 300.0 and gx < b + 300.0:
				var key := "g%d" % w
				want[key] = true
				if not _live.has(key):
					var g := Gate.new()
					g.world = w
					g.position = Vector2(gx, 450)
					_things.add_child(g)
					_live[key] = g
	for key in _live.keys():
		if not want.has(key) and _live[key] != _src:
			_live[key].queue_free()
			_live.erase(key)

func _say(text: String) -> void:
	Sfx.play("error")
	_hint.text = text
	if _hint_tw:
		_hint_tw.kill()
	_hint.modulate.a = 1.0
	_hint_tw = create_tween()
	_hint_tw.tween_interval(1.4)
	_hint_tw.tween_property(_hint, "modulate:a", 0.0, 0.4)

func _locked(w: int, l: int) -> void:
	if not Save.is_world_unlocked(w):
		_say("%s opens at %d stars (you have %d)" % [Db.worlds[w].name, int(Db.worlds[w].unlock), Save.total_stars()])
	else:
		_say("Finish level %d first" % l)

func _stop(w: int, l: int) -> Button:
	var unlocked := Save.is_level_unlocked(w, l)
	var done := Save.level_done(w, l)
	var finale := l == Db.level_count(w) - 1
	var boss := finale or (l + 1) % 10 == 0
	var d := 124.0 if boss else 104.0
	var col := Color("5a5f75")
	if unlocked:
		col = UI.BLUE if done else (UI.RED if boss else UI.ORANGE)
	var b := UI.button("", col, Vector2(d, d), 30)
	for k in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb0 := b.get_theme_stylebox(k)
		if sb0 is StyleBoxFlat:
			var sb: StyleBoxFlat = sb0.duplicate()
			sb.set_corner_radius_all(int(d * 0.5))
			b.add_theme_stylebox_override(k, sb)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", -6)
	b.add_child(v)
	if unlocked:
		v.add_child(UI.label("%d" % (l + 1), 46 if not boss else 50, Color.WHITE, 12))
		var sr := HBoxContainer.new()
		sr.alignment = BoxContainer.ALIGNMENT_CENTER
		sr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sr.add_theme_constant_override("separation", -2)
		var st := Save.stars(w, l)
		for i in 3:
			sr.add_child(UI.star_icon(24, i < st))
		v.add_child(sr)
		b.pressed.connect(func(): Sfx.play("select"); main.start_level(w, l))
		if not done:
			b.pivot_offset = Vector2(d, d) * 0.5
			var tw := b.create_tween().set_loops()
			tw.tween_property(b, "scale", Vector2(1.08, 1.08), 0.5).set_trans(Tween.TRANS_SINE)
			tw.tween_property(b, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
	else:
		# locked stops still say which level they are, so you can see how far the road goes
		var lk := UI.Icon.new()
		lk.kind = "lock"
		lk.custom_minimum_size = Vector2(40, 40)
		lk.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(lk)
		v.add_child(UI.label("%d" % (l + 1), 26, Color("c9cede"), 8))
		b.pressed.connect(_locked.bind(w, l))
	b.gui_input.connect(_touch.bind(b))
	if boss:
		var crown := UI.label("FINALE" if finale else "BOSS", 20, UI.YELLOW, 8)
		crown.position = Vector2(0, -28)
		crown.size = Vector2(d, 24)
		crown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(crown)
	return b


## A piece of the trail: dark road, coloured edge, dashed centre line. Drawn once, then only moved.
## A Node2D on purpose: a Control is culled by its size, so a piece vanished once its left end left the screen.
class RoadPiece extends Node2D:
	var map: LevelSelect
	var from := 0
	var to := 0
	func _ready() -> void:
		position.x = map._pts[from].x    # drawn around its own origin
	func _draw() -> void:
		var all := map._pts
		var org := Vector2(position.x, 0)
		var c := Curve2D.new()
		for i in range(from, to + 1):
			var tn := (all[mini(i + 1, all.size() - 1)] - all[maxi(i - 1, 0)]) * 0.2
			c.add_point(all[i] - org, -tn, tn)
		# evenly spaced points, so the edges stay smooth in the bends
		var ln := c.get_baked_length()
		var steps := int(ceil(ln / 14.0))
		var pts := PackedVector2Array()
		for i in steps + 1:
			pts.append(c.sample_baked(ln * i / steps))
		# the edge takes the colour of the world it runs through; the gate covers the change
		var col := PackedColorArray()
		for p in pts:
			var w := 0
			while w < map._ox.size() - 1 and p.x + org.x > map._ox[w + 1] - GAP * 0.5:
				w += 1
			col.append(Db.worlds[w].get("g_top", Color("c98b4a")))
		draw_polyline(pts, Color(0, 0, 0, 0.22), 74, true)
		draw_polyline_colors(pts, col, 60, true)
		draw_polyline(pts, Color("3a3d4a"), 46, true)
		var at := 0.0
		while at < ln - 18.0:
			draw_line(c.sample_baked(at + 6.0), c.sample_baked(at + 24.0), Color("ffe9a8"), 5, true)
			at += 38.0


## The gate between two worlds: a banner over the road with the next world's name and what opens it.
class Gate extends Node2D:
	var world := 0
	func _ready() -> void:
		var w: Dictionary = Db.worlds[world]
		var open := Save.is_world_unlocked(world)
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", -4)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.position = Vector2(-150, -272)
		box.size = Vector2(300, 118)
		add_child(box)
		box.add_child(UI.label("WORLD %d" % (world + 1), 22, UI.YELLOW, 6))
		box.add_child(UI.label(String(w.name).to_upper(), 30, Color.WHITE, 10))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(row)
		if open:
			row.add_child(UI.label("OPEN", 22, Color("8dff9a"), 6))
		else:
			var lk := UI.Icon.new()
			lk.kind = "lock"
			lk.custom_minimum_size = Vector2(28, 28)
			row.add_child(lk)
			row.add_child(UI.star_icon(28))
			row.add_child(UI.label("%d / %d" % [Save.total_stars(), int(w.unlock)], 22, Color.WHITE, 6))
	func _draw() -> void:
		var w: Dictionary = Db.worlds[world]
		var ink := Color("17171f")
		for sx in [-1.0, 1.0]:
			var r := Rect2(sx * 128.0 - 13.0, -200, 26, 262)
			draw_rect(r.grow(5), ink)
			draw_rect(r, Color("8d95a8"))
			draw_rect(Rect2(r.position, Vector2(9, r.size.y)), Color("c3cad9"))
			draw_style_box(UI.box(Color("4b5164"), 8, 5, ink, 0), Rect2(sx * 128.0 - 28.0, 50, 56, 26))
		var board := Rect2(-168, -280, 336, 132)
		draw_style_box(UI.box((w.sky[0] as Color).darkened(0.15), 22, 6, ink, 8), board)
		draw_style_box(UI.box(Color(w.g_top, 0.0), 16, 4, w.g_top, 0), board.grow(-11))


class RiderMarker extends Node2D:
	var rider: Dictionary
	var base := Vector2.ZERO
	var _t := 0.0
	var art: RiderArt
	func _ready() -> void:
		position = base
		var holder := Node2D.new()
		holder.scale = Vector2(0.85, 0.85)
		add_child(holder)
		var bdef := Db.bike(Save.data.bike)
		var b := ArtFactory.bike(bdef)
		holder.add_child(b)
		art = ArtFactory.rider(rider, Vector2(22, -33))
		holder.add_child(art)
		for p in [Bike.REAR, Bike.FRONT]:
			var w := ArtFactory.wheel(bdef)
			w.position = p
			holder.add_child(w)
	func _process(delta: float) -> void:
		_t += delta
		position = base + Vector2(0, -absf(sin(_t * 3.5)) * 14.0)
		rotation = -0.12 * absf(sin(_t * 3.5))
