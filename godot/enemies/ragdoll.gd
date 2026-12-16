class_name Ragdoll
extends Node3D
## Comical multi-body ragdoll (Jolt): torso, head, two arms, two legs joined by very
## loose cone-twist joints. On spawn it is launched hard with spin, the limbs flail
## with random torques for ragdoll.flail_s. Launch speed varies a lot and leans gentle;
## rarely (yeet_chance) someone is fired across the map, screaming. Not realistic on purpose.
## Performance: at most ragdoll.max_active alive; past that the oldest is removed.
## Bodies sleep once settled and fade out after henchman.corpse_lifetime_s.
## Dumb movie deaths (picked by Henchman._pick_death_style): over the balcony, face-plant
## mid-run with the trigger held, pirouette, backflip.
## Skinned mode (bind_model): the parts are laid along the villain's bones (torso, head,
## straight arms and legs) and a RagdollSkinDriver poses the skeleton from them each frame,
## so the real model flails instead of grey boxes.

enum Style { VARIED, YEET, BIG, BLAST, LEDGE_FLIP, RUN_FALL, SPIN, BACKFLIP, RIDDLED }

static var _active: Array[Ragdoll] = []

var _parts: Array[RigidBody3D] = []
var _limbs: Array[RigidBody3D] = []
var _torso: RigidBody3D
var _mat: Material
var _head_mat: Material
var _lifetime := 6.0
var _t := 0.0
var _sound: AudioStream
var _volume_db := 0.0
var _unit_size := 6.0
var _captain := false
var _flail_k := 1.0
var _fire_left := 0.0   ## still holding the trigger on the way down
var _fire_t := 0.0

## Deaths per Style this session (tests and tuning).
static var counts := {}
var _model: VillainModel
var _skinned := false
var _model_offset := Vector3.ZERO


static func can_spawn() -> bool:
	return Tuning.get_int("ragdoll.max_active") > 0


func setup(mat: Material, head_mat: Material, lifetime: float, sound: AudioStream,
		volume_db: float, unit_size: float, captain: bool) -> void:
	_mat = mat
	_head_mat = head_mat
	_lifetime = lifetime
	_sound = sound
	_volume_db = volume_db
	_unit_size = unit_size
	_captain = captain


