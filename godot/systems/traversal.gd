class_name Traversal
extends Node
## Per-player stunt traversal: rail GRIND, rope SWING and KNEE SLIDE. You keep firing
## in all three, and kills made during one (plus traversal.bonus_linger_s after)
## score with an extra multiplier bonus on top of the combo (Combo.traversal_bonus).
##
##   SPACE near a rail      -> snap on and grind along it (direction = where you face)
##   SPACE near a rope end  -> grab and swing (W/S pumps); SPACE again lets go
##   SPACE while attached   -> hop off with momentum (there is no combat roll)
##   C / Ctrl while moving  -> knee slide (fast, decays, fire freely)
##
## FLOW: start another stunt within traversal.flow_window_s of the last one and the chain
## grows. Every link past the first adds to the multiplier (1, 2, then 3 a link), tops up the
## combo timer, charges aura and builds mass. Each rail and rope counts once per chain, and
## slide into slide doesn't count, so you have to keep moving. SPACE on a rail or rope jumps
## straight to the next one in reach. The combo timer waits while you are on either.
## Rails and ropes are GrindRail / SwingRope nodes in the "grind_rails" / "swing_ropes" groups.

enum Mode { NONE, GRIND, SWING, SLIDE }
const MODE_NAMES := {Mode.GRIND: "GRIND", Mode.SWING: "SWING", Mode.SLIDE: "KNEE SLIDE"}

var player: Player
var mode := Mode.NONE
var _linger := 0.0
var _launch := Vector3.ZERO  ## one-shot dismount impulse
var _knockback := Vector3.ZERO
var _launch_up := 0.0
# grind
var _rail: GrindRail
var _rail_s := 0.0
var _rail_dir := 1.0
var _grind_speed := 0.0
# swing
var _rope: SwingRope
var _swing_pos := Vector3.ZERO  ## offset from the anchor (length-constrained)
var _swing_vel := Vector3.ZERO
var _swing_t := 0.0
# slide
var _slide_dir := Vector3.ZERO
var _slide_t := 0.0
var _cooldown := 0.0
# flow
var flow_names: Array[String] = []
var _flow_t := 0.0
var _flow_used: Array[int] = []  ## rails / ropes already counted in this chain


## How long you can hang on a rope (Iron Grip adds per rank; rank 3 = never let go).
static func swing_hold_s() -> float:
	if Tuning.get_mod("traversal.swing_hold_infinite", 0.0) > 0.5:
		return INF
	return Tuning.get_float("traversal.swing_hold_s") + Tuning.get_mod("traversal.swing_hold_add", 0.0)


## Knee slide length (Kneepads augment adds per rank, max rank 3).
static func slide_s() -> float:
	return Tuning.get_float("traversal.slide_s") + Tuning.get_mod("traversal.slide_s_add", 0.0)


func is_attached() -> bool:
	return mode == Mode.GRIND or mode == Mode.SWING


func current_bonus() -> float:
	match mode:
		Mode.GRIND:
			return Tuning.get_float("traversal.grind_mult_bonus") + Tuning.get_mod("traversal.grind_mult_bonus_add", 0.0)
		Mode.SWING:
			return Tuning.get_float("traversal.swing_mult_bonus") + Tuning.get_mod("traversal.swing_mult_bonus_add", 0.0)
		Mode.SLIDE:
			return Tuning.get_float("traversal.slide_mult_bonus") + Tuning.get_mod("traversal.slide_mult_bonus_add", 0.0)
	return Tuning.get_float("traversal.linger_mult_bonus") if _linger > 0.0 else 0.0


## SPACE: dismount if attached, else try to grab a rail or rope.
func on_jump_pressed() -> bool:
	if is_attached():
		if not _transfer():
			_dismount(true)
		return true
	if _cooldown > 0.0:
		return false
	# facing a rope you can reach beats the railing you are standing at
	return _try_swing(true) or _try_grind() or _try_swing()


## Links in the current chain (0 = none).
func flow_links() -> int:
	return flow_names.size()


