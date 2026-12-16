@tool
class_name KitPiece
extends MeshInstance3D
## Base of every level-kit piece. A piece builds its own low-poly mesh, colliders and
## lights from a few exported settings, in the editor and in the game, so scenes stay tiny.
##
## Grid: 4 m. Connecting pieces start at their origin and run along -Z.
## Snaps: get_snaps() lists the openings as {xf, kind}. xf.origin is the middle of the
## opening at floor level and xf's -Z points outward. KitSnap matches them up, and
## `snap_state` says what each one is joined to, so unused openings seal themselves.
##
## Your own piece: make a scene with a KitPiece root, add any meshes and colliders, and add
## a Marker3D named "Snap..." at each opening, its -Z pointing out of the piece.

const CELL := 4.0
const TUNNEL_W := 8.0
const TUNNEL_H := 5.0
const RAIL_H := 0.9
const LAYER_GUARD := 256  ## handrail collision (layer 9): stops players only
enum { FREE, JOINED, JOINED_OTHER_KIND }

@export var look: KitTheme.Look = KitTheme.Look.FACILITY:
	set(v):
		look = v
		queue_rebuild()

## KitLevel sets this while it loads a level, so pieces build once, after snapping.
static var hold_builds := false
## Draw the parts the game brings to life (ropes, lasers, markers). Editor and thumbnails.
static var force_previews := false
## Editor only: draw ceilings. Off by default so you can see into rooms from above.
static var editor_ceilings := false

var snap_state := PackedInt32Array()
var _gen: Node3D
var _body: StaticBody3D
var _guard: StaticBody3D
var _verts: Dictionary = {}
var _queued := false


func _ready() -> void:
	if not hold_builds:
		rebuild()


func _validate_property(property: Dictionary) -> void:
	if property["name"] == "mesh":  # generated: never saved into the scene
		property["usage"] = PROPERTY_USAGE_NONE


static func previewing() -> bool:
	return Engine.is_editor_hint() or force_previews


func queue_rebuild() -> void:
	if not is_inside_tree() or _queued or hold_builds:
		return
	_queued = true
	_run_queued.call_deferred()


func _run_queued() -> void:
	_queued = false
	if is_inside_tree():
		rebuild()


var _post_positions: Dictionary = {}


func rebuild() -> void:
	_post_positions.clear()
	if _gen != null:
		remove_child(_gen)
		_gen.free()
	_gen = Node3D.new()
	_gen.name = "Generated"
	add_child(_gen, false, Node.INTERNAL_MODE_BACK if Engine.is_editor_hint() else Node.INTERNAL_MODE_DISABLED)
	_body = null
	_guard = null
	_verts = {}
	_build()
	_commit()
	if Engine.is_editor_hint():
		update_gizmos()


# ------------------------------------------------------------------ for subclasses
func _build() -> void:
	pass


## Every opening of this piece: {"xf": Transform3D, "kind": "tunnel" | "hex" | "deck"}.
func get_snaps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in get_children():
		var m := c as Marker3D
		if m != null and str(m.name).begins_with("Snap"):
			out.append({"xf": m.transform, "kind": "tunnel"})
	return out


## Grindable handrails (local points, top of the rail). Rails that meet end to end are
## welded into one long rail when the level loads.
func get_rails() -> Array[PackedVector3Array]:
	return []


## Swing ropes: {"anchor": Vector3 (local), "length": float}.
func get_ropes() -> Array[Dictionary]:
	return []


## Box (local) the enemies can walk in. Override when scenery reaches far outside it.
func nav_bounds() -> AABB:
	return mesh.get_aabb() if mesh != null else AABB()


func state(i: int) -> int:
	return snap_state[i] if i < snap_state.size() else FREE


static func snap(pos: Vector3, outward: Vector3, kind: String) -> Dictionary:
	return {"xf": Transform3D(Basis.looking_at(outward, Vector3.UP), pos), "kind": kind}


## Stable pseudo-random 0..1 from integers (rocks, variation).
static func hash01(a: int, b: int, c: int = 0) -> float:
	return float(absi(hash(Vector3i(a, b, c))) % 10007) / 10007.0


# ------------------------------------------------------------------ geometry helpers
func _tri(a: Vector3, b: Vector3, c: Vector3, mat: String, hint: Vector3, tint: Color = Color.WHITE) -> void:
	var n := (a - c).cross(a - b)
	if n.length_squared() < 0.0000001:
		return
	n = n.normalized()
	if n.dot(hint) < 0.0:
		var t := b
		b = c
		c = t
		n = -n
	if not _verts.has(mat):
		_verts[mat] = [[], [], []]
	var s: Array = _verts[mat]
	(s[0] as Array).append_array([a, b, c])
	(s[1] as Array).append_array([n, n, n])
	(s[2] as Array).append_array([tint, tint, tint])


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, mat: String, hint: Vector3, tint: Color = Color.WHITE) -> void:
	_tri(a, b, c, mat, hint, tint)
	_tri(a, c, d, mat, hint, tint)


