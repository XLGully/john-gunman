class_name GameMenu
extends CanvasLayer
## Main menu, pause menu, level list, settings, HUD layout and dev tweaks. One page shows at
## a time and Esc goes back one. Belongs to one local player: their seat's settings, and
## their input is what stops while it is open.
##
## Pausing the world is only allowed offline. Online the match carries on behind the menu.

signal level_chosen(id: String)
signal restart_requested
signal main_menu_requested
signal cheat_requested(id: String)

const TITLE := "JOHN GUNMAN"
const TAGLINE := "Big guns, big men, big fun"
const VEIL := Color(0.015, 0.035, 0.06, 0.82)

var player: Player
var hud: Hud
var levels: Array[Dictionary] = []

var _stack: Array[String] = []
var _root := Control.new()
var _veil := ColorRect.new()
var _page: Control
var _keep_running := false


func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_root.theme = MenuKit.theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_veil.color = VEIL
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_veil)


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


func is_open() -> bool:
	return not _stack.is_empty()


func current_page() -> String:
	return _stack.back() if is_open() else ""


## page: "main", "pause", "levels", "settings", "dev", "hud".
func open(page: String) -> void:
	if _stack.has(page):
		_stack.resize(_stack.find(page) + 1)
	else:
		_stack.append(page)
	_show_page()


## One step back. The main menu is the bottom: there is no game to go back to.
func back() -> void:
	if current_page() == "main":
		return
	_stack.pop_back()
	if _stack.is_empty():
		close()
	else:
		_show_page()


func close() -> void:
	_stack.clear()
	_drop_page()
	visible = false
	get_tree().paused = false
	hud.visible = true
	player.input_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if hud.is_picking_upgrade() else Input.MOUSE_MODE_CAPTURED


var _nav_axis := Vector2.ZERO

func _input(event: InputEvent) -> void:
	if is_open() and event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		Pad._input(event)
		var axis: int = event.axis
		get_viewport().set_input_as_handled()
		var direction := signf(event.axis_value) if absf(event.axis_value) > 0.6 else 0.0
		if direction != 0 and direction != _nav_axis[axis]:
			if axis == 0:
				_nav_key(KEY_RIGHT if direction > 0 else KEY_LEFT)
			else:
				_nav_key(KEY_DOWN if direction > 0 else KEY_UP)
		_nav_axis[axis] = direction
		return
	if is_open() and event is InputEventJoypadButton:
		var keys := {JOY_BUTTON_A: KEY_ENTER, JOY_BUTTON_DPAD_DOWN: KEY_DOWN,
			JOY_BUTTON_DPAD_UP: KEY_UP, JOY_BUTTON_DPAD_LEFT: KEY_LEFT, JOY_BUTTON_DPAD_RIGHT: KEY_RIGHT}
		if keys.has(event.button_index):
			Pad.active = true
			get_viewport().set_input_as_handled()
			if event.pressed:
				_nav_key(keys[event.button_index])
			return
	if not event is InputEventJoypadButton or not event.pressed:
		return
	if event.button_index == JOY_BUTTON_START or (is_open() and event.button_index in [JOY_BUTTON_B, JOY_BUTTON_BACK]):
		get_viewport().set_input_as_handled()
		if is_open():
			back()
		else:
			open("pause")


func _nav_key(code: Key) -> void:
	for down in [true, false]:
		var press := InputEventKey.new()
		press.keycode = code
		press.pressed = down
		get_viewport().push_input(press)
	Pad.active = true
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null:
		return
	var used := is_open()  # nothing behind an open menu hears the keyboard
	if key.pressed and not key.echo:
		if event.is_action_pressed("release_mouse"):
			used = true
			if is_open():
				back()
			else:
				open("pause")
		elif key.physical_keycode == KEY_F2 or key.physical_keycode == KEY_F6:
			used = true
			var page := "levels" if key.physical_keycode == KEY_F2 else "dev"
			if current_page() == page:
				back()
			else:
				open(page)
	if used:
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ pages
func _on_main_menu() -> bool:
	return is_open() and _stack[0] == "main"


func _show_page() -> void:
	_drop_page()
	visible = true
	var id := current_page()
	_veil.visible = id != "hud" and (id != "dev" or _on_main_menu())
	hud.visible = not _on_main_menu() or id == "hud"
	player.input_enabled = false
	_apply_pause()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	match id:
		"main": _page = _main_page()
		"pause": _page = _pause_page()
		"levels": _page = _levels_page()
		"settings": _page = _settings_page()
		"controller":
			var controls := preload("res://ui/menu/controller_page.gd").new()
			controls.back_requested.connect(back)
			_page = _centred(controls)
		"hud": _page = _hud_page()
		"dev": _page = _dev_page()
	_root.add_child(_page)
	_focus_first.call_deferred()


func _drop_page() -> void:
	if _page != null:
		_root.remove_child(_page)
		_page.queue_free()
		_page = null


func _apply_pause() -> void:
	var offline := multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer
	var watching := _keep_running and current_page() == "dev" and not _on_main_menu()
	get_tree().paused = offline and not watching


