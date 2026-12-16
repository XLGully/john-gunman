class_name Aura
extends Node
## Personal aura meter ("Pure Aura").
##
## CHARGING : add_charge(score) adds score * aura.charge_scale (* charge_scale_mult).
##            Meter tops out at capacity (* aura.overfill with the Overflow card).
## try_activate() works ONLY when the meter is full. No partial spend, no pausing.
## INTRO    : Engine.time_scale = aura.slowmo_time_scale for aura.slowmo_intro_s REAL seconds.
## ACTIVE   : Engine.time_scale = aura.sustain_time_scale (lighter slow-mo for the whole aura).
##            Lasts aura.base_duration_s REAL seconds (so the hard-rule numbers stay true
##            under slow-mo); every kill (intro included) adds
##            aura.per_kill_extend_s (+ per_kill_extend_add), total capped at
##            aura.duration_cap_s (+ duration_cap_add). Damage x aura.damage_mult,
##            combo timer frozen, henchmen panic (they read is_active()).
## End      : meter empties, `finished` fires (Player turns it into a shockwave).
##
## Time scale: the strongest slow-mo of any active aura wins (intro beats sustain beats 1.0).
## The owner gets time_compensation() = 1 / time_scale so the hero moves at normal feel
## while the world crawls. Presentation lives in AuraFx (systems/aura_fx.gd).
## TODO(co-op): Engine.time_scale is per process. When networking lands, decide whether
## teammates on other peers see the slow-mo (spec says squad-wide) and how they compensate.
##
## "power" = meter spent / base capacity, so Deep Reserves and Overflow make the
## blowout hit harder, as their card text says.

signal finished(power: float)

enum State { CHARGING, INTRO, ACTIVE }

var owner_player: Node = null
var auto_tick := true
var drives_time_scale := true

var state: State = State.CHARGING
var meter := 0.0
var overshield := 0.0
var total_duration := 0.0
var elapsed := 0.0
var intro_left := 0.0
var power := 1.0
var synced := false
var activations := 0
var last_activation_msec := -1000000
var _pulse_t := 0.0


func _process(delta: float) -> void:
	if auto_tick:
		var ts := maxf(Engine.time_scale, 0.0001)
		tick(delta, delta / ts)


func capacity() -> float:
	return Tuning.get_float("aura.capacity") * Tuning.get_mod("aura.capacity_mult", 1.0)


func max_meter() -> float:
	return capacity() * maxf(1.0, Tuning.get_mod("aura.overfill", 1.0))


func sustain_time_scale() -> float:
	return clampf(Tuning.get_float("aura.sustain_time_scale", 1.0), 0.05, 1.0)


## Multiply the owner's movement / timers by this to keep normal feel under slow-mo.
func time_compensation() -> float:
	if state == State.CHARGING or not Tuning.get_bool("aura.compensate_owner_time"):
		return 1.0
	return 1.0 / maxf(Engine.time_scale, 0.05)


func duration_cap() -> float:
	return Tuning.get_float("aura.duration_cap_s") + Tuning.get_mod("aura.duration_cap_add", 0.0)


func per_kill_extend() -> float:
	return Tuning.get_float("aura.per_kill_extend_s") + Tuning.get_mod("aura.per_kill_extend_add", 0.0)


func is_ready() -> bool:
	return state == State.CHARGING and meter >= capacity()


func is_active() -> bool:
	return state != State.CHARGING


func remaining() -> float:
	if state == State.CHARGING:
		return 0.0
	return maxf(total_duration - elapsed, 0.0)


## 0..1 for the HUD: charge while charging, time left while active.
func ratio() -> float:
	if state == State.CHARGING:
		return clampf(meter / maxf(capacity(), 0.001), 0.0, max_meter() / maxf(capacity(), 0.001))
	return clampf(remaining() / maxf(total_duration, 0.001), 0.0, 1.0)


func add_charge(score: float) -> void:
	if state != State.CHARGING or score <= 0.0:
		return
	var gain := score * Tuning.get_float("aura.charge_scale") * Tuning.get_mod("aura.charge_scale_mult", 1.0)
	meter = minf(meter + gain, max_meter())
	Events.aura_changed.emit(owner_player, ratio(), state)


## Running away / cowering penalties. Never touches an active aura.
func drain(amount: float) -> void:
	if state != State.CHARGING or amount <= 0.0 or meter <= 0.0:
		return
	meter = maxf(meter - amount, 0.0)
	Events.aura_changed.emit(owner_player, ratio(), state)


## Full meter only. Returns true if Pure Aura started.
func try_activate() -> bool:
	if not is_ready():
		return false
	power = meter / maxf(Tuning.get_float("aura.capacity"), 0.001)
	meter = 0.0
	state = State.INTRO
	overshield = shield_capacity()
	intro_left = Tuning.get_float("aura.slowmo_intro_s")
	total_duration = Tuning.get_float("aura.base_duration_s")
	elapsed = 0.0
	synced = false
	activations += 1
	last_activation_msec = Time.get_ticks_msec()
	_check_sync()
	_apply_time_scale()
	Events.aura_activated.emit(owner_player, synced)
	Events.aura_changed.emit(owner_player, ratio(), state)
	return true