## Solid from 4 bottom + 4 top points (same order round). The workhorse of the kit.
func _hull(p: Array, mat: String, solid: bool = true) -> void:
	if mat != "":
		var mid := Vector3.ZERO
		for v: Vector3 in p:
			mid += v
		mid /= float(p.size())
		for f: Array in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
			var a: Vector3 = p[f[0]]
			var b: Vector3 = p[f[1]]
			var c: Vector3 = p[f[2]]
			var d: Vector3 = p[f[3]]
			_quad(a, b, c, d, mat, (a + b + c + d) * 0.25 - mid)
	if solid:
		var cs := ConvexPolygonShape3D.new()
		cs.points = PackedVector3Array(p)
		_shape(cs, Transform3D.IDENTITY)


## mat "" = collider only.
func _box(center: Vector3, size: Vector3, mat: String, solid: bool = true, b: Basis = Basis.IDENTITY) -> void:
	if mat != "":
		var h := size * 0.5
		var p: Array = []
		for y: float in [-h.y, h.y]:
			for q: Vector2 in [Vector2(-h.x, -h.z), Vector2(h.x, -h.z), Vector2(h.x, h.z), Vector2(-h.x, h.z)]:
				p.append(center + b * Vector3(q.x, y, q.y))
		_hull(p, mat, false)
	if solid:
		var bs := BoxShape3D.new()
		bs.size = size
		_shape(bs, Transform3D(b, center))


## Cylinder along the basis Y axis. r_top lets it taper into a cone.
func _cyl(center: Vector3, r: float, h: float, mat: String, solid: bool = false, b: Basis = Basis.IDENTITY,
		segs: int = 10, r_top: float = -1.0) -> void:
	var rt := r if r_top < 0.0 else r_top
	var up := b.y * h * 0.5
	for i in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var d0 := b * Vector3(cos(a0), 0, sin(a0))
		var d1 := b * Vector3(cos(a1), 0, sin(a1))
		_quad(center - up + d0 * r, center - up + d1 * r, center + up + d1 * rt, center + up + d0 * rt, mat, d0 + d1)
		_tri(center - up, center - up + d0 * r, center - up + d1 * r, mat, -up)
		if rt > 0.0:
			_tri(center + up, center + up + d0 * rt, center + up + d1 * rt, mat, up)
	if solid:
		var cs := CylinderShape3D.new()
		cs.radius = maxf(r, rt)
		cs.height = h
		_shape(cs, Transform3D(b, center))


## Hollow ring along the basis Y axis: outer radius r, inner ri, depth h.
func _ring(center: Vector3, r: float, ri: float, h: float, mat: String, b: Basis, segs: int = 16, inner_mat: String = "") -> void:
	var up := b.y * h * 0.5
	for i in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var d0 := b * Vector3(cos(a0), 0, sin(a0))
		var d1 := b * Vector3(cos(a1), 0, sin(a1))
		_quad(center - up + d0 * r, center - up + d1 * r, center + up + d1 * r, center + up + d0 * r, mat, d0 + d1)
		_quad(center - up + d0 * ri, center - up + d1 * ri, center + up + d1 * ri, center + up + d0 * ri,
			inner_mat if inner_mat != "" else mat, -d0 - d1)
		for s: float in [-1.0, 1.0]:
			_quad(center + up * s + d0 * ri, center + up * s + d1 * ri, center + up * s + d1 * r, center + up * s + d0 * r, mat, up * s)


## Faceted rock sheet on origin + u + v, bulging along n.
func _rock(o: Vector3, u: Vector3, v: Vector3, n: Vector3, mat: String, depth: float = 0.8) -> void:
	_rock4(o, o + u, o + u + v, o + v, n, mat, depth)


