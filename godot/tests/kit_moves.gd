extends SceneTree
## Checks the kit's moves in real levels: rope gap crossing, long stair grind, slide traps,
## shoot-down door, tanks, spawn doors on the old levels.
##   godot --headless --path . --fixed-fps 60 -s res://tests/kit_moves.gd
## (Game classes are reached dynamically: -s scripts compile before autoloads exist.)

const LV := "res://world/kit/levels/"
var _fails := 0
var _main: Node


func _initialize() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _ticks(n: int) -> void:
	for i in range(n):
		await physics_frame


func _load(id: String) -> void:
	if _main != null:
		_main.queue_free()
		await _ticks(3)
	root.get_node("RunState").set("level_id", id)
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _ticks(6)
	_main.get("local_player").set("require_mouse_capture", false)


func _place(p: Node3D, at: Vector3, dir: Vector3) -> void:
	p.global_position = at
	p.set("velocity", Vector3.ZERO)
	p.set("_yaw", atan2(-dir.x, -dir.z))
	p.rotation.y = atan2(-dir.x, -dir.z)
	await _ticks(4)


func _find(script_name: String) -> Array:
	return _main.find_children("*", script_name, true, false)


func _swing(gap: Node3D, forward: bool) -> void:
	var p: Node3D = _main.get("local_player")
	var tr: Node = p.get("traversal")
	tr.call("force_exit")
	p.set("god_mode", true)
	await _ticks(30)
	(tr.get("flow_names") as Array).clear()
	var dir := -gap.global_basis.z * (1.0 if forward else -1.0)
	var from: Vector3 = gap.global_position if forward else gap.to_global(Vector3(0, 0, -8))
	var rope_x: float = -0.9 if forward else 0.9
	from += gap.global_basis.x * rope_x
	await _place(p, from - dir * 0.6 + Vector3.UP * 0.05, dir)
	tr.call("on_jump_pressed")
	var grabbed := int(tr.get("mode")) == 2
	var left := false
	var let_go := 4.6 * float(gap.call("gap_m")) / 8.0  # wider holes need a later release
	for i in range(240):
		p.set("bot_move_dir", dir)
		var along := (p.global_position - from).dot(dir)
		if not left and grabbed and along > let_go and (p.get("velocity") as Vector3).dot(dir) > 1.0:
			tr.call("on_jump_pressed")
			left = true
		await physics_frame
		if int(tr.get("mode")) == 0 and bool(p.call("is_on_floor")) and i > 30:
			break
	p.set("bot_move_dir", Vector3.ZERO)
	var done := (p.global_position - from).dot(dir)
	_check(grabbed and done > 7.6 and done < 25.0 and p.global_position.y > minf(gap.global_position.y, 0.0) - 0.5,
		"swing %s %s: grabbed %s, let go %s, landed %.1f m across at height %.1f" % [gap.name, "over" if forward else "back", grabbed, left, done, p.global_position.y - from.y])