## Built-in extension: every kill while aura is up adds time, up to the cap.
func on_kill() -> void:
	if state == State.CHARGING:
		return
	total_duration = minf(total_duration + per_kill_extend(), duration_cap())


func shield_capacity() -> float:
	return Tuning.get_float("player.health") * Tuning.get_float("aura.overshield_health_ratio")


func absorb_damage(amount: float) -> float:
	var absorbed := minf(overshield, maxf(0.0, amount))
	overshield -= absorbed
	return amount - absorbed


func get_damage_mult() -> float:
	if state == State.CHARGING:
		return 1.0
	var m := Tuning.get_float("aura.damage_mult") * power * Tuning.get_mod("aura.damage_bonus_mult", 1.0)
	if synced:
		m *= Tuning.get_float("aura.sync_damage_mult")
	return m


## Share of incoming damage that gets through (Untouchable card: rank 3 = none).
func get_damage_taken_mult() -> float:
	if state == State.CHARGING:
		return 1.0
	if Tuning.get_mod("aura.immune", 0.0) > 0.5:
		return 0.0
	return clampf(1.0 - Tuning.get_mod("aura.resist_add", 0.0), 0.0, 1.0)


func get_explosion_scale() -> float:
	return Tuning.get_float("aura.explosion_scale") if state != State.CHARGING else 1.0


## _dt_game: scaled delta (unused: intro and active are both timed in REAL seconds).
## dt_real: unscaled seconds.
func tick(_dt_game: float, dt_real: float) -> void:
	match state:
		State.INTRO:
			intro_left -= dt_real
			if intro_left <= 0.0:
				state = State.ACTIVE
				_apply_time_scale()
				Events.aura_changed.emit(owner_player, ratio(), state)
		State.ACTIVE:
			elapsed += dt_real
			_tick_pulse(dt_real)
			if elapsed >= total_duration:
				_end()
		_:
			pass


## Personal Space card: while aura is up, a knockback ring every aura.pulse_interval_s.
func _tick_pulse(dt_real: float) -> void:
	var rank := Tuning.get_mod("aura.pulse_rank_add", 0.0)
	var me := owner_player as Node3D
	if rank <= 0.0 or me == null or not is_inside_tree():
		return
	_pulse_t -= dt_real
	if _pulse_t > 0.0:
		return
	_pulse_t = Tuning.get_float("aura.pulse_interval_s")
	var radius := Tuning.get_float("aura.pulse_radius_m") + Tuning.get_float("aura.pulse_radius_per_rank_m") * (rank - 1.0)
	var force := Tuning.get_float("aura.pulse_shove_mps") * (1.0 + 0.5 * (rank - 1.0))
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Node3D
		if e == null or not e.has_method("shove"):
			continue
		var away := e.global_position - me.global_position
		away.y = 0.0
		if away.length() <= radius:
			e.call("shove", away.normalized() * force)
	Explosion.spawn_vfx(me, me.global_position + Vector3.UP, radius, Color(1.0, 0.85, 0.3), false)


func force_end() -> void:
	if state != State.CHARGING:
		_end()


func _end() -> void:
	overshield = 0.0
	state = State.CHARGING
	meter = 0.0
	elapsed = 0.0
	total_duration = 0.0
	_apply_time_scale()
	finished.emit(power)
	Events.aura_ended.emit(owner_player)
	Events.aura_changed.emit(owner_player, ratio(), state)


# Synchronized aura: another player activated within aura.sync_window_s.
func _check_sync() -> void:
	if not is_inside_tree():
		return
	var window_ms := Tuning.get_float("aura.sync_window_s") * 1000.0
	for p in get_tree().get_nodes_in_group("players"):
		var other: Aura = p.get("aura") as Aura
		if other == null or other == self or not other.is_active():
			continue
		if float(last_activation_msec - other.last_activation_msec) <= window_ms:
			apply_sync()
			other.apply_sync()


func apply_sync() -> void:
	if synced or state == State.CHARGING:
		return
	synced = true
	total_duration = minf(total_duration * Tuning.get_float("aura.sync_duration_mult"), duration_cap())


## Strongest slow-mo among all active auras (self included). No aura active -> 1.0.
func _apply_time_scale() -> void:
	if not drives_time_scale:
		return
	var target := _wanted_time_scale()
	if is_inside_tree():
		for p in get_tree().get_nodes_in_group("players"):
			var other: Aura = p.get("aura") as Aura
			if other != null and other != self:
				target = minf(target, other._wanted_time_scale())
	Engine.time_scale = target


func _wanted_time_scale() -> float:
	match state:
		State.INTRO:
			return Tuning.get_float("aura.slowmo_time_scale")
		State.ACTIVE:
			return sustain_time_scale()
		_:
			return 1.0
