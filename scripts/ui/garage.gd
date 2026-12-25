extends Control
class_name Garage
## Bikes and riders shop: preview, stats, buy/select.

var main
var world := 0
var tab := "bikes"
var ui: Control
var bg: MenuBg
var list: VBoxContainer
var coin_lbl: Label
var sel_id := ""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	bg = MenuBg.new()
	bg.bike_pos = Vector2(240, 0)
	bg.bike_scale = 2.4
	add_child(bg)
	bg.build(Db.worlds[0])
	bg.speed = 160.0
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)
	sel_id = Save.data.rider if tab == "riders" else Save.data.bike
	_build()

const TAB_W := 236.0
const CARD_W := 760.0
const RIDER_TAGS := {"stripe": "Classic racing stripes.", "star": "Stars on the suit, stars in the sky.",
	"dots": "Small, quick and full of beans.", "flame": "Rides hot. Looks hotter.",
	"tiger": "Fierce stripes for fierce riders.", "bolt": "Charged up and ready to go."}

func _build() -> void:
	for c in ui.get_children():
		c.queue_free()
	var back := UI.icon_button("back", UI.PURPLE, 80)
	back.position = Vector2(28, 20)
	back.pressed.connect(func(): Sfx.play("back"); main.show_home())
	ui.add_child(back)
	var ch := HBoxContainer.new()
	ch.position = Vector2(130, 30)
	var cpill := UI.pill("coin", _num(int(Save.data.coins)), 32)
	coin_lbl = cpill.get_meta("lbl")
	ch.add_child(cpill)
	ui.add_child(ch)
	# the shop card: tab strip on top, a dark body with one row per item
	var card := Control.new()
	card.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	card.offset_left = -CARD_W - 24
	card.offset_right = -24
	card.offset_top = 18
	card.offset_bottom = -18
	ui.add_child(card)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	tabs.position = Vector2(14, 0)
	card.add_child(tabs)
	for t in [["bikes", "BIKES", "bike"], ["upgrade", "UPGRADE", "plus"], ["riders", "RIDERS", "rider"]]:
		tabs.add_child(_tab(t[0], t[1], t[2]))
	var body := PanelContainer.new()
	var sb := UI.box(Color("232638"), 26, 0, UI.OUT, 10)
	sb.border_width_bottom = 8
	sb.border_color = Color("15172299")
	sb.content_margin_left = 16
	sb.content_margin_right = 12
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	body.add_theme_stylebox_override("panel", sb)
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.offset_top = 92
	card.add_child(body)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	if tab == "upgrade":
		_upgrade_rows()
	else:
		var items: Array = Db.bikes if tab == "bikes" else Db.riders
		for it in items:
			list.add_child(_row(it))
	if tab == "bikes":
		_stats_panel()
	UI.drag_scroll(sc)
	_preview()

## stats of the bike on the treadmill, under it (what you'd get before you buy)
func _stats_panel() -> void:
	var it: Dictionary = Db.bike(sel_id)
	var p := PanelContainer.new()
	var sb := UI.box(Color(0.12, 0.13, 0.2, 0.88), 22, 0, UI.OUT, 6)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 12
	sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)
	p.position = Vector2(28, 118)
	ui.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	v.add_child(UI.label(it.name.to_upper(), 30, Color.WHITE, 8, HORIZONTAL_ALIGNMENT_LEFT))
	var bars := Db.bike_bars(Db.bike_upgraded(it) if _owned(it.id) else it)
	for k in bars.keys():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var l := UI.label(k, 20, Color("dfe3f2"), 0, HORIZONTAL_ALIGNMENT_LEFT)
		l.custom_minimum_size = Vector2(96, 0)
		row.add_child(l)
		var bar := Bar.new()
		bar.value = clampf(bars[k], 0.08, 1.0)
		bar.custom_minimum_size = Vector2(300, 20)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		v.add_child(row)

func _tab(id: String, text: String, icon: String) -> Control:
	var on := tab == id
	var b := Button.new()
	b.custom_minimum_size = Vector2(TAB_W, 84)
	b.focus_mode = Control.FOCUS_NONE
	var col := UI.YELLOW if on else Color("3b4058")
	for st in ["normal", "hover", "pressed", "focus"]:
		var f := UI.box(col if st != "pressed" else col.darkened(0.1), 22, 0, UI.OUT, 0)
		f.corner_radius_bottom_left = 0
		f.corner_radius_bottom_right = 0
		f.border_width_bottom = 0 if on else 6
		f.border_color = Color("232638")
		b.add_theme_stylebox_override(st, f)
	var ink := UI.INK if on else Color("dfe3f2")
	var ic := UI.Icon.new()
	ic.kind = icon
	ic.col = ink
	ic.hole = col
	ic.size = Vector2(50, 50)
	ic.position = Vector2((TAB_W - 50) / 2.0, 2)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	var l := UI.label(text, 24, ink)
	l.position = Vector2(0, 48)
	l.size = Vector2(TAB_W, 30)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	b.pressed.connect(func():
		if tab == id:
			return
		tab = id
		sel_id = Save.data.rider if tab == "riders" else Save.data.bike
		Sfx.play("select")
		_build())
	return b