func _run() -> void:
	await process_frame
	print("ROPES")
	await _load(LV + "04_gangways.tscn")
	for g: Node3D in _find("KitRope"):
		await _swing(g, true)
		await _swing(g, false)
	print("HANDRAILS")
	var p: Node3D = _main.get("local_player")
	p.get("traversal").call("force_exit")  # the last swing may still be on its rope
	var deck: Node3D = _find("KitGantry")[0]
	var edge := deck.to_global(Vector3(-2, 0.05, -10))
	await _place(p, edge + deck.global_basis.x * 1.0, -deck.global_basis.x)
	for i in range(60):
		p.set("bot_move_dir", -deck.global_basis.x)
		await physics_frame
	p.set("bot_move_dir", Vector3.ZERO)
	_check(p.global_position.y > edge.y - 0.3, "railing stops the player walking off")

	print("GRIND")
	await _load(LV + "05_grind_down.tscn")
	p = _main.get("local_player")
	var st: Node3D = _find("KitStairs")[0]
	await _place(p, st.to_global(Vector3(2.6, 0.05, -0.5)), -st.global_basis.z)
	p.get("traversal").call("on_jump_pressed")
	var start := p.global_position
	var top_speed := 0.0
	for i in range(600):
		await physics_frame
		top_speed = maxf(top_speed, (p.get("velocity") as Vector3).length())
		if int(p.get("traversal").get("mode")) != 1:
			break
	_check(start.distance_to(p.global_position) > 45.0, "ground %.0f m in one go, top speed %.0f m/s, dropped %.0f m" % [start.distance_to(p.global_position), top_speed, start.y - p.global_position.y])

	print("TRAPS")
	await _load(LV + "03_laser_lab.tscn")
	p = _main.get("local_player")
	for t: Node3D in _find("TrapZone"):
		var fwd := -t.global_basis.z
		p.set("health", 300.0)
		await _place(p, t.global_position - fwd * 2.5 + Vector3.UP * 0.05, fwd)
		for i in range(50):
			p.set("bot_move_dir", fwd)
			await physics_frame
		var walked := (p.global_position - t.global_position).dot(fwd)
		var hurt := 300.0 - float(p.get("health"))
		p.set("health", 300.0)
		await _place(p, t.global_position - fwd * 2.5 + Vector3.UP * 0.05, fwd)
		p.set("bot_move_dir", Vector3.ZERO)
		await _ticks(100)
		await _place(p, t.global_position - fwd * 2.5 + Vector3.UP * 0.05, fwd)
		p.set("health", 300.0)
		await _ticks(40)
		p.set("health", 300.0)
		p.get("traversal").call("try_slide", fwd)
		await _ticks(50)
		_check(walked < 0.0 and hurt > 0.0, "%s: walking hurts (%.0f) and throws you back (%.1f m)" % ["blades" if t.get("blades") else "lasers", hurt, walked])
		_check((p.global_position - t.global_position).dot(fwd) > 1.0 and float(p.get("health")) >= 299.0, "   sliding gets through untouched (%.1f m)" % (p.global_position - t.global_position).dot(fwd))

	print("SHOOT-DOWN DOOR AND TANKS")
	var door: Node = _find("BreachDoor")[0]
	door.call("take_hit", 5000.0, p, Vector3.ZERO, 1)
	await _ticks(2)
	_check(is_instance_valid(door), "locked door ignores bullets")
	door.call("unlock")
	door.call("take_hit", 100.0, p, Vector3.ZERO, 1)
	_check(not door.is_queued_for_deletion(), "unlocked door takes damage but holds")
	door.call("take_hit", 5000.0, p, Vector3.ZERO, 1)
	await _ticks(3)
	_check(not is_instance_valid(door), "then blows open")
	var tanks := _find("ScienceProp")
	var n := tanks.size()
	tanks[0].call("take_hit", 5000.0, p, Vector3.ZERO, 1)
	await _ticks(40)
	_check(_find("ScienceProp").size() < n, "tanks burst (%d -> %d)" % [n, _find("ScienceProp").size()])

	print("SPINNER, PLANK, WATER")
	await _load(LV + "09_splash_course.tscn")
	_main.get("director").set_physics_process(false)
	p = _main.get("local_player")
	var disc: Node3D = null
	var plank: Node3D = null
	for b: Node3D in _find("SpinnerBody"):
		if int(b.get("piece").get("arms")) > 0:
			disc = b
		else:
			plank = b
	var c: Vector3 = disc.global_position
	var a0: float = disc.global_rotation.y
	p.set("health", 1.0e6)
	disc.set("_cooldowns", {p: 1.0e9})
	await _place(p, c + Vector3(0, 0.05, 6), Vector3.FORWARD)
	var at0 := p.global_position - c
	a0 = disc.global_rotation.y
	await _ticks(120)
	var at1 := p.global_position - c
	var want := rad_to_deg(angle_difference(a0, disc.global_rotation.y))
	var got := rad_to_deg(Vector3(at0.x, 0, at0.z).signed_angle_to(Vector3(at1.x, 0, at1.z), Vector3.UP))
	_check(absf(want) > 15.0 and absf(want - got) < 6.0, "deck carries you round: deck turned %.0f, player %.0f degrees, still %.1f m from the middle" % [want, got, Vector2(at1.x, at1.z).length()])
	disc.set("_cooldowns", {})
	p.set("health", 300.0)
	var hurt := 0.0
	for i in range(400):
		await physics_frame
		hurt = 300.0 - float(p.get("health"))
		if hurt > 0.0:
			break
	_check(hurt > 0.0, "an arm hits you if you just stand there (%.0f)" % hurt)
	# dodge one: slide when the arm is about to arrive
	var dodged := false
	await _ticks(100)
	await _place(p, c + Vector3(0, 0.05, 5), Vector3.LEFT)
	p.set("health", 300.0)
	for i in range(600):
		var arm: Node3D = disc.get("_arms")
		var l := arm.to_local(p.global_position)
		var near := 99.0
		for k in range(2):
			var q := l.rotated(Vector3.UP, -PI * k)
			if q.z < 0.0 and q.x > 0.0 == (float(disc.get("piece").get("arm_speed_deg")) < 0.0):
				near = minf(near, absf(q.x))
		if near < 1.7:
			p.get("traversal").call("try_slide", -p.global_basis.z)
			await _ticks(45)
			dodged = float(p.get("health")) >= 299.0
			break
		await physics_frame
	_check(dodged, "knee sliding as the arm arrives dodges it")
	# ride the plank from the pink island to the far bank
	var tip: Vector3
	var rode := false
	var ducked := false
	p.set("health", 1.0e6)
	for i in range(1500):
		tip = plank.to_global(Vector3(0, 0, 11))
		if tip.z > plank.global_position.z + 10.6:
			break
		await physics_frame
	await _place(p, plank.to_global(Vector3(0, 0.05, 10)), Vector3.FORWARD)
	p.set("health", 1.0e6)
	for i in range(900):
		# duck the gate on the way past, then walk back out to the tip, like a player
		var arm_out := plank.global_basis * Vector3(0, 0, 1)
		var r := (p.global_position - plank.global_position).dot(arm_out)
		p.set("bot_move_dir", Vector3.ZERO)
		if not ducked and absf(p.global_position.z - plank.global_position.z) < 0.95:
			ducked = true
			p.set("_yaw", atan2(arm_out.x, arm_out.z))
			await physics_frame
			p.get("traversal").call("try_slide", -arm_out)
		elif ducked and r < 10.0 and absf(p.global_position.z - plank.global_position.z) > 2.5:
			var aside := plank.global_position + arm_out * r - p.global_position
			p.set("bot_move_dir", (arm_out + Vector3(aside.x, 0, aside.z)).normalized())
		await physics_frame
		if p.global_position.z < plank.global_position.z - 9.0:
			rode = true
			break
		if p.global_position.y < -1.0:
			break
	_check(rode, "the plank carries you from one bank to the other (ended at %s)" % p.global_position.round())
	p.set("bot_move_dir", Vector3.ZERO)
	for i in range(400):  # wait for the tip to line up, then step off
		var lined := plank.global_basis.z.z < -0.985
		p.set("bot_move_dir", Vector3.FORWARD if lined or p.global_position.z < -65.0 else Vector3.ZERO)
		if p.global_position.z < -69.0:
			break
		await physics_frame
	p.set("bot_move_dir", Vector3.ZERO)
	_check(rode and float(p.get("health")) >= 1.0e6 - 1.0, "   without touching the gate")
	_check(p.global_position.z < -68.5 and p.global_position.y > -0.5, "   and you can step off onto the far bank (%s)" % p.global_position.round())
	var back: Vector3 = p.get("checkpoint")
	await _place(p, Vector3(12, 0.5, -30), Vector3.FORWARD)
	await _ticks(120)
	_check(p.global_position.distance_to(back) < 3.0, "falling in the water puts you back at the checkpoint")

	print("FOUR PLAYERS")
	await _load(LV + "10_magnet_shaft.tscn")
	p = _main.get("local_player")
	var all: Array = [p]
	for id in range(2, 5):
		all.append(_main.call("spawn_player", id, _main.get("level").get("player_spawn"), false))
	await _ticks(10)
	var apart := INF
	for i in range(4):
		for j in range(i):
			apart = minf(apart, all[i].global_position.distance_to(all[j].global_position))
	_check(apart > 1.0, "four players start apart (closest pair %.1f m)" % apart)
	p.global_position = _main.get("director").call("current_trigger_position")
	await _ticks(10)
	_main.get("director").set_physics_process(false)
	for q: Node in all:
		q.set("god_mode", true)
	apart = INF
	for i in range(4):
		for j in range(i):
			apart = minf(apart, (all[i].get("checkpoint") as Vector3).distance_to(all[j].get("checkpoint")))
	_check(apart > 1.0, "and come back to separate spots (%.1f m)" % apart)
	var gap: Node3D = _find("KitRope")[0]
	for k in range(2):
		await _place(all[k], gap.to_global(Vector3(-0.9 - 0.2 * k, 0.05, 0.4)), -gap.global_basis.z)
	p.get("traversal").call("_try_swing")
	all[1].get("traversal").call("_try_swing")
	print("   modes %s %s, at %s / %s, held %s" % [p.get("traversal").get("mode"), all[1].get("traversal").get("mode"), gap.to_local(p.global_position), gap.to_local(all[1].global_position), (_main.get("level").get("ropes") as Array).map(func(r: Node) -> bool: return r.call("is_held"))])
	_check(int(p.get("traversal").get("mode")) == 2 and int(all[1].get("traversal").get("mode")) != 2, "one player per rope")
	all[1].get("traversal").call("force_exit")
	for g: Node3D in _find("KitRope"):
		p.get("traversal").call("force_exit")
		await _ticks(30)
		await _swing(g, true)

	print("OLD LEVELS: DOORS FITTED TO SPAWN POINTS")
	for id: String in ["original", "ring", "plaza", "collider"]:
		await _load(id)
		var fitted := 0
		var total := 0
		var missing: Array = []
		for sec: Dictionary in _main.get("level").get("sections"):
			var ds: Array = sec.get("spawn_doors", [])
			for i in range(ds.size()):
				total += 1
				if ds[i] != null:
					fitted += 1
				else:
					missing.append(sec["spawns"][i])
		var hatches := 0
		for d in _find("SpawnDoor"):
			hatches += 1 if d.get("is_hatch") else 0
		_check(total > 0 and fitted == total, "%s: %d of %d spawn points have a door (%d ceiling hatches) %s" % [id, fitted, total, hatches, missing])
	print("KIT MOVES: %s" % ("PASS" if _fails == 0 else "FAIL (%d)" % _fails))
	quit(0 if _fails == 0 else 1)
