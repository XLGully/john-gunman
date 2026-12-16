extends Node
## Tuning autoload: every gameplay number comes from here.
##
## Base layer : res://data/tuning.json      (shared contract, read-only for code)
## Ext layer  : res://data/tuning_ext.json  (engineering-proposed keys; merged UNDER
##              the contract, so the contract always wins on a clash)
## Mod layer  : upgrade modifiers applied at runtime by RunState / UpgradePool.
##
## Lookups use dotted paths: Tuning.get_float("aura.capacity").
##
## Modifier rules (apply_modifier):
##   * key exists in base/ext  -> override (e.g. "witnessed.one_watching_mult": 2.0)
##   * key ends with "_mult"    -> multiplies, starting from 1.0 (stacks multiplicatively)
##   * key ends with "_add"     -> adds, starting from 0.0
##   * anything else            -> set (e.g. "m60.pierce": 3)
## Read upgrade keys with get_mod(key, fallback); it also sees overrides and base values.

signal modifiers_changed
signal reloaded

const CONTRACT_PATH := "res://data/tuning.json"
const EXTENSION_PATH := "res://data/tuning_ext.json"

var loaded_ok := false
var _base: Dictionary = {}
var _overrides: Dictionary = {}
var _mods: Dictionary = {}
var _warned: Dictionary = {}


func _init() -> void:
	reload()


## Re-reads both JSON files (F7 in game). Modifiers are kept.
func reload() -> bool:
	var contract := _read_json(CONTRACT_PATH, true)
	var ext := _read_json(EXTENSION_PATH, false)
	loaded_ok = not contract.is_empty()
	_base = contract.duplicate(true)
	_merge_under(_base, ext)
	_warned.clear()
	reloaded.emit()
	return loaded_ok


func has_value(path: String) -> bool:
	return _lookup(path).size() == 1


## Raw dotted lookup. Overrides win over base. Unknown keys warn once and return fallback.
func get_value(path: String, fallback: Variant = null) -> Variant:
	if _overrides.has(path):
		return _overrides[path]
	var found := _lookup(path)
	if found.size() == 1:
		return found[0]
	if not _warned.has(path):
		_warned[path] = true
		push_warning("Tuning: unknown key '%s'" % path)
	return fallback


func get_float(path: String, fallback: float = 0.0) -> float:
	var v: Variant = get_value(path, fallback)
	if v is float or v is int:
		return float(v)
	if v is bool:
		return 1.0 if v else 0.0
	return fallback


func get_int(path: String, fallback: int = 0) -> int:
	return int(round(get_float(path, float(fallback))))


func get_bool(path: String, fallback: bool = false) -> bool:
	var v: Variant = get_value(path, fallback)
	if v is bool:
		return v
	if v is float or v is int:
		return float(v) != 0.0
	return fallback


func get_array(path: String) -> Array:
	var v: Variant = get_value(path, [])
	if v is Array:
		return v
	return []


func get_string(path: String, fallback: String = "") -> String:
	var v: Variant = get_value(path, fallback)
	return str(v)


## Upgrade modifier read. Returns fallback when no upgrade touched the key.
func get_mod(key: String, fallback: float) -> float:
	if _mods.has(key):
		return float(_mods[key])
	if _overrides.has(key):
		return float(_overrides[key])
	var found := _lookup(key)
	if found.size() == 1 and (found[0] is float or found[0] is int):
		return float(found[0])
	return fallback


func apply_modifier(key: String, value: Variant) -> void:
	if has_value(key):
		_overrides[key] = value
	elif key.ends_with("_mult"):
		_mods[key] = float(_mods.get(key, 1.0)) * float(value)
	elif key.ends_with("_add"):
		_mods[key] = float(_mods.get(key, 0.0)) + float(value)
	else:
		_mods[key] = value
	modifiers_changed.emit()


func clear_modifiers() -> void:
	_overrides.clear()
	_mods.clear()
	modifiers_changed.emit()


## Debug snapshot of the modifier layer (shown nowhere in-game; handy in the debugger).
func get_modifier_snapshot() -> Dictionary:
	return {"overrides": _overrides.duplicate(), "mods": _mods.duplicate()}


# Returns [value] when found, [] when missing (so null values are representable).
func _lookup(path: String) -> Array:
	var node: Variant = _base
	for part in path.split("."):
		if node is Dictionary and (node as Dictionary).has(part):
			node = (node as Dictionary)[part]
		else:
			return []
	return [node]


static func _read_json(path: String, required: bool) -> Dictionary:
	if not FileAccess.file_exists(path):
		if required:
			push_error("Tuning: missing file %s" % path)
		else:
			push_warning("Tuning: optional file %s not found" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed as Dictionary
	push_error("Tuning: %s is not a JSON object" % path)
	return {}


static func _merge_under(dst: Dictionary, src: Dictionary) -> void:
	for key: Variant in src.keys():
		if str(key).begins_with("_"):
			continue
		if not dst.has(key):
			var v: Variant = src[key]
			if v is Dictionary or v is Array:
				dst[key] = v.duplicate(true)
			else:
				dst[key] = v
		elif dst[key] is Dictionary and src[key] is Dictionary:
			_merge_under(dst[key] as Dictionary, src[key] as Dictionary)
