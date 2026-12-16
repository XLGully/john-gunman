extends SceneTree
## Visual check of the commando rig: renders the player on a bare stage from a fixed
## camera through a set of poses (aim sweep, firing, walking, stage 4, cigar, traversal
## poses) and saves PNGs plus a numeric report. Needs a renderer (not --headless):
##   godot --path . -s res://tests/rig_shots.gd -- --out=C:/some/dir
## Also asserts the IK: the gun's barrel points at the aim point and the right hand sits on
## the grip in every aiming pose. Prints RIG SHOTS: PASS / FAIL.

var _out := "user://rig_shots"
var _cam: Camera3D
var _p: Node
var _fails: Array[String] = []
var _checks := 0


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
	e.ambient_light_color = Color(0.55, 0.52, 0.6)
	e.ambient_light_energy = 0.7
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	world.add_child(sun)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(60, 1, 60)
	cs.shape = bs
	cs.position.y = -0.5
	floor_body.add_child(cs)
	var fm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	fm.mesh = pm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.25, 0.24, 0.26)
	fm.material_override = fmat
	floor_body.add_child(fm)
	world.add_child(floor_body)

	_p = (load("res://player/player.gd") as GDScript).new()
	_p.set("require_mouse_capture", false)
	_p.set("input_enabled", false)
	world.add_child(_p)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	world.add_child(_cam)
	_cam.current = true
	await _frames(20)

	var model: Node = _p.get("model")
	var targets := {
		"aim_level": Vector3(0, 1.2, -12), "aim_up": Vector3(0, 9.0, -10), "aim_down": Vector3(0, -2.5, -6),
		"aim_right": Vector3(10, 1.2, -8), "aim_left": Vector3(-8, 1.2, -10),
	}
	for k: String in targets:
		_p.call("look_at_point", targets[k])
		await _frames(25)
		_check_ik(k)
		await _shot(k, "q34")
	# swing: whip the view 70 degrees right and catch the arm leading the body
	_p.call("look_at_point", Vector3(0, 1.2, -12))
	await _frames(30)
	_p.call("look_at_point", Vector3(12, 1.2, -4))
	await _frames(3)
	await _shot("swing_mid", "q34")
	await _frames(30)
	await _shot("swing_settled", "q34")
	# firing: recoil kick
	_p.call("look_at_point", Vector3(0, 1.2, -12))
	await _frames(20)
	_p.set("force_fire", true)
	await _frames(14)
	await _shot("firing", "side")
	await _shot("firing_q", "q34")
	_p.set("force_fire", false)
	# walk / strafe
	_p.set("bot_move_dir", Vector3(0, 0, -1))
	for i in range(3):
		await _frames(7)
		await _shot("walk_%d" % i, "side")
	_p.set("bot_move_dir", Vector3(1, 0, 0))
	await _frames(20)
	await _shot("strafe_right", "q34")
	_p.set("bot_move_dir", Vector3.ZERO)
	_p.set("velocity", Vector3.ZERO)
	await _frames(30)
	(_p as Node3D).global_position = Vector3.ZERO
	# stage 4
	model.call("set_stage", 4, false)
	await _frames(10)
	await _shot("stage4", "q34")
	_p.set("has_grenade_launcher", true)
	_p.call("swap_weapon")
	await _frames(15)
	await _shot("launcher", "q34")
	await _shot("launcher_b", "back")
	_p.call("swap_weapon")
	await _frames(15)
	await _shot("stage4_front", "front")
	_check_ik("stage4")
	# cigar (hand up with the lighter, then the drag)
	model.call("play_cigar", 2.5, 6.0)
	await _frames(55)
	await _shot("cigar_light", "close")
	await _frames(150)
	await _shot("cigar_smoke", "close")
	model.call("set_stage", 0, false)
	# traversal poses
	for m: Array in [[3, "slide"], [1, "grind"], [2, "swing"]]:
		model.set("pose_override", m[0])
		await _frames(20)
		var rg: Node = model.call("get_rig")
		var sk: Skeleton3D = rg.get_skeleton()
		var lh := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hand_L")).origin
		var lf := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Foot_L")).origin
		print("    pose %s: rig mode %d w %.2f, left hand %s, left foot %s" % [m[1], rg.get("pose_mode"), rg.get("pose_w"), lh, lf])
		await _shot("pose_" + m[1], "side")
		await _shot("pose_" + m[1] + "_q", "q34")
	model.set("pose_override", -1)
	await _frames(20)
	# first person hands the gun back to the camera mount
	_p.call("set_first_person", true)
	await _frames(3)
	var m60: Node3D = _p.get("m60")
	_check(m60.get_parent() == _p.get("_weapon_mount"), "first person: gun on the viewmodel mount (%s)" % m60.get_parent().name)
	_p.call("set_first_person", false)
	await _frames(3)
	_check(String(m60.get_parent().name).begins_with("Hold_"), "third person: gun back in the hand (%s)" % m60.get_parent().name)

	if _fails.is_empty():
		print("RIG SHOTS: PASS (%d checks) -> %s" % [_checks, _out])
		quit(0)
	else:
		print("RIG SHOTS: FAIL")
		for f in _fails:
			print("  - " + f)
		quit(1)


func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame
	await process_frame


func _check(c: bool, label: String) -> void:
	_checks += 1
	print(("  ok    " if c else "  FAIL  ") + label)
	if not c:
		_fails.append(label)


## The barrel must point at the aim point (within the field-of-fire limits) and the gun's
## grip must sit in the right palm.
func _check_ik(tag: String) -> void:
	var model: Node = _p.get("model")
	var m60: Node3D = _p.get("m60")
	var aim: Vector3 = _p.call("get_aim_point")
	var muzzle: Vector3 = m60.call("get_muzzle_position")
	var barrel := -m60.global_basis.z.normalized()
	var want := (aim - m60.global_position).normalized()
	var err := rad_to_deg(barrel.angle_to(want))
	var sock: Node3D = model.call("gun_socket")
	var grip_err := sock.global_position.distance_to(m60.global_position + m60.global_basis * Vector3(m60.call("grip_offset")))
	_check(err < 12.0, "%s: barrel on the aim point (off by %.1f deg)" % [tag, err])
	_check(grip_err < 0.02, "%s: grip in the palm (%.3f m)" % [tag, grip_err])
	print("    %s muzzle %s aim %s" % [tag, muzzle, aim])


func _shot(name: String, view: String) -> void:
	var p := (_p as Node3D).global_position
	var yaw := (_p as Node3D).global_rotation.y
	var b := Basis(Vector3.UP, yaw)
	var eye: Vector3
	var look := p + Vector3(0, 1.1, 0) + b * Vector3(0, 0, -0.3)
	match view:
		"q34":
			eye = p + b * Vector3(3.2, 1.7, -4.2)
		"side":
			eye = p + b * Vector3(5.0, 1.2, -0.6)
		"back":
			eye = p + b * Vector3(2.6, 1.9, 3.6)
		"front":
			eye = p + b * Vector3(0.4, 1.4, -5.5)
		"close":
			eye = p + b * Vector3(1.0, 1.75, -1.6)
			look = p + Vector3(0, 1.62, 0) + b * Vector3(0, 0, -0.15)
	_cam.global_position = eye
	_cam.look_at(look, Vector3.UP)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
