extends Node
## Headless autopilot: plays the whole run unattended so a headless launch exercises
## every runtime path - level build + navmesh bake, wave triggers, spawning, henchman
## navigation and shooting, M60 hitscan, deaths (dance + ragdoll), barrels and chains,
## combo, style actions (handshake with the dummy, cigar, one-liner, don't-look), aura
## activation / extension / shockwave, grenade launcher pickup + fire, camera toggle,
## downed + solo revive, upgrade picks, doors, the finale reveal.
##
##   godot --headless --path . --fixed-fps 60 -- --autopilot
## Add "--shots" (and run WITH a renderer, not --headless) to save milestone screenshots
## to user://autopilot_shots/.
##
## Prints "AUTOPILOT: PASS" (exit 0) or "AUTOPILOT: FAIL" (exit 1) with the failed checks.

const TIMEOUT_GAME_S := 700.0
const STALL_CLEAR_S := 25.0

var main: Node = null

var _player: Player
var _director: WaveDirector
var _t := 0.0
var _phase := "handshake"
var _phase_t := 0.0
var _last_kill_t := 0.0
var _next_cigar := 6.0
var _done := false
var _gl_started := false
var _gl_t := 0.0
var _downed_tested := false
var _shots := false
var _shots_taken: Dictionary = {}
var _section_t := 0.0
var _last_target_visible := true
var _stats := {
	"kills": 0, "kills_by_cause": {}, "aura_activations": 0, "aura_ends": 0, "medals": [],
	"styles": {}, "upgrades": [], "sections_cleared": 0, "waves_cleared": 0, "explosions": 0,
	"downs": 0, "revives": 0, "best_chain": 0, "stall_clears": 0, "grenades_fired": 0, "reloads": {}, "peak_mass": 1.0, "mass_by_section": [],
	"camera_toggles": 0, "max_aura_duration": 0.0, "styles_in_window": 0, "best_mult": 1.0,
}


func _ready() -> void:
	_player = main.get("local_player") as Player
	_director = main.get("director") as WaveDirector
	_player.require_mouse_capture = false
	_player.god_mode = true
	Events.enemy_killed.connect(_on_kill)
	Events.aura_activated.connect(func(_p: Node, _s: bool) -> void: _stats["aura_activations"] += 1)
	Events.aura_ended.connect(func(_p: Node) -> void: _stats["aura_ends"] += 1)
	Events.medal_earned.connect(func(_p: Node, m: String, _b: bool) -> void: (_stats["medals"] as Array).append(m))
	Events.style_action.connect(_on_style)
	Events.upgrade_picked.connect(func(id: String) -> void: (_stats["upgrades"] as Array).append(id))
	Events.section_cleared.connect(func(_i: int) -> void: _stats["sections_cleared"] += 1)
	Events.wave_cleared.connect(func(_s: int, _w: int) -> void: _stats["waves_cleared"] += 1)
	Events.reload_beat.connect(func(_p: Node, b: String) -> void: _stats["reloads"][b] = int(_stats["reloads"].get(b, 0)) + 1)
	Events.section_cleared.connect(func(_i: int) -> void: (_stats["mass_by_section"] as Array).append(roundi(_player.juice.mass)))
	Events.explosion.connect(func(_pos: Vector3, _r: float, _i: Node) -> void: _stats["explosions"] += 1)
	Events.player_downed.connect(func(_p: Node) -> void: _stats["downs"] += 1)
	Events.player_revived.connect(func(_p: Node) -> void: _stats["revives"] += 1)
	_shots = OS.get_cmdline_user_args().has("--shots")
	if _shots:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://autopilot_shots"))
	print("AUTOPILOT: start")


## Saves one screenshot per milestone name (only with --shots and a real renderer).
func _shot(milestone: String) -> void:
	if not _shots or _shots_taken.has(milestone):
		return
	_shots_taken[milestone] = true
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("user://autopilot_shots/%s.png" % milestone)
	img.save_png(path)
	print("AUTOPILOT: screenshot ", path)


func _on_kill(_e: Node3D, killer: Node, _captain: bool, cause: String) -> void:
	_stats["kills"] += 1
	var by: Dictionary = _stats["kills_by_cause"]
	by[cause] = int(by.get(cause, 0)) + 1
	if killer == _player:
		_last_kill_t = _t
		_stats["best_chain"] = maxi(int(_stats["best_chain"]), _player.combo.kills)
		_stats["best_mult"] = maxf(float(_stats["best_mult"]), _player.combo.mult())


func _on_style(_p: Node, action: String, _gain: float, in_window: bool) -> void:
	var s: Dictionary = _stats["styles"]
	s[action] = int(s.get(action, 0)) + 1
	if in_window:
		_stats["styles_in_window"] += 1


