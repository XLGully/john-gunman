class_name HudDose
extends Control
## Top-left: steroid stage name, percent and bar.

var dose := 0.0  ## 0..100
var dose_name := ""
var pop := 1.0   ## bar brightness kick when a stage is reached

var _key: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func refresh() -> void:
	var key := [snappedf(dose, 0.2), dose_name, pop]
	if key != _key:
		_key = key
		queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(30, 26))
	var c := HudArt.DOSE.lerp(Color.WHITE, clampf(pop - 1.0, 0.0, 1.0))
	HudArt.text(self, Vector2(14, 29), dose_name, 18, c, 0.0, 3.5, HudArt.EDGE)
	HudArt.text(self, Vector2(297, 29), "%d%%" % floori(dose), 18, c, 1.0, 3.5, HudArt.EDGE)
	HudArt.meter(self, Rect2(14, 40, 282, 7), dose / 100.0, c, 10)
