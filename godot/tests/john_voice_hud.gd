extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game = current_scene
	var john = game.local_player
	var hud = game.hud
	var settings = root.get_node("Settings")
	var events = root.get_node("Events")
	var speaker = game.get_node("HypeAnnouncer")
	settings.set_value("voice_lines", true)
	var count := 0
	for pool in [AuraQuips.START, AuraQuips.END, AuraQuips.EXPLOSION]:
		for line in pool:
			var clip := AuraQuips.recording(line)
			assert(clip != null and clip.get_length() > 0.4)
			events.one_liner_said.emit(john, line)
			assert(speaker._john.stream == clip and speaker._john.playing)
			count += 1
	assert(count == 67)
	settings.set_value("voice_lines", false)
	assert(not speaker._john.playing)
	for message in ["PA: Test", "LULL - regroup", "SUPA ACTION", "FIVE TIMES DEADLY"]:
		events.hud_message.emit(null, message, 5.0)
		assert((hud._pa_label if message.begins_with("PA:") else hud._message_label).text == message)
	events.reload_beat.emit(john, "perfect")
	assert(hud._center.hint == "PERFECT RELOAD")
	for streak in range(1, 81):
		speaker._show_t = 0
		events.combo_changed.emit(john, streak, float(streak))
		if streak % 5 == 0:
			events.medal_earned.emit(john, "%d STREAK" % streak, false)
		assert((speaker._show_t > 0) == (streak in [5,10,20,30,40,50]))
		if speaker._show_t > 0:
			print(streak, " ", speaker._label.text)
	assert(hud._orbit.medals == [5,10,20,30,40,50])
	hud._feed_orbit(true)
	assert(hud._orbit.medals.is_empty())
	settings.set_value("voice_lines", true)
	john._on_enemy_killed(null, john, false, "grenade")
	assert(speaker._john.playing and speaker._john.stream.resource_path.contains("explosive_kill"))
	game.menu.level_chosen.emit("original")
	await process_frame
	var intro = game.get_child(-1)
	assert(intro.audio.playing and intro.audio.stream.get_length() > 169.0)
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_ESCAPE
	intro._input(key)
	await scene_changed
	assert(not paused and root.get_node("RunState").level_id == "original")
	print("PASS John Gunman: 67 recordings, explosive trigger, mute, medals, HUD, briefing and skip")
	quit()
