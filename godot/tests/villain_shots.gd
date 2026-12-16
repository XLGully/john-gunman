extends SceneTree
## Visual check of the villain models: lines up every villain on a bare stage aiming at a
## point, then walks / fires a henchman, and saves PNGs. Needs a renderer (not --headless):
##   godot --path . -s res://tests/villain_shots.gd -- --out=C:/some/dir
## Asserts: every model loads with its skeleton, guns sit in the right palm with the barrel
## on the aim point, the AK support hand reaches the handguard. Prints VILLAIN SHOTS: PASS / FAIL.

var _out := "user://villain_shots"
var _cam: Camera3D
var _fails: Array[String] = []
var _checks := 0
var _models: Array[VillainModel] = []
var _aim := Vector3(0, 1.3, -14)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.3, 0.28, 0.31)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.58, 0.65)
	e.ambient_light_energy = 0.8
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	world.add_child(sun)
	var fm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	fm.mesh = pm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.42, 0.4, 0.43)
	fm.material_override = fmat
	world.add_child(fm)
	_cam = Camera3D.new()
	_cam.fov = 35.0
	world.add_child(_cam)
	_cam.current = true

	var line := [["henchman_cap", "ak"], ["henchman_helmet", "ak"], ["henchman_ushanka", "ak"],
		["captain", "pistol"], ["general", ""], ["boss", ""]]
	var x := -6.0
	for l: Array in line:
		var m := VillainModel.new()
		m.setup(l[0], l[1])
		world.add_child(m)
		m.position = Vector3(x, 0, 0)
		x += 2.2 if l[0] != "general" else 2.8
		_models.append(m)
		_check(m.skeleton != null and m.rig != null, "%s: skeleton and rig" % l[0])
		var tris := int(VillainModel.char_meta(l[0]).get("tris", 0))
		_check(tris > 1500 and tris < 3200, "%s: %d tris (hero ~1,934)" % [l[0], tris])
	for i in range(30):
		await _drive(0.0, false)
	for m in _models:
		if m.weapon != "":
			_check_gun(m)
	await _shot_at("lineup_front", Vector3(0, 1.6, -11), Vector3(0, 1.2, 0))
	await _frames(2)
	await _shot_at("lineup_q34", Vector3(8, 3.5, -9), Vector3(0, 1.1, 0))
	await _frames(2)
	await _shot_at("lineup_topdown", Vector3(0, 13, -7), Vector3(0, 0, 0))
	await _frames(2)
	# close-ups
	for i in range(_models.size()):
		var m := _models[i]
		var h := m.height
		await _shot_at("close_" + m.kind, m.position + Vector3(1.4, h * 0.85, -2.6) * (h / 1.86), m.position + Vector3(0, h * 0.72, 0))
		await _frames(2)
	# a henchman walking and firing, boss with arms up
	var hm := _models[0]
	for f in range(24):
		hm.position.z -= 0.05
		await _drive(2.6, f % 6 == 0)
	await _shot_at("walk_fire", hm.position + Vector3(3.5, 1.6, -2.0), hm.position + Vector3(0, 1.0, 0))
	await _frames(2)
	var boss := _models[5]
	boss.rig.arms_w = 1.0
	boss.rig.arm_target_l_global = boss.global_position + Vector3(-0.9, boss.height * 1.05, -0.3)
	boss.rig.arm_target_r_global = boss.global_position + Vector3(0.9, boss.height * 1.05, -0.3)
	boss.set_glow(0.8)
	for i in range(10):
		await _drive(0.0, false)
	await _shot_at("boss_roar", boss.position + Vector3(0, 2.4, -6.5), boss.position + Vector3(0, 1.6, 0))
	await _frames(2)

	if _fails.is_empty():
		print("VILLAIN SHOTS: PASS (%d checks) -> %s" % [_checks, _out])
		quit(0)
	else:
		print("VILLAIN SHOTS: FAIL")
		for f in _fails:
			print("  - " + f)
		quit(1)


func _drive(speed: float, fire: bool) -> void:
	for m in _models:
		var v := Vector3(0, 0, -speed) if m == _models[0] else Vector3.ZERO
		m.drive(1.0 / 60.0, v, _aim, m.weapon != "")
		if fire and m == _models[0]:
			m.on_shot()
	await physics_frame
	await process_frame


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _check(c: bool, label: String) -> void:
	_checks += 1
	print(("  ok    " if c else "  FAIL  ") + label)
	if not c:
		_fails.append(label)


func _check_gun(m: VillainModel) -> void:
	var barrel := -m.gun.global_basis.z.normalized()
	var want := (_aim - m.gun.global_position).normalized()
	var err := rad_to_deg(barrel.angle_to(want))
	_check(err < 12.0, "%s: barrel on the aim point (off by %.1f deg)" % [m.kind, err])
	var hand := m.right_hand.global_position
	print("    %s grip target %s, shoulder->hand %.2f m" % [m.kind, m.skeleton.global_transform * m.rig.hand_target, m.bone_global("UpperArm_R").distance_to(hand)])
	_check(hand.distance_to(m.gun.global_position) < 0.15, "%s: gun in the right hand (%.3f m)" % [m.kind, hand.distance_to(m.gun.global_position)])
	if m.weapon == "ak":
		var sup := m.gun.global_transform * m.rig.support_local
		var lh := m.left_hand.global_position
		print("    support %s left palm %s grip %s model %s" % [sup, lh, m.gun.global_position, m.global_position])
		_check(lh.distance_to(sup) < 0.2, "%s: support hand on the handguard (%.3f m)" % [m.kind, lh.distance_to(sup)])


func _shot_at(name: String, eye: Vector3, look: Vector3) -> void:
	_cam.global_position = eye
	_cam.look_at(look, Vector3.UP)
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
	print("    shot %s" % name)
