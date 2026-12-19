extends SceneTree
## Exercise the Studio mix without changing the on-disk profile.
func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var studio = root.get_node("StudioConfig")
	studio._data = {"mix": {"voice_db": -2, "sfx_db": -4, "duck_db": -10}, "voice": {}}
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var speaker = current_scene.get_node("HypeAnnouncer")
	var player = current_scene.local_player
	var events = root.get_node("Events")
	var settings = root.get_node("Settings")
	settings.set_value("voice_lines", true)
	var effects := AudioServer.get_bus_index("Effects")
	assert(AudioServer.get_bus_volume_db(effects) == -4)
	assert(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Dialogue")) == -2)
	assert(speaker._john.bus == &"Dialogue")
	var shot := AudioStreamPlayer3D.new()
	current_scene.add_child(shot)
	assert(shot.bus == &"Effects")
	events.one_liner_said.emit(player, AuraQuips.START[0])
	assert(speaker._caption.visible and speaker._caption.text == AuraQuips.START[0])
	speaker._update_mix(0.1)
	assert(AudioServer.get_bus_volume_db(effects) == -14)
	settings.set_value("voice_lines", false)
	speaker._update_mix(1.0)
	assert(AudioServer.get_bus_volume_db(effects) == -4)
	events.one_liner_said.emit(player, AuraQuips.END[0])
	assert(speaker._caption.text == AuraQuips.END[0] and not speaker._john.playing)
	speaker._caption.hide()
	settings.set_value("voice_lines", true)
	studio._data.voice = {"subtitles": false, "aura_start": false, "disabled_lines": AuraQuips.END}
	events.one_liner_said.emit(player, AuraQuips.START[0])
	assert(not speaker._john.playing)
	assert(AuraQuips.new().pick(false) == "")
	events.one_liner_said.emit(player, AuraQuips.EXPLOSION[0])
	assert(not speaker._caption.visible and speaker._john.playing)
	speaker._hush()
	await create_timer(0.15).timeout
	print("PASS Studio mix, routing, quip selection, captions and mute")
	quit()
