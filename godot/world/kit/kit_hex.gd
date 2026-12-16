@tool
class_name KitHexHall
extends KitPiece
## Big six-sided hallway: angled dark panels, bright ribs, a lit grated walkway, side vents
## and drifting haze. Joins other hex halls seamlessly; anything else gets a bulkhead.

## Length in 4 m cells.
@export_range(2, 24) var cells: int = 4:
	set(v):
		cells = v
		queue_rebuild()

const HALF_FLOOR := 2.8
const HALF_MID := 4.6
const MID_Y := 3.0
const HALF_TOP := 2.4
const TOP_Y := 6.2

static var _haze_cache: StandardMaterial3D


func get_snaps() -> Array[Dictionary]:
	return [snap(Vector3.ZERO, Vector3.BACK, "hex"), snap(Vector3(0, 0, -cells * CELL), Vector3.FORWARD, "hex")]


func _build() -> void:
	var l := cells * CELL
	_box(Vector3(0, -0.25, -l * 0.5), Vector3(HALF_FLOOR * 2.0, 0.5, l), "dark")
	_box(Vector3(0, TOP_Y + 0.25, -l * 0.5), Vector3(HALF_TOP * 2.0 + 1.0, 0.5, l), "ceiling")
	for s: float in [-1.0, 1.0]:
		_panel(s, Vector2(HALF_FLOOR, 0), Vector2(HALF_MID, MID_Y), 0.0, -l, 0.4, "panel", true)
		_panel(s, Vector2(HALF_MID, MID_Y), Vector2(HALF_TOP, TOP_Y), 0.0, -l, 0.4, "wall", true)
		_box(Vector3(s * 2.45, 0.05, -l * 0.5), Vector3(0.3, 0.1, l), "steel", false)
	# the walkway: light from below through a grid of bars
	_box(Vector3(0, 0.01, -l * 0.5), Vector3(4.5, 0.02, l), "ember", false)
	for i in range(cells * 10):
		_box(Vector3(0, 0.04, -0.2 - 0.4 * i), Vector3(4.6, 0.06, 0.25), "rubber", false)
	for x: float in [-1.5, -0.75, 0.0, 0.75, 1.5]:
		_box(Vector3(x, 0.05, -l * 0.5), Vector3(0.2, 0.07, l), "rubber", false)
	for c in range(cells):
		var zc := -CELL * c - 2.0
		for s: float in [-1.0, 1.0]:
			_rib(s, zc - 1.6, 0.35)
			_rib(s, zc - 1.0, 0.12)
			if c % 2 == 0:  # vent grille leaning with the lower wall
				var dir := Vector3(s * (HALF_MID - HALF_FLOOR), MID_Y, 0).normalized()
				var nrm := Vector3(-s * MID_Y, HALF_MID - HALF_FLOOR, 0).normalized()
				var b := Basis(nrm.cross(dir), dir, nrm)
				var at := Vector3(s * (HALF_FLOOR + HALF_MID) * 0.5, MID_Y * 0.5, zc + 0.5) + nrm * 0.04
				_box(at, Vector3(1.7, 1.9, 0.06), "dark", false, b)
				for k in range(6):
					_box(at + dir * (-0.75 + k * 0.3) + nrm * 0.05, Vector3(1.6, 0.07, 0.06), "steel", false, b)
			else:  # warning lamp
				_box(Vector3(s * (HALF_MID - 0.3), MID_Y, zc - 1.75), Vector3(0.35, 0.5, 0.5), "trim", false)
				_box(Vector3(s * (HALF_MID - 0.5), MID_Y, zc - 1.75), Vector3(0.12, 0.25, 0.25), "alert", false)
		_box(Vector3(0, TOP_Y - 0.1, zc - 1.75), Vector3(HALF_TOP * 2.0, 0.2, 0.35), "glow" if c % 2 == 0 else "steel", false)
		if c % 2 == 0:
			_light(Vector3(0, 0.8, zc), Color(1.0, 0.45, 0.18), 1.2, 6.5)
			_light(Vector3(0, TOP_Y - 0.9, zc - 1.6), Color(0.65, 0.75, 1.0), 1.4, 12.0)
		_haze(Vector3((hash01(c, 1) - 0.5) * 4.0, 2.6 + hash01(c, 2) * 2.4, zc), 4.0 + hash01(c, 3) * 2.0)
	for i in range(2):
		var zb := -0.25 if i == 0 else 0.25 - l
		var inward := -1.0 if i == 0 else 1.0
		match state(i):
			FREE:  # a closed end is a wall of light
				_box(Vector3(0, 3, zb), Vector3(10, 7, 0.4), "wall")
				_cyl(Vector3(0, 3.0, zb + inward * 0.25), 2.1, 0.1, "glow", false, Basis(Vector3.RIGHT, PI * 0.5), 6)
				_light(Vector3(0, 3, zb + inward * 1.5), Color(0.9, 0.95, 1.0), 2.0, 12.0)
			JOINED_OTHER_KIND:
				_bulkhead(zb)


