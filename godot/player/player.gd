class_name Player
extends CharacterBody3D
## The 80s action hero. Co-op ready: no code assumes one player - everything finds
## players through the "players" group, and only the player with is_local == true
## reads input, owns the current camera and drives the HUD.
##
## Controls: WASD walk, Shift sprint, Space grab rail/rope (no roll), mouse look, LMB fire (hipfire
## only - there is no aim-down-sights), F or 3 melee, Q Pure Aura (full meter only), E cigar,
## H handshake, G swap to the power weapon, V third-person <-> first-person.
##
## Camera: over-the-shoulder third-person by default; V swaps to first-person. The
## choice is an open design question, so both share one rig and one aim ray.

# Presentation constants (feel of the camera rig, not gameplay numbers).
const MOUSE_SENS := 0.0025  ## radians per pixel at sensitivity 1.0 (Settings, per seat)
const PITCH_MIN := -1.25
const PITCH_MAX := 1.2
const HEAD_HEIGHT := 1.55
const RECOIL_RECOVERY := 8.0
const GUN_MOUNT := Vector3(0.52, -0.42, -0.35)  ## first person
const GUN_JAB_M := 0.45                         ## first person: the gun is the fist

var peer_id := 1
var display_name := "John Gunman"  ## per player, so co-op can name each hero
var is_local := true
var seat := 0  ## which local seat (0-3) plays this hero; picks the Settings to use
var input_enabled := true
var require_mouse_capture := true
var force_fire := false  ## autopilot / tests hold the trigger with this
var god_mode := false    ## autopilot and the dev tweaks panel
var bot_move_dir := Vector3.ZERO  ## autopilot / future AI teammates: world-space walk direction (replaces WASD)

var combo: Combo
var aura: Aura
var style: StyleActions
var melee: Melee
var m60: M60
var grenade_launcher: GrenadeLauncher
var camera: Camera3D
var base_fov := 75.0  ## before effects; AuraFx adds its punch on top
var mouse_sens := MOUSE_SENS
var invert_y := false

var health := 100.0
var downed := false
var first_person := false
var has_grenade_launcher := false
var current_weapon := "m60"
var checkpoint := Vector3.ZERO
var sprinting := false
var draining_aura := false
var last_kill_score := 0.0

var _yaw := 0.0
var _pitch := 0.0
var _recoil_pitch := 0.0
var _recoil_yaw := 0.0
var _shake := 0.0   ## camera-shake trauma 0..1, fed by M60 shots (add_fire_shake)
var _shake_time := 0.0
var _pivot: Node3D
var _cam_arm: CameraArm
var _fp_anchor: Node3D
var _body_vis: Node3D
var _glasses: Node3D
var model: CommandoModel
var juice: Juice
var landing: Landing
var traversal: Traversal
var _weapon_mount: Node3D
var _time_since_fire := 999.0
var _downed_t := 0.0
var _not_today_used := 0
var _aim_point := Vector3.ZERO
var _aim_dir := Vector3.FORWARD
var _previous_tc := 1.0


