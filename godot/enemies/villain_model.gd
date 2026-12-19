class_name VillainModel
extends Node3D
## Rigged low-poly villain body (art/villains/build_villains.py): black-uniform henchmen
## in three hats, the olive captain, the General and his mutant form. Same 19-bone
## skeleton as the hero, so the procedural CommandoRig (as VillainRig) animates them:
## walk / run with stride synced to ground speed, hips turning into strafes, aim IK with
## the AK shouldered two-handed or the pistol out at arm's length, recoil, hit snaps.
## The owner (Henchman / GeneralBoss) calls drive() each physics frame and fires
## on_shot() / on_hit(). Faces and uniforms are painted vertex colour; one shared
## dithered material with per-instance flash and glow.

const ART_DIR := "res://art/villains/"
const META_PATH := "res://art/villains/villains_meta.json"
const SHADER_PATH := "res://enemies/villain_dither.gdshader"
const HENCHMAN_KINDS: Array[String] = ["henchman_cap", "henchman_helmet", "henchman_ushanka"]

# Presentation constants (animation feel, not gameplay numbers).
const STRIDE_WALK_M := 2.2
const STRIDE_RUN_M := 3.2
const RECOIL_DECAY := 12.0
const FLASH_DECAY := 9.0
const KICK_DECAY := 10.0
const LOD_NEAR_M := 14.0
const LOD_FAR_M := 28.0
const STRAFE_TURN := 0.5

static var _meta: Dictionary = {}
static var _mat: ShaderMaterial
static var _scenes: Dictionary = {}
static var _medal_mats: Dictionary = {}

var kind := "henchman_cap"
var weapon := "ak"           ## "ak", "pistol" or "" (bare hands)
var skeleton: Skeleton3D
var rig: VillainRig
var meshes: Array[MeshInstance3D] = []
var gun: Node3D
var muzzle: Marker3D
var medal_rack: Node3D
var height := 1.86
var left_hand: Node3D   ## follows the left hand bone (palm)
var right_hand: Node3D  ## follows the right hand bone (palm)

var _inst: Node3D
var _phase := 0.0
var _move_k := 0.0
var _run_k := 0.0
var _strafe := 0.0
var _recoil := 0.0
var _rounds_fired := 0
var _mag_swap := 0.0
var _flash := 0.0
var _glow := 0.0
var _kick := Vector3.ZERO
var _t := 0.0


## Call before add_child. kind: a key of villains_meta.json "chars".
func setup(k: String, w: String) -> void:
	kind = k
	weapon = w


static func random_henchman_kind() -> String:
	return HENCHMAN_KINDS[randi() % HENCHMAN_KINDS.size()]


static func meta() -> Dictionary:
	if _meta.is_empty():
		var f := FileAccess.open(META_PATH, FileAccess.READ)
		if f != null:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_meta = d
	return _meta


static func char_meta(k: String) -> Dictionary:
	return ((meta().get("chars", {}) as Dictionary).get(k, {})) as Dictionary


static func shared_material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load(SHADER_PATH) as Shader
	return _mat


static func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path) as PackedScene
	return _scenes[path]


func _ready() -> void:
	var cm := char_meta(kind)
	height = float(cm.get("height", 1.86))
	var ps := _scene(ART_DIR + kind + ".glb")
	_inst = ps.instantiate() if ps != null else Node3D.new()
	add_child(_inst)
	for n in _inst.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.material_override = shared_material()
		mi.custom_aabb = AABB(Vector3(-2, -1, -2) * height * 0.6, Vector3(4, 3, 4) * height * 0.6)
		meshes.append(mi)
	var sks := _inst.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		push_error("VillainModel: %s has no skeleton" % kind)
		return
	skeleton = sks[0] as Skeleton3D
	rig = VillainRig.new()
	skeleton.add_child(rig)
	rig.setup(skeleton)
	_apply_hold_style()
	left_hand = _hand_attach("Hand_L")
	right_hand = _hand_attach("Hand_R")
	if weapon != "":
		_attach_gun()
	if kind == "general" or kind == "boss":
		_build_medals(cm)


