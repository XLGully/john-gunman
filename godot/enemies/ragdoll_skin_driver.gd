class_name RagdollSkinDriver
extends SkeletonModifier3D
## Poses a villain skeleton from ragdoll rigid bodies: every bone rides rigidly on one
## part (torso, head, arm, leg) with the offset it had at rest, so limbs stay straight
## and flop as one piece. Bones are solved parent-first from our own global array, so
## no reads of the skeleton's pose cache are needed.

var _bones: Array[int] = []
var _parents: Array[int] = []
var _parts: Array[RigidBody3D] = []
var _offsets: Array[Transform3D] = []   ## part-local bone transform (skeleton scale included)
var _globals: Dictionary = {}


## map: bone name -> part name; parts: part name -> RigidBody3D (already placed at rest).
func bind(sk: Skeleton3D, map: Dictionary, parts: Dictionary) -> void:
	for i in range(sk.get_bone_count()):
		var bn := sk.get_bone_name(i)
		if not map.has(bn):
			continue
		var part := parts[map[bn]] as RigidBody3D
		var bone_world := sk.global_transform * sk.get_bone_global_rest(i)
		_bones.append(i)
		_parents.append(sk.get_bone_parent(i))
		_parts.append(part)
		_offsets.append(part.global_transform.affine_inverse() * bone_world)


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var inv := sk.global_transform.affine_inverse()
	_globals.clear()
	for k in range(_bones.size()):
		var part := _parts[k]
		if not is_instance_valid(part):
			return
		var g := inv * part.global_transform * _offsets[k]
		g.basis = g.basis.orthonormalized()
		var b := _bones[k]
		_globals[b] = g
		var p := _parents[k]
		var local := g
		if p >= 0:
			var pg: Transform3D = _globals.get(p, sk.get_bone_global_rest(p))
			local = pg.affine_inverse() * g
		sk.set_bone_pose_position(b, local.origin)
		sk.set_bone_pose_rotation(b, local.basis.get_rotation_quaternion())
