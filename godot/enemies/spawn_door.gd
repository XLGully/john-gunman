@tool
class_name SpawnDoor
extends Node3D
## A door henchmen actually walk out of: the leaves slide open, they stride out of the dark
## along -Z, and it shuts behind them. Works on any wall without cutting a hole: they start
## behind the wall face and step through the dark doorway (Henchman.begin_emerge).
##
## Kit levels place these by hand. Older levels only have spawn points, so fit() finds the
## nearest wall to each point and puts a door there; points up in the air get a ceiling
## hatch instead. Numbers: tuning "spawn_doors".

const W := 1.7
const H := 2.4

var is_hatch := false
var hold_ledge := false  ## whoever comes out stays up here and shoots
var _leaves: Array[MeshInstance3D] = []
var _lamp: OmniLight3D
var _open := 0.0
var _hold := 0.0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var frame := KitPiece.new()
	add_child(frame)
	build_frame(frame)
	frame._commit()
	for s: float in [-1.0, 1.0]:
		var leaf := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(W * 0.5 - 0.01, H, 0.06)
		leaf.mesh = bm
		leaf.material_override = KitTheme.mat(0, "steel")
		add_child(leaf)
		_leaves.append(leaf)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.35, 0.15)
	_lamp.omni_range = 4.0
	_lamp.position = Vector3(0, H + 0.4, -0.6)
	add_child(_lamp)
	_place_leaves()


## Frame and dark doorway, shared with the editor preview.
static func build_frame(p: KitPiece) -> void:
	p._box(Vector3(0, H * 0.5, -0.03), Vector3(W, H, 0.06), "dark", false)
	for s: float in [-1.0, 1.0]:
		p._box(Vector3(s * (W * 0.5 + 0.14), H * 0.5, -0.12), Vector3(0.28, H, 0.24), "trim", false)
	p._box(Vector3(0, H + 0.17, -0.12), Vector3(W + 0.56, 0.34, 0.24), "trim", false)
	p._box(Vector3(0, H + 0.45, -0.12), Vector3(0.3, 0.16, 0.2), "alert", false)
	p._box(Vector3(0, 0.02, -0.5), Vector3(W + 0.2, 0.03, 0.8), "hazard", false)


func _place_leaves() -> void:
	# each leaf slides into its side of the frame and narrows, so it never pokes out
	var w := W * 0.5 * (1.0 - _open)
	for i in range(2):
		var s := -1.0 if i == 0 else 1.0
		_leaves[i].visible = w > 0.03
		_leaves[i].scale.x = maxf(1.0 - _open, 0.01)
		_leaves[i].position = Vector3(s * (W * 0.5 - w * 0.5), H * 0.5, -0.1)
	_lamp.light_energy = 0.25 + 1.6 * _open


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_hold = maxf(_hold - delta, 0.0)
	var want := 1.0 if _hold > 0.0 else 0.0
	if _open != want:
		_open = move_toward(_open, want, delta / Tuning.get_float("spawn_doors.open_s"))
		_place_leaves()


## Send one henchman (already in the tree) out through the door.
func release(h: Henchman) -> void:
	_hold = Tuning.get_float("spawn_doors.hold_open_s")
	var out := -global_basis.z.normalized()
	var back := Tuning.get_float("spawn_doors.start_behind_m")
	var side := global_basis.x * randf_range(-0.3, 0.3)
	var from := global_position + side - out * back + Vector3.UP * 0.05
	if is_hatch:
		from = global_position + side + global_basis.y * H * 0.5 + Vector3.UP * 0.3
	h.hold_ground = hold_ledge
	h.begin_emerge(from, out, back + Tuning.get_float("spawn_doors.walk_out_m") + (Henchman.BODY_HEIGHT if is_hatch else 0.0))


