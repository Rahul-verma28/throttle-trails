extends Control
class_name SettingsScreen
## Settings: audio, haptics, controls (Classic / Easy Ride), layout, quality, credits.

var main
var world := 0
var tab := ""
var ui: Control
## overlay: opened from the pause menu over a level (no menu background, no reset, closes back to pause)
var overlay := false
var on_close := Callable()
var music_track := "menu"

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not overlay:
		var bg := MenuBg.new()
		add_child(bg)
		bg.build(Db.worlds[0], false)
		bg.speed = 40.0
	var layer := CanvasLayer.new()
	layer.layer = 12 if overlay else 2
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)
	_build()

func _build() -> void:
	for c in ui.get_children():
		c.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.09, 0.88) if overlay else Color(0.05, 0.05, 0.12, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(dim)
	var back := UI.icon_button("back", UI.PURPLE, 80)
	back.position = Vector2(28, 20)
	back.pressed.connect(close)
	ui.add_child(back)
	var title := UI.label("SETTINGS", 50, Color.WHITE, 14)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_left = -300
	title.offset_right = 300
	title.offset_top = 22
	title.offset_bottom = 92
	ui.add_child(title)
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.offset_top = 110
	sc.offset_left = 120
	sc.offset_right = -120
	sc.offset_bottom = -20
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ui.add_child(sc)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 40)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(cols)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 14)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 14)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	left.add_child(_toggle("Sound effects", "sound"))
	left.add_child(_toggle("Music", "music", func(on): if on: Sfx.music(music_track) else: Sfx.music_stop()))
	left.add_child(_toggle("Vibration", "vibrate"))
	left.add_child(_toggle("Race my best (ghost)", "ghost"))
	left.add_child(_choice("Graphics", "quality", [[0, "LOW"], [1, "HIGH"]]))
	left.add_child(_choice("Bike art", "art", [["rendered", "3D"], ["classic", "CLASSIC"]]))
	right.add_child(_choice("Controls", "controls", [["classic", "CLASSIC"], ["easy", "EASY RIDE"]]))
	var hint := UI.label("Easy Ride: gas is automatic, just lean. Great for little riders!", 18, Color("c9cee0"), 0, HORIZONTAL_ALIGNMENT_LEFT)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.custom_minimum_size = Vector2(440, 0)
	right.add_child(hint)
	right.add_child(_toggle("Left-handed buttons", "lefty"))
	right.add_child(_toggle("Tilt phone to lean", "tilt"))
	right.add_child(_choice("Button size", "btn_scale", [[0.85, "S"], [1.0, "M"], [1.2, "L"]]))
	if Save.setting("tilt"):
		right.add_child(_choice("Tilt sensitivity", "tilt_sens", [[0.7, "LOW"], [1.0, "MID"], [1.4, "HIGH"]]))
		var th := UI.label("Tilt: turn the phone like a steering wheel. Right side down leans forward, left side down leans back.", 18, Color("c9cee0"), 0, HORIZONTAL_ALIGNMENT_LEFT)
		th.autowrap_mode = TextServer.AUTOWRAP_WORD
		th.custom_minimum_size = Vector2(440, 0)
		right.add_child(th)
	if overlay:
		var note := UI.label("Graphics and bike art change from the next ride.", 18, Color("c9cee0"), 0, HORIZONTAL_ALIGNMENT_LEFT)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD
		note.custom_minimum_size = Vector2(440, 0)
		left.add_child(note)
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	right.add_child(row)
	var cr := UI.icon_text_button("star", "CREDITS", UI.BLUE, Vector2(220, 70), 26)
	cr.pressed.connect(_credits)
	row.add_child(cr)
	var rs := UI.icon_text_button("restart", "RESET", UI.RED, Vector2(220, 70), 26)
	rs.pressed.connect(_reset)
	row.add_child(rs)
	UI.drag_scroll(sc)

func close() -> void:
	Sfx.play("back")
	if overlay:
		if on_close.is_valid():
			on_close.call()
		queue_free()
	else:
		main.show_home()

## Android Back while open as an overlay
func on_back() -> void:
	close()

func _row(text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var l := UI.label(text, 28, Color.WHITE, 8, HORIZONTAL_ALIGNMENT_LEFT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h

func _toggle(text: String, key: String, cb := Callable()) -> Control:
	var h := _row(text)
	var on: bool = Save.setting(key)
	var b := UI.button("ON" if on else "OFF", UI.GREEN if on else Color("5a5f75"), Vector2(130, 64), 28)
	b.pressed.connect(func():
		Save.set_setting(key, not Save.setting(key))
		if cb.is_valid():
			cb.call(Save.setting(key))
		Sfx.play("toggle")
		_build())
	h.add_child(b)
	return h

func _choice(text: String, key: String, opts: Array) -> Control:
	var h := _row(text)
	for o in opts:
		var on: bool = Save.setting(key) == o[0]
		var b := UI.button(o[1], UI.ORANGE if on else Color("5a5f75"), Vector2(maxf(80.0, o[1].length() * 22.0 + 30.0), 64), 24)
		b.pressed.connect(func():
			Save.set_setting(key, o[0])
			Sfx.play("toggle")
			_build())
		h.add_child(b)
	return h

func _popup(title: String, body: String, buttons: Array) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.08, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(dim)
	var p := UI.panel()
	p.custom_minimum_size = Vector2(700, 0)
	dim.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	v.add_child(UI.label(title, 40, UI.YELLOW, 12))
	var l := UI.label(body, 20, Color.WHITE, 0, HORIZONTAL_ALIGNMENT_LEFT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(640, 0)
	v.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	for bdef in buttons:
		var b := UI.button(bdef[0], bdef[1], Vector2(220, 70), 28)
		var cb: Callable = bdef[2]
		b.pressed.connect(func(): dim.queue_free(); if cb.is_valid(): cb.call())
		row.add_child(b)
	await get_tree().process_frame
	UI.keep_centered(p, ui)
	UI.pop_in(p)

func _credits() -> void:
	_popup("CREDITS", "Throttle Trails — an original stunt-bike game.\n\nGame design, code and art: made with Godot Engine (MIT).\nSound effects: Kenney (CC0) — kenney.nl\nFonts: Fredoka and Nunito (SIL Open Font License).\nMusic: see CREDITS.md in the game files.\n\nAds: Google AdMob, child-safe and not personalised. The game also works offline.\nPrivacy: rahul-verma28.github.io/throttle-trails", [["OK", UI.BLUE, Callable()]])

func _reset() -> void:
	_popup("RESET PROGRESS?", "This deletes all stars, coins, bikes and riders on this device. It cannot be undone.", [["CANCEL", UI.BLUE, Callable()], ["RESET", UI.RED, func():
		Save.data = Save._defaults()
		Save.save_game()
		main.show_home()]])