func _ready() -> void:
	add_to_group("players")
	add_to_group("handshake_partners")
	collision_layer = GameConst.LAYER_PLAYERS
	collision_mask = GameConst.LAYER_WORLD | GameConst.LAYER_ENEMIES | GameConst.LAYER_PROPS | GameConst.LAYER_DOORS
	health = Tuning.get_float("player.health")
	checkpoint = global_position
	_yaw = rotation.y

	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.85
	shape.shape = cap
	shape.position.y = 0.925
	add_child(shape)

	_build_body()

	_pivot = Node3D.new()
	_pivot.position.y = HEAD_HEIGHT
	add_child(_pivot)
	_cam_arm = CameraArm.new()
	_cam_arm.setup(self)
	_cam_arm.set_physics_process(is_local)
	_pivot.add_child(_cam_arm)
	_fp_anchor = Node3D.new()
	_fp_anchor.position = Vector3(0, 0.08, -0.15)
	_pivot.add_child(_fp_anchor)
	camera = Camera3D.new()
	camera.near = 0.05
	_cam_arm.add_child(camera)
	camera.current = is_local
	_read_settings()
	Events.settings_changed.connect(_on_settings_changed)

	_weapon_mount = Node3D.new()
	_weapon_mount.position = GUN_MOUNT
	_pivot.add_child(_weapon_mount)
	m60 = M60.new()
	m60.owner_player = self
	_weapon_mount.add_child(m60)
	grenade_launcher = GrenadeLauncher.new()
	grenade_launcher.owner_player = self
	grenade_launcher.visible = false
	_weapon_mount.add_child(grenade_launcher)
	_mount_weapons()
	melee = Melee.new()
	melee.player = self
	add_child(melee)

	combo = Combo.new()
	combo.owner_player = self
	add_child(combo)
	juice = Juice.new()
	juice.owner_player = self
	add_child(juice)
	traversal = Traversal.new()
	traversal.player = self
	add_child(traversal)
	landing = Landing.new()
	landing.player = self
	add_child(landing)
	aura = Aura.new()
	aura.owner_player = self
	add_child(aura)
	style = StyleActions.new()
	style.setup(self, combo)
	add_child(style)

	aura.finished.connect(_on_aura_finished)
	var fx := AuraFx.new()  # Pure Aura presentation (screen grade, shell, bursts, title card)
	fx.setup(self)
	add_child(fx)
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.medal_earned.connect(_on_medal)
	Events.wave_cleared.connect(_on_wave_cleared)
	Events.section_cleared.connect(_on_section_cleared)


func _build_body() -> void:
	_body_vis = Node3D.new()
	add_child(_body_vis)
	# the juiced commando (5 steroid stages, aura shades, cigar animation)
	model = CommandoModel.new()
	model.player = self
	_body_vis.add_child(model)
	_glasses = model.glasses


func _on_settings_changed(changed_seat: int, _key: String) -> void:
	if changed_seat == seat:
		_read_settings()


func _read_settings() -> void:
	if is_local:
		mouse_sens = MOUSE_SENS * float(Settings.get_player(seat, "mouse_sens"))
		invert_y = Settings.get_player(seat, "invert_y")
		base_fov = Settings.get_player(seat, "fov")
	camera.fov = base_fov


# ------------------------------------------------------------------ input
func _unhandled_input(event: InputEvent) -> void:
	if not is_local or not input_enabled:
		return
	var mm := event as InputEventMouseMotion
	if mm != null:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_yaw -= mm.relative.x * mouse_sens
			_pitch = clampf(_pitch - mm.relative.y * mouse_sens * (-1.0 if invert_y else 1.0), PITCH_MIN, PITCH_MAX)
		return
	if event.is_action_pressed("toggle_camera"):
		toggle_camera()
	elif downed:
		return
	elif event.is_action_pressed("aura"):
		try_activate_aura()
	elif event.is_action_pressed("style_quip"):
		style.do_cigar()
	elif event.is_action_pressed("reload"):
		if current_weapon == "m60":
			m60.press_reload()
	elif event.is_action_pressed("melee"):
		melee.swing()
	elif event.is_action_pressed("style_handshake"):
		style.do_handshake()
	elif event.is_action_pressed("swap_weapon"):
		swap_weapon()
	elif event.is_action_pressed("roll"):
		traversal.on_jump_pressed()  # grab a rail / rope, or hop off one (no combat roll)
	elif event.is_action_pressed("slide"):
		var mv := Pad.movement()
		landing.press(global_basis.x * mv.x + global_basis.z * mv.y)


func _mouse_ok() -> bool:
	return not require_mouse_capture or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


