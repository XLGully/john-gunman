@tool
class_name KitThroneHall
extends KitRoom
## The villain's grand hall, 48 x 56 m. You come in on a balcony 4 m up (the tunnel doorway
## in the middle of the front wall), twin lit staircases lead down, and at the far end a round
## dais with the throne stands in front of leaning pillars and tall windows on the night Alps.
## Side doorways at floor level, 20 m in. Every handrail grinds.

const HW := 24.0
const LEN := 56.0
const H := 14.0
const BAL := 4.0        ## balcony height
const BAL_D := 8.0      ## balcony depth
const STAIR_X := 10.0
const STAIR_HW := 3.0
const WIN_Z := 28.0     ## solid walls up to here, windows beyond
const DAIS := Vector3(0, 0, -41)
const OUTLINE: Array[Vector2] = [Vector2(-24, -28), Vector2(-24, -44), Vector2(-12, -56), Vector2(12, -56), Vector2(24, -44), Vector2(24, -28)]


func _validate_property(property: Dictionary) -> void:
	super._validate_property(property)
	if ["width", "depth", "height", "ceiling", "pit_cells", "pit_start"].has(property["name"]):
		property["usage"] = PROPERTY_USAGE_NONE  # this hall is one size


func size_m() -> Vector2:
	return Vector2(HW * 2.0, LEN)


func wall_height() -> float:
	return H


func nav_bounds() -> AABB:
	return AABB(Vector3(-HW, -1, -LEN), Vector3(HW * 2.0, H + 2.0, LEN))


func get_snaps() -> Array[Dictionary]:
	return [snap(Vector3(0, BAL, 0), Vector3.BACK, "tunnel"), snap(Vector3(-HW, 0, -20), Vector3.LEFT, "tunnel"),
		snap(Vector3(HW, 0, -20), Vector3.RIGHT, "tunnel")]


## Handrail lines at floor level: [from, to].
func _rail_lines() -> Array[Array]:
	var e := -BAL_D + 0.1
	var out: Array[Array] = [[Vector3(-STAIR_X + STAIR_HW, BAL, e), Vector3(STAIR_X - STAIR_HW, BAL, e)]]
	for s: float in [-1.0, 1.0]:
		out.append([Vector3(s * (STAIR_X + STAIR_HW), BAL, e), Vector3(s * (HW - 0.2), BAL, e)])
		for x: float in [STAIR_X - STAIR_HW, STAIR_X + STAIR_HW]:
			out.append([Vector3(s * x, BAL, e), Vector3(s * x, 0, -BAL_D - 8.0)])
		# second grind: hop off the stairs and straight onto these
		out.append([Vector3(s * (STAIR_X - STAIR_HW), 0, -19), Vector3(s * (STAIR_X - STAIR_HW), 0, -29)])
	return out


func get_rails() -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	for l in _rail_lines():
		out.append(PackedVector3Array([l[0] + Vector3.UP * RAIL_H, l[1] + Vector3.UP * RAIL_H]))
	return out


