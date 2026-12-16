class_name StyleActions
extends Node
## Style actions. Each one landed inside a timing window (see Combo: it opens after
## every medal) adds style.mult_bonus to the one combo multiplier. Outside a window they still play
## but score nothing.
##   E  Cigar      - lights up; exposed (cannot fire) for style.animation_s
##   3  Handshake  - needs another player or a "handshake_partners" node (the test
##                   dummy) within style.handshake_range_m; counts for BOTH players
##   auto Don't-look - an explosion within style.dont_look_radius_m behind the view
##                   that the camera does not turn toward for style.dont_look_watch_s

var player: Player = null
var combo: Combo = null

var _expose_t := 0.0
var _watch_active := false
var _watch_t := 0.0
var _watch_pos := Vector3.ZERO


var _cigar_cd := 0.0


func setup(p: Player, c: Combo) -> void:
	player = p
	combo = c


func _ready() -> void:
	Events.explosion.connect(_on_explosion)


func cigar_ready() -> bool:
	return _cigar_cd <= 0.0 and not is_exposed()


func is_exposed() -> bool:
	return _expose_t > 0.0


func is_watching_explosion() -> bool:
	return _watch_active


func _process(delta: float) -> void:
	_cigar_cd = maxf(_cigar_cd - delta, 0.0)
	if _expose_t > 0.0:
		_expose_t -= delta
		if _expose_t <= 0.0:
			player.set_cigar_glow(false)
	_update_dont_look(delta)


func _expose(seconds: float = -1.0) -> void:
	_expose_t = Tuning.get_float("style.animation_s") if seconds < 0.0 else seconds


## Smoke break: a long light-up (can't fire for style.cigar_cast_s) that holds the
## combo timer for the cast plus style.cigar_hold_s, so it bridges the lull between
## waves. Inside a medal window it also scores the style bonus. Cooldown applies.
func do_cigar() -> bool:
	if is_exposed() or player.is_downed():
		return false
	if _cigar_cd > 0.0:
		Events.hud_message.emit(player, "Still finishing the last one (%.0fs)" % ceilf(_cigar_cd), 1.2)
		return false
	var cast := Tuning.get_float("style.cigar_cast_s")
	_cigar_cd = Tuning.get_float("style.cigar_cooldown_s")
	combo.add_style("cigar")
	if combo.is_active():
		combo.hold(cast + Tuning.get_float("style.cigar_hold_s"))
		Events.hud_message.emit(player, "SMOKE BREAK - combo held", 1.6)
	_expose(cast)
	player.set_cigar_glow(true)
	return true


func do_handshake() -> bool:
	if is_exposed() or player.is_downed():
		return false
	var partner := find_handshake_partner()
	if partner == null:
		Events.hud_message.emit(player, "Nobody within %.0f m to shake hands with" % Tuning.get_float("style.handshake_range_m"), 1.5)
		return false
	combo.add_style("handshake")
	_expose()
	var other := partner as Player
	if other != null:
		other.style.receive_handshake()
	var mid := (player.global_position + partner.global_position) * 0.5 + Vector3.UP * 1.3
	Explosion.spawn_vfx(player, mid, 2.5, Color(0.6, 0.9, 1.0), false)
	return true


## The other half of a two-player handshake.
func receive_handshake() -> void:
	combo.add_style("handshake")
	_expose()


func find_handshake_partner() -> Node3D:
	var r := Tuning.get_float("style.handshake_range_m")
	for n in get_tree().get_nodes_in_group("handshake_partners"):
		var n3 := n as Node3D
		if n3 == null or n3 == player:
			continue
		var p := n3 as Player
		if p != null and p.is_downed():
			continue
		if n3.global_position.distance_to(player.global_position) <= r:
			return n3
	return null


# --- Don't look at the explosion -------------------------------------------------
# "Behind" is measured from the player's head along the camera's forward vector, so
# the rule reads the same in third- and first-person.
func _on_explosion(pos: Vector3, _radius: float, _instigator: Node) -> void:
	if _watch_active or player == null or player.is_downed():
		return
	var head := player.get_head_position()
	var to := pos - head
	if to.length() > Tuning.get_float("style.dont_look_radius_m") or to.length() < 0.01:
		return
	if player.get_aim_direction().dot(to.normalized()) >= 0.0:
		return  # in front of us: no cool walk-away possible
	_watch_active = true
	_watch_t = Tuning.get_float("style.dont_look_watch_s")
	_watch_pos = pos


func _update_dont_look(delta: float) -> void:
	if not _watch_active:
		return
	var to := (_watch_pos - player.get_head_position()).normalized()
	if player.get_aim_direction().dot(to) > Tuning.get_float("style.dont_look_turn_dot"):
		_watch_active = false  # looked at it. Not cool.
		return
	_watch_t -= delta
	if _watch_t <= 0.0:
		_watch_active = false
		combo.add_style("dont_look")
