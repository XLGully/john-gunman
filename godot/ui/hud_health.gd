class_name HudHealth
extends Control
## Top-centre: health number and bar. The aura's overshield is added onto the end of the
## health in the same bar, and runs past it when health is full.

const AT := Vector2(-235, 26)  ## from the top-centre of the page
const W := 442.0

var health := 100.0
var health_max := 100.0
var shield := 0.0

var _t := 0.0
var _key: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func refresh(t: float) -> void:
	_t = t
	var key := [ceili(health), health_max, snappedf(shield, 0.5), size]
	if key != _key or _urgent():
		_key = key
		queue_redraw()


func _urgent() -> bool:
	return health < health_max * 0.2


func _draw() -> void:
	draw_set_transform(Vector2(size.x * 0.5, 0) + AT)
	var top := maxf(health_max, 1.0)
	var a := HudArt.fade(_t, 0.85) if _urgent() else 1.0
	HudArt.text(self, Vector2(14, 29), "%d/%d" % [ceili(maxf(health, 0.0) - 0.01), roundi(health_max)], 22, Color(HudArt.HEALTH if _urgent() else HudArt.WHITE, a), 0.0, 3.5, HudArt.EDGE)
	var extra := shield / top
	HudArt.meter(self, Rect2(14, 40, W, 7), health / top, HudArt.HEALTH, 10, extra)
	if shield > 0.0:
		var label := "+%d" % ceili(shield)
		var x := 14.0 + W
		HudArt.text(self, Vector2(x, 29), label, 18, HudArt.SHIELD, 1.0, 3.5, HudArt.EDGE)
		var d := Vector2(x - HudArt.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x - 13, 22.5)
		draw_colored_polygon(PackedVector2Array([d + Vector2(0, -8), d + Vector2(8, 0), d + Vector2(0, 8), d + Vector2(-8, 0)]), HudArt.EDGE)
		draw_colored_polygon(PackedVector2Array([d + Vector2(0, -6), d + Vector2(6, 0), d + Vector2(0, 6), d + Vector2(-6, 0)]), HudArt.SHIELD)