## 1 -> 0 while the chain waits for the next stunt; 1 during one.
func flow_ratio() -> float:
	if flow_names.is_empty():
		return 0.0
	return 1.0 if mode != Mode.NONE else clampf(_flow_t / maxf(Tuning.get_float("traversal.flow_window_s"), 0.01), 0.0, 1.0)


## On a rail or rope: leap straight onto another one in reach. False if there is none.
func _transfer() -> bool:
	var rope := _rope
	var rail := _rail
	if not (_try_swing(true) or _try_grind()):
		return false
	if rope != null and rope != _rope:
		rope.set_hand(Vector3.INF)
	if mode == Mode.GRIND:
		_rope = null
	else:
		_rail = null
	return rope != _rope or rail != _rail


func _reach_mult() -> float:
	return Tuning.get_float("traversal.flow_reach_mult") if flow_links() > 0 else 1.0


func _flow_skip(n: Object) -> bool:
	return is_attached() and _flow_used.has(n.get_instance_id())


func _link_flow(m: Mode) -> void:
	var what: Object = _rail if m == Mode.GRIND else _rope
	var label: String = MODE_NAMES[m]
	if flow_names.is_empty():
		flow_names = [label]
		_flow_used.clear()
	elif (m == Mode.SLIDE and flow_names[-1] == label) or (what != null and m != Mode.SLIDE and _flow_used.has(what.get_instance_id())):
		pass  # nothing new: the chain stays alive but doesn't grow
	else:
		flow_names.append(label)
		var links := flow_links()
		var gain := player.combo.add_flow(minf(float(links - 1) * Tuning.get_float("traversal.flow_mult_step"), Tuning.get_float("traversal.flow_mult_max")))
		player.aura.add_charge(Tuning.get_float("traversal.flow_aura") * float(links - 1))
		player.juice.add(Tuning.get_float("juice.per_flow_link"))
		Events.flow_chained.emit(player, links, flow_names, gain)
	if what != null and m != Mode.SLIDE:
		_flow_used.append(what.get_instance_id())


func try_slide(wish: Vector3) -> bool:
	if mode != Mode.NONE or _cooldown > 0.0 or wish.length() < 0.2 or not player.is_on_floor():
		return false
	# forward or at an angle, never backwards
	var fwd := _facing()
	var dir := Vector3(wish.x, 0, wish.z).normalized()
	if dir.dot(fwd) < -0.05:
		return false
	var limit := deg_to_rad(Tuning.get_float("traversal.slide_max_angle_deg"))
	_slide_dir = fwd.rotated(Vector3.UP, clampf(fwd.signed_angle_to(dir, Vector3.UP), -limit, limit))
	_slide_t = slide_s()
	_enter(Mode.SLIDE)
	return true


## Touchdown slide (Landing): goes off even from an unfinished slide or cooldown, and
## forwards if he wasn't steering.
func landing_slide(wish: Vector3) -> bool:
	if mode == Mode.SLIDE:
		_exit()
	_cooldown = 0.0
	return try_slide(wish) or try_slide(_facing())


func _facing() -> Vector3:
	var f := -player.global_basis.z
	return Vector3(f.x, 0, f.z).normalized()


## Slide direction relative to where he faces (rad, + = left), so his knees point along it.
func slide_yaw() -> float:
	return _facing().signed_angle_to(_slide_dir, Vector3.UP) if mode == Mode.SLIDE else 0.0


## Attached modes move the player directly; call instead of normal movement.
func attached_step(dt: float, wish: Vector3) -> void:
	if mode == Mode.GRIND:
		_grind_step(dt)
	elif mode == Mode.SWING:
		_swing_step(dt, wish)


## Horizontal velocity contribution while sliding / after a hop-off.
func ground_velocity(dt: float) -> Vector3:
	var v := Vector3.ZERO
	if mode == Mode.SLIDE:
		_slide_t -= dt
		var k := clampf(_slide_t / maxf(slide_s(), 0.01), 0.0, 1.0)
		v = _slide_dir * Tuning.get_float("traversal.slide_speed_mps") * (0.35 + 0.65 * k)
		if _slide_t <= 0.0 or _slide_dir.dot(_facing()) < -0.2:  # done, or spun round: no backwards slides
			_exit()
	v += _launch
	_launch = Vector3.ZERO  # player velocity now carries the impulse between ticks
	return v


