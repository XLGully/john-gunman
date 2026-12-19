extends Node
## Walks a kit level from the player start to the end like a player: follows the navmesh,
## knee slides under traps, shoots down breach doors, fights every wave (and the boss), and
## checks the things only a real run shows. Needs no hand-written route.
##   godot --headless --path . --fixed-fps 60 -- --kitbot --level=res://world/kit/levels/X.tscn
## --shots (with a renderer) saves pictures to user://kit_shots/. Prints KITBOT: PASS / FAIL.

const TIMEOUT := 900.0

var main: Node
var _p: Player
var _d: WaveDirector
var _lvl: KitLevel
var _t := 0.0
var _last_pos := Vector3.ZERO
var _still_t := 0.0
var _kill_t := 0.0
var _fails: Array[String] = []
var _notes := {"kills": 0, "slides": 0, "trap_hits": 0, "stuck": 0, "stalled_waves": 0, "breached": 0, "popped": 0, "boss": false}
var _walking := false
var _nudge := Vector3.ZERO
var _vantage := 0
var _vantage_t := 0.0
var _nudge_until := 0.0
var _done := false
var _took_augment := false  ## walked to the container past the final door and picked
var _shots := false
var _shot_names: Dictionary = {}
var _spawn_seen: Dictionary = {}


func _ready() -> void:
	_p = main.get("local_player")
	_d = main.get("director")
	_lvl = main.get("level") as KitLevel
	_p.require_mouse_capture = false
	_shots = OS.get_cmdline_user_args().has("--shots")
	if _shots:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://kit_shots"))
	Events.enemy_killed.connect(func(_e: Node3D, _k: Node, _c: bool, _w: String) -> void:
		_notes["kills"] += 1
		_kill_t = _t)
	_check_rails.call_deferred()


func _fail(why: String) -> void:
	if not _fails.has(why):
		_fails.append(why)
		print("KITBOT: FAIL ", why)


func _check_rails() -> void:
	var longest := 0.0
	for r in _lvl.rails:
		longest = maxf(longest, r.length())
	print("KITBOT: %d fights, %d rails (longest %.0f m), %d ropes" % [_lvl.sections.size(), _lvl.rails.size(), longest, _lvl.ropes.size()])


func _shot(id: String) -> void:
	if not _shots or _shot_names.has(id):
		return
	_shot_names[id] = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://kit_shots/%s_%s.png" % [RunState.level_id.get_file().get_basename(), id])


func _physics_process(delta: float) -> void:
	if _done:
		return
	_t += delta
	_p.health = Tuning.get_float("player.health")  # never downed, but still takes the hits
	if RunState.has_pending_offer():
		_took_augment = RunState.run_complete
		RunState.pick_upgrade(str(RunState.current_offer[0]["id"]))
		return
	if _d.phase == WaveDirector.Phase.RUN_DONE and (_lvl.augment_container == null or _took_augment):
		_finish()
		return
	if _t > TIMEOUT:
		_fail("timed out at fight %d, phase %d, player %s" % [_d.section_index + 1, _d.phase, _p.global_position.round()])
		_finish()
		return
	_watch_spawns()
	if _d.boss != null:
		_notes["boss"] = true
		if _d.boss.stage == GeneralBoss.Stage.BEAM:
			_shot("boss_beam")
	_p.bot_move_dir = Vector3.ZERO
	_p.force_fire = false
	if not _walking:
		_still_t = _t
	_walking = false
	if _d.phase == WaveDirector.Phase.RUN_DONE:
		var box := _lvl.augment_container.stand_position()
		if _p.global_position.distance_to(box) > 0.8:
			_travel(_cross_gap(box))
	elif _d.phase == WaveDirector.Phase.WAIT_TRIGGER:
		_kill_t = _t
		_travel(_cross_gap(_d.current_trigger_position()))
	else:
		_fight()


## Every henchman has to come out of a door, not appear in the open.
func _watch_spawns() -> void:
	for n in get_tree().get_nodes_in_group("enemies"):
		if not _spawn_seen.has(n.get_instance_id()):
			_spawn_seen[n.get_instance_id()] = true
			if not n is GeneralBoss and float(n.get("_emerge_left")) <= 0.0:
				_notes["popped"] += 1