# ------------------------------------------------------------------ simulation
func _physics_process(delta: float) -> void:
	_time_since_fire += delta
	# Pure Aura slows the world but not the gun, so the gun feel has to settle in real time too
	var feel_dt := delta * aura.time_compensation()
	_recoil_pitch = lerpf(_recoil_pitch, 0.0, minf(1.0, feel_dt * RECOIL_RECOVERY))
	_recoil_yaw = lerpf(_recoil_yaw, 0.0, minf(1.0, feel_dt * RECOIL_RECOVERY))
	if is_local and input_enabled and _mouse_ok() and not downed:
		var turn := Pad.turn(feel_dt)
		_yaw -= turn.x
		_pitch = clampf(_pitch - turn.y, PITCH_MIN, PITCH_MAX)
	rotation.y = _yaw + _recoil_yaw
	_pivot.rotation.x = clampf(_pitch + _recoil_pitch, PITCH_MIN, PITCH_MAX)
	_update_camera_shake(feel_dt)
	_glasses.visible = aura.is_active()
	# First-person presentation only. Use the live reload clock so jams, timing
	# bonuses, weapon swaps and Pure Aura always return to the firing pose.
	var drum := current_weapon == "gl"
	var progress := grenade_launcher.reload_progress() if drum else m60.reload_progress()
	var cant := smoothstep(0.0, 0.18, progress) - smoothstep(0.8, 1.0, progress)
	var seating := sin(PI * clampf((progress - 0.74) / 0.16, 0.0, 1.0))
	_weapon_mount.rotation = Vector3(0.13 * cant - 0.07 * seating, -0.15 * cant, (-0.48 if drum else 0.65) * cant)
	_weapon_mount.position = GUN_MOUNT + Vector3(-0.2, 0.05, -GUN_JAB_M) * sin(melee.progress() * PI)
	_weapon_mount.position += Vector3(-0.13, 0.065, 0.04) * cant + Vector3.UP * seating * 0.028
	if is_local:
		_body_vis.visible = not first_person and not _cam_arm.too_close

	traversal.tick(delta)
	if downed:
		landing.reset()
		traversal.force_exit()
		m60.trigger_held = false
		grenade_launcher.trigger_held = false
		velocity = Vector3(0, velocity.y - Tuning.get_float("movement.gravity_mps2") * delta, 0)
		_previous_tc = 1.0
		move_and_slide()
		_process_downed(delta)
		return

	_update_aim()

	var move := Vector2.ZERO
	if is_local and input_enabled:
		move = Pad.movement()
	var wish := global_basis.x * move.x + global_basis.z * move.y
	if bot_move_dir != Vector3.ZERO:
		wish = bot_move_dir
	wish.y = 0.0
	if wish.length() > 1.0:
		wish = wish.normalized()
	sprinting = is_local and input_enabled and Input.is_action_pressed("sprint") and wish.length() > 0.1 and not is_shooting()
	var horizontal: Vector3
	var tc := aura.time_compensation()  # Pure Aura slow-mo: hero keeps normal speed
	if traversal.is_attached():  # grinding a rail / swinging on a rope moves us directly
		_previous_tc = 1.0
		traversal.attached_step(delta * tc, wish)
		landing.track(delta * tc, 0.0)
		_after_move(wish, delta)
		return
	var speed := Tuning.get_float("movement.sprint_speed" if sprinting else "movement.walk_speed")
	# holding the trigger slows you down (last frame's trigger state; set below)
	if is_shooting():
		speed *= Tuning.get_float("movement.firing_speed_mult")
	speed *= Tuning.get_mod("movement.speed_mult", 1.0)
	if sprinting:
		speed *= Tuning.get_mod("movement.sprint_mult", 1.0)
	var dt := delta * tc
	velocity /= _previous_tc
	_previous_tc = tc
	horizontal = Vector3(velocity.x, 0, velocity.z)
	var sliding := traversal.mode == Traversal.Mode.SLIDE
	var hop := traversal.take_launch_up()
	var impulse := traversal.ground_velocity(dt)
	var push := traversal.take_knockback(dt)
	if sliding or hop > 0.0:
		horizontal = impulse
	elif is_on_floor():
		var rate := Tuning.get_float("movement.ground_brake_mps2" if wish.is_zero_approx() else "movement.ground_accel_mps2")
		horizontal = horizontal.move_toward(wish * speed, rate * dt)
	elif not wish.is_zero_approx():
		# Steer in air without stacking a second run speed on top of takeoff, and without
		# braking a faster launch (rope, rail) when he steers the way he is already flying.
		var air_speed := maxf(speed * wish.length(), horizontal.dot(wish.normalized()))
		horizontal = horizontal.move_toward(wish.normalized() * air_speed, Tuning.get_float("movement.air_accel_mps2") * dt)
	if not sliding and hop <= 0.0:
		horizontal += impulse
	if hop > 0.0:
		velocity.y = hop
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if is_on_floor() and hop <= 0.0:
		velocity.y = minf(velocity.y, 0.0)
	else:
		var gravity := Tuning.get_float("movement.gravity_mps2")
		if velocity.y < 0.0:
			gravity *= Tuning.get_float("movement.fall_gravity_mult")
		velocity.y -= gravity * dt
	var fall_mps := maxf(-velocity.y, 0.0)
	velocity += push
	velocity *= tc
	move_and_slide()
	velocity -= push * tc
	landing.track(dt, fall_mps)
	_after_move(wish, delta)


