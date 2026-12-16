class_name SwingRope
extends Node3D
## A rope hanging from `anchor` (this node's position) with `rope_length`. Players
## grab the bottom end with SPACE and swing (see Traversal). Idle ropes sway a little.

var rope_length := 8.0
var _rope: MeshInstance3D
var _knot: MeshInstance3D
var _hand := Vector3.INF


## One player per rope: while someone swings, the next player needs another one.
func is_held() -> bool:
	return _hand != Vector3.INF


var _t := 0.0


func _ready() -> void:
	add_to_group("swing_ropes")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.42, 0.25)
	_rope = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.035
	cm.bottom_radius = 0.035
	cm.height = 1.0
	cm.radial_segments = 6
	_rope.mesh = cm
	_rope.material_override = mat
	_rope.top_level = true
	add_child(_rope)
	_knot = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	_knot.mesh = sm
	_knot.material_override = mat
	_knot.top_level = true
	add_child(_knot)
	var hook := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.4, 0.15, 0.4)
	hook.mesh = hm
	add_child(hook)


func anchor() -> Vector3:
	return global_position


## Where the free end hangs (or the player's hands while swinging).
func end_position() -> Vector3:
	if _hand != Vector3.INF:
		return _hand
	var sway := Vector3(sin(_t * 0.7), 0, cos(_t * 0.53)) * 0.25
	return anchor() + (Vector3.DOWN * rope_length + sway).normalized() * rope_length


func set_hand(p: Vector3) -> void:
	_hand = p


func _process(delta: float) -> void:
	_t += delta
	var a := anchor()
	var b := end_position()
	_rope.global_position = (a + b) * 0.5
	var up := (a - b).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD).normalized()
	_rope.global_basis = Basis(side, up * a.distance_to(b), side.cross(up))
	_knot.global_position = b
