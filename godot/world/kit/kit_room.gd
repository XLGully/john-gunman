@tool
class_name KitRoom
extends KitPiece
## Box room of any size. The origin is the middle of the front wall; the room runs along -Z.
## There is a tunnel doorway in the middle of every wall, and a gantry doorway every 4 m
## along the walls at 4 m, 8 m, 12 m... They stay walled up until something is joined on.

## Width in 4 m cells.
@export_range(3, 20) var width: int = 4:
	set(v):
		width = v
		queue_rebuild()
## Depth in 4 m cells.
@export_range(2, 24) var depth: int = 4:
	set(v):
		depth = v
		queue_rebuild()
## Inside height in metres.
@export_range(6, 28, 1) var height: int = 8:
	set(v):
		height = v
		queue_rebuild()
@export var ceiling: bool = true:
	set(v):
		ceiling = v
		queue_rebuild()
@export_group("Pit")
## Bottomless pit right across the room: how many cells deep (0 = none).
@export_range(0, 16) var pit_cells: int = 0:
	set(v):
		pit_cells = v
		queue_rebuild()
## Cells of floor before the pit starts.
@export_range(0, 16) var pit_start: int = 2:
	set(v):
		pit_start = v
		queue_rebuild()


func size_m() -> Vector2:
	return Vector2(width, depth) * CELL


## [centre at floor level, outward direction, length] for front, back, left, right.
func _sides() -> Array[Array]:
	var s := size_m()
	return [[Vector3.ZERO, Vector3.BACK, s.x], [Vector3(0, 0, -s.y), Vector3.FORWARD, s.x],
		[Vector3(-s.x * 0.5, 0, -s.y * 0.5), Vector3.LEFT, s.y], [Vector3(s.x * 0.5, 0, -s.y * 0.5), Vector3.RIGHT, s.y]]


func wall_height() -> float:
	return float(height)


func get_snaps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sides := _sides()
	for e in sides:
		out.append(snap(e[0], e[1], "tunnel"))
	for e in sides:
		var along := (e[1] as Vector3).cross(Vector3.UP)
		var y := 4.0
		while y + 4.0 <= wall_height():
			for i in range(roundi(e[2] / CELL)):
				out.append(snap((e[0] as Vector3) + along * (-e[2] * 0.5 + 2.0 + i * CELL) + Vector3.UP * y, e[1], "deck"))
			y += 4.0
	return out


## Openings that are joined, per side: rects in (distance along the wall, height).
func _openings() -> Array[Array]:
	var out: Array[Array] = [[], [], [], []]
	var sides := _sides()
	var snaps := get_snaps()
	for i in range(snaps.size()):
		if state(i) == FREE:
			continue
		var xf: Transform3D = snaps[i]["xf"]
		for k in range(4):
			if (-xf.basis.z).dot(sides[k][1]) > 0.9:
				var along := (sides[k][1] as Vector3).cross(Vector3.UP)
				var at := (xf.origin - (sides[k][0] as Vector3)).dot(along) + float(sides[k][2]) * 0.5
				if snaps[i]["kind"] == "deck":
					out[k].append(Rect2(at - 2.0, xf.origin.y, 4.0, 3.5))
				else:
					out[k].append(Rect2(at - 4.02, xf.origin.y, 8.04, 5.02))
	return out


## Wall with holes: solid boxes (and rock or panels) for every part that is not a hole.
func _wall(mid: Vector3, outward: Vector3, length: float, h: float, holes: Array) -> void:
	var along := outward.cross(Vector3.UP)
	var start := mid - along * length * 0.5
	var b := Basis(along, Vector3.UP, along.cross(Vector3.UP))
	var xs: Array[float] = [0.0, length]
	var ys: Array[float] = [0.0, h]
	for r: Rect2 in holes:
		for x: float in [r.position.x, r.end.x]:
			xs.append(clampf(x, 0.0, length))
		for y: float in [r.position.y, r.end.y]:
			ys.append(clampf(y, 0.0, h))
	xs.sort()
	ys.sort()
	for i in range(xs.size() - 1):
		var w := xs[i + 1] - xs[i]
		if w < 0.01:
			continue
		var cx := xs[i] + w * 0.5
		var from := -1.0
		for j in range(ys.size()):
			var blocked := false
			if j < ys.size() - 1:
				if ys[j + 1] - ys[j] < 0.01:
					continue
				var cy := (ys[j] + ys[j + 1]) * 0.5
				blocked = true
				for r: Rect2 in holes:
					if r.has_point(Vector2(cx, cy)):
						blocked = false
			if blocked and from < 0.0:
				from = ys[j]
			elif not blocked and from >= 0.0:
				_wall_part(start + along * cx, along, outward, b, w, from, ys[j])
				from = -1.0


