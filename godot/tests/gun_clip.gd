extends SceneTree
## Measures how far the held gun cuts into the hero, per pose and steroid stage.
##   godot --headless --path . -s res://tests/gun_clip.gd
## Bakes the posed body mesh and tests points on the gun against it (the right hand is
## allowed to touch). Prints the deepest cut and which bone it is in. GUN CLIP: PASS / FAIL.

const MAX_CUT_M := 0.03  ## his wrist brushes the receiver when aiming steeply down

var _p: Node
var _model: Node
var _fails := 0
var _pts := PackedVector3Array()
var _sum := 0.0
var _sk_xf := Transform3D()
var _gun_xf := Transform3D()
var _poses: Array[Transform3D] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(200, 1, 200)
	cs.shape = bs
	cs.position.y = -0.5
	floor_body.add_child(cs)
	world.add_child(floor_body)
	_p = (load("res://player/player.gd") as GDScript).new()
	_p.set("require_mouse_capture", false)
	_p.set("input_enabled", false)
	_p.set("god_mode", true)
	world.add_child(_p)
	await _frames(20)
	_model = _p.get("model")
	var quick := OS.get_cmdline_user_args().has("--quick")
	for stage: int in ([0, 4] if quick else [0, 1, 2, 3, 4]):
		_model.call("set_stage", stage, false)
		await _frames(5)
		for a in OS.get_cmdline_user_args():  # try other hold numbers: --set=tuck:-0.07,-0.33,0.2
			if a.begins_with("--set="):
				var kv := a.substr(6).split(":")
				var f := kv[1].split_floats(",")
				(_model.call("get_rig") as Node).set(kv[0], Vector3(f[0], f[1], f[2]) if f.size() == 3 else Vector2(f[0], f[1]))
		for pose: Array in [
			["idle", Vector3(0, 1.4, -12)], ["up", Vector3(0, 9, -9)], ["down", Vector3(0, -3, -5)],
			["right", Vector3(9, 1.2, -8)], ["left", Vector3(-9, 1.2, -8)]]:
			await _aim(pose[1], 25)
			await _measure(stage, pose[0])
		# sweeping: the arm leads the body
		for s: float in [1.0, -1.0]:
			await _aim(Vector3(0, 1.4, -12), 25)
			await _aim(Vector3(12 * s, 1.4, -3), 4)
			await _measure(stage, "sweep_right" if s > 0.0 else "sweep_left")
		await _aim(Vector3(0, 1.4, -12), 25)
		_p.set("force_fire", true)
		for i in range(3):
			await _frames(9)
			await _measure(stage, "fire_%d" % i)
		_p.set("force_fire", false)
		await _frames(20)
		for d: Array in [["walk", Vector3(0, 0, -1)], ["strafe_l", Vector3(-1, 0, 0)], ["strafe_r", Vector3(1, 0, 0)], ["back", Vector3(0, 0, 1)]]:
			_p.set("bot_move_dir", d[1])
			await _frames(15)
			for i in range(3):
				await _frames(6)
				await _measure(stage, "%s_%d" % [d[0], i])
		_p.set("input_enabled", true)
		Input.action_press("sprint")
		_p.set("bot_move_dir", Vector3(0, 0, -1))
		await _frames(25)
		for i in range(3):
			await _frames(5)
			if not _p.get("sprinting"):
				print("NOT SPRINTING")
				_fails += 1
			await _measure(stage, "sprint_%d" % i)
		Input.action_release("sprint")
		_p.set("input_enabled", false)
		_p.set("bot_move_dir", Vector3.ZERO)
		await _frames(25)
		for m: Array in [[3, "slide"], [1, "grind"], [2, "swing"]]:
			_model.set("pose_override", m[0])
			await _frames(20)
			await _measure(stage, m[1])
		_model.set("pose_override", -1)
		await _frames(20)
		# aura: gun feel settles in real time, the stage grows the body
		var aura: Node = _p.get("aura")
		aura.set("meter", 99999.0)
		_p.call("try_activate_aura")
		_p.set("force_fire", true)
		await _frames(30)
		await _measure(stage, "aura_fire")
		_p.set("force_fire", false)
		aura.call("force_end") if aura.has_method("force_end") else null
		await _frames(10)
	print("total %.0f mm" % (_sum * 1000.0))
	print("GUN CLIP: %s" % ("PASS" if _fails == 0 else "FAIL (%d poses cut deeper than %.0f mm)" % [_fails, MAX_CUT_M * 1000.0]))
	quit(0 if _fails == 0 else 1)


func _aim(at: Vector3, n: int) -> void:
	var pos: Vector3 = (_p as Node3D).global_position
	for i in range(n):
		_p.call("look_at_point", pos + at)
		await physics_frame
	await process_frame


func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame
	await process_frame