func _build() -> void:
	_box(Vector3(0, -0.25, -LEN * 0.5), Vector3(HW * 2.0, 0.5, LEN), "floor")
	_box(Vector3(0, H + 0.25, -LEN * 0.5), Vector3(HW * 2.0 + 1.0, 0.5, LEN + 1.0), "ceiling")
	var holes := _openings()
	_wall(Vector3.ZERO, Vector3.BACK, HW * 2.0, H, holes[0])
	_wall(Vector3(-HW, 0, -WIN_Z * 0.5), Vector3.LEFT, WIN_Z, H, holes[2])
	var shifted: Array = []
	for r: Rect2 in holes[3]:  # the right wall is measured from the far end
		shifted.append(Rect2(r.position - Vector2(LEN - WIN_Z, 0), r.size))
	_wall(Vector3(HW, 0, -WIN_Z * 0.5), Vector3.RIGHT, WIN_Z, H, shifted)
	_balcony()
	for i in range(OUTLINE.size() - 1):
		_window(Vector3(OUTLINE[i].x, 0, OUTLINE[i].y), Vector3(OUTLINE[i + 1].x, 0, OUTLINE[i + 1].y))
	_floor_dressing()
	_dais()
	_outside()
	for l in _rail_lines():
		_handrail(l[0], l[1])
	for z: float in [-12.0, -26.0, -40.0]:
		_box(Vector3(0, H - 0.4, z), Vector3(HW * 2.0, 0.8, 1.0), "trim", false)
		for s: float in [-1.0, 1.0]:
			_box(Vector3(s * 8, H - 0.9, z), Vector3(1.2, 0.25, 0.5), "alert" if z == -26.0 else "glow", false)
			_light(Vector3(s * 10, H - 2.0, z), Color(1.0, 0.85, 0.65), 1.7, 19.0)


func _balcony() -> void:
	_box(Vector3(0, BAL * 0.5 - 0.15, -BAL_D * 0.5), Vector3(HW * 2.0, BAL - 0.3, BAL_D), "wall")
	_box(Vector3(0, BAL - 0.15, -BAL_D * 0.5 - 0.1), Vector3(HW * 2.0, 0.3, BAL_D + 0.2), "trim")
	var z := -BAL_D
	for i in range(12):
		var x := -22.0 + i * 4.0
		if absf(x) > 6.0 or i % 2 == 0:
			_box(Vector3(x, 1.8, z - 0.05), Vector3(2.6, 2.6, 0.1), "panel", false)
		_box(Vector3(x + 2.0, 1.8, z - 0.08), Vector3(0.14, 1.6, 0.12), "cool", false)
	for x: float in [-4.0, 0.0, 4.0]:
		_box(Vector3(x, BAL - 0.15, z - 0.22), Vector3(2.6, 0.12, 0.06), "glow", false)
	# doorway on the balcony gets a big angled frame
	for s: float in [-1.0, 1.0]:
		_hull([Vector3(s * 4.1, BAL, -0.9), Vector3(s * 7.2, BAL, -0.9), Vector3(s * 7.2, BAL, 0), Vector3(s * 4.1, BAL, 0),
			Vector3(s * 4.1, 9.6, -0.9), Vector3(s * 5.0, 9.6, -0.9), Vector3(s * 5.0, 9.6, 0), Vector3(s * 4.1, 9.6, 0)], "trim")
	_box(Vector3(0, 9.5, -0.45), Vector3(10.0, 1.0, 0.9), "trim", false)
	for x: float in [-1.0, 1.0]:
		_box(Vector3(x, 9.5, -0.93), Vector3(0.9, 0.3, 0.06), "glow", false)
	_light(Vector3(0, 7.5, -4), Color(0.55, 0.8, 1.0), 1.8, 14.0)
	for s: float in [-1.0, 1.0]:
		var x0 := s * STAIR_X - STAIR_HW
		var x1 := s * STAIR_X + STAIR_HW
		_flight(x0, x1, -0.5, 0.0, "", true)
		for x: float in [x0, x1]:
			_flight(x - 0.08, x + 0.08, -0.3, 0.5, "trim", true)
		for i in range(16):
			var y := BAL - 0.25 * (i + 0.5)
			var zz := -BAL_D - 0.5 * i - 0.25
			_box(Vector3(s * STAIR_X, y - 0.05, zz), Vector3(STAIR_HW * 2.0 - 0.2, 0.12, 0.46), "steel", false)
			_box(Vector3(s * STAIR_X, y + 0.02, zz), Vector3(2.2, 0.04, 0.3), "glow", false)
		_light(Vector3(s * STAIR_X, 3.5, -13), Color(1.0, 0.85, 0.65), 1.4, 9.0)


