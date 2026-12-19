extends SceneTree
## Plays the augment card screen on a bare stage and checks it with real mouse events. Needs a
## renderer (not --headless):  godot --path . -s res://tests/card_shots.gd -- --out=C:/some/dir
## Saves the opening, hover, reroll and click for every suit, plus a sheet of all pictograms.
## Prints CARD SHOTS: PASS / FAIL.

var _out := "user://card_shots"
var _fails: Array[String] = []
var _picked: Array[String] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	root.mouse_passthrough = true  # the real mouse must not join in
	await process_frame
	var bg := ColorRect.new()  # loud backdrop: anything see-through shows
	bg.color = Color(0.1, 0.9, 0.5)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var rs := root.get_node("RunState")
	var ev := root.get_node("Events")
	ev.connect("upgrade_picked", func(id: String) -> void: _picked.append(id))
	var hud: Node = (load("res://ui/hud.gd") as GDScript).new()
	root.add_child(hud)
	await _wait(0.3)
	var deck: Control = hud.get("_deck")
	var pool: Object = rs.get("pool")
	var sets := [["main_character", "heavy_barrel", "kneepads"], ["headliner", "thick_skin", "showman"]]
	for s in range(4):
		var offer: Array[Dictionary] = []
		for id: String in sets[mini(s / 3, 1)]:
			offer.append(pool.call("find", id))
		rs.get("picked").clear()
		rs.get("picked").assign(["heavy_barrel", "kneepads", "kneepads", "headliner", "headliner"])
		rs.set("picks_left", 1)
		rs.get("current_offer").assign(offer)
		rs.get("rerolls").assign([1, 1, 1])
		var began := Time.get_ticks_msec()
		ev.emit_signal("upgrade_offered", offer)
		_check(hud.call("is_picking_upgrade"), "screen opens")
		if s == 0:
			var frames: Array[Image] = []  # keep them in memory: saving would stall the animation
			var worst := 0
			var last := Time.get_ticks_msec()
			while Time.get_ticks_msec() - began < 1400:
				await RenderingServer.frame_post_draw
				worst = maxi(worst, Time.get_ticks_msec() - last)
				if Time.get_ticks_msec() - began >= frames.size() * 85:
					frames.append(root.get_texture().get_image())
				last = Time.get_ticks_msec()
			print("  slowest frame of the first opening: %d ms" % worst)
			for k in range(frames.size()):
				frames[k].save_png("%s/open_%02d.png" % [_out, k])
		var at: Vector2 = _card(deck, s % 3)
		if s > 0:
			await _wait(0.4)
			await _click(at)  # still being dealt: must not count
		await _wait(1.3)
		if _picked.size() > s:
			_fails.append("a click during the deal picked a card")
			break
		await _move(at + Vector2(30, 40))
		await _wait(0.35)
		await _shot("hover_%d" % s)
		if s == 1:
			var before: Array = rs.get("current_offer").duplicate()
			await _click(_reroll(deck, 0))
			await _wait(0.12)
			await _shot("reroll_mid")
			await _wait(0.9)
			await _shot("reroll_done")
			var after: Array = rs.get("current_offer")
			_check(after[0] != before[0] and after[1] == before[1] and after[2] == before[2], "reroll icon swaps only its card")
			await _click(_reroll(deck, 0))
			await _wait(0.2)
			_check(rs.get("current_offer")[0] == after[0], "a used reroll does nothing")
		var want := str(rs.get("current_offer")[s % 3]["id"])
		await _click(at)
		_check(_picked.size() == s + 1 and _picked[-1] == want, "click picks %s (got %s)" % [want, _picked])
		_check(not hud.call("is_picking_upgrade"), "play resumes at once")
		var burst: Array[Image] = []
		for k in range(16):
			await _wait(0.03)
			await RenderingServer.frame_post_draw
			burst.append(root.get_texture().get_image())
		for k in range(burst.size()):
			burst[k].save_png("%s/click_%d_%d.png" % [_out, s, k])
		await _wait(1.0)
		_check(not deck.visible, "screen is gone afterwards")
	# two picks in a row: the second offer waits for the first send-off
	rs.call("offer_upgrades")
	rs.set("picks_left", 2)
	await _wait(1.5)
	await _click(_card(deck, 0))
	await _wait(2.2)
	_check(hud.call("is_picking_upgrade") and deck.visible, "a second pick deals a new hand")
	rs.call("pick_upgrade", str(rs.get("current_offer")[0]["id"]))
	await _wait(1.0)
	_check(not deck.visible and not hud.call("is_picking_upgrade"), "and closes after it")
	# narrow splitscreen view
	root.size = Vector2i(800, 900)
	await _wait(0.2)
	rs.call("offer_upgrades")
	await _wait(1.5)
	await _shot("narrow")
	root.size = Vector2i(1600, 900)
	hud.queue_free()
	await _sheet(pool)
	for f in _fails:
		print("  FAIL ", f)
	print("CARD SHOTS: ", "PASS" if _fails.is_empty() else "FAIL", "  ", _out)
	quit(0 if _fails.is_empty() else 1)


## Every card, face up, at half size.
func _sheet(pool: Object) -> void:
	var dark := ColorRect.new()
	dark.color = Color("12161c")
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dark)
	var cards: Array = pool.get("cards")
	for i in range(cards.size()):
		var c: Control = (load("res://ui/augment_card.gd") as GDScript).new()
		dark.add_child(c)
		c.call("setup", cards[i], 1)
		c.set("face_up", true)
		c.pivot_offset = Vector2.ZERO
		c.scale = Vector2(0.5, 0.5)
		c.position = Vector2(20 + (i % 10) * 157, 25 + (i / 10) * 290)
	await _wait(0.2)
	await _shot("sheet")


func _card(deck: Control, i: int) -> Vector2:
	var row: Control = deck.get("_row")
	return row.get_global_transform() * Vector2(150 + i * 334, 418)


func _reroll(deck: Control, i: int) -> Vector2:
	var row: Control = deck.get("_row")
	return row.get_global_transform() * Vector2(150 + i * 334, 686)


func _move(at: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	root.push_input(m)
	await process_frame


func _click(at: Vector2) -> void:
	await _move(at)
	for down: bool in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = down
		b.position = at
		b.global_position = at
		root.push_input(b)
		await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _shot(shot: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, shot])


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails.append(what)
