class_name GrindRail
extends Node3D
## A grindable rail: a polyline in world space (points = the rail top). Built by
## LevelBuilder._rail(). Players snap on with SPACE (see Traversal).

var points: PackedVector3Array = PackedVector3Array()
var _cum: PackedFloat32Array = PackedFloat32Array()
var draw_geometry := true


func setup(pts: PackedVector3Array) -> void:
	points = pts
	_cum.resize(points.size())
	_cum[0] = 0.0
	for i in range(1, points.size()):
		_cum[i] = _cum[i - 1] + points[i].distance_to(points[i - 1])


func _ready() -> void:
	add_to_group("grind_rails")
	if not draw_geometry:
		return
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.95, 0.8, 0.15)
	steel.metallic = 0.8
	steel.roughness = 0.3
	steel.emission_enabled = true
	steel.emission = Color(0.6, 0.45, 0.05)
	steel.emission_energy_multiplier = 0.4
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.05
		cm.height = a.distance_to(b)
		cm.radial_segments = 8
		mi.mesh = cm
		mi.material_override = steel
		add_child(mi)
		mi.global_position = (a + b) * 0.5
		var up := (b - a).normalized()
		var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		mi.global_basis = Basis(side, up, side.cross(up))
	# posts down to the floor every few metres
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.25, 0.25, 0.28)
	var d := 0.0
	while d <= length():
		var p := point_at(d)
		var post := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.03
		pm.bottom_radius = 0.03
		pm.height = maxf(p.y - _floor_y(p), 0.05)
		post.mesh = pm
		post.material_override = post_mat
		add_child(post)
		post.global_position = Vector3(p.x, p.y - pm.height * 0.5, p.z)
		d += 3.0


func _floor_y(p: Vector3) -> float:
	return p.y - 0.8  # posts are decoration: a fixed drop reads fine on handrails


func length() -> float:
	return _cum[_cum.size() - 1] if _cum.size() > 0 else 0.0


func point_at(s: float) -> Vector3:
	s = clampf(s, 0.0, length())
	for i in range(1, points.size()):
		if s <= _cum[i]:
			var seg := _cum[i] - _cum[i - 1]
			var k := (s - _cum[i - 1]) / maxf(seg, 0.0001)
			return points[i - 1].lerp(points[i], k)
	return points[points.size() - 1]


func tangent_at(s: float) -> Vector3:
	for i in range(1, points.size()):
		if s <= _cum[i]:
			return (points[i] - points[i - 1]).normalized()
	return (points[points.size() - 1] - points[points.size() - 2]).normalized()


func closest_s(p: Vector3) -> float:
	var best := INF
	var best_s := 0.0
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var ab := b - a
		var k := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d := (a + ab * k).distance_squared_to(p)
		if d < best:
			best = d
			best_s = _cum[i - 1] + ab.length() * k
	return best_s
