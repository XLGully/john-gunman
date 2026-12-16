class_name GeneralBoss
extends Henchman
## The General and his mutation: the finale of The Collider (detector cavern).
##
## Set piece (boss.* timings): when the last wave of the level is cleared he strides out
## onto the detector plinth, hands on hips, and gloats. The detector fires: a collider beam
## lances out of the core into his chest, he lights up green and rises onto his toes, then
## his body bursts the dress jacket - medals and buttons fly, shreds of teal - and he is the
## giga-ripped mutant (1.4x hero height) who kept his tiny cap, gold epaulettes, belt,
## cross strap and a torn panel with the medal rack. He roars, then the fight starts.
## Invulnerable until then.
##
## Fight: lumbers at the nearest player; inside boss.slam_range_m he winds up (arms
## overhead, crouch) and slams the floor: damage + shockwave in boss.slam_radius_m. A
## player far away gets charged (boss.charge_speed). Hits flash and snap him but never
## knock him back. Health bar on screen (never a hidden one). Emits `defeated` on death.

signal defeated

enum Stage { WAIT, INTRO, BEAM, RIP, ROAR, FIGHT, DEAD }
enum Move { WALK, WINDUP, SLAM, RECOVER, CHARGE, LEAP }

var stage: Stage = Stage.WAIT
var beam_from := Vector3.ZERO   ## world point the collider beam fires from
var _stage_t := 0.0
var _move: Move = Move.WALK
var _move_t := 0.0
var _max_health := 1.0
var _beam: MeshInstance3D
var _beam_light: OmniLight3D
var _bar_layer: CanvasLayer
var _bar: ProgressBar
var _bar_label: Label
var _slam_cd := 0.0
var _charge_dir := Vector3.ZERO
var _charge_hit := false
# unstick: wedged against the plinth or a post, he leaps clear
var _walk_from := Vector3.ZERO
var _walk_t := 0.0
var _leap_dir := Vector3.ZERO
var _leaps := 0


func _ready() -> void:
	super._ready()
	add_to_group("boss")
	# bigger capsule for the mutant (the General fits the default one)
	health = Tuning.get_float("boss.health")
	_max_health = health
	_set_capsule(0.45, 2.0)


func _build_model() -> void:
	model = VillainModel.new()
	model.setup("general", "")
	_visual.add_child(model)


func _set_capsule(r: float, h: float) -> void:
	for c in get_children():
		var cs := c as CollisionShape3D
		if cs != null and cs.shape is CapsuleShape3D:
			var cap := CapsuleShape3D.new()
			cap.radius = r
			cap.height = h
			cs.shape = cap
			cs.position.y = h * 0.5


func get_chest_position() -> Vector3:
	var h := model.height if model != null else 2.0
	return global_position + Vector3.UP * h * 0.68


## Starts the set piece (WaveDirector calls this when the level's last wave is cleared).
func begin(beam_origin: Vector3) -> void:
	beam_from = beam_origin
	_enter(Stage.INTRO)
	Events.hud_message.emit(null, "THE GENERAL: You shot my men. You will not shoot ME. I am DECORATED.", 4.0)


func _enter(s: Stage) -> void:
	stage = s
	_stage_t = 0.0


func take_hit(amount: float, instigator: Node, from_pos: Vector3, flags: int, _launch_mult: float = 1.0) -> void:
	if _dead or stage != Stage.FIGHT:
		return
	if instigator != null:
		_last_instigator = instigator
	health -= amount
	var push := global_position - from_pos
	push.y = 0.0
	if model != null:
		model.on_hit(push, 0.25 if (flags & GameConst.HIT_EXPLOSION) == 0 else 1.0)
	_update_bar()
	if health <= 0.0:
		_boss_die(instigator, from_pos, flags)


func falter(_seconds: float) -> void:
	pass


func headshot_damage_mult() -> float:
	return Tuning.get_float("headshot.boss_damage_mult")


