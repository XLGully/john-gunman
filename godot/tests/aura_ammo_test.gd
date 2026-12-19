extends SceneTree
## Pure Aura means unlimited ammo on every weapon, for the player who has it and nobody else.
##   godot --headless --path . -s res://tests/aura_ammo_test.gd
## Prints AURA AMMO TEST: PASS / FAIL.

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _ticks(n: int) -> void:
	for i in range(n):
		await physics_frame


func _run() -> void:
	await process_frame
	root.get_node("RunState").set("level_id", "res://world/kit/levels/01_cern_entrance.tscn")
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	await _ticks(20)
	var p: Node = main.get("local_player")
	var other: Node = main.call("spawn_player", 2, p.get("global_position") + Vector3(2, 0, 0), false)
	await _ticks(5)
	for who: Node in [p, other]:
		who.set("god_mode", true)
		who.set("has_grenade_launcher", true)
		who.get("grenade_launcher").call("give_full")
	var gl: Node = p.get("grenade_launcher")
	var gun: Node = p.get("m60")
	var aura: Node = p.get("aura")

	# worst case: launcher in hand, its drum mid-reload, and the M60 left on an empty belt
	p.call("_equip", "gl")
	gun.set("belt", 0)
	gl.set("in_drum", 0)
	gl.set("reserve", 6)
	gl.set("_reload_t", 60.0)
	aura.set("meter", aura.call("capacity"))
	_check(bool(p.call("try_activate_aura")), "aura starts")
	await _ticks(3)
	_check(not gl.call("is_reloading") and int(gl.get("in_drum")) > 0, "a launcher caught mid-reload is ready at once")

	var drum := int(gl.get("in_drum"))
	for i in range(8):
		gl.call("_fire")
	_check(int(gl.get("in_drum")) == drum and bool(p.get("has_grenade_launcher")), "eight grenades cost nothing")
	p.call("_equip", "m60")
	var belt := int(gun.get("belt"))
	p.set("force_fire", true)
	await _ticks(40)
	p.set("force_fire", false)
	_check(bool(aura.call("is_active")) and int(gun.get("belt")) == belt and belt == int(gun.call("belt_size")), "the M60's belt stays full while firing (%d)" % belt)

	var theirs: Node = other.get("grenade_launcher")
	var had := int(theirs.get("in_drum"))
	theirs.call("_fire")
	_check(int(theirs.get("in_drum")) == had - 1, "a teammate without aura still pays for his shot")
	print("AURA AMMO TEST: %s" % ("PASS" if _fails == 0 else "FAIL"))
	quit(0 if _fails == 0 else 1)