func take_launch_up() -> float:
	var u := _launch_up
	_launch_up = 0.0
	return u


func tick(dt: float) -> void:
	if mode == Mode.NONE and not flow_names.is_empty():
		_flow_t -= dt
		if _flow_t <= 0.0:
			flow_names.clear()
	_cooldown = maxf(_cooldown - dt, 0.0)
	if _linger > 0.0:
		_linger = maxf(_linger - dt, 0.0)
		if _linger <= 0.0:
			_push_bonus()


## Trap push is external, independent of ground braking.
func knock(push: Vector3) -> void:
	_knockback = Vector3(push.x, 0, push.z)


func take_knockback(dt: float) -> Vector3:
	var push := _knockback
	_knockback = push.move_toward(Vector3.ZERO, Tuning.get_float("traversal.launch_decay_mps2") * dt)
	return push


func force_exit() -> void:
	_knockback = Vector3.ZERO
	_launch = Vector3.ZERO
	_launch_up = 0.0
	if mode != Mode.NONE:
		_exit()


# ------------------------------------------------------------------ grind
## The rail SPACE would take from here: {rail, s, dir, speed}, or {} when none will have you.
func _grind_target() -> Dictionary:
	var best: GrindRail = null
	var best_d := Tuning.get_float("traversal.grind_snap_m") * _reach_mult()
	var best_s := 0.0
	var feet := player.global_position
	for n in player.get_tree().get_nodes_in_group("grind_rails"):
		var r := n as GrindRail
		if r == null or _flow_skip(r):
			continue
		var s := r.closest_s(feet)
		var d := r.point_at(s).distance_to(feet + Vector3.UP * 0.4)
		if d < best_d:
			best_d = d
			best = r
			best_s = s
	if best == null:
		return {}
	var face := -player.global_basis.z
	var dir := 1.0 if face.dot(best.tangent_at(best_s)) >= 0.0 else -1.0
	var tangent := best.tangent_at(best_s) * dir
	var approach := player.velocity.dot(tangent) / player.aura.time_compensation()
	if tangent.y > 0.0 and approach < Tuning.get_float("traversal.grind_uphill_entry_mps"):
		return {}
	var speed := minf(maxf(approach, 0.0), Tuning.get_float("traversal.grind_max_speed_mps"))
	if tangent.y < 0.0:
		speed = maxf(speed, Tuning.get_float("traversal.grind_min_speed_mps"))
	elif tangent.y == 0.0 and speed < Tuning.get_float("traversal.grind_min_speed_mps"):
		return {}
	return {"rail": best, "s": best_s, "dir": dir, "speed": speed}


func _try_grind() -> bool:
	var to := _grind_target()
	if to.is_empty():
		return false
	# Only now let go of the rail he may already be on: a refused transfer must not drop him.
	_rail = to["rail"]
	_rail_s = to["s"]
	_rail_dir = to["dir"]
	_grind_speed = to["speed"]
	player.velocity = _rail.tangent_at(_rail_s) * _rail_dir * _grind_speed
	_enter(Mode.GRIND)
	return true


func _grind_step(dt: float) -> void:
	if _rail == null or not is_instance_valid(_rail):
		_exit()
		return
	var t := _rail.tangent_at(_rail_s) * _rail_dir
	var old_speed := _grind_speed
	var drag := Tuning.get_float("traversal.grind_friction_mps2")
	var slowdown := t.y * Tuning.get_float("traversal.grind_slope_accel") + drag
	_grind_speed = clampf(old_speed - slowdown * dt, 0.0, Tuning.get_float("traversal.grind_max_speed_mps"))
	player.velocity = t * _grind_speed
	if _grind_speed <= 0.0:
		_exit()  # no free hop at a stall
		return
	_rail_s += _rail_dir * (old_speed + _grind_speed) * 0.5 * dt
	if _rail_s <= 0.0 or _rail_s >= _rail.length():
		_rail_s = clampf(_rail_s, 0.0, _rail.length())
		player.global_position = _rail.point_at(_rail_s)
		_dismount(true)  # off the end: launch
		return
	player.global_position = _rail.point_at(_rail_s)
	if randf() < 0.6:
		ImpactFx.wall_hit(player, player.global_position, Vector3.UP, -t)  # sparks off the trucks