func _apply_hold_style() -> void:
	match weapon:
		"ak":  # shouldered, both hands on the rifle
			rig.hold_reach = 0.78
			rig.hold_drop = 0.3
			rig.hold_out = -0.9
			rig.hold_pitch_share = 0.8
			rig.support_w = 1.0
			rig.support_local = Vector3(0.0, -0.01, -0.12)  # rear of the handguard: these arms are short
		"pistol":  # arm out, the other hand at the belt
			rig.hold_reach = 0.97
			rig.hold_drop = 0.04
			rig.hold_out = 0.06
			rig.hold_pitch_share = 1.0
		_:
			rig.aim_w = 0.0


func _hand_attach(bone: String) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.name = bone + "Attach"
	skeleton.add_child(ba)
	ba.bone_name = bone
	var a := Node3D.new()
	a.transform = rig.gun_socket_local(bone.right(1))
	ba.add_child(a)
	return a


func _attach_gun() -> void:
	var ba := BoneAttachment3D.new()
	ba.name = "GunHand"
	skeleton.add_child(ba)
	ba.bone_name = "Hand_R"
	var sock := Node3D.new()
	sock.name = "GunSocket"
	sock.transform = rig.gun_socket_local("R")
	ba.add_child(sock)
	var ps := _scene(ART_DIR + weapon + ".glb")
	gun = ps.instantiate() if ps != null else Node3D.new()
	sock.add_child(gun)
	for n in gun.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_override = shared_material()
		meshes.append(n as MeshInstance3D)
	muzzle = Marker3D.new()
	var wm: Variant = ((meta().get("weapons", {}) as Dictionary).get(weapon, {}) as Dictionary).get("muzzle")
	muzzle.position = _v3(wm) if wm is Array else Vector3(0, 0.07, -0.6)
	gun.add_child(muzzle)


static func _v3(a: Variant) -> Vector3:
	var arr := a as Array
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


# ------------------------------------------------------------------ per frame
## velocity: world, aim_point: world. Call every physics frame from the owner.
func drive(delta: float, velocity: Vector3, aim_point: Vector3, has_aim: bool, sprint: bool = false) -> void:
	if rig == null:
		return
	_t += delta
	var vh := Vector3(velocity.x, 0.0, velocity.z)
	var speed := vh.length()
	_move_k = move_toward(_move_k, clampf(speed / 1.6, 0.0, 1.0), delta * 5.0)
	_run_k = move_toward(_run_k, 1.0 if sprint or speed > 3.6 else 0.0, delta * 4.0)
	_phase = fmod(_phase + TAU * speed * delta / lerpf(STRIDE_WALK_M, STRIDE_RUN_M, _run_k), TAU)
	var local_v := skeleton.global_basis.orthonormalized().inverse() * vh
	var mdir := local_v.normalized() if local_v.length_squared() > 0.01 else Vector3.FORWARD
	var strafe_target := -STRAFE_TURN * mdir.x * (1.0 if mdir.z <= 0.1 else -1.0) * _move_k
	_strafe = lerpf(_strafe, strafe_target, minf(1.0, delta * 8.0))
	_recoil *= exp(-RECOIL_DECAY * delta)
	_kick = _kick * exp(-KICK_DECAY * delta)
	if _flash > 0.0:
		_flash = maxf(_flash - delta * FLASH_DECAY, 0.0)
		_set_param("flash", _flash)
	if _mag_swap > 0.0:
		_mag_swap = maxf(0.0, _mag_swap - delta / 0.46)
		var k := 1.0 - _mag_swap
		var tuck := smoothstep(0.08, 0.36, k) - smoothstep(0.72, 1.0, k)
		var reach := smoothstep(0.38, 0.62, k) - smoothstep(0.74, 1.0, k)
		_apply_hold_style()
		rig.hold_drop += tuck * 0.46
		rig.hold_reach -= tuck * 0.34
		rig.support_w = reach + (1.0 - tuck if weapon == "ak" else 0.0)
		rig.support_local = Vector3(0.0, -0.01, -0.12).lerp(Vector3(0.0, -0.09 if weapon == "pistol" else -0.17, 0.0 if weapon == "pistol" else -0.09), reach)
	rig.aim_global = aim_point
	rig.has_aim = has_aim
	if weapon != "":
		rig.aim_w = move_toward(rig.aim_w, 1.0 if has_aim else 0.35, delta * 4.0)
	rig.phase = _phase
	rig.move_k = _move_k
	rig.run_k = _run_k
	rig.move_dir = mdir
	rig.hips_yaw = _strafe
	rig.t = _t
	rig.recoil = _recoil
	rig.recoil_m = 0.06
	rig.recoil_pitch = deg_to_rad(7.0)
	rig.hit_kick = skeleton.global_basis.orthonormalized().inverse() * _kick
	_update_lod()


