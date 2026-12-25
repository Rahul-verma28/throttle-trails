extends Node
## Finger test for the menus: drags and taps with injected touches and checks what happened.
##   godot --path . --resolution 1600x720 res://scripts/tools/ui_test.tscn -- --no-gift [--shots-dir=DIR]
## Prints "UI ok ..." / "UI FAIL ..." lines and a final "UI RESULT". Never saves the game.

var main: Node
var fails := 0
var dir := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots-dir="):
			dir = a.get_slice("=", 1)
	get_window().mouse_passthrough = true    # the real mouse must not join in
	main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	add_child(main)
	await _wait(0.6)
	await _map()
	await _worlds()
	await _shop()
	await _settings()
	await _achievements()
	print("UI RESULT %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	Sfx.shutdown()
	main.queue_free()
	await _wait(0.2)
	get_tree().quit(0 if fails == 0 else 1)

func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func _check(ok: bool, what: String) -> void:
	print("UI %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1

func _mouse(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	get_viewport().push_input(e, true)

func _drag(a: Vector2, b: Vector2, steps := 12, hold := false) -> void:
	_mouse(a, true)
	var last := a
	for i in range(1, steps + 1):
		await get_tree().process_frame
		var p := a.lerp(b, float(i) / steps)
		var e := InputEventMouseMotion.new()
		e.position = p
		e.global_position = p
		e.relative = p - last
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(e, true)
		last = p
	if hold:
		await _wait(0.2)
	_mouse(b, false)
	await get_tree().process_frame

func _tap(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	get_viewport().push_input(e, true)
	_mouse(p, true)
	await _wait(0.06)
	_mouse(p, false)
	await _wait(0.25)

func _shot(n: String) -> void:
	if dir != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])

func _centre(c: Control) -> Vector2:
	return c.get_global_rect().get_center()

func _map() -> void:
	main.show_levels(0)
	await _wait(0.8)
	var m: LevelSelect = main.screen
	var cur: int = m._home.y
	await _shot("map_start")
	var stop: Control = m._live.get("s0-%d" % cur)
	var p := _centre(stop)
	var x0 := m._x
	print("UI      map: at %.0f of %.0f, view %.0f, home %s, fps %d" % [m._x, m._width, m._view_w(), m._home, Engine.get_frames_per_second()])
	await _drag(p, p + Vector2(-520, 10), 12, true)
	_check(main.screen == m, "map: dragging from the current level does not start it")
	_check(absf(m._x - x0 - 520.0 / m._k()) < 40.0, "map: the road follows the finger (%.0f for 520)" % (m._x - x0))
	x0 = m._x
	await _drag(Vector2(1000, 180), Vector2(700, 180), 5)
	await _wait(0.7)
	_check(m._x - x0 > 340.0, "map: a flick from empty scenery keeps rolling (%.0f for 300)" % (m._x - x0))
	x0 = m._x
	await _drag(Vector2(500, 200), Vector2(1100, 200), 12, true)
	_check(m._x < x0, "map: scrolls back")
	# a locked level explains itself
	m._goto = m._clamp_x(m._stop_pos(0, 30).x - m._view_w() * 0.5)
	await _wait(1.0)
	print("UI      map: level 31 at %s, x %.0f v %.0f goto %.0f" % [_centre(m._live["s0-30"]), m._x, m._v, m._goto])
	await _tap(_centre(m._live["s0-30"]))
	_check(main.screen == m and m._hint.modulate.a > 0.5 and m._hint.text != "", "map: a locked level says why (%s)" % m._hint.text)
	# the join between worlds 1 and 2
	m._goto = m._clamp_x(m._ox[1] - LevelSelect.GAP * 0.5 - m._view_w() * 0.5)
	await _wait(1.6)
	await _shot("map_gate")
	# the road is really drawn wherever you stop (pieces once vanished when their left end left the screen)
	var gaps := 0
	for l in [7, 12, 24, 36, 38]:
		m._goto = -1.0
		m._v = 0.0
		m._x = m._clamp_x(m._stop_pos(0, l).x - 400.0)
		m._place()
		await _wait(0.35)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		for i in range(l, l + 7):
			if i + 1 >= m._first_pt[1] - 1:
				break
			var p2 := (m._pts[i] + m._pts[i + 1]) * 0.5 - Vector2(m._x, 0)
			var dark := false
			for dy in range(-40, 41, 8):
				var c := img.get_pixel(clampi(int(p2.x), 0, 1599), clampi(int(p2.y) + dy, 0, 719))
				dark = dark or (absf(c.r - 0.227) < 0.05 and absf(c.g - 0.24) < 0.05 and absf(c.b - 0.29) < 0.06)
			gaps += 0 if dark else 1
	_check(gaps == 0, "map: no gaps in the road (%d)" % gaps)
	# ride the whole road end to end: smooth, and nothing left behind
	var worst := 0.0
	var most := 0
	var n0 := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var seen := {}
	m._x = 0.0
	while m._x < m._clamp_x(1e9) - 1.0:
		m._x = m._clamp_x(m._x + 95.0)
		m._goto = m._x
		m._place()
		var t := Time.get_ticks_usec()
		await get_tree().process_frame
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		if ms > 40.0:
			print("UI      map: %.0f ms frame at x %.0f, world %d" % [ms, m._x, m.world + 1])
		worst = maxf(worst, ms)
		most = maxi(most, m._live.size())
		seen[m.world] = true
	await _wait(0.8)
	await _shot("map_end")
	_check(seen.size() == Db.worlds.size(), "map: the road passes through all %d worlds" % seen.size())
	_check(most < 60, "map: at most %d things alive at once" % most)
	_check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) <= n0, "map: nothing leaked")
	print("UI      map: slowest frame %.1f ms" % worst)
	for w in Db.worlds.size():
		for l in Db.level_count(w):
			var q := m._stop_pos(w, l)
			if q.y < 230.0 or q.y > 580.0:
				_check(false, "map: stop %d-%d off the road band (y %.0f)" % [w + 1, l + 1, q.y])
	if cur >= 0:
		await _tap(_centre(m._find_btn))
		await _wait(2.5)
		var s: Control = m._live.get("s0-%d" % cur)
		_check(s != null and get_viewport().get_visible_rect().has_point(_centre(s)), "map: MY LEVEL comes back to your level")
		await _tap(_centre(s))
		await _wait(0.4)
		_check(main.screen is Game, "map: tapping a level starts it")

