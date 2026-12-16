extends SceneTree
## Frame-time check for a crowd of rigged villains (waves.max_alive is 100):
##   godot --path . -s res://tests/villain_perf.gd -- --n=80
## Spawns N walking, aiming henchmen in a ring around a gameplay-height camera and
## prints the average process + physics frame time, with and without the rig LOD.

var _n := 80


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			_n = int(a.substr(4))
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	cam.global_position = Vector3(0, 9, 7)
	cam.look_at(Vector3.ZERO, Vector3.UP)
	var ms: Array[VillainModel] = []
	for i in range(_n):
		var m := VillainModel.new()
		m.setup(VillainModel.random_henchman_kind() if i % 8 else "captain", "ak" if i % 8 else "pistol")
		world.add_child(m)
		var a := TAU * float(i) / _n
		var r := 4.0 + float(i % 5) * 4.0
		m.position = Vector3(cos(a) * r, 0, sin(a) * r)
		ms.append(m)
	for lod: bool in [true, false]:
		var t0 := Time.get_ticks_usec()
		var frames := 0
		while frames < 240:
			for m in ms:
				m.drive(1.0 / 60.0, Vector3(0, 0, -2.5), Vector3.ZERO + Vector3.UP, true)
				if not lod:
					m.rig.skip = 0
			await process_frame
			frames += 1
		var ms_per := float(Time.get_ticks_usec() - t0) / 1000.0 / frames
		print("VILLAIN PERF: %d villains, rig LOD %s: %.2f ms/frame (%.0f fps)" % [_n, "on" if lod else "off", ms_per, 1000.0 / ms_per])
	quit(0)
