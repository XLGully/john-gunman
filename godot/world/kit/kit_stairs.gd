@tool
class_name KitStairs
extends KitPiece
## Straight staircase. One unit = 2 m of height over 4 m, so 2 units climb one storey (4 m).
## Both handrails are grind rails, and they run on into any rail they line up with.

## 1 unit = 2 m of height over 4 m of length.
@export_range(1, 20) var units: int = 2:
	set(v):
		units = v
		queue_rebuild()
## Goes down from the origin instead of up.
@export var down: bool = false:
	set(v):
		down = v
		queue_rebuild()
## Walls and a ceiling round it, 8 m wide, so it joins tunnels. Off = open 4 m metal stairs.
@export var enclosed: bool = false:
	set(v):
		enclosed = v
		queue_rebuild()
@export var rails: bool = true:
	set(v):
		rails = v
		queue_rebuild()


func far_end() -> Vector3:
	return Vector3(0, units * (-2.0 if down else 2.0), -units * 4.0)


func get_snaps() -> Array[Dictionary]:
	var k := "tunnel" if enclosed else "deck"
	return [snap(Vector3.ZERO, Vector3.BACK, k), snap(far_end(), Vector3.FORWARD, k)]


func rail_x() -> float:
	return 3.2 if enclosed else 1.9


func get_rails() -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	if rails:
		for s: float in [-1.0, 1.0]:
			var o := Vector3(s * rail_x(), RAIL_H, 0)
			out.append(PackedVector3Array([o, o + far_end()]))
	return out


## Sloped slab from x0..x1 and y0..y1 above the stair line, over the whole flight.
func _slab(x0: float, x1: float, y0: float, y1: float, mat: String, solid: bool) -> void:
	var t := far_end()
	_hull([Vector3(x0, y0, 0), Vector3(x1, y0, 0), Vector3(x1, t.y + y0, t.z), Vector3(x0, t.y + y0, t.z),
		Vector3(x0, y1, 0), Vector3(x1, y1, 0), Vector3(x1, t.y + y1, t.z), Vector3(x0, t.y + y1, t.z)], mat, solid)


func _wall_slab(s: float, x: float, x1: float, y0: float, y1: float, mat: String, solid: bool) -> void:
	_slab(minf(s * x, s * x1), maxf(s * x, s * x1), y0, y1, mat, solid)


func _build() -> void:
	var hw := 4.0 if enclosed else 2.0
	var t := far_end()
	var tread := hw * 2.0 if enclosed else 3.74  # inside the kick plates
	_slab(-hw, hw, -0.5, 0.0, "", true)  # smooth ramp to walk on, steps to look at
	_slab(-tread * 0.5, tread * 0.5, -0.45, -0.25, "floor" if enclosed else "dark", false)
	var n := units * 8
	var rise := t.y / n
	for i in range(n):
		var y := rise * (i + 0.5)
		_box(Vector3(0, y - 0.1, -0.5 * i - 0.25), Vector3(tread, 0.25, 0.5), "floor" if enclosed else "grate", false)
		_box(Vector3(0, y + 0.03, -0.5 * i - (0.46 if down else 0.04)), Vector3(tread, 0.02, 0.08),
			"hazard" if i % 4 == 0 else "steel", false)
	if enclosed:
		for s: float in [-1.0, 1.0]:
			_wall_slab(s, 4.0, 4.5, -0.5, 5.0, "wall", true)
			if look == KitTheme.Look.CAVE:
				_rock(Vector3(s * 4, 0, 0), t, Vector3(0, 5, 0), Vector3(-s, 0, 0), "wall")
			else:
				_wall_slab(s, 3.93, 4.0, 0.0, 0.3, "hazard", false)
				_wall_slab(s, 3.93, 4.0, 3.0, 3.12, "glow", false)
				_wall_slab(s, 3.9, 4.0, 1.2, 2.6, "panel", false)
		_slab(-4.5, 4.5, 5.0, 5.5, "ceiling", true)
		for u in range(units):
			var mid := t * ((u + 0.5) / units)
			_box(mid + Vector3(0, 4.7, 0), Vector3(8, 0.5, 0.4), "trim", false)
			if u % 2 == 0:
				_lamp(mid + Vector3(0, 4.4, 0), 1.6, 13.0)
		for i in range(2):
			if state(i) == FREE:
				KitTunnel.end_wall(self, Vector3(0, 0, -0.2) if i == 0 else t + Vector3(0, 0, 0.2))
	else:
		for s: float in [-1.0, 1.0]:
			# solid kick plate: nobody (and no path) tries to step on from the side
			_wall_slab(s, 1.88, 2.0, -0.45, 0.5, "trim", true)
	if rails:
		for s: float in [-1.0, 1.0]:
			var o := Vector3(s * rail_x(), 0, 0)
			_handrail(o, o + t)
