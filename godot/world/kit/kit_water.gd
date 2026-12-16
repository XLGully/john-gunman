@tool
class_name KitWater
extends KitPiece
## A sheet of water. Fall in and you are fished out at the checkpoint, combo gone. Henchmen
## who fall in are out of the fight. The origin is the middle of the surface.

## Width in 4 m cells.
@export_range(1, 24) var width: int = 6:
	set(v):
		width = v
		queue_rebuild()
## Depth in 4 m cells.
@export_range(1, 24) var depth: int = 6:
	set(v):
		depth = v
		queue_rebuild()


func _build() -> void:
	var w := width * CELL
	var d := depth * CELL
	_quad(Vector3(-w * 0.5, 0, -d * 0.5), Vector3(w * 0.5, 0, -d * 0.5), Vector3(w * 0.5, 0, d * 0.5), Vector3(-w * 0.5, 0, d * 0.5), "water", Vector3.UP)
	for i in range(width * depth):  # faceted glints
		var p := Vector3((hash01(i, 1) - 0.5) * (w - 2.0), 0.03, (hash01(i, 2) - 0.5) * (d - 2.0))
		var l := 0.8 + hash01(i, 3) * 1.8
		_quad(p + Vector3(-l, 0, 0), p + Vector3(0, 0, -0.14), p + Vector3(l, 0, 0), p + Vector3(0, 0, 0.14), "foam", Vector3.UP)