func _wall_part(base: Vector3, along: Vector3, outward: Vector3, b: Basis, w: float, y0: float, y1: float) -> void:
	var low := y0 - 0.5 if y0 <= 0.0 else y0
	_box(base + outward * 0.25 + Vector3.UP * (low + y1) * 0.5, Vector3(w, y1 - low, 0.5), "wall", true, b)
	if look == KitTheme.Look.CAVE:
		_rock(base - along * w * 0.5 + Vector3.UP * y0, along * w, Vector3(0, y1 - y0, 0), -outward, "wall", 0.9)
		return
	if look == KitTheme.Look.SHAFT:
		_shaft_wall(base, along, outward, b, w, y0, y1)
		return
	var n := maxi(1, roundi(w / CELL))
	var pw := w / n
	var white := look == KitTheme.Look.WHITE
	if y0 <= 0.0 and not white:
		_box(base - outward * 0.04 + Vector3(0, 0.15, 0), Vector3(w, 0.3, 0.08), "hazard", false, b)
	for i in range(n):
		var at := base + along * (-w * 0.5 + pw * (i + 0.5))
		var y := maxf(y0, 0.5)
		while y + 2.0 <= y1:
			var ph := minf(3.0, y1 - y - 0.4)
			_box(at - outward * 0.04 + Vector3.UP * (y + ph * 0.5), Vector3(pw - 0.7, ph, 0.08), "panel", false, b)
			y += 4.0
		if y1 - y0 > 3.0:
			_box(at - along * pw * 0.5 - outward * 0.1 + Vector3.UP * (y0 + y1) * 0.5, Vector3(0.35, y1 - y0, 0.2), "trim", false, b)
	var gy := 3.8
	while gy < y1:
		if gy > y0:
			_box(base - outward * 0.05 + Vector3.UP * gy, Vector3(w, 0.1, 0.1), "glow", false, b)
		gy += 8.0


## Tall blue shaft wall: giant half-round ribs and broken vertical lines of light.
func _shaft_wall(base: Vector3, along: Vector3, outward: Vector3, b: Basis, w: float, y0: float, y1: float) -> void:
	var n := maxi(1, roundi(w / 2.0))
	for i in range(n):
		var x := -w * 0.5 + w * (i + 0.5) / n
		var at := base + along * x
		var key := roundi(at.x * 3.0 + at.z * 5.0)
		if hash01(key, 1) < 0.42:
			for k in range(2 if hash01(key, 2) < 0.5 else 1):
				_dashes(at + along * k * 0.5 - outward * 0.04, b, y0 + 0.4, y1, key + k)
		elif hash01(key, 3) < 0.6:
			var ph := minf(y1 - y0 - 0.6, 6.0 + hash01(key, 4) * 10.0)
			_box(at - outward * 0.08 + Vector3.UP * (y0 + 0.3 + ph * 0.5), Vector3(1.5, ph, 0.16), "panel", false, b)
	var ribs := int(w / 12.0)
	for i in range(ribs):
		_cyl(base + along * (-w * 0.5 + w * (i + 0.5) / ribs) + Vector3.UP * (y0 + y1) * 0.5, 1.1, y1 - y0, "trim", false, Basis.IDENTITY, 12)


func _dashes(at: Vector3, b: Basis, y0: float, y1: float, key: int) -> void:
	var y := y0
	var i := 0
	while y < y1 - 0.4:
		var l := minf(0.4 + hash01(key, i, 7) * 2.4, y1 - y)
		_box(Vector3(at.x, y + l * 0.5, at.z), Vector3(0.2, l, 0.1), "glow", false, b)
		y += l + 0.18 + hash01(key, i, 8) * 0.5
		i += 1


