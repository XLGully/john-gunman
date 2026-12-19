class_name Melee
extends Node3D
## Melee: one big left hook on F, or 3 (the Counter-Strike knife key). Per player.
##
## Press -> melee.windup_s later it lands on up to melee.max_targets enemies within
## melee.range_m and melee.arc_deg of where he faces, plus whatever prop or door is right in
## front -> free again after melee.cooldown_s. He can't shoot while the arm is out, but a
## belt swap carries on.
## Damage: melee.damage, times melee.steroid_damage_at_critical more at Critical Mass (on top
## of what steroids and Pure Aura already do to all his damage).
## Reward: combo.score_melee_bonus on the kill's score. Getting that close is the risk.
##
## swing() is the request and _land() decides the outcome, so a host can own the second half.

const SOUND_DIR := "res://audio/melee/"  ## swing.* and hit.* replace the placeholders
const CHEST_UP := 1.25
const TARGET_HEIGHT_M := 1.8             ## above or below him by more than this is out of reach

signal landed(hits: int)

var player: Player
var swings := 0
var _t := -1.0          ## seconds into the swing, -1 = idle
var _cd := 0.0
var _struck := false
var _swing_audio: AudioStreamPlayer3D
var _hit_audio: AudioStreamPlayer3D


func _ready() -> void:
	position.y = CHEST_UP
	_swing_audio = _speaker("swing")
	_hit_audio = _speaker("hit")


func _speaker(beat: String) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.stream = sound(beat)
	a.volume_db = Tuning.get_float("melee.volume_db")
	a.max_polyphony = 2
	add_child(a)
	return a


## The supplied recording if there is one, else the placeholder.
static func sound(beat: String) -> AudioStream:
	for ext: String in ["wav", "ogg", "mp3"]:
		var path := SOUND_DIR + beat + "." + ext
		if ResourceLoader.exists(path):
			return StudioConfig.sound_stream(path)
	return ProceduralSfx.melee(beat)


func is_swinging() -> bool:
	return _t >= 0.0


## 0..1 through the swing, for the arm (0 when idle).
func progress() -> float:
	return clampf(_t / maxf(Tuning.get_float("melee.swing_s"), 0.01), 0.0, 1.0) if is_swinging() else 0.0


## Share of the swing at which the fist lands.
func strike_at() -> float:
	return clampf(Tuning.get_float("melee.windup_s") / maxf(Tuning.get_float("melee.swing_s"), 0.01), 0.05, 0.95)


func damage() -> float:
	return Tuning.get_float("melee.damage") * player.get_damage_mult() \
			* (1.0 + Tuning.get_float("melee.steroid_damage_at_critical") * player.juice.ratio())


func swing() -> bool:
	if _cd > 0.0 or player.is_downed() or player.style.is_exposed():
		return false
	_t = 0.0
	_cd = Tuning.get_float("melee.cooldown_s")
	_struck = false
	swings += 1
	_swing_audio.pitch_scale = randf_range(0.94, 1.06)
	_swing_audio.play()
	return true


func _physics_process(delta: float) -> void:
	var dt := delta * player.get_time_compensation()  # full speed through Pure Aura slow-mo
	_cd = maxf(_cd - dt, 0.0)
	if _t < 0.0:
		return
	if player.is_downed():
		_t = -1.0
		return
	_t += dt
	if not _struck and _t >= Tuning.get_float("melee.windup_s"):
		_struck = true
		_land()
	if _t >= Tuning.get_float("melee.swing_s"):
		_t = -1.0


func _land() -> void:
	var from := player.get_chest_position()
	var aim := player.get_aim_direction()
	var dmg := damage()
	var hits := 0
	for h in targets():
		var at := h.get_chest_position()
		var push := at - from
		push.y = 0.0
		push = push.normalized() if push.length_squared() > 0.0001 else -player.global_basis.z
		h.take_hit(dmg, player, from, GameConst.HIT_MELEE, Tuning.get_float("melee.launch_mult"))
		h.shove(push * Tuning.get_float("melee.knockback_mps"))
		ImpactFx.flesh_hit(self, at - push * 0.3, push)
		hits += 1
	var q := PhysicsRayQueryParameters3D.create(from, from + aim * Tuning.get_float("melee.range_m"), GameConst.MASK_HITSCAN, [player.get_rid()])
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty() and not (r["collider"] is Henchman):
		var prop := r["collider"] as ExplosiveProp
		if prop != null:
			prop.take_hit(dmg, player, from, GameConst.HIT_MELEE)
			hits += 1
		ImpactFx.wall_hit(self, r["position"], r["normal"], aim)
	if hits > 0:
		_hit_audio.pitch_scale = randf_range(0.94, 1.06)
		_hit_audio.play()
		player.add_fire_shake(INF)
	landed.emit(hits)


## Who the fist reaches, nearest first.
func targets() -> Array[Henchman]:
	var from := player.get_chest_position()
	var facing := player.get_aim_direction()
	facing.y = 0.0
	facing = facing.normalized() if facing.length_squared() > 0.0001 else -player.global_basis.z
	var reach := Tuning.get_float("melee.range_m")
	var half_arc := deg_to_rad(Tuning.get_float("melee.arc_deg")) * 0.5
	var found: Array[Henchman] = []
	for n in get_tree().get_nodes_in_group("enemies"):
		var h := n as Henchman
		if h == null or h.is_dead():
			continue
		var to := h.get_chest_position() - from
		if absf(to.y) > TARGET_HEIGHT_M:
			continue
		to.y = 0.0
		if to.length() > reach or (to.length() > 0.6 and facing.angle_to(to) > half_arc):
			continue
		var wall := PhysicsRayQueryParameters3D.create(from, h.get_chest_position(), GameConst.LAYER_WORLD | GameConst.LAYER_DOORS)
		if get_world_3d().direct_space_state.intersect_ray(wall).is_empty():
			found.append(h)
	found.sort_custom(func(a: Henchman, b: Henchman) -> bool:
		return a.global_position.distance_squared_to(from) < b.global_position.distance_squared_to(from))
	found.resize(mini(found.size(), Tuning.get_int("melee.max_targets")))
	return found
