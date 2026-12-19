class_name HypeAnnouncer
extends CanvasLayer
## Named milestones use speech. Recorded quips take priority over the announcer.
const LINES_PATH := "res://data/announcer.json"

var _streak: Dictionary = {}
var _spoken: Dictionary = {}
var _john := AudioStreamPlayer.new()
var _holder: Control  ## moves the callout to where this seat wants it (HudLayout)
var _label: Label
var _show_t := 0.0
var _voice := ""
var _local_player: Node
var _last_streak := 0



func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_mix()
	_john.bus = &"Dialogue"
	add_child(_john)
	Events.reload_beat.connect(_reload_prompt)
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	_caption.add_theme_constant_override("outline_size", 7)
	_caption.hide()
	add_child(_caption)
	_load_lines()
	_build_label()
	_pick_voice()
	Events.combo_changed.connect(_on_combo_changed)
	Events.one_liner_said.connect(_on_one_liner)
	Events.settings_changed.connect(_on_settings_changed)
	get_viewport().size_changed.connect(_place)
	_place()


func bind_player(p: Node) -> void:
	_local_player = p
	_place()


func _seat() -> int:
	return (_local_player as Player).seat if _local_player is Player else 0


func _side() -> bool:
	return StudioConfig.get_value("hud", "medal_position", "left") != "center"


func _duration() -> float:
	return maxf(0.1, float(StudioConfig.get_value("hud", "medal_seconds", 2.0)))


func _place() -> void:
	var view := get_viewport().get_visible_rect().size
	_caption.position = view * Vector2(0.2, 0.76)
	_caption.size = view * Vector2(0.6, 0.13)
	_caption.add_theme_font_size_override("font_size", maxi(14, roundi(view.y / 35)))
	var k := maxf(view.y / Hud.PAGE_H, 0.01)
	HudLayout.apply(_holder, "combo" if _side() else "callout", _seat(), view / k, k)
	if _side():
		_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		_label.offset_left = 36 * k
		_label.offset_top = -442 * k
		_label.offset_right = 610 * k
		_label.offset_bottom = -406 * k
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_label.add_theme_color_override("font_color", Color.WHITE)


func _on_settings_changed(_changed_seat: int, key: String) -> void:
	if key == "medal_text" and _show_t > 0.0:
		_label.visible = Settings.get_player(_seat(), "medal_text") and StudioConfig.get_value("hud", "medal_text", true)
	if key == "hud_layout":
		_place()
	elif key == "voice_lines" and not _voice_on():
		_hush()


func _voice_on() -> bool:
	return bool(Settings.get_value("voice_lines"))


func _hush() -> void:
	_john.stop()
	if _voice != "" and DisplayServer.tts_is_speaking():
		DisplayServer.tts_stop()


## Text-to-speech skips the audio buses, so the master volume has to be worked in here.
func _speak(line: String, pitch: float, rate: float) -> void:
	_hush()
	var volume := Tuning.get_float("announcer.tts_volume") * float(Settings.get_value("master_volume"))
	volume *= db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Dialogue")))
	DisplayServer.tts_speak(line, _voice, clampi(roundi(volume), 0, 100), pitch, rate)


func _on_one_liner(p: Node, line: String) -> void:
	if p != _local_player or line.is_empty() or not Tuning.get_bool("announcer.enabled"):
		return
	var category := "aura_start" if line in AuraQuips.START else ("aura_end" if line in AuraQuips.END else "explosion")
	if not StudioConfig.get_value("voice", category, true) or line in StudioConfig.get_value("voice", "disabled_lines", []):
		return
	var source := str(StudioConfig.get_value("voice", "source", "auto"))
	var clip := AuraQuips.recording(line) if source != "tts" else null
	if StudioConfig.get_value("voice", "subtitles", true):
		_caption.text = line
		_caption.show()
		var duration := maxf(2.0, clip.get_length() + 0.3) if clip else maxf(2.0, line.length() / 14.0)
		_caption_until = Time.get_ticks_msec() + roundi(duration * 1000)
	if not _voice_on():
		return
	_hush()
	if clip != null:
		_john.stream = clip
		_john.play()
	elif _voice != "" and source != "recorded":
		_speak(line, Tuning.get_float("announcer.quip_pitch"), Tuning.get_float("announcer.quip_rate"))


func _on_combo_changed(p: Node, streak: int, _multiplier: float) -> void:
	if p != _local_player:
		return
	var line := str(_streak.get(str(streak), "")) if streak > _last_streak else ""
	_last_streak = streak
	if not line.is_empty():
		_say(line.trim_suffix("!"), str(_spoken.get(str(streak), line)))


func _process(delta: float) -> void:
	_update_mix(delta)
	if _caption.visible and Time.get_ticks_msec() >= _caption_until:
		_caption.hide()
	if _show_t <= 0.0:
		return
	var dt := delta / maxf(Engine.time_scale, 0.05)  # real time, slow-mo safe
	_show_t -= dt
	var k := clampf(_show_t / _duration(), 0.0, 1.0)
	_label.modulate.a = minf(1.0, k * 4.0)
	_label.scale = _label.scale.lerp(Vector2.ONE, minf(1.0, dt * 14.0))
	if _show_t <= 0.0:
		_label.visible = false


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F3:
		var on := not bool(Settings.get_value("voice_lines"))
		Settings.set_value("voice_lines", on)