## Wall slab between two profile points (x, y), running z0..z1.
func _panel(s: float, a: Vector2, b: Vector2, z0: float, z1: float, thick: float, mat: String, solid: bool) -> void:
	var n := Vector2(-(b - a).y, (b - a).x).normalized()
	if n.x < 0.0:
		n = -n
	var c := a + n * thick
	var d := b + n * thick
	_hull([Vector3(s * a.x, a.y, z0), Vector3(s * b.x, b.y, z0), Vector3(s * d.x, d.y, z0), Vector3(s * c.x, c.y, z0),
		Vector3(s * a.x, a.y, z1), Vector3(s * b.x, b.y, z1), Vector3(s * d.x, d.y, z1), Vector3(s * c.x, c.y, z1)], mat, solid)


func _rib(s: float, z: float, w: float) -> void:
	_panel(s, Vector2(HALF_FLOOR - 0.15, 0), Vector2(HALF_MID - 0.18, MID_Y), z, z - w, 0.16, "steel", false)
	_panel(s, Vector2(HALF_MID - 0.18, MID_Y), Vector2(HALF_TOP - 0.15, TOP_Y), z, z - w, 0.16, "steel", false)


## Frame that steps from the hex down to a normal 8 x 5 m opening.
func _bulkhead(z: float) -> void:
	var prof: Array[Vector2] = [Vector2(2.8, -0.5), Vector2(2.8, 0), Vector2(4, 2), Vector2(4, 3.8), Vector2(3.14, 5)]
	for s: float in [-1.0, 1.0]:
		for i in range(prof.size() - 1):
			var a := prof[i]
			var b := prof[i + 1]
			_hull([Vector3(s * a.x, a.y, z - 0.25), Vector3(s * 5.4, a.y, z - 0.25), Vector3(s * 5.4, a.y, z + 0.25), Vector3(s * a.x, a.y, z + 0.25),
				Vector3(s * b.x, b.y, z - 0.25), Vector3(s * 5.4, b.y, z - 0.25), Vector3(s * 5.4, b.y, z + 0.25), Vector3(s * b.x, b.y, z + 0.25)], "trim")
	_box(Vector3(0, 5.9, z), Vector3(10.8, 1.8, 0.5), "trim")


func _haze(at: Vector3, size: float) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size * 0.6)
	mi.mesh = q
	mi.material_override = _haze_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gen.add_child(mi)
	mi.position = at


static func _haze_mat() -> StandardMaterial3D:
	if _haze_cache == null:
		var g := Gradient.new()
		g.set_color(0, Color(0.75, 0.82, 1.0, 0.12))
		g.set_color(1, Color(0.75, 0.82, 1.0, 0.0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.95, 0.5)
		var m := StandardMaterial3D.new()
		m.albedo_texture = t
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = 1.0
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		m.distance_fade_min_distance = 1.0
		m.distance_fade_max_distance = 5.0
		_haze_cache = m
	return _haze_cache
