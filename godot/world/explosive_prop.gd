class_name ExplosiveProp
extends StaticBody3D
## Red explosive barrel. props.health hit points; bullets detonate it at once,
## other explosions chain it after props.chain_delay_s. Blast: props.explosive_radius_m /
## props.explosive_damage. Kills it causes are credited to whoever set it off and score
## with combo.score_prop_kill_bonus. Incendiary rounds make it burn down.

const RADIUS := 0.4
const HEIGHT := 1.1

var _health := 40.0
var _armed := false
var _exploded := false
var _instigator: Node = null
var _burn_t := 0.0
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("explosive_props")
	collision_layer = GameConst.LAYER_PROPS
	collision_mask = 0
	_health = Tuning.get_float("props.health")
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = RADIUS
	cyl.height = HEIGHT
	shape.shape = cyl
	shape.position.y = HEIGHT * 0.5
	add_child(shape)
	_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = RADIUS
	cm.bottom_radius = RADIUS
	cm.height = HEIGHT
	_mesh.mesh = cm
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.8, 0.08, 0.05)
	_mat.emission_enabled = true
	_mat.emission = Color(0.6, 0.05, 0.0)
	_mat.emission_energy_multiplier = 0.3
	_mesh.material_override = _mat
	_mesh.position.y = HEIGHT * 0.5
	add_child(_mesh)
	var band := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = RADIUS + 0.01
	bm.bottom_radius = RADIUS + 0.01
	bm.height = 0.12
	band.mesh = bm
	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = Color(0.95, 0.85, 0.1)
	band.material_override = band_mat
	band.position.y = HEIGHT * 0.7
	add_child(band)


func take_hit(amount: float, instigator: Node, _from_pos: Vector3, flags: int) -> void:
	if _exploded or _armed:
		return
	if instigator != null:
		_instigator = instigator
	_health -= amount
	if _health > 0.0:
		return
	_armed = true
	if (flags & GameConst.HIT_EXPLOSION) != 0:
		# chain reaction: a short beat between barrels reads as a sequence
		get_tree().create_timer(Tuning.get_float("props.chain_delay_s")).timeout.connect(_explode)
	else:
		_explode()


func apply_burn(seconds: float, instigator: Node) -> void:
	_burn_t = maxf(_burn_t, seconds)
	if instigator != null:
		_instigator = instigator


func _physics_process(delta: float) -> void:
	if _burn_t > 0.0 and not _exploded:
		_burn_t -= delta
		_mat.emission_energy_multiplier = 1.5 + sin(Time.get_ticks_msec() * 0.03)
		take_hit(Tuning.get_float("m60.burn_dps") * delta, _instigator, global_position, GameConst.HIT_BURN)


func _explode() -> void:
	if _exploded or not is_inside_tree():
		return
	_exploded = true
	remove_from_group("explosive_props")
	var pos := global_position + Vector3.UP * HEIGHT * 0.5
	collision_layer = 0
	Explosion.detonate(self, pos, Tuning.get_float("props.explosive_radius_m"),
		Tuning.get_float("props.explosive_damage"), _instigator, GameConst.HIT_PROP)
	queue_free()
