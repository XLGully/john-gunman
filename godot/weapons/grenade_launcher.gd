class_name GrenadeLauncher
extends Node3D
## Drum grenade launcher (MVP power weapon): 6-round revolver drum, bounce grenades,
## grenade_launcher.reloads spare drums. Pick up, empty, drop. During Pure Aura it
## does not consume ammo (canon: unlimited power-weapon ammo during aura).

var owner_player: Player = null
var trigger_held := false
var in_drum := 0
var reserve := 0

var _cd := 0.0
var _reload_t := 0.0
var _muzzle: Marker3D
var _drum: MeshInstance3D


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.25, 0.16)
	var tube := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.06
	cm.height = 0.7
	tube.mesh = cm
	tube.material_override = mat
	tube.rotation.x = PI * 0.5
	tube.position = Vector3(0, 0, -0.45)
	add_child(tube)
	_drum = MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.16
	dm.bottom_radius = 0.16
	dm.height = 0.22
	_drum.mesh = dm
	_drum.material_override = mat
	_drum.rotation.x = PI * 0.5
	_drum.position = Vector3(0, -0.02, -0.15)
	add_child(_drum)
	_muzzle = Marker3D.new()
	_muzzle.position = Vector3(0, 0, -0.85)
	add_child(_muzzle)


## Palm point in launcher space (the hand IK mounts the launcher here).
func grip_offset() -> Vector3:
	return Vector3(0.0, -0.08, -0.2)


func give_full() -> void:
	in_drum = Tuning.get_int("grenade_launcher.drum")
	reserve = in_drum * Tuning.get_int("grenade_launcher.reloads")
	_reload_t = 0.0


func is_reloading() -> bool:
	return _reload_t > 0.0


func is_empty() -> bool:
	return in_drum <= 0 and reserve <= 0


func status_text() -> String:
	if is_reloading():
		return "DRUM GL  reloading... (+%d)" % reserve
	return "DRUM GL  %d/%d  (+%d)" % [in_drum, Tuning.get_int("grenade_launcher.drum"), reserve]


func _physics_process(delta: float) -> void:
	_cd = maxf(_cd - delta, 0.0)
	if _reload_t > 0.0:
		_reload_t -= delta
		_drum.rotation.y += delta * 12.0
		if _reload_t <= 0.0:
			var take := mini(Tuning.get_int("grenade_launcher.drum"), reserve)
			in_drum = take
			reserve -= take
		return
	if not visible or owner_player == null:
		return
	if trigger_held and _cd <= 0.0 and in_drum > 0 and owner_player.can_fire():
		_fire()


func _fire() -> void:
	_cd = Tuning.get_float("grenade_launcher.fire_interval_s")
	var origin := _muzzle.global_position
	var dir := (owner_player.get_aim_point() - origin).normalized()
	if dir.length() < 0.5:
		dir = owner_player.get_aim_direction()
	var g := Grenade.new()
	g.owner_player = owner_player
	g.fuse = Tuning.get_float("grenade_launcher.bounce_fuse_s")
	var parent: Node = get_tree().current_scene
	parent.add_child(g)
	g.global_position = origin
	g.linear_velocity = (dir + Vector3.UP * 0.08).normalized() * Tuning.get_float("grenade_launcher.launch_speed_mps") + owner_player.velocity
	_drum.rotation.y += TAU / maxf(1.0, Tuning.get_float("grenade_launcher.drum"))
	if not owner_player.is_aura_active():
		in_drum -= 1
	if in_drum <= 0:
		if reserve > 0:
			_reload_t = Tuning.get_float("grenade_launcher.reload_s")
		else:
			owner_player.on_power_weapon_empty()
