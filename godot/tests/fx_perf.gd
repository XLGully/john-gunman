extends SceneTree
## Frame-time check for overlapping effects in a four-player horde:
##   godot --path . --fixed-fps 60 --disable-vsync --resolution 1600x900 -s res://tests/fx_perf.gd
## Four heroes hold the trigger in a walled arena with a crowd of rigged henchmen. A fixed
## schedule (by frame number, so every run does the same work) adds body hits, deaths and
## explosions near and far; halfway through all four fire Pure Aura. Prints median / p95 /
## p99 frame time plus the peak number of effect emitters and lights.
##   --shots=<dir>  also saves a few screenshots (do not use those runs for timing)
##
## Uses load() because a --script entry point compiles before autoloads register.

const WARMUP := 90
const HORDE_FRAMES := 600
const AURA_FRAMES := 600

var _crowd := 60
var _shots := ""
var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			_crowd = int(a.substr(4))
		elif a.begins_with("--shots="):
			_shots = a.substr(8)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	seed(7)
	_rng.seed = 7
	var world := Node3D.new()
	world.name = "FxArena"
	root.add_child(world)
	current_scene = world
	_build_arena(world)

	var player_script: GDScript = load("res://player/player.gd")
	var players: Array = []
	for i in range(4):
		var p = player_script.new()
		p.peer_id = i + 1
		p.is_local = i == 0
		p.input_enabled = false
		p.require_mouse_capture = false
		p.god_mode = true
		p.position = Vector3(-4.5 + 3.0 * i, 0.1, 14.0)
		world.add_child(p)
		p.force_fire = true
		players.append(p)
	var hud = load("res://ui/hud.gd").new()
	world.add_child(hud)
	hud.bind_player(players[0])

	var villain: GDScript = load("res://enemies/villain_model.gd")
	var crowd: Array = []
	for i in range(_crowd):
		var m = villain.new()
		m.setup(villain.random_henchman_kind() if i % 8 else "captain", "ak" if i % 8 else "pistol")
		world.add_child(m)
		m.position = Vector3(-13.5 + 3.0 * (i % 10), 0.0, 2.0 - 4.0 * (i / 10))
		crowd.append(m)

	for i in range(WARMUP):
		_step(world, players, crowd, i)
		await process_frame
	await _measure("HORDE", world, players, crowd, HORDE_FRAMES)
	for p in players:
		p.aura.meter = p.aura.capacity()
		p.aura.try_activate()
	await _measure("4x PURE AURA", world, players, crowd, AURA_FRAMES)
	Engine.time_scale = 1.0
	print("FX PERF: done")
	quit(0)


func _measure(label: String, world: Node3D, players: Array, crowd: Array, frames: int) -> void:
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var times: Array[float] = []
	var gpu: Array[float] = []
	var peak_emitters := 0
	var peak_lights := 0
	var last := Time.get_ticks_usec()
	for i in range(frames):
		_step(world, players, crowd, i)
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		if i % 10 == 0:
			var e := 0
			for n in world.find_children("*", "CPUParticles3D", true, false):
				e += int((n as CPUParticles3D).emitting or ((n as CPUParticles3D).visible and (n as CPUParticles3D).one_shot))
			var l := 0
			for n in world.find_children("*", "OmniLight3D", true, false):
				l += int((n as OmniLight3D).is_visible_in_tree() and (n as OmniLight3D).light_energy > 0.01)
			peak_emitters = maxi(peak_emitters, e)
			peak_lights = maxi(peak_lights, l)
		if _shots != "" and i in [1, 3, 6, 10, 14, 24, 40, 64, 123, 126, 246, 480]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%03d.png" % [_shots, label.replace(" ", "_").to_lower(), i])
		last = Time.get_ticks_usec()  # the bookkeeping above is not part of a frame
	times.sort()
	gpu.sort()
	print("FX PERF: " + "%s median %.2f p95 %.2f p99 %.2f ms | gpu median %.2f p95 %.2f ms | peak emitters %d lights %d" % [
		label, _pct(times, 0.5), _pct(times, 0.95), _pct(times, 0.99), _pct(gpu, 0.5), _pct(gpu, 0.95), peak_emitters, peak_lights])


func _pct(sorted: Array[float], q: float) -> float:
	return sorted[mini(int(q * sorted.size()), sorted.size() - 1)]


## The same scripted chaos for every run, keyed on the frame number.
func _step(world: Node3D, players: Array, crowd: Array, i: int) -> void:
	var impact: GDScript = load("res://weapons/impact_fx.gd")
	var explosion: GDScript = load("res://world/explosion.gd")
	for m in crowd:
		m.drive(1.0 / 60.0, Vector3(0, 0, 2.5), Vector3(0, 1, 14), true)
	for k in range(players.size()):
		players[k].look_at_point(Vector3(sin(i * 0.03 + k) * 12.0, 1.0 + 0.5 * sin(i * 0.05), -24.0))
	if i % 2 == 0:  # ~30 body hits a second
		var at := _spot(crowd)
		impact.flesh_hit(world, at + Vector3.UP * 1.2, Vector3(0, 0, -1))
	if i % 6 == 0:  # 10 deaths a second, credited round-robin
		var v: Node3D = crowd[_rng.randi() % crowd.size()]
		impact.death_pop(world, v.global_position + Vector3.UP * 1.2, Vector3(0, 0, -1), Color(0.15, 0.16, 0.15))
		root.get_node("Events").enemy_killed.emit(v, players[(i / 6) % players.size()], i % 48 == 0, "bullet")
	if i % 20 == 0:  # 3 explosions a second, plus chain reactions of five
		explosion.spawn_vfx(world, _spot(crowd) + Vector3.UP * 0.5, 4.0, Color(1.0, 0.5, 0.12), true)
	if i % 120 == 0:
		for c in range(5):
			explosion.spawn_vfx(world, Vector3(-8.0 + 4.0 * c, 0.5, -6.0), 4.0, Color(1.0, 0.5, 0.12), true)


func _spot(crowd: Array) -> Vector3:
	return (crowd[_rng.randi() % crowd.size()] as Node3D).global_position


func _build_arena(world: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.65)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.3, 0.32, 0.36)
	env.fog_density = 0.006
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	for b: Array in [[Vector3(40, 1, 60), Vector3(0, -0.5, 0)], [Vector3(40, 9, 1), Vector3(0, 4, -26)],
			[Vector3(1, 9, 60), Vector3(-18, 4, 0)], [Vector3(1, 9, 60), Vector3(18, 4, 0)]]:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = b[0]
		shape.shape = box
		body.add_child(shape)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = b[0]
		mi.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.35, 0.36, 0.38)
		mi.material_override = mat
		body.add_child(mi)
		world.add_child(body)
		body.position = b[1]
	for x: float in [-9.0, 0.0, 9.0]:
		var l := OmniLight3D.new()
		l.omni_range = 18.0
		l.light_energy = 2.0
		world.add_child(l)
		l.position = Vector3(x, 6.0, -4.0)
