extends SceneTree
## In-level screenshots of the villains in The Collider: a squad in the LHC tunnel, then
## the General's mutation and the fight in the detector cavern. Needs a renderer:
##   godot --path . -s res://tests/level_villain_shots.gd -- --level=collider --out=C:/dir
## Classes that use autoloads are reached through the running main scene (dynamic calls).

var _out := "user://level_villain_shots"
var _main: Node
var _cam: Camera3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://main.tscn")
	await _frames(30)
	_main = current_scene
	var player: Node3D = _main.get("local_player")
	var director: Node = _main.get("director")
	var enemies: Node3D = _main.get("enemies_root")
	player.set("input_enabled", false)
	_cam = Camera3D.new()
	_cam.fov = 50.0
	_main.add_child(_cam)
	_cam.current = true
	# 1. a squad advancing down the tunnel at the hero
	player.global_position = Vector3(0, 0.1, -20)
	player.call("look_at_point", Vector3(0, 1.5, -40))
	var hs := (load("res://enemies/henchman.gd") as GDScript)
	for i in range(9):
		var h: Node3D = hs.new()
		h.call("setup", i == 4)
		enemies.add_child(h)
		h.global_position = Vector3(-3.5 + (i % 5) * 1.7, 0.1, -31.0 - (i / 5) * 2.5)
	await _frames(90)
	await _shot("tunnel_squad_q34", player.global_position + Vector3(4.5, 3.2, -6.0), Vector3(0, 1.0, -31))
	await _shot("tunnel_squad_high", player.global_position + Vector3(1.5, 5.5, 1.0), Vector3(0, 0, -29))
	player.set("force_fire", true)
	await _frames(25)
	await _shot("tunnel_firefight", player.global_position + Vector3(3.0, 2.6, 3.0), Vector3(0, 1.0, -28))
	player.set("force_fire", false)
	await _frames(60)
	for n in enemies.get_children():
		if n.has_method("take_hit"):
			n.call("take_hit", 1.0e6, player, player.global_position, GameConst.HIT_EXPLOSION)
	await _frames(10)
	await _shot("tunnel_ragdolls", player.global_position + Vector3(3.5, 3.5, -3.0), Vector3(0, 0.5, -30))
	# 2. the finale in the detector cavern
	for n in enemies.get_children():
		n.queue_free()
	player.global_position = Vector3(-31, 0.1, -190)
	player.call("look_at_point", Vector3(-31, 2, -205))
	await _frames(10)
	director.call("_start_boss")
	var boss: Node3D = director.get("boss")
	await _frames(100)
	await _shot("boss_1_general", Vector3(-27.5, 3.0, -197.5), boss.global_position + Vector3(0, 1.4, 0))
	await _until(func() -> bool: return int(boss.get("stage")) == 2, 6.0)
	await _frames(100)
	await _shot("boss_2_beam", Vector3(-22.0, 6.0, -193.0), boss.global_position + Vector3(0, 4.0, -2.0))
	await _until(func() -> bool: return int(boss.get("stage")) == 3, 5.0)
	await _frames(10)
	await _shot("boss_3_rip", Vector3(-27.0, 3.2, -198.0), boss.global_position + Vector3(0, 1.8, 0))
	await _until(func() -> bool: return int(boss.get("stage")) == 4, 4.0)
	await _frames(40)
	await _shot("boss_4_roar", Vector3(-27.5, 3.0, -197.0), boss.global_position + Vector3(0, 1.9, 0))
	await _until(func() -> bool: return int(boss.get("stage")) == 5, 5.0)
	await _frames(120)
	var mid: Vector3 = (player.global_position + boss.global_position) * 0.5
	await _shot("boss_5_fight", mid + Vector3(7.0, 6.0, 6.0), mid + Vector3(0, 1.0, 0))
	print("LEVEL VILLAIN SHOTS: done -> " + _out)
	quit(0)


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


func _shot(name: String, eye: Vector3, look: Vector3) -> void:
	_cam.current = true
	_cam.global_position = eye
	_cam.look_at(look, Vector3.UP)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("    shot " + name)