## Never knocked back, the aura pulse included.
func shove(_push: Vector3) -> void:
	pass


func apply_burn(seconds: float, instigator: Node) -> void:
	if stage == Stage.FIGHT:
		super.apply_burn(seconds, instigator)


func _physics_process(delta: float) -> void:
	if _dead or _gone:
		return
	_stage_t += delta
	_target = _nearest_player()
	var desired := Vector3.ZERO
	var speed := 0.0
	var face := Vector3.ZERO
	if _target != null:
		face = _target.global_position - global_position
	match stage:
		Stage.WAIT, Stage.INTRO:
			_pose_hands_on_hips()
			if stage == Stage.INTRO and _stage_t > Tuning.get_float("boss.intro_s"):
				_enter(Stage.BEAM)
				_start_beam()
		Stage.BEAM:
			_tick_beam(delta)
			if _stage_t > Tuning.get_float("boss.beam_s"):
				_enter(Stage.RIP)
				_rip()
		Stage.RIP:
			_tick_beam(delta)
			model.rig.arms_w = 1.0
			_arms_out(0.9, 0.55)
			if _stage_t > Tuning.get_float("boss.rip_s"):
				_end_beam()
				_enter(Stage.ROAR)
				Events.hud_message.emit(null, "THE GENERAL: RRRRAAAAGH! (the medals were load-bearing)", 3.0)
		Stage.ROAR:
			_arms_out(1.15, 1.0)
			model.set_glow(maxf(0.0, 0.6 - _stage_t * 0.4))
			if _stage_t > Tuning.get_float("boss.roar_s"):
				model.rig.arms_w = 0.0
				model.set_glow(0.0)
				_enter(Stage.FIGHT)
				_show_bar()
		Stage.FIGHT:
			if _burn_t > 0.0:
				_burn_t -= delta
				take_hit(Tuning.get_float("m60.burn_dps") * delta, _burn_instigator, global_position, GameConst.HIT_BURN)
				if _dead:
					return
			var r := _fight(delta)
			desired = r[0]
			speed = r[1]
			if r[2] != Vector3.ZERO:
				face = r[2]
	if face.length_squared() > 0.01:
		var want := atan2(-face.x, -face.z)
		rotation.y = lerp_angle(rotation.y, want, minf(1.0, delta * (3.0 if stage == Stage.FIGHT else 6.0)))
	velocity.x = desired.x * speed
	velocity.z = desired.z * speed
	if is_on_floor() and _move != Move.LEAP:
		velocity.y = minf(velocity.y, 0.0)
	else:
		velocity.y -= _gravity * delta
	move_and_slide()
	if model != null:
		var aim := _target.get_chest_position() if _target != null else global_position - global_basis.z * 5.0
		model.drive(delta, velocity, aim, false, _move == Move.CHARGE)
	if global_position.y < Tuning.get_float("world.kill_plane_y"):
		global_position = global_position + Vector3.UP * 3.0  # never lose the boss to the void


# ------------------------------------------------------------------ set piece
func _pose_hands_on_hips() -> void:
	if model == null or model.rig == null:
		return
	model.rig.arms_w = 1.0
	var b := global_basis
	var h := model.height
	model.rig.arm_target_l_global = global_position + b * Vector3(-0.32 * h / 2.07, 1.12 * h / 2.07, 0.02)
	model.rig.arm_target_r_global = global_position + b * Vector3(0.32 * h / 2.07, 1.12 * h / 2.07, 0.02)


func _arms_out(up: float, out: float) -> void:
	var b := global_basis
	var h := model.height
	model.rig.arm_target_l_global = global_position + b * Vector3(-out * h * 0.45, up * h, -0.15 * h)
	model.rig.arm_target_r_global = global_position + b * Vector3(out * h * 0.45, up * h, -0.15 * h)