func _physics_process(delta: float) -> void:
	if _done:
		return
	_t += delta
	_phase_t += delta
	_stats["peak_mass"] = maxf(float(_stats["peak_mass"]), _player.juice.mass)
	if _player.aura.is_active():
		_stats["max_aura_duration"] = maxf(float(_stats["max_aura_duration"]), _player.aura.total_duration)
	if RunState.has_pending_offer():
		_player.force_fire = false
		if _shots and not _shots_taken.has("upgrade_cards_%d" % _director.section_index):
			_shot("upgrade_cards_%d" % _director.section_index)
			return
		var card: Dictionary = RunState.current_offer[0]
		RunState.pick_upgrade(str(card["id"]))
		return
	if RunState.run_complete:
		if _shots and _phase_t < 4.0:
			if _phase != "reveal":
				_set_phase("reveal")
				_player.global_position = Vector3(0, 0.1, -150)
				_player.look_at_point(Vector3(0, 4, -172))
				_player.force_fire = false
			elif _phase_t > 3.5:
				_shot("finale_reveal")
			return
		_player.force_fire = false
		_player.bot_move_dir = Vector3.ZERO
		if _phase != "augment":
			_set_phase("augment")
		var box := _level_container()
		if _phase_t > 60.0:
			print("AUTOPILOT: never reached the container at %s, stuck at %s" % [box.global_position.round(), _player.global_position.snappedf(0.1)])
		if box == null or (_stats["upgrades"] as Array).size() > 2 or _phase_t > 60.0:
			_finish()
		elif _phase_t > 3.5 and _player.global_position.distance_to(box.stand_position()) > 0.8:
			_player.bot_move_dir = _nav_step_toward(box.stand_position())
			if fmod(_phase_t, 3.0) < 0.5 and _player.get_real_velocity().length() < 1.0:  # wedged on an edge
				_player.bot_move_dir = _player.bot_move_dir.rotated(Vector3.UP, 1.9)
		return
	if _shots and _director.boss != null:  # Collider finale: the General's mutation beats
		var bst := int(_director.boss.stage)
		for pair: Array in [[2, "boss_beam"], [3, "boss_rip"], [4, "boss_roar"], [5, "boss_fight"]]:
			if bst == pair[0] and not _shots_taken.has(pair[1]):
				_shot(pair[1])
	if _director.boss != null and int(_t / 20.0) != int((_t - delta) / 20.0):
		var bb := _director.boss
		var sp := get_viewport().get_world_3d().direct_space_state
		var q0 := PhysicsRayQueryParameters3D.create(_player.get_fire_origin(Vector3.ZERO), bb.get_chest_position(), GameConst.MASK_HITSCAN, [_player.get_rid()])
		var hit := sp.intersect_ray(q0)
		print("AUTOPILOT: boss t=%.0f stage %d hp %.0f at %s; player %s; shot blocked by %s" % [_t, bb.stage, bb.health, bb.global_position.round(),
			_player.global_position.round(), str(hit.get("position", "-")) if hit.get("collider") != bb else "nothing"])
	if _t > TIMEOUT_GAME_S:
		print("AUTOPILOT: timeout")
		print("AUTOPILOT:   phase %s; director phase %d; player at %s aim %s downed %s" % [_phase, _director.phase,
			_player.global_position, _player.get_aim_point(), _player.downed])
		if _director.boss != null:
			var b := _director.boss
			print("AUTOPILOT:   boss at %s stage %d health %.0f move %s" % [b.global_position, b.stage, b.health, b.get("_move")])
		_finish()
		return

	match _phase:
		"handshake":
			# dummy ally stands within reach of the spawn point
			if _phase_t > 0.3:
				_shot("01_spawn_third_person")
			if _phase_t > 0.5:
				_player.style.do_handshake()
				_set_phase("dont_look")
		"dont_look":
			# stand past the barrel cluster facing away, set it off, keep walking-cool
			if _phase_t < 0.1:
				_player.global_position = Vector3(0, 0.1, -25.0)
				_player.look_at_point(Vector3(0, 1.5, -45))
			elif _phase_t < 0.2:
				for n in get_tree().get_nodes_in_group("explosive_props"):
					var prop := n as ExplosiveProp
					if prop != null and prop.global_position.distance_to(Vector3(-3, 0, -20.6)) < 1.5:
						prop.take_hit(1000.0, _player, prop.global_position, GameConst.HIT_BULLET)
						break
			elif _phase_t > 2.5:
				_player.toggle_camera()
				_stats["camera_toggles"] += 1
				_set_phase("fight")
		"fight":
			_fight(delta)