## Points spread over the gun's surface (gun space), one per 3 cm cell.
func _gun_points() -> PackedVector3Array:
	if not _pts.is_empty():
		return _pts
	var gun: Node3D = _p.get("m60")
	var inv := gun.global_transform.affine_inverse()
	var seen := {}
	for n in gun.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or not String(mi.name).begins_with("boar60"):
			continue
		var f := mi.mesh.get_faces()
		for i in range(0, f.size(), 3):
			var steps := clampi(ceili(maxf(f[i].distance_to(f[i + 1]), maxf(f[i].distance_to(f[i + 2]), f[i + 1].distance_to(f[i + 2]))) / 0.03), 1, 20)
			for u in range(steps + 1):
				for v in range(steps + 1 - u):
					var q := f[i] + (f[i + 1] - f[i]) * (float(u) / steps) + (f[i + 2] - f[i]) * (float(v) / steps)
					q = inv * (mi.global_transform * q)
					var key := (q / 0.03).round()
					if q.z > -0.35 and not seen.has(key):
						seen[key] = true
						_pts.append(q)
	return _pts


func _measure(stage: int, pose: String) -> void:
	var rig: Node = _model.call("get_rig")
	var sk: Skeleton3D = rig.call("get_skeleton")
	# the animated pose only exists while the rig runs: snapshot it there
	_poses.clear()
	var grab := func() -> void:
		_poses.clear()
		_sk_xf = sk.global_transform
		_gun_xf = rig.get("gun_xf")
		for i in range(sk.get_bone_count()):
			_poses.append(sk.get_bone_global_pose(i))
	rig.connect("modification_processed", grab)
	while _poses.is_empty():
		await process_frame
	rig.disconnect("modification_processed", grab)
	var tris := PackedVector3Array()
	var tri_bone := PackedInt32Array()
	for n in sk.get_parent().find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.skin == null or mi.mesh == null:
			continue
		var binds: Array[Transform3D] = []
		var bind_bone := PackedInt32Array()
		for i in range(mi.skin.get_bind_count()):
			var b := mi.skin.get_bind_bone(i)
			if b < 0:
				b = sk.find_bone(mi.skin.get_bind_name(i))
			bind_bone.append(b)
			binds.append(_sk_xf * _poses[b] * mi.skin.get_bind_pose(i))
		for s in range(mi.mesh.get_surface_count()):
			var a := mi.mesh.surface_get_arrays(s)
			var src := a
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var bones: PackedInt32Array = src[Mesh.ARRAY_BONES]
			var ws: PackedFloat32Array = src[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / v.size()
			var posed := PackedVector3Array()
			posed.resize(v.size())
			for i in range(v.size()):
				var q := Vector3.ZERO
				for j in range(per):
					if ws[i * per + j] > 0.0:
						q += (binds[bones[i * per + j]] * v[i]) * ws[i * per + j]
				posed[i] = q
			var cnt := idx.size() if idx.size() > 0 else v.size()
			for i in range(cnt):
				var k := idx[i] if idx.size() > 0 else i
				tris.append(posed[k])
				if i % 3 == 0:
					var best := 0
					for j in range(per):
						if ws[k * per + j] > ws[k * per + best]:
							best = j
					tri_bone.append(bind_bone[bones[k * per + best]])
	var worst := 0.0
	var where := "-"
	var local := Vector3.ZERO
	# gun and body from the same instant: the IK's own gun frame, not last frame's node
	var gun_xf: Transform3D = _sk_xf * _gun_xf
	for lp in _gun_points():
		if lp.length() < 0.1:  # the pistol grip, in his fist
			continue
		var pt := gun_xf * lp
		var near := INF
		var nb := -1
		# inside only if every ray agrees: one ray grazing an edge miscounts
		var inside := true
		for dir: Vector3 in [Vector3(0.31, 0.87, 0.38), Vector3(-0.57, 0.23, 0.79), Vector3(0.11, -0.64, -0.76)]:
			var hits := 0
			for t in range(0, tris.size(), 3):
				if Geometry3D.ray_intersects_triangle(pt, dir, tris[t], tris[t + 1], tris[t + 2]) != null:
					hits += 1
			if hits % 2 == 0:
				inside = false
				break
		if not inside:
			continue
		for t in range(0, tris.size(), 3):
			var m := (tris[t] + tris[t + 1] + tris[t + 2]) / 3.0
			var d := minf(minf(pt.distance_to(tris[t]), pt.distance_to(m)), minf(pt.distance_to(tris[t + 1]), pt.distance_to(tris[t + 2])))
			if d < near:
				near = d
				nb = tri_bone[t / 3]
			if absf(Plane(tris[t], tris[t + 1], tris[t + 2]).distance_to(pt)) < near:
				var q := Geometry3D.get_closest_point_to_segment(pt, tris[t], tris[t + 1])
				near = minf(near, pt.distance_to(q))
		var bn := sk.get_bone_name(nb) if nb >= 0 else "?"
		if bn == "Hand_R":
			continue
		if near > worst:
			worst = near
			where = bn
			local = lp
	var bad := worst > MAX_CUT_M
	if bad:
		_fails += 1
	_sum += maxf(worst - 0.005, 0.0)
	var g := _gun_xf
	var chest := _poses[sk.find_bone("Chest")].origin
	print("stage %d %-12s cut %3.0f mm in %-11s at gun %s  grip-chest %.2f %s" % [stage, pose, worst * 1000.0, where, local.snapped(Vector3.ONE * 0.01), Vector2(g.origin.x - chest.x, g.origin.z - chest.z).length(), "  <<" if bad else ""])
