@tool
class_name KitTunnel
extends KitPiece
## Straight tunnel, 8 m wide and 5 m high inside. Open ends seal themselves until joined.
## Look WHITE is the bright ribbed lab corridor.

## Length in 4 m cells.
@export_range(1, 16) var cells: int = 2:
	set(v):
		cells = v
		queue_rebuild()
## Railway tracks down the middle (metro).
@export var tracks: bool = false:
	set(v):
		tracks = v
		queue_rebuild()
## The big blue LHC magnet pipe along the right wall.
@export var lhc_pipe: bool = false:
	set(v):
		lhc_pipe = v
		queue_rebuild()


func get_snaps() -> Array[Dictionary]:
	return [snap(Vector3.ZERO, Vector3.BACK, "tunnel"), snap(Vector3(0, 0, -cells * CELL), Vector3.FORWARD, "tunnel")]


func _build() -> void:
	var l := cells * CELL
	shell(self, Vector3.ZERO, l)
	for i in range(2):
		if state(i) == FREE:
			end_wall(self, Vector3(0, 0, -0.2 if i == 0 else 0.2 - l))
	for c in range(cells):
		var z := -CELL * c - 2.0
		if look == KitTheme.Look.WHITE:
			_lamp(Vector3(0, 4.95, z), 1.1, 9.0, Vector3(3.6, 0.1, 2.6))
		elif c % 2 == 0:
			_lamp(Vector3(0, 4.85, z - (1.0 if cells > c + 1 else 0.0)), 1.6, 13.0)
		if tracks:
			for s in range(4):
				_box(Vector3(0, 0.03, z - 1.5 + s), Vector3(2.4, 0.06, 0.3), "wood", false)
			for x: float in [-0.75, 0.75]:
				_box(Vector3(x, 0.08, z), Vector3(0.1, 0.12, CELL), "steel", false)
		if lhc_pipe:
			var along := Basis(Vector3.RIGHT, PI * 0.5)
			_cyl(Vector3(3.1, 1.15, z), 0.65, CELL - 0.3, "blue", true, along, 12)
			_cyl(Vector3(3.1, 1.15, z - 1.8), 0.8, 0.35, "steel", false, along, 12)
			_box(Vector3(3.1, 0.25, z), Vector3(0.9, 0.5, 0.5), "trim", false)


## Floor, walls, ceiling and dressing for a straight 8 x 5 m run from `o` along -Z.
static func shell(p: KitPiece, o: Vector3, l: float) -> void:
	var mid := o + Vector3(0, 0, -l * 0.5)
	p._box(mid + Vector3(0, -0.25, 0), Vector3(TUNNEL_W, 0.5, l), "floor")
	p._box(mid + Vector3(0, 5.25, 0), Vector3(TUNNEL_W + 1.0, 0.5, l), "ceiling")
	for s: float in [-1.0, 1.0]:
		p._box(mid + Vector3(s * 4.25, 2.25, 0), Vector3(0.5, 5.5, l), "wall")
		side_dress(p, o, l, s)
	var n := roundi(l / CELL)
	for c in range(n + 1):  # ribs
		var z := clampf(o.z - c * CELL, o.z - l + 0.2, o.z - 0.2)
		match p.look:
			KitTheme.Look.WHITE:
				for s: float in [-1.0, 1.0]:
					_frame_side(p, s, z, 0.35, 0.45, "trim")
				p._box(Vector3(0, 4.78, z), Vector3(5.0, 0.44, 0.7), "trim", false)
			KitTheme.Look.METRO:
				for s: float in [-1.0, 1.0]:
					_chamfer(p, s, z, 0.2, 3.4, 2.4, "trim")
			KitTheme.Look.CAVE:
				if c % 2 == 1:
					for s: float in [-1.0, 1.0]:
						p._box(Vector3(s * 3.6, 2.4, z), Vector3(0.3, 4.8, 0.3), "wood", false)
					p._box(Vector3(0, 4.6, z), Vector3(7.6, 0.35, 0.35), "wood", false)
			_:
				for s: float in [-1.0, 1.0]:
					p._box(Vector3(s * 3.85, 2.5, z), Vector3(0.3, 5.0, 0.4), "trim", false)
					_chamfer(p, s, z, 0.2, 4.1, 2.9, "trim")
				p._box(Vector3(0, 4.88, z), Vector3(7.6, 0.24, 0.4), "trim", false)
	if p.look == KitTheme.Look.CAVE:
		p._rock(o + Vector3(-4, 5, 0), Vector3(8, 0, 0), Vector3(0, 0, -l), Vector3.DOWN, "ceiling", 0.6)
	elif p.look == KitTheme.Look.WHITE:  # sloped shoulders and skirts give the rounded profile
		for s: float in [-1.0, 1.0]:
			_chamfer(p, s, mid.z, l * 0.5, 3.7, 2.5, "wall")
			p._hull([Vector3(s * 4, 0, o.z), Vector3(s * 3.1, 0, o.z), Vector3(s * 3.1, 0, o.z - l), Vector3(s * 4, 0, o.z - l),
				Vector3(s * 4, 1.0, o.z), Vector3(s * 3.98, 1.0, o.z), Vector3(s * 3.98, 1.0, o.z - l), Vector3(s * 4, 1.0, o.z - l)], "wall", true)


