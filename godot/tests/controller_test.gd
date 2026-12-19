extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func tap(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = 3
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame

func axis(index: JoyAxis, v: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 3
	event.axis = index
	event.axis_value = v
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func run() -> void:
	root.size = Vector2i(1280,800)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	await process_frame
	await process_frame
	var menu = current_scene.menu
	var pad = root.get_node("Pad")
	var player = current_scene.local_player
	assert(pad.value("layout") in ["standard","southpaw"])
	pad.set_option("invert", false)
	pad.set_option("layout","standard")
	print("menu ", root.size, " ", root.gui_get_focus_owner())
	await tap(JOY_BUTTON_DPAD_DOWN)
	print(root.gui_get_focus_owner().text)
	await tap(JOY_BUTTON_A)
	print(menu.current_page())
	assert(menu.current_page()=="settings")
	for i in 3:
		await tap(JOY_BUTTON_DPAD_DOWN)
	print(root.gui_get_focus_owner().text)
	await tap(JOY_BUTTON_A)
	assert(menu.current_page()=="controller")
	await process_frame
	var panel: Control = menu._page.get_child(0)
	print("Controller ", panel.get_global_rect())
	assert(root.get_visible_rect().encloses(panel.get_global_rect()))
	await tap(JOY_BUTTON_A)
	assert(pad.value("layout")=="southpaw")
	pad.set_option("speed", 180.0)
	await tap(JOY_BUTTON_DPAD_DOWN)
	assert(root.gui_get_focus_owner() is HSlider)
	var old_speed: float = root.gui_get_focus_owner().value
	await tap(JOY_BUTTON_DPAD_RIGHT)
	assert(pad.value("speed") == minf(old_speed + 10,420))
	await tap(JOY_BUTTON_B)
	assert(menu.current_page()=="settings")
	menu.close()
	await process_frame
	axis(JOY_AXIS_RIGHT_X,0.03)
	assert(pad.stick(false)==Vector2.ZERO)
	axis(JOY_AXIS_RIGHT_X,1)
	assert(pad.stick(false)==Vector2.RIGHT)
	axis(JOY_AXIS_LEFT_Y,1)
	assert(pad.turn(0.1).y > 0.0)
	pad.set_option("invert",true)
	assert(pad.turn(0.1).y < 0.0)
	axis(JOY_AXIS_TRIGGER_RIGHT,1)
	assert(Input.is_action_pressed("fire"))
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	assert(not Input.is_action_pressed("fire"))
	pad._connection(3,false)
	assert(pad.movement()==Vector2.ZERO)
	var camera = player.first_person
	await tap(JOY_BUTTON_RIGHT_STICK)
	assert(camera != player.first_person)
	await tap(JOY_BUTTON_START)
	assert(menu.current_page()=="pause")
	await tap(JOY_BUTTON_B)
	assert(not menu.is_open())
	var rs = root.get_node("RunState")
	var before: int = rs.picked.size()
	rs.offer_upgrades()
	var deck = current_scene.hud._deck
	assert(deck.is_open())
	await create_timer(1.7).timeout
	await tap(JOY_BUTTON_DPAD_RIGHT)
	assert(deck._slot == 1)
	await tap(JOY_BUTTON_X)
	await create_timer(0.8).timeout
	await tap(JOY_BUTTON_A)
	assert(rs.picked.size() == before + 1)
	print("PASS card selection and reroll input")
	print("PASS controller navigation, layout, sticks, trigger, camera and pause")
	quit()
