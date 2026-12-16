class_name Henchman
extends CharacterBody3D
## Henchman (black uniform, side cap / helmet / ushanka, AK) and Captain (olive tunic,
## peaked cap, pistol) - ordinary humans, no bullet sponges. Bodies are rigged VillainModels
## (art/villains) animated procedurally: walk / run, aim and fire, hit snaps; deaths are
## skinned ragdolls.
##
## AI      : walk toward the nearest standing player (players group) on the navmesh.
##           Inside engage range with line of sight they keep advancing while firing
##           (henchman.engage_advance_mult) down to henchman.min_range_m, so nobody plugs
##           a chokepoint. A henchman that stops making progress sidesteps briefly.
## Captain : stats from tuning "captain.*"; rallies henchmen within rally_radius_m
##           (better aim, no panic). When he dies, nearby henchmen falter.
## Aura    : within aura.panic_radius_m of a player in Pure Aura, unrallied
##           henchmen panic and flee. Captains resist panic.
## Hits    : every bullet flinches (tilt + white flash), knocks back
##           (hit_knockback_mps) and briefly slows (flinch_s, flinch_speed_mult).
## Death   : instant "pop": collision drops off the bullet layers at once (so pierce
##           and the crowd behind are never blocked by a dying body), a burst of
##           particles, and a Corpse launched away from the shooter. Only
##           yeet_chance of deaths fly across the map screaming; the rest get a
##           quiet thud. The old shake-and-dance soaked bullets and is gone.

## PLACEHOLDER HOOK: point this at the original Wilhelm-style scream library folder
## (e.g. "res://audio/screams/") once it exists. Empty = no scream. Never ship
## the real Wilhelm recording or any other copyrighted audio.
const DEATH_SCREAM_LIBRARY_DIR := "res://audio/screams/"
const PIT_SCREAM_MPS := 5.0  ## falling at least this fast before he realises

enum Mode { ADVANCE, ENGAGE, PANIC, FALTER }

const BODY_HEIGHT := 1.8
const BODY_RADIUS := 0.35
const SCREAM_UNIT_SIZE := 14.0  # presentation: the rare scream carries across the room
const THUD_UNIT_SIZE := 4.0

static var _meshes: Dictionary = {}
static var _scream_streams: Array[AudioStream] = []
static var _scream_scan_done := false

var is_captain := false
var health := 30.0
var mode: Mode = Mode.ADVANCE

var _dead := false
var _gone := false
var _flinch_t := 0.0
var _flinch_tilt := Vector3.ZERO
var _flash_t := 0.0
var _launch_from := Vector3.ZERO
var _launch_mult := 1.0
var _last_instigator: Node = null
var _target: Player = null
var _think_t := 0.0
var _fire_cd := 1.0
var _falter_t := 0.0
var _rallied := false
var _has_los := false
var _panic_from := Vector3.ZERO
var _shove := Vector3.ZERO
var _burn_t := 0.0
var _burn_instigator: Node = null
var _fall_scream_played := false
static var pit_screams := 0  ## tests: must match deaths by falling
var _death_vel := Vector3.ZERO
var _death_flags := 0
var _visual: Node3D
var _agent: NavigationAgent3D
var model: VillainModel
var _gravity := 9.8
var _progress_anchor := Vector3.ZERO
var _progress_t := 0.0
var _sidestep := Vector3.ZERO
var _sidestep_t := 0.0
var _separation := Vector3.ZERO
var _emerge_left := 0.0   ## metres still to walk out of a SpawnDoor
var _emerge_dir := Vector3.ZERO
var hold_ground := false   ## stay on this ledge and shoot (set by SpawnDoor.hold_ledge)
var _post := Vector3.INF   ## his spot on the ledge


func setup(captain: bool) -> void:
	is_captain = captain


