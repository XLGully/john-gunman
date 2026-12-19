class_name SettingsPage
extends PanelContainer
## Settings: sound and window for this PC, look and HUD for one local seat.

signal back_requested
signal hud_layout_requested
signal controller_requested


func _init(seat: int) -> void:
	add_theme_stylebox_override("panel", MenuKit.panel_box())
	custom_minimum_size = Vector2(1160, 0)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 18)
	add_child(page)
	page.add_child(MenuKit.heading("SETTINGS", 40))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 60)
	page.add_child(cols)

	var pc := _column(cols, "SOUND AND WINDOW")
	pc.add_child(_slider_row("Master volume", 0.0, 1.0, 0.05, Settings.get_value("master_volume"),
		func(v: float) -> void: Settings.set_value("master_volume", v),
		func(v: float) -> String: return "%d%%" % roundi(v * 100.0)))
	for pair: Array in [["Voice lines", "voice_lines"], ["Fullscreen", "fullscreen"], ["VSync", "vsync"]]:
		var key: String = pair[1]
		pc.add_child(MenuKit.row(pair[0], MenuKit.toggle(Settings.get_value(key),
			func(on: bool) -> void: Settings.set_value(key, on))))

	pc.add_child(MenuKit.row("Controller", MenuKit.button("CONFIGURE", func() -> void: controller_requested.emit())))

	var me := _column(cols, "PLAYER %d" % (seat + 1))
	me.add_child(_slider_row("Mouse sensitivity", 0.1, 3.0, 0.05, Settings.get_player(seat, "mouse_sens"),
		func(v: float) -> void: Settings.set_player(seat, "mouse_sens", v),
		func(v: float) -> String: return "%.2f" % v))
	me.add_child(_slider_row("Field of view", 60.0, 110.0, 1.0, Settings.get_player(seat, "fov"),
		func(v: float) -> void: Settings.set_player(seat, "fov", v),
		func(v: float) -> String: return str(roundi(v))))
	for pair: Array in [["Invert look", "invert_y"], ["Medal text", "medal_text"], ["Controls list", "show_controls"]]:
		var key: String = pair[1]
		me.add_child(MenuKit.row(pair[0], MenuKit.toggle(Settings.get_player(seat, key),
			func(on: bool) -> void: Settings.set_player(seat, key, on))))
	me.add_child(MenuKit.row("HUD layout", MenuKit.button("MOVE THINGS", func() -> void: hud_layout_requested.emit())))
	var done := MenuKit.button("BACK", func() -> void: back_requested.emit(), 22, Vector2(200, 50))
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	page.add_child(done)


func _column(into: Container, title: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(MenuKit.label(title, 20, MenuKit.SOFT))
	into.add_child(v)
	return v


func _slider_row(text: String, lo: float, hi: float, step: float, value: float, set_to: Callable, show_as: Callable) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var s := MenuKit.slider(lo, hi, step, value)
	var shown := MenuKit.label(show_as.call(value))
	shown.custom_minimum_size = Vector2(70, 0)
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(v: float) -> void:
		shown.text = show_as.call(v)
		set_to.call(v))
	h.add_child(s)
	h.add_child(shown)
	return MenuKit.row(text, h)
