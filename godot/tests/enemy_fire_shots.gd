extends SceneTree
## Picture and sound check for enemy gunfire. Real henchmen shoot at a hero in a small arena.
##   godot --path . --resolution 1280x720 --fixed-fps 60 --write-movie <file.avi> -s res://tests/enemy_fire_shots.gd -- --mode=both
## --mode=enemy : only they shoot     --mode=hero : only the M60     --mode=both
## --shots=<dir> saves a few frames.  --n=<crowd>

var _mode := "both"
var _dir := ""
var _n := 14


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			_mode = a.substr(7)
		elif a.begins_with("--shots="):
			_dir = a.substr(8)
		elif a.begins_with("--n="):
			_n = int(a.substr(4))
	_run.call_deferred()


func _run() -> void:
	await process_frame
	seed(11)
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	(load("res://tests/fx_perf.gd") as GDScript).new()._build_arena(world)
	var p = (load("res://player/player.gd") as GDScript).new()
	p.is_local = true
	p.input_enabled = false
	p.require_mouse_capture = false
	p.god_mode = true
	p.position = Vector3(0, 0.1, 12)
	world.add_child(p)
	if _mode != "hero":
		for i in range(_n):
			var h = (load("res://enemies/henchman.gd") as GDScript).new()
			h.setup(i % 8 == 0)
			h.position = Vector3(-9.0 + 18.0 * float(i % 7) / 6.0, 0.1, 1.0 - 2.5 * float(i / 7))
			world.add_child(h)
			h.health = 1.0e9
	for i in range(30):
		await process_frame
	p.force_fire = _mode != "enemy"
	for i in range(360):
		p.look_at_point(Vector3(sin(i * 0.02) * 5.0, 5.0, -24.0))  # over their heads
		await process_frame
		if _dir != "" and i % 12 == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%03d.png" % [_dir, _mode, i])
	quit(0)