func _ready() -> void:
	add_to_group("enemies")
	if is_captain:
		add_to_group("captains")
	collision_layer = GameConst.LAYER_ENEMIES
	# No hard henchman-vs-henchman collision: crowds of capsules wedge in chokepoints.
	# Soft separation steering (_separation) keeps them spread instead.
	collision_mask = GameConst.LAYER_WORLD | GameConst.LAYER_PLAYERS | GameConst.LAYER_PROPS | GameConst.LAYER_DOORS
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	health = _stat("health")
	_fire_cd = randf_range(0.3, 1.0) * _stat("fire_interval_s")
	_think_t = randf() * 0.25

	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = BODY_RADIUS
	cap.height = BODY_HEIGHT
	shape.shape = cap
	shape.position.y = BODY_HEIGHT * 0.5
	add_child(shape)

	_visual = Node3D.new()
	add_child(_visual)
	_build_model()
	if is_captain:
		var marker := Label3D.new()
		marker.text = "CAPTAIN"
		marker.font_size = 40
		marker.outline_size = 8
		marker.modulate = Color(1.0, 0.3, 0.25)
		marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.no_depth_test = true
		marker.position = Vector3(0, 2.35, 0)
		_visual.add_child(marker)

	_agent = NavigationAgent3D.new()
	_agent.radius = BODY_RADIUS
	_agent.height = BODY_HEIGHT
	_agent.path_desired_distance = 0.75
	_agent.target_desired_distance = 1.0
	_agent.avoidance_enabled = false
	add_child(_agent)


## Body model. Overridden by GeneralBoss.
func _build_model() -> void:
	model = VillainModel.new()
	if is_captain:
		model.setup("captain", "pistol")
	else:
		model.setup(VillainModel.random_henchman_kind(), "ak")
	_visual.add_child(model)


## Stat lookup: captains read "captain.<key>" when present, else "henchman.<key>".
func _stat(key: String) -> float:
	if is_captain and Tuning.has_value("captain." + key):
		return Tuning.get_float("captain." + key)
	return Tuning.get_float("henchman." + key)


## Walk (or drop, from a hatch) out of a SpawnDoor: `dist` metres from `from` along `dir`,
## straight through the doorway, before the normal AI takes over.
func begin_emerge(from: Vector3, dir: Vector3, dist: float) -> void:
	global_position = from
	_emerge_dir = dir
	_emerge_left = dist
	if absf(dir.y) < 0.5:
		rotation.y = atan2(-dir.x, -dir.z)


## Ledge guard: take a spot a few metres along from the door, then stand and shoot.
func _hold_ledge_move() -> Vector3:
	if _post == Vector3.INF:
		var reach := Tuning.get_float("henchman.ledge_spread_m")
		_post = global_position + _emerge_dir.cross(Vector3.UP) * randf_range(-reach, reach)
	var to := _post - global_position
	to.y = 0.0
	if to.length() < 0.3:
		if _has_los or _target == null:
			return Vector3.ZERO
		# can't see anyone from here: step up to the rail on their side and look over
		to = _target.global_position - global_position
		to.y = 0.0
		if to.length() < 0.3:
			return Vector3.ZERO
		_post = global_position + to.normalized()
	var dir := to.normalized()
	var ahead := global_position + dir * 0.8 + Vector3.UP * 0.4
	var q := PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 1.2, GameConst.LAYER_WORLD)
	if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		_post = global_position  # edge: this will do
		return Vector3.ZERO
	return dir


func _emerge_step(delta: float) -> void:
	var key := "spawn_doors.walk_out_mps" if absf(_emerge_dir.y) < 0.5 else "spawn_doors.drop_mps"
	var speed := Tuning.get_float(key)
	velocity = _emerge_dir * speed
	global_position += velocity * delta
	_emerge_left -= speed * delta
	_drive_model(delta)


func get_chest_position() -> Vector3:
	return global_position + Vector3.UP * 1.25


func is_dead() -> bool:
	return _dead


