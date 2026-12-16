extends SceneTree
## Visual + logic check of the General's mutation set piece and the boss fight, on a bare
## stage with the hero. Needs a renderer (not --headless):
##   godot --path . -s res://tests/boss_shots.gd -- --out=C:/some/dir
## Asserts: invulnerable during the set piece, becomes the mutant (bigger), medals fly,
## the fight starts with a health bar, the slam hurts the player, death ragdolls and emits
## `defeated`. Prints BOSS SHOTS: PASS / FAIL.

var _out := "user://boss_shots"
var _cam: Camera3D
var _fails: Array[String] = []
var _checks := 0
var _p: Node3D
var _boss: Node3D  # GeneralBoss (loaded at runtime: -s scripts compile before autoloads)
var _defeated := false
var _world: Node3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	_world = Node3D.new()
	root.add_child(_world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.12, 0.12, 0.14)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.55, 0.6)
	e.ambient_light_energy = 0.7
	e.glow_enabled = true
	env.environment = e
	_world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	_world.add_child(sun)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = GameConst.LAYER_WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(80, 1, 80)
	cs.shape = bs
	cs.position.y = -0.5
	floor_body.add_child(cs)
	var fm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	fm.mesh = pm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.4, 0.4, 0.42)
	fm.material_override = fmat
	floor_body.add_child(fm)
	_world.add_child(floor_body)
	_p = (load("res://player/player.gd") as GDScript).new()
	_p.set("require_mouse_capture", false)
	_p.set("input_enabled", false)
	_world.add_child(_p)
	_p.global_position = Vector3(0, 0.1, 0)
	_cam = Camera3D.new()
	_cam.fov = 45.0
	_world.add_child(_cam)
	_cam.current = true

	_boss = (load("res://enemies/general_boss.gd") as GDScript).new()
	_boss.call("setup", false)
	_world.add_child(_boss)
	_boss.global_position = Vector3(0, 0.1, -9)
	_boss.connect("defeated", func() -> void: _defeated = true)
	_p.call("look_at_point", Vector3(0, 1.5, -9))
	await _frames(10)
	var hp0 := float(_boss.get("health"))
	_boss.call("begin", Vector3(0, 12, -16))
	_boss.call("take_hit", 500.0, _p, _p.global_position, GameConst.HIT_BULLET)
	_check(float(_boss.get("health")) == hp0, "invulnerable during the set piece")
	_check(_boss.get("model").kind == "general", "starts as the General")
	await _frames(60)
	await _shot("1_general", Vector3(2.5, 2.4, -4.5), _boss.global_position + Vector3(0, 1.5, 0))
	await _until(func() -> bool: return int(_boss.get("stage")) == 2, 6.0)
	await _frames(90)
	await _shot("2_beam", Vector3(4.5, 3.0, -3.5), _boss.global_position + Vector3(0, 2.5, 0))
	await _until(func() -> bool: return int(_boss.get("stage")) == 3, 5.0)
	await _frames(8)
	await _shot("3_rip", Vector3(3.5, 2.6, -4.0), _boss.global_position + Vector3(0, 1.8, 0))
	_check(_boss.get("model").kind == "boss", "mutated into the boss model")
	_check(_boss.get("model").height > 2.6, "mutant is ~1.4x hero height (%.2f m)" % _boss.get("model").height)
	var flying := 0
	for n in _world.get_children():
		if n is RigidBody3D:
			flying += 1
	_check(flying > 20, "medals and buttons flying (%d bodies)" % flying)
	await _until(func() -> bool: return int(_boss.get("stage")) == 4, 4.0)
	await _frames(30)
	await _shot("4_roar", Vector3(3.0, 2.8, -3.0), _boss.global_position + Vector3(0, 2.0, 0))
	await _until(func() -> bool: return int(_boss.get("stage")) == 5, 5.0)
	_check(int(_boss.get("stage")) == 5, "fight starts")
	var hp_p: float = _p.get("health")
	await _until(func() -> bool: return float(_p.get("health")) < hp_p, 12.0)
	_check(float(_p.get("health")) < hp_p, "boss hurts the player (%.0f -> %.0f)" % [hp_p, float(_p.get("health"))])
	await _shot("5_fight", _p.global_position + Vector3(4.0, 5.0, 5.0), _boss.global_position + Vector3(0, 1.2, 0))
	_boss.call("take_hit", 300.0, _p, _p.global_position, GameConst.HIT_BULLET)
	_check(float(_boss.get("health")) < hp0, "takes damage in the fight")
	_boss.call("take_hit", 1.0e6, _p, _p.global_position, GameConst.HIT_EXPLOSION)
	await _frames(40)
	_check(_defeated, "defeated emitted")
	await _shot("6_ragdoll", Vector3(5.0, 4.0, -2.0), Vector3(0, 0.5, -10))

	if _fails.is_empty():
		print("BOSS SHOTS: PASS (%d checks) -> %s" % [_checks, _out])
		quit(0)
	else:
		print("BOSS SHOTS: FAIL")
		for f in _fails:
			print("  - " + f)
		quit(1)


func _until(c: Callable, timeout_s: float) -> void:
	var t := 0.0
	while not c.call() and t < timeout_s:
		await physics_frame
		t += 1.0 / 60.0
	await process_frame


func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame
	await process_frame


func _check(c: bool, label: String) -> void:
	_checks += 1
	print(("  ok    " if c else "  FAIL  ") + label)
	if not c:
		_fails.append(label)


func _shot(name: String, eye: Vector3, look: Vector3) -> void:
	_cam.global_position = eye
	_cam.look_at(look, Vector3.UP)
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("    shot " + name)
