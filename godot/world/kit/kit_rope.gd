@tool
class_name KitRope
extends KitPiece
## Swing ropes. With `gap` on it is an 8 m hole between two gantries with a rope at each
## side, so you can cross both ways. Off: a single rope to hang anywhere over the floor.

@export var gap: bool = false:
	set(v):
		gap = v
		queue_rebuild()
## Length of the hole in 4 m cells. Long gaps want a high hook.
@export_range(2, 5) var gap_cells: int = 2:
	set(v):
		gap_cells = v
		queue_rebuild()
## Height of the hook above the floor you grab it from.
@export_range(5.0, 24.0, 0.5) var hook_height: float = 9.0:
	set(v):
		hook_height = v
		queue_rebuild()
## How far the hook's support runs on up to the ceiling.
@export_range(0.0, 20.0, 0.5) var hanger: float = 3.0:
	set(v):
		hanger = v
		queue_rebuild()

const HAND_H := 1.7  ## the free end hangs this high above the floor
const EDGE := 1.1    ## ropes hang this far out from each edge


func gap_m() -> float:
	return gap_cells * CELL


func get_snaps() -> Array[Dictionary]:
	if not gap:
		return []
	return [snap(Vector3.ZERO, Vector3.BACK, "deck"), snap(Vector3(0, 0, -gap_m()), Vector3.FORWARD, "deck")]


func get_ropes() -> Array[Dictionary]:
	var l := hook_height - HAND_H
	if gap:
		return [{"anchor": Vector3(-0.9, hook_height, -EDGE), "length": l}, {"anchor": Vector3(0.9, hook_height, -gap_m() + EDGE), "length": l}]
	return [{"anchor": Vector3(0, hook_height, 0), "length": l}]


func _build() -> void:
	for r in get_ropes():
		var a: Vector3 = r["anchor"]
		_box(a + Vector3.UP * 0.2, Vector3(0.5, 0.4, 0.5), "hazard", false)
		if hanger > 0.0:
			_box(a + Vector3.UP * (0.4 + hanger * 0.5), Vector3(0.12, hanger, 0.12), "steel", false)
		if previewing():  # the game hangs a real rope here
			var l: float = r["length"]
			_cyl(a + Vector3.DOWN * l * 0.5, 0.05, l, "rope", false, Basis.IDENTITY, 6)
			_cyl(a + Vector3.DOWN * l, 0.14, 0.28, "rope", false, Basis.IDENTITY, 6)
	if gap:
		_box(Vector3(0, hook_height + 0.45, -gap_m() * 0.5), Vector3(2.4, 0.3, gap_m()), "trim", false)