func _say(line: String, spoken: String) -> void:
	if not Tuning.get_bool("announcer.enabled"):
		return
	_label.text = line
	var view := get_viewport().get_visible_rect().size
	var k := view.y / 900.0
	var px := (22.0 if _side() else 54.0) * k
	var wide := HudArt.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px)).x
	px *= minf(1.0, view.x * 0.62 / maxf(wide, 1.0))  # long lines shrink to stay between the corners
	_label.add_theme_font_size_override("font_size", roundi(px))
	_label.add_theme_constant_override("outline_size", roundi(10.0 * k))
	_label.visible = Settings.get_player(_seat(), "medal_text") and StudioConfig.get_value("hud", "medal_text", true)
	_label.modulate.a = 1.0
	_label.pivot_offset = _label.size * 0.5
	_label.scale = Vector2.ONE * 1.10
	_label.rotation = 0.0 if _side() else deg_to_rad(-2.0)
	_show_t = _duration()
	if _can_prompt("medals", true):
		_speak(spoken.to_lower(), Tuning.get_float("announcer.tts_pitch"), Tuning.get_float("announcer.tts_rate"))


func _pick_voice() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not ProjectSettings.get_setting("audio/general/text_to_speech", false):
		return
	var voices := DisplayServer.tts_get_voices_for_language("en")
	if not voices.is_empty():
		_voice = voices[0]


func _load_lines() -> void:
	var f := FileAccess.open(LINES_PATH, FileAccess.READ)
	if f == null:
		push_error("HypeAnnouncer: missing %s" % LINES_PATH)
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		_streak = (d as Dictionary).get("streak", {})
		_spoken = (d as Dictionary).get("streak_voice", {})


func _build_label() -> void:
	_holder = Control.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	_label = Label.new()
	# Orbit HUD callout: Audiowide 54 on a 1600x900 page, baseline at y 211, tilted -2 degrees
	_label.anchor_left = 0.0
	_label.anchor_right = 1.0
	_label.anchor_top = 144.0 / 900.0
	_label.anchor_bottom = 240.0 / 900.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", HudArt.FONT)
	_label.add_theme_color_override("font_color", HudArt.GOLD)
	_label.add_theme_color_override("font_outline_color", HudArt.EDGE)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.visible = false
	_holder.add_child(_label)


var _caption := Label.new()
var _caption_until := 0
var _effects_bus := -1
var _effects_db := 0.0
var _duck_db := 0.0
var _attenuation := 0.0


func _can_prompt(category: String, default_on: bool) -> bool:
	return (_voice_on() and _voice != "" and not _john.playing
		and not DisplayServer.tts_is_speaking()
		and Tuning.get_bool("announcer.enabled")
		and StudioConfig.get_value("voice", "source", "auto") != "recorded"
		and StudioConfig.get_value("voice", category, default_on))


func _reload_prompt(p: Node, beat: String) -> void:
	if p != _local_player or not _can_prompt("reload", false):
		return
	var prompt := str({"start": "Reloading!", "perfect": "Perfect!", "jam": "Jammed!"}.get(beat, ""))
	if not prompt.is_empty():
		_speak(prompt, Tuning.get_float("announcer.tts_pitch"), Tuning.get_float("announcer.tts_rate"))


func _setup_mix() -> void:
	for bus in ["Dialogue", "Effects"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_effects_bus = AudioServer.get_bus_index("Effects")
	_effects_db = clampf(float(StudioConfig.get_value("mix", "sfx_db", 0)), -80, 12)
	_duck_db = clampf(float(StudioConfig.get_value("mix", "duck_db", -12)), -80, 0)
	var voice_db := clampf(float(StudioConfig.get_value("mix", "voice_db", 0)), -80, 12)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Dialogue"), voice_db)
	AudioServer.set_bus_volume_db(_effects_bus, _effects_db)
	# Weapons and the HUD are created before this layer. Route their existing players too.
	for kind in ["AudioStreamPlayer", "AudioStreamPlayer3D", "AudioStreamPlayer2D"]:
		for node in get_parent().find_children("*", kind, true, false):
			_route_effect(node)
	get_tree().node_added.connect(_route_effect)


func _route_effect(node: Node) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer3D or node is AudioStreamPlayer2D:
		if node.bus == &"Master":
			node.bus = &"Effects"


func _update_mix(delta: float) -> void:
	var speaking := _john.playing or (_voice != "" and DisplayServer.tts_is_speaking())
	var target := _duck_db if speaking else 0.0
	if _attenuation == target:
		return
	var seconds := delta / maxf(Engine.time_scale, 0.05)
	_attenuation = move_toward(_attenuation, target, seconds * (400.0 if speaking else 35.0))
	AudioServer.set_bus_volume_db(_effects_bus, _effects_db + _attenuation)


func _exit_tree() -> void:
	_hush()
	if _effects_bus >= 0:
		AudioServer.set_bus_volume_db(_effects_bus, _effects_db)
