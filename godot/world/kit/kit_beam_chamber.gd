@tool
class_name KitBeamChamber
extends KitPiece
## The heart of the collider: two huge ring magnets facing each other across an 8 m gap, fed
## by the beam line on both sides, under a shaft of light. Put the boss in the gap: when his
## set piece starts, the particle runs the whole line and goes straight through him.
## The origin is the floor at the centre of the gap; the beam runs along X.

## Total length of the beam line in 4 m cells (centred).
@export_range(6, 20) var cells: int = 10:
	set(v):
		cells = v
		queue_rebuild()
## Height of the light shaft above the gap.
@export_range(6, 28, 1) var shaft_height: int = 16:
	set(v):
		shaft_height = v
		queue_rebuild()

const AXIS_Y := 3.6
const R := 3.5
const FACE_X := 4.0


## Where the beam leaves the left magnet (local).
func beam_origin() -> Vector3:
	return Vector3(-FACE_X, AXIS_Y, 0)


func _build() -> void:
	var along := Basis(Vector3(0, 0, 1), -PI * 0.5)  # cylinder Y axis -> X
	var half := cells * CELL * 0.5
	for s: float in [-1.0, 1.0]:
		var c := Vector3(s * (FACE_X + 2.0), AXIS_Y, 0)
		_ring(c, R, 2.5, 4.0, "white", along, 20, "dark")
		for k: float in [-1.4, 0.0, 1.4]:
			_ring(c + Vector3(k, 0, 0), R + 0.18, R - 0.1, 0.5, "trim", along, 20)
		# stepped face looking into the gap: copper coils round a bright throat
		_ring(c - Vector3(s * 1.2, 0, 0), 2.5, 1.9, 1.2, "rope", along, 20, "panel")
		_ring(c - Vector3(s * 0.8, 0, 0), 1.9, 1.2, 1.4, "blue", along, 20, "steel")
		_ring(c - Vector3(s * 0.3, 0, 0), 1.2, 0.7, 1.6, "steel", along, 16, "beam")
		_cyl(c + Vector3(s * 0.3, 0, 0), 0.7, 1.0, "beam", false, along, 12)
		_box(c + Vector3(0, 0, 0), Vector3(4.0, R * 1.7, R * 1.7), "")
		_box(Vector3(c.x, 0.5, 0), Vector3(4.6, 1.2, 5.2), "trim")
		for z: float in [-2.9, 2.9]:
			_box(Vector3(c.x, 1.6, z), Vector3(1.4, 3.2, 0.8), "steel")
		# beam line out to the walls
		var x := FACE_X + 4.0
		while x < half - 0.1:
			var l := minf(CELL, half - x)
			var m := Vector3(s * (x + l * 0.5), AXIS_Y, 0)
			_cyl(m, 1.3, l - 0.5, "blue", true, along, 14)
			_cyl(m + Vector3(s * (l * 0.5 - 0.2), 0, 0), 1.6, 0.5, "steel", false, along, 14)
			_box(Vector3(m.x, 1.1, 0), Vector3(0.9, 2.2, 1.6), "trim")
			_cyl(m + Vector3(0, 1.7, 0), 0.22, l, "rope", false, along, 8)
			x += CELL
		_light(Vector3(s * 2.4, AXIS_Y, 0), Color(0.45, 1.0, 0.85), 2.2, 10.0)
	# light shaft
	_cyl(Vector3(0, shaft_height * 0.5, 0), 3.6, shaft_height, "shaft", false, Basis.IDENTITY, 16)
	_cyl(Vector3(0, shaft_height * 0.5, 0), 2.2, shaft_height, "shaft", false, Basis.IDENTITY, 16)
	_light(Vector3(0, minf(shaft_height - 2.0, 9.0), 0), Color(0.6, 1.0, 0.95), 2.5, 18.0)
