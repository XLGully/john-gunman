extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	var hud = game.find_children("*", "Hud", true, false)[0]
	var speaker = game.get_node("HypeAnnouncer")
	var events = root.get_node("Events")
	speaker._muted = true
	for message in ["PA: Test", "LULL - regroup", "SUPA ACTION", "FIVE TIMES DEADLY"]:
		events.hud_message.emit(null, message, 5.0)
		events.medal_earned.emit(game.local_player, message, false)
		for label in hud.find_children("*", "Label", true, false):
			assert(not label.text.contains(message))
	events.reload_beat.emit(game.local_player, "perfect")
	assert(hud._reload_label.text == "PERFECT RELOAD")
	for streak in range(1, 51):
		speaker._show_t = 0
		events.combo_changed.emit(game.local_player, streak, 5.0)
		assert((speaker._show_t > 0) == (streak in [5,10,20,30,40,50]))
		if speaker._show_t > 0:
			assert(speaker._icon.texture != null)
			print(streak, " ", speaker._label.text)
	print("PASS reload, six medals, central text suppression")
	quit()