## Sloped slab down one staircase.
func _flight(x0: float, x1: float, y0: float, y1: float, mat: String, solid: bool) -> void:
	var a := -BAL_D
	var b := -BAL_D - 8.0
	_hull([Vector3(x0, BAL + y0, a), Vector3(x1, BAL + y0, a), Vector3(x1, y0, b), Vector3(x0, y0, b),
		Vector3(x0, BAL + y1, a), Vector3(x1, BAL + y1, a), Vector3(x1, y1, b), Vector3(x0, y1, b)], mat, solid)


func _window(a: Vector3, b: Vector3) -> void:
	var l := a.distance_to(b)
	var along := (b - a) / l
	var out := along.cross(Vector3.UP).normalized()
	var mid := (a + b) * 0.5
	if out.dot(mid - Vector3(0, 0, -WIN_Z)) < 0.0:
		out = -out
	var bs := Basis(along, Vector3.UP, along.cross(Vector3.UP))
	_box(mid + out * 0.4 + Vector3.UP * H * 0.5, Vector3(l + 0.6, H, 0.6), "", true, bs)
	_box(mid + out * 0.3 + Vector3.UP * 0.8, Vector3(l + 0.4, 1.6, 0.7), "wall", false, bs)
	_box(mid + out * 0.3 + Vector3.UP * (H - 0.5), Vector3(l + 0.4, 1.0, 0.7), "trim", false, bs)
	_box(mid + out * 0.3 + Vector3.UP * H * 0.5, Vector3(l, H - 2.0, 0.05), "window", false, bs)
	for i in range(int(l / 1.1)):
		_box(a + along * (0.8 + i * 1.1) - out * 0.08 + Vector3.UP * 1.35, Vector3(0.75, 0.12, 0.06), "glow", false, bs)
	var n := maxi(1, roundi(l / 12.0))
	for i in range(n + 1):  # pillars lean into the room, a warm strip down each
		var p := a + along * (l * i / n)
		var c := (Vector3(0, 0, -WIN_Z) - p).normalized() if i == 0 or i == n else -out
		var s := c.cross(Vector3.UP).normalized()
		var top := p + c * 3.6 + Vector3.UP * H
		_hull([p - s * 0.8 - c * 0.4, p + s * 0.8 - c * 0.4, p + s * 0.8 + c * 0.9, p - s * 0.8 + c * 0.9,
			top - s * 0.6 - c * 0.5, top + s * 0.6 - c * 0.5, top + s * 0.6 + c * 0.5, top - s * 0.6 + c * 0.5], "trim")
		var lo := (p + c * 0.9).lerp(top + c * 0.5, 1.6 / H)  # points on the pillar's front face
		var hi := (p + c * 0.9).lerp(top + c * 0.5, 0.93)
		var f := c * 0.1
		_hull([lo - s * 0.24 + f, lo + s * 0.24 + f, lo + s * 0.24 - f, lo - s * 0.24 - f,
			hi - s * 0.24 + f, hi + s * 0.24 + f, hi + s * 0.24 - f, hi - s * 0.24 - f], "glow", false)
		_light(p + c * 3.5 + Vector3.UP * 5.5, Color(1.0, 0.78, 0.48), 1.3, 11.0)