func _update_lod() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		rig.skip = 0
		return
	var d := cam.global_position.distance_to(global_position)
	rig.skip = 0 if d < LOD_NEAR_M else (1 if d < LOD_FAR_M else 2)


func on_shot() -> void:
	# Enemies have no ammo simulation. Fit a cosmetic swap between shots.
	_rounds_fired += 1
	if _rounds_fired % (7 if weapon == "pistol" else 30) == 0:
		_mag_swap = 1.0
	_recoil = minf(_recoil + 1.0, 1.6)


## push: world direction the hit shoves him (unit-ish); strength 0..1.
func on_hit(push: Vector3, strength: float = 1.0, flash: float = 1.0) -> void:
	_flash = maxf(_flash, flash)
	_set_param("flash", _flash)
	var p := Vector3(push.x, 0.0, push.z)
	if p.length_squared() > 0.0001:
		_kick += p.normalized() * 0.35 * strength


func set_glow(v: float) -> void:
	_glow = v
	_set_param("glow", v)


func muzzle_position() -> Vector3:
	if muzzle != null:
		return muzzle.global_position
	return global_position + Vector3.UP * height * 0.65


func bone_global(bone: String) -> Vector3:
	if skeleton == null:
		return global_position
	var i := skeleton.find_bone(bone)
	return skeleton.global_transform * skeleton.get_bone_global_pose(i).origin if i >= 0 else global_position


func _set_param(p: String, v: float) -> void:
	for mi in meshes:
		if is_instance_valid(mi):
			mi.set_instance_shader_parameter(p, v)


