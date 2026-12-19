extends SceneTree
## Steroid crates and the end-of-level augment container, in every level:
##   godot --headless --path . --fixed-fps 60 -s res://tests/crates_test.gd [-- --only=ring,07] [-- --shots=DIR]
## Crates stand on the floor, clear of walls, and dose each player once. The container is shut
## in until the level is won; then a player walks in through the door and gets his cards.

var _fails: Array[String] = []
var _shots := ""
var _id := ""
var RS: Node


func _initialize() -> void:
	_run()


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails.append("%s: %s" % [_id, what])


func _steps(n: int) -> void:
	for i in range(n):
		await physics_frame


func _run() -> void:
	await process_frame
	RS = root.get_node("RunState")
	var only := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
		elif a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(_shots)
	var ids: Array[String] = ["original", "ring", "plaza", "collider"]
	for e: Dictionary in load("res://world/kit/kit_level.gd").find_levels():
		ids.append(e["id"])
	for id in ids:
		var short := id.get_file().get_basename()
		var want := only == ""
		for o: String in only.split(",", false):
			want = want or short.begins_with(o)
		if want:
			_id = short
			await _level(id)
	print("CRATES TEST: %s" % ("PASS" if _fails.is_empty() else "FAIL\n  " + "\n  ".join(_fails)))
	quit(0 if _fails.is_empty() else 1)


func _level(id: String) -> void:
	print("[%s]" % _id)
	RS.start_fresh()
	RS.level_id = id
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await _steps(12)
	var p = m.local_player
	p.god_mode = true
	p.input_enabled = false
	p.require_mouse_capture = false
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var map: RID = p.get_world_3d().navigation_map
	var home: Vector3 = p.global_position

	var friend = m.spawn_player(2, home, false)
	friend.god_mode = true
	var crates := get_nodes_in_group("steroid_crates")
	check(crates.size() >= 2, "%d steroid crates" % crates.size())
	for c: Node3D in crates:
		if _shots != "" and c == crates[0]:
			await _shot("crate_shut", c.to_global(Vector3(1.0, 1.7, 3.2)), c.to_global(Vector3(0, 0.4, 0)))
		var at := c.global_position
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.5, 1))
		var q := PhysicsShapeQueryParameters3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.9, 1.2, 0.6)
		q.shape = bs
		q.transform = c.global_transform * Transform3D(Basis(), Vector3(0, 0.72, 0))
		q.collision_mask = 1 | 16 | 64
		var hits := space.intersect_shape(q)
		check(not down.is_empty() and absf((down["position"] as Vector3).y - at.y) < 0.05 and hits.is_empty(),
			"crate at %s stands on the floor, clear of walls%s" % [at.snappedf(0.1), "" if hits.is_empty() else " (touches %s)" % (hits[0]["collider"] as Node3D).global_position])
		var near := NavigationServer3D.map_get_closest_point(map, at)
		if near.distance_to(at) > 1.5:
			print("        note: crate at %s is off the enemies' walkable area" % at.snappedf(0.1))
		for who in [p, friend]:
			var m0: float = who.juice.mass
			who.global_position = at + c.global_basis.z * 0.6 + Vector3.UP * 0.1
			await _steps(4)
			who.global_position = home
			await _steps(3)
			var m1: float = who.juice.mass
			who.global_position = at + c.global_basis.z * 0.6 + Vector3.UP * 0.1
			await _steps(4)
			if who.juice.mass != m1 or m1 - m0 < 7.9 and m1 < 100.0:
				check(false, "player %d gets one dose: %.1f, %.1f, %.1f" % [who.peer_id, m0, m1, who.juice.mass])
			who.global_position = home
			await _steps(2)
			if _shots != "" and who == p and c == crates[0]:
				await _shot("crate", at + c.global_basis.z * 2.6 + c.global_basis.x * 0.9 + Vector3.UP * 1.5, at + Vector3.UP * 0.3)
	if _shots != "" and crates.size() > 1:
		var c: Node3D = crates[1]
		await _shot("crate2", c.global_position + c.global_basis.z * 3.4 + c.global_basis.x * 1.2 + Vector3.UP * 1.7, c.global_position + Vector3.UP * 0.4)
	friend.queue_free()

	var box = m.level.augment_container
	check(box != null, "has an augment container")
	if box != null:
		await _finale(m, p, box, space, map)
	RS.reset_run()
	m.free()
	await _steps(3)


