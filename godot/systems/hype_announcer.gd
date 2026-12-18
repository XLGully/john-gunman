class_name HypeAnnouncer
extends CanvasLayer
## Only configured streak milestones speak.
## Multiplier changes never interrupt a streak. F3 toggles speech.
const LINES_PATH := "res://data/announcer.json"

## F4 in the HUD hides the big callout text (the voice still plays unless F3 mutes it).
static var text_visible := true

var _streak: Dictionary = {}
var _streak_voice: Dictionary = {}
var _callout: HBoxContainer
var _icon: TextureRect
var _label: Label
const MEDALS := {
	5: preload("res://ui/medals/excessive_force.svg"),
	10: preload("res://ui/medals/international_incident.svg"),
	20: preload("res://ui/medals/geneva_suggestion.svg"),
	30: preload("res://ui/medals/last_action_hero.svg"),
	40: preload("res://ui/medals/singularity.svg"),
	50: preload("res://ui/medals/extinction_level_event.svg"),
}

var _show_t := 0.0
var _muted := false
var _voice := ""
var _john := AudioStreamPlayer.new()
var _local_player: Node
var _last_streak := 0


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_lines()
	_build_label()
	add_child(_john)
	_pick_voice()
	Events.combo_changed.connect(_on_combo_changed)
	Events.one_liner_said.connect(_on_one_liner)


func bind_player(p: Node) -> void:
	_local_player = p


func _on_one_liner(p: Node, line: String) -> void:
	if (_local_player != null and p != _local_player) or _muted or not Tuning.get_bool("announcer.enabled"):
		return
	if _voice != "" and DisplayServer.tts_is_speaking():
		DisplayServer.tts_stop()
	_john.stop()
	_john.stream = AuraQuips.recording(line)
	if _john.stream:
		_john.volume_db = linear_to_db(clampf(Tuning.get_int("announcer.tts_volume") / 100.0, 0.0, 1.0))
		_john.play()
		return
	if _voice == "":
		return
	DisplayServer.tts_speak(line, _voice, Tuning.get_int("announcer.tts_volume"),
		Tuning.get_float("announcer.quip_pitch"), Tuning.get_float("announcer.quip_rate"))


func _on_combo_changed(p: Node, streak: int, _multiplier: float) -> void:
	if _local_player != null and p != _local_player:
		return
	if streak == 0:
		_last_streak = 0
		return
	var line := ""
	if streak > _last_streak:
		line = str(_streak.get(str(streak), ""))
	_last_streak = streak
	if line != "":
		_say(streak, line, str(_streak_voice.get(str(streak), line)))


func _process(delta: float) -> void:
	if _show_t <= 0.0:
		return
	var dt := delta / maxf(Engine.time_scale, 0.05)  # real time, slow-mo safe
	_show_t -= dt
	var k := clampf(_show_t / Tuning.get_float("announcer.show_s"), 0.0, 1.0)
	_callout.visible = text_visible
	_callout.modulate.a = minf(1.0, k * 4.0)
	_callout.scale = _callout.scale.lerp(Vector2.ONE, minf(1.0, dt * 14.0))
	if _show_t <= 0.0:
		_callout.visible = false


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F3:
		_muted = not _muted
		if _muted:
			_john.stop()
		if _muted and _voice != "" and DisplayServer.tts_is_speaking():
			DisplayServer.tts_stop()
		Events.hud_message.emit(null, "Voices %s (F3)" % ("muted" if _muted else "on"), 1.5)


func _say(streak: int, line: String, spoken: String) -> void:
	if not Tuning.get_bool("announcer.enabled"):
		return
	_icon.texture = MEDALS.get(streak)
	_icon.visible = _icon.texture != null
	_label.text = line.trim_suffix("!")
	_callout.visible = text_visible
	_callout.modulate.a = 1.0
	_layout_callout()
	_callout.scale = Vector2.ONE * (1.18 if streak == 50 else 1.1)
	_show_t = Tuning.get_float("announcer.show_s")
	if _muted or _voice == "" or _john.playing:
		return
	if DisplayServer.tts_is_speaking():
		DisplayServer.tts_stop()
	DisplayServer.tts_speak(spoken.to_lower(), _voice, Tuning.get_int("announcer.tts_volume"),
		Tuning.get_float("announcer.tts_pitch"), Tuning.get_float("announcer.tts_rate"))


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
		_streak_voice = (d as Dictionary).get("streak_voice", {})


func _build_label() -> void:
	_callout = HBoxContainer.new()
	_callout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_callout.alignment = BoxContainer.ALIGNMENT_CENTER
	_callout.add_theme_constant_override("separation", 8)
	add_child(_callout)
	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_callout.add_child(_icon)
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	_callout.add_child(_label)
	_callout.visible = false
	get_viewport().size_changed.connect(_layout_callout)


func _layout_callout() -> void:
	var viewport := get_viewport().get_visible_rect().size
	var side := clampf(viewport.x * 0.06, 56.0, 96.0)
	_icon.custom_minimum_size = Vector2.ONE * side
	var font := _label.get_theme_font("font")
	var width := font.get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
	var fit := minf(1.0, (viewport.x * 0.8 - side - 8.0) / maxf(width, 1.0))
	_label.add_theme_font_size_override("font_size", maxi(10, floori(36.0 * fit)))
	_callout.reset_size()
	_callout.pivot_offset = _callout.size * 0.5
	_callout.position = Vector2(viewport.x * 0.5, viewport.y * 0.23) - _callout.pivot_offset