# ------------------------------------------------------------------ medals
## The General's medal rack (the board: 4 rows of ribbon bars, 7 hanging medals, 2 gold
## stars on his left chest, 6 star orders on the right, more on the belly). Separate tiny
## meshes so the jacket-rip can send them flying. The mutant keeps a smaller rack on the
## torn panel.
func _build_medals(cm: Dictionary) -> void:
	var ba := BoneAttachment3D.new()
	ba.name = "MedalChest"
	skeleton.add_child(ba)
	ba.bone_name = "Chest"
	var ml: Vector3 = _v3(cm.get("medal_l", [-0.12, 1.4, -0.2]))
	var root_to_sk := _rel_xf(skeleton, _inst).affine_inverse()
	medal_rack = Node3D.new()
	medal_rack.name = "MedalRack"
	medal_rack.transform = rig.rest_aligned_local("Chest", root_to_sk * ml)
	ba.add_child(medal_rack)
	var s := height / 2.07 * 1.35
	var boss := kind == "boss"
	var ribbon_cols := [Color(0.85, 0.1, 0.1), Color(0.95, 0.75, 0.15), Color(0.15, 0.35, 0.85), Color(0.1, 0.6, 0.3), Color(0.9, 0.9, 0.85)]
	var rows := 2 if boss else 4
	for r in range(rows):
		var n := 5 - (r % 2)
		for i in range(n):
			var c: Color = ribbon_cols[(r * 3 + i) % ribbon_cols.size()]
			_medal(Vector3((float(i) - n * 0.5 + 0.5) * 0.026 * s, (0.06 - r * 0.014) * s, 0.0), Vector3(0.024, 0.011, 0.006) * s, c)
	for i in range(3 if boss else 7):  # hanging medals: ribbon + gold disc
		var x := (float(i) - 3.0) * 0.019 * s
		_medal(Vector3(x, 0.0, 0.002), Vector3(0.012, 0.022, 0.004) * s, ribbon_cols[i % ribbon_cols.size()])
		_medal(Vector3(x, -0.022 * s, 0.004), Vector3(0.016, 0.016, 0.005) * s, Color(1.0, 0.8, 0.25), true)
	if boss:
		return
	for i in range(2):  # gold stars above the bars
		_medal(Vector3((-0.02 + i * 0.04) * s, 0.09 * s, 0.003), Vector3(0.02, 0.02, 0.005) * s, Color(1.0, 0.85, 0.3), true)
	for i in range(6):  # star orders on his right chest
		var p := Vector3((0.12 + (i % 2) * 0.05) * s, (0.06 - (i / 2) * 0.05) * s, 0.0)
		_medal(p, Vector3(0.026, 0.026, 0.006) * s, Color(0.95, 0.95, 0.9) if i % 2 == 0 else Color(0.95, 0.55, 0.15), true)
	for i in range(4):  # belly
		_medal(Vector3((-0.03 + (i % 2) * 0.08) * s, (-0.12 - (i / 2) * 0.05) * s, 0.01 * s), Vector3(0.022, 0.022, 0.006) * s, Color(0.95, 0.6, 0.2), true)


func _medal(pos: Vector3, size: Vector3, c: Color, star: bool = false) -> void:
	var mi := MeshInstance3D.new()
	var key := "%s%s" % [c.to_html(false), "s" if star else ""]
	if not _medal_mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.metallic = 0.7 if star else 0.0
		m.roughness = 0.35
		m.emission_enabled = star
		m.emission = c * 0.35
		_medal_mats[key] = m
	if star:
		var cyl := CylinderMesh.new()
		cyl.top_radius = size.x * 0.5
		cyl.bottom_radius = size.x * 0.5
		cyl.height = size.z
		cyl.radial_segments = 5 if size.x > 0.02 else 8
		cyl.rings = 0
		mi.mesh = cyl
		mi.rotation.x = PI * 0.5
	else:
		var b := BoxMesh.new()
		b.size = size
		mi.mesh = b
	mi.material_override = _medal_mats[key]
	mi.position = pos
	medal_rack.add_child(mi)


## Jacket rip: every medal on the rack becomes a tumbling rigid body flung outward.
func fling_medals(parent: Node, lifetime: float) -> void:
	if medal_rack == null:
		return
	var fwd := -global_basis.z
	for c in medal_rack.get_children():
		var mi := c as MeshInstance3D
		if mi == null:
			continue
		var xf := mi.global_transform
		var rb := RigidBody3D.new()
		rb.collision_layer = GameConst.LAYER_CORPSES
		rb.collision_mask = GameConst.LAYER_WORLD
		rb.mass = 0.05
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.04, 0.04, 0.02)
		cs.shape = bs
		rb.add_child(cs)
		mi.reparent(rb, false)
		mi.transform = Transform3D(mi.basis, Vector3.ZERO)
		parent.add_child(rb)
		rb.global_transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
		var out := (fwd * randf_range(2.0, 5.0) + Vector3.UP * randf_range(3.0, 7.0)
			+ Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))
		rb.linear_velocity = out
		rb.angular_velocity = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))
		var tw := rb.create_tween()
		tw.tween_interval(lifetime)
		tw.tween_callback(rb.queue_free)
	medal_rack.queue_free()
	medal_rack = null


static func _rel_xf(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D()
	var cur: Node = n
	while cur != null and cur != root:
		var c3 := cur as Node3D
		if c3 != null:
			xf = c3.transform * xf
		cur = cur.get_parent()
	return xf