## Call after add_child + global_transform. dir: launch direction (unit), speed: m/s.
## style: VARIED for normal deaths, YEET for the rare one across the map, BIG for the boss.
func launch(dir: Vector3, speed: float, spin_axis: Vector3, style: Style = Style.VARIED) -> void:
	counts[style] = int(counts.get(style, 0)) + 1
	var v: Vector3
	var spin := Tuning.get_float("ragdoll.spin_rad_s")
	match style:
		Style.YEET:
			v = (dir + Vector3.UP * Tuning.get_float("ragdoll.yeet_up")).normalized() * Tuning.get_float("ragdoll.yeet_speed_mps")
			spin *= 1.5
		Style.LEDGE_FLIP:  # dir points over the edge: up and over, head first
			_stunt(dir * Tuning.get_float("ragdoll.flip_out_mps") + Vector3.UP * Tuning.get_float("ragdoll.flip_up_mps"),
				Vector3.UP.cross(dir) * Tuning.get_float("ragdoll.flip_rad_s") * randf_range(0.85, 1.2), 0.25)
			return
		Style.RUN_FALL:  # dir/speed = his own run: momentum carries him onto his face, trigger held
			_stunt(dir * speed * Tuning.get_float("ragdoll.run_keep") + Vector3.UP * 1.2,
				Vector3.UP.cross(dir) * Tuning.get_float("ragdoll.run_pitch_rad_s") * randf_range(0.8, 1.2), 0.15)
			_fire_left = Tuning.get_float("ragdoll.death_fire_s") * randf_range(0.7, 1.4)
			return
		Style.SPIN:  # pirouette on the spot, spraying the room
			_stunt(dir * 1.0 + Vector3.UP * 2.0, Vector3.UP * Tuning.get_float("ragdoll.pirouette_rad_s") * (1.0 if randf() < 0.5 else -1.0), 0.3)
			_fire_left = Tuning.get_float("ragdoll.death_fire_s")
			return
		Style.BACKFLIP:
			_stunt(dir * 2.2 + Vector3.UP * Tuning.get_float("ragdoll.flip_up_mps"),
				Vector3.UP.cross(dir) * Tuning.get_float("ragdoll.flip_rad_s") * randf_range(0.85, 1.2), 0.25)
			return
		Style.RIDDLED:  # already toppling off his knees (Henchman._tick_riddled): just let go
			_stunt(Vector3.DOWN * 0.5, Vector3.UP.cross(dir) * 1.5, 0.1)
			return
		Style.BLAST:
			v = (dir + Vector3.UP * Tuning.get_float("ragdoll.blast_up")).normalized() * speed * Tuning.get_float("ragdoll.launch_mult") * randf_range(0.6, 1.3)
			# stuntman off a springboard: head over heels, arms windmilling
			_stunt(v, Vector3.UP.cross(dir) * Tuning.get_float("ragdoll.flip_rad_s") * randf_range(0.6, 1.3), 0.6)
			return
		Style.BIG:
			v = (dir + Vector3.UP * Tuning.get_float("ragdoll.up_boost")).normalized() * speed * Tuning.get_float("ragdoll.launch_mult")
		_:
			# k leans low, so most bodies crumple or tumble and only a few really fly
			var k := pow(randf(), Tuning.get_float("ragdoll.launch_bias"))
			var mult := lerpf(Tuning.get_float("ragdoll.launch_mult_min"), Tuning.get_float("ragdoll.launch_mult"), k)
			var side := dir.rotated(Vector3.UP, deg_to_rad(Tuning.get_float("ragdoll.side_spread_deg")) * randf_range(-1.0, 1.0))
			v = (side + Vector3.UP * Tuning.get_float("ragdoll.up_boost") * randf_range(0.0, 1.0)).normalized() * speed * mult
			spin *= lerpf(0.25, 1.0, k)
			_flail_k = lerpf(0.35, 1.0, k)
	for p in _parts:
		p.linear_velocity = v * randf_range(0.85, 1.15)
	_torso.angular_velocity = -spin_axis * spin * randf_range(0.7, 1.3) \
		+ Vector3(randf_range(-4, 4), randf_range(-6, 6), randf_range(-4, 4))
	for l in _limbs:
		l.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spin * 1.5


## Whole-body move: every part gets the same rigid motion (v plus a turn of `omega` about
## the torso), so it reads as one flip or fall instead of a pile of limbs.
func _stunt(v: Vector3, omega: Vector3, flail: float) -> void:
	_flail_k = flail
	var c := _torso.global_position
	for p in _parts:
		p.linear_velocity = v + omega.cross(p.global_position - c)
		p.angular_velocity = omega


## Harmless dying burst: tracers wherever the gun happens to point.
func _tick_fire(delta: float) -> void:
	if _fire_left <= 0.0 or _model == null or _model.muzzle == null:
		return
	_fire_left -= delta
	_fire_t -= delta
	if _fire_t > 0.0:
		return
	_fire_t = Tuning.get_float("ragdoll.death_fire_interval_s")
	fire_wild(self, _torso, _model.muzzle)


## One harmless shot from `mz`, wherever it points.
static func fire_wild(ctx: Node3D, audio_parent: Node3D, mz: Node3D) -> void:
	var from := mz.global_position
	var to := from - mz.global_basis.z.normalized() * 25.0
	var r := ctx.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, GameConst.LAYER_WORLD | GameConst.LAYER_DOORS))
	if not r.is_empty():
		to = r["position"]
		ImpactFx.wall_hit(ctx, to, r["normal"], (to - from).normalized())
	Tracer.spawn(ctx, from, to, Color(1.0, 0.3, 0.2), 0.03, 0.06)
	var snd := AudioStreamPlayer3D.new()
	snd.stream = ProceduralSfx.gunshot(randi())
	snd.pitch_scale = randf_range(1.3, 1.6)
	snd.volume_db = Tuning.get_float("ragdoll.death_fire_volume_db")
	snd.finished.connect(snd.queue_free)
	audio_parent.add_child(snd)
	snd.play()


