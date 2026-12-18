extends Node3D
## Entry point (res://main.tscn is just this script on a Node3D). Everything is built
## in code: environment and lighting, the 3-section grey-box level, the player, a static
## friendly test dummy for handshakes, the wave director and the HUD.
##
## Headless self-play: `godot --headless --path . -- --autopilot` (see README).

var level: LevelBuilder
var director: WaveDirector
var hud: Hud
var enemies_root: Node3D
var players_root: Node3D
var local_player: Player

## Level registry. Each entry's script extends LevelBuilder and overrides build().
## Pick at start (menu), with F2 any time, or `-- --level=<id>` on the command line.
const LEVELS: Array[Dictionary] = [
	{"id": "original", "name": "Original: CERN run", "script": "res://world/level_builder.gd"},
	{"id": "ring", "name": "A: The Ring", "script": "res://world/levels/level_ring.gd"},
	{"id": "plaza", "name": "B: The Plaza", "script": "res://world/levels/level_plaza.gd"},
	{"id": "collider", "name": "C: The Collider", "script": "res://world/levels/level_collider.gd"},
]
var _picker: CanvasLayer


func _ready() -> void:
	Engine.time_scale = 1.0
	RunState.begin_level()
	_build_environment()

	_resolve_level_id()
	level = (load(_level_entry()["script"]) as GDScript).new() as LevelBuilder
	level.name = "Level"
	if _level_entry().has("scene"):
		(level as KitLevel).scene_path = _level_entry()["scene"]
	add_child(level)
	level.build()
	_place_stunts(RunState.level_id if RunState.level_id != "" else "original")

	enemies_root = Node3D.new()
	enemies_root.name = "Enemies"
	add_child(enemies_root)
	players_root = Node3D.new()
	players_root.name = "Players"
	add_child(players_root)

	local_player = spawn_player(1, level.player_spawn, true)
	_spawn_dummy_ally(level.dummy_spawn)

	director = WaveDirector.new()
	director.name = "WaveDirector"
	director.setup(level, enemies_root)
	add_child(director)

	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.bind_player(local_player)
	hud.set_director(director)

	var announcer := HypeAnnouncer.new()
	announcer.name = "HypeAnnouncer"
	add_child(announcer)
	announcer.bind_player(local_player)

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Events.hud_message.emit(null, level.intro_text, 4.0)
	if RunState.level_id == "" and not OS.get_cmdline_user_args().has("--autopilot"):
		_show_level_picker()

	if OS.get_cmdline_user_args().has("--autopilot"):
		var ap: Node = (load("res://tests/autopilot.gd") as GDScript).new()
		ap.name = "Autopilot"
		ap.set("main", self)
		add_child(ap)
	elif OS.get_cmdline_user_args().has("--kitbot"):
		var kb: Node = (load("res://tests/kit_bot.gd") as GDScript).new()
		kb.set("main", self)
		add_child(kb)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	ProceduralSfx.clear_cache()


## Co-op seam: every player is spawned through here and joins the "players" group.
## A network layer would call this per peer (is_local only for the own peer).
func spawn_player(peer_id: int, pos: Vector3, is_local: bool) -> Player:
	var p := Player.new()
	p.name = "Player%d" % peer_id
	p.peer_id = peer_id
	p.is_local = is_local
	p.position = LevelBuilder.spread(pos, level.player_spawn_yaw, peer_id - 1)
	p.rotation.y = level.player_spawn_yaw
	players_root.add_child(p)
	p.collision_mask |= KitPiece.LAYER_GUARD  # gantry handrails stop players, not bullets
	return p