func _main_page() -> Control:
	var v := _column(TITLE, 72)
	var tagline := MenuKit.label(TAGLINE, 34, HudArt.GOLD)
	v.add_child(tagline)
	v.move_child(tagline, 1)  # straight under the title
	_big(v, "PLAY", open.bind("levels"))
	_big(v, "SETTINGS", open.bind("settings"))
	_big(v, "DEV TWEAKS", open.bind("dev"))
	_big(v, "QUIT", _quit)
	_tweak_note(v)
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	var ring := MenuRing.new()
	ring.anchor_left = 1.0
	ring.anchor_right = 1.0
	ring.anchor_top = 0.5
	ring.anchor_bottom = 0.5
	ring.offset_left = -690
	ring.offset_right = -90
	ring.offset_top = -300
	ring.offset_bottom = 300
	page.add_child(ring)
	page.add_child(v)
	return page


func _pause_page() -> Control:
	var v := _column("PAUSED" if get_tree().paused else "MENU", 56)
	_big(v, "RESUME", close)
	_big(v, "RESTART LEVEL", func() -> void: restart_requested.emit())
	_big(v, "LEVELS", open.bind("levels"))
	_big(v, "SETTINGS", open.bind("settings"))
	_big(v, "DEV TWEAKS", open.bind("dev"))
	_big(v, "MAIN MENU", func() -> void: main_menu_requested.emit())
	_big(v, "QUIT", _quit)
	_tweak_note(v)
	return v


func _levels_page() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.add_child(MenuKit.heading("PICK A LEVEL", 40))
	if not RunState.carried.is_empty():
		var n := RunState.carried.size()
		var fresh := MenuKit.button("CARRYING %d UPGRADE%s  -  click to start fresh" % [n, "" if n == 1 else "S"], Callable(), 20)
		fresh.pressed.connect(func() -> void:
			RunState.start_fresh()
			fresh.disabled = true
			fresh.text = "Starting fresh from the next level you pick")
		v.add_child(fresh)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size = Vector2(1040, minf(ceilf(levels.size() / 2.0) * 60.0, 560.0))
	v.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)
	for i in range(levels.size()):
		var id: String = levels[i]["id"]
		var number: int = levels[i]["number"]
		var b := MenuKit.button(KitSection.label(number, levels[i]["name"]), func() -> void: level_chosen.emit(id), 22, Vector2(504, 48))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if number >= 1 and number <= 9:
			var ev := InputEventKey.new()
			ev.physical_keycode = (KEY_0 + number) as Key
			var sc := Shortcut.new()
			sc.events = [ev]
			b.shortcut = sc
		grid.add_child(b)
	var done := MenuKit.button("BACK", back, 22, Vector2(200, 50))
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(done)
	return _centred(v)


func _settings_page() -> Control:
	var s := SettingsPage.new(player.seat)
	s.back_requested.connect(back)
	s.controller_requested.connect(open.bind("controller"))
	s.hud_layout_requested.connect(open.bind("hud"))
	return _centred(s)


func _hud_page() -> Control:
	var h := HudLayoutPage.new(player.seat)
	h.back_requested.connect(back)
	return h


## Docked to the right, so the fight stays in view on the left.
func _dev_page() -> Control:
	var d := DevTweaksPage.new(not _on_main_menu(), _keep_running, player.god_mode)
	d.back_requested.connect(back)
	d.cheat_requested.connect(func(id: String) -> void: cheat_requested.emit(id))
	d.run_toggled.connect(func(on: bool) -> void:
		_keep_running = on
		_apply_pause())
	d.anchor_left = 1.0
	d.anchor_right = 1.0
	d.anchor_bottom = 1.0
	d.offset_left = -870
	d.offset_right = -16
	d.offset_top = 16
	d.offset_bottom = -16
	return d


func _quit() -> void:
	get_tree().quit()


# ------------------------------------------------------------------ building blocks
func _column(title: String, px: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.anchor_bottom = 1.0
	v.offset_left = 120
	v.offset_right = 520
	v.add_child(MenuKit.heading(title, px))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 18)
	v.add_child(gap)
	return v


func _big(into: VBoxContainer, text: String, on_press: Callable) -> void:
	var b := MenuKit.button(text, on_press, 28, Vector2(400, 58))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	into.add_child(b)


## Forgotten tweaks make the game feel wrong for no visible reason, so say they are on.
func _tweak_note(into: VBoxContainer) -> void:
	var n := Tuning.get_tweaks().size()
	if n > 0:
		into.add_child(MenuKit.label("%d dev tweak%s switched on" % [n, "" if n == 1 else "s"], 16, MenuKit.SOFT))


func _centred(c: Control) -> Control:
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(c)
	return mid


func _focus_first() -> void:
	if _page == null or _page is HudLayoutPage:
		return
	for b: Button in _page.find_children("*", "Button", true, false):
		if not b.disabled:
			b.grab_focus()
			return


## Same 900-high page as the HUD, so the layout editor lines up with it.
func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	var k := maxf(view.y / Hud.PAGE_H, 0.01)
	_root.scale = Vector2(k, k)
	_root.size = view / k