func _physics_process(delta: float) -> void:
	if _gone:
		return
	if _dead:
		if _riddled_t >= 0.0:
			_tick_riddled(delta)
		return
	if _emerge_left > 0.0:
		_emerge_step(delta)
		return
	_update_flinch(delta)
	if _burn_t > 0.0:
		_burn_t -= delta
		take_hit(Tuning.get_float("m60.burn_dps") * delta, _burn_instigator, global_position, GameConst.HIT_BURN)
		if _dead:
			return
	_think_t -= delta
	if _think_t <= 0.0:
		_think_t = 0.25 + randf() * 0.1
		_think()

	var desired := Vector3.ZERO
	var speed := _stat("speed")
	if _flinch_t > 0.0:
		speed *= _stat("flinch_speed_mult")
	var face_dir := Vector3.ZERO
	match mode:
		Mode.PANIC:
			desired = global_position - _panic_from
			desired.y = 0.0
			desired = desired.normalized()
			speed *= Tuning.get_float("aura.panic_speed_mult")
			face_dir = desired
		Mode.FALTER:
			_falter_t -= delta
			if _falter_t <= 0.0:
				mode = Mode.ADVANCE
		Mode.ADVANCE:
			if _target != null:
				desired = _nav_direction(_target.global_position)
				face_dir = desired
		Mode.ENGAGE:
			if _target != null:
				face_dir = _target.global_position - global_position
				var flat_d := Vector2(face_dir.x, face_dir.z).length()
				if flat_d > Tuning.get_float("henchman.min_range_m"):
					desired = _nav_direction(_target.global_position) * Tuning.get_float("henchman.engage_advance_mult")
	desired = _apply_unstick(desired, delta)
	if mode != Mode.PANIC:
		desired += _separation * 0.6
	if hold_ground:
		desired = _hold_ledge_move()
	if face_dir.length_squared() > 0.001:
		var want := atan2(-face_dir.x, -face_dir.z)
		rotation.y = lerp_angle(rotation.y, want, minf(1.0, delta * 10.0))

	velocity.x = desired.x * speed + _shove.x
	velocity.z = desired.z * speed + _shove.z
	_shove = _shove.move_toward(Vector3.ZERO, delta * 12.0)
	if is_on_floor():
		velocity.y = minf(velocity.y, 0.0)
	else:
		velocity.y -= _gravity * delta
	move_and_slide()

	_drive_model(delta)

	if not _fall_scream_played and velocity.y < -PIT_SCREAM_MPS and _falling_to_his_death():
		_fall_scream_played = true
		pit_screams += 1
		_play_sound(_pick_death_stream(), 1.0, self)
	if global_position.y < Tuning.get_float("world.kill_plane_y"):
		_die(_last_instigator, global_position, GameConst.HIT_FALL)
		return

	if _target != null and (mode == Mode.ADVANCE or mode == Mode.ENGAGE):
		_fire_cd -= delta
		if _fire_cd <= 0.0:
			var jitter := Tuning.get_float("henchman.fire_jitter")
			_fire_cd = _stat("fire_interval_s") * randf_range(1.0 - jitter, 1.0 + jitter)
			if _has_los and global_position.distance_to(_target.global_position) <= _stat("shoot_range_m"):
				_shoot()


## Nothing under him all the way to the kill plane. (Depth alone proves nothing: plenty of
## rooms are built well below zero.)
func _falling_to_his_death() -> bool:
	var down := PhysicsRayQueryParameters3D.create(global_position, Vector3(global_position.x, Tuning.get_float("world.kill_plane_y"), global_position.z),
		GameConst.LAYER_WORLD | GameConst.LAYER_DOORS)
	return not is_on_floor() and get_world_3d().direct_space_state.intersect_ray(down).is_empty()


func _drive_model(delta: float) -> void:
	if model == null:
		return
	var aiming := _target != null and mode == Mode.ENGAGE and _has_los
	var aim := _target.get_chest_position() if _target != null else global_position - global_basis.z * 10.0 + Vector3.UP * 1.3
	model.drive(delta, velocity, aim, aiming, mode == Mode.PANIC)


# If we want to move but have not covered half a metre in stuck_after_s, sidestep for a
# moment (crowds at chokepoints). Cheap substitute for full crowd avoidance.
func _apply_unstick(desired: Vector3, delta: float) -> Vector3:
	if _sidestep_t > 0.0:
		_sidestep_t -= delta
		return (desired * 0.3 + _sidestep).normalized()
	if desired.length_squared() < 0.01:
		_progress_t = 0.0
		_progress_anchor = global_position
		return desired
	_progress_t += delta
	if global_position.distance_to(_progress_anchor) > 0.5:
		_progress_t = 0.0
		_progress_anchor = global_position
	elif _progress_t > Tuning.get_float("henchman.stuck_after_s"):
		_progress_t = 0.0
		_progress_anchor = global_position
		var side := desired.cross(Vector3.UP).normalized()
		_sidestep = side if randf() < 0.5 else -side
		_sidestep_t = 0.5
	return desired


