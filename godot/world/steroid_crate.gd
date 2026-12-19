class_name SteroidCrate
extends Area3D
## Small green crate inside a level: walk into it for a dose of mass (juice.per_crate).
## Every player gets one dose out of each crate, so nobody can hog them; each screen shows the
## crate as its own player left it. Origin on the floor, label facing +Z.
## Model: art/crates/build_crates.py.

const GROUP := "steroid_crates"
const MODEL := preload("res://art/crates/steroid_crate.glb")

var _taken: Dictionary = {}  ## peer_id -> true
var _lid: Node3D
var _doses: Node3D
var _glow: OmniLight3D
var _label: Label3D
var _t := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = GameConst.LAYER_TRIGGERS
	collision_mask = GameConst.LAYER_PLAYERS
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 1.0
	cs.shape = s
	cs.position.y = 0.6
	add_child(cs)
	var vis := MODEL.instantiate() as Node3D
	add_child(vis)
	_lid = vis.find_child("Lid", true, false) as Node3D
	_doses = vis.find_child("Doses", true, false) as Node3D
	_glow = OmniLight3D.new()
	_glow.light_color = Color(0.78, 1.0, 0.6)  # pale, so the olive paint and stencils read
	_glow.omni_range = 3.5
	_glow.position = Vector3(0, 1.1, 0.9)
	_glow.distance_fade_enabled = true
	_glow.distance_fade_begin = 40.0
	add_child(_glow)
	_label = Label3D.new()
	_label.text = "STEROIDS"
	_label.font_size = 36
	_label.outline_size = 8
	_label.modulate = Color(0.55, 1.0, 0.5)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = 1.1
	add_child(_label)
	body_entered.connect(_on_body_entered)
	Events.player_revived.connect(_on_revived)


func has_taken(peer_id: int) -> bool:
	return _taken.has(peer_id)


func _process(delta: float) -> void:
	_t += delta
	_glow.light_energy = 0.8 + 0.3 * sin(_t * 3.0)


func _on_revived(p: Node) -> void:
	if p is Node3D and overlaps_body(p as Node3D):
		_on_body_entered(p as Node3D)


func _on_body_entered(body: Node3D) -> void:
	var p := body as Player
	if p == null or p.is_downed() or has_taken(p.peer_id):
		return
	_taken[p.peer_id] = true
	var before := p.juice.mass
	p.juice.add(Tuning.get_float("juice.per_crate"))
	Events.steroid_crate_taken.emit(p, p.juice.mass - before)
	if p.is_local:
		_show_taken()


func _show_taken() -> void:
	set_process(false)
	_label.visible = false
	var tw := create_tween()
	tw.tween_property(_lid, "rotation:x", -1.85, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_doses, "scale", Vector3.ONE * 0.01, 0.2)
	tw.tween_callback(_doses.hide)
	tw.tween_property(_glow, "light_energy", 0.0, 0.5)
	var snd := AudioStreamPlayer3D.new()
	snd.stream = ProceduralSfx.belt("perfect")
	add_child(snd)
	snd.play()
	snd.finished.connect(snd.queue_free)
