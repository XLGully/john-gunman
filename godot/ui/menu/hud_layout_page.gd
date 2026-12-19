class_name HudLayoutPage
extends Control
## Move the HUD around, on top of the real HUD: drag a box, mouse wheel resizes it, right
## click puts it back. Works in the HUD's own page units, for one local seat.

signal back_requested

var _seat := 0
var _aimed := ""
var _held := ""
var _grab := Vector2.ZERO


func _init(seat: int) -> void:
	_seat = seat
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", MenuKit.panel_box())
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	box.add_child(v)
	for line: String in ["Drag a box to move it", "Mouse wheel over a box to resize it", "Right click a box to put it back"]:
		var l := MenuKit.label(line, 17)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	h.add_child(MenuKit.button("DONE", func() -> void: back_requested.emit(), 20, Vector2(140, 44)))
	h.add_child(MenuKit.button("RESET ALL", _reset_all, 20, Vector2(160, 44)))


func _reset_all() -> void:
	Settings.reset_player(_seat, "hud_layout")
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var mm := event as InputEventMouseMotion
	if mm != null:
		if _held != "":
			_move_to(_held, mm.position - _grab)
		else:
			_aimed = _at(mm.position)
		mouse_default_cursor_shape = CURSOR_MOVE if _aimed != "" else CURSOR_ARROW
		queue_redraw()
		return
	var mb := event as InputEventMouseButton
	if mb == null:
		return
	if not mb.pressed:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_held = ""
			queue_redraw()
		return
	_aimed = _at(mb.position)
	if _aimed == "":
		return
	match mb.button_index:
		MOUSE_BUTTON_LEFT:
			_held = _aimed
			_grab = mb.position - HudLayout.placed(_held, _seat, size).position
		MOUSE_BUTTON_RIGHT:
			Settings.set_hud_piece(_seat, _aimed, Vector2.ZERO, 1.0)
		MOUSE_BUTTON_WHEEL_UP:
			_resize(_aimed, 0.05)
		MOUSE_BUTTON_WHEEL_DOWN:
			_resize(_aimed, -0.05)
	queue_redraw()


## The smallest box under the mouse, so a small piece on top of a big one can be picked.
func _at(p: Vector2) -> String:
	var best := ""
	var best_area := INF
	for id: String in HudLayout.PIECES:
		var r := HudLayout.placed(id, _seat, size)
		if r.has_point(p) and r.get_area() < best_area:
			best = id
			best_area = r.get_area()
	return best


func _move_to(id: String, corner: Vector2) -> void:
	var r := HudLayout.placed(id, _seat, size)
	var at := corner.clamp(Vector2.ZERO, (size - r.size).max(Vector2.ZERO))
	_store(id, at + r.size * 0.5, float(Settings.hud_piece(_seat, id)["scale"]))


func _resize(id: String, by: float) -> void:
	var s := clampf(float(Settings.hud_piece(_seat, id)["scale"]) + by, HudLayout.SCALE_MIN, HudLayout.SCALE_MAX)
	_store(id, HudLayout.placed(id, _seat, size).get_center(), s)


func _store(id: String, centre: Vector2, s: float) -> void:
	Settings.set_hud_piece(_seat, id, centre - HudLayout.home(id, size).get_center(), s)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
	for id: String in HudLayout.PIECES:
		var r := HudLayout.placed(id, _seat, size)
		var lit := id == _held or (id == _aimed and _held == "")
		var c := HudArt.GOLD if lit else HudArt.SHIELD
		draw_rect(r, Color(c, 0.2 if lit else 0.08))
		draw_rect(r, c, false, 3.0 if lit else 1.5)
		HudArt.text(self, r.position + Vector2(8, 20), HudLayout.PIECES[id], 14, c, 0.0, 2.0)