func _ready() -> void:
	_active.append(self)
	var cap := Tuning.get_int("ragdoll.max_active")
	while _active.size() > cap:
		var old: Ragdoll = _active.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	if _skinned:
		return  # parts come from bind_model()
	var s := 1.15 if _captain else 1.0
	_torso = _part("Torso", Vector3(0, 0, 0), Vector3(0.5, 0.7, 0.3) * s, 3.0, _mat)
	var head := _part("Head", Vector3(0, 0.58, 0) * s, Vector3(0.34, 0.34, 0.34) * s, 1.0, _head_mat)
	var arm_l := _part("ArmL", Vector3(-0.38, 0.12, 0) * s, Vector3(0.16, 0.6, 0.16) * s, 0.6, _mat)
	var arm_r := _part("ArmR", Vector3(0.38, 0.12, 0) * s, Vector3(0.16, 0.6, 0.16) * s, 0.6, _mat)
	var leg_l := _part("LegL", Vector3(-0.14, -0.72, 0) * s, Vector3(0.2, 0.75, 0.2) * s, 1.0, _mat)
	var leg_r := _part("LegR", Vector3(0.14, -0.72, 0) * s, Vector3(0.2, 0.75, 0.2) * s, 1.0, _mat)
	_limbs = [arm_l, arm_r, leg_l, leg_r, head]
	_joint(_torso, head, Vector3(0, 0.38, 0) * s, 50.0)
	_joint(_torso, arm_l, Vector3(-0.3, 0.38, 0) * s, 170.0)
	_joint(_torso, arm_r, Vector3(0.3, 0.38, 0) * s, 170.0)
	_joint(_torso, leg_l, Vector3(-0.14, -0.35, 0) * s, 110.0)
	_joint(_torso, leg_r, Vector3(0.14, -0.35, 0) * s, 110.0)
	var audio := AudioStreamPlayer3D.new()
	audio.stream = _sound
	audio.pitch_scale = randf_range(0.85, 1.25)
	audio.unit_size = _unit_size
	audio.volume_db = _volume_db
	_torso.add_child(audio)
	if _sound != null:
		audio.play()


func _exit_tree() -> void:
	_active.erase(self)


func _part(n: String, local_pos: Vector3, size: Vector3, m: float, mat: Material) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.name = n
	b.mass = m
	b.collision_layer = GameConst.LAYER_CORPSES
	b.collision_mask = GameConst.LAYER_WORLD | GameConst.LAYER_DOORS
	b.continuous_cd = n == "Torso"
	b.angular_damp = 0.2
	var pm := PhysicsMaterial.new()
	pm.friction = 0.7
	pm.bounce = 0.25
	b.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	b.add_child(mi)
	add_child(b)
	b.transform = Transform3D(Basis.IDENTITY, local_pos)
	_parts.append(b)
	return b


func _joint(a: RigidBody3D, b: RigidBody3D, local_anchor: Vector3, swing_deg: float) -> void:
	var j := ConeTwistJoint3D.new()
	add_child(j)
	j.transform = Transform3D(Basis.IDENTITY, local_anchor)
	j.node_a = j.get_path_to(a)
	j.node_b = j.get_path_to(b)
	j.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(swing_deg))
	j.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(120.0))


## Call before add_child when bind_model() will supply the parts.
func set_model_pending() -> void:
	_skinned = true


