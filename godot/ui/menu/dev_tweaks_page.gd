class_name DevTweaksPage
extends PanelContainer
## Every number in data/tuning.json and data/tuning_ext.json, live. The list is built from
## the files, so a new key shows up here by itself. Changes go through Tuning.set_tweak:
## the files are never written. COPY CHANGES puts the edits on the clipboard as JSON.

signal back_requested
signal run_toggled(on: bool)  ## keep the game going behind the panel
signal cheat_requested(id: String)

const SKIP := ["version"]
const MAX_FOUND := 80

var _group := ""
var _groups: VBoxContainer
var _rows: VBoxContainer
var _scroll: ScrollContainer
var _search: LineEdit
var _count: Label
var _reset_all: Button
var _copy: Button


## in_game: there is a fight to keep running and to cheat in (not on the main menu).
func _init(in_game: bool, running: bool, god_mode: bool) -> void:
	add_theme_stylebox_override("panel", MenuKit.panel_box())
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	add_child(page)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	page.add_child(head)
	var title := MenuKit.heading("DEV TWEAKS", 32)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_search = LineEdit.new()
	_search.placeholder_text = "search"
	_search.clear_button_enabled = true
	_search.custom_minimum_size = Vector2(260, 40)
	_search.text_changed.connect(func(_s: String) -> void: _fill())
	head.add_child(_search)

	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 14)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(mid)
	var left := _scroller(mid)
	left.custom_minimum_size = Vector2(200, 0)
	_groups = VBoxContainer.new()
	_groups.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(_groups)
	_scroll = _scroller(mid)
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_rows)

	if in_game:
		var cheats := HBoxContainer.new()
		cheats.add_theme_constant_override("separation", 10)
		page.add_child(cheats)
		_switch(cheats, "KEEP GAME RUNNING", running, func(on: bool) -> void: run_toggled.emit(on))
		_switch(cheats, "GOD MODE", god_mode, func(on: bool) -> void: cheat_requested.emit("god_on" if on else "god_off"))
		for pair: Array in [["FILL AURA", "aura"], ["GIVE LAUNCHER", "launcher"], ["SKIP WAVE", "skip_wave"]]:
			var id: String = pair[1]
			cheats.add_child(MenuKit.button(pair[0], func() -> void: cheat_requested.emit(id), 14))

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	page.add_child(foot)
	foot.add_child(MenuKit.button("BACK", func() -> void: back_requested.emit(), 20, Vector2(120, 44)))
	_count = MenuKit.label("", 16, MenuKit.SOFT)
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot.add_child(_count)
	_copy = MenuKit.button("COPY CHANGES", _copy_changes, 16)
	foot.add_child(_copy)
	_reset_all = MenuKit.button("RESET ALL", _on_reset_all, 16)
	foot.add_child(_reset_all)


func _ready() -> void:
	var files := Tuning.get_file_values()
	for key: String in files:
		if key.begins_with("_") or key in SKIP or leaves(files[key], key).is_empty():
			continue
		var b := MenuKit.button(words(key), _open_group.bind(key), 15)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.set_meta("group", key)
		_groups.add_child(b)
		if _group == "":
			_group = key
	_fill()


## Every editable value under `v`, as dotted paths.
static func leaves(v: Variant, path: String) -> Array[String]:
	var out: Array[String] = []
	if v is Dictionary:
		for key: Variant in v:
			if not str(key).begins_with("_"):
				out.append_array(leaves(v[key], "%s.%s" % [path, key]))
	elif v is Array:
		for i in range((v as Array).size()):
			out.append_array(leaves(v[i], "%s.%d" % [path, i]))
	elif v is float or v is int or v is bool or v is String:
		out.append(path)
	return out


## "sections.0.waves.1.henchmen" -> "section 1 wave 2 henchmen". Medal names are keyed by
## kill count, so those numbers stay as they are.
static func words(path: String) -> String:
	var out: Array[String] = []
	for part in path.split("."):
		if part.is_valid_int() and not out.is_empty() and not path.begins_with("medals."):
			out[-1] = "%s %d" % [out[-1].trim_suffix("s"), int(part) + 1]
		else:
			out.append(part.replace("_", " "))
	return " ".join(out)


func _open_group(key: String) -> void:
	_group = key
	_search.text = ""
	_fill()


func _fill() -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	_scroll.scroll_vertical = 0
	var want := _search.text.strip_edges().to_lower()
	var files := Tuning.get_file_values()
	var found: Array[String] = []
	for b: Button in _groups.get_children():
		var key: String = b.get_meta("group")
		b.set_pressed_no_signal(want == "" and key == _group)
		if want == "" and key != _group:
			continue
		for path in leaves(files[key], key):
			if want == "" or path.contains(want.replace(" ", "_")) or words(path).contains(want):
				found.append(path)
	for path in found.slice(0, MAX_FOUND):
		var whole: bool = want != "" or path.begins_with("sections.")
		var r := TweakRow.new(path, words(path) if whole else words(path).trim_prefix(words(_group) + " "))
		r.changed.connect(_refresh_count)
		_rows.add_child(r)
	if found.is_empty():
		_rows.add_child(MenuKit.label("Nothing called that", 16, MenuKit.SOFT))
	elif found.size() > MAX_FOUND:
		_rows.add_child(MenuKit.label("%d more, keep typing" % (found.size() - MAX_FOUND), 16, MenuKit.SOFT))
	_refresh_count()


func _refresh_count() -> void:
	var tweaks := Tuning.get_tweaks()
	_count.text = "nothing changed" if tweaks.is_empty() else "%d changed" % tweaks.size()
	_reset_all.disabled = tweaks.is_empty()
	_copy.disabled = tweaks.is_empty()
	var touched := {}
	for path: String in tweaks:
		touched[path.get_slice(".", 0)] = true
	for b: Button in _groups.get_children():
		b.add_theme_color_override("font_color", HudArt.GOLD if touched.has(b.get_meta("group")) else MenuKit.TEXT)


func _on_reset_all() -> void:
	Tuning.clear_tweaks()
	Settings.queue_save()
	_fill()


func _copy_changes() -> void:
	DisplayServer.clipboard_set(JSON.stringify(Tuning.get_tweaks(), "  "))
	_count.text = "copied"


func _switch(into: Container, text: String, on: bool, set_to: Callable) -> void:
	var t := MenuKit.button(text, Callable(), 14)
	t.toggle_mode = true
	t.button_pressed = on
	t.toggled.connect(set_to)
	into.add_child(t)


func _scroller(into: Container) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	into.add_child(s)
	return s
