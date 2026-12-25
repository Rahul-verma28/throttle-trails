extends Control
class_name HomeScreen
## Title screen: logo, play, garage, riders, daily gift, achievements, settings.

var main
var world := 0
var tab := "bikes"
var ui: Control
var bg: MenuBg
var coin_lbl: Label

const GIFTS := [50, 75, 100, 150, 200, 250, 400]

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	bg = MenuBg.new()
	add_child(bg)
	bg.build(Db.worlds[_last_world()])
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)
	_build()
	if _gift_ready() and not _gift_offered and not OS.get_cmdline_user_args().has("--no-gift"):
		# once per launch: after that the DAILY GIFT button waits, instead of nagging on every trip home.
		# straight away, not on a timer: a timer let the popup land on top of a tap on PLAY and eat it
		_gift_offered = true
		_show_gift.call_deferred()

## Static, so it lasts the whole app session across home screens.
static var _gift_offered := false

func _last_world() -> int:
	var w := 0
	for i in Db.worlds.size():
		if Save.is_world_unlocked(i):
			w = i
	return w

func _build() -> void:
	# top bar
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 28
	top.offset_right = -28
	top.offset_top = 20
	ui.add_child(top)
	var cp := UI.pill("coin", str(int(Save.data.coins)))
	coin_lbl = cp.get_meta("lbl")
	top.add_child(cp)
	var sp := UI.pill("star", str(Save.total_stars()))
	top.add_child(sp)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(fill)
	top.add_theme_constant_override("separation", 14)
	var tb := UI.icon_button("trophy", UI.YELLOW, 80)
	tb.pressed.connect(_show_achievements)
	top.add_child(tb)
	var gb := UI.icon_button("gear", UI.PURPLE, 80)
	gb.pressed.connect(func(): main.show_settings())
	top.add_child(gb)
	# logo
	var logo := Logo.new()
	logo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	logo.offset_left = -330
	logo.offset_right = 330
	logo.offset_top = 96
	logo.offset_bottom = 300
	ui.add_child(logo)
	# right column of buttons
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	col.offset_left = -400
	col.offset_right = -50
	col.offset_top = -40
	col.offset_bottom = 300
	col.add_theme_constant_override("separation", 18)
	ui.add_child(col)
	var play := UI.icon_text_button("play", "PLAY", UI.GREEN, Vector2(350, 110), 56)
	play.pressed.connect(func(): main.show_worlds())
	col.add_child(play)
	var pulse := play.create_tween().set_loops()
	play.pivot_offset = Vector2(175, 55)
	pulse.tween_property(play, "scale", Vector2(1.04, 1.04), 0.6).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(play, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_SINE)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	col.add_child(row)
	var garage := UI.icon_text_button("bike", "BIKES", UI.ORANGE, Vector2(166, 84), 28)
	garage.pressed.connect(func(): main.show_garage("bikes"))
	row.add_child(garage)
	var riders := UI.icon_text_button("rider", "RIDERS", UI.BLUE, Vector2(166, 84), 28)
	riders.pressed.connect(func(): main.show_garage("riders"))
	row.add_child(riders)
	var dr: Dictionary = main.daily_race()
	if not dr.is_empty():
		var label := "DAILY RACE  %d-%d" % [dr.w + 1, dr.l + 1] if not dr.done else "DAILY RACE  DONE"
		var race := UI.icon_text_button("check" if dr.done else "flag", label, UI.PURPLE if not dr.done else Color("6b6f80"), Vector2(350, 76), 26)
		race.pressed.connect(func(): main.start_level(dr.w, dr.l, false, dr))
		col.add_child(race)
		# make room so the gift button below still clears the bottom edge
		col.offset_top -= 70 if _gift_ready() else 20
	if _gift_ready():
		var gift := UI.icon_text_button("gift", "DAILY GIFT", UI.RED, Vector2(350, 76), 30)
		# a gift waiting wiggles now and then
		var wig := gift.create_tween().set_loops()
		wig.tween_interval(1.6)
		for k in [-0.06, 0.06, -0.04, 0.0]:
			wig.tween_property(gift, "rotation", k, 0.08)
		gift.pressed.connect(_show_gift)
		col.add_child(gift)
	UI.pop_in(play, 0.1)
	_next_ride_card()
	_trophy_badge(tb)

## The first level you haven't finished: where "carry on" takes you.
func _next_level() -> Vector2i:
	for w in Db.worlds.size():
		if not Save.is_world_unlocked(w):
			break
		for l in Db.level_count(w):
			if Save.is_level_unlocked(w, l) and not Save.level_done(w, l):
				return Vector2i(w, l)
	return Vector2i(-1, -1)

