class_name WaveDirector
extends Node
## Movie-fight-scene pacing: a position trigger starts a section's first wave; each
## cleared wave is followed by a real lull (waves.lull_s) before the next. Clearing the
## last wave of a section offers 3 upgrade cards; taking one opens the next door. After the
## last section the final door opens on the augment container (world/augment_container.gd).
## Wave sizes come from tuning "sections[i].waves". Spawning respects waves.max_alive
## and waves.spawn_interval_s.

enum Phase { WAIT_TRIGGER, SPAWNING, FIGHTING, LULL, UPGRADE_PICK, BOSS, RUN_DONE }

## Original villain PA lines (one per section start, then the finale).
const PA_SECTION := [
	"PA: Attention. Intruders in Service Tunnel 3. You are NOT cleared to be here.",
	"PA: You have entered a restricted beam sector. Your clearance is under review.",
	"PA: Fine. Come down. See what you are not cleared to see.",
]
const PA_FINALE := "PA: Congratulations. You found Project [REDACTED]. Your clearance is now... posthumous."

var level: LevelBuilder
var enemy_parent: Node3D
var section_index := 0
var wave_index := 0
var phase: Phase = Phase.WAIT_TRIGGER
var total_spawned := 0

var boss: GeneralBoss
var boss_done := false

var _queue: Array[bool] = []  # true = captain
var _spawn_cd := 0.0
var _lull_t := 0.0
var _spawn_cursor := 0


func setup(lvl: LevelBuilder, parent: Node3D) -> void:
	level = lvl
	enemy_parent = parent


func _ready() -> void:
	for i in range(level.sections.size()):
		var trig := level.sections[i]["trigger"] as Area3D
		trig.body_entered.connect(_on_trigger.bind(i))
	Events.upgrade_picked.connect(_on_upgrade_picked)
	_fit_spawn_doors()


## Levels that only list spawn points get a real door (or ceiling hatch) fitted at each, so
## nobody pops into view. Needs a physics frame or two before walls can be ray-tested.
func _fit_spawn_doors() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var made: Array[SpawnDoor] = []
	for sec in level.sections:
		if sec.has("spawn_doors"):
			continue
		var doors: Array = []
		for p: Vector3 in sec["spawns"]:
			doors.append(SpawnDoor.fit(level, p, made))
		sec["spawn_doors"] = doors


func current_section() -> Dictionary:
	return level.sections[section_index]


func waves_for(idx: int) -> Array:
	if idx < level.sections.size() and level.sections[idx].get("waves") is Array:
		return level.sections[idx]["waves"]
	var all := Tuning.get_array("sections")
	if idx < all.size() and all[idx] is Dictionary:
		var w: Variant = (all[idx] as Dictionary).get("waves", [])
		if w is Array:
			return w
	return []


func alive_count() -> int:
	return get_tree().get_nodes_in_group("enemies").size()


func remaining_in_wave() -> int:
	return alive_count() + _queue.size()


## Where a player should stand to start the current section (autopilot uses this).
func current_trigger_position() -> Vector3:
	return (current_section()["trigger"] as Area3D).global_position


func _on_trigger(body: Node3D, idx: int) -> void:
	if not (body is Player) or idx != section_index or phase != Phase.WAIT_TRIGGER:
		return
	_start_section(idx)


func _start_section(idx: int) -> void:
	var sec := level.sections[idx]
	for n in get_tree().get_nodes_in_group("players"):
		var p := n as Player
		if p != null:
			p.checkpoint = LevelBuilder.spread(sec["checkpoint"], float(sec.get("checkpoint_yaw", 0.0)), p.peer_id - 1)
	RunState.section_index = idx
	Events.hud_message.emit(null, "SECTION %d - %s" % [idx + 1, str(sec["name"])], 3.0)
	var pa: Variant = sec.get("pa_line")
	if pa is String:
		Events.hud_message.emit(null, pa, 4.0)
	elif idx < PA_SECTION.size():
		Events.hud_message.emit(null, PA_SECTION[idx], 4.0)
	_start_wave(0)


func _start_wave(w: int) -> void:
	var waves := waves_for(section_index)
	if w >= waves.size():
		_section_done()
		return
	wave_index = w
	var def: Dictionary = waves[w] if waves[w] is Dictionary else {}
	var henchmen := int(def.get("henchmen", 0))
	var captains := int(def.get("captains", 0))
	_queue.clear()
	for i in range(henchmen):
		_queue.append(false)
	# spread captains through the wave so they arrive with an escort
	for c in range(captains):
		var at := int(float(_queue.size()) * float(c + 1) / float(captains + 1))
		_queue.insert(at, true)
	_spawn_cd = 0.0
	phase = Phase.SPAWNING
	RunState.wave_active = true
	Events.wave_started.emit(section_index, w, waves.size())


