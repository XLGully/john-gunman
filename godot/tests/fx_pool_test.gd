extends SceneTree
## Headless checks for the shared effect pool (caps, reuse, distance rules). Run:
##   godot --headless --path . -s res://tests/fx_pool_test.gd
## Logic only: rendering cost is measured by tests/fx_perf.gd.

var _fails := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, label: String) -> void:
	_checks += 1
	_fails += int(not cond)
	print("  %s  %s" % ["ok  " if cond else "FAIL", label])


func _run() -> void:
	await process_frame
	var Pool: GDScript = load("res://world/fx_pool.gd")
	var Impact: GDScript = load("res://weapons/impact_fx.gd")
	var Boom: GDScript = load("res://world/explosion.gd")
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	await process_frame
	var pool = Pool.of(world)
	check(pool == Pool.of(world), "one pool per scene")

	for i in range(400):
		var at := Vector3(randf_range(-8, 8), 1, -6)
		Impact.wall_hit(world, at, Vector3.BACK, Vector3.FORWARD)
		Impact.flesh_hit(world, at, Vector3.FORWARD)
		Impact.death_pop(world, at, Vector3.FORWARD, Color.BLACK)
		Impact.bullet_hole(world, at, Vector3.BACK, 10.0)
		Boom.spawn_vfx(world, at, 4.0, Color.ORANGE, true)
	var emitters := world.find_children("*", "CPUParticles3D", true, false).size()
	var lights := world.find_children("*", "OmniLight3D", true, false).size()
	var nodes: int = pool.get_child_count()
	check(emitters <= Pool.burst_cap(), "2000 effects at once stay under the cap (%d / %d emitters)" % [emitters, Pool.burst_cap()])
	check(lights <= Pool.MAX_LIGHTS, "flash lights capped (%d / %d)" % [lights, Pool.MAX_LIGHTS])
	check(pool._blasts.size() <= Pool.MAX_BLASTS, "explosion visuals capped (%d / %d)" % [pool._blasts.size(), Pool.MAX_BLASTS])
	for i in range(200):
		Impact.death_pop(world, Vector3(0, 1, -6), Vector3.FORWARD, Color.BLACK)
	check(pool.get_child_count() == nodes, "a warm pool reuses nodes (%d before and after)" % nodes)

	var kind: Dictionary = Pool.Kind
	var far_ok: bool = pool.burst(kind.DUST, Vector3(0, 0, -40), Vector3.UP, Color.WHITE)
	check(not far_ok, "distant dust is skipped")
	check(not pool.burst(kind.GORE, Vector3(0, 0, -30), Vector3.UP, Color.WHITE), "when a kind is full, a distant burst is dropped")
	check(pool.burst(kind.GORE, Vector3(0, 0, -5), Vector3.UP, Color.WHITE), "when a kind is full, a near burst takes the oldest")
	await create_timer(3.0).timeout
	check(pool.live_bursts() == 0, "every burst is finished after 3 s")
	var lit := 0
	for l in world.find_children("*", "OmniLight3D", true, false):
		lit += int((l as OmniLight3D).visible)
	check(lit == 0, "every flash light is off after 3 s")
	check(pool.burst(kind.GORE, Vector3(0, 0, -30), Vector3.UP, Color.WHITE), "a distant burst plays when there is room")

	var next := Node3D.new()
	root.add_child(next)
	current_scene = next
	world.free()
	Impact.wall_hit(next, Vector3.ZERO, Vector3.UP, Vector3.DOWN)
	check(Pool.of(next).get_parent() == next, "a scene reload gets a fresh pool")
	print("FX POOL TEST: %s (%d checks)" % ["PASS" if _fails == 0 else "FAIL", _checks])
	quit(mini(_fails, 1))