## Skinned mode. Call after add_child and after placing this node at the model's feet
## (global_transform = model.global_transform), before launch(). Takes the model over.
func bind_model(m: VillainModel) -> void:
	_model = m
	var sk := m.skeleton
	if m.rig != null:
		m.rig.queue_free()
		m.rig = null
	m.reparent(self, true)
	m.set_process(false)
	for mi in m.meshes:  # the killing shot's flash must not freeze on the corpse
		if is_instance_valid(mi):
			mi.set_instance_shader_parameter("flash", 0.0)
			mi.set_instance_shader_parameter("glow", 0.0)
	var to_local := global_transform.affine_inverse() * sk.global_transform
	var rest := {}
	for i in range(sk.get_bone_count()):
		rest[sk.get_bone_name(i)] = to_local * sk.get_bone_global_rest(i).origin
	var h := m.height
	var w := h / 1.86
	var top: Vector3 = (rest["Head"] as Vector3) + Vector3.UP * h * 0.12
	var defs := {
		"Torso": [(rest["Hips"] as Vector3), (rest["Neck"] as Vector3), Vector2(0.42, 0.26) * w, 3.0],
		"Head": [(rest["Head"] as Vector3), top, Vector2(0.24, 0.24) * w, 1.0],
		"ArmL": [(rest["UpperArm_L"] as Vector3), (rest["Hand_L"] as Vector3), Vector2(0.14, 0.14) * w, 0.6],
		"ArmR": [(rest["UpperArm_R"] as Vector3), (rest["Hand_R"] as Vector3), Vector2(0.14, 0.14) * w, 0.6],
		"LegL": [(rest["UpperLeg_L"] as Vector3), (rest["Foot_L"] as Vector3), Vector2(0.17, 0.17) * w, 1.0],
		"LegR": [(rest["UpperLeg_R"] as Vector3), (rest["Foot_R"] as Vector3), Vector2(0.17, 0.17) * w, 1.0],
	}
	var parts := {}
	for n: String in defs:
		var d: Array = defs[n]
		var a: Vector3 = d[0]
		var b: Vector3 = d[1]
		var sz: Vector2 = d[2]
		var len := maxf(a.distance_to(b), 0.05)
		var y := (b - a).normalized()
		var x := y.cross(Vector3.FORWARD) if absf(y.dot(Vector3.FORWARD)) < 0.9 else y.cross(Vector3.RIGHT)
		x = x.normalized()
		var basis := Basis(x, y, x.cross(y)).orthonormalized()
		var body := _part(n, (a + b) * 0.5, Vector3(sz.x, len, sz.y), float(d[3]) * w * w, null)
		body.transform = Transform3D(basis, (a + b) * 0.5)
		for c in body.get_children():
			if c is MeshInstance3D:
				c.queue_free()
		parts[n] = body
	_torso = parts["Torso"]
	_limbs = [parts["ArmL"], parts["ArmR"], parts["LegL"], parts["LegR"], parts["Head"]]
	_joint(_torso, parts["Head"], (rest["Neck"] as Vector3), 50.0)
	_joint(_torso, parts["ArmL"], (rest["UpperArm_L"] as Vector3), 170.0)
	_joint(_torso, parts["ArmR"], (rest["UpperArm_R"] as Vector3), 170.0)
	_joint(_torso, parts["LegL"], (rest["UpperLeg_L"] as Vector3), 110.0)
	_joint(_torso, parts["LegR"], (rest["UpperLeg_R"] as Vector3), 110.0)
	var drv := RagdollSkinDriver.new()
	sk.add_child(drv)
	var map := {"Hips": "Torso", "Spine": "Torso", "Chest": "Torso", "Neck": "Torso", "Head": "Head"}
	for sd: String in ["L", "R"]:
		for b: String in ["UpperArm_", "LowerArm_", "Hand_"]:
			map[b + sd] = "Arm" + sd
		for b: String in ["UpperLeg_", "LowerLeg_", "Foot_"]:
			map[b + sd] = "Leg" + sd
	drv.bind(sk, map, parts)
	_model_offset = m.global_position - _torso.global_position
	var audio := AudioStreamPlayer3D.new()
	audio.stream = _sound
	audio.pitch_scale = randf_range(0.85, 1.25)
	audio.unit_size = _unit_size
	audio.volume_db = _volume_db
	_torso.add_child(audio)
	if _sound != null:
		audio.play()


func _physics_process(delta: float) -> void:
	_t += delta
	var flail_s := Tuning.get_float("ragdoll.flail_s")
	if _t < flail_s:
		var tq := Tuning.get_float("ragdoll.flail_torque")
		for l in _limbs:
			l.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * tq * _flail_k * delta * 60.0 * l.mass * 0.05)
	if _torso == null or not is_instance_valid(_torso):
		return
	_tick_fire(delta)
	if _model != null:  # keep the skinned mesh's bounds with the body
		_model.global_position = _torso.global_position + _model_offset
	if _t >= _lifetime or _torso.global_position.y < Tuning.get_float("world.kill_plane_y"):
		queue_free()
	elif _t > _lifetime - 0.5:
		var k := maxf((_lifetime - _t) / 0.5, 0.05)
		if _model != null:
			_model.scale = Vector3.ONE * k
		for p in _parts:
			for c in p.get_children():
				var mi := c as MeshInstance3D
				if mi != null:
					mi.scale = Vector3.ONE * k