# ------------------------------------------------------------------ swing
func _swing_target(facing_only: bool = false) -> SwingRope:
	var chest := player.global_position + Vector3.UP * 1.2
	for n in player.get_tree().get_nodes_in_group("swing_ropes"):
		var r := n as SwingRope
		if r == null or _flow_skip(r) or r.is_held():
			continue
		var to := r.end_position() - chest
		if facing_only and Vector2(to.x, to.z).normalized().dot(Vector2(-player.global_basis.z.x, -player.global_basis.z.z)) < 0.5:
			continue
		if r.end_position().distance_to(chest) <= Tuning.get_float("traversal.rope_grab_m") * _reach_mult():
			return r
	return null


func _try_swing(facing_only: bool = false) -> bool:
	var r := _swing_target(facing_only)
	if r == null:
		return false
	_rope = r
	var hang := player.global_position + Vector3.UP * 1.9 - r.anchor()
	_swing_pos = hang.normalized() * r.rope_length
	r.set_hand(r.anchor() + _swing_pos)  # taken: one player per rope
	_swing_vel = Vector3(player.velocity.x, 0, player.velocity.z) * 1.2
	_swing_t = 0.0
	_enter(Mode.SWING)
	return true


func _swing_step(dt: float, wish: Vector3) -> void:
	if _rope == null or not is_instance_valid(_rope):
		_exit()
		return
	_swing_t += dt
	if _swing_t >= swing_hold_s():  # grip gives out: you let go with your momentum
		_dismount(true)
		return
	var g := Vector3.DOWN * Tuning.get_float("traversal.swing_gravity")
	var pump := wish * Tuning.get_float("traversal.swing_pump")
	_swing_vel += (g + pump) * dt
	_swing_vel *= 1.0 - Tuning.get_float("traversal.swing_damping") * dt
	var p := _swing_pos + _swing_vel * dt
	p = p.normalized() * _rope.rope_length  # rope constraint
	_swing_vel = (p - _swing_pos) / maxf(dt, 0.0001)
	_swing_vel -= p.normalized() * _swing_vel.dot(p.normalized())  # no stretch
	_swing_pos = p
	player.global_position = _rope.anchor() + _swing_pos - Vector3.UP * 1.9
	player.velocity = _swing_vel
	_rope.set_hand(_rope.anchor() + _swing_pos)


# ------------------------------------------------------------------ enter / exit
func _enter(m: Mode) -> void:
	mode = m
	_linger = 0.0
	_push_bonus()
	player.combo.stunt_hold = is_attached()
	_link_flow(m)


func _dismount(launch: bool) -> void:
	if launch:
		var v := player.velocity * Tuning.get_float("traversal.launch_keep")
		_launch = Vector3(v.x, 0, v.z)
		_launch_up = maxf(v.y, 0.0) + Tuning.get_float("traversal.hop_up_mps")
	_exit()


func _exit() -> void:
	if _rope != null and is_instance_valid(_rope):
		_rope.set_hand(Vector3.INF)
	_rope = null
	_rail = null
	mode = Mode.NONE
	_linger = Tuning.get_float("traversal.bonus_linger_s")
	_cooldown = Tuning.get_float("traversal.cooldown_s")
	_flow_t = Tuning.get_float("traversal.flow_window_s")
	player.combo.stunt_hold = false
	_push_bonus()


func _push_bonus() -> void:
	player.combo.traversal_bonus = current_bonus()
	player.combo.notify_changed()
