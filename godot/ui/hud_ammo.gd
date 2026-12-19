class_name HudAmmo
extends Control
## Bottom-right: grenade launcher with its drum count (only once you own one), the M60, the
## rounds left on the belt, and the belt as 30 rounds that empty from the right. During Pure
## Aura every count becomes a glowing gold infinity sign.

const ROUNDS := 30
const SPENT := Color("51606d")

var left := 80
var belt_size := 80
var unlimited := false
var low := false
var has_launcher := false
var launcher_text := ""
var launcher_out := false  ## launcher in hand: the M60 dims

var _t := 0.0
var _key: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func refresh(t: float) -> void:
	_t = t
	var key := [left, belt_size, unlimited, low, has_launcher, launcher_text, launcher_out, size]
	if key != _key or unlimited:
		_key = key
		queue_redraw()


func _draw() -> void:
	var at := Vector2(size.x - 370.0, size.y - 182.0)
	var dim := Color(1, 1, 1, 0.45) if launcher_out else Color.WHITE
	var c := (HudArt.LOW if low else HudArt.GOLD) * dim
	if has_launcher:
		draw_set_transform(at + Vector2(0, 2), 0.0, Vector2.ONE * 0.52)
		HudArt.art(self, HudArt.LAUNCHER, Vector2(-10, -10))
	draw_set_transform(at + Vector2(0, 55), 0.0, Vector2.ONE * 0.64)
	HudArt.art(self, HudArt.M60_ART, Vector2(-10, -10), dim)
	draw_set_transform(at)
	if has_launcher:
		HudArt.text(self, Vector2(119, 30), launcher_text, 21, HudArt.WHITE, 0.0, 3.5, HudArt.EDGE)
	if unlimited:
		if has_launcher:
			_infinity(Vector2(182, 22), 15.0)
		_infinity(Vector2(279, 72), 40.0)
	else:
		HudArt.text(self, Vector2(328, 74), str(left), 48, c, 1.0, 6.0, HudArt.EDGE)
	if not unlimited:
		HudArt.text(self, Vector2(328, 110), "/%d" % belt_size, 19, HudArt.WHITE * dim, 1.0, 3.5, HudArt.EDGE)
	var lit := ROUNDS if unlimited else ceili(clampf(float(left) / maxf(belt_size, 1.0), 0.0, 1.0) * ROUNDS)
	for z in range(ROUNDS):
		HudArt.art(self, HudArt.ROUND, Vector2(29 + z * 10 - 4, 122 - 4), c if z < lit else SPENT * dim)


## Gold figure-eight, `half` units to each side, with a breathing glow and a glint running round it.
func _infinity(at: Vector2, half: float) -> void:
	var pts := PackedVector2Array()
	for i in range(65):
		pts.append(at + _loop(TAU * i / 64.0) * half)
	var beat := 0.75 + 0.25 * cos(TAU * _t / 1.1)
	var w := half * 0.2
	for g: Vector2 in [Vector2(4.6, 0.1), Vector2(3.4, 0.16), Vector2(2.4, 0.3)]:
		draw_polyline(pts, Color(HudArt.GOLD, g.y * beat), w * g.x, true)
	draw_polyline(pts, HudArt.EDGE, w * 1.6, true)
	draw_polyline(pts, HudArt.GOLD, w, true)
	var glint := PackedVector2Array()
	var head := fmod(_t * 0.7, 1.0) * TAU
	for i in range(9):
		glint.append(at + _loop(head + i * 0.07) * half)
	draw_polyline(glint, Color(1, 1, 1, 0.9), w * 0.6, true)


static func _loop(a: float) -> Vector2:
	var d := 1.0 + sin(a) * sin(a)
	return Vector2(cos(a) / d, 1.25 * sin(a) * cos(a) / d)
