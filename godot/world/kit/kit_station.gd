@tool
class_name KitStation
extends KitPiece
## Underground station: the track bed runs straight through (it joins tunnels at both ends)
## with a raised platform on each side, ramped at the ends.

## Length in 4 m cells.
@export_range(4, 16) var cells: int = 6:
	set(v):
		cells = v
		queue_rebuild()
@export var station_name: String = "PLATFORM 9\nCLEARANCE REQUIRED":
	set(v):
		station_name = v
		queue_rebuild()
## A yellow grind rail along each platform edge.
@export var rails: bool = true:
	set(v):
		rails = v
		queue_rebuild()

const HALF := 10.0
const H := 7.0


func get_snaps() -> Array[Dictionary]:
	return [snap(Vector3.ZERO, Vector3.BACK, "tunnel"), snap(Vector3(0, 0, -cells * CELL), Vector3.FORWARD, "tunnel")]


func get_rails() -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	if rails:
		for s: float in [-1.0, 1.0]:
			out.append(PackedVector3Array([Vector3(s * 4.2, 1.0 + RAIL_H, -8), Vector3(s * 4.2, 1.0 + RAIL_H, 8.0 - cells * CELL)]))
	return out


func _build() -> void:
	var l := cells * CELL
	_box(Vector3(0, -0.25, -l * 0.5), Vector3(HALF * 2.0, 0.5, l), "floor")
	_box(Vector3(0, H + 0.25, -l * 0.5), Vector3(HALF * 2.0 + 1.0, 0.5, l + 1.0), "ceiling")
	for i in range(l):
		_box(Vector3(0, 0.03, -0.5 - i), Vector3(2.4, 0.06, 0.3), "wood", false)
	for x: float in [-0.75, 0.75]:
		_box(Vector3(x, 0.08, -l * 0.5), Vector3(0.1, 0.12, l), "steel", false)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(s * (HALF + 0.25), H * 0.5 - 0.25, -l * 0.5), Vector3(0.5, H + 0.5, l), "wall")
		_box(Vector3(s * (HALF - 0.05), 1.6, -l * 0.5), Vector3(0.1, 1.2, l), "panel", false)
		_box(Vector3(s * (HALF - 0.06), 2.3, -l * 0.5), Vector3(0.12, 0.15, l), "trim", false)
		_box(Vector3(s * (HALF - 0.06), 5.2, -l * 0.5), Vector3(0.12, 0.3, l), "trim", false)
		# platform with a 4 m ramp at each end
		var x0 := minf(s * 4.0, s * HALF)
		var x1 := maxf(s * 4.0, s * HALF)
		_hull([Vector3(x0, -0.1, 0), Vector3(x1, -0.1, 0), Vector3(x1, -0.1, -l), Vector3(x0, -0.1, -l),
			Vector3(x0, 1, -4), Vector3(x1, 1, -4), Vector3(x1, 1, 4 - l), Vector3(x0, 1, 4 - l)], "wall")
		for e: Vector2 in [Vector2(0, -4), Vector2(-l, 4 - l)]:  # kerb up the side of each ramp
			var k0 := minf(s * 4.0, s * 4.15)
			_hull([Vector3(k0, 0, e.x), Vector3(k0 + 0.15, 0, e.x), Vector3(k0 + 0.15, 1, e.y), Vector3(k0, 1, e.y),
				Vector3(k0, 0.5, e.x), Vector3(k0 + 0.15, 0.5, e.x), Vector3(k0 + 0.15, 1.3, e.y), Vector3(k0, 1.3, e.y)], "hazard")
		_box(Vector3(s * 4.4, 1.01, -l * 0.5), Vector3(0.4, 0.03, l - 8.0), "hazard", false)
		if rails:
			_handrail(Vector3(s * 4.2, 1, -8), Vector3(s * 4.2, 1, 8.0 - l))
		for c in range(2, cells - 1, 2):
			_box(Vector3(s * 6.6, (H + 1.0) * 0.5, -c * CELL), Vector3(0.7, H - 1.0, 0.7), "trim")
			_box(Vector3(s * 6.6, 5.6, -c * CELL), Vector3(2.4, 0.4, 0.5), "trim", false)
			_box(Vector3(s * 9.2, 1.3, -c * CELL + 2.0), Vector3(0.7, 0.6, 2.4), "wood")
		_label(Vector3(s * (HALF - 0.2), 3.7, -l * 0.5), station_name, -s * PI * 0.5, 72)
		for e: Array in [[0.0, 1.0], [-l, -1.0]]:
			_box(Vector3(s * 7.25, H * 0.5 - 0.25, e[0] + e[1] * 0.25), Vector3(6.5, H + 0.5, 0.5), "wall")
	for i in range(2):
		var z := 0.0 if i == 0 else -l
		_box(Vector3(0, 6.01, z + (0.25 if i == 0 else -0.25)), Vector3(8, 1.98, 0.5), "wall")
		if state(i) == FREE:
			KitTunnel.end_wall(self, Vector3(0, 0, z + (0.2 if i == 0 else -0.2)))
	for c in range(0, cells, 2):
		for s: float in [-1.0, 1.0]:
			_lamp(Vector3(s * 6.0, H - 0.1, -c * CELL - 4.0), 1.3, 12.0, Vector3(0.4, 0.1, 3.0))