func _think() -> void:
	_target = _nearest_player()
	_separation = Vector3.ZERO
	for n in get_tree().get_nodes_in_group("enemies"):
		if n == self:
			continue
		var away := global_position - (n as Node3D).global_position
		away.y = 0.0
		var d := away.length()
		if d < BODY_RADIUS * 3.0 and d > 0.001:
			_separation += away / d * (1.0 - d / (BODY_RADIUS * 3.0))
	if _separation.length() > 1.0:
		_separation = _separation.normalized()
	_rallied = false
	if not is_captain:
		var rr := Tuning.get_float("captain.rally_radius_m")
		for c in get_tree().get_nodes_in_group("captains"):
			var cap := c as Henchman
			if cap != null and not cap.is_dead() and cap.global_position.distance_to(global_position) <= rr:
				_rallied = true
				break
	if mode == Mode.FALTER:
		return
	# Panic: Pure Aura nearby, unless rallied by a living captain or a captain myself.
	var panic_source: Player = null
	if not is_captain and not _rallied:
		var pr := Tuning.get_float("aura.panic_radius_m")
		for n in get_tree().get_nodes_in_group("players"):
			var p := n as Player
			if p != null and p.is_aura_active() and p.global_position.distance_to(global_position) <= pr:
				panic_source = p
				break
	if panic_source != null:
		mode = Mode.PANIC
		_panic_from = panic_source.global_position
		return
	if _target == null:
		mode = Mode.ADVANCE
		return
	_has_los = _line_of_sight(_target)
	var dist := global_position.distance_to(_target.global_position)
	var engage := _stat("engage_range_m")
	if _has_los and dist <= engage:
		mode = Mode.ENGAGE
	else:
		mode = Mode.ADVANCE
	_agent.target_position = _target.global_position


func _nearest_player() -> Player:
	var best: Player = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("players"):
		var p := n as Player
		if p == null or p.is_downed():
			continue
		var d := p.global_position.distance_squared_to(global_position)
		if d < best_d:
			best_d = d
			best = p
	return best


func _nav_direction(goal: Vector3) -> Vector3:
	var dir := Vector3.ZERO
	var map := _agent.get_navigation_map()
	if map.is_valid() and NavigationServer3D.map_get_iteration_id(map) > 0:
		var next := _agent.get_next_path_position()
		dir = next - global_position
		dir.y = 0.0
	if dir.length_squared() < 0.01:
		dir = goal - global_position  # fallback: straight at the player
		dir.y = 0.0
	return dir.normalized() if dir.length_squared() > 0.0001 else Vector3.ZERO


func _line_of_sight(p: Player) -> bool:
	var from := global_position + Vector3.UP * 1.5
	var q := PhysicsRayQueryParameters3D.create(from, p.get_chest_position(), GameConst.LAYER_WORLD | GameConst.LAYER_DOORS)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _shoot() -> void:
	var from := global_position + Vector3.UP * 1.2 + global_basis.x * 0.25 - global_basis.z * 0.6
	if model != null:
		model.on_shot()
		var mz := model.muzzle_position()
		if mz.distance_to(global_position + Vector3.UP * 1.2) < 1.5:
			from = mz
	var aim := _target.get_chest_position()
	var accuracy := _stat("accuracy")
	if _rallied:
		accuracy *= Tuning.get_float("captain.rally_accuracy_mult")
	var dir := (aim - from).normalized()
	var hit := randf() < clampf(accuracy, 0.0, 1.0)
	if not hit:
		dir = M60.spread_direction(dir, deg_to_rad(Tuning.get_float("henchman.miss_spread_deg")))
		# make sure a "miss" really misses the chest
		if dir.angle_to((aim - from).normalized()) < deg_to_rad(1.5):
			dir = dir.rotated(Vector3.UP, deg_to_rad(3.0))
	var end := from + dir * _stat("shoot_range_m")
	var q := PhysicsRayQueryParameters3D.create(from, end, GameConst.MASK_ENEMY_SHOT, [get_rid()])
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty():
		end = r["position"]
		var victim := r["collider"] as Player
		if victim != null:
			victim.take_damage(_stat("damage"), self)
	Tracer.spawn(self, from, end, Color(1.0, 0.3, 0.2), 0.025, 0.06)


func falter(seconds: float) -> void:
	if _dead or is_captain:
		return
	mode = Mode.FALTER
	_falter_t = seconds


func apply_burn(seconds: float, instigator: Node) -> void:
	if _dead:
		return
	_burn_t = maxf(_burn_t, seconds)
	_burn_instigator = instigator


