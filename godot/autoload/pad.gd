extends Node
## One local controller, shared with keyboard and mouse. No dependence on device ID 0.
const DEFAULTS := {"layout":"standard", "speed":180.0, "deadzone":0.18, "invert":false}
const BUTTONS := {
	"roll":JOY_BUTTON_A, "slide":JOY_BUTTON_B, "reload":JOY_BUTTON_X,
	"swap_weapon":JOY_BUTTON_Y, "melee":JOY_BUTTON_LEFT_SHOULDER,
	"aura":JOY_BUTTON_RIGHT_SHOULDER, "toggle_camera":JOY_BUTTON_RIGHT_STICK,
	"sprint":JOY_BUTTON_LEFT_STICK, "toggle_help":JOY_BUTTON_DPAD_UP,
	"style_quip":JOY_BUTTON_DPAD_LEFT, "style_handshake":JOY_BUTTON_DPAD_RIGHT
}
var active := false
var device := -1
var left := Vector2.ZERO
var right := Vector2.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_connection)
	for key: String in BUTTONS:
		var button := InputEventJoypadButton.new()
		button.device = -1
		button.button_index = BUTTONS[key]
		InputMap.action_add_event(key, button)
	for key: String in ["fire","sprint"]:
		var trigger := InputEventJoypadMotion.new()
		trigger.device = -1
		trigger.axis = JOY_AXIS_TRIGGER_RIGHT if key == "fire" else JOY_AXIS_TRIGGER_LEFT
		trigger.axis_value = 1.0
		InputMap.action_add_event(key, trigger)

func _connection(id: int, connected: bool) -> void:
	if not connected and device == id:
		left = Vector2.ZERO
		right = Vector2.ZERO
		device = -1
		active = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_connection(device, false)

func value(key: String) -> Variant:
	var custom: Dictionary = Settings.get_player(0, "controller")
	return custom.get(key, StudioConfig.get_value("controller", key, DEFAULTS[key]))

func set_option(key: String, option: Variant) -> void:
	var custom: Dictionary = Settings.get_player(0, "controller").duplicate()
	custom[key] = option
	Settings.set_player(0, "controller", custom)

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or (event is InputEventMouseMotion and event.relative.length() > 1.0):
		active = false
		return
	if not (event is InputEventJoypadMotion or event is InputEventJoypadButton):
		return
	if event is InputEventJoypadMotion and absf(event.axis_value) <= float(value("deadzone")):
		if device != event.device:
			return
	else:
		active = true
		if device != event.device:
			left = Vector2.ZERO
			right = Vector2.ZERO
			device = event.device
	if event is InputEventJoypadMotion:
		match event.axis:
			JOY_AXIS_LEFT_X: left.x = event.axis_value
			JOY_AXIS_LEFT_Y: left.y = event.axis_value
			JOY_AXIS_RIGHT_X: right.x = event.axis_value
			JOY_AXIS_RIGHT_Y: right.y = event.axis_value

func stick(look: bool) -> Vector2:
	var raw := right if look != (value("layout") == "southpaw") else left
	var dead := clampf(float(value("deadzone")), 0.05, 0.45)
	var strength := clampf((raw.length() - dead) / (1.0 - dead), 0.0, 1.0)
	return raw.normalized() * (strength * strength if look else strength)

func turn(dt: float) -> Vector2:
	var v := stick(true) * deg_to_rad(clampf(float(value("speed")), 60.0, 420.0)) * dt
	v.y *= -0.75 if value("invert") else 0.75
	return v

func movement() -> Vector2:
	var keys := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	return (keys + stick(false)).limit_length()

func guide() -> String:
	var sticks := "RS move   LS look" if value("layout") == "southpaw" else "LS move   RS look"
	return sticks + "   LT / L3 sprint   RT fire\nX reload, X again in the bright zone\nA grab / release rail or rope   B slide / land\nLB melee   RB Pure Aura   Y swap   R3 view\nD-pad left cigar   right handshake   up help\nMenu pause   D-pad navigate   A select   B back"