## Grind rails and swing ropes for this level (res://data/stunts.json).
func _place_stunts(id: String) -> void:
	var f := FileAccess.open("res://data/stunts.json", FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
	if not (d is Dictionary) or not (d as Dictionary).has(id):
		return
	var entry: Dictionary = (d as Dictionary)[id]
	for r: Variant in entry.get("rails", []):
		var pts := PackedVector3Array()
		if r is String and (r as String).begins_with("circle:"):
			var v := (r as String).trim_prefix("circle:").split_floats(",")
			var segs := int(v[4])
			for i in range(segs + 1):
				var a := TAU * float(i) / float(segs)
				pts.append(Vector3(v[0] + cos(a) * v[3], v[1], v[2] + sin(a) * v[3]))
		elif r is Array:
			for p: Variant in r:
				pts.append(Vector3(p[0], p[1], p[2]))
		if pts.size() >= 2:
			var rail := GrindRail.new()
			rail.setup(pts)
			level.add_child(rail)
	for r: Variant in entry.get("ropes", []):
		var rope := SwingRope.new()
		rope.rope_length = float(r[3])
		level.add_child(rope)
		rope.global_position = Vector3(r[0], r[1], r[2])


func _resolve_level_id() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--level="):
			RunState.level_id = a.trim_prefix("--level=")


func _level_entry() -> Dictionary:
	for e: Dictionary in LEVELS:
		if e["id"] == RunState.level_id:
			return e
	if RunState.level_id.begins_with("res://") and ResourceLoader.exists(RunState.level_id):
		return KitLevel.entry(RunState.level_id)
	return LEVELS[0]


func _load_level(id: String) -> void:
	RunState.level_id = id
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func _show_level_picker() -> void:
	if _picker != null:
		return
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_picker = CanvasLayer.new()
	_picker.layer = 100
	_picker.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_picker)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.8)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picker.add_child(bg)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(920, 0)
	box.add_theme_constant_override("separation", 16)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 60)
	_picker.add_child(scroll)
	var mid := CenterContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(mid)
	mid.add_child(box)
	var title := Label.new()
	title.text = "JOHN GUNMAN\nPICK A LEVEL  (F2 to come back here)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	box.add_child(title)
	if not RunState.carried.is_empty():
		var fresh := Button.new()
		fresh.text = "CARRYING %d UPGRADE%s  -  click to start fresh" % [RunState.carried.size(), "" if RunState.carried.size() == 1 else "S"]
		fresh.add_theme_font_size_override("font_size", 20)
		fresh.pressed.connect(func() -> void:
			RunState.start_fresh()
			fresh.disabled = true
			fresh.text = "Starting fresh from the next level you pick")
		box.add_child(fresh)
	var all: Array[Dictionary] = LEVELS.duplicate()
	all.append_array(KitLevel.find_levels())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)
	box.add_child(grid)
	for i in range(all.size()):
		var e: Dictionary = all[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(452, 0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "%d   %s" % [i + 1, e["name"]]
		b.add_theme_font_size_override("font_size", 24)
		var id: String = e["id"]
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_1 + i
		if i < 9:
			var sc := Shortcut.new()
			sc.events = [ev]
			b.shortcut = sc
		b.pressed.connect(_start_selected.bind(id))
		grid.add_child(b)


func _start_selected(id: String) -> void:
	const Briefing = preload("res://ui/opening_briefing.gd")
	if id == "original" and ResourceLoader.exists(Briefing.TRACK):
		_picker.hide()
		_picker.process_mode = Node.PROCESS_MODE_DISABLED
		var intro := Briefing.new()
		add_child(intro)
		await intro.completed
	get_tree().paused = false
	_load_level(id)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if key.physical_keycode == KEY_F2:
			_show_level_picker()
			return
	if _picker != null:
		return
	if event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("restart_run"):
		Engine.time_scale = 1.0
		get_tree().reload_current_scene()
	elif event.is_action_pressed("reload_tuning"):
		Tuning.reload()
		Events.hud_message.emit(null, "Tuning reloaded from data/tuning.json", 2.0)
	elif event.is_action_pressed("debug_clear_wave"):
		director.debug_clear_wave()
		Events.hud_message.emit(null, "DEBUG: wave cleared (no credit)", 1.5)
	else:
		var mb := event as InputEventMouseButton
		if mb != null and mb.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not hud.is_picking_upgrade():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()


func _build_environment() -> void:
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
	add_child(we)


func _spawn_dummy_ally(pos: Vector3) -> void:
	var d := StaticBody3D.new()
	d.name = "FriendlyTestDummy"
	d.collision_layer = GameConst.LAYER_WORLD
	d.collision_mask = 0
	d.add_to_group("handshake_partners")
	add_child(d)
	d.position = pos
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.85
	shape.shape = cap
	shape.position.y = 0.925
	d.add_child(shape)
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.4
	cm.height = 1.85
	mi.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.45, 0.85)
	mi.material_override = mat
	mi.position.y = 0.925
	d.add_child(mi)
	var l := Label3D.new()
	l.text = "FRIENDLY TEST DUMMY\npress 3 for a handshake"
	l.font_size = 32
	l.pixel_size = 0.005
	l.outline_size = 6
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.3
	d.add_child(l)