func take_hit(amount: float, instigator: Node, from_pos: Vector3, flags: int, launch_mult: float = 1.0) -> void:
	if _gone or _dead:
		return
	if instigator != null:
		_last_instigator = instigator
	health -= amount
	if (flags & GameConst.HIT_BULLET) != 0:
		var push := global_position - from_pos
		push.y = 0.0
		push = push.normalized() if push.length_squared() > 0.0001 else -global_basis.z
		var knock := _stat("hit_knockback_mps")
		var km := Tuning.get_mod("henchman.ragdoll_impulse_mult", 1.0)
		if km > 1.0:
			knock += Tuning.get_float("m60.hit_shove_mps") * (km - 1.0)
		_shove += push * knock
		_flinch(push)
	if health <= 0.0:
		var lm := launch_mult
		if (flags & GameConst.HIT_EXPLOSION) != 0:
			lm *= Tuning.get_float("explosions.ragdoll_launch_mult")
		_launch_mult = lm
		_die(instigator, from_pos, flags)


## True if a shot along `dir` from `from` passes through the head (the model's real head
## bone, so it follows the animation).
func is_headshot(from: Vector3, dir: Vector3) -> bool:
	if model == null or model.skeleton == null:
		return false
	var k := model.height / 1.86
	var head := model.bone_global("Head") + Vector3.UP * Tuning.get_float("headshot.center_up_m") * k
	var to := head - from
	return (to - dir * to.dot(dir)).length() <= Tuning.get_float("headshot.radius_m") * k


func headshot_damage_mult() -> float:
	return Tuning.get_float("headshot.damage_mult")


## Pushed without damage (aura pulse).
func shove(push: Vector3) -> void:
	if _gone or _dead:
		return
	_shove += push
	_flinch(push)


func _flinch(push: Vector3) -> void:
	_flinch_t = _stat("flinch_s")
	_flash_t = Tuning.get_float("feel.hit_flash_s")
	var local := global_basis.inverse() * push
	var tilt := deg_to_rad(Tuning.get_float("feel.flinch_tilt_deg")) * randf_range(0.7, 1.2)
	_flinch_tilt = Vector3(local.z * tilt, randf_range(-0.3, 0.3) * tilt, -local.x * tilt)
	if model != null:
		model.on_hit(push)


func _update_flinch(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= delta
	if _flinch_t > 0.0:
		_flinch_t = maxf(_flinch_t - delta, 0.0)
		var k := _flinch_t / maxf(_stat("flinch_s"), 0.001)
		_visual.rotation = _flinch_tilt * k
	elif _visual.rotation != Vector3.ZERO:
		_visual.rotation = Vector3.ZERO


func _die(instigator: Node, from_pos: Vector3, flags: int) -> void:
	if _dead:
		return
	_dead = true
	remove_from_group("enemies")
	remove_from_group("captains")
	add_to_group("dying")
	collision_mask = 0
	collision_layer = 0  # off the hitscan layer now: pierce and the crowd behind pass freely
	_death_vel = Vector3(velocity.x, 0.0, velocity.z)
	_death_flags = flags
	velocity = Vector3.ZERO
	_launch_from = from_pos
	Events.enemy_killed.emit(self, instigator, is_captain, GameConst.cause_from_flags(flags))
	if is_captain:
		_on_captain_death()
	if (flags & GameConst.HIT_FALL) != 0:
		_gone = true
		queue_free()
		return
	if not _try_riddled():
		_become_ragdoll()


func _on_captain_death() -> void:
	var rr := Tuning.get_float("captain.rally_radius_m")
	for n in get_tree().get_nodes_in_group("enemies"):
		var h := n as Henchman
		if h != null and h.global_position.distance_to(global_position) <= rr:
			h.falter(Tuning.get_float("captain.falter_s"))
	if randf() < Tuning.get_float("captain.drop_power_weapon_chance"):
		var pickup := Pickup.new()
		pickup.kind = Pickup.KIND_GRENADE_LAUNCHER
		get_parent().add_child.call_deferred(pickup)
		pickup.set_deferred("position", global_position + Vector3.UP * 0.6)


var _ledge_dir := Vector3.ZERO


## Picks the cheesiest death that fits where he is and what he was doing.
## away: flat direction from the shooter.
func _pick_death_style(away: Vector3) -> Ragdoll.Style:
	if (_death_flags & GameConst.HIT_EXPLOSION) != 0:
		return Ragdoll.Style.BLAST
	if randf() < Tuning.get_float("ragdoll.ledge_chance"):
		_ledge_dir = _find_ledge(-away)
		if _ledge_dir != Vector3.ZERO:
			return Ragdoll.Style.LEDGE_FLIP
	if _death_vel.dot(-away) > Tuning.get_float("ragdoll.run_min_mps") and randf() < Tuning.get_float("ragdoll.run_chance"):
		return Ragdoll.Style.RUN_FALL
	var r := randf()
	if r < Tuning.get_float("ragdoll.spin_chance"):
		return Ragdoll.Style.SPIN
	if r < Tuning.get_float("ragdoll.spin_chance") + Tuning.get_float("ragdoll.backflip_chance"):
		return Ragdoll.Style.BACKFLIP
	return Ragdoll.Style.VARIED


## A drop within ragdoll.ledge_reach_m with nothing in the way, favouring `prefer` (toward
## the shooter, so he flips at the camera). ZERO if there is none.
func _find_ledge(prefer: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var mask := GameConst.LAYER_WORLD | GameConst.LAYER_DOORS
	var reach := Tuning.get_float("ragdoll.ledge_reach_m")
	var drop := Tuning.get_float("ragdoll.ledge_drop_m")
	var chest := global_position + Vector3.UP * 1.2
	for i in range(8):  # prefer, then fanning out to either side
		var step := float((i + 1) / 2) * (1.0 if i % 2 == 1 else -1.0)
		var d := prefer.rotated(Vector3.UP, step * PI / 4.0)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + d * (reach + 0.6), mask)).is_empty():
			continue
		var over := chest + d * reach
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * (1.2 + drop), mask)).is_empty():
			return d
	return Vector3.ZERO