## Faceted rock patch between four corners. Edges stay straight so patches meet.
func _rock4(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, mat: String, depth: float = 0.8) -> void:
	var u := b - a
	var v := d - a
	var cu := maxi(2, roundi(u.length() / 2.0))
	var cv := maxi(2, roundi(v.length() / 1.8))
	var gp := global_position if is_inside_tree() else position
	var key := roundi(a.x * 7.0 + a.y * 13.0 + a.z * 3.0 + gp.x * 5.0 + gp.z * 11.0)
	var pts: Array[PackedVector3Array] = []
	for j in range(cv + 1):
		var row := PackedVector3Array()
		for i in range(cu + 1):
			var p := a.lerp(b, float(i) / cu).lerp(d.lerp(c, float(i) / cu), float(j) / cv)
			if i > 0 and i < cu and j > 0 and j < cv:
				p += n * (0.1 + hash01(i, j, key) * depth)
				p += u.normalized() * (hash01(j, i, key + 1) - 0.5) * 0.8 + v.normalized() * (hash01(i, j, key + 2) - 0.5) * 0.6
			row.append(p)
		pts.append(row)
	for j in range(cv):
		for i in range(cu):
			var s0 := 0.8 + hash01(i, j, key + 3) * 0.4
			var s1 := 0.8 + hash01(i, j, key + 4) * 0.4
			_tri(pts[j][i], pts[j][i + 1], pts[j + 1][i + 1], mat, n, Color(s0, s0, s0))
			_tri(pts[j][i], pts[j + 1][i + 1], pts[j + 1][i], mat, n, Color(s1, s1, s1))


func _shape(s: Shape3D, xf: Transform3D) -> void:
	if _body == null:
		_body = StaticBody3D.new()
		_body.collision_layer = GameConst.LAYER_WORLD
		_body.collision_mask = 0
		_gen.add_child(_body)
	var cs := CollisionShape3D.new()
	cs.shape = s
	cs.transform = xf
	_body.add_child(cs)


## Handrail between two local floor points (posts, mid bar, top bar). Players bump into it;
## bullets and tumbling henchmen do not. Return the same line + RAIL_H from get_rails().
func _handrail(a: Vector3, b: Vector3) -> void:
	var along := b - a
	var n := maxi(1, roundi(along.length() / 2.0))
	for i in range(n + 1):
		var foot := a + along * (float(i) / n)
		var key := (foot * 1000.0).round()
		if _post_positions.has(key):
			continue
		_post_positions[key] = true
		# Inset the upright so its side cannot coincide with the top bar.
		_box(foot + Vector3.UP * RAIL_H * 0.5, Vector3(0.06, RAIL_H, 0.06), "steel", false)
	var bs := Basis.looking_at(along.normalized(), Vector3.UP)
	_box((a + b) * 0.5 + Vector3.UP * 0.45, Vector3(0.05, 0.05, along.length()), "steel", false, bs)
	_box((a + b) * 0.5 + Vector3.UP * RAIL_H, Vector3(0.07, 0.07, along.length()), "rail", false, bs)
	if _guard == null:
		_guard = StaticBody3D.new()
		_guard.collision_layer = LAYER_GUARD
		_guard.collision_mask = 0
		_gen.add_child(_guard)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.1, 0.7, along.length())
	cs.shape = sh
	cs.transform = Transform3D(bs, (a + b) * 0.5 + Vector3.UP * 0.35)
	_guard.add_child(cs)


func _light(pos: Vector3, color: Color, energy: float, reach: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.distance_fade_enabled = true
	l.distance_fade_begin = 55.0
	l.distance_fade_length = 15.0
	_gen.add_child(l)
	l.position = pos


func _lamp(pos: Vector3, energy: float, reach: float, size: Vector3 = Vector3(1.6, 0.1, 0.35)) -> void:
	_box(pos, size, "glow", false)
	_light(pos + Vector3.DOWN * 0.5, KitTheme.glow_color(look), energy, reach)


func _label(pos: Vector3, text: String, rot_y: float, px: int, color: Color = Color(1.0, 0.9, 0.3), editor_only: bool = false) -> void:
	if editor_only and not Engine.is_editor_hint():
		return
	var l := Label3D.new()
	l.text = text
	l.font_size = px
	l.pixel_size = 0.006
	l.outline_size = 8
	l.modulate = color
	l.double_sided = editor_only
	if editor_only:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
	_gen.add_child(l)
	l.position = pos
	l.rotation.y = rot_y


func _commit() -> void:
	if _verts.is_empty():
		mesh = null
		return
	var am := ArrayMesh.new()
	for key: String in _verts:
		if key == "ceiling" and Engine.is_editor_hint() and not editor_ceilings:
			continue
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = PackedVector3Array(_verts[key][0])
		arr[Mesh.ARRAY_NORMAL] = PackedVector3Array(_verts[key][1])
		arr[Mesh.ARRAY_COLOR] = PackedColorArray(_verts[key][2])
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, KitTheme.mat(look, key))
	mesh = am
	_verts = {}