func _physics_process(delta: float) -> void:
	match phase:
		Phase.SPAWNING:
			_spawn_cd -= delta
			if _spawn_cd <= 0.0 and not _queue.is_empty() and alive_count() < Tuning.get_int("waves.max_alive"):
				_spawn_one(_queue.pop_front())
				_spawn_cd = Tuning.get_float("waves.spawn_interval_s")
			if _queue.is_empty():
				phase = Phase.FIGHTING
		Phase.FIGHTING:
			if alive_count() == 0:
				_wave_done()
		Phase.LULL:
			_lull_t -= delta
			if _lull_t <= 0.0:
				_start_wave(wave_index + 1)
		_:
			pass


func _spawn_one(captain: bool) -> void:
	var spawns: PackedVector3Array = current_section()["spawns"]
	if spawns.is_empty():
		return
	_spawn_cursor = (_spawn_cursor + randi_range(1, 3)) % spawns.size()
	var h := Henchman.new()
	h.setup(captain)
	enemy_parent.add_child(h)
	h.global_position = spawns[_spawn_cursor] + Vector3(randf_range(-0.6, 0.6), 0.0, randf_range(-0.6, 0.6))
	total_spawned += 1
	var doors: Array = current_section().get("spawn_doors", [])
	if _spawn_cursor < doors.size() and doors[_spawn_cursor] != null:
		(doors[_spawn_cursor] as SpawnDoor).release(h)


func _wave_done() -> void:
	RunState.wave_active = false
	Events.wave_cleared.emit(section_index, wave_index)
	if wave_index + 1 < waves_for(section_index).size():
		phase = Phase.LULL
		_lull_t = Tuning.get_float("waves.lull_s")
		Events.hud_message.emit(null, "LULL - regroup. One-liners. Handshakes.", Tuning.get_float("waves.lull_s") * 0.6)
	else:
		_section_done()


func _section_done() -> void:
	RunState.wave_active = false
	Events.section_cleared.emit(section_index)
	if section_index + 1 < level.sections.size():
		phase = Phase.UPGRADE_PICK
		Events.hud_message.emit(null, "SECTION CLEARED", 3.0)
		var offer := RunState.offer_upgrades()
		if offer.is_empty():
			_advance()
	elif not _start_boss():
		_finish_run()


func _finish_run() -> void:
	phase = Phase.RUN_DONE
	RunState.run_complete = true
	level.reveal()
	Events.hud_message.emit(null, PA_FINALE, 6.0)
	Events.run_completed.emit()


## Levels with a `boss_spawn` (The Collider) end on the General's mutation set piece;
## the run completes when he dies.
func _start_boss() -> bool:
	var sp: Variant = level.get("boss_spawn")
	if boss_done or not (sp is Vector3):
		return false
	phase = Phase.BOSS
	boss = GeneralBoss.new()
	boss.setup(false)
	enemy_parent.add_child(boss)
	boss.global_position = sp
	boss.defeated.connect(_on_boss_defeated)
	var origin: Variant = level.get("boss_beam_origin")
	boss.begin(origin if origin is Vector3 else (sp as Vector3) + Vector3(0, 10, -5))
	return true


func _on_boss_defeated() -> void:
	boss_done = true
	boss = null
	_finish_run()


func _on_upgrade_picked(_card_id: String) -> void:
	if phase == Phase.UPGRADE_PICK:
		_advance()


func _advance() -> void:
	level.open_door(current_section()["exit_door"] as Node3D)
	section_index += 1
	RunState.section_index = section_index
	phase = Phase.WAIT_TRIGGER
	Events.hud_message.emit(null, "Door open. Advance.", 2.0)
	# a player already standing in the next trigger still starts it
	var trig := current_section()["trigger"] as Area3D
	for b in trig.get_overlapping_bodies():
		if b is Player:
			_start_section(section_index)
			break


## F8 debug: remove every living enemy without credit (stuck-wave escape hatch).
func debug_clear_wave() -> void:
	_queue.clear()
	for n in get_tree().get_nodes_in_group("enemies"):
		var h := n as Henchman
		if h != null:
			h.take_hit(1.0e9, null, h.global_position + Vector3.FORWARD, GameConst.HIT_EXPLOSION)
	if phase == Phase.SPAWNING:
		phase = Phase.FIGHTING
