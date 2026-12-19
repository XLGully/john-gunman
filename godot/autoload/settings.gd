extends Node
## Settings autoload: what the person at this PC prefers. Nothing here changes the rules of
## the game, so nothing here needs to match between co-op players.
##
##   machine : one value for this PC (sound, window)
##   player  : one value per LOCAL seat (look, camera, HUD), so splitscreen seats differ
##
## Saved to user://settings.cfg. Also keeps the dev tweaks (Tuning.set_tweak) in
## user://dev_tweaks.json, because those must outlive a restart too. Automated runs start
## from the defaults and never write either file.

const FILE := "settings.cfg"
const TWEAKS_FILE := "dev_tweaks.json"
const SAVE_DELAY_S := 0.5
const MAX_SEATS := 4

const MACHINE := {
	"master_volume": 1.0,
	"voice_lines": true,  ## spoken medal callouts and aura quips (director, log #64)
	"fullscreen": false,
	"vsync": true,
}
## hud_layout: piece id -> [x, y, scale], moved from its designed place in page units.
const PLAYER := {
	"controller": {},
	"mouse_sens": 1.0,
	"invert_y": false,
	"fov": 75.0,
	"medal_text": true,
	"show_controls": true,
	"hud_layout": {},
}

var persistent := true
var folder := "user://"  ## tests point this somewhere else
var _machine: Dictionary = {}
var _seats: Array[Dictionary] = []
var _save_in := -1.0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_defaults()


func _ready() -> void:
	persistent = not _automated()
	if persistent:
		load_now()
		_apply_window()
	_apply_volume()


func _exit_tree() -> void:
	if _save_in >= 0.0:
		save_now()


func _process(delta: float) -> void:
	if _save_in >= 0.0:
		_save_in -= delta / maxf(Engine.time_scale, 0.05)
		if _save_in < 0.0:
			save_now()


# ------------------------------------------------------------------ machine
func get_value(key: String) -> Variant:
	return _machine[key]


func set_value(key: String, value: Variant) -> void:
	if _machine[key] == value:
		return
	_machine[key] = value
	if key == "master_volume":
		_apply_volume()
	elif key in ["fullscreen", "vsync"]:
		_apply_window()
	Events.settings_changed.emit(-1, key)
	queue_save()


# ------------------------------------------------------------------ per seat
func get_player(seat: int, key: String) -> Variant:
	return _seats[seat][key]


func set_player(seat: int, key: String, value: Variant) -> void:
	if _seats[seat][key] == value:
		return
	_seats[seat][key] = value
	Events.settings_changed.emit(seat, key)
	queue_save()


func reset_player(seat: int, key: String) -> void:
	var v: Variant = PLAYER[key]
	set_player(seat, key, v.duplicate(true) if v is Dictionary else v)


## One HUD piece: {"offset": Vector2, "scale": float}.
func hud_piece(seat: int, id: String) -> Dictionary:
	var v: Variant = (_seats[seat]["hud_layout"] as Dictionary).get(id)
	if v is Array and (v as Array).size() == 3:
		return {"offset": Vector2(float(v[0]), float(v[1])), "scale": float(v[2])}
	return {"offset": Vector2.ZERO, "scale": 1.0}


func set_hud_piece(seat: int, id: String, offset: Vector2, piece_scale: float) -> void:
	var all := (_seats[seat]["hud_layout"] as Dictionary).duplicate()
	all[id] = [snappedf(offset.x, 0.1), snappedf(offset.y, 0.1), snappedf(piece_scale, 0.01)]
	set_player(seat, "hud_layout", all)


# ------------------------------------------------------------------ files
func queue_save() -> void:
	_save_in = SAVE_DELAY_S


func save_now() -> void:
	_save_in = -1.0
	if not persistent:
		return
	var cfg := ConfigFile.new()
	for key: String in _machine:
		cfg.set_value("machine", key, _machine[key])
	for i in range(_seats.size()):
		for key: String in _seats[i]:
			cfg.set_value("player%d" % (i + 1), key, _seats[i][key])
	if cfg.save(folder + FILE) != OK:
		push_warning("Settings: could not write %s" % FILE)
	var f := FileAccess.open(folder + TWEAKS_FILE, FileAccess.WRITE)
	if f == null:
		push_warning("Settings: could not write %s" % TWEAKS_FILE)
	else:
		f.store_string(JSON.stringify(Tuning.get_tweaks(), "  "))


func load_now() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(folder + FILE) == OK:
		_read(cfg, "machine", _machine)
		for i in range(_seats.size()):
			_read(cfg, "player%d" % (i + 1), _seats[i])
	if FileAccess.file_exists(folder + TWEAKS_FILE):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder + TWEAKS_FILE))
		if d is Dictionary:
			Tuning.set_tweaks(d as Dictionary)


## Keeps a saved value only if the key still exists and the type still fits.
func _read(cfg: ConfigFile, section: String, into: Dictionary) -> void:
	for key: String in into.keys():
		var v: Variant = cfg.get_value(section, key, into[key])
		if typeof(v) == typeof(into[key]):
			into[key] = v


func _defaults() -> void:
	_machine = MACHINE.duplicate(true)
	_seats.clear()
	for i in range(MAX_SEATS):
		_seats.append(PLAYER.duplicate(true))


## Test scripts (-s) and the bots must behave the same on every PC.
func _automated() -> bool:
	for a in OS.get_cmdline_args():
		if a == "-s" or a == "--script":
			return true
	for a in OS.get_cmdline_user_args():
		if a in ["--autopilot", "--kitbot"]:
			return true
	return false


# ------------------------------------------------------------------ apply
func _apply_volume() -> void:
	var v := clampf(float(_machine["master_volume"]), 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(0, v <= 0.0)


func _apply_window() -> void:
	if DisplayServer.get_name() == "headless" or not persistent:
		return
	var full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if full != bool(_machine["fullscreen"]):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if _machine["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if _machine["vsync"] else DisplayServer.VSYNC_DISABLED)
