@tool
class_name KitJunction
extends KitPiece
## 8 x 8 m corner, T or crossroads. Tick the exits you want; unused ones seal themselves.

@export var exit_ahead: bool = true:
	set(v):
		exit_ahead = v
		queue_rebuild()
@export var exit_left: bool = true:
	set(v):
		exit_left = v
		queue_rebuild()
@export var exit_right: bool = true:
	set(v):
		exit_right = v
		queue_rebuild()


func get_snaps() -> Array[Dictionary]:
	var out: Array[Dictionary] = [snap(Vector3.ZERO, Vector3.BACK, "tunnel")]
	if exit_ahead:
		out.append(snap(Vector3(0, 0, -8), Vector3.FORWARD, "tunnel"))
	if exit_left:
		out.append(snap(Vector3(-4, 0, -4), Vector3.LEFT, "tunnel"))
	if exit_right:
		out.append(snap(Vector3(4, 0, -4), Vector3.RIGHT, "tunnel"))
	return out


func _build() -> void:
	_box(Vector3(0, -0.25, -4), Vector3(8, 0.5, 8), "floor")
	_box(Vector3(0, 5.25, -4), Vector3(8, 0.5, 8), "ceiling")
	var open: Array[Vector3] = []
	var snaps := get_snaps()
	for i in range(snaps.size()):
		if state(i) != FREE:
			open.append((snaps[i]["xf"] as Transform3D).origin)
	for side: Array in [[Vector3.ZERO, 0.0], [Vector3(0, 0, -8), 0.0], [Vector3(-4, 0, -4), PI * 0.5], [Vector3(4, 0, -4), PI * 0.5]]:
		var at: Vector3 = side[0]
		if open.has(at):
			continue
		var b := Basis(Vector3.UP, side[1])
		var out := (at - Vector3(0, 0, -4)).normalized()
		var across := b * Vector3.RIGHT
		_box(at + out * 0.25 + Vector3(0, 2.25, 0), Vector3(8, 5.5, 0.5), "wall", true, b)
		if look == KitTheme.Look.CAVE:
			_rock(at - across * 4.0, across * 8.0, Vector3(0, 5, 0), -out, "wall")
		else:
			for k: float in [-2.0, 2.0]:
				_box(at - out * 0.05 + across * k + Vector3(0, 2.1, 0), Vector3(3.2, 2.8, 0.1), "panel", false, b)
			_box(at - out * 0.04 + Vector3(0, 0.15, 0), Vector3(8, 0.3, 0.08), "hazard", false, b)
	if look == KitTheme.Look.CAVE:
		_rock(Vector3(-4, 5, 0), Vector3(8, 0, 0), Vector3(0, 0, -8), Vector3.DOWN, "ceiling", 0.6)
	_lamp(Vector3(0, 4.85, -4), 1.8, 14.0, Vector3(1.6, 0.1, 1.6))