# ---- riddled: thrown back onto his knees, shoulders rocking with every hit, then timber
static var _riddled_now := 0
var _riddled_t := -1.0       ## >= 0 while the death is playing
var _riddled_hit_t := 0.0
var _riddled_side := 1.0
var _riddled_tip := 1.0      ## 1 = ends on his back, -1 = on his face
var _riddled_rock := Vector2.ZERO
var _riddled_fire_t := 0.0


func _try_riddled() -> bool:
	if (_death_flags & GameConst.HIT_BULLET) == 0 or model == null or model.rig == null or not is_on_floor():
		return false
	if _riddled_now >= Tuning.get_int("ragdoll.riddled_max_active") or randf() >= Tuning.get_float("ragdoll.riddled_chance"):
		return false
	_start_riddled()
	return true


func _start_riddled() -> void:
	_riddled_now += 1
	_riddled_t = 0.0
	_riddled_tip = 1.0 if randf() < 0.5 else -1.0
	_visual.rotation = Vector3.ZERO
	tree_exiting.connect(_end_riddled)
	ImpactFx.death_pop(self, get_chest_position(), _riddled_away(), _shared_mat("captain" if is_captain else "henchman").albedo_color)


func _end_riddled() -> void:
	if _riddled_t >= 0.0:
		_riddled_t = -1.0
		_riddled_now -= 1


func _riddled_away() -> Vector3:
	var d := global_position - _launch_from
	d.y = 0.0
	return d.normalized() if d.length_squared() > 0.0001 else global_basis.z


