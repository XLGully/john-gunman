class_name AugmentContainer
extends Node3D
## The corporation's strongbox at the very end of a level, just past the final door. It holds
## the augment you take into the next level: walk up once the level is won, the doors swing
## open and your cards come up. Each player opens it for himself, once.
## Origin: middle of the base on the floor, doors facing +Z.
## Model: art/crates/build_crates.py.

const GROUP := "augment_containers"
const MODEL := preload("res://art/crates/augment_container.glb")
const DEPTH := 2.4        ## body, front to back
const OPEN_ANGLE := 2.0   ## radians each door swings
const OPEN_S := 1.1       ## doors first, cards after (presentation)

var unlocked := false
var _claimed: Dictionary = {}  ## peer_id -> true
var _zone: Area3D
var _doors: Array[Node3D] = []
var _core: Node3D
var _glow: OmniLight3D
var _core_y := 0.0
var _t := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	var vis := MODEL.instantiate() as Node3D
	add_child(vis)
	for n: String in ["DoorL", "DoorR"]:
		_doors.append(vis.find_child(n, true, false) as Node3D)
	_core = vis.find_child("Core", true, false) as Node3D
	_core_y = _core.position.y

	var body := StaticBody3D.new()
	body.collision_layer = GameConst.LAYER_WORLD
	body.collision_mask = 0
	add_child(body)
	body.add_child(_shape(Vector3(5.0, 3.2, DEPTH + 0.6), Vector3(0, 1.6, 0)))

	_zone = Area3D.new()
	_zone.collision_layer = GameConst.LAYER_TRIGGERS
	_zone.collision_mask = GameConst.LAYER_PLAYERS
	_zone.monitorable = false
	add_child(_zone)
	_zone.add_child(_shape(Vector3(5.0, 3.0, 2.4), Vector3(0, 1.5, DEPTH * 0.5 + 1.5)))

	_lamp(Vector3(0, 3.6, 3.0), Color(1.0, 0.86, 0.62), 1.6, 7.0)
	_glow = _lamp(Vector3(0, 2.0, 0.6), Color(0.75, 0.93, 1.0), 0.0, 8.0)
	var probe := ReflectionProbe.new()  # something for all that gold to reflect
	probe.size = Vector3(9, 6, 12)
	probe.position = Vector3(0, 2.4, 2.0)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)

	unlocked = RunState.run_complete
	Events.run_completed.connect(func() -> void: unlocked = true)
	Events.upgrade_picked.connect(_on_upgrade_picked)


func _shape(size: Vector3, at: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = at
	return cs


func _lamp(at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.position = at
	add_child(l)
	return l


## Where a player stands to open it.
func stand_position() -> Vector3:
	return to_global(Vector3(0, 0.1, DEPTH * 0.5 + 1.5))


func has_claimed(peer_id: int) -> bool:
	return _claimed.has(peer_id)


func _physics_process(_delta: float) -> void:
	if not unlocked:
		return
	for b in _zone.get_overlapping_bodies():
		var p := b as Player
		if p != null and not p.is_downed() and not has_claimed(p.peer_id):
			_claim(p)


func _claim(p: Player) -> void:
	_claimed[p.peer_id] = true
	if p.is_local:
		_swing_open()
	await get_tree().create_timer(OPEN_S).timeout
	if is_instance_valid(p):
		Events.augment_container_opened.emit(p)


func _swing_open() -> void:
	var tw := create_tween().set_parallel()
	for i in range(2):
		tw.tween_property(_doors[i], "rotation:y", OPEN_ANGLE * (-1.0 if i == 0 else 1.0), OPEN_S) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_glow, "light_energy", 1.6, OPEN_S)
	var snd := AudioStreamPlayer3D.new()
	snd.stream = ProceduralSfx.belt("perfect")
	snd.pitch_scale = 0.5
	add_child(snd)
	snd.position.y = 1.5
	snd.play()
	snd.finished.connect(snd.queue_free)


func _process(delta: float) -> void:
	_t += delta
	_core.rotation.y = _t * 0.8
	_core.position.y = _core_y + sin(_t * 1.6) * 0.04


## The local player has taken his augment: his case is empty.
func _on_upgrade_picked(_card_id: String) -> void:
	if unlocked:
		_core.visible = false
		_glow.light_energy = 0.5