func _finale(m: Node, p: Node, box: Node3D, space: PhysicsDirectSpaceState3D, map: RID) -> void:
	var stand: Vector3 = box.stand_position()
	var q := PhysicsShapeQueryParameters3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4.3, 2.8, 2.3)
	q.shape = bs
	q.transform = box.global_transform * Transform3D(Basis(), Vector3(0, 1.75, 0))
	q.collision_mask = 1 | 64
	var clash := ""
	for h in space.intersect_shape(q):
		if not box.is_ancestor_of(h["collider"]):
			clash = str((h["collider"] as Node3D).global_position.snappedf(0.1))
	check(clash == "", "container fits its room %s" % clash)
	# from in front of the final door to the container: shut until the level is won
	var door: Node3D = m.level.final_door
	if door == null:
		for d: Node3D in m.level.get("_blast_doors").back() + m.level.get("_breach_doors").back():
			if door == null or d.global_position.distance_to(stand) < door.global_position.distance_to(stand):
				door = d
	var front := door.to_global(Vector3(0, 0, 4))
	front.y = stand.y
	var from: Vector3 = NavigationServer3D.map_get_closest_point(map, front)
	var path := NavigationServer3D.map_get_path(map, from, stand, true)
	var blocked := false
	for i in range(1, path.size()):
		var r := PhysicsRayQueryParameters3D.create(path[i - 1] + Vector3.UP, path[i] + Vector3.UP, 64 | 16)
		blocked = blocked or not space.intersect_ray(r).is_empty()
	check(blocked, "the final door shuts it in during the level")
	p.global_position = stand
	await _steps(90)
	check(not RS.has_pending_offer(), "no cards before the level is won")
	p.global_position = from + Vector3.UP * 0.1
	await _steps(4)
	m.director.phase = 0
	m.director.section_index = m.level.sections.size() - 1
	m.level.set("_opened", m.director.section_index)
	root.get_node("Events").section_cleared.emit(m.director.section_index)
	m.director._finish_run()
	await _steps(220)
	check(not RS.has_pending_offer(), "no cards until he gets there")
	for n in get_nodes_in_group("explosive_props"):
		if n.get("locked") != null and not n.get("locked"):  # shoot-down doors
			n.take_hit(1.0e6, p, (n as Node3D).global_position, 1)
	await _steps(20)
	if _shots != "":
		await _shot("shut", box.to_global(Vector3(1.6, 2.0, 6.6)), box.to_global(Vector3(0, 1.4, 0)))
	for t in m.level.get_children():  # gates after the door need a knee slide: kit_bot.gd does those
		if t.get_script() != null and (t.get_script() as Script).get_global_name() == &"TrapZone":
			p.global_position = box.to_global(Vector3(0, 0.1, 8.0))
	var walked := 0
	while not RS.has_pending_offer() and walked < 60 * 40:
		p.bot_move_dir = Vector3.ZERO
		if p.global_position.distance_to(stand) > 0.8:
			for corner in NavigationServer3D.map_get_path(map, p.global_position, stand, true):
				var d: Vector3 = corner - p.global_position
				d.y = 0.0
				if d.length() > 0.4:
					p.bot_move_dir = d.normalized()
					break
		walked += 1
		await physics_frame
	p.bot_move_dir = Vector3.ZERO
	check(RS.has_pending_offer(), "walks in through the door and gets cards (%.0f s, ended at %s, container %s)" % [walked / 60.0, p.global_position.snappedf(0.1), box.global_position.snappedf(0.1)])
	if _shots != "":
		await _steps(50)
		m.hud.visible = false
		await _shot("open", box.to_global(Vector3(1.2, 1.8, 5.4)), box.to_global(Vector3(0, 1.4, 0)))
		m.hud.visible = true
		await _shot("cards", Vector3.ZERO, Vector3.ZERO)
	if RS.has_pending_offer():
		var card := str(RS.current_offer[0]["id"])
		RS.pick_upgrade(card)
		check(RS.carried.has(card), "the pick carries into the next level")
		await _steps(120)
		check(not RS.has_pending_offer(), "one pick only")


## cam == look: the player's own view.
func _shot(what: String, cam_at: Vector3, look: Vector3) -> void:
	var cam: Camera3D = null
	if cam_at != look:
		cam = Camera3D.new()
		cam.fov = 70
		root.add_child(cam)
		cam.look_at_from_position(cam_at, look)
		cam.current = true
	for i in range(12):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [_shots, _id, what], 0.9)
	if cam != null:
		cam.free()