func _find_scroll(n: Node) -> ScrollContainer:
	return n.find_children("*", "ScrollContainer", true, false)[0]

## Drag from the middle of whatever is in the list; the list must move and the screen must stay.
func _list(what: String, horiz: bool) -> void:
	var sc := _find_scroll(main.screen)
	var r := sc.get_global_rect()
	if horiz:
		sc.scroll_horizontal = 0
	else:
		sc.scroll_vertical = 0
	await _wait(0.1)
	var scr: Node = main.screen
	var coins = Save.data.coins
	for fx in [0.3, 0.86]:
		var a := r.position + r.size * Vector2(fx, 0.7)
		var before := sc.scroll_horizontal if horiz else sc.scroll_vertical
		await _drag(a, a + (Vector2(-200, 0) if horiz else Vector2(0, -200)), 10, true)
		var moved := (sc.scroll_horizontal if horiz else sc.scroll_vertical) - before
		_check(moved > 90 and main.screen == scr, "%s: drag at %d%% scrolls (%d) and presses nothing" % [what, fx * 100, moved])
	_check(Save.data.coins == coins, "%s: nothing bought" % what)
	await _shot(what)

func _worlds() -> void:
	main.show_worlds()
	await _wait(0.8)
	await _list("worlds", true)

func _shop() -> void:
	for t in ["bikes", "riders"]:
		main.show_garage(t)
		await _wait(0.7)
		await _list("shop_" + t, false)

func _settings() -> void:
	main.show_settings()
	await _wait(0.6)
	var sc := _find_scroll(main.screen)
	if sc.get_v_scroll_bar().max_value - sc.get_v_scroll_bar().page > 95:
		await _list("settings", false)
	else:
		print("UI      settings: fits without scrolling")
	await _shot("settings")

func _achievements() -> void:
	main.show_home()
	await _wait(0.6)
	await _shot("home")
	main.screen._show_achievements()
	await _wait(0.5)
	await _list("achievements", false)
