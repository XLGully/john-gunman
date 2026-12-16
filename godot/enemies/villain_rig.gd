class_name VillainRig
extends CommandoRig
## CommandoRig for enemies, with a cheap level of detail: when `skip` > 0 the full IK
## solve runs only every (skip + 1) frames and the frames between re-apply the cached
## bone poses. A hundred henchmen on screen cost about a third of a hundred heroes.

var skip := 0
var _ctr := 0
var _cache_pos: Array[Vector3] = []
var _cache_rot: Array[Quaternion] = []


func _init() -> void:
	_ctr = randi() % 4  # stagger the solve frames across the crowd


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_ctr += 1
	var n := sk.get_bone_count()
	if skip > 0 and _ctr % (skip + 1) != 0 and _cache_pos.size() == n:
		for i in range(n):
			sk.set_bone_pose_position(i, _cache_pos[i])
			sk.set_bone_pose_rotation(i, _cache_rot[i])
		return
	super._process_modification()
	_cache_pos.resize(n)
	_cache_rot.resize(n)
	for i in range(n):
		_cache_pos[i] = sk.get_bone_pose_position(i)
		_cache_rot[i] = sk.get_bone_pose_rotation(i)
