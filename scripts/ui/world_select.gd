extends Control
class_name WorldSelect
## Swipeable world cards with star progress and locks.

var main
var world := 0
var tab := ""
var ui: Control

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := MenuBg.new()
	add_child(bg)
	bg.build(Db.worlds[0], false)
	bg.speed = 60.0
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.05, 0.12, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(dim)
	var back := UI.icon_button("back", UI.PURPLE, 80)
	back.position = Vector2(28, 20)
	back.pressed.connect(func(): Sfx.play("back"); main.show_home())
	ui.add_child(back)
	var title := UI.label("CHOOSE A WORLD", 48, Color.WHITE, 14)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_left = -400
	title.offset_right = 400
	title.offset_top = 24
	title.offset_bottom = 90
	ui.add_child(title)
	var sh := HBoxContainer.new()
	sh.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	sh.offset_left = -200
	sh.offset_right = -30
	sh.offset_top = 30
	sh.alignment = BoxContainer.ALIGNMENT_END
	var spill := UI.pill("star", "%d" % Save.total_stars(), 32)
	sh.add_child(spill)
	ui.add_child(sh)
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.offset_top = 120
	sc.offset_bottom = -40
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ui.add_child(sc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(row)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(20, 0)
	row.add_child(pad)
	for i in Db.worlds.size():
		var card := _card(i)
		row.add_child(card)
		UI.pop_in(card, 0.05 * i)
	var pad2 := Control.new()
	pad2.custom_minimum_size = Vector2(20, 0)
	row.add_child(pad2)
	UI.drag_scroll(sc)
	# scroll to the newest unlocked world
	await get_tree().process_frame
	var last := 0
	for i in Db.worlds.size():
		if Save.is_world_unlocked(i):
			last = i
	sc.scroll_horizontal = maxi(0, last * 368 - 300)

func _card(i: int) -> Control:
	var w: Dictionary = Db.worlds[i]
	var unlocked := Save.is_world_unlocked(i)
	var b := Button.new()
	b.custom_minimum_size = Vector2(340, 480)
	b.focus_mode = Control.FOCUS_NONE
	var sb := UI.box(Color(0, 0, 0, 0), 30, 0, UI.OUT, 0)
	for k in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(k, sb)
	var shadow := Panel.new()
	shadow.set_anchors_preset(Control.PRESET_FULL_RECT)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ssb := UI.box(Color(0, 0, 0, 0.3), 30, 0, UI.OUT, 0)
	shadow.add_theme_stylebox_override("panel", ssb)
	shadow.position = Vector2(0, 10)
	b.add_child(shadow)
	var mask := Panel.new()
	mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	mask.add_theme_stylebox_override("panel", UI.box(Color.WHITE, 30, 0, UI.OUT, 0))
	b.add_child(mask)
	var art := WorldArt.new()
	art.theme_w = w
	art.locked = not unlocked
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.add_child(art)
	var rim := Panel.new()
	rim.set_anchors_preset(Control.PRESET_FULL_RECT)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rsb := UI.box(Color(0, 0, 0, 0), 30, 5, Color(1, 1, 1, 0.85), 0)
	rsb.draw_center = false
	rim.add_theme_stylebox_override("panel", rsb)
	b.add_child(rim)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 24
	v.offset_bottom = -20
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	v.add_child(UI.label("WORLD %d" % (i + 1), 24, Color(1, 1, 1, 0.85), 8))
	var name := UI.label(w.name.to_upper(), 36, Color.WHITE, 12)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD
	name.custom_minimum_size = Vector2(300, 0)
	v.add_child(name)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(spacer)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(h)
	if unlocked:
		h.add_child(UI.star_icon(36))
		h.add_child(UI.label("%d / %d" % [Save.world_stars(i), Db.level_count(i) * 3], 32, Color.WHITE, 10))
		b.pressed.connect(func(): Sfx.play("select"); main.show_levels(i))
	else:
		var lk := UI.Icon.new()
		lk.kind = "lock"
		lk.custom_minimum_size = Vector2(44, 44)
		h.add_child(lk)
		h.add_child(UI.star_icon(32))
		h.add_child(UI.label("%d needed" % int(w.unlock), 28, Color.WHITE, 10))
		b.pressed.connect(func():
			Sfx.play("error")
			b.pivot_offset = b.size * 0.5
			var t := b.create_tween()
			for k in 3:
				t.tween_property(b, "rotation", 0.04, 0.05)
				t.tween_property(b, "rotation", -0.04, 0.05)
			t.tween_property(b, "rotation", 0.0, 0.05))
	return b


## Card art: mini sky + silhouettes + ground band for each world.
class WorldArt extends Control:
	var theme_w: Dictionary
	var locked := false
	func _draw() -> void:
		var s := size
		var r := Rect2(Vector2.ZERO, s)
		var top: Color = theme_w.sky[0]
		var bot: Color = theme_w.sky[1]
		var inner := r
		draw_polygon(PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), Vector2(inner.end.x, inner.end.y * 0.7), Vector2(inner.position.x, inner.end.y * 0.7)]),
			PackedColorArray([top, top, bot, bot]))
		var sun: Color = theme_w.sun
		draw_circle(Vector2(s.x * 0.72, s.y * 0.38), 34, sun)
		if _draw_rendered(s):
			pass
		else:
			_draw_drawn(s, bot)
		var gy := s.y * 0.74
		draw_rect(Rect2(5, gy, s.x - 10, s.y - gy - 5), theme_w.g_body)
		draw_rect(Rect2(5, gy, s.x - 10, 14), theme_w.g_edge)
		draw_rect(Rect2(5, gy, s.x - 10, 5), theme_w.g_top)
		draw_rect(Rect2(5, s.y * 0.82, s.x - 10, s.y * 0.18 - 5), Color(0, 0, 0, 0.35))
		if locked:
			draw_rect(inner, Color(0.05, 0.05, 0.1, 0.55))

	## The same rendered parallax layers the levels use (tools/blender/tt_backdrop.py), stacked back to front.
	func _draw_rendered(s: Vector2) -> bool:
		var drew := false
		var k := s.y / 1000.0   # game units -> card pixels
		for li in 4:
			var aid := "backdrop.%s_L%d" % [theme_w.id, li]
			if not ArtFactory.use_rendered(aid):
				continue
			var pd := ArtFactory.part(aid, "%s_L%d" % [theme_w.id, li])
			var tex: Texture2D = ArtFactory.texture(aid) if not pd.is_empty() else null
			if tex == null:
				continue
			var ppu: float = pd.ppu
			# the strip's layer base sits 700 units below its top (tt_backdrop.py TOP)
			var base_y := s.y * (0.6 + li * 0.035)
			var top := base_y - 700.0 * k
			var src_top := 0.0
			if top < 6.0:
				src_top = (6.0 - top) / k * ppu
				top = 6.0
			var h := (tex.get_height() - src_top) / ppu * k
			var src_w := minf(tex.get_width(), (s.x - 10.0) / k * ppu)
			var x0 := float(li * 300) * ppu
			if x0 + src_w > tex.get_width():
				x0 = 0.0
			draw_texture_rect_region(tex, Rect2(5, top, s.x - 10, h), Rect2(x0, src_top, src_w, tex.get_height() - src_top))
			drew = true
		return drew

	func _draw_drawn(s: Vector2, bot: Color) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(theme_w.id)
		for li in 3:
			var col: Color = (theme_w.layers[li] as Color).lerp(bot, [0.42, 0.28, 0.16][li])
			var base := s.y * (0.6 + li * 0.05)
			var pts := PackedVector2Array([Vector2(5, base)])
			var x := 5.0
			while x < s.x - 5:
				var w := rng.randf_range(40, 90)
				var h := rng.randf_range(30, 90)
				match theme_w.shape:
					"city", "mesa":
						pts.append(Vector2(x, base - h))
						pts.append(Vector2(minf(x + w, s.x - 5), base - h))
					_:
						pts.append(Vector2(minf(x + w * 0.5, s.x - 5), base - h))
				x += w
			pts.append(Vector2(s.x - 5, base))
			pts.append(Vector2(s.x - 5, s.y * 0.8))
			pts.append(Vector2(5, s.y * 0.8))
			draw_colored_polygon(pts, col)
	func _outline() -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.set_corner_radius_all(30)
		sb.set_border_width_all(5)
		sb.border_color = UI.OUT
		return sb
