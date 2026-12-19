extends SceneTree
## Drives the menus of the real game with real mouse and key events, and checks settings, dev
## tweaks and the HUD layout do what they say. Needs a renderer (not --headless):
##   godot --path . -s res://tests/menu_test.gd -- --out=C:/some/dir
## Saves a picture of every page. Prints MENU TEST: PASS / FAIL. Never touches the saved
## settings of this PC: it writes to its own folder.

var _out := "user://menu_test"
var _fails: Array[String] = []
var _checks := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	root.mouse_passthrough = true  # the real mouse must not join in
	await process_frame
	var st := root.get_node("Settings")
	var tn := root.get_node("Tuning")
	var rs := root.get_node("RunState")
	_check(not st.get("persistent"), "a test run does not write this PC's settings")
	_check(st.call("get_value", "voice_lines") == true, "voice lines are on by default")

	change_scene_to_file("res://main.tscn")
	await _settle()
	var menu := _menu()
	_check(menu.call("current_page") == "main" and paused, "the game opens on the main menu, paused")
	_check(not _hud().visible, "no HUD behind the main menu")
	await _shot("1_main")
	await _key(KEY_ESCAPE)
	_check(menu.call("current_page") == "main", "Esc does nothing on the main menu")

	await _press("SETTINGS")
	_check(menu.call("current_page") == "settings", "SETTINGS opens")
	await _press_row("Voice lines")
	_check(st.call("get_value", "voice_lines") == false, "voice lines can be switched off")
	await _press_row("Voice lines")
	_check(st.call("get_value", "voice_lines") == true, "and on again")
	await _press_row("Invert look")
	_check(st.call("get_player", 0, "invert_y") == true and st.call("get_player", 1, "invert_y") == false, "invert look changes seat 1 only")
	await _shot("2_settings")
	await _press("BACK")
	await _press("PLAY")
	_check(menu.call("current_page") == "levels", "PLAY opens the level list")
	await _shot("3_levels")
	var shown: Array[String] = []
	for b: Node in root.find_children("*", "Button", true, false):
		if (b as Button).text.left(2).is_valid_int():
			shown.append((b as Button).text)
	print("  levels: ", shown)
	var in_order := shown.size() >= 15
	for i in range(shown.size()):
		in_order = in_order and shown[i].begins_with("%02d  " % (i + 1))
	_check(in_order, "levels are listed 01, 02, 03... with no gaps or repeats")
	await _press_starting("13 ")
	await _settle()
	_check(rs.get("level_id") == "ring" and not paused and not _menu().call("is_open"), "picking a level starts it")
	_check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "and takes the mouse")
	var p := _player()
	_check(p.get("invert_y") == true, "the new level's player has the setting")
	st.call("set_player", 0, "fov", 100.0)
	await _wait(0.2)
	_check(is_equal_approx((p.get("camera") as Camera3D).fov, 100.0), "field of view changes live")
	st.call("set_player", 0, "fov", 75.0)

	# pause
	await _key(KEY_ESCAPE)
	menu = _menu()
	_check(menu.call("current_page") == "pause" and paused and p.get("input_enabled") == false, "Esc pauses")
	await _shot("4_pause")
	await _key(KEY_ESCAPE)
	_check(not menu.call("is_open") and not paused and p.get("input_enabled") == true, "Esc again resumes")

	# dev tweaks
	await _key(KEY_F6)
	_check(menu.call("current_page") == "dev" and paused, "F6 opens dev tweaks")
	var before: float = tn.call("get_float", "m60.fire_rate_rpm")
	var line := _find(LineEdit, func(e: LineEdit) -> bool: return e.get_parent().get("path") == "m60.fire_rate_rpm") as LineEdit
	await _click(_mid(line))
	for c: String in "900":
		await _type(c)
	await _key(KEY_ENTER)
	_check(is_equal_approx(tn.call("get_float", "m60.fire_rate_rpm"), 900.0), "typing a fire rate changes the gun's number")
	await _shot("5_dev")
	var row := line.get_parent()
	var slider := row.get("_slider") as HSlider
	var r := slider.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, slider.size)
	await _click(Vector2(r.position.x + r.size.x * 0.25, r.get_center().y))
	var dragged: float = tn.call("get_float", "m60.fire_rate_rpm")
	_check(dragged > 200.0 and dragged < 600.0, "so does the slider (%.0f)" % dragged)
	tn.call("reload")
	_check(is_equal_approx(tn.call("get_float", "m60.fire_rate_rpm"), dragged), "a tweak survives an F7 file reload")
	tn.call("apply_modifier", "m60.fire_rate_rpm", 111.0)
	_check(is_equal_approx(tn.call("get_float", "m60.fire_rate_rpm"), 111.0), "an upgrade still goes on top of a tweak")
	tn.call("clear_modifiers")
	_check(not tn.call("set_tweak", "m60.fire_rate_rpm", "fast") and not tn.call("set_tweak", "no.such", 1.0), "nonsense is refused")
	_check(tn.call("set_tweak", "sections.0.waves.0.henchmen", 3.0) and int(tn.call("get_array", "sections")[0]["waves"][0]["henchmen"]) == 3, "wave sizes can be tweaked")

	# saved and loaded, in our own folder
	st.set("folder", _out.trim_suffix("/") + "/")
	st.set("persistent", true)
	st.call("save_now")
	st.call("set_player", 0, "invert_y", false)
	tn.call("clear_tweaks")
	_check(is_equal_approx(tn.call("get_float", "m60.fire_rate_rpm"), before), "reset goes back to the files")
	st.call("load_now")
	_check(st.call("get_player", 0, "invert_y") == true and is_equal_approx(tn.call("get_float", "m60.fire_rate_rpm"), dragged), "settings and tweaks come back after a restart")
	st.set("persistent", false)
	await _press("RESET ALL")
	_check((tn.call("get_tweaks") as Dictionary).is_empty(), "RESET ALL clears every tweak")

	await _press("KEEP GAME RUNNING")
	_check(not paused, "the game can run behind the panel")
	await _press("GOD MODE")
	_check(p.get("god_mode") == true, "god mode")
	await _press("FILL AURA")
	_check((p.get("aura") as Object).call("is_ready"), "fill aura")
	var search := _find(LineEdit, func(e: LineEdit) -> bool: return e.placeholder_text == "search") as LineEdit
	await _click(_mid(search))
	for c: String in "chance":
		await _type(c)
	_check(_find(LineEdit, func(e: LineEdit) -> bool: return e.get_parent().get("path") == "henchman.yeet_chance") != null, "search finds numbers in any group")
	await _shot("6_dev_search")
	await _press("BACK")
	_check(not menu.call("is_open") and not paused, "BACK returns to the fight")

	# HUD layout
	var hud := _hud()
	var ammo := hud.get("_ammo") as Control
	var home := ammo.get_global_transform_with_canvas().origin
	await _key(KEY_ESCAPE)
	await _press("SETTINGS")
	await _press("MOVE THINGS")
	await _shot("7_layout")
	var k := root.get_visible_rect().size.y / 900.0
	var page := root.get_visible_rect().size / k
	var from := Vector2(page.x - 180, page.y - 120) * k
	await _drag(from, from + Vector2(-500, -60) * k)
	var moved := ammo.get_global_transform_with_canvas().origin - home
	_check(moved.distance_to(Vector2(-500, -60) * k) < 3.0, "dragging moves the gun on the HUD (%s)" % moved)
	await _wheel(from + Vector2(-500, -60) * k, 4)
	_check(ammo.get_global_transform_with_canvas().get_scale().x > k * 1.15, "the wheel makes it bigger")
	await _drag(from + Vector2(-500, -60) * k, Vector2(5, 5))
	var box: Rect2 = (load("res://ui/hud_layout.gd") as GDScript).call("placed", "ammo", 0, page)
	_check(Rect2(Vector2.ZERO, page).grow(0.5).encloses(box), "a piece cannot be dragged off the screen")
	await _shot("8_layout_moved")
	await _press("RESET ALL")
	_check(ammo.get_global_transform_with_canvas().origin.distance_to(home) < 0.5, "reset puts it back exactly")
	await _press("DONE")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	_check(not menu.call("is_open"), "Esc steps all the way out")
	await _wait(0.5)
	await _shot("9_game")

	# cards on screen keep the mouse when the menu closes
	rs.call("offer_upgrades")
	await _wait(1.5)
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	_check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and hud.call("is_picking_upgrade"), "closing the menu over augment cards leaves the mouse free")

	await _key(KEY_ESCAPE)
	await _press("MAIN MENU")
	await _settle()
	_check(_menu().call("current_page") == "main" and paused, "MAIN MENU goes back to the start")

	for f in _fails:
		print("  FAIL ", f)
	print("MENU TEST: %s (%d checks)  %s" % ["PASS" if _fails.is_empty() else "FAIL", _checks, _out])
	quit(0 if _fails.is_empty() else 1)