func _build() -> void:
	var s := size_m()
	var h := wall_height()
	if pit_cells > 0:
		var a := minf(pit_start * CELL, s.y)
		var e := minf(a + pit_cells * CELL, s.y)
		_floor_slab(0.0, a)
		_floor_slab(e, s.y)
		_pit(a, e)
	else:
		_floor_slab(0.0, s.y)
	var holes := _openings()
	var sides := _sides()
	for k in range(4):
		_wall(sides[k][0], sides[k][1], sides[k][2], h, holes[k])
	if ceiling:
		_box(Vector3(0, h + 0.25, -s.y * 0.5), Vector3(s.x + 1.0, 0.5, s.y + 1.0), "ceiling")
		if look == KitTheme.Look.CAVE:
			_rock(Vector3(-s.x * 0.5, h, 0), Vector3(s.x, 0, 0), Vector3(0, 0, -s.y), Vector3.DOWN, "ceiling", 1.6)
			_stalactites(s, h)
		else:
			for i in range(1, depth):
				_box(Vector3(0, h - 0.25, -i * CELL), Vector3(s.x, 0.5, 0.4), "trim", false)
	var nx := maxi(1, roundi(s.x / 12.0))
	var nz := maxi(1, roundi(s.y / 12.0))
	var reach := 14.0 + h * 0.6
	for i in range(nx):
		for j in range(nz):
			var p := Vector3(s.x * ((i + 0.5) / nx - 0.5), h - (0.55 if look != KitTheme.Look.CAVE else 2.0), -s.y * (j + 0.5) / nz)
			if ceiling:
				_lamp(p, 1.5 + h * 0.06, reach, Vector3(2.4, 0.12, 0.5))
			else:
				_light(p + Vector3.UP * 3.0, KitTheme.glow_color(look), 2.8, reach)


func _floor_slab(z0: float, z1: float) -> void:
	if z1 - z0 > 0.01:
		_box(Vector3(0, -0.25, -(z0 + z1) * 0.5), Vector3(width * CELL, 0.5, z1 - z0), "floor")


## No floor and no landing: you fall, the run puts you back at the checkpoint.
func _pit(z0: float, z1: float) -> void:
	var hx := width * CELL * 0.5
	var d := -26.0
	for e: Array in [[Vector3(-hx, d, -z0), Vector3(hx, d, -z0), Vector3.FORWARD], [Vector3(-hx, d, -z1), Vector3(hx, d, -z1), Vector3.BACK],
			[Vector3(-hx, d, -z0), Vector3(-hx, d, -z1), Vector3.RIGHT], [Vector3(hx, d, -z0), Vector3(hx, d, -z1), Vector3.LEFT]]:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		var up := Vector3(0, -d - 0.5, 0)
		_quad(a, b, b + up, a + up, "panel", e[2])
	_quad(Vector3(-hx, d, -z0), Vector3(hx, d, -z0), Vector3(hx, d, -z1), Vector3(-hx, d, -z1), "dark", Vector3.UP)
	for z: float in [-z0 + 0.15, -z1 - 0.15]:
		_box(Vector3(0, 0.01, z), Vector3(hx * 2.0, 0.02, 0.3), "hazard", false)
	if look == KitTheme.Look.SHAFT:
		for i in range(int((z1 - z0) / 2.0)):
			for s: float in [-1.0, 1.0]:
				if hash01(i, int(s), 11) < 0.45:
					_dashes(Vector3(s * (hx - 0.05), 0, -z0 - 1.0 - i * 2.0), Basis(Vector3.UP, PI * 0.5), d, -0.6, i * 7 + int(s))
		for z in range(int(z0) + 8, int(z1), 16):
			for s: float in [-1.0, 1.0]:
				_light(Vector3(s * (hx - 3.0), 6.0, -z), Color(0.55, 0.6, 1.0), 2.4, 18.0)
	_light(Vector3(0, -9, -(z0 + z1) * 0.5), Color(0.3, 0.5, 1.0) if look != KitTheme.Look.CAVE else Color(1.0, 0.4, 0.15), 2.5, 22.0)


func _stalactites(s: Vector2, h: float) -> void:
	for i in range(width * depth / 4):
		var x := (hash01(i, 3) - 0.5) * (s.x - 3.0)
		var z := -1.5 - hash01(i, 4) * (s.y - 3.0)
		var l := 1.2 + hash01(i, 5) * minf(h * 0.25, 4.0)
		_cyl(Vector3(x, h - 0.6 - l * 0.5, z), 0.05, l, "ceiling", false, Basis.IDENTITY, 5, 0.35 + hash01(i, 6) * 0.5)
