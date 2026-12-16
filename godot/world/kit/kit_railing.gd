@tool
class_name KitRailing
extends KitPiece
## A free-standing grind rail. Line two up end to end and they grind as one.

@export_range(1, 16) var cells: int = 2:
	set(v):
		cells = v
		queue_rebuild()
## Height change from start to end in metres (for ramps and stairs).
@export_range(-24, 24, 1) var rise: int = 0:
	set(v):
		rise = v
		queue_rebuild()


func get_rails() -> Array[PackedVector3Array]:
	return [PackedVector3Array([Vector3(0, RAIL_H, 0), Vector3(0, RAIL_H + rise, -cells * CELL)])]


func _build() -> void:
	_handrail(Vector3.ZERO, Vector3(0, rise, -cells * CELL))