func _tick_riddled(delta: float) -> void:
	_riddled_t += delta
	var away := _riddled_away()
	var riddle_s := Tuning.get_float("ragdoll.riddled_s")
	var rig := model.rig
	rig.skip = 0
	rotation.y = lerp_angle(rotation.y, atan2(away.x, away.z), minf(1.0, delta * 14.0))
	var k := model.height / 1.86
	var b := model.global_basis.orthonormalized()
	if _riddled_t < riddle_s:  # ---- on the way down and kneeling, taking the whole belt
		rig.pose_mode = CommandoRig.POSE_KNEEL
		# staggers on bent knees first, then they give way
		var drop_s := Tuning.get_float("ragdoll.riddled_drop_s")
		var stand_s := Tuning.get_float("ragdoll.riddled_stand_s")
		rig.pose_w = 0.3 * smoothstep(0.0, 0.2, _riddled_t) + 0.7 * smoothstep(stand_s, stand_s + drop_s, _riddled_t)
		_riddled_hit_t -= delta
		if _riddled_hit_t <= 0.0:
			_riddled_hit_t = Tuning.get_float("ragdoll.riddled_hit_interval_s") * randf_range(0.8, 1.25)
			_riddled_side = -_riddled_side
			var rock := deg_to_rad(Tuning.get_float("ragdoll.riddled_rock_deg"))
			_riddled_rock = Vector2(_riddled_side * randf_range(0.7, 1.2), _riddled_side * randf_range(0.2, 0.6)) * rock
			var at := model.bone_global("Chest") + b.x * _riddled_side * 0.16 * k + Vector3.UP * randf_range(-0.15, 0.15) * k
			ImpactFx.flesh_hit(self, at, away)
			model.on_hit(away, 0.35, 0.3)
			_riddled_sound()
		_riddled_fire_t -= delta
		if _riddled_fire_t <= 0.0 and model.muzzle != null and _riddled_t < riddle_s * 0.7:
			_riddled_fire_t = Tuning.get_float("ragdoll.death_fire_interval_s")
			Ragdoll.fire_wild(self, self, model.muzzle)
	else:  # ---- last hit: hang for a beat, then topple stiff as a plank
		_riddled_rock = Vector2.ZERO
		var fall := (_riddled_t - riddle_s - Tuning.get_float("ragdoll.riddled_hang_s")) / Tuning.get_float("ragdoll.riddled_fall_s")
		if fall > 0.0:
			var f := minf(fall, 1.0)
			f *= f
			rig.pose_w = 1.0 - f  # legs straighten as he goes, so the ragdoll takes over cleanly
			model.rotation.x = _riddled_tip * deg_to_rad(80.0) * f
			model.position = Vector3(0.0, 0.15 * f, -_riddled_tip * 0.45 * k * f)
			if fall >= 1.0:
				_become_ragdoll(Ragdoll.Style.RIDDLED)
				return
	rig.rock = rig.rock.lerp(_riddled_rock, minf(1.0, delta * 22.0))
	rig.arms_w = minf(rig.pose_w * 3.0, 1.0)
	var sh := model.bone_global("Chest") + b.y * 0.15 * k
	var wob := rig.rock.x * 0.5
	# free arm thrown up, gun arm out wide and still squeezing
	rig.arm_target_l_global = sh + (-b.x * 0.45 + b.y * (0.5 + wob) + b.z * 0.1) * k
	rig.arm_target_r_global = sh + (b.x * 0.5 - b.y * (0.1 + wob) - b.z * 0.25) * k
	model.drive(delta, Vector3.ZERO, global_position - away * 10.0 + Vector3.UP * 5.0, false)


func _riddled_sound() -> void:
	var snd := AudioStreamPlayer3D.new()
	snd.stream = ProceduralSfx.flesh_hit()
	snd.pitch_scale = randf_range(0.8, 1.2)
	snd.volume_db = Tuning.get_float("ragdoll.riddled_hit_volume_db")
	snd.finished.connect(snd.queue_free)
	add_child(snd)
	snd.play()


## forced: a Ragdoll.Style to use instead of rolling one (-1 = roll).
func _become_ragdoll(forced: int = -1) -> void:
	if _gone:
		return
	_gone = true
	var dir := global_position - _launch_from
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		dir = global_basis.z
	var flat := dir.normalized()
	dir = (flat + Vector3.UP * Tuning.get_float("henchman.death_launch_up")).normalized()
	var speed := Tuning.get_float("henchman.ragdoll_impulse") * Tuning.get_mod("henchman.ragdoll_impulse_mult", 1.0) * _launch_mult
	if forced < 0:
		ImpactFx.death_pop(self, get_chest_position(), flat, _shared_mat("captain" if is_captain else "henchman").albedo_color)
	# Rarely someone gets yeeted across the map, and only he screams. Everyone else thuds.
	var yeet := forced < 0 and randf() < _stat("yeet_chance")
	var stream: AudioStream = null
	var vol := Tuning.get_float("feel.death_thud_volume_db")
	var unit := THUD_UNIT_SIZE
	if yeet:
		stream = _pick_death_stream()
		vol = Tuning.get_float("feel.scream_volume_db")
		unit = SCREAM_UNIT_SIZE
	elif ProceduralSfx.can_thud():
		stream = ProceduralSfx.death_thud(randi())
	var death := Ragdoll.Style.YEET if yeet else (_pick_death_style(flat) if forced < 0 else forced as Ragdoll.Style)
	var axis0 := flat.cross(Vector3.UP).normalized()
	if death == Ragdoll.Style.RIDDLED:
		dir = flat * _riddled_tip
	elif death == Ragdoll.Style.LEDGE_FLIP:
		dir = _ledge_dir
	elif death == Ragdoll.Style.RUN_FALL:
		dir = _death_vel.normalized()
		speed = _death_vel.length()
	elif death == Ragdoll.Style.SPIN or death == Ragdoll.Style.BACKFLIP:
		dir = flat
	if Ragdoll.can_spawn():
		var rd := Ragdoll.new()
		rd.setup(_shared_mat("captain_dead" if is_captain else "henchman_dead"), _shared_mat("visor"),
			Tuning.get_float("henchman.corpse_lifetime_s"), stream, vol, unit, is_captain)
		if model != null and model.skeleton != null:
			rd.set_model_pending()
			get_parent().add_child(rd)
			rd.global_transform = model.global_transform
			rd.bind_model(model)
			model = null
			rd.launch(dir, speed, axis0, death)
			queue_free()
			return
		get_parent().add_child(rd)
		rd.global_transform = Transform3D(global_basis, global_position + Vector3.UP * BODY_HEIGHT * 0.62)
		rd.launch(dir, speed, axis0, death)
		queue_free()
		return
	var corpse := Corpse.new()
	corpse.setup(_shared_mesh("capsule"), _shared_mat("captain_dead" if is_captain else "henchman_dead"),
		Tuning.get_float("henchman.corpse_lifetime_s"), stream, vol, unit)
	get_parent().add_child(corpse)
	corpse.global_transform = Transform3D(global_basis, global_position + Vector3.UP * BODY_HEIGHT * 0.5)
	corpse.linear_velocity = dir * speed
	var spin := Tuning.get_float("henchman.death_spin_rad_s")
	var axis := flat.cross(Vector3.UP).normalized()
	corpse.angular_velocity = -axis * spin * randf_range(0.6, 1.2) + Vector3(randf_range(-2, 2), randf_range(-3, 3), randf_range(-2, 2))
	queue_free()