func _row_box(hi: bool) -> StyleBoxFlat:
	var sb := UI.box(Color("fff1cf") if hi else Color("eef0f6"), 18, 0, UI.OUT, 0)
	sb.border_width_bottom = 6
	sb.border_width_left = 4 if hi else 0
	sb.border_width_right = 4 if hi else 0
	sb.border_width_top = 4 if hi else 0
	sb.border_color = UI.YELLOW.darkened(0.15) if hi else Color("b9bfd3")
	sb.content_margin_left = 12
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _row(it: Dictionary) -> Control:
	var owned := _owned(it.id)
	var equipped: bool = it.id == (Save.data.bike if tab == "bikes" else Save.data.rider)
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _row_box(it.id == sel_id))
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(h)
	var thumb := Control.new()
	thumb.custom_minimum_size = Vector2(160, 104)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(thumb)
	var art := ItemArt.new()
	art.item = it
	art.is_bike = tab == "bikes"
	art.tile = Vector2(160, 104)
	art.size = Vector2(160, 104)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.add_child(art)
	if not owned:
		# lock badge in the top-left corner of the picture
		var badge := Panel.new()
		badge.add_theme_stylebox_override("panel", UI.box(UI.INK, 22, 0, UI.OUT, 3))
		badge.position = Vector2(0, 0)
		badge.size = Vector2(44, 44)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.add_child(badge)
		var lk := UI.Icon.new()
		lk.kind = "lock"
		lk.hole = UI.INK
		lk.position = Vector2(5, 4)
		lk.size = Vector2(34, 34)
		badge.add_child(lk)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var nm := UI.label(it.name, 30, UI.INK, 0, HORIZONTAL_ALIGNMENT_LEFT)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nm)
	var ds := Label.new()
	ds.text = it.desc if it.has("desc") else RIDER_TAGS.get(it.get("design", ""), "")
	ds.label_settings = UI.ls(19, Color("5d6378"), 0, UI.OUT, true)
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD
	ds.custom_minimum_size = Vector2(250, 0)
	ds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ds)
	var act: Button
	if equipped:
		act = UI.icon_text_button("check", "IN USE", UI.GREEN, Vector2(200, 70), 24)
	elif owned:
		act = UI.icon_text_button("check", "SELECT", UI.BLUE, Vector2(200, 70), 24)
		act.pressed.connect(func(): sel_id = it.id; _equip(it.id); Sfx.play("ok"); _build())
	else:
		var price: int = it.price
		act = _coin_button(price, int(Save.data.coins) >= price)
		act.pressed.connect(func(): _buy(it))
	act.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(act)
	# tap the card (not a drag) to preview the item on the treadmill
	row.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				row.set_meta("down", e.position)
			elif row.has_meta("down") and (e.position - row.get_meta("down")).length() < 14.0:
				row.remove_meta("down")
				if sel_id != it.id:
					sel_id = it.id
					Sfx.play("select")
					_build())
	return row

func _coin_button(price: int, can: bool) -> Button:
	return UI.icon_text_button("coin", _num(price), UI.GREEN if can else Color("6b7088"), Vector2(200, 70), 26)

func _buy(it: Dictionary) -> void:
	var price: int = it.price
	if int(Save.data.coins) < price:
		_no_coins()
		return
	Save.data.coins = int(Save.data.coins) - price
	if tab == "bikes":
		Save.data.owned_bikes.append(it.id)
	else:
		Save.data.owned_riders.append(it.id)
	sel_id = it.id
	_equip(it.id)
	Achievements.check()
	Save.save_game()
	Sfx.play("unlock")
	Sfx.vibrate(40)
	_build()

func _no_coins() -> void:
	Sfx.play("error")
	coin_lbl.modulate = UI.RED
	coin_lbl.create_tween().tween_property(coin_lbl, "modulate", Color.WHITE, 0.6)