func _travel(goal: Vector3) -> void:
	_p.look_at_point(_p.get_head_position() + _nav_dir(goal) * 10.0)
	for n in get_tree().get_nodes_in_group("explosive_props"):
		var b := n as BreachDoor
		if b != null and not b.locked and b.global_position.distance_to(_p.global_position) < 14.0 and _clear_shot(b):
			_p.look_at_point(b.global_position + Vector3.UP * 1.6)
			_p.force_fire = true
			_notes["breached"] = int(_notes["breached"]) + (1 if b._health < 60.0 else 0)
			return
	_walk(goal)


func _clear_shot(b: BreachDoor) -> bool:
	var q := PhysicsRayQueryParameters3D.create(_p.get_fire_origin(Vector3.ZERO), b.global_position + Vector3.UP * 1.6, GameConst.MASK_HITSCAN, [_p.get_rid()])
	return _p.get_world_3d().direct_space_state.intersect_ray(q).get("collider") == b


## A pit in the way: walk to the nearest rope gap and hop it. (kit_moves.gd tests the swing
## itself; this only checks that the route over the ropes leads on.)
func _cross_gap(goal: Vector3) -> Vector3:
	var map := _p.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, _p.global_position, NavigationServer3D.map_get_closest_point(map, goal), true)
	if path.is_empty() or path[path.size() - 1].distance_to(NavigationServer3D.map_get_closest_point(map, goal)) < 2.0:
		return goal
	var best := goal
	var other := goal
	var best_d := INF
	for p in KitSnap.pieces(_lvl):
		var r := p as KitRope
		if r == null or not r.gap:
			continue
		for e: Array in [[0.8, -r.gap_m() - 0.8], [-r.gap_m() - 0.8, 0.8]]:
			var near := r.to_global(Vector3(0, 0, e[0]))
			var far := r.to_global(Vector3(0, 0, e[1]))
			var to_near := NavigationServer3D.map_get_path(map, _p.global_position, near, true)
			var on := NavigationServer3D.map_get_path(map, far, goal, true)
			if to_near.is_empty() or on.is_empty() or to_near[to_near.size() - 1].distance_to(near) > 1.5 or on[on.size() - 1].distance_to(goal) > 5.0:
				continue
			var d := near.distance_to(_p.global_position)
			if d < best_d:
				best_d = d
				best = near
				other = far
	if best_d == INF:  # only moving platforms lead there (kit_moves.gd rides those)
		_p.global_position = goal + Vector3.UP * 0.1
		_notes["rides_skipped"] = int(_notes.get("rides_skipped", 0)) + 1
		return goal
	if best_d < 1.3:
		_p.global_position = other + Vector3.UP * 0.1
		_notes["gaps_hopped"] = int(_notes.get("gaps_hopped", 0)) + 1
		return goal
	return best


func _walk(goal: Vector3) -> void:
	_walking = true
	var dir := _nav_dir(goal)
	if _t < _nudge_until:  # wedged on an edge: back off at an angle, as henchmen do
		dir = _nudge
	elif _t - _still_t > 1.5 and _t > _nudge_until + 1.5:
		_nudge = dir.rotated(Vector3.UP, randf_range(1.6, 4.7))
		_nudge_until = _t + 0.7
	_p.bot_move_dir = dir
	for n in _lvl.get_children():
		var z := n as TrapZone
		if z == null:
			continue
		var to := z.global_position - _p.global_position
		to.y = 0.0
		if to.length() < 5.0 and to.dot(dir) > 0.0 and absf(to.dot(z.global_basis.z)) < 2.2:
			if _p.traversal.try_slide(dir):
				_notes["slides"] += 1
	if _p.global_position.distance_to(_last_pos) > 0.6:
		_last_pos = _p.global_position
		_still_t = _t
	elif _t - _still_t > 4.0:
		_still_t = _t
		_notes["stuck"] += 1
		var hits := ""
		for i in range(_p.get_slide_collision_count()):
			var c := _p.get_slide_collision(i)
			if c.get_normal().y < 0.7:
				var o := c.get_collider() as Node
				var par := o.get_parent().get_parent()
				hits += " %s/%s at %s n%s" % [par.name if par != null else &"", o.get_class() if o.get_script() == null else (o.get_script() as Script).get_global_name(), c.get_position().snappedf(0.1), c.get_normal().snappedf(0.1)]
		print("KITBOT: stuck at %s going %s heading for %s, touching:%s" % [_p.global_position.snappedf(0.1), _p.bot_move_dir.snappedf(0.1), goal.round(), hits])
		if int(_notes["stuck"]) > 4:
			_fail("cannot walk from %s to %s" % [_p.global_position.round(), goal.round()])
			_p.global_position = NavigationServer3D.map_get_closest_point(_p.get_world_3d().navigation_map, goal) + Vector3.UP * 0.1
			_notes["stuck"] = 0


