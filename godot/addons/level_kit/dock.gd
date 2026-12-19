@tool
extends VBoxContainer
## The Level Kit panel: new level / check / play at the top, every piece underneath.

const THUMB := 72

var plugin: EditorPlugin
var snapping := true

var _name_box: LineEdit
var _status: Label
var _target: Label
var _fight: SpinBox
var _look: OptionButton
var _saved: VBoxContainer


func _ready() -> void:
	custom_minimum_size = Vector2(260, 0)
	var top := HBoxContainer.new()
	add_child(top)
	_name_box = LineEdit.new()
	_name_box.placeholder_text = "Name your level"
	_name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_box.text_submitted.connect(func(_t: String) -> void: _new())
	top.add_child(_name_box)
	_button(top, "New level", _new, "Makes a playable starter level you can build on.")
	var row := HBoxContainer.new()
	add_child(row)
	_button(row, "Play", func() -> void: plugin.call("play"), "Saves and plays this level (same as F6).")
	_button(row, "Check", _check, "Lists anything that would stop the level from working.")
	var snap_box := CheckBox.new()
	snap_box.text = "Snap"
	snap_box.button_pressed = true
	snap_box.tooltip_text = "Pieces click together when you let go of a drag."
	snap_box.toggled.connect(func(on: bool) -> void: snapping = on)
	row.add_child(snap_box)
	var lids := CheckBox.new()
	lids.text = "Roofs"
	lids.tooltip_text = "Show ceilings while editing. The game always has them."
	lids.toggled.connect(func(on: bool) -> void: plugin.call("show_ceilings", on))
	row.add_child(lids)

	_target = Label.new()
	_target.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_target)
	var row2 := HBoxContainer.new()
	add_child(row2)
	_button(row2, "Next opening", func() -> void: plugin.call("next_opening"), "Moves the orange arrow: that is where the next piece joins.")
	_button(row2, "Turn 90", func() -> void: plugin.call("turn"), "Quarter turn.")

	var row3 := HBoxContainer.new()
	add_child(row3)
	_look = OptionButton.new()
	_look.add_item("Piece's own look", 0)
	for k: String in KitTheme.Look.keys():
		_look.add_item(k.capitalize())
	_look.tooltip_text = "Look for the next pieces you add. Change it later in the Inspector."
	_look.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row3.add_child(_look)
	var fl := Label.new()
	fl.text = "Fight"
	row3.add_child(fl)
	_fight = SpinBox.new()
	_fight.min_value = 1
	_fight.max_value = 12
	_fight.tooltip_text = "Fight number given to the next zones, enemy doors and doors you add."
	row3.add_child(_fight)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.modulate = Color(1.0, 0.85, 0.4)
	add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for cat: String in KitCatalog.ROWS:
		var head := Label.new()
		head.text = cat
		head.add_theme_font_size_override("font_size", 16)
		list.add_child(head)
		var flow := HFlowContainer.new()
		list.add_child(flow)
		for r: Array in KitCatalog.ROWS[cat]:
			flow.add_child(_piece_button(r))
	var head2 := Label.new()
	head2.text = "Saved levels, as sections"
	head2.add_theme_font_size_override("font_size", 16)
	list.add_child(head2)
	_saved = VBoxContainer.new()
	list.add_child(_saved)
	list_saved()
	EditorInterface.get_resource_filesystem().filesystem_changed.connect(list_saved)
	show_selection(null, 0)


## Every saved kit level can be dropped into another one: they join Section Out to Section In.
func list_saved() -> void:
	for c in _saved.get_children():
		c.queue_free()
	for f in ResourceLoader.list_directory("res://world/kit/levels"):
		if f.get_extension() == "tscn":
			var path := "res://world/kit/levels/" + f
			_button(_saved, KitSection.label(KitSection.number_of(f), _title_of(path)), func() -> void: plugin.call("add_piece", path, 1, -1), "Add this whole level to the one you are editing.")


## The level's own title, read without opening the level.
func _title_of(path: String) -> String:
	var ps := load(path) as PackedScene
	var st := ps.get_state() if ps != null else null
	if st != null and st.get_node_count() > 0:
		for i in range(st.get_node_property_count(0)):
			if st.get_node_property_name(0, i) == &"title":
				return str(st.get_node_property_value(0, i))
	return path.get_file().get_basename().capitalize()


func _piece_button(r: Array) -> Button:
	var b := Button.new()
	b.text = r[1]
	b.tooltip_text = r[4]
	b.clip_text = true
	b.custom_minimum_size = Vector2(THUMB + 28, 0)
	b.add_theme_font_size_override("font_size", 11)
	var thumb := "%s/%s.png" % [KitCatalog.THUMBS, r[0]]
	if ResourceLoader.exists(thumb):
		b.icon = load(thumb)
		b.expand_icon = true
		b.custom_minimum_size.y = THUMB + 26
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	var path := KitCatalog.path(r[0])
	b.pressed.connect(func() -> void:
		say("")
		plugin.call("add_piece", path, int(_fight.value), _look.selected - 1))
	return b


func _button(into: Control, text: String, act: Callable, tip: String) -> void:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.pressed.connect(act)
	into.add_child(b)


func _new() -> void:
	plugin.call("new_level", _name_box.text.strip_edges())


func _check() -> void:
	var bad: PackedStringArray = plugin.call("check")
	say("All good. Press Play." if bad.is_empty() else "\n".join(bad))


func say(text: String) -> void:
	_status.text = text
	_status.visible = text != ""


func show_selection(item: Node3D, opening: int) -> void:
	if _target == null:
		return
	if item == null:
		_target.text = "Nothing selected: new pieces land where you are looking."
		return
	var n := KitSnap.snaps_of(item).size()
	_target.text = "Building from %s. " % item.name + ("It has no openings to join." if n == 0 else "The next piece joins the orange arrow (opening %d of %d)." % [opening + 1, n])
