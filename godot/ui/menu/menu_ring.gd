class_name MenuRing
extends Control
## The HUD's aura ring as the main menu's emblem: charging round, ticks, sparks and flames.

const R := 106.0
const CHARGE_S := 9.0

var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y) / 300.0
	draw_set_transform(size * 0.5, 0.0, Vector2.ONE * s)
	for g: Vector2 in [Vector2(34, 0.05), Vector2(27, 0.07), Vector2(21, 0.11)]:
		draw_arc(Vector2.ZERO, R, 0.0, TAU, 128, Color(HudArt.GOLD, g.y), g.x, true)
	draw_circle(Vector2.ZERO, R, Color("06101be8"), true, -1.0, true)
	draw_arc(Vector2.ZERO, R, 0.0, TAU, 128, Color("0a101c"), 17.0, true)
	draw_arc(Vector2.ZERO, R, 0.0, TAU, 128, Color("34404e"), 11.0, true)
	var k := minf(fmod(_t, CHARGE_S) / (CHARGE_S * 0.75), 1.0)
	if k > 0.0:
		draw_arc(Vector2.ZERO, R, PI * 0.5, PI * 0.5 + TAU * k, maxi(6, ceili(128.0 * k)), HudArt.GOLD, 11.0, true)
	for i in range(20):
		var d := Vector2.UP.rotated(i * TAU / 20.0)
		draw_line(d * (R - 5.5), d * (R + 5.5), Color("09101b88"), 2.0, true)
	HudArt.flames(self, Transform2D(0.0, Vector2(0.66, 0.62) * s, 0.0, size * 0.5 + Vector2(0, 26) * s), 0.35 + 0.5 * k, _t)
	draw_set_transform(size * 0.5, 0.0, Vector2.ONE * s)
	HudArt.text(self, Vector2(0, 25), "JG", 70, HudArt.WHITE, 0.5, 6.0, HudArt.EDGE)
	HudArt.meter(self, Rect2(-65, 42, 130, 6), k, HudArt.GOLD, 10)
	for z in range(12):
		var p := fmod(_t + z * 0.27, 1.7) / 1.7
		var a := p / 0.4 if p < 0.4 else 1.0 - (p - 0.4) / 0.6
		var at := Vector2.UP.rotated(TAU * z / 12.0 + 0.2) * R - Vector2(0, maxf(0.0, (p - 0.4) / 0.6) * 45.0)
		draw_circle(at, 1.0 + (z % 3) * 0.7, Color(HudArt.GOLD if z % 2 else Color.WHITE, a * k), true, -1.0, true)
