class_name Landing
extends Node
## Fall damage for one player, and the knee slide that cancels it (director, log #55).
##
## Hit the ground faster than movement.fall_safe_mps and it hurts, rising to a full health
## bar at movement.fall_lethal_mps. Press slide just before touchdown (fall_slide_window_s)
## or a hair after (fall_slide_grace_s) and he lands on his knees, slides out of it and takes
## nothing. Mashing doesn't work: a press within fall_mash_lock_s of the last one is ignored.
## Grabbing a rail or rope on the way down also saves you, since you never hit the ground.
##
## Speeds are the hero's own, so Pure Aura slow-mo changes neither the damage nor the timing.

enum Cue { NONE, SOON, NOW }

const CUE_AHEAD_S := 0.7  ## how early the HUD starts warning (presentation)

var player: Player
var cue: Cue = Cue.NONE    ## local HUD prompt
var _air := false
var _press_age := INF      ## since the last press that counts
var _any_press_age := INF
var _press_wish := Vector3.ZERO
var _pending := 0.0        ## share of health about to be lost, during the grace period
var _pending_t := 0.0
var _impact := 0.0


## Share of a full health bar a landing at this speed costs, 0..1.
static func damage_share(mps: float) -> float:
	var safe := Tuning.get_float("movement.fall_safe_mps")
	return clampf((mps - safe) / maxf(Tuning.get_float("movement.fall_lethal_mps") - safe, 0.01), 0.0, 1.0)


## The slide key. On the ground it is a plain slide; in the air it is the landing timing.
func press(wish: Vector3) -> void:
	if _pending > 0.0:
		_clean(wish)
		return
	if not _air:
		player.traversal.try_slide(wish)
		return
	if player.traversal.is_attached():
		return
	if _any_press_age > Tuning.get_float("movement.fall_mash_lock_s"):
		_press_age = 0.0
		_press_wish = wish
	_any_press_age = 0.0


## Call after every move. fall_mps: downward speed he moved at this tick (hero time).
func track(dt: float, fall_mps: float) -> void:
	_press_age += dt
	_any_press_age += dt
	if _pending > 0.0:
		_pending_t -= dt
		if _pending_t <= 0.0:
			_hurt()
	if player.traversal.is_attached():
		_air = true
		cue = Cue.NONE
		return
	var floor_now := player.is_on_floor()
	if floor_now and _air:
		_land(fall_mps)
	_air = not floor_now
	if player.is_local:
		cue = _read_cue(fall_mps) if _air else Cue.NONE


func reset() -> void:
	_air = false
	_pending = 0.0
	_press_age = INF
	cue = Cue.NONE


func _land(mps: float) -> void:
	_impact = mps
	var share := damage_share(mps)
	if _press_age <= Tuning.get_float("movement.fall_slide_window_s"):
		_pending = share
		_clean(_press_wish)
	elif share > 0.0:
		_pending = share
		_pending_t = Tuning.get_float("movement.fall_slide_grace_s")


func _clean(wish: Vector3) -> void:
	var saved := _pending
	_pending = 0.0
	_press_age = INF
	player.traversal.landing_slide(wish)
	if saved > 0.0:
		Events.landed.emit(player, _impact, 0.0, true)


func _hurt() -> void:
	var share := _pending
	_pending = 0.0
	Events.landed.emit(player, _impact, share, false)
	player.take_damage(share * Tuning.get_float("player.health"), null)


func _read_cue(fall_mps: float) -> Cue:
	if fall_mps < 2.0:
		return Cue.NONE
	var g := Tuning.get_float("movement.gravity_mps2") * Tuning.get_float("movement.fall_gravity_mult")
	var reach := fall_mps * CUE_AHEAD_S + 0.5 * g * CUE_AHEAD_S * CUE_AHEAD_S
	var from := player.global_position + Vector3.UP * 0.1
	var along := Vector3(player.velocity.x, 0, player.velocity.z) * CUE_AHEAD_S
	var r := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		from, from + along + Vector3.DOWN * reach, GameConst.LAYER_WORLD | GameConst.LAYER_DOORS, [player.get_rid()]))
	if r.is_empty():
		return Cue.NONE
	var drop := maxf(player.global_position.y - (r["position"] as Vector3).y, 0.0)
	var hit := sqrt(fall_mps * fall_mps + 2.0 * g * drop)
	if damage_share(hit) <= 0.0:
		return Cue.NONE
	var left := (hit - fall_mps) / g
	return Cue.NOW if left <= Tuning.get_float("movement.fall_slide_window_s") else Cue.SOON