func _level_container() -> AugmentContainer:
	return (main.get("level") as LevelBuilder).augment_container


func _set_phase(p: String) -> void:
	_phase = p
	_phase_t = 0.0


func _fight(delta: float) -> void:
	if _director.phase == WaveDirector.Phase.WAIT_TRIGGER:
		_player.force_fire = false
		if _director.section_index == 1 and not _player.has_grenade_launcher and not _gl_started:
			_player.global_position = Vector3(-11, 0.1, -64)  # the pickup sits inside the trigger
		else:
			var tp := _director.current_trigger_position()
			_player.global_position = Vector3(tp.x, 0.1, tp.z)
		_last_kill_t = _t
		return

	# one downed / revive cycle in section 2
	if _director.section_index == 1 and not _downed_tested and _phase_t > 1.0:
		_downed_tested = true
		_player.god_mode = false
		_player.take_damage(10000.0, null)
		_player.god_mode = true

	# second camera toggle mid-run (back to third person)
	if _director.section_index == 2 and int(_stats["camera_toggles"]) == 1:
		_player.toggle_camera()
		_stats["camera_toggles"] += 1

	_section_t += delta
	if RunState.wave_active:
		var alive := _director.alive_count()
		if alive >= 6:
			_shot("fight_section_%d" % (_director.section_index + 1))
	if _player.aura.is_active() and _player.aura.state == Aura.State.ACTIVE:
		_shot("pure_aura")
	if _player.current_weapon == "gl":
		_shot("grenade_launcher")
	if _player.first_person and RunState.wave_active:
		_shot("first_person_fight")
	var target := _pick_target()
	# Walk (with collision, along the navmesh) toward a stand-off point short of enemies
	# we cannot see or that are beyond their shooting range - e.g. henchmen holding the
	# far catwalks - like a player would. Never in section 2 (ledges over the void).
	_player.bot_move_dir = Vector3.ZERO
	if target != null and RunState.wave_active and not _player.downed and _director.section_index != 1:
		var flat := target.global_position - _player.global_position
		flat.y = 0.0
		if not _last_target_visible or flat.length() > Tuning.get_float("henchman.shoot_range_m") * 0.6:
			_player.bot_move_dir = _nav_step_toward(target.global_position - flat.normalized() * 15.0)
	# shooting but hitting nothing: cover is in the way of the crosshair, so step round it
	if target != null and RunState.wave_active and not _player.downed and _director.section_index != 1 and _t - _last_kill_t > 5.0:
		var along := target.global_position - _player.global_position
		along.y = 0.0
		_player.bot_move_dir = along.normalized().rotated(Vector3.UP, (1.2 if int(_t / 2.5) % 2 == 0 else -1.2))
	if target != null:
		_player.look_at_point(target.get_chest_position())
		_player.force_fire = true
	else:
		_player.force_fire = false

	# grenade launcher: swap in for a while once we have it, then back to the M60
	if _player.has_grenade_launcher and not _gl_started and target != null:
		_gl_started = true
		_player.swap_weapon()
	if _gl_started and _player.current_weapon == "gl":
		_gl_t += delta
		_stats["grenades_fired"] = maxi(int(_stats["grenades_fired"]), Tuning.get_int("grenade_launcher.drum") * (1 + Tuning.get_int("grenade_launcher.reloads")) \
			- _player.grenade_launcher.in_drum - _player.grenade_launcher.reserve)
		if _gl_t > 6.0:
			_player.swap_weapon()

	if _player.aura.is_ready():
		_player.try_activate_aura()
	# hit the on-screen timing window now and then
	var gl_busy := _player.current_weapon == "gl"
	if _player.combo.window_kind() == Combo.WINDOW_MEDAL and randf() < 0.03 and not gl_busy:
		_player.style.do_cigar()
	# work the belt: mostly in the zone, sometimes a fumble
	var gun := _player.m60
	if gun.reloading and not gun.reload_tried and gun.reload_progress() >= gun.zone_at - 0.02 and randf() < 0.3:
		gun.press_reload()
	# smoke break in the lull between waves keeps the streak alive (intended use)
	if _t > _next_cigar and target == null and not gl_busy and _player.combo.is_active():
		_next_cigar = _t + 9.0
		_player.style.do_cigar()

	if _t - _last_kill_t > STALL_CLEAR_S and RunState.wave_active:
		print("AUTOPILOT: no kills for %.0fs at section %d wave %d (%d left) - clearing" % [
			STALL_CLEAR_S, _director.section_index + 1, _director.wave_index + 1, _director.remaining_in_wave()])
		_stats["stall_clears"] += 1
		var where := {}
		for n in get_tree().get_nodes_in_group("enemies"):
			var h := n as Henchman
			var key := "(%d,%d,%d) %s" % [roundi(h.global_position.x), roundi(h.global_position.y), roundi(h.global_position.z), Henchman.Mode.keys()[h.mode]]
			where[key] = int(where.get(key, 0)) + 1
		print("AUTOPILOT:   player at %s aim %s; enemies: %s" % [_player.global_position.round(), _player.get_aim_point().round(), str(where)])
		_director.debug_clear_wave()
		_last_kill_t = _t


