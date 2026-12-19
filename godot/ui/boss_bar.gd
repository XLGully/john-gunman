class_name BossBar
extends CanvasLayer
## A boss's name and health, bottom-centre of the HUD's 900-high page so it never meets the
## player's own health at the top. Add it to the boss and set `ratio`. Several at once (two
## bosses) stack upwards.

const GROUP := "boss_bars"
const W := 620.0
const STEP := 44.0

var title := ""
var ratio := 1.0:
	set(v):
		ratio = clampf(v, 0.0, 1.0)
		_face.queue_redraw()

var _face := Control.new()


func _init(shown_name: String) -> void:
	title = shown_name
	layer = 9  # over the aura's letterbox, under the player's HUD
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_face)
	add_child(_face)


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	get_viewport().size_changed.connect(_restack)
	_restack()


func _exit_tree() -> void:
	remove_from_group(GROUP)
	_restack()


func _restack() -> void:
	var slot := 0
	for n in get_tree().get_nodes_in_group(GROUP):
		var b := n as BossBar
		if b != null:
			b._fit(slot)
			slot += 1


func _fit(slot: int) -> void:
	var view := get_viewport().get_visible_rect().size
	var k := maxf(view.y / Hud.PAGE_H, 0.01)
	_face.scale = Vector2.ONE * k
	_face.position = Vector2(view.x * 0.5, (Hud.PAGE_H - 22.0 - STEP * slot) * k)
	_face.queue_redraw()


func _draw_face() -> void:
	HudArt.text(_face, Vector2(0, -16), title, 18, HudArt.WHITE, 0.5, 3.5, HudArt.EDGE)
	HudArt.meter(_face, Rect2(-W * 0.5, -8, W, 10), ratio, HudArt.HOT, 20)
