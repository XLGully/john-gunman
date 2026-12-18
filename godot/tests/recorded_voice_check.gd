extends SceneTree
## Run with the voice pack installed, after importing the project.


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var scene := load("res://main.tscn") as PackedScene
	var game = scene.instantiate()
	root.add_child(game)
	current_scene = game
	var john: Node = game.local_player
	var speaker = game.get_node("HypeAnnouncer")
	var count := 0
	for pool in [AuraQuips.START, AuraQuips.END, AuraQuips.EXPLOSION]:
		for line in pool:
			var clip := AuraQuips.recording(line)
			if line.contains("thermodynamics"):
				assert(clip == null)
				continue
			assert(clip != null and clip.get_length() > 0.5)
			root.get_node("Events").one_liner_said.emit(john, line)
			assert(speaker._john.stream == clip and speaker._john.playing)
			count += 1
	assert(count == 67)
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_F3
	speaker._unhandled_input(key)
	assert(not speaker._john.playing)
	var q := AuraQuips.new()
	assert(q.blast_line("bullet", 0).is_empty())
	assert(q.blast_line("grenade", 0) in q.EXPLOSION)
	assert(q.blast_line("prop", 11999).is_empty())
	assert(q.blast_line("explosive_tip", 12000) in q.EXPLOSION)
	assert(paused)
	game._start_selected("original")
	await process_frame
	var intro = game.get_child(-1)
	assert(intro.audio.playing and intro.audio.stream.get_length() > 169.0)
	intro.audio.seek(6.5)
	await create_timer(0.15).timeout
	assert(intro.caption.text.contains("Anabolian"))
	key.keycode = KEY_ESCAPE
	intro._input(key)
	await scene_changed
	assert(not paused and current_scene.get_node_or_null("Players") != null)
	assert(root.get_node("RunState").level_id == "original")
	print("PASS 67 clips, mute, explosion cooldown, briefing captions, skip and CERN start")
	quit()