# ------------------------------------------------------------------ helpers
func _menu() -> Node:
	return current_scene.get("menu")


func _hud() -> CanvasLayer:
	return current_scene.get("hud")


func _player() -> Node:
	return current_scene.get("local_player")


func _settle() -> void:
	for i in range(8):
		await process_frame
	await _wait(0.5)


func _wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout


func _find(type: Variant, test: Callable) -> Control:
	for n in _menu().find_children("*", "", true, false):
		if is_instance_of(n, type) and (n as Control).is_visible_in_tree() and test.call(n):
			return n
	return null


func _mid(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


func _press(text: String) -> void:
	var b := _find(Button, func(x: Button) -> bool: return x.text == text)
	_check(b != null, "button %s is there" % text)
	if b != null:
		await _click(_mid(b))


func _press_starting(text: String) -> void:
	await _click(_mid(_find(Button, func(x: Button) -> bool: return x.text.begins_with(text))))


func _press_row(text: String) -> void:
	var l := _find(Label, func(x: Label) -> bool: return x.text == text)
	await _click(_mid(l.get_parent().get_child(1) as Control))


func _send(e: InputEvent) -> void:
	root.push_input(e)
	await process_frame
	await process_frame


func _motion(at: Vector2, held: bool = false) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0 as MouseButtonMask
	await _send(m)


func _button(at: Vector2, down: bool, which: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = which
	b.position = at
	b.global_position = at
	b.pressed = down
	await _send(b)


func _click(at: Vector2) -> void:
	await _motion(at)
	await _button(at, true)
	await _button(at, false)


func _drag(from: Vector2, to: Vector2) -> void:
	await _motion(from)
	await _button(from, true)
	await _motion(from.lerp(to, 0.5), true)
	await _motion(to, true)
	await _button(to, false)


func _wheel(at: Vector2, times: int) -> void:
	await _motion(at)
	for i in range(times):
		await _button(at, true, MOUSE_BUTTON_WHEEL_UP)
		await _button(at, false, MOUSE_BUTTON_WHEEL_UP)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		await _send(e)


func _type(c: String) -> void:
	var e := InputEventKey.new()
	e.unicode = c.unicode_at(0)
	e.keycode = OS.find_keycode_from_string(c.to_upper())
	e.pressed = true
	await _send(e)


func _shot(shot: String) -> void:
	await _wait(0.15)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, shot])


func _check(ok: bool, what: String) -> void:
	_checks += 1
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails.append(what)