func _after_move(wish: Vector3, delta: float) -> void:
	var want_fire := force_fire or (is_local and input_enabled and _mouse_ok() and Input.is_action_pressed("fire"))
	m60.trigger_held = want_fire and current_weapon == "m60"
	grenade_launcher.trigger_held = want_fire and current_weapon == "gl"
	if (want_fire and can_fire()) or melee.is_swinging():
		_time_since_fire = 0.0

	_apply_aura_penalties(delta, wish)

	if global_position.y < Tuning.get_float("world.kill_plane_y"):
		_fell_into_void()


func _update_aim() -> void:
	var cam_xf := camera.global_transform
	var fwd := -cam_xf.basis.z
	var start := cam_xf.origin
	if not first_person:
		# start the ray level with the hero so nothing between camera and hero is hit
		start += fwd * maxf(fwd.dot(_pivot.global_position - start), 0.0)
	var range_m := Tuning.get_float("m60.range_m")
	var q := PhysicsRayQueryParameters3D.create(start, start + fwd * range_m, GameConst.MASK_HITSCAN, [get_rid()])
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	_aim_point = r["position"] if not r.is_empty() else start + fwd * range_m
	_aim_dir = fwd


## Running is discouraged: sprinting AWAY from enemies drains aura (advancing is exempt,
## the roll is free). Cowering (not firing for movement.cower_grace_s during a wave)
## drains a little.
func _apply_aura_penalties(delta: float, wish: Vector3) -> void:
	draining_aura = false
	if aura.is_active():
		return
	var to_enemy := _nearest_enemy_direction()
	if to_enemy == Vector3.ZERO:
		return
	if sprinting and wish.dot(to_enemy) < 0.0:
		aura.drain(Tuning.get_float("movement.sprint_away_aura_drain_per_s")
				* Tuning.get_mod("movement.sprint_away_drain_mult", 1.0) * delta)
		draining_aura = true
	if RunState.wave_active and _time_since_fire > Tuning.get_float("movement.cower_grace_s"):
		aura.drain(Tuning.get_float("movement.cower_aura_drain_per_s") * delta)
		draining_aura = true


func _nearest_enemy_direction() -> Vector3:
	var best := Vector3.ZERO
	var best_d := INF
	for n in get_tree().get_nodes_in_group("enemies"):
		var h := n as Node3D
		if h == null:
			continue
		var d := h.global_position.distance_squared_to(global_position)
		if d < best_d:
			best_d = d
			best = h.global_position - global_position
	best.y = 0.0
	return best.normalized() if best.length_squared() > 0.0001 else Vector3.ZERO


