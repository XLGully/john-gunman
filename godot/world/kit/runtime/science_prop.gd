class_name ScienceProp
extends ExplosiveProp
## Live half of KitTank: a shootable, chaining explosive with per-kind numbers from tuning
## "science_props". Cryo also freezes nearby henchmen (they falter).

var tank: KitTank


func _ready() -> void:
	add_to_group("explosive_props")
	collision_layer = GameConst.LAYER_PROPS
	collision_mask = 0
	_health = _num("health")
	_mat = StandardMaterial3D.new()  # the base class flickers this while burning
	var sz := tank.body_size()
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = sz.x
	c.height = sz.y
	cs.shape = c
	cs.position.y = sz.y * 0.5
	add_child(cs)


func _num(key: String) -> float:
	return Tuning.get_float("%s.%s" % [tank.tuning_key(), key])


func _explode() -> void:
	if _exploded or not is_inside_tree():
		return
	_exploded = true
	remove_from_group("explosive_props")
	collision_layer = 0
	var pos := global_position + Vector3.UP * tank.body_size().y * 0.5
	var radius := _num("radius_m")
	tank.burst = true
	tank.rebuild()
	Explosion.spawn_vfx(self, pos, radius * 0.8, tank.blast_color(), false)
	if tank.kind == KitTank.Kind.CRYO_TANK:
		for n in get_tree().get_nodes_in_group("enemies"):
			var h := n as Henchman
			if h != null and h.global_position.distance_to(pos) <= _num("freeze_radius_m"):
				h.falter(_num("freeze_s"))
	Explosion.detonate(self, pos, radius, _num("damage"), _instigator, GameConst.HIT_PROP)
	queue_free()
