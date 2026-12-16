extends SceneTree
## Rebuilds pieces/*.tscn from KitCatalog, and (with --levels) the example levels.
##   godot --headless --path godot -s res://world/kit/tools/build_kit.gd [-- --levels]
## --levels overwrites every example level; --levels=09,11 only those. Check first that the
## director has not edited them by hand.

var _done := false


func _process(_d: float) -> bool:
	if _done:
		return true
	_done = true
	# loaded late: kit scripts use autoloads, which register after -s scripts compile
	var b: Node = (load("res://world/kit/tools/example_levels.gd") as GDScript).new()
	root.add_child(b)
	b.call("build_pieces")
	for a: String in OS.get_cmdline_user_args():
		if a == "--levels":
			b.call("build_levels", "")
		elif a.begins_with("--levels="):
			b.call("build_levels", a.trim_prefix("--levels="))
	quit(0)
	return true
