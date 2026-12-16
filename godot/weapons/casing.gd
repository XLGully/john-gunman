class_name Casing
extends RigidBody3D
## Ejected brass. Cheap rigid body that collides with the world only and fades out.

const LIFETIME_S := 2.5
const MAX_ALIVE := 80

static var _alive: Array[Casing] = []
static var _mesh: CylinderMesh = null
static var _mat: StandardMaterial3D = null

var _t := 0.0


static func eject(ctx: Node, xform: Transform3D, velocity: Vector3) -> void:
	if ctx == null or not ctx.is_inside_tree():
		return
	var parent: Node = ctx.get_tree().current_scene
	if parent == null:
		return
	while _alive.size() >= MAX_ALIVE:
		var old: Casing = _alive.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var c := Casing.new()
	parent.add_child(c)
	c.global_transform = xform
	c.linear_velocity = velocity
	c.angular_velocity = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))
	_alive.append(c)


func _ready() -> void:
	collision_layer = GameConst.LAYER_DEBRIS
	collision_mask = GameConst.LAYER_WORLD | GameConst.LAYER_DOORS
	mass = 0.02
	if _mesh == null:
		_mesh = CylinderMesh.new()
		_mesh.top_radius = 0.018
		_mesh.bottom_radius = 0.018
		_mesh.height = 0.07
		_mesh.radial_segments = 6
		_mesh.rings = 1
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(0.85, 0.65, 0.2)
		_mat.metallic = 0.9
		_mat.roughness = 0.3
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.material_override = _mat
	mi.rotation.x = PI * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.04, 0.04, 0.07)
	shape.shape = box
	add_child(shape)


func _physics_process(delta: float) -> void:
	_t += delta
	if _t >= LIFETIME_S:
		_alive.erase(self)
		queue_free()
