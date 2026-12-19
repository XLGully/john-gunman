extends Node
## Studio HQ writes project defaults. A new run of Godot picks them up.
const CONFIG := "res://data/studio.json"
var _data: Dictionary = {}

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--studio-build="):
			get_window().title = "John Gunman | Studio " + arg.trim_prefix("--studio-build=").left(12)

func _init() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
	if parsed is Dictionary:
		_data = parsed
	else:
		push_warning("Invalid Studio settings. Using game defaults.")

func get_value(section: String, key: String, fallback: Variant) -> Variant:
	var group: Variant = _data.get(section)
	if group is Dictionary and group.has(key):
		var value: Variant = group[key]
		if typeof(value) == typeof(fallback) or (value is float and fallback is int) or (value is int and fallback is float):
			return value
	return fallback

var _streams: Dictionary = {}

func sound_stream(path: String) -> AudioStream:
	if _streams.has(path):
		return _streams[path]
	var replacement: String = get_value("sounds", path, "")
	var stream: AudioStream
	if replacement.begins_with("res://audio/studio/") and replacement.ends_with(".wav") and not replacement.contains("..") and FileAccess.file_exists(replacement):
		stream = AudioStreamWAV.load_from_file(replacement)
	if stream == null and path.begins_with("res://") and ResourceLoader.exists(path):
		stream = load(path) as AudioStream
	_streams[path] = stream
	return stream
