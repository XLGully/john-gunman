extends SceneTree
## Pictures of the kit. Needs a renderer.
##   godot --path . -s res://tests/kit_shots.gd -- --out=DIR            example levels
##   godot --path . -s res://tests/kit_shots.gd -- --thumbs             editor panel thumbnails

const LV := "res://world/kit/levels/"
## level -> [name, camera position, look-at]
const VIEWS := {
	"01_cern_entrance": [["plaza", Vector3(12, 3.2, -2), Vector3(-4, 1.5, -20)], ["reception", Vector3(9, 4.5, -34), Vector3(-2, 1.5, -48)], ["dome", Vector3(0, 2.2, -65), Vector3(0, 6, -78)]],
	"02_metro": [["station", Vector3(7.5, 3.4, -18.5), Vector3(-3, 1.5, -36)], ["tunnel", Vector3(-1, 2, -49), Vector3(0.5, 1.6, -62)]],
	"03_laser_lab": [["white", Vector3(0, 2.1, -2), Vector3(0, 1.7, -20)], ["lasers", Vector3(-1.5, 1.8, -46), Vector3(0, 1.6, -60)], ["tanks", Vector3(6, 7, -74), Vector3(-4, 1, -92)], ["blades", Vector3(1, 1.8, -102), Vector3(0, 1.8, -114)]],
	"04_gangways": [["room", Vector3(10.5, 9.5, -14), Vector3(-5, 2, -42)], ["ropes", Vector3(-10, 5.8, -24), Vector3(-9, 5.5, -40)]],
	"05_grind_down": [["hex", Vector3(0, 2.1, -1), Vector3(0, 2.3, -20)], ["stairs", Vector3(1.4, 1.6, -58), Vector3(0, -9, -88)], ["bottom", Vector3(0, -12, -86), Vector3(0, -15, -110)]],
	"06_hollow_mountain": [["dig", Vector3(8, 3, -14), Vector3(-5, 1.5, -32)], ["cavern_floor", Vector3(25, 3.0, -52), Vector3(60, 7, -48)], ["cavern_high", Vector3(30, 15.5, -33), Vector3(62, 2, -56)]],
	"09_splash_course": [["overview", Vector3(16, 13, -3), Vector3(-3, -2, -40)], ["spinner", Vector3(0, 2.2, -13), Vector3(0, 0.8, -30)], ["plank", Vector3(-5, 4, -33), Vector3(1, 0, -54)], ["grind", Vector3(17, 2.4, -8), Vector3(19, 1, -40)]],
	"10_magnet_shaft": [["first_swing", Vector3(-6, 2.4, -10), Vector3(-5, 3, -34)], ["ledge", Vector3(-9, 2.6, -35.5), Vector3(8, 0, -46)], ["high", Vector3(13, 20, -20), Vector3(-6, 0, -62)]],
	"11_throne_room": [["balcony", Vector3(0, 6.4, -31), Vector3(0, 1.8, -68)], ["throne", Vector3(4, 2.4, -58), Vector3(-1, 3, -76)], ["stairs", Vector3(-3, 3.2, -66), Vector3(2, 3.4, -34)]],
	"07_collider_chamber": [["front", Vector3(0, 3.4, -26), Vector3(0, 4.0, -52)], ["catwalk", Vector3(17, 8.2, -32), Vector3(-5, 2.5, -56)]],
}
var _out := "user://kit_shots"


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	if OS.get_cmdline_user_args().has("--thumbs"):
		await _thumbs()
	else:
		DirAccess.make_dir_recursive_absolute(_out)
		var only := ""
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("--only="):
				only = a.trim_prefix("--only=")
		for id: String in VIEWS:
			if only == "" or only.split(",").has(id.left(2)):
				await _level(id)
	quit()


func _wait(n: int) -> void:
	for i in range(n):
		await process_frame


func _level(id: String) -> void:
	root.get_node("RunState").set("level_id", LV + id + ".tscn")
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	m.get("hud").set("visible", false)
	var cam := Camera3D.new()
	cam.fov = 75
	root.add_child(cam)
	cam.current = true
	for v: Array in VIEWS[id]:
		cam.look_at_from_position(v[1], v[2])
		await _wait(14)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [_out, id, v[0]], 0.88)
	cam.free()
	m.free()
	await _wait(2)


## Copy of a mesh without the triangles above y (above the stair line for sloped pieces).
func _cut(m: Mesh, y: float, sloped: bool) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in range(m.get_surface_count()):
		var a := m.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var keep := [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
		for i in range(0, v.size(), 3):
			var mid := (v[i] + v[i + 1] + v[i + 2]) / 3.0
			if mid.y - (mid.z * 0.5 if sloped else 0.0) < y:
				for k in range(3):
					keep[0].append(v[i + k])
					keep[1].append(a[Mesh.ARRAY_NORMAL][i + k])
					keep[2].append(a[Mesh.ARRAY_COLOR][i + k])
		if keep[0].is_empty():
			continue
		var b: Array = []
		b.resize(Mesh.ARRAY_MAX)
		b[Mesh.ARRAY_VERTEX] = keep[0]
		b[Mesh.ARRAY_NORMAL] = keep[1]
		b[Mesh.ARRAY_COLOR] = keep[2]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		out.surface_set_material(out.get_surface_count() - 1, m.surface_get_material(s))
	return out


func _thumbs() -> void:
	(load("res://world/kit/kit_piece.gd") as GDScript).set("force_previews", true)
	var cat: GDScript = load("res://world/kit/kit_catalog.gd")
	var rows: Dictionary = cat.get_script_constant_map()["ROWS"]
	root.size = Vector2i(256, 256)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.17, 0.19, 0.23)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.85, 1.0)
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 35
	root.add_child(cam)
	cam.current = true
	for c: String in rows:
		for r: Array in rows[c]:
			var p: MeshInstance3D = (load("res://world/kit/pieces/%s.tscn" % r[0]) as PackedScene).instantiate()
			root.add_child(p)
			if c == "Tunnels" or c == "Rooms":  # open the ends and lift the lid
				p.set("snap_state", PackedInt32Array([1, 1]) if c == "Rooms" else PackedInt32Array([1, 1, 1, 1]))
				p.call("rebuild")
				p.mesh = _cut(p.mesh, 3.4 if c == "Tunnels" else p.mesh.get_aabb().end.y * 0.55, r[0] == "tunnel_stairs")
			var b := p.mesh.get_aabb() if p.mesh != null else AABB(Vector3.ONE * -1, Vector3.ONE * 2)
			var rad := b.size.length() * 0.5
			var dir := Vector3(0.75, 0.75, 0.9).normalized()
			cam.look_at_from_position(b.get_center() + dir * rad * 3.0, b.get_center())
			await _wait(4)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://addons/level_kit/thumbs/%s.png" % r[0])
			p.free()
