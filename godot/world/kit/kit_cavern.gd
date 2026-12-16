@tool
class_name KitCavern
extends KitRoom
## Huge hollowed-out rock hall with cut corners and a solid domed roof. Doorways work like a
## room's. Ring it with gantries and stairs to make the tiers. `height` is the top of the
## dome; the walls stand straight up to half of that.

const CUT := 8.0  ## how far the corners are cut


func wall_height() -> float:
	return maxf(8.0, floorf(height * 0.125) * 4.0)


func _outline(scale_: float, y: float) -> PackedVector3Array:
	var s := size_m()
	var hx := s.x * 0.5
	var hz := s.y * 0.5
	var out := PackedVector3Array()
	for p: Vector2 in [Vector2(-hx + CUT, hz), Vector2(hx - CUT, hz), Vector2(hx, hz - CUT), Vector2(hx, -hz + CUT),
			Vector2(hx - CUT, -hz), Vector2(-hx + CUT, -hz), Vector2(-hx, -hz + CUT), Vector2(-hx, hz - CUT)]:
		out.append(Vector3(p.x * scale_, y, p.y * scale_ - hz))
	return out


func _build() -> void:
	var s := size_m()
	var wh := wall_height()
	var centre := Vector3(0, 0, -s.y * 0.5)
	_floor_slab(0.0, s.y)
	var holes := _openings()
	var sides := _sides()
	for k in range(4):
		var len: float = float(sides[k][2]) - CUT * 2.0
		var shifted: Array = []
		for r: Rect2 in holes[k]:
			shifted.append(Rect2(r.position - Vector2(CUT, 0), r.size))
		_wall(sides[k][0], sides[k][1], len, wh, shifted)
	var base := _outline(1.0, 0.0)
	for i: int in [1, 3, 5, 7]:
		var mid := (base[i] + base[(i + 1) % 8]) * 0.5
		_wall(mid, (mid - centre).normalized() * 1.0, base[i].distance_to(base[(i + 1) % 8]), wh, [])
	# dome: rings of rock patches leaning in to a flat cap
	var rings: Array[PackedVector3Array] = []
	for r: Vector2 in [Vector2(1.0, 0.0), Vector2(0.86, 0.5), Vector2(0.6, 0.82), Vector2(0.28, 1.0)]:
		rings.append(_outline(r.x, lerpf(wh, height, r.y)))
	for k in range(3):
		for i in range(8):
			var a := rings[k][i]
			var b := rings[k][(i + 1) % 8]
			var c := rings[k + 1][(i + 1) % 8]
			var d := rings[k + 1][i]
			var n := (b - a).cross(d - a).normalized()
			if n.dot(centre + Vector3.UP * wh * 0.5 - a) < 0.0:
				n = -n
			_rock4(a, b, c, d, n, "ceiling" if k > 0 else "wall", 1.2)
			_hull([a, b, c, d, a - n * 0.8, b - n * 0.8, c - n * 0.8, d - n * 0.8], "")
	var cap := rings[3]
	for i in range(8):
		_tri(centre + Vector3.UP * height, cap[i], cap[(i + 1) % 8], "panel", Vector3.DOWN)
	_box(centre + Vector3.UP * (height + 0.4), Vector3(s.x * 0.35, 0.6, s.y * 0.35), "")
	# concrete ribs and a ring of lamps under the roof
	for i in range(8):
		for k in range(3):
			var a := rings[k][i]
			var b := rings[k + 1][i]
			var bs := Basis.looking_at((b - a).normalized(), Vector3.UP)
			_box((a + b) * 0.5 - bs.y * 0.5, Vector3(0.7, 0.9, a.distance_to(b) + 0.4), "trim", false, bs)
		var lp := rings[2][i].lerp(rings[2][(i + 1) % 8], 0.5) + Vector3.DOWN * 1.6
		_box(lp, Vector3(1.0, 0.2, 1.0), "glow", false)
		if i % 2 == 0:
			_light(lp + Vector3.DOWN, KitTheme.glow_color(look), 4.2, maxf(s.x, s.y) * 0.6 + 6.0)
	_light(centre + Vector3.UP * height * 0.55, Color(0.75, 0.85, 1.0), 3.4, maxf(s.x, s.y) * 0.7)