func _start_beam() -> void:
	Events.hud_message.emit(null, "PA: Beam extraction fault. Do not stand in front of the detec-", 3.0)
	_beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.22
	cyl.bottom_radius = 0.22
	cyl.height = 1.0
	cyl.radial_segments = 8
	cyl.rings = 0
	_beam.mesh = cyl
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.5, 1.0, 0.85)
	m.emission_enabled = true
	m.emission = Color(0.4, 1.0, 0.7)
	m.emission_energy_multiplier = 4.0
	_beam.material_override = m
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(_beam)
	_beam_light = OmniLight3D.new()
	_beam_light.light_color = Color(0.4, 1.0, 0.6)
	_beam_light.omni_range = 14.0
	_beam_light.light_energy = 6.0
	add_child(_beam_light)
	_beam_light.position = Vector3.UP * 1.4
	Explosion.spawn_vfx(self, beam_from, 2.5, Color(0.4, 1.0, 0.7), true)


func _tick_beam(_delta: float) -> void:
	if _beam == null or model == null:
		return
	var to := get_chest_position()
	var len := beam_from.distance_to(to)
	var mid := (beam_from + to) * 0.5
	var flick := 1.0 + 0.25 * sin(_stage_t * 47.0) + 0.15 * sin(_stage_t * 83.0)
	_beam.global_transform = Transform3D(Basis(), mid)
	var y := (to - beam_from).normalized()
	var x := y.cross(Vector3.UP).normalized() if absf(y.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	_beam.global_basis = Basis(x * flick, y * len, x.cross(y) * flick)
	var ramp := clampf(_stage_t / maxf(Tuning.get_float("boss.beam_s"), 0.1), 0.0, 1.0)
	model.set_glow(0.4 + ramp * 0.8 if stage == Stage.BEAM else 1.2)
	model.rig.hips_drop = -0.06 * ramp  # rises onto his toes
	_beam_light.light_energy = 4.0 + 6.0 * flick * ramp


func _end_beam() -> void:
	if _beam != null:
		_beam.queue_free()
		_beam = null
	if _beam_light != null:
		_beam_light.queue_free()
		_beam_light = null
	if model != null and model.rig != null:
		model.rig.hips_drop = 0.0


## The jacket goes: medals fly, teal shreds burst out, the General becomes the mutant.
func _rip() -> void:
	var chest := get_chest_position()
	model.fling_medals(get_parent(), Tuning.get_float("boss.medal_lifetime_s"))
	ImpactFx.death_pop(self, chest, -global_basis.z, Color(0.06, 0.27, 0.3))
	ImpactFx.death_pop(self, chest + Vector3.UP * 0.3, global_basis.z, Color(0.06, 0.27, 0.3))
	Explosion.spawn_vfx(self, chest, 3.0, Color(0.4, 1.0, 0.6), true)
	_spawn_buttons(chest)
	var old := model
	model = VillainModel.new()
	model.setup("boss", "")
	_visual.add_child(model)
	model.set_glow(1.2)
	model.rig.arms_w = 1.0
	old.queue_free()
	_set_capsule(0.6, model.height * 0.95)
	# pop: grows out of the General's size
	var s0 := 2.07 / model.height
	model.scale = Vector3.ONE * s0
	var tw := model.create_tween()
	tw.tween_property(model, "scale", Vector3.ONE * 1.08, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(model, "scale", Vector3.ONE, 0.2)


func _spawn_buttons(at: Vector3) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.8, 0.25)
	m.metallic = 0.8
	var shred := StandardMaterial3D.new()
	shred.albedo_color = Color(0.06, 0.27, 0.3)
	for i in range(14):
		var rb := RigidBody3D.new()
		rb.collision_layer = GameConst.LAYER_CORPSES
		rb.collision_mask = GameConst.LAYER_WORLD
		rb.mass = 0.1
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var is_shred := i >= 6
		bs.size = Vector3(0.25, 0.02, 0.2) if is_shred else Vector3(0.04, 0.04, 0.02)
		cs.shape = bs
		rb.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = bs.size
		mi.mesh = bm
		mi.material_override = shred if is_shred else m
		rb.add_child(mi)
		get_parent().add_child(rb)
		rb.global_position = at + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
		rb.linear_velocity = Vector3(randf_range(-5, 5), randf_range(3, 8), randf_range(-5, 5))
		rb.angular_velocity = Vector3(randf_range(-15, 15), randf_range(-15, 15), randf_range(-15, 15))
		var tw := rb.create_tween()
		tw.tween_interval(Tuning.get_float("boss.medal_lifetime_s"))
		tw.tween_callback(rb.queue_free)


# ------------------------------------------------------------------ fight
## Returns [move direction, speed, face direction].
func _fight(delta: float) -> Array:
	_move_t += delta
	_slam_cd -= delta
	if _target == null:
		return [Vector3.ZERO, 0.0, Vector3.ZERO]
	var to := _target.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	var dir := to / maxf(dist, 0.001)
	var rig := model.rig
	match _move:
		Move.WALK:
			rig.arms_w = move_toward(rig.arms_w, 0.0, delta * 4.0)
			rig.hips_drop = 0.0
			if fmod(_move_t, 0.5) < delta:
				_agent.target_position = _target.global_position
			if dist < Tuning.get_float("boss.slam_range_m") and _slam_cd <= 0.0:
				_set_move(Move.WINDUP)
			elif dist > Tuning.get_float("boss.charge_min_m") and _move_t > Tuning.get_float("boss.charge_every_s"):
				_charge_dir = dir
				_charge_hit = false
				_set_move(Move.CHARGE)
				Events.hud_message.emit(null, "THE GENERAL: CHAAARGE!", 1.5)
			_walk_t += delta
			if _walk_t >= Tuning.get_float("boss.stuck_check_s"):
				var gained := Vector2(global_position.x - _walk_from.x, global_position.z - _walk_from.z).length()
				_walk_t = 0.0
				_walk_from = global_position
				if gained < Tuning.get_float("boss.stuck_min_move_m") and dist > Tuning.get_float("boss.slam_range_m"):
					# straight at the player first, then alternate sides until one clears
					_leap_dir = dir.rotated(Vector3.UP, [0.0, 1.2, -1.2, 2.4, -2.4][_leaps % 5])
					_leaps += 1
					velocity.y = Tuning.get_float("boss.leap_up_mps")
					_set_move(Move.LEAP)
					return [_leap_dir, Tuning.get_float("boss.charge_speed"), to]
				elif gained >= Tuning.get_float("boss.stuck_min_move_m"):
					_leaps = 0
			return [_nav_direction(_target.global_position), Tuning.get_float("boss.speed"), to]
		Move.LEAP:
			if _move_t > 0.2 and is_on_floor():
				_set_move(Move.WALK)
			return [_leap_dir, Tuning.get_float("boss.charge_speed"), to]
		Move.WINDUP:
			var k := clampf(_move_t / Tuning.get_float("boss.windup_s"), 0.0, 1.0)
			rig.arms_w = k
			_arms_out(1.2, 0.25)
			rig.hips_drop = 0.0
			if _move_t >= Tuning.get_float("boss.windup_s"):
				_set_move(Move.SLAM)
				_slam()
			return [Vector3.ZERO, 0.0, to]
		Move.SLAM:
			rig.arms_w = 1.0
			var h := model.height
			var b := global_basis
			rig.arm_target_l_global = global_position + b * Vector3(-0.2 * h, 0.15, -0.45 * h)
			rig.arm_target_r_global = global_position + b * Vector3(0.2 * h, 0.15, -0.45 * h)
			rig.hips_drop = 0.35 * h / 2.7
			if _move_t > 0.35:
				_set_move(Move.RECOVER)
			return [Vector3.ZERO, 0.0, Vector3.ZERO]
		Move.RECOVER:
			rig.arms_w = move_toward(rig.arms_w, 0.0, delta * 3.0)
			rig.hips_drop = move_toward(rig.hips_drop, 0.0, delta)
			if _move_t > Tuning.get_float("boss.recover_s"):
				_slam_cd = Tuning.get_float("boss.slam_cooldown_s")
				_set_move(Move.WALK)
			return [Vector3.ZERO, 0.0, Vector3.ZERO]
		Move.CHARGE:
			rig.arms_w = 0.0
			if not _charge_hit and dist < 1.8:
				_charge_hit = true
				_target.take_damage(Tuning.get_float("boss.charge_damage"), self)
			if _move_t > Tuning.get_float("boss.charge_s") or get_slide_collision_count() > 0 and _move_t > 0.3:
				_set_move(Move.RECOVER)
			return [_charge_dir, Tuning.get_float("boss.charge_speed"), _charge_dir]
	return [Vector3.ZERO, 0.0, Vector3.ZERO]


func _set_move(m: Move) -> void:
	_move = m
	_walk_t = 0.0
	_walk_from = global_position
	_move_t = 0.0


func _slam() -> void:
	var at := global_position - global_basis.z * model.height * 0.4
	var r := Tuning.get_float("boss.slam_radius_m")
	Explosion.spawn_vfx(self, at + Vector3.UP * 0.2, r, Color(0.5, 1.0, 0.6), true)
	for n in get_tree().get_nodes_in_group("players"):
		var p := n as Player
		if p != null and not p.is_downed() and p.global_position.distance_to(at) <= r:
			p.take_damage(Tuning.get_float("boss.slam_damage"), self)


# ------------------------------------------------------------------ health bar + death
func _show_bar() -> void:
	_bar_layer = CanvasLayer.new()
	_bar_layer.layer = 5
	add_child(_bar_layer)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.position = Vector2(-300, 18)
	box.custom_minimum_size = Vector2(600, 0)
	_bar_layer.add_child(box)
	_bar_label = Label.new()
	_bar_label.text = "THE GENERAL (MUTATED)"
	_bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar_label.add_theme_font_size_override("font_size", 22)
	_bar_label.add_theme_color_override("font_color", Color(0.7, 1.0, 0.6))
	box.add_child(_bar_label)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(600, 18)
	_bar.show_percentage = false
	_bar.max_value = _max_health
	_bar.value = health
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.45, 0.9, 0.35)
	_bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.1, 0.1, 0.8)
	_bar.add_theme_stylebox_override("background", bg)
	box.add_child(_bar)