# ------------------------------------------------------------------ fitting old spawn points
## Puts a door (or hatch) on `level` for spawn point p. Null when nothing suits.
static func fit(level: Node3D, p: Vector3, made: Array[SpawnDoor]) -> SpawnDoor:
	var space := level.get_world_3d().direct_space_state
	var xf := _find_wall(space, p)
	var big: Variant = level.get("final_door")  # never stand a door inside the finale blast door
	if big is Node3D and Vector2(xf.origin.x - (big as Node3D).global_position.x, xf.origin.z - (big as Node3D).global_position.z).length() < 6.5:
		xf = Transform3D()
	var hatch := false
	if xf == Transform3D():
		xf = _find_ceiling(space, p)
		hatch = true
		if xf == Transform3D():
			return null
	for d in made:
		if d.global_position.distance_to(xf.origin) < W + 0.5:
			return d
	var door := SpawnDoor.new()
	door.is_hatch = hatch
	level.add_child(door)
	door.global_transform = xf
	made.append(door)
	return door


static func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	# blast doors block the view too: never fit a door in the next room or on a blast door
	var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, GameConst.LAYER_WORLD | GameConst.LAYER_DOORS))
	var flat := absf(to.y - from.y) < 0.1  # (some old ledges are floors on the door layer: fine to stand on)
	if flat and not r.is_empty() and ((r["collider"] as CollisionObject3D).collision_layer & GameConst.LAYER_DOORS) != 0:
		return {}
	return r


static func _find_wall(space: PhysicsDirectSpaceState3D, p: Vector3) -> Transform3D:
	var ground := _ray(space, p + Vector3.UP * 0.6, p + Vector3.DOWN * 0.8)
	if ground.is_empty():
		return Transform3D()
	var y: float = (ground["position"] as Vector3).y
	var reach := Tuning.get_float("spawn_doors.max_wall_dist_m")
	var best := Transform3D()
	var best_d := INF
	for i in range(16):
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
		var eye := Vector3(p.x, y + 1.2, p.z)
		var hit := _ray(space, eye, eye + dir * reach)
		if hit.is_empty():
			continue
		var n: Vector3 = hit["normal"]
		var at: Vector3 = hit["position"]
		if absf(n.y) > 0.1 or eye.distance_to(at) >= best_d or eye.distance_to(at) < 0.1:
			continue
		n = Vector3(n.x, 0, n.z).normalized()
		# the whole door needs flat wall behind it and level floor in front of it
		var side := n.cross(Vector3.UP)
		var ok := true
		for c: Vector2 in [Vector2(-0.9, 0.5), Vector2(0.9, 0.5), Vector2(-0.9, H), Vector2(0.9, H), Vector2(0, H)]:
			var q := Vector3(at.x, y + c.y, at.z) + side * c.x
			var w := _ray(space, q + n * 0.9, q - n * 0.4)
			if w.is_empty() or absf((w["position"] as Vector3 - q).dot(n)) > 0.3:
				ok = false
				break
		var f := _ray(space, Vector3(at.x, y + 0.6, at.z) + n * 1.0, Vector3(at.x, y - 0.5, at.z) + n * 1.0)
		if not ok or f.is_empty() or absf((f["position"] as Vector3).y - y) > 0.45:
			continue
		best_d = eye.distance_to(at)
		best = Transform3D(Basis.looking_at(n, Vector3.UP), Vector3(at.x, (f["position"] as Vector3).y, at.z) + n * 0.02)
	return best


static func _find_ceiling(space: PhysicsDirectSpaceState3D, p: Vector3) -> Transform3D:
	var hit := _ray(space, p + Vector3.UP * 0.2, p + Vector3.UP * Tuning.get_float("spawn_doors.max_ceiling_m"))
	if hit.is_empty() or (hit["normal"] as Vector3).y > -0.9:
		return Transform3D()
	var b := Basis.looking_at(Vector3.DOWN, Vector3.FORWARD)
	return Transform3D(b, (hit["position"] as Vector3) - b.y * H * 0.5 + Vector3.DOWN * 0.02)
