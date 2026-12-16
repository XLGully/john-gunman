@tool
class_name KitDome
extends KitPiece
## The big wooden globe by the CERN entrance: a 24 m round hall with a ribbed timber dome.
## Doorways front and back.

const R := 12.0
const WALL_H := 6.0
const TOP := 15.0
const SEGS := 24


func get_snaps() -> Array[Dictionary]:
	return [snap(Vector3.ZERO, Vector3.BACK, "tunnel"), snap(Vector3(0, 0, -R * 2.0), Vector3.FORWARD, "tunnel")]


func _p(a: float, r: float, y: float) -> Vector3:
	return Vector3(sin(a) * r, y, cos(a) * r - R)


func _build() -> void:
	_cyl(Vector3(0, -0.26, -R), R + 2.5, 0.5, "floor", false, Basis.IDENTITY, SEGS)
	_box(Vector3(0, -0.25, -R), Vector3(R * 2.0, 0.5, R * 2.0), "floor")
	for i in range(SEGS):
		var a := TAU * i / SEGS
		var half := PI / SEGS
		var off := absf(wrapf(a, -PI, PI))
		var doorway := off < 0.3 or off > PI - 0.3
		var y0 := 5.02 if doorway else -0.5
		_hull([_p(a - half, R, y0), _p(a + half, R, y0), _p(a + half, R + 0.6, y0), _p(a - half, R + 0.6, y0),
			_p(a - half, R, WALL_H), _p(a + half, R, WALL_H), _p(a + half, R + 0.6, WALL_H), _p(a - half, R + 0.6, WALL_H)], "wood")
		if not doorway:
			_box(_p(a, R - 0.1, 2.6), Vector3(2.2, 2.2, 0.12), "panel", false, Basis(Vector3.UP, a))
			_box(_p(a, R - 0.1, 4.2), Vector3(2.6, 0.12, 0.14), "glow", false, Basis(Vector3.UP, a))
		# slatted dome, seen from inside and out
		for k in range(6):
			var t0 := float(k) / 6.0
			var t1 := float(k + 1) / 6.0
			var r0 := R * cos(t0 * PI * 0.5)
			var r1 := R * cos(t1 * PI * 0.5)
			var yy0 := WALL_H + (TOP - WALL_H) * sin(t0 * PI * 0.5)
			var yy1 := WALL_H + (TOP - WALL_H) * sin(t1 * PI * 0.5)
			var shade := 0.75 + 0.25 * float((i + k) % 2)
			var inward := (Vector3(0, WALL_H, -R) - _p(a, r0, yy0)).normalized()
			var q := [_p(a - half, r0, yy0), _p(a + half, r0, yy0), _p(a + half, r1, yy1), _p(a - half, r1, yy1)]
			_quad(q[0], q[1], q[2], q[3], "wood", inward, Color(shade, shade, shade))
			_quad(q[0] - inward * 0.3, q[1] - inward * 0.3, q[2] - inward * 0.3, q[3] - inward * 0.3, "wood", -inward, Color(shade, shade, shade))
	_cyl(Vector3(0, TOP + 0.4, -R), R, 0.4, "", true)
	for z: float in [0.0, -R * 2.0]:  # square off the doorways where the wall curves away
		var dir := -1.0 if z == 0.0 else 1.0
		for s: float in [-1.0, 1.0]:
			_box(Vector3(s * 4.5, 2.25, z + dir * 0.7), Vector3(1.0, 5.5, 1.4), "trim")
		_box(Vector3(0, 5.5, z + dir * 0.7), Vector3(10.0, 0.96, 1.4), "trim")
		if state(0 if z == 0.0 else 1) == FREE:
			KitTunnel.end_wall(self, Vector3(0, 0, z + dir * 0.2))
	# exhibit: a hanging ring with a glowing core
	_ring(Vector3(0, 8.5, -R), 4.2, 3.6, 0.7, "blue", Basis(Vector3.RIGHT, 0.35), 20, "steel")
	_ring(Vector3(0, 8.5, -R), 3.1, 2.8, 0.4, "glow", Basis(Vector3.RIGHT, 0.35), 20)
	_cyl(Vector3(0, 12.5, -R), 0.08, 6.0, "steel")
	_light(Vector3(0, 8.0, -R), Color(1.0, 0.85, 0.6), 3.0, 20.0)
	for i in range(4):
		_light(_p(PI * 0.25 + i * PI * 0.5, R - 2.5, 3.5), Color(1.0, 0.7, 0.4), 1.0, 9.0)


# _cyl with mat "" = collider only (roof cap).
func _cyl(center: Vector3, r: float, h: float, mat: String, solid: bool = false, b: Basis = Basis.IDENTITY,
		segs: int = 10, r_top: float = -1.0) -> void:
	if mat != "":
		super._cyl(center, r, h, mat, solid, b, segs, r_top)
	else:
		_box(center, Vector3(r * 2.0, h, r * 2.0), "")
