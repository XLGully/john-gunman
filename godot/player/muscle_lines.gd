class_name MuscleLines
extends RefCounted
## Finds the grooves between the hero's muscles so the Pure Aura shield can light them up.
##
## The body is flat-shaded facets. with_grooves() returns the same mesh plus a CUSTOM0
## channel: for each corner, how far it is (m) from each of its triangle's three edges that
## is a groove (two facets folding inward by more than GROOVE_DEG) - or FAR if that edge is
## not one. Interpolated, that is the distance to the nearest groove at any pixel.
## Built once per mesh and shared by every player.

const GROOVE_DEG := 14.0
const RIDGE_DEG := 52.0  ## very sharp outward folds (jaw, knuckles, boots) count too
const FAR := 1.0

static var _cache: Dictionary = {}


static func with_grooves(mesh: Mesh) -> ArrayMesh:
	if _cache.has(mesh):
		return _cache[mesh]
	var out := ArrayMesh.new()
	for s in range(mesh.get_surface_count()):
		var a := mesh.surface_get_arrays(s)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if idx.is_empty():
			for i in range(v.size()):
				idx.append(i)
		var tris := idx.size() / 3
		var normals := PackedVector3Array()
		var centres := PackedVector3Array()
		var edges: Dictionary = {}  # edge key -> [triangle, triangle]
		for t in range(tris):
			var p0 := v[idx[t * 3]]
			var p1 := v[idx[t * 3 + 1]]
			var p2 := v[idx[t * 3 + 2]]
			normals.append((p2 - p0).cross(p1 - p0).normalized())  # clockwise = front in Godot
			centres.append((p0 + p1 + p2) / 3.0)
			for e: Array in [[p1, p2], [p2, p0], [p0, p1]]:
				var k := _key(e[0], e[1])
				if not edges.has(k):
					edges[k] = []
				(edges[k] as Array).append(t)
		var custom := PackedFloat32Array()
		custom.resize(v.size() * 3)
		custom.fill(FAR)
		for t in range(tris):
			var p: Array[Vector3] = [v[idx[t * 3]], v[idx[t * 3 + 1]], v[idx[t * 3 + 2]]]
			for e in range(3):  # edge e is opposite corner e
				var b := p[(e + 1) % 3]
				var c := p[(e + 2) % 3]
				var pair: Array = edges[_key(b, c)]
				if pair.size() != 2:
					continue
				var o: int = pair[1] if pair[0] == t else pair[0]
				var fold := rad_to_deg(normals[t].angle_to(normals[o]))
				var inward := normals[t].dot(centres[o] - centres[t]) > 0.0
				if fold < (GROOVE_DEG if inward else RIDGE_DEG):
					continue
				var h := (p[e] - b).cross(c - b).length() / maxf(b.distance_to(c), 0.0001)
				for k in range(3):
					custom[idx[t * 3 + k] * 3 + e] = h if k == e else 0.0
		a[Mesh.ARRAY_CUSTOM0] = custom
		var flags: int = (mesh as ArrayMesh).surface_get_format(s)
		flags &= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		flags |= Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
		out.surface_set_material(s, mesh.surface_get_material(s))
	_cache[mesh] = out
	return out


static func _key(a: Vector3, b: Vector3) -> Array:
	var x := Vector3i((a * 2000.0).round())
	var y := Vector3i((b * 2000.0).round())
	return [x, y] if x < y else [y, x]
