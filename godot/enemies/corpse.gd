class_name Corpse
extends RigidBody3D
## Ragdoll stand-in: a tumbling rigid capsule launched away from the shooter.
## Collides with the world and other corpses only, despawns after
## henchman.corpse_lifetime_s. The death sound (rare scream or quiet thud, picked and
## rate-limited by Henchman) plays from here so it follows the flight. Spawns with a
## quick squash-and-stretch "pop" on the mesh.

const POP_S := 0.14  # presentation: length of the spawn squash

var _mesh: Mesh
var _mat: Material
var _lifetime := 6.0
var _scream: AudioStream
var _volume_db := 0.0
var _unit_size := 6.0
var _t := 0.0
var _mi: MeshInstance3D
var death_audio: AudioStreamPlayer3D  ## the death-sound hook (see Henchman.DEATH_SCREAM_LIBRARY_DIR)


func setup(mesh: Mesh, mat: Material, lifetime: float, sound: AudioStream,
		volume_db: float = 0.0, unit_size: float = 6.0) -> void:
	_mesh = mesh
	_mat = mat
	_lifetime = lifetime
	_scream = sound
	_volume_db = volume_db
	_unit_size = unit_size


func _ready() -> void:
	add_to_group("corpses")
	collision_layer = GameConst.LAYER_CORPSES
	collision_mask = GameConst.LAYER_WORLD | GameConst.LAYER_CORPSES | GameConst.LAYER_DOORS
	mass = 1.0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	pm.bounce = 0.15
	physics_material_override = pm
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = Henchman.BODY_RADIUS
	cap.height = Henchman.BODY_HEIGHT
	shape.shape = cap
	add_child(shape)
	_mi = MeshInstance3D.new()
	_mi.mesh = _mesh
	_mi.material_override = _mat
	add_child(_mi)
	death_audio = AudioStreamPlayer3D.new()
	death_audio.stream = _scream
	death_audio.pitch_scale = randf_range(0.85, 1.25)
	death_audio.unit_size = _unit_size
	death_audio.volume_db = _volume_db
	add_child(death_audio)
	if _scream != null:
		death_audio.play()


func _physics_process(delta: float) -> void:
	_t += delta
	if _t >= _lifetime or global_position.y < Tuning.get_float("world.kill_plane_y"):
		queue_free()
	elif _t > _lifetime - 0.5:
		_mi.scale = Vector3.ONE * maxf((_lifetime - _t) / 0.5, 0.05)  # never scale the body itself
	elif _t < POP_S:
		var k := _t / POP_S
		var squash := sin(k * PI) * 0.35
		_mi.scale = Vector3(1.0 + squash, 1.0 - squash * 0.6, 1.0 + squash)
	elif _mi.scale != Vector3.ONE:
		_mi.scale = Vector3.ONE
