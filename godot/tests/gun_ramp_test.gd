extends SceneTree
## The M60's wind-up and no sprinting while shooting, with two players on a bare floor:
##   godot --headless --path . --fixed-fps 60 -s res://tests/gun_ramp_test.gd

var _fails: Array[String] = []


func _initialize() -> void:
	_run()


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


func _steps(n: int) -> void:
	for i in range(n):
		await physics_frame


func _run() -> void:
	await process_frame
	var T: Node = root.get_node("Tuning")
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(400, 1, 400)
	cs.shape = bs
	ground.add_child(cs)
	ground.position.y = -0.5
	world.add_child(ground)
	var p = _player(world, Vector3.ZERO)
	var mate = _player(world, Vector3(20, 0, 0))
	mate.is_local = false
	await _steps(30)

	print("[wind-up]")
	var base: float = T.get_float("m60.fire_rate_rpm")
	var top: float = base * T.get_float("m60.ramp_top_mult")
	p.force_fire = true
	var at: Array[int] = []
	var seen := 0
	for f in range(1500):
		await physics_frame
		while seen < p.m60.shots_fired:
			seen += 1
			at.append(f)
		if seen >= 78:
			break
	var early := _rpm(at, 0, 10)
	var mid := _rpm(at, 25, 35)
	var late := _rpm(at, 65, 77)
	check(absf(early - base) < base * 0.06, "first 10 rounds at %.0f rpm" % early)
	check(mid > early * 1.1 and mid < late * 0.95, "climbing: %.0f rpm around round 30" % mid)
	check(absf(late - top) < top * 0.06, "%.0f rpm by round 65, %.1f s in" % [late, at[64] / 60.0])
	check(mate.m60.burst == 0 and mate.m60.ramp_mult() == 1.0, "the other player's gun hasn't moved")
	p.force_fire = false
	await _steps(3)
	check(p.m60.burst == 0, "letting go starts it over")

	print("[clicking]")
	p.m60.refill()
	await _steps(30)
	var n0: int = p.m60.shots_fired
	for i in range(60):  # 10 clicks a second for 6 s
		p.force_fire = true
		await _steps(3)
		p.force_fire = false
		await _steps(3)
	var clicked: float = (p.m60.shots_fired - n0) / 6.0 * 60.0
	check(clicked <= base * 1.06, "hammering the mouse: %.0f rpm, no faster than holding" % clicked)

	print("[sprint]")
	p.m60.refill()
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _steps(40)
	var run := Vector2(p.velocity.x, p.velocity.z).length()
	check(p.sprinting and run > 7.5, "sprints at %.1f m/s" % run)
	p.force_fire = true
	await _steps(40)
	var walk := Vector2(p.velocity.x, p.velocity.z).length()
	check(not p.sprinting and walk < T.get_float("movement.walk_speed"), "not while shooting: %.1f m/s" % walk)
	p.m60.belt = 0
	await _steps(40)
	check(p.m60.reloading and p.sprinting, "he can run while he swaps belts")
	p.m60.refill()
	p.force_fire = false
	await _steps(10)
	check(p.sprinting, "and again once he stops shooting")
	p.give_grenade_launcher()
	p.swap_weapon()
	p.force_fire = true
	await _steps(5)
	check(not p.sprinting, "same with the launcher")
	Input.action_release("move_forward")
	Input.action_release("sprint")

	print("GUN RAMP TEST: %s" % ("PASS" if _fails.is_empty() else "FAIL\n  " + "\n  ".join(_fails)))
	quit(0 if _fails.is_empty() else 1)


func _rpm(at: Array[int], a: int, b: int) -> float:
	return 3600.0 * (b - a) / maxf(at[b] - at[a], 1.0)


func _player(world: Node, at: Vector3) -> Node:
	var p = load("res://player/player.gd").new()
	p.require_mouse_capture = false
	p.position = at
	p.god_mode = true
	world.add_child(p)
	return p