# Direction of the next navmesh corner toward `goal` (projected onto the navmesh).
func _nav_step_toward(goal: Vector3) -> Vector3:
	var map := _player.get_world_3d().navigation_map
	var to := NavigationServer3D.map_get_closest_point(map, goal)
	var path := NavigationServer3D.map_get_path(map, _player.global_position, to, true)
	for corner in path:
		var d := corner - _player.global_position
		d.y = 0.0
		if d.length() > 0.4:
			return d.normalized()
	return Vector3.ZERO


# Prefer the nearest enemy we can see; otherwise the nearest one at all.
func _pick_target() -> Henchman:
	var space := _player.get_world_3d().direct_space_state
	var head := _player.get_head_position()
	var best_vis: Henchman = null
	var best_vis_d := INF
	var best_any: Henchman = null
	var best_any_d := INF
	for n in get_tree().get_nodes_in_group("enemies"):
		var h := n as Henchman
		if h == null:
			continue
		var d := head.distance_to(h.get_chest_position())
		if d < best_any_d:
			best_any_d = d
			best_any = h
		if d < best_vis_d:
			var q := PhysicsRayQueryParameters3D.create(head, h.get_chest_position(), GameConst.LAYER_WORLD | GameConst.LAYER_DOORS)
			if space.intersect_ray(q).is_empty():
				best_vis_d = d
				best_vis = h
	_last_target_visible = best_vis != null
	return best_vis if best_vis != null else best_any


func _finish() -> void:
	_done = true
	_player.force_fire = false
	var styles: Dictionary = _stats["styles"]
	var checks := {
		"run completed (3 sections)": RunState.run_complete and int(_stats["sections_cleared"]) == 3,
		"9 waves cleared": int(_stats["waves_cleared"]) == 9,
		"3 upgrades picked (2 section breaks, 1 from the container)": (_stats["upgrades"] as Array).size() == 3,
		"kills > 200": int(_stats["kills"]) > 200,
		"aura activated": int(_stats["aura_activations"]) >= 1,
		"aura ended with shockwave": int(_stats["aura_ends"]) >= 1,
		"aura duration never above cap": float(_stats["max_aura_duration"]) <= _player.aura.duration_cap() + 0.001,
		"handshake (dummy)": styles.has("handshake"),
		"don't-look": styles.has("dont_look"),
		"cigar": styles.has("cigar"),
		"explosions happened": int(_stats["explosions"]) > 0,
		"grenades fired": int(_stats["grenades_fired"]) > 0,
		"downed + revived": int(_stats["downs"]) >= 1 and int(_stats["revives"]) >= 1,
		"medal earned": (_stats["medals"] as Array).size() > 0,
		"style landed inside a timing window": int(_stats["styles_in_window"]) > 0,
		"swapped belts": (_stats["reloads"] as Dictionary).has("start"),
		"camera toggled both ways": int(_stats["camera_toggles"]) >= 2,
		"no stalled waves (enemies always reach / get reached)": int(_stats["stall_clears"]) == 0,
	}
	print("AUTOPILOT: game time %.1fs, frames %d" % [_t, Engine.get_physics_frames()])
	print("AUTOPILOT: stats ", JSON.stringify(_stats))
	var failed: Array[String] = []
	for k: String in checks.keys():
		var ok: bool = checks[k]
		print("  %s  %s" % ["ok  " if ok else "FAIL", k])
		if not ok:
			failed.append(k)
	if int(_stats["stall_clears"]) > 0:
		print("AUTOPILOT: note - %d stalled wave(s) had to be force-cleared" % int(_stats["stall_clears"]))
	print("AUTOPILOT: %s" % ("PASS" if failed.is_empty() else "FAIL " + ", ".join(failed)))
	Engine.time_scale = 1.0
	# Note: under --headless (dummy audio driver) Godot 4.3 reports sounds still playing at
	# quit as "ObjectDB instances leaked at exit". Engine shutdown artefact; see README.
	get_tree().quit(0 if failed.is_empty() else 1)
