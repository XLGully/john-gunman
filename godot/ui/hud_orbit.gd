class_name HudOrbit
extends Control
## Bottom-left: the aura is a ring around the combo multiplier, with the combo's medals above
## and the smoke prompt below. The multiplier burns from x4 up, and a full aura ring pulses,
## glows and throws sparks (both animations carried over from the Titanium HUD).

const RING := 106.0
const RING_W := 11.0
const FLAME_SCALE := Vector2(0.6, 0.56)

var mult := 1.0
var mult_max := 20.0
var timer := 0.0       ## 0..1 left on the combo
var active := false
var pop := 1.0
var show_number := true
var aura := 0.0        ## 0..1
var aura_text := ""
var aura_full := false
var aura_on := false
var draining := false
var cue := ""
var cue_sub := ""
var cue_fades := true
var medals: Array[int] = []
var show_medals := true
var medal_pop := 1.0


var _t := 0.0
var _key: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func refresh(t: float) -> void:
	_t = t
	var key := [mult, snappedf(timer, 0.005), active, pop, show_number, snappedf(aura, 0.002), aura_text, aura_full, aura_on, draining,
		cue, cue_sub, medals.size(), medals.back() if not medals.is_empty() else 0, show_medals, medal_pop, size]
	if key != _key or aura_full or _fire() > 0.0 or (cue != "" and cue_fades):
		_key = key
		queue_redraw()


func _fire() -> float:
	return clampf((mult - 3.0) / 17.0, 0.0, 1.0) * 0.88 if show_number and active else 0.0


func _mid() -> Vector2:
	return Vector2(160, size.y - 206.0)


func _draw() -> void:
	var mid := _mid()
	draw_set_transform(mid)
	if StudioConfig.get_value("hud", "aura", true):
		_draw_ring()
	HudArt.flames(self, Transform2D(0.0, FLAME_SCALE, 0.0, mid + Vector2(0, 15)), _fire(), _t)
	draw_set_transform(mid)
	if StudioConfig.get_value("hud", "aura", true):
		HudArt.text(self, Vector2(0, -49), aura_text, 17, HudArt.HEALTH if draining else HudArt.GOLD, 0.5, 3.5, HudArt.EDGE)
	if show_number:
		_draw_number(mid)
	draw_set_transform(mid)
	if StudioConfig.get_value("hud", "combo", true):
		var k := clampf(mult / maxf(mult_max, 1.0), 0.0, 1.0)
		HudArt.meter(self, Rect2(-65, 30, 130, 6), k, HudArt.HOT if k >= 0.75 else HudArt.GOLD, 10)
		if active:  # time left before the combo drops
			draw_rect(Rect2(-65, 41, 130, 3), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(-65, 41, 130.0 * clampf(timer, 0.0, 1.0), 3), HudArt.WHITE)
	if aura_full and StudioConfig.get_value("hud", "aura", true):
		HudArt.text(self, Vector2(0, 68), "[RB] ACTIVATE" if Pad.active else "[Q] ACTIVATE", 16, Color(HudArt.GOLD, HudArt.fade(_t)), 0.5, 3.5, HudArt.EDGE)
		_draw_sparks()
	if cue != "" and StudioConfig.get_value("hud", "style", true):
		var a := HudArt.fade(_t) if cue_fades else 1.0
		HudArt.text(self, Vector2(0, 148), cue, 22, Color(HudArt.WHITE if cue_fades else HudArt.DOSE, a), 0.5, 3.5, HudArt.EDGE)
		HudArt.text(self, Vector2(0, 172), cue_sub, 16, HudArt.WHITE, 0.5, 3.5, HudArt.EDGE)
	if show_medals:
		_draw_medals(mid)


func _draw_ring() -> void:
	if aura_full or aura_on:
		var lit := 0.75 + 0.25 * cos(TAU * _t / 1.1) if aura_full else 0.6
		for g: Vector2 in [Vector2(34, 0.07), Vector2(27, 0.1), Vector2(21, 0.16)]:
			draw_arc(Vector2.ZERO, RING, 0.0, TAU, 96, Color(HudArt.GOLD, g.y * lit), g.x, true)
	draw_circle(Vector2(0, 2), RING + 9.0, Color(0, 0, 0, 0.3), true, -1.0, true)
	draw_circle(Vector2.ZERO, RING, Color("06101bd6"), true, -1.0, true)
	draw_arc(Vector2.ZERO, RING, 0.0, TAU, 96, Color("0a101c"), 17.0, true)
	draw_arc(Vector2.ZERO, RING, 0.0, TAU, 96, Color("34404e"), RING_W, true)
	var f := clampf(aura, 0.0, 1.0)
	if f > 0.0:  # fills clockwise from the bottom
		draw_arc(Vector2.ZERO, RING, PI * 0.5, PI * 0.5 + TAU * f, maxi(6, ceili(96.0 * f)), HudArt.HEALTH if draining else HudArt.GOLD, RING_W, true)
	if aura_full:
		draw_arc(Vector2.ZERO, RING + 3.0, 0.0, TAU, 96, Color(1, 1, 1, 0.725 + 0.275 * cos(TAU * _t / 1.1)), 2.5, true)
	for i in range(20):
		var d := Vector2.UP.rotated(i * TAU / 20.0)
		draw_line(d * (RING - RING_W * 0.5), d * (RING + RING_W * 0.5), Color("09101b88"), 2.0, true)


func _draw_sparks() -> void:
	for z in range(12):
		var k := fmod(_t + z * 0.27, 1.7) / 1.7
		var a := k / 0.4 if k < 0.4 else 1.0 - (k - 0.4) / 0.6
		var lift := maxf(0.0, (k - 0.4) / 0.6) * 45.0
		var at := Vector2.UP.rotated(TAU * z / 12.0 + 0.2) * (RING + sin(z * 15.0) * 5.0) - Vector2(0, lift)
		draw_circle(at, 2.0 + z % 3, Color(HudArt.GOLD if z % 2 else Color.WHITE, a), true, -1.0, true)


func _draw_number(mid: Vector2) -> void:
	var s := "x%s" % (str(int(mult)) if is_equal_approx(mult, roundf(mult)) else "%.1f" % mult)
	var w := HudArt.FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 59).x
	var fit := minf(1.0, 150.0 / maxf(w, 1.0)) * pop
	draw_set_transform(mid + Vector2(0, 14), 0.0, Vector2.ONE * fit)
	var at := Vector2(-w * 0.5, 0)
	var burn := _fire()
	if burn > 0.0:
		var glow := HudArt.heat(clampf(mult / maxf(mult_max, 1.0), 0.0, 1.0))
		for ring: Vector2 in [Vector2(28, 0.1), Vector2(22, 0.2), Vector2(17, 0.85)]:
			draw_string_outline(HudArt.FONT, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 59, int(ring.x), Color(glow, ring.y))
	draw_string_outline(HudArt.FONT, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 59, 12, HudArt.EDGE)
	draw_string(HudArt.FONT, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 59, Color(HudArt.WHITE, 1.0 if active else 0.5))


func _draw_medals(mid: Vector2) -> void:
	var left := maxf(4.0, mid.x + 2.0 - 33.0 * medals.size())
	var top := mid.y - 191.0
	for i in range(medals.size()):
		var s := medal_pop if i == medals.size() - 1 else 1.0
		draw_set_transform(Vector2(left + i * 66 + 31, top + 31), 0.0, Vector2.ONE * s * 62.0 / 120.0)
		draw_texture_rect(HudArt.MEDALS[medals[i]], Rect2(-60, -60, 120, 120), false)