## Sloped corner between a side wall (from height y) and the ceiling (to x).
static func _chamfer(p: KitPiece, s: float, z: float, half: float, y: float, x: float, mat: String) -> void:
	p._hull([Vector3(s * 4, y, z - half), Vector3(s * 4, y, z + half), Vector3(s * 4, 5, z + half), Vector3(s * 4, 5, z - half),
		Vector3(s * 3.98, y, z - half), Vector3(s * 3.98, y, z + half), Vector3(s * x, 5, z + half), Vector3(s * x, 5, z - half)], mat, false)


## One side of a white-corridor rib: stands `t` proud of the wall, with cut corners.
static func _frame_side(p: KitPiece, s: float, z: float, half: float, t: float, mat: String) -> void:
	var inner := [Vector2(3.1 - t, 0), Vector2(4.0 - t, 1.0), Vector2(4.0 - t, 3.5), Vector2(2.5, 5.0 - t)]
	var outer := [Vector2(3.4, 0), Vector2(4.0, 0.7), Vector2(4.0, 3.9), Vector2(2.7, 5.0)]
	for i in range(3):
		var q: Array = []
		for dz: float in [-half, half]:
			for v: Vector2 in [inner[i], inner[i + 1], outer[i + 1], outer[i]]:
				q.append(Vector3(s * v.x, v.y, z + dz))
		p._hull(q, mat, i == 1)


## Inside face of one side wall (s = -1 left, 1 right).
static func side_dress(p: KitPiece, o: Vector3, l: float, s: float) -> void:
	var x := s * 4.0
	var mid := o + Vector3(0, 0, -l * 0.5)
	var n := maxi(1, roundi(l / CELL))
	match p.look:
		KitTheme.Look.CAVE:
			p._rock(o + Vector3(x, 0, 0), Vector3(0, 0, -l), Vector3(0, 5, 0), Vector3(-s, 0, 0), "wall")
		KitTheme.Look.METRO:
			p._box(mid + Vector3(x - s * 0.04, 0.5, 0), Vector3(0.08, 1.0, l), "panel", false)
			p._box(mid + Vector3(x - s * 0.05, 1.06, 0), Vector3(0.1, 0.12, l), "trim", false)
			p._box(mid + Vector3(x - s * 0.05, 3.2, 0), Vector3(0.1, 0.25, l), "trim", false)
		KitTheme.Look.EXTERIOR:
			p._box(mid + Vector3(x - s * 0.05, 2.6, 0), Vector3(0.1, 1.4, l), "glass", false)
			p._box(mid + Vector3(x - s * 0.06, 1.8, 0), Vector3(0.12, 0.12, l), "trim", false)
		KitTheme.Look.WHITE:
			for c in range(n):
				var at := o + Vector3(x, 0, -CELL * c - 2.0)
				for k in range(3):  # lockers up high, read-outs at eye height
					p._box(at + Vector3(-s * 0.14, 3.05, -0.85 + k * 0.85), Vector3(0.28, 0.7, 0.6), "panel", false)
				var side := -0.8 if (c + int(s)) % 2 == 0 else 0.5
				p._box(at + Vector3(-s * 0.05, 1.75, side), Vector3(0.1, 0.8, 0.55), "dark", false)
				for k in range(4):
					var w := 0.12 + KitPiece.hash01(c, k, int(s)) * 0.3
					p._box(at + Vector3(-s * 0.11, 1.5 + k * 0.16, side), Vector3(0.02, 0.06, w), "alert" if k != 2 else "crystal", false)
				p._box(at + Vector3(-s * 0.12, 1.6, -side), Vector3(0.24, 1.1, 0.5), "panel", false)
		_:
			p._box(mid + Vector3(x - s * 0.04, 0.15, 0), Vector3(0.08, 0.3, l), "hazard", false)
			p._box(mid + Vector3(x - s * 0.04, 3.75, 0), Vector3(0.08, 0.1, l), "glow", false)
			for c in range(n):
				p._box(o + Vector3(x - s * 0.05, 2.0, -CELL * c - 2.0), Vector3(0.1, 2.8, 2.9), "panel", false)
			p._cyl(mid + Vector3(s * 3.45, 4.2, 0), 0.16 if s > 0.0 else 0.24, l, "blue" if s < 0.0 else "steel", false,
				Basis(Vector3.RIGHT, PI * 0.5), 8)


## Plug for an 8 x 5 m opening, centred on `at` (floor level), facing along Z.
static func end_wall(p: KitPiece, at: Vector3, yaw: float = 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	var door := "red" if p.look == KitTheme.Look.WHITE else "panel"
	p._box(at + Vector3(0, 2.25, 0), Vector3(TUNNEL_W + 0.9, 5.5, 0.4), "wall", true, b)
	for s: float in [-1.0, 1.0]:
		var f := b * Vector3(0, 0, s * 0.23)
		p._box(at + f + Vector3(0, 2.3, 0), Vector3(4.2, 3.4, 0.06), door, false, b)
		p._box(at + f * 1.15 + Vector3(0, 2.3, 0), Vector3(0.1, 3.4, 0.06), "dark", false, b)
		p._box(at + f + Vector3(0, 0.35, 0), Vector3(6.4, 0.25, 0.08), "hazard", false, b)
