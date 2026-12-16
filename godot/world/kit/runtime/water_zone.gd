class_name WaterZone
extends Area3D
## Live half of KitWater: whoever falls in is out. Players go back to their own checkpoint.

const THICK := 4.0

var size := Vector2(8, 8)


func _ready() -> void:
	collision_layer = 0
	collision_mask = GameConst.LAYER_PLAYERS | GameConst.LAYER_ENEMIES
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(size.x, THICK, size.y)
	cs.shape = b
	cs.position.y = -THICK * 0.5 - 0.4  # waist deep before it counts
	add_child(cs)
	body_entered.connect(_on_body)


func _on_body(b: Node3D) -> void:
	var at := Vector3(b.global_position.x, global_position.y + 0.3, b.global_position.z)
	Explosion.spawn_vfx(self, at, 1.6, Color(0.55, 0.9, 1.0), false)
	var p := b as Player
	if p != null:
		p.traversal.force_exit()
		p._fell_into_void()
		Events.hud_message.emit(p, "SPLASH. Combo lost.", 2.0)
		return
	var h := b as Henchman
	if h != null and not h.is_dead():
		h.take_hit(1.0e9, h._last_instigator, h.global_position, GameConst.HIT_FALL)
