extends SceneTree
## Enemy bullets: travel time, damage on arrival, every player alike, walls, dead shooters,
## and the loudness rules. Run:
##   godot --headless --path . -s res://tests/enemy_fire_test.gd

var _fails := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, label: String) -> void:
	_checks += 1
	_fails += int(not cond)
	print("  %s  %s" % ["ok  " if cond else "FAIL", label])


func _wait(ticks: int) -> void:
	for i in range(ticks):
		await physics_frame


func _wall(world: Node3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var w := StaticBody3D.new()
	w.collision_layer = 1
	var s := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	s.shape = b
	w.add_child(s)
	world.add_child(w)
	w.position = at
	return w


func _run() -> void:
	await process_frame
	var T := root.get_node("Tuning")
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	_wall(world, Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	var players: Array = []
	for i in range(2):
		var p = (load("res://player/player.gd") as GDScript).new()
		p.peer_id = i + 1
		p.is_local = i == 0
		p.input_enabled = false
		p.require_mouse_capture = false
		p.position = Vector3(i * 10.0, 0.05, 0)
		world.add_child(p)
		players.append(p)
	await _wait(10)
	var fire = (load("res://enemies/enemy_fire.gd") as GDScript).of(world)
	var speed: float = T.get_float("enemy_fire.speed_mps")

	for i in range(2):
		var p = players[i]
		var hp: float = p.health
		var other: float = players[1 - i].health
		var from: Vector3 = p.get_chest_position() + Vector3(0, 0, -20)
		fire.fire(null, from, from, Vector3.BACK, 35.0, 4.0, false, -13.0)
		check(p.health == hp, "player %d: not hurt the moment the trigger is pulled" % (i + 1))
		await _wait(int(20.0 / speed * 60.0 * 0.6))
		check(p.health == hp and fire.live_bullets() == 1, "player %d: bullet still in the air part way" % (i + 1))
		await _wait(int(20.0 / speed * 60.0) + 4)
		check(is_equal_approx(p.health, hp - 4.0) and players[1 - i].health == other, "player %d: hurt once, for 4, nobody else" % (i + 1))
		check(fire.live_bullets() == 0, "bullet gone after it lands")

	var p0 = players[0]
	var hp0: float = p0.health
	var muzzle: Vector3 = p0.get_chest_position() + Vector3(0, 0, -20)
	var shooter := Node3D.new()
	world.add_child(shooter)
	fire.fire(shooter, muzzle, muzzle, Vector3.BACK, 35.0, 4.0, false, -13.0)
	shooter.free()
	await _wait(40)
	check(is_equal_approx(p0.health, hp0 - 4.0), "a dead man's last bullet still lands")

	hp0 = p0.health
	fire.fire(null, muzzle, muzzle, Vector3.BACK, 35.0, 0.0, false, -13.0)
	await _wait(40)
	check(p0.health == hp0, "dying bursts are harmless")
	fire.fire(null, muzzle, muzzle, Vector3.BACK, 10.0, 4.0, false, -13.0)
	await _wait(40)
	check(p0.health == hp0, "bullets stop at their range")

	var w := _wall(world, p0.position + Vector3(0, 1.5, -8), Vector3(4, 3, 0.3))
	await _wait(2)
	fire.fire(null, muzzle, muzzle, Vector3.BACK, 35.0, 4.0, false, -13.0)
	await _wait(40)
	check(p0.health == hp0, "walls stop bullets")
	var poke: Vector3 = p0.get_chest_position()
	poke.z = w.position.z + 0.5
	fire.fire(null, poke + Vector3(0, 0, -1), poke, Vector3.BACK, 35.0, 4.0, false, -13.0)
	await _wait(40)
	check(p0.health == hp0, "a barrel poking through a wall cannot shoot past it")
	w.free()

	# a player running sideways is led: the aimed shot meets him
	var from := Vector3(0, 1.25, -15)
	var vel := Vector3(5.5, 0, 0)
	var aim: Vector3 = fire.lead(from, Vector3(0, 1.25, 0), vel)
	var t := from.distance_to(aim) / speed
	check((Vector3(0, 1.25, 0) + vel * t).distance_to(aim) < 0.1, "aimed shots lead a running player")

	for i in range(600):
		fire.fire(null, muzzle, muzzle, Vector3.UP, 35.0, 0.0, false, -13.0)
	check(fire.live_bullets() <= T.get_int("enemy_fire.max_bullets"), "bullets capped (%d)" % fire.live_bullets())
	var playing := 0
	for v in fire._voices:
		playing += int(v.playing)
	check(playing <= T.get_int("enemy_fire.gun_voices"), "600 shots at once use %d voices" % playing)
	# the M60 plays at its own ceiling (max_db) from the hero's camera; every enemy voice stops well short
	var ceiling: float = p0.m60._audio.max_db
	for v in fire._voices:
		check(v.max_db <= ceiling - 6.0, "enemy gun voice capped 6 dB or more under the M60 (%.0f vs %.0f)" % [v.max_db, ceiling])

	print("ENEMY FIRE TEST: %s (%d checks)" % ["PASS" if _fails == 0 else "FAIL", _checks])
	quit(int(_fails > 0))