## Centre card: your next ride (world, level, name, world star progress) with a GO button that
## starts it straight away, so the home screen always has something to do one tap away.
func _next_ride_card() -> void:
	var nl := _next_level()
	var card := PanelContainer.new()
	var sb := UI.box(Color(0.1, 0.11, 0.18, 0.9), 28, 0, UI.OUT, 10)
	sb.border_width_bottom = 7
	sb.border_color = Color(0.05, 0.05, 0.09, 0.9)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 16
	card.add_theme_stylebox_override("panel", sb)
	card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	card.offset_left = -262
	card.offset_right = 300
	card.offset_bottom = -40
	card.offset_top = -200
	ui.add_child(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	card.add_child(h)
	if nl.x < 0:
		var done := UI.label("EVERY LEVEL DONE!  Go for 3 stars everywhere.", 26, UI.YELLOW, 8)
		done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(done)
		UI.pop_in(card, 0.25)
		return
	var w: int = nl.x
	var l: int = nl.y
	var boss := (l + 1) % 10 == 0 or l == Db.level_count(w) - 1
	# level badge
	var badge := Panel.new()
	badge.custom_minimum_size = Vector2(118, 118)
	badge.add_theme_stylebox_override("panel", UI.box(UI.ORANGE if not boss else UI.RED, 59, 6, Color.WHITE, 6))
	h.add_child(badge)
	var num := UI.label(str(l + 1), 54, Color.WHITE, 12)
	num.set_anchors_preset(Control.PRESET_FULL_RECT)
	badge.add_child(num)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	v.add_child(UI.label(("BOSS LEVEL" if boss else "NEXT RIDE") + "  ·  " + String(Db.worlds[w].name).to_upper(), 20, UI.YELLOW, 6, HORIZONTAL_ALIGNMENT_LEFT))
	var nm := UI.label(String(Db.level(w, l).get("name", "")), 34, Color.WHITE, 8, HORIZONTAL_ALIGNMENT_LEFT)
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.custom_minimum_size = Vector2(260, 0)
	v.add_child(nm)
	# world star progress
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 8)
	v.add_child(sr)
	sr.add_child(UI.star_icon(26))
	var have := Save.world_stars(w)
	var maxs := Db.level_count(w) * 3
	var bar := StarBar.new()
	bar.value = float(have) / maxf(1.0, maxs)
	bar.custom_minimum_size = Vector2(190, 18)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sr.add_child(bar)
	sr.add_child(UI.label("%d / %d" % [have, maxs], 20, Color("dfe3f2"), 0))
	var go := UI.icon_button("play", UI.GREEN, 104)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	go.pressed.connect(func(): Sfx.play("ok"); main.start_level(w, l, false))
	h.add_child(go)
	var bob := go.create_tween().set_loops()
	bob.tween_property(go, "scale", Vector2(1.07, 1.07), 0.5).set_trans(Tween.TRANS_SINE)
	bob.tween_property(go, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
	UI.pop_in(card, 0.25)

## Achievements earned, as a little count on the trophy button.
func _trophy_badge(tb: Control) -> void:
	var pill := PanelContainer.new()
	var sb := UI.box(UI.RED, 14, 3, Color.WHITE, 2)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	pill.add_theme_stylebox_override("panel", sb)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(UI.label("%d/%d" % [Save.data.ach.size(), Achievements.LIST.size()], 18, Color.WHITE, 4))
	pill.position = Vector2(40, 58)
	tb.add_child(pill)

class StarBar extends Control:
	var value := 0.0
	func _draw() -> void:
		draw_style_box(UI.box(Color(0, 0, 0, 0.45), 9, 0, UI.OUT, 0), Rect2(Vector2.ZERO, size))
		if value > 0.0:
			draw_style_box(UI.box(UI.YELLOW, 9, 0, UI.OUT, 0), Rect2(Vector2.ZERO, Vector2(maxf(size.y, size.x * clampf(value, 0, 1)), size.y)))

# --- daily gift ----------------------------------------------------------------
func _today() -> int:
	return int(Time.get_unix_time_from_system() / 86400.0)

func _gift_ready() -> bool:
	return int(Save.data.daily_day) != _today()

func _show_gift() -> void:
	if not _gift_ready():
		return
	var day := _today()
	var streak := int(Save.data.daily_streak)
	if int(Save.data.daily_day) == day - 1:
		streak = (streak % GIFTS.size()) + 1
	else:
		streak = 1
	var amount: int = GIFTS[streak - 1]
	var dim := _dim()
	var p := UI.panel()
	dim.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	v.add_child(UI.label("DAILY GIFT", 50, UI.YELLOW, 14))
	v.add_child(UI.label("Day %d of 7 — come back tomorrow for more!" % streak, 22, Color("c9cee0")))
	var days := HBoxContainer.new()
	days.alignment = BoxContainer.ALIGNMENT_CENTER
	days.add_theme_constant_override("separation", 8)
	v.add_child(days)
	for i in GIFTS.size():
		var c := PanelContainer.new()
		var col := UI.GREEN if i < streak - 1 else (UI.YELLOW if i == streak - 1 else Color("3a3f55"))
		var sb := UI.box(col, 14, 0, UI.OUT, 4)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		c.add_theme_stylebox_override("panel", sb)
		c.custom_minimum_size = Vector2(70, 84)
		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		c.add_child(cv)
		cv.add_child(UI.label("D%d" % (i + 1), 18, Color.WHITE, 6))
		cv.add_child(UI.label(str(GIFTS[i]), 22, Color.WHITE, 6))
		days.add_child(c)
	var gift := UI.Icon.new()
	gift.kind = "gift"
	gift.custom_minimum_size = Vector2(130, 130)
	v.add_child(gift)
	var b := UI.icon_text_button("coin", "OPEN  +%d" % amount, UI.GREEN, Vector2(320, 90), 40)
	v.add_child(b)
	b.pressed.connect(func():
		Save.data.daily_day = day
		Save.data.daily_streak = streak
		Save.add_coins(amount)
		Save.save_game()
		Sfx.play("unlock")
		Sfx.vibrate(40)
		coin_lbl.text = str(int(Save.data.coins))
		var cf := Node2D.new()
		dim.add_child(cf)
		Fx.confetti(cf, gift.global_position + gift.size * 0.5)
		b.disabled = true
		get_tree().create_timer(1.2).timeout.connect(func(): main.show_home()))
	_center(p)

## Back button: close the top popup if there is one.
func close_popup() -> bool:
	var kids := ui.get_children()
	kids.reverse()
	for c in kids:
		if c.has_meta("popup") and not c.is_queued_for_deletion():
			c.queue_free()
			Sfx.play("back")
			return true
	return false

func _dim() -> ColorRect:
	var d := ColorRect.new()
	d.set_meta("popup", true)
	d.color = Color(0.03, 0.03, 0.08, 0.7)
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(d)
	return d

func _center(p: Control) -> void:
	await get_tree().process_frame
	UI.keep_centered(p, ui)
	UI.pop_in(p)

## Back on the home screen with nothing open: ask before closing the game.
func confirm_quit() -> void:
	var dim := _dim()
	var p := UI.panel()
	dim.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	p.add_child(v)
	v.add_child(UI.label("LEAVE THE GAME?", 44, UI.YELLOW, 12))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	var stay := UI.icon_text_button("play", "KEEP PLAYING", UI.GREEN, Vector2(330, 80), 28)
	stay.pressed.connect(func(): dim.queue_free(); Sfx.play("back"))
	row.add_child(stay)
	var quit := UI.icon_text_button("close", "QUIT", UI.RED, Vector2(190, 80), 30)
	quit.pressed.connect(func(): main.quit_game())
	row.add_child(quit)
	_center(p)

func _show_achievements() -> void:
	Sfx.play("select")
	var dim := _dim()
	var p := UI.panel()
	p.custom_minimum_size = Vector2(760, 560)
	dim.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(UI.label("ACHIEVEMENTS  %d / %d" % [Save.data.ach.size(), Achievements.LIST.size()], 40, UI.YELLOW, 12))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(700, 400)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	sc.add_child(list)
	for a in Achievements.LIST:
		var got := Save.has_ach(a.id)
		var row := PanelContainer.new()
		var sb := UI.box(Color("39405a") if not got else Color("2f6f4f"), 16, 0, UI.OUT, 0)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		row.add_theme_stylebox_override("panel", sb)
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		var h := HBoxContainer.new()
		row.add_child(h)
		var ic := UI.star_icon(40, got)
		h.add_child(ic)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", -4)
		h.add_child(tv)
		var t1 := UI.label(a.name, 28, Color.WHITE, 6, HORIZONTAL_ALIGNMENT_LEFT)
		tv.add_child(t1)
		var t2 := UI.label(a.desc, 20, Color("c9cee0"), 0, HORIZONTAL_ALIGNMENT_LEFT)
		tv.add_child(t2)
		h.add_child(UI.coin_icon(28))
		h.add_child(UI.label(str(a.reward), 24, UI.YELLOW, 6))
		list.add_child(row)
	var close := UI.icon_text_button("close", "CLOSE", UI.BLUE, Vector2(240, 76), 30)
	close.pressed.connect(func(): dim.queue_free())
	v.add_child(close)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UI.drag_scroll(sc)
	_center(p)


## Game logo drawn with the display font, tilted with a speed streak.
class Logo extends Control:
	var _t := 0.0
	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
	func _draw() -> void:
		var f := UI.font()
		var c := size * 0.5
		draw_set_transform(c + Vector2(0, sin(_t * 1.6) * 4.0), -0.06, Vector2.ONE)
		for i in 4:
			var y := -10.0 + i * 22.0
			draw_line(Vector2(-330 - i * 20, y), Vector2(-250 - i * 10, y), Color(1, 1, 1, 0.5 - i * 0.1), 6)
		_word(f, "THROTTLE", Vector2(0, -24), 92, Color("ff7a1a"))
		_word(f, "TRAILS", Vector2(30, 66), 84, Color("ffd23f"))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	func _word(f: Font, text: String, at: Vector2, sz: int, col: Color) -> void:
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var p := at + Vector2(-w * 0.5, 0)
		draw_string_outline(f, p + Vector2(0, 8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 26, Color(0, 0, 0, 0.35))
		draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 24, UI.OUT)
		draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
		draw_string(f, p + Vector2(0, -sz * 0.08), text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(col.lightened(0.35), 0.35))