func _update_bar() -> void:
	if _bar != null:
		_bar.value = maxf(health, 0.0)


func _boss_die(instigator: Node, from_pos: Vector3, flags: int) -> void:
	if _dead:
		return
	_dead = true
	stage = Stage.DEAD
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 0
	if _bar_layer != null:
		_bar_layer.queue_free()
	Events.enemy_killed.emit(self, instigator, true, GameConst.cause_from_flags(flags))
	Events.hud_message.emit(null, "THE GENERAL: I... was... DECORATED...", 3.0)
	Explosion.spawn_vfx(self, get_chest_position(), 4.0, Color(0.5, 1.0, 0.6), true)
	_gone = true
	var dir := (global_position - from_pos)
	dir.y = 0.0
	dir = (dir.normalized() if dir.length_squared() > 0.001 else global_basis.z) + Vector3.UP * 0.6
	var rd := Ragdoll.new()
	rd.setup(null, null, Tuning.get_float("boss.corpse_lifetime_s"), _pick_death_stream(),
		Tuning.get_float("feel.scream_volume_db"), SCREAM_UNIT_SIZE, true)
	rd.set_model_pending()
	get_parent().add_child(rd)
	rd.global_transform = model.global_transform
	rd.bind_model(model)
	model = null
	rd.launch(dir.normalized(), Tuning.get_float("boss.death_launch_mps"), Vector3.RIGHT, Ragdoll.Style.BIG)
	defeated.emit()
	queue_free()
