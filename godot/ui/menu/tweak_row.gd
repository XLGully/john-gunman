class_name TweakRow
extends HBoxContainer
## One value on the dev tweaks page: name, slider (numbers), exact entry, and a way back to
## what the data file says.

signal changed

var path := ""
var _original: Variant
var _name: Label
var _slider: HSlider
var _entry: LineEdit
var _toggle: Button
var _undo: Button


func _init(p: String, title: String) -> void:
	path = p
	_original = Tuning.get_file_value(path)
	add_theme_constant_override("separation", 10)
	_name = MenuKit.label(title, 15)
	_name.tooltip_text = path
	_name.mouse_filter = Control.MOUSE_FILTER_PASS
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name.custom_minimum_size = Vector2(206, 38)
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_name)
	if _original is bool:
		_toggle = MenuKit.toggle(_original, _set_value)
		add_child(_toggle)
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(gap)
	else:
		_entry = LineEdit.new()
		_entry.add_theme_font_size_override("font_size", 15)
		_entry.editing_toggled.connect(func(on: bool) -> void:
			if on:
				_entry.select_all.call_deferred())  # a click, then type over the old value
		_entry.text_submitted.connect(func(_s: String) -> void: _read_entry())
		_entry.focus_exited.connect(_read_entry)
		if _original is String:
			_entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			var span := range_for(path, float(_original))
			_slider = MenuKit.slider(span.x, span.y, span.z, float(_original))
			_slider.value_changed.connect(_set_value)
			_slider.custom_minimum_size.x = 150
			add_child(_slider)
			_entry.custom_minimum_size = Vector2(92, 0)
		add_child(_entry)
	_undo = MenuKit.button("UNDO", func() -> void: _set_value(_original), 13)
	add_child(_undo)
	_show()


## Slider range around the file's value: (low, high, step). The box takes anything. The low
## end is never 0 for a value that isn't 0 already: the game divides by some of these.
static func range_for(p: String, v: float) -> Vector3:
	if v == 0.0 or (v > 0.0 and v <= 1.0 and (p.ends_with("_chance") or p.ends_with("accuracy"))):
		return Vector3(0.0, 1.0, 0.01)
	var size := absf(v)
	var step := 1.0 if size >= 10.0 and is_equal_approx(v, roundf(v)) else pow(10.0, floorf(log(size) / log(10.0) + 0.0001) - 1.0)
	var far := snappedf(size * 3.0, step)
	return Vector3(step, far, step) if v > 0.0 else Vector3(-far, far, step)


func _current() -> Variant:
	return Tuning.get_tweaks().get(path, _original)


func _set_value(v: Variant) -> void:
	if v is float and is_equal_approx(v, float(_original)):
		v = _original
	if v != _current() and Tuning.set_tweak(path, v):
		Settings.queue_save()
		changed.emit()
	_show()


static func _number(v: float) -> String:
	return str(roundi(v)) if is_equal_approx(v, roundf(v)) else String.num(v, 4)


func _read_entry() -> void:
	if _original is String:
		_set_value(_entry.text)
	elif _entry.text.is_valid_float():
		_set_value(_entry.text.to_float())
	else:
		_show()


func _show() -> void:
	var v: Variant = _current()
	if _toggle != null:
		_toggle.set_pressed_no_signal(v)
		_toggle.text = "ON" if v else "OFF"
	if _entry != null:
		_entry.text = str(v) if v is String else _number(float(v))
	if _slider != null:
		_slider.set_value_no_signal(float(v))
	var touched: bool = v != _original
	_name.add_theme_color_override("font_color", HudArt.GOLD if touched else MenuKit.TEXT)
	_undo.modulate.a = 1.0 if touched else 0.0
	_undo.disabled = not touched
