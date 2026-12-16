@tool
class_name KitIsland
extends KitPiece
## Painted platform on a fat pillar, for standing in water or over a pit. The origin is the
## middle of its top. Gantries and rope gaps can butt up against it on the 4 m grid.

enum Paint { GREEN, PINK, WHITE, BLUE, ORANGE }
const PAINTS := ["paint_green", "paint_pink", "paint_white", "paint_blue", "paint_orange"]

## Width in 4 m cells.
@export_range(1, 8) var width: int = 2:
	set(v):
		width = v
		queue_rebuild()
## Depth in 4 m cells.
@export_range(1, 8) var depth: int = 2:
	set(v):
		depth = v
		queue_rebuild()
@export var paint: Paint = Paint.GREEN:
	set(v):
		paint = v
		queue_rebuild()
## How far the pillar goes down in metres.
@export_range(1, 24, 1) var drop: int = 4:
	set(v):
		drop = v
		queue_rebuild()


func _build() -> void:
	var w := width * CELL
	var d := depth * CELL
	var key: String = PAINTS[paint]
	_box(Vector3(0, -0.3, 0), Vector3(w, 0.6, d), key)
	_box(Vector3(0, -0.12, 0), Vector3(w + 0.1, 0.16, d + 0.1), "white", false)
	# checkerboard top so you can judge your speed over it
	for i in range(width * 2):
		for j in range(depth * 2):
			if (i + j) % 2 == 0:
				_box(Vector3(-w * 0.5 + 1.0 + i * 2.0, 0.005, -d * 0.5 + 1.0 + j * 2.0), Vector3(1.9, 0.02, 1.9), "white", false)
	var a := Vector2(w * 0.42, d * 0.42)
	var b := Vector2(w * 0.3, d * 0.3)
	_hull([Vector3(-b.x, -drop, -b.y), Vector3(b.x, -drop, -b.y), Vector3(b.x, -drop, b.y), Vector3(-b.x, -drop, b.y),
		Vector3(-a.x, -0.6, -a.y), Vector3(a.x, -0.6, -a.y), Vector3(a.x, -0.6, a.y), Vector3(-a.x, -0.6, a.y)], key)
