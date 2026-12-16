class_name Grenade
extends RigidBody3D
## Bouncing 40 mm grenade from the drum launcher. Explodes when the fuse runs out.

var owner_player: Player = null
var fuse := 1.2


func _ready() -> void:
	collision_layer = 0
	collision_mask = GameConst.LAYER_WORLD | GameConst.LAYER_ENEMIES | GameConst.LAYER_PROPS | GameConst.LAYER_DOORS
	mass = 0.25
	continuous_cd = true
	var pm := PhysicsMaterial.new()
	pm.bounce = Tuning.get_float("grenade_launcher.bounce")
	pm.friction = 0.6
	physics_material_override = pm
	var shape := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.09
	shape.shape = s
	add_child(shape)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.35, 0.15)
	mat.emission_enabled = true
	mat.emission = Color(0.9, 0.3, 0.1)
	mat.emission_energy_multiplier = 0.6
	mi.material_override = mat
	add_child(mi)


func _physics_process(delta: float) -> void:
	fuse -= delta
	if fuse <= 0.0:
		Explosion.detonate(self, global_position, Tuning.get_float("grenade_launcher.blast_radius_m"),
			Tuning.get_float("grenade_launcher.damage"), owner_player, GameConst.HIT_GRENADE)
		queue_free()
	elif global_position.y < Tuning.get_float("world.kill_plane_y"):
		queue_free()