# ------------------------------------------------------------------ actions
func can_fire() -> bool:
	return not downed and not style.is_exposed() and not melee.is_swinging()


## Trigger down on a gun that can fire (not mid-reload). Slows him, and rules out sprinting.
func is_shooting() -> bool:
	return can_fire() and (m60.is_firing() or (grenade_launcher.trigger_held and not grenade_launcher.is_reloading()))


func try_activate_aura() -> bool:
	if downed:
		return false
	if aura.try_activate():
		m60.refill()  # unlimited from here: an empty belt must not lock the gun, in hand or not
		Events.one_liner_said.emit(self, _quips.pick(true))
		return true
	Events.hud_message.emit(self, "Aura not full yet", 1.0)
	return false


func swap_weapon() -> void:
	if not has_grenade_launcher:
		Events.hud_message.emit(self, "No power weapon - find the drum launcher in section 2", 1.5)
		return
	_equip("gl" if current_weapon == "m60" else "m60")


func _equip(weapon: String) -> void:
	current_weapon = weapon
	m60.visible = weapon == "m60"
	grenade_launcher.visible = weapon == "gl"
	m60.trigger_held = false
	grenade_launcher.trigger_held = false


func give_grenade_launcher() -> void:
	has_grenade_launcher = true
	grenade_launcher.give_full()
	Events.hud_message.emit(self, "DRUM GRENADE LAUNCHER - press G to swap", 2.5)


func on_power_weapon_empty() -> void:
	has_grenade_launcher = false
	_equip("m60")
	Events.hud_message.emit(self, "Drum empty. Dropped it.", 1.5)


func toggle_camera() -> void:
	set_first_person(not first_person)


func set_first_person(fp: bool) -> void:
	first_person = fp
	camera.reparent(_fp_anchor if fp else _cam_arm, false)
	camera.transform = Transform3D.IDENTITY
	if is_local:
		_body_vis.visible = not fp
	_mount_weapons()


## Third person: the guns ride in the commando's right hand (rig IK aims them).
## First person: they sit on the viewmodel mount under the camera.
func _mount_weapons() -> void:
	if model == null or _weapon_mount == null:
		return
	model.release_weapons(_weapon_mount)
	if not first_person or not is_local:
		var ws: Array[Node3D] = [m60, grenade_launcher]
		model.hold_weapons(ws)


func set_cigar_glow(on: bool) -> void:
	if on and model != null:
		model.play_cigar(Tuning.get_float("style.cigar_cast_s"), Tuning.get_float("style.cigar_hold_s"))


func add_recoil(kick: float) -> void:
	if aura.is_active():
		kick *= Tuning.get_float("feel.aura_recoil_mult")
	_recoil_pitch += kick
	_recoil_yaw += randf_range(-kick, kick) * 0.5


## Each M60 shot raises camera-shake trauma toward a level that ramps with how long
## the trigger has been held (feel.shake_min -> feel.shake_max over feel.shake_ramp_s).
## Trauma decays fast (feel.shake_decay_per_s), so it settles quickly on release.
func add_fire_shake(hold_s: float) -> void:
	var k := clampf(hold_s / maxf(Tuning.get_float("feel.shake_ramp_s"), 0.01), 0.0, 1.0)
	var target := lerpf(Tuning.get_float("feel.shake_min"), Tuning.get_float("feel.shake_max"), k)
	if aura.is_active():
		target *= Tuning.get_float("feel.aura_shake_mult")
	_shake = clampf(maxf(_shake, target), 0.0, 1.0)