func _floor_dressing() -> void:
	for s: float in [-1.0, 1.0]:
		for i in range(4):  # light coming up through slatted panels
			var c := Vector3(s * 10.5, 0.01, -19.5 - i * 3.0)
			_box(c, Vector3(4.6, 0.02, 1.3), "cool", false)
			for k in range(9):
				_box(c + Vector3(-2.0 + k * 0.5, 0.02, 0), Vector3(0.1, 0.03, 1.3), "dark", false)
		_light(Vector3(s * 10.5, 1.0, -24), Color(0.5, 0.85, 1.0), 1.3, 9.0)
		# fat columns on lit drums
		var b := Vector3(s * 17, 0, -27)
		_cyl(b + Vector3.UP * 0.35, 2.6, 0.7, "trim", true, Basis.IDENTITY, 14, 2.4)
		_cyl(b + Vector3.UP * 1.6, 1.5, 1.8, "wall", false, Basis.IDENTITY, 10)
		_cyl(b + Vector3.UP * H * 0.5, 1.0, H, "trim", true, Basis.IDENTITY, 10)
		_cyl(b + Vector3.UP * 2.6, 1.6, 0.2, "glow", false, Basis.IDENTITY, 10)
		for k in range(12):
			var a := TAU * k / 12.0
			_box(b + Vector3(cos(a) * 2.55, 0.35, sin(a) * 2.55), Vector3(0.14, 0.34, 0.14), "glow", false)
		_light(b + Vector3(0, 2.8, 2.5), Color(1.0, 0.8, 0.5), 1.1, 8.0)
	# long table sunk in a glowing outline
	for s: float in [-1.0, 1.0]:
		_box(Vector3(s * 3.6, 0.02, -23.5), Vector3(0.12, 0.04, 9.0), "glow", false)
		_box(Vector3(0, 0.02, -23.5 + s * 4.5), Vector3(7.3, 0.04, 0.12), "glow", false)
	_hull([Vector3(-0.9, 0, -20.5), Vector3(0.9, 0, -20.5), Vector3(0.9, 0, -26.5), Vector3(-0.9, 0, -26.5),
		Vector3(-1.5, 1.0, -20.2), Vector3(1.5, 1.0, -20.2), Vector3(1.5, 1.0, -26.8), Vector3(-1.5, 1.0, -26.8)], "trim")
	_box(Vector3(0, 1.02, -23.5), Vector3(0.9, 0.03, 4.6), "cool", false)


func _dais() -> void:
	# sloped edges: you walk straight up it
	_cyl(DAIS + Vector3(0, 0.2, 0), 11.0, 0.4, "trim", false, Basis.IDENTITY, 28, 10.2)
	_cyl(DAIS + Vector3(0, 0.6, 0), 7.4, 0.4, "floor", false, Basis.IDENTITY, 28, 6.6)
	for t: Array in [[11.0, 10.2, 0.0], [7.4, 6.6, 0.4]]:
		var pts := PackedVector3Array()
		for i in range(20):
			var d := Vector3(cos(TAU * i / 20.0), 0, sin(TAU * i / 20.0))
			pts.append(DAIS + d * t[0] + Vector3.UP * t[2])
			pts.append(DAIS + d * t[1] + Vector3.UP * (t[2] + 0.4))
		var cs := ConvexPolygonShape3D.new()
		cs.points = pts
		_shape(cs, Transform3D.IDENTITY)
	for i in range(20):
		var a := TAU * i / 20.0
		_box(DAIS + Vector3(cos(a) * 9.2, 0.42, sin(a) * 9.2), Vector3(0.22, 0.06, 0.22), "glow", false)
	var y := DAIS + Vector3.UP * 0.8
	_ring(y + Vector3.UP * 0.06, 2.3, 2.0, 0.12, "glow", Basis.IDENTITY, 20)
	# the throne: one slab of a chair, facing the stairs
	_cyl(y + Vector3.UP * 0.2, 1.5, 0.4, "dark", true, Basis.IDENTITY, 10, 1.2)
	_box(y + Vector3(0, 0.75, 0.1), Vector3(1.5, 0.35, 1.5), "trim")
	_hull([y + Vector3(-0.8, 0.9, -0.5), y + Vector3(0.8, 0.9, -0.5), y + Vector3(0.8, 0.9, -0.85), y + Vector3(-0.8, 0.9, -0.85),
		y + Vector3(-1.1, 3.6, -0.9), y + Vector3(1.1, 3.6, -0.9), y + Vector3(0.9, 3.8, -1.3), y + Vector3(-0.9, 3.8, -1.3)], "dark")
	_box(y + Vector3(0, 2.2, -0.62), Vector3(0.9, 1.9, 0.1), "red", false, Basis(Vector3.RIGHT, -0.15))
	for s: float in [-1.0, 1.0]:
		_box(y + Vector3(s * 0.85, 1.15, 0.1), Vector3(0.3, 0.5, 1.4), "dark")
		_box(y + Vector3(s * 0.85, 1.42, 0.5), Vector3(0.2, 0.04, 0.4), "alert", false)
		# tall braziers: a red lamp cage on a leaning mast
		var m := y + Vector3(s * 4.6, 0, -1.5)
		_cyl(m + Vector3.UP * 0.25, 0.7, 0.5, "trim", true, Basis.IDENTITY, 6, 0.3)
		_cyl(m + Vector3.UP * 2.2, 0.11, 4.0, "steel", false, Basis.IDENTITY, 6)
		for k in range(4):
			_ring(m + Vector3.UP * (4.3 + k * 0.45), 0.55 - absf(k - 1.5) * 0.12, 0.3, 0.1, "dark", Basis.IDENTITY, 8)
		_cyl(m + Vector3.UP * 5.0, 0.28, 1.6, "alert", false, Basis.IDENTITY, 6)
		_light(m + Vector3(0, 4.8, 0.8), Color(1.0, 0.2, 0.12), 1.6, 9.0)
	_light(y + Vector3(0, 2.5, 4), Color(1.0, 0.8, 0.55), 1.5, 9.0)


