@tool
class_name KitGantry
extends KitPiece
## Metal walkway. Every open edge gets a railing you can grind, and the railing opens by
## itself wherever another gantry, staircase or rope gap is joined on.

## Length in 4 m cells.
@export_range(1, 16) var cells: int = 2:
	set(v):
		cells = v
		queue_rebuild()
## Width in 4 m cells.
@export_range(1, 4) var width: int = 1:
	set(v):
		width = v
		queue_rebuild()
## Support legs going down this many metres (0 = none).
@export_range(0, 24, 1) var legs: int = 0:
	set(v):
		legs = v
		queue_rebuild()
@export var rails_left: bool = true:
	set(v):
		rails_left = v
		queue_rebuild()
@export var rails_right: bool = true:
	set(v):
		rails_right = v
		queue_rebuild()
@export var rails_ends: bool = true:
	set(v):
		rails_ends = v
		queue_rebuild()


## Edge segments, one per 4 m cell: [mid point, outward, rail wanted].
func _edges() -> Array[Array]:
	var out: Array[Array] = []
	var hw := width * 2.0
	for z: float in [0.0, -cells * CELL]:
		for w in range(width):
			out.append([Vector3(-hw + 2.0 + w * CELL, 0, z), Vector3.BACK if z == 0.0 else Vector3.FORWARD, rails_ends])
	for s: float in [-1.0, 1.0]:
		for c in range(cells):
			out.append([Vector3(hw * s, 0, -CELL * c - 2.0), Vector3(s, 0, 0), rails_left if s < 0.0 else rails_right])
	return out


func get_snaps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in _edges():
		out.append(snap(e[0], e[1], "deck"))
	return out


## Floor-level line of the railing on edge i (empty when there is none).
func _rail_line(i: int, e: Array) -> PackedVector3Array:
	if not e[2] or state(i) != FREE:
		return PackedVector3Array()
	var out: Vector3 = e[1]
	var mid: Vector3 = (e[0] as Vector3) - out * 0.1
	var along := out.cross(Vector3.UP) * 2.0
	return PackedVector3Array([mid - along, mid + along])


func get_rails() -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	var edges := _edges()
	for i in range(edges.size()):
		var l := _rail_line(i, edges[i])
		if l.size() == 2:
			out.append(PackedVector3Array([l[0] + Vector3.UP * RAIL_H, l[1] + Vector3.UP * RAIL_H]))
	return out


func _build() -> void:
	var l := cells * CELL
	var w := width * CELL
	_box(Vector3(0, -0.15, -l * 0.5), Vector3(w, 0.3, l), "dark")
	for s: float in [-1.0, 1.0]:
		_box(Vector3(s * (w * 0.5 - 0.08), -0.13, -l * 0.5), Vector3(0.18, 0.36, l - 0.02), "trim", false)
		_box(Vector3(s * (w * 0.5 - 0.22), 0.03, -l * 0.5), Vector3(0.1, 0.03, l), "hazard", false)
	for i in range(cells * 8):
		_box(Vector3(0, 0.005, -0.25 - 0.5 * i), Vector3(w - 0.3, 0.03, 0.34), "grate", false)
	for c in range(cells + 1):
		_box(Vector3(0, -0.4, clampf(-c * CELL, -l + 0.15, -0.15)), Vector3(w - 0.04, 0.25, 0.2), "trim", false)
	if legs > 0:
		for c in range(0, cells + 1, 2):
			for s: float in [-1.0, 1.0]:
				_box(Vector3(s * (w * 0.5 - 0.2), -legs * 0.5 - 0.1, clampf(-c * CELL, -l + 0.2, -0.2)), Vector3(0.3, legs - 0.2, 0.3), "trim")
	var edges := _edges()
	for i in range(edges.size()):
		var r := _rail_line(i, edges[i])
		if r.size() == 2:
			_handrail(r[0], r[1])