# Shake moves the projection (h/v offset) and rolls about the view axis, so the aim
# ray (camera forward) is untouched: shake never costs accuracy.
func _update_camera_shake(delta: float) -> void:
	_shake = maxf(_shake - Tuning.get_float("feel.shake_decay_per_s") * delta, 0.0)
	if not is_local:
		return
	_shake_time += delta
	var amt := _shake * _shake  # squared trauma: tiny at low levels, punchy at the top
	var f := TAU * Tuning.get_float("feel.shake_freq_hz") * _shake_time
	var off := Tuning.get_float("feel.shake_offset_m") * amt
	camera.h_offset = off * (sin(f) * 0.6 + sin(f * 1.73 + 1.1) * 0.4)
	camera.v_offset = off * (sin(f * 1.31 + 2.3) * 0.6 + sin(f * 2.11) * 0.4)
	camera.rotation.z = deg_to_rad(Tuning.get_float("feel.shake_roll_deg")) * amt * sin(f * 0.87 + 0.5)


## Autopilot / tests: turn so the CROSSHAIR (camera ray) passes through p. The
## third-person camera sits off the shoulder, so aiming from the head would miss
## close targets by the shoulder offset; iterate from the camera position instead.
func look_at_point(p: Vector3) -> void:
	var pivot_pos := _pivot.global_position
	var cam_local := _pivot.global_basis.orthonormalized().inverse() * (camera.global_position - pivot_pos)
	for i in range(4):
		var b := Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
		var d := p - (pivot_pos + b * cam_local)
		if d.length_squared() < 0.0001:
			return
		_yaw = atan2(-d.x, -d.z)
		_pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), PITCH_MIN, PITCH_MAX)


# ------------------------------------------------------------------ queries
## Where shots start. First person: the viewmodel muzzle. Third person the gun swings in
## the hero's hand, so rounds leave from his gun shoulder instead: inside his own (excluded)
## capsule, so an enemy pressed up against the barrel can't sit behind the ray start.
func get_fire_origin(muzzle: Vector3) -> Vector3:
	if first_person:
		return muzzle
	return _pivot.global_position + global_basis.x * 0.3 + Vector3.DOWN * 0.2


func get_aim_point() -> Vector3:
	return _aim_point


func get_aim_direction() -> Vector3:
	return _aim_dir


func get_head_position() -> Vector3:
	return _pivot.global_position


func get_chest_position() -> Vector3:
	return global_position + Vector3.UP * 1.25


func get_view_camera() -> Camera3D:
	return camera


func is_downed() -> bool:
	return downed


func is_aura_active() -> bool:
	return aura.is_active()


## 1 / Engine.time_scale while this player's Pure Aura is up (else 1). Weapons can
## multiply their fire-rate accumulator by this to keep normal cadence under slow-mo.
func get_time_compensation() -> float:
	return aura.time_compensation()


func get_damage_mult() -> float:
	return aura.get_damage_mult() * (1.0 + Tuning.get_float("juice.damage_at_critical") * juice.ratio()
			+ Tuning.get_mod("juice.damage_per_stage_add", 0.0) * float(juice.stage))


func get_explosion_scale() -> float:
	return aura.get_explosion_scale()


func health_ratio() -> float:
	return clampf(health / maxf(Tuning.get_float("player.health"), 1.0), 0.0, 1.0)


# ------------------------------------------------------------------ economy
var _quips := AuraQuips.new()


func _on_enemy_killed(_enemy: Node3D, killer: Node, is_captain: bool, cause: String) -> void:
	if killer != self:
		return
	if is_local and not downed and not aura.is_active():
		var quip := _quips.blast_line(cause, Time.get_ticks_msec())
		if not quip.is_empty():
			Events.one_liner_said.emit(self, quip)
	var base := Tuning.get_float("combo.score_captain" if is_captain else "combo.score_henchman")
	if cause == "prop":
		base *= Tuning.get_float("combo.score_prop_kill_bonus")
	elif cause == "headshot":
		base *= Tuning.get_float("combo.score_headshot_bonus")
	elif cause == "melee":
		base *= Tuning.get_float("combo.score_melee_bonus")
	last_kill_score = combo.register_kill(base)
	aura.add_charge(last_kill_score)
	aura.on_kill()
	juice.add(Tuning.get_float("juice.per_captain" if is_captain else "juice.per_kill"))