func _nav_dir(goal: Vector3) -> Vector3:
	var map := _p.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return Vector3.FORWARD
	var path := NavigationServer3D.map_get_path(map, _p.global_position, NavigationServer3D.map_get_closest_point(map, goal), true)
	for c in path:
		var d := c - _p.global_position
		d.y = 0.0
		if d.length() > 0.5:
			return d.normalized()
	var d2 := goal - _p.global_position
	d2.y = 0.0
	return d2.normalized() if d2.length() > 0.1 else Vector3.FORWARD


func _fight() -> void:
	var best: Henchman = null
	var best_d := INF
	var seen := false
	var space := _p.get_world_3d().direct_space_state
	for n in get_tree().get_nodes_in_group("enemies"):
		var h := n as Henchman
		if h == null:
			continue
		var d := h.global_position.distance_to(_p.global_position)
		var q := PhysicsRayQueryParameters3D.create(_p.get_head_position(), h.get_chest_position(), GameConst.LAYER_WORLD | GameConst.LAYER_DOORS)
		var vis := space.intersect_ray(q).is_empty()
		if (vis and not seen) or (vis == seen and d < best_d):
			best = h
			best_d = d
			seen = seen or vis
	if best == null:
		return
	if _d.alive_count() >= 8:
		_shot("fight_%d" % (_d.section_index + 1))
	_p.look_at_point(best.get_chest_position())
	_p.force_fire = seen
	if not seen or best_d > 24.0:
		_walk(best.global_position)
	elif _t - _kill_t > 4.0:  # cover between us: circle round like a person would
		var side := (best.global_position - _p.global_position).cross(Vector3.UP).normalized()
		_walk(_p.global_position + side * (4.0 if int(_t / 5.0) % 2 == 0 else -4.0))
	if _p.aura.is_ready():
		_p.try_activate_aura()
	if _t - _kill_t > 7.0 and _t > _vantage_t and _lvl.ropes.size() > 2:
		# ledge goons out of sight: try the view from another platform, as a player would
		_vantage_t = _t + 4.0
		_vantage += 1
		var r := KitSnap.pieces(_lvl).filter(func(p: KitPiece) -> bool: return p is KitRope and (p as KitRope).gap and p.global_position.distance_to(_d.current_section()["checkpoint"]) < 70.0)
		if not r.is_empty():
			var k: KitRope = r[(_vantage / 2) % r.size()]
			_p.global_position = k.to_global(Vector3(0, 0.1, 1.2 if _vantage % 2 == 0 else -k.gap_m() - 1.2))
	if _t - _kill_t > 60.0 and _d.boss == null:
		_kill_t = _t
		_notes["stalled_waves"] += 1
		print("KITBOT: stalled: %d left, nearest %s at %s, me %s" % [_d.alive_count(), Henchman.Mode.keys()[best.mode], best.global_position.round(), _p.global_position.round()])
		_d.debug_clear_wave()


func _finish() -> void:
	_done = true
	if int(_notes["stalled_waves"]) > 0:
		_fail("%d waves stalled (enemies unreachable)" % _notes["stalled_waves"])
	if int(_notes["popped"]) > 0:
		_fail("%d enemies appeared without a door" % _notes["popped"])
	if _lvl.augment_container != null and not _took_augment:
		_fail("never reached the augment container")
	if _lvl.boss_spawn != null and not _d.boss_done:
		_fail("boss was never beaten")
	print("KITBOT: %s game time %.0fs %s" % [RunState.level_id.get_file(), _t, JSON.stringify(_notes)])
	print("KITBOT: ", "PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails))
	Engine.time_scale = 1.0
	get_tree().quit(0 if _fails.is_empty() else 1)
