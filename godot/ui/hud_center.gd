class_name HudCenter
extends Control
## Around the aim point: crosshair, kill mark and the curved belt reload rail (marker runs
## right to left; hit R in the bright zone).

const HALF := 125.0
const SAG := 104.0  ## the rail is a curve 26 units deep

var rail := false
var progress := 0.0
var zone_at := 0.5
var zone_w := 0.18
var perfect_w := 0.05
var pin_color := Color.WHITE
var hint := ""
var hint_fades := false
var kill_color := Color(1, 1, 1, 0)
var kill_scale := 1.0

var _t := 0.0
var _key: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func refresh(t: float) -> void:
	_t = t
	var key := [rail, progress, zone_at, pin_color, hint, kill_color, kill_scale, size]
	if key != _key or (hint != "" and hint_fades):
		_key = key
		queue_redraw()


func _draw() -> void:
	var mid := size * 0.5
	draw_set_transform(mid, 0.0, Vector2.ONE * 0.98)
	if StudioConfig.get_value("hud", "crosshair", true):
		for i in range(4):
			var d := Vector2.RIGHT.rotated(i * PI * 0.5)
			draw_line(d * 20.0 + Vector2(0, 1), d * 31.0 + Vector2(0, 1), Color(0, 0, 0, 0.4), 5.0)
		for i in range(4):
			var d := Vector2.RIGHT.rotated(i * PI * 0.5)
			draw_line(d * 21.0, d * 30.0, Color.WHITE, 3.0)
		if kill_color.a > 0.0:
			for i in range(4):
				var d := Vector2.from_angle(PI * 0.25 + PI * 0.5 * i)
				draw_line(d * 21.0 * kill_scale, d * 32.0 * kill_scale, kill_color, 3.0, true)
	draw_set_transform(mid + Vector2(0, 108))
	if not StudioConfig.get_value("hud", "reload", true):
		return
	if rail:
		draw_circle(_at(0.0), 8.0, HudArt.INK, true, -1.0, true)
		draw_circle(_at(1.0), 8.0, HudArt.INK, true, -1.0, true)
		_curve(0.0, 1.0, HudArt.INK, 16.0)
		_curve(0.0, 1.0, Color("586371"), 10.0)
		_curve(zone_at - zone_w * 0.5, zone_at + zone_w * 0.5, HudArt.GOLD, 11.0)
		_curve(zone_at - perfect_w * 0.5, zone_at + perfect_w * 0.5, HudArt.GOLD.lerp(Color.WHITE, 0.75), 11.0)
		HudArt.art(self, HudArt.PIN, _at(progress) + Vector2(-14, -24), pin_color)
	if hint != "":
		HudArt.text(self, Vector2(0, 60), hint, 21, Color(HudArt.WHITE, HudArt.fade(_t, 0.85) if hint_fades else 1.0), 0.5, 3.5, HudArt.EDGE)


## Point on the rail at reload progress k (0 = right end).
func _at(k: float) -> Vector2:
	var u := 1.0 - clampf(k, 0.0, 1.0)
	return Vector2((2.0 * u - 1.0) * HALF, SAG * u * (1.0 - u))


func _curve(a: float, b: float, c: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in range(25):
		pts.append(_at(lerpf(a, b, i / 24.0)))
	draw_polyline(pts, c, w, true)