static func _pick_death_stream() -> AudioStream:
	if not _scream_scan_done:
		_scream_scan_done = true
		if DEATH_SCREAM_LIBRARY_DIR != "" and DirAccess.dir_exists_absolute(DEATH_SCREAM_LIBRARY_DIR):
			var seen := {}
			for raw in DirAccess.get_files_at(DEATH_SCREAM_LIBRARY_DIR):
				var f := raw.trim_suffix(".import")  # exported builds only list the .import stubs
				if seen.has(f):
					continue
				seen[f] = true
				if f.get_extension().to_lower() in ["ogg", "wav", "mp3"]:
					var s := load(DEATH_SCREAM_LIBRARY_DIR.path_join(f)) as AudioStream
					if s != null:
						_scream_streams.append(s)
	if not _scream_streams.is_empty():
		return _scream_streams[randi() % _scream_streams.size()]
	return null


func _play_sound(stream: AudioStream, volume_db_offset: float, at: Node3D) -> void:
	if stream == null or not ProceduralSfx.can_yelp():
		return
	var snd := AudioStreamPlayer3D.new()
	snd.stream = stream
	snd.pitch_scale = randf_range(0.85, 1.2)
	snd.volume_db = volume_db_offset
	snd.finished.connect(snd.queue_free)
	at.add_child(snd)
	snd.play()


static func _shared_mesh(key: String) -> Mesh:
	if not _meshes.has(key):
		match key:
			"capsule":
				var c := CapsuleMesh.new()
				c.radius = BODY_RADIUS
				c.height = BODY_HEIGHT
				_meshes[key] = c
			"visor":
				var b := BoxMesh.new()
				b.size = Vector3(0.4, 0.14, 0.12)
				_meshes[key] = b
			"gun":
				var g := BoxMesh.new()
				g.size = Vector3(0.07, 0.1, 0.6)
				_meshes[key] = g
			"beret":
				var br := CylinderMesh.new()
				br.top_radius = 0.26
				br.bottom_radius = 0.3
				br.height = 0.1
				_meshes[key] = br
	return _meshes[key]


static func _shared_mat(key: String) -> StandardMaterial3D:
	var mk := "mat_" + key
	if not _meshes.has(mk):
		var m := StandardMaterial3D.new()
		match key:
			"henchman":
				m.albedo_color = Color(0.95, 0.8, 0.1)
			"henchman_dead":
				m.albedo_color = Color(0.7, 0.58, 0.08)
			"captain":
				m.albedo_color = Color(0.85, 0.12, 0.1)
			"captain_dead":
				m.albedo_color = Color(0.55, 0.08, 0.06)
			"beret":
				m.albedo_color = Color(0.5, 0.05, 0.05)
			"hit_flash":
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.albedo_color = Color(1.0, 0.95, 0.9)
			_:
				m.albedo_color = Color(0.08, 0.08, 0.1)
		_meshes[mk] = m
	return _meshes[mk]