func _on_medal(p: Node, _medal: String, _big: bool) -> void:
	if p == self:
		juice.add(Tuning.get_float("juice.per_medal"))


func _on_aura_finished(power: float) -> void:
	combo.frozen = false
	if not downed:
		Events.one_liner_said.emit(self, _quips.pick(false))
	Explosion.detonate(self, global_position + Vector3.UP, Tuning.get_float("aura.end_shockwave_radius_m") * power,
		Tuning.get_float("aura.end_shockwave_damage"), self, GameConst.HIT_SHOCKWAVE,
		Tuning.get_float("aura.end_shockwave_launch_mult"))


func _process(delta: float) -> void:
	combo.frozen = aura.is_active()
	# knee slide / grind / rope poses are animated on the skeleton by CommandoModel


func _on_wave_cleared(_section: int, _wave: int) -> void:
	# The lull is a regroup: heal up (prototype rule, see README known gaps).
	if not downed:
		health = Tuning.get_float("player.health")


func _on_section_cleared(_section: int) -> void:
	_not_today_used = 0


# ------------------------------------------------------------------ damage / downed
func take_damage(amount: float, _source: Node) -> void:
	if downed or god_mode or amount <= 0.0:
		return
	amount *= Tuning.get_mod("player.damage_taken_mult", 1.0) * aura.get_damage_taken_mult()
	amount = aura.absorb_damage(amount)
	if amount <= 0.0:
		return
	health -= amount
	if health <= 0.0:
		_go_down()


func _go_down() -> void:
	# Not Today: once per section, a FULL meter is spent to refuse the down.
	if float(_not_today_used) < Tuning.get_mod("aura.refuse_down_per_section", 0.0) and aura.is_ready():
		_not_today_used += 1
		aura.drain(aura.meter)
		health = Tuning.get_float("player.health")
		Explosion.detonate(self, global_position + Vector3.UP, Tuning.get_float("aura.end_shockwave_radius_m"),
			Tuning.get_float("aura.end_shockwave_damage"), self, GameConst.HIT_SHOCKWAVE)
		Events.hud_message.emit(self, "NOT TODAY - aura spent to stay up", 2.0)
		return
	downed = true
	health = 0.0
	_downed_t = 0.0
	if combo.kills >= Tuning.get_int("medals.lost_it_all_kills"):
		Events.medal_earned.emit(self, "Lost It All", false)
	combo.reset()
	juice.add(-Tuning.get_float("juice.down_loss"))
	aura.force_end()
	_body_vis.rotation.x = -PI * 0.45
	Events.player_downed.emit(self)


func _process_downed(delta: float) -> void:
	_downed_t += delta
	var others_up := false
	for n in get_tree().get_nodes_in_group("players"):
		var p := n as Player
		if p != null and p != self and not p.downed:
			others_up = true
	# Solo prototype: nobody can revive you, so you get up after revive_time_s.
	if not others_up and Tuning.get_bool("player.solo_auto_revive") and _downed_t >= Tuning.get_float("player.revive_time_s"):
		revive()
	elif _downed_t >= Tuning.get_float("player.downed_bleedout_s"):
		global_position = checkpoint
		revive()


func revive() -> void:
	downed = false
	health = Tuning.get_float("player.health")
	_body_vis.rotation.x = 0.0
	Events.player_revived.emit(self)


func _fell_into_void() -> void:
	combo.reset()
	global_position = checkpoint
	velocity = Vector3.ZERO
	landing.reset()
	Events.player_downed.emit(self)
	Events.hud_message.emit(self, "Fell into the void. Combo lost.", 2.0)
