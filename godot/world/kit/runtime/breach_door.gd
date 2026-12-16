class_name BreachDoor
extends ExplosiveProp
## A door you shoot down to get through (KitMarker kind BREACH_DOOR). It shrugs off bullets
## until its section is cleared, then counts down to a big breach. Grenades and nearby
## explosions hurt it too. Health and blast: tuning "breach_door".

var piece: KitMarker
var locked := true
var _max := 1.0
var _label: Label3D


func _ready() -> void:
	add_to_group("explosive_props")
	collision_layer = GameConst.LAYER_PROPS
	collision_mask = 0
	_max = Tuning.get_float("breach_door.health")
	_health = _max
	_mat = StandardMaterial3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(8, 5, 0.6)
	cs.shape = b
	cs.position.y = 2.5
	add_child(cs)
	_label = Label3D.new()
	_label.font_size = 80
	_label.pixel_size = 0.006
	_label.outline_size = 12
	_label.double_sided = false
	_label.position = Vector3(0, 2.6, 0.45)
	add_child(_label)
	_refresh()


func unlock() -> void:
	locked = false
	_refresh()


func _refresh() -> void:
	if locked:
		_label.text = "LOCKED\nCLEAR THE ROOM"
		_label.modulate = Color(1.0, 0.3, 0.2)
	else:
		_label.text = "SHOOT IT DOWN\n%d%%" % ceili(100.0 * maxf(_health, 0.0) / _max)
		_label.modulate = Color(1.0, 0.85, 0.25)


func take_hit(amount: float, instigator: Node, from_pos: Vector3, flags: int) -> void:
	if locked:
		return
	super.take_hit(amount, instigator, from_pos, flags & ~GameConst.HIT_EXPLOSION)
	_refresh()


func apply_burn(seconds: float, instigator: Node) -> void:
	if not locked:
		super.apply_burn(seconds, instigator)


func _explode() -> void:
	if _exploded or not is_inside_tree():
		return
	_exploded = true
	remove_from_group("explosive_props")
	collision_layer = 0
	var mid := global_position + global_basis.y * 2.5
	if piece != null:
		piece.visible = false
	for x: float in [-2.2, 0.0, 2.2]:
		Explosion.spawn_vfx(self, mid + global_basis.x * x, 3.0, Color(1.0, 0.6, 0.2), x == 0.0)
	# the blast goes off just behind the door, for whoever was waiting there
	Explosion.detonate(self, mid - global_basis.z * 2.0, Tuning.get_float("breach_door.blast_radius_m"),
		Tuning.get_float("breach_door.blast_damage"), _instigator, GameConst.HIT_PROP)
	_throw_planks()
	queue_free()


func _throw_planks() -> void:
	for i in range(Tuning.get_int("breach_door.debris")):
		var rb := RigidBody3D.new()
		rb.collision_layer = GameConst.LAYER_DEBRIS
		rb.collision_mask = GameConst.LAYER_WORLD
		var size := Vector3(randf_range(0.5, 1.6), randf_range(0.4, 1.2), 0.2)
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = size
		cs.shape = b
		rb.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = KitTheme.mat(0, "steel" if i % 3 != 0 else "hazard")
		rb.add_child(mi)
		get_parent().add_child(rb)
		rb.global_position = to_global(Vector3(randf_range(-3.5, 3.5), randf_range(0.5, 4.5), 0))
		rb.linear_velocity = global_basis * Vector3(randf_range(-4, 4), randf_range(2, 7), randf_range(-12, -4))
		rb.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		var tw := rb.create_tween()
		tw.tween_interval(6.0)
		tw.tween_callback(rb.queue_free)
