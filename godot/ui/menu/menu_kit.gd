class_name MenuKit
extends RefCounted
## Look and building blocks shared by the menus, matched to the Orbit HUD: see-through ink
## plates, hairline segmented gauges, gold for what is selected or changed.

const BACK := Color("060d16")
const PLATE := Color(0.02, 0.05, 0.085, 0.72)
const PLATE_LIT := Color(0.09, 0.14, 0.19, 0.9)
const LINE := HudArt.TRACK
const TEXT := HudArt.WHITE
const SOFT := Color("a5b1b8")
const SLIDER_PIN: Texture2D = preload("res://ui/hud_art/slider_pin.png")


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = HudArt.FONT
	t.default_font_size = 18
	t.set_stylebox("normal", "Button", plate(PLATE, LINE, 3))
	t.set_stylebox("hover", "Button", plate(PLATE_LIT, HudArt.GOLD, 6))
	t.set_stylebox("pressed", "Button", plate(HudArt.GOLD, HudArt.GOLD, 6))
	t.set_stylebox("hover_pressed", "Button", plate(HudArt.GOLD.lightened(0.25), HudArt.GOLD, 6))
	t.set_stylebox("disabled", "Button", plate(Color(PLATE, 0.35), Color(LINE, 0.4), 3))
	t.set_stylebox("focus", "Button", plate(Color.TRANSPARENT, HudArt.GOLD, 6))
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", HudArt.GOLD)
	t.set_color("font_focus_color", "Button", HudArt.GOLD)
	t.set_color("font_pressed_color", "Button", BACK)
	t.set_color("font_hover_pressed_color", "Button", BACK)
	t.set_color("font_disabled_color", "Button", Color(SOFT, 0.45))
	t.set_stylebox("normal", "LineEdit", box(Color(BACK, 0.9), LINE, 8))
	t.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, HudArt.GOLD, 8))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(SOFT, 0.6))
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("slider", "HSlider", _groove(LINE))
	t.set_stylebox("grabber_area", "HSlider", _groove(HudArt.GOLD))
	t.set_stylebox("grabber_area_highlight", "HSlider", _groove(HudArt.GOLD.lightened(0.25)))
	for icon: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(icon, "HSlider", SLIDER_PIN)
	for pair: Array in [["scroll", Color(BACK, 0.6)], ["grabber", LINE], ["grabber_highlight", HudArt.GOLD], ["grabber_pressed", HudArt.GOLD]]:
		var bar := StyleBoxFlat.new()
		bar.bg_color = pair[1]
		bar.content_margin_left = 4
		bar.content_margin_right = 4
		t.set_stylebox(pair[0], "VScrollBar", bar)
	return t


## Button plate: no box, just an accent down the left edge like a gauge's end.
static func plate(fill: Color, edge: Color, accent: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = edge
	b.border_width_left = accent
	b.set_corner_radius_all(3)
	b.content_margin_left = 18
	b.content_margin_right = 14
	b.content_margin_top = 5
	b.content_margin_bottom = 5
	return b


## Slider groove: the HUD's 7-unit gauge with its ink edge.
static func _groove(fill: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = HudArt.INK
	b.border_width_top = 2
	b.border_width_bottom = 2
	b.content_margin_top = 5.5
	b.content_margin_bottom = 5.5
	return b


static func box(fill: Color, edge: Color, pad_x: float = 14.0, pad_y: float = 5.0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = edge
	b.set_border_width_all(1)
	b.set_corner_radius_all(5)
	b.content_margin_left = pad_x
	b.content_margin_right = pad_x
	b.content_margin_top = pad_y
	b.content_margin_bottom = pad_y
	return b


static func panel_box() -> StyleBoxFlat:
	return box(Color(BACK, 0.93), Color(LINE, 0.8), 28, 22)


static func label(text: String, px: int = 18, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	return l


## Page title with a full gauge under it.
static func heading(text: String, px: int) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", roundi(px * 0.12))
	var l := label(text, px)
	l.add_theme_color_override("font_outline_color", HudArt.EDGE)
	l.add_theme_constant_override("outline_size", 8)
	v.add_child(l)
	var g := Control.new()
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.custom_minimum_size = Vector2(HudArt.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, 11)
	g.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	g.draw.connect(func() -> void: HudArt.meter(g, Rect2(2, 2, g.size.x - 4, 7), 1.0, HudArt.GOLD, 10))
	v.add_child(g)
	return v


static func button(text: String, on_press: Callable = Callable(), px: int = 18, min_size: Vector2 = Vector2.ZERO) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", px)
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b


## ON / OFF button. set_to is called with the new state.
static func toggle(on: bool, set_to: Callable) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = on
	b.text = "ON" if on else "OFF"
	b.custom_minimum_size = Vector2(90, 0)
	b.toggled.connect(func(now: bool) -> void:
		b.text = "ON" if now else "OFF"
		set_to.call(now))
	return b


static func slider(lo: float, hi: float, step: float, value: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(190, 0)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.scrollable = false  # the wheel scrolls the page, it must not change numbers
	s.draw.connect(func() -> void:  # cut into ten, like every HUD gauge
		var pin := 12.0 + (s.size.x - 24.0) * s.ratio
		for i in range(1, 10):
			var x := s.size.x * i / 10.0
			if absf(x - pin) > 11.0:
				s.draw_rect(Rect2(x - 1.0, s.size.y * 0.5 - 3.5, 2, 7), HudArt.INK))
	return s


## A named line with its control on the right.
static func row(text: String, control: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var l := label(text)
	l.custom_minimum_size = Vector2(200, 40)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(control)
	return h