## Night over the Alps: stars, two ridges and the lights of a town. Scenery only.
func _outside() -> void:
	var c := Vector3(0, 0, -WIN_Z)
	var n := 26
	for i in range(n):  # sky
		var a0 := lerpf(-2.0, 2.0, float(i) / n)
		var a1 := lerpf(-2.0, 2.0, float(i + 1) / n)
		var p0 := c + Vector3(sin(a0), 0, -cos(a0)) * 74.0
		var p1 := c + Vector3(sin(a1), 0, -cos(a1)) * 74.0
		_quad(p0 + Vector3.DOWN * 20.0, p1 + Vector3.DOWN * 20.0, p1 + Vector3.UP * 60.0, p0 + Vector3.UP * 60.0, "night", c - p0)
	for layer in range(2):
		var r := 62.0 - layer * 12.0
		for i in range(n):
			var a0 := lerpf(-1.9, 1.9, float(i) / n)
			var a1 := lerpf(-1.9, 1.9, float(i + 1) / n)
			var h0 := 5.0 + hash01(i, layer, 5) * (13.0 - layer * 7.0)
			var h1 := 5.0 + hash01(i + 1, layer, 5) * (13.0 - layer * 7.0)
			var p0 := c + Vector3(sin(a0), 0, -cos(a0)) * r
			var p1 := c + Vector3(sin(a1), 0, -cos(a1)) * r
			var shade := 1.0 if layer == 0 else 0.35
			_quad(p0 + Vector3.DOWN * 14.0, p1 + Vector3.DOWN * 14.0, p1 + Vector3.UP * h1, p0 + Vector3.UP * h0, "ridge", c - p0, Color(shade, shade, shade))
	for i in range(110):
		var a := lerpf(-1.9, 1.9, hash01(i, 20))
		_box(c + Vector3(sin(a) * 70.0, 10.0 + hash01(i, 21) * 34.0, -cos(a) * 70.0), Vector3.ONE * (0.16 + hash01(i, 22) * 0.22), "star", false)
	for i in range(60):
		var a := lerpf(-1.7, 1.7, hash01(i, 30))
		var r := 44.0 + hash01(i, 31) * 5.0
		_box(c + Vector3(sin(a) * r, -7.0 + hash01(i, 32) * 5.0, -cos(a) * r), Vector3.ONE * 0.22, "glow" if i % 4 else "cool", false)
	_light(Vector3(0, 9, -51), Color(0.5, 0.65, 1.0), 2.2, 20.0)
