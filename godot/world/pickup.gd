class_name Pickup
extends Area3D
## Floor pickup: the drum grenade launcher (power weapon).

const KIND_GRENADE_LAUNCHER := "grenade_launcher"

var kind := KIND_GRENADE_LAUNCHER
var _visual: Node3D
var _t := 0.0


func _ready() -> void:
	collision_layer = GameConst.LAYER_TRIGGERS
	collision_mask = GameConst.LAYER_PLAYERS
	monitoring = true
	var shape := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 1.0
	shape.shape = s
	shape.position.y = 0.6
	add_child(shape)
	_visual = Node3D.new()
	_visual.position.y = 0.7
	add_child(_visual)
	_build_launcher()
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	_visual.rotation.y = _t * 1.5
	_visual.position.y = 0.7 + sin(_t * 3.0) * 0.08


func _on_body_entered(body: Node3D) -> void:
	var p := body as Player
	if p == null or p.is_downed():
		return
	if kind == KIND_GRENADE_LAUNCHER:
		p.give_grenade_launcher()
	queue_free()


func _glow_mat(c: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = 1.5
	return mat


func _label(text: String, c: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 36
	label.outline_size = 8
	label.modulate = c
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 1.5
	add_child(label)


func _build_launcher() -> void:
	var mat := _glow_mat(Color(0.3, 0.9, 0.35))
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.3, 0.3)
	mi.mesh = bm
	mi.material_override = mat
	_visual.add_child(mi)
	var drum := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.22
	dm.bottom_radius = 0.22
	dm.height = 0.3
	drum.mesh = dm
	drum.material_override = mat
	drum.rotation.z = PI * 0.5
	_visual.add_child(drum)
	_label("DRUM GRENADE LAUNCHER", Color.WHITE)
