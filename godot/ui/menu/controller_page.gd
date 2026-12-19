extends PanelContainer

signal back_requested

func _init() -> void:
	add_theme_stylebox_override("panel", MenuKit.panel_box())
	custom_minimum_size.x = 820
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	box.add_child(MenuKit.heading("CONTROLLER", 38))
	box.add_child(MenuKit.label("Keyboard and controller are both available. Southpaw swaps the sticks.", 18))
	var layout := MenuKit.button(str(Pad.value("layout")).to_upper())
	var guide := MenuKit.label(Pad.guide(), 20, HudArt.GOLD)
	layout.pressed.connect(func() -> void:
		Pad.set_option("layout", "standard" if Pad.value("layout") == "southpaw" else "southpaw")
		layout.text = str(Pad.value("layout")).to_upper()
		guide.text = Pad.guide())
	box.add_child(MenuKit.row("Stick layout", layout))
	_add_slider(box, "Look speed (degrees/sec)", "speed", 60, 420, 10)
	_add_slider(box, "Stick deadzone", "deadzone", 0.05, 0.45, 0.01)
	box.add_child(MenuKit.row("Invert vertical look", MenuKit.toggle(Pad.value("invert"),
		func(on: bool) -> void: Pad.set_option("invert", on))))
	box.add_child(guide)
	box.add_child(MenuKit.label("Cards: D-pad left / right, A pick, X reroll. Press Menu to skip the briefing.", 17))
	box.add_child(MenuKit.button("RESTORE STUDIO DEFAULTS", _reset))
	box.add_child(MenuKit.button("BACK", func() -> void: back_requested.emit()))

func _reset() -> void:
	Settings.set_player(0, "controller", {})
	back_requested.emit()

func _add_slider(box: VBoxContainer, title: String, key: String, low: float, high: float, step: float) -> void:
	var slider := MenuKit.slider(low, high, step, float(Pad.value(key)))
	var label := MenuKit.label(str(slider.value))
	label.custom_minimum_size.x = 78
	slider.value_changed.connect(func(v: float) -> void:
		label.text = str(v)
		Pad.set_option(key, v))
	var row := MenuKit.row(title, slider)
	row.add_child(label)
	box.add_child(row)