func _upgrade_rows() -> void:
	var it: Dictionary = Db.bike(Save.data.bike)
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", _row_box(true))
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 16)
	head.add_child(hh)
	var art := ItemArt.new()
	art.item = it
	art.tile = Vector2(160, 104)
	art.custom_minimum_size = Vector2(160, 104)
	hh.add_child(art)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	hh.add_child(v)
	v.add_child(UI.label(it.name, 30, UI.INK, 0, HORIZONTAL_ALIGNMENT_LEFT))
	var sub := Label.new()
	sub.text = "Upgrades for the bike you ride"
	sub.label_settings = UI.ls(19, Color("5d6378"), 0, UI.OUT, true)
	v.add_child(sub)
	list.add_child(head)
	var bars := Db.bike_bars(it)
	var up_bars := Db.bike_bars(Db.bike_upgraded(it))
	for k in bars.keys():
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _row_box(false))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		row.add_child(h)
		var nm := UI.label(k, 26, UI.INK, 0, HORIZONTAL_ALIGNMENT_LEFT)
		nm.custom_minimum_size = Vector2(130, 0)
		h.add_child(nm)
		var bar := Bar.new()
		bar.value = clampf(bars[k], 0.08, 1.0)
		bar.extra = clampf(up_bars[k], bar.value, 1.0)
		bar.custom_minimum_size = Vector2(240, 26)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(bar)
		var lvl := Db.upgrade_level(it.id, k)
		var lv := UI.label("%d/%d" % [lvl, Db.UPGRADE_MAX], 22, Color("5d6378"))
		lv.custom_minimum_size = Vector2(56, 0)
		h.add_child(lv)
		var b: Button
		if lvl >= Db.UPGRADE_MAX:
			b = UI.icon_text_button("star", "MAX", Color("6b7088"), Vector2(200, 64), 26)
			b.disabled = true
		else:
			var cost := Db.upgrade_cost(it, k)
			b = _coin_button(cost, int(Save.data.coins) >= cost)
			var stat: String = k
			b.pressed.connect(func():
				if Db.buy_upgrade(it, stat):
					Sfx.play("buy")
					Sfx.vibrate(25)
					Achievements.check()
					_build()
				else:
					_no_coins())
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
		list.add_child(row)

static func _num(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

func _owned(id: String) -> bool:
	return id in (Save.data.owned_riders if tab == "riders" else Save.data.owned_bikes)

func _equip(id: String) -> void:
	if tab == "riders":
		Save.data.rider = id
	else:
		Save.data.bike = id
	Save.save_game()

func _preview() -> void:
	# show the selected (even if locked) item on the treadmill
	var b0: String = Save.data.bike
	var r0: String = Save.data.rider
	if tab == "riders":
		Save.data.rider = sel_id
	else:
		Save.data.bike = sel_id
	bg.refresh_bike()
	Save.data.bike = b0
	Save.data.rider = r0


class Bar extends Control:
	var value := 0.5
	var extra := 0.0   # upgraded value, drawn brighter past the stock value
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0, 0, 0, 0.4))
		if extra > value:
			draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * extra, size.y)), Color("7df9ff"))
		var f := Rect2(Vector2.ZERO, Vector2(size.x * value, size.y))
		draw_rect(f, UI.YELLOW.lerp(UI.GREEN, value))
		for i in range(1, 10):
			draw_line(Vector2(size.x * i / 10.0, 0), Vector2(size.x * i / 10.0, size.y), Color(0, 0, 0, 0.35), 2)
		draw_rect(r, UI.OUT, false, 3)

class ItemArt extends Control:
	var item: Dictionary
	var is_bike := true
	var tile := Vector2(114, 114)
	func _ready() -> void:
		var n := Node2D.new()
		add_child(n)
		var k := minf(tile.x / 114.0, tile.y / 114.0)
		if is_bike:
			n.position = Vector2(tile.x * 0.5, tile.y * 0.58)
			n.scale = Vector2(0.78, 0.78) * minf(tile.x / 150.0, tile.y / 104.0) * 1.12
			var a := ArtFactory.bike(item)
			n.add_child(a)
			for p in [Bike.REAR, Bike.FRONT]:
				var w := ArtFactory.wheel(item)
				w.position = p
				n.add_child(w)
		else:
			# whole rider inside the 114 px tile, costume extras (flames, antennae, hats) included
			# list rows are wide and short: a bigger rider fills them (the 114 tile keeps its size)
			var rk := k * (1.3 if tile.x > tile.y * 1.2 else 1.0)
			n.position = Vector2(tile.x * 0.5 - 3.0 * rk, tile.y * 0.5 + 38.0 * rk)
			n.scale = Vector2(0.86, 0.86) * rk
			var r := ArtFactory.rider(item, Vector2(22, -32))
			n.add_child(r)
