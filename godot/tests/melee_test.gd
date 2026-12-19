extends SceneTree
## Melee and the perfect-reload bonus, with two players on a bare floor:
##   godot --headless --path . --fixed-fps 60 -s res://tests/melee_test.gd [-- --shots=DIR]
## With --shots (needs a renderer) it also saves the punch from the side and the front.

var _fails: Array[String] = []
var _shots := ""
var _kills: Array = []
var _styles: Array = []
var _cam: Camera3D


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
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(_shots)
	var T: Node = root.get_node("Tuning")
	var E: Node = root.get_node("Events")
	E.connect("enemy_killed", func(_e: Node3D, k: Node, _c: bool, cause: String) -> void: _kills.append([k, cause]))
	E.connect("style_action", func(p: Node, act: String, gain: float, _w: bool) -> void: _styles.append([p, act, gain]))
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	_box(world, Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	if _shots != "":
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-50, 35, 0)
		world.add_child(sun)
		_cam = Camera3D.new()
		_cam.fov = 45.0
		world.add_child(_cam)
	var p = _player(world, Vector3.ZERO)
	var mate = _player(world, Vector3(20, 0, 0))
	mate.is_local = false
	await _steps(20)
	p.look_at_point(Vector3(0, 1.4, -10))
	await _steps(5)

	print("[reach]")
	var base: float = T.get_float("melee.damage")
	check(absf(p.melee.damage() - base) < 0.01, "%.0f damage with no steroids" % p.melee.damage())
	var front = await _dummy(world, Vector3(0, 0, -1.6), 1.0e6)
	var behind = await _dummy(world, Vector3(0, 0, 1.6), 1.0e6)
	var far = await _dummy(world, Vector3(0.4, 0, -6.0), 1.0e6)
	var full: float = front.health
	_press(KEY_F)
	await _steps(2)
	check(p.melee.is_swinging() and p.melee.swings == 1, "F swings")
	check(mate.melee.swings == 0, "only for the player who pressed it")
	check(not p.can_fire(), "no shooting mid-swing")
	check(front.health == full, "nothing lands during the wind-up")
	if _shots != "":
		await _shot("windup")
	_press(KEY_3)
	await _steps(8)
	if _shots != "":
		await _shot("hit")
		await _shot("hit_front", Vector3(1.6, 1.6, -3.2))
	check(absf(full - front.health - base) < 0.1, "the man in front takes %.0f" % (full - front.health))
	check(behind.health == full and far.health == full, "not the one behind, nor the one out of reach")
	check(p.melee.swings == 1, "cooldown: no second swing")
	await _steps(60)
	check(p.can_fire() and not p.melee.is_swinging(), "gun back up after")
	_press(KEY_3)
	await _steps(2)
	check(p.melee.swings == 2, "3 swings too")
	await _steps(60)

	print("[walls]")
	var wall := _box(world, Vector3(0, 1.5, -0.9), Vector3(4, 3, 0.1))
	await _steps(2)
	var before: float = front.health
	p.melee.swing()
	await _steps(30)
	check(front.health == before, "no punching through walls")
	wall.queue_free()
	for h in [front, behind, far]:
		h.queue_free()
	await _steps(40)

	print("[steroids]")
	p.juice.add(1000.0)
	var top: float = p.melee.damage()
	check(top > base * 3.0, "%.0f damage at Critical Mass, x%.1f" % [top, top / base])
	check(absf(mate.melee.damage() - base) < 0.01, "the other player's punch is unchanged")
	p.juice.mass = 1.0

	print("[kill]")
	var mook = await _dummy(world, Vector3(0, 0, -1.6), -1.0)
	p.melee.swing()
	await _steps(20)
	check(_kills.size() == 1 and _kills[0][0] == p and _kills[0][1] == "melee", "a henchman drops in one, credited to him")
	check(absf(p.last_kill_score - T.get_float("combo.score_henchman") * T.get_float("combo.score_melee_bonus")) < 0.01, "worth %.0f score" % p.last_kill_score)
	check(mate.combo.kills == 0, "not to the other player")

	print("[downed]")
	await _steps(60)
	p.downed = true
	check(not p.melee.swing(), "no punching while down")
	p.downed = false

	print("[perfect reload]")
	p.combo.reset()
	_styles.clear()
	await _reload(p, 1.0)
	check(p.combo.mult() == 2.0 and p.combo.is_active(), "an empty belt, perfect: x%s" % p.combo.mult())
	check(_styles.size() == 1 and _styles[0][0] == p and _styles[0][1] == "perfect_reload" and _styles[0][2] == 1.0, "the HUD is told, for him alone")
	check(mate.combo.mult() == 1.0, "the other player stays at x1")
	await _reload(p, 0.1)
	check(p.combo.mult() == 2.0, "topping up a nearly full belt adds nothing")
	await _reload(p, 1.0, 0.07)
	check(p.combo.mult() == 2.0, "a good reload adds nothing")
	for i in range(30):
		p.combo.add_perfect_reload()
	check(p.combo.mult() == T.get_float("combo.max_mult"), "still capped at x%s" % p.combo.mult())
	p.combo.tick(60.0)  # the belt swap still holds the timer
	p.combo.tick(60.0)
	check(p.combo.mult() == 1.0, "gone when the combo lapses")

	print("MELEE TEST: %s" % ("PASS" if _fails.is_empty() else "FAIL\n  " + "\n  ".join(_fails)))
	quit(0 if _fails.is_empty() else 1)


func _player(world: Node, at: Vector3) -> Node:
	var p = load("res://player/player.gd").new()
	p.require_mouse_capture = false
	p.position = at
	p.god_mode = true
	world.add_child(p)
	return p


## A henchman who just stands there. hp < 0 keeps his own.
func _dummy(world: Node, at: Vector3, hp: float) -> Node:
	var h = load("res://enemies/henchman.gd").new()
	h.setup(false)
	h.position = at
	world.add_child(h)
	h.set_physics_process(false)
	if hp > 0.0:
		h.health = hp
	await _steps(2)
	return h


func _reload(p, spent: float, off := 0.0) -> void:
	var g = p.m60
	g.reloading = false
	g.belt = roundi(g.belt_size() * (1.0 - spent))
	g.press_reload()
	g._reload_t = (g.zone_at + off) * g._reload_len
	g.press_reload()
	g.refill()
	await _steps(1)


func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		root.push_input(e)


func _box(world: Node, at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	b.position = at
	world.add_child(b)
	if _shots != "":
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		b.add_child(mi)
	return b


func _shot(name: String, from := Vector3(-3.6, 1.6, -1.2)) -> void:
	paused = true
	_cam.look_at_from_position(from, Vector3(0, 1.15, -0.8))
	_cam.current = true
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_shots.path_join(name + ".png"))
	paused = false
