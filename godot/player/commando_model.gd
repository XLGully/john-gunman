class_name CommandoModel
extends Node3D
## The juiced commando: low-poly rigged body from "Body Sketch 02" by westerly (CC BY 4.0,
## see CREDITS.md), built by art/commando/build_rig.py. Five stage meshes, each with its
## own skeleton, swapped with a bulge-pop and an aura burst when Juice crosses a stage.
## Legs and head are the same at every stage (director call); shoulders grow.
##
## Animation is procedural (CommandoRig on the active skeleton): walk / run / idle, torso
## lag, one-handed hip fire with IK on the gun arm, recoil, traversal poses. This node owns
## the timing and gameplay reads and feeds the rig each frame. Also owns the aura-mode
## shades and the cigar light-up (hold E), which the free left hand performs.

const STAGE_SCENES: Array[String] = [
	"res://art/commando/commando_rig_stage0.glb", "res://art/commando/commando_rig_stage1.glb",
	"res://art/commando/commando_rig_stage2.glb", "res://art/commando/commando_rig_stage3.glb",
	"res://art/commando/commando_rig_stage4.glb",
]
const META_PATH := "res://art/commando/commando_rig_meta.json"
const SHADER_PATH := "res://player/commando_dither.gdshader"
const SHIELD_PATH := "res://player/aura_shield.gdshader"

# Presentation constants (animation feel, not gameplay numbers).
const POP_S := 0.35
const STRIDE_WALK_M := 2.6     ## ground covered per full gait cycle
const STRIDE_RUN_M := 3.4
const TORSO_LAG_RATE := 9.0    ## how fast the hips catch up with a mouse turn (1/s)
const SLIDE_TURN_MAX := deg_to_rad(60.0)
const TORSO_LAG_MAX := 0.9     ## rad
const STRAFE_TURN := 0.45      ## hips turn into strafes (rad at full sideways)
const RECOIL_DECAY := 14.0     ## 1/s
const RECOIL_MAX := 1.6
const POSE_RATE := 10.0

var player: Node
var glasses: Node3D
var _stages: Array[Node3D] = []
var _skels: Array[Skeleton3D] = []
var _rigs: Array[CommandoRig] = []
var _head_anchor: Array[Node3D] = []
var _gun_socket: Array[Node3D] = []
var _lhand_socket: Array[Node3D] = []
var _stage := 0
var _pop_t := 0.0
var _grow := 1.0  ## smoothed body scale, follows Juice mass between stage swaps
var _mat: ShaderMaterial
var _shield: ShaderMaterial      ## Pure Aura skin, driven by AuraFx via set_shield()
var _bodies: Array[MeshInstance3D] = []
var _new_belt: Node3D            ## the fresh belt in his left hand during a reload
var _reload_w := 0.0
var _held: Array[Node3D] = []   ## weapon holders currently in the gun hand
# rig drivers
var _phase := 0.0
var _move_k := 0.0
var _run_k := 0.0
var _lag_yaw := 0.0
var _lag_init := false
var _strafe := 0.0
var _recoil := 0.0
var _last_shots := 0
var _last_drum := -1
var _aim_w := 1.0
var _punching := false
var _pose_mode := CommandoRig.POSE_NONE
var _pose_w := 0.0
var _t := 0.0
# cigar
var _cigar: Node3D
var _ember: MeshInstance3D
var _ember_mat: StandardMaterial3D
var _lighter: Node3D
var _flame: MeshInstance3D
var _flame_light: OmniLight3D
var _ember_light: OmniLight3D
var _puff: CPUParticles3D
var _wisps: CPUParticles3D
var _cig_t := -1.0
var _cig_cast := 2.5
var _cig_total := 10.0
var _meta: Dictionary = {}
var pose_override := -1  ## tests: force a CommandoRig.POSE_* regardless of traversal


func _ready() -> void:
	_load_meta()
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER_PATH) as Shader
	_shield = ShaderMaterial.new()
	_shield.shader = load(SHIELD_PATH) as Shader
	for i in range(STAGE_SCENES.size()):
		var ps := load(STAGE_SCENES[i]) as PackedScene
		var inst: Node3D = ps.instantiate() if ps != null else Node3D.new()
		inst.visible = i == 0
		add_child(inst)
		_stages.append(inst)
		for n in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			mi.material_override = _mat
			mi.mesh = MuscleLines.with_grooves(mi.mesh)
			_bodies.append(mi)
		_setup_stage(i, inst)
	_build_glasses()
	_build_cigar()
	_build_belt()
	_attach_to_stage(0)
	Events.juice_stage_changed.connect(_on_stage)


func _setup_stage(i: int, inst: Node3D) -> void:
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0] if not inst.find_children("*", "Skeleton3D", true, false).is_empty() else null
	_skels.append(sk)
	var rig := CommandoRig.new()
	_rigs.append(rig)
	if sk == null:
		push_error("CommandoModel: stage %d has no skeleton" % i)
		_head_anchor.append(Node3D.new())
		_gun_socket.append(Node3D.new())
		_lhand_socket.append(Node3D.new())
		return
	rig.active = i == 0
	sk.add_child(rig)
	rig.setup(sk)
	rig.tucked = true
	rig.yaw_left = deg_to_rad(-22.0)
	rig.twist_share = Vector2(0.85, 0.78)
	var st: Dictionary = (_meta.get("stages", {}) as Dictionary).get(str(i), {})
	var root_to_sk := _rel_xf(sk, inst).affine_inverse()
	var eyes := root_to_sk * _v3(st.get("eyes", [0, 1.79, -0.1]))
	_head_anchor.append(_attach(sk, "Head", rig.rest_aligned_local("Head", eyes), "HeadAnchor"))
	_gun_socket.append(_attach(sk, "Hand_R", rig.gun_socket_local("R"), "GunSocket"))
	_lhand_socket.append(_attach(sk, "Hand_L", rig.gun_socket_local("L"), "LeftHandSocket"))


func _attach(sk: Skeleton3D, bone: String, local: Transform3D, nm: String) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.name = bone + "Attach"
	sk.add_child(ba)
	ba.bone_name = bone
	var a := Node3D.new()
	a.name = nm
	a.transform = local
	ba.add_child(a)
	return a


## Transform of `n` relative to ancestor `root` (works before entering the tree).
static func _rel_xf(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D()
	var cur: Node = n
	while cur != null and cur != root:
		var c3 := cur as Node3D
		if c3 != null:
			xf = c3.transform * xf
		cur = cur.get_parent()
	return xf


static func _v3(a: Variant) -> Vector3:
	var arr := a as Array
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


func set_stage(s: int, animate: bool) -> void:
	s = clampi(s, 0, _stages.size() - 1)
	if s == _stage:
		return
	_stages[_stage].visible = false
	_rigs[_stage].active = false
	_rigs[_stage].rock = Vector2.ZERO
	_stage = s
	_stages[_stage].visible = true
	_rigs[_stage].active = true
	_attach_to_stage(_stage)
	if animate:
		_pop_t = POP_S


func get_stage() -> int:
	return _stage


func get_rig() -> CommandoRig:
	return _rigs[_stage]


func _on_stage(p: Node, stage: int, up: bool) -> void:
	if p != player:
		return
	set_stage(stage, true)
	if up:
		Explosion.spawn_vfx(player, global_position + Vector3.UP * 1.2, 1.6 + 0.4 * stage, Color(1.0, 0.35, 0.15), false)


## Moves shades, cigar, lighter and held weapons onto the current stage's skeleton.
func _attach_to_stage(i: int) -> void:
	var head := _head_anchor[i]
	for n: Node3D in [glasses, _cigar, _puff]:
		if n != null:
			if n.get_parent() == null:
				head.add_child(n)
			else:
				n.reparent(head, false)
	if _lighter != null:
		if _lighter.get_parent() == null:
			_lhand_socket[i].add_child(_lighter)
		else:
			_lighter.reparent(_lhand_socket[i], false)
	for h in _held:
		h.reparent(_gun_socket[i], false)
	if _new_belt != null and _new_belt.get_parent() == null:
		add_child(_new_belt)


## Pure Aura skin: 0 = off.
func set_shield(strength: float, time_s: float) -> void:
	var on := strength > 0.01
	for b in _bodies:
		b.material_overlay = _shield if on else null
	if on:
		_shield.set_shader_parameter("strength", strength)
		_shield.set_shader_parameter("time_s", time_s)


# ------------------------------------------------------------------ belt reload
## Placeholder belt (the real model is on the art list): a short chain of brass rounds.
func _build_belt() -> void:
	_new_belt = Node3D.new()
	_new_belt.visible = false
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.85, 0.62, 0.22)
	brass.metallic = 0.6
	brass.roughness = 0.4
	var round_mesh := CylinderMesh.new()
	round_mesh.top_radius = 0.004
	round_mesh.bottom_radius = 0.009
	round_mesh.height = 0.085
	round_mesh.radial_segments = 6
	for i in range(18):
		var r := MeshInstance3D.new()
		r.mesh = round_mesh
		r.material_override = brass
		r.rotation.x = PI * 0.5
		r.position = Vector3(sin(i * 0.5) * 0.006, -0.02 - 0.024 * i, 0.0)
		_new_belt.add_child(r)


## Left hand: down to the hip for a belt, up and over to the gun, then back.
## Returns the blend weight for the hand IK and sets its target.
func _reload_hand(p: Player, rig: CommandoRig, dt: float) -> float:
	var g := p.m60
	var drum := p.grenade_launcher.visible and p.grenade_launcher.is_reloading()
	var on := (g.reloading and g.visible) or drum
	_reload_w = move_toward(_reload_w, 1.0 if on else 0.0, dt * 6.0)
	var k := p.grenade_launcher.reload_progress() if drum else g.reload_progress()
	_new_belt.visible = on and not drum and k > 0.22 and k < 0.79
	if _reload_w <= 0.0:
		return 0.0
	var b := global_basis
	var hip := global_position + b * Vector3(-0.3, 0.92, 0.05)
	var feed := g.belt_feed_position() + b * Vector3(-0.07, 0.1, 0.0)
	if drum:
		var hold := smoothstep(0.0, 0.16, k) - smoothstep(0.82, 1.0, k)
		rig.cigar_target_global = hip.lerp(p.grenade_launcher.drum_position() + b * Vector3(-0.13, -0.06, 0.0), hold)
	elif on:
		var up := smoothstep(0.25, 0.48, k) - smoothstep(0.81, 1.0, k)
		# holds it at the feed, jiggling it in; a jam makes him fight it
		var wiggle := sin(_t * (38.0 if g.reload_tried and not g.reload_hit else 14.0)) * (0.02 if g.reload_tried and not g.reload_hit else 0.008)
		rig.cigar_target_global = hip.lerp(feed, up) + b * Vector3(0.0, sin(up * PI) * 0.12 + wiggle, -0.12 * sin(up * PI))
	if _new_belt.visible:
		_new_belt.global_transform = Transform3D(b.orthonormalized(), _lhand_socket[_stage].global_position)
	rig.rock = Vector2(-0.35, 0.0) * _reload_w * smoothstep(0.2, 0.5, k) if on else rig.rock.lerp(Vector2.ZERO, minf(1.0, dt * 10.0))
	return _ease(_reload_w)


# ------------------------------------------------------------------ melee
## The left hook: cocked back at the ribs, thrown across at chest height with the shoulders
## behind it, then home. Returns the hand IK weight (0 = not punching).
func _punch_hand(p: Player, rig: CommandoRig) -> float:
	if not p.melee.is_swinging():
		if _punching:
			_punching = false
			rig.rock = Vector2.ZERO
		return 0.0
	_punching = true
	var k := p.melee.progress()
	var hit := p.melee.strike_at()
	var b := global_basis
	var cocked := p.global_position + b * Vector3(-0.5, 1.15, 0.1)
	var out := p.global_position + b * Vector3(0.05, 1.42, -0.85)
	if k < hit:
		var wind := k / hit
		rig.cigar_target_global = cocked.lerp(out, smoothstep(0.45, 1.0, wind))
		rig.rock = Vector2(lerpf(0.5, -0.75, smoothstep(0.35, 1.0, wind)), 0.0)
		return _ease(wind * 2.0)
	var back := (k - hit) / (1.0 - hit)
	rig.cigar_target_global = out + b * Vector3(0.22 * back, -0.15 * back, 0.1 * back)
	var w := 1.0 - smoothstep(0.35, 1.0, back)
	rig.rock = Vector2(-0.75 * w, 0.0)
	return w


# ------------------------------------------------------------------ weapons
## Third person: the weapons ride in the right hand, grip in the palm.
func hold_weapons(ws: Array[Node3D]) -> void:
	for w in ws:
		var holder := Node3D.new()
		holder.name = "Hold_" + w.name
		_gun_socket[_stage].add_child(holder)
		var grip := Vector3.ZERO
		if w.has_method("grip_offset"):
			grip = w.call("grip_offset")
		w.reparent(holder, false)
		holder.position = -grip
		_held.append(holder)


## First person: hands the weapons back to `mount` (the viewmodel anchor).
func release_weapons(mount: Node3D) -> void:
	for h in _held:
		for c in h.get_children():
			(c as Node).reparent(mount, false)
		h.queue_free()
	_held.clear()


func gun_socket() -> Node3D:
	return _gun_socket[_stage]


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	var p := player as Player
	if p != null and p.juice != null:
		var want := 1.0 + Tuning.get_float("juice.body_growth") * p.juice.ratio()
		_grow = lerpf(_grow, want, minf(1.0, delta * 5.0))
	if _pop_t > 0.0:
		_pop_t = maxf(_pop_t - delta, 0.0)
		var k := _pop_t / POP_S
		var b := sin(k * PI) * 0.18
		scale = Vector3(1.0 + b, 1.0 + b * 0.4, 1.0 + b) * _grow
	else:
		scale = Vector3.ONE * _grow
	_tick_cigar(delta)
	_drive_rig(delta)


func _drive_rig(delta: float) -> void:
	var p := player as Player
	var rig := _rigs[_stage]
	var sk := _skels[_stage]
	if p == null or sk == null:
		return
	var tc := p.get_time_compensation()
	var dt := delta * tc  # hero animates at full speed through Pure Aura slow-mo
	_t += dt
	# locomotion
	var v := p.velocity
	var vh := Vector3(v.x, 0.0, v.z)
	var attached := p.traversal != null and p.traversal.mode != Traversal.Mode.NONE
	var speed := vh.length() / maxf(tc, 0.01)
	var moving := 0.0 if attached or not p.is_on_floor() else clampf(speed / 2.0, 0.0, 1.0)
	_move_k = move_toward(_move_k, moving, dt * 5.0)
	_run_k = move_toward(_run_k, 1.0 if p.sprinting else 0.0, dt * 4.0)
	_phase = fmod(_phase + TAU * vh.length() * delta / lerpf(STRIDE_WALK_M, STRIDE_RUN_M, _run_k), TAU)
	var local_v := sk.global_basis.orthonormalized().inverse() * vh
	var mdir := local_v.normalized() if local_v.length_squared() > 0.01 else Vector3.FORWARD
	# torso lag behind fast mouse turns + hips turning into strafes
	var yaw := p.global_rotation.y
	if not _lag_init:
		_lag_yaw = yaw
		_lag_init = true
	_lag_yaw += wrapf(yaw - _lag_yaw, -PI, PI) * minf(1.0, dt * TORSO_LAG_RATE)
	var lag := clampf(wrapf(_lag_yaw - yaw, -PI, PI), -TORSO_LAG_MAX, TORSO_LAG_MAX)
	_lag_yaw = yaw + lag
	var strafe_target := -STRAFE_TURN * mdir.x * (1.0 if mdir.z <= 0.1 else -1.0) * _move_k
	if p.traversal != null and p.traversal.mode == Traversal.Mode.SLIDE:
		strafe_target = clampf(p.traversal.slide_yaw(), -SLIDE_TURN_MAX, SLIDE_TURN_MAX)  # knees lead the way
	_strafe = lerpf(_strafe, strafe_target, minf(1.0, dt * 8.0))
	# recoil: one kick per round (M60) or grenade (launcher)
	var shots: int = p.m60.shots_fired
	if shots != _last_shots:
		if shots > _last_shots:
			_recoil = minf(_recoil + float(shots - _last_shots), RECOIL_MAX)
		_last_shots = shots
	var drum: int = p.grenade_launcher.in_drum
	if _last_drum >= 0 and drum < _last_drum:
		_recoil = RECOIL_MAX
	_last_drum = drum
	_recoil *= exp(-RECOIL_DECAY * dt)
	# traversal pose
	var pm := CommandoRig.POSE_NONE
	if p.traversal != null:
		match p.traversal.mode:
			Traversal.Mode.GRIND:
				pm = CommandoRig.POSE_GRIND
			Traversal.Mode.SWING:
				pm = CommandoRig.POSE_SWING
			Traversal.Mode.SLIDE:
				pm = CommandoRig.POSE_SLIDE
	if pose_override >= 0:
		pm = pose_override
	if pm != CommandoRig.POSE_NONE:
		_pose_mode = pm
		_pose_w = move_toward(_pose_w, 1.0, dt * POSE_RATE)
	else:
		_pose_w = move_toward(_pose_w, 0.0, dt * POSE_RATE)
		if _pose_w <= 0.0:
			_pose_mode = CommandoRig.POSE_NONE
	_aim_w = move_toward(_aim_w, 0.0 if p.downed else 1.0, dt * 4.0)
	# feed the rig
	rig.aim_global = p.get_aim_point()
	rig.has_aim = true
	rig.aim_w = _aim_w
	rig.tucked = p.current_weapon != "gl"  # the launcher's fat drum won't fit under his arm
	rig.phase = _phase
	rig.move_k = _move_k
	rig.run_k = _run_k
	rig.move_dir = mdir
	rig.hips_yaw = lag + _strafe
	rig.t = _t
	rig.recoil = _recoil
	rig.recoil_m = Tuning.get_float("feel.arm_recoil_m")
	rig.recoil_pitch = deg_to_rad(Tuning.get_float("feel.arm_recoil_pitch_deg"))
	rig.pose_mode = _pose_mode
	rig.pose_w = _pose_w
	rig.rope_hand_global = p.global_position + Vector3.UP * 1.9
	var rw := _reload_hand(p, rig, dt)
	var cw := 0.0 if rw > 0.0 else _cigar_hand_weight()
	rig.cigar_w = maxf(cw, rw)
	var punch := _punch_hand(p, rig)
	if punch > 0.0:
		rig.cigar_w = punch
	elif cw > 0.0:
		rig.cigar_target_global = _ember.global_position + Vector3.DOWN * 0.11 + _head_anchor[_stage].global_basis.z * 0.02
	if _lighter != null and _lighter.visible:
		_lighter.global_basis = Basis(Vector3.UP, yaw)  # flame stays upright in the fist


# ------------------------------------------------------------------ cigar animation
## Starts the light-up: cigar to mouth, the free hand brings the lighter up and it flares,
## a big puff, then a glowing ember trailing smoke wisps for the rest of the smoke break.
func play_cigar(cast_s: float, hold_s: float) -> void:
	_cig_cast = maxf(cast_s, 0.5)
	_cig_total = _cig_cast + maxf(hold_s, 0.0)
	_cig_t = 0.0
	_cigar.visible = true
	_lighter.visible = true
	_ember_mat.emission_energy_multiplier = 0.0


## Left-hand-to-mouth blend: up with the lighter, hold while it catches, back down;
## then a short drag on the cigar every few seconds while smoking.
func _cigar_hand_weight() -> float:
	if _cig_t < 0.0:
		return 0.0
	var c := _cig_cast
	var t := _cig_t
	if t < c * 0.25:
		return _ease(t / (c * 0.25))
	if t < c * 0.65:
		return 1.0
	if t < c * 0.85:
		return 1.0 - _ease((t - c * 0.65) / (c * 0.2))
	var k := fmod(t - c * 0.85, 3.2)
	if k < 0.9 and t < _cig_total - 0.9:
		return sin(k / 0.9 * PI) * 0.9
	return 0.0


func _tick_cigar(delta: float) -> void:
	if _cig_t < 0.0:
		return
	_cig_t += delta
	var c := _cig_cast
	var t := _cig_t
	# 0.25c .. 0.65c : flame flickers, ember catches
	var lit := t >= c * 0.25 and t < c * 0.65
	_flame.visible = lit
	_flame_light.visible = lit
	if lit:
		var f := randf_range(0.7, 1.3)
		_flame.scale = Vector3(f, randf_range(0.8, 1.5), f)
		_flame_light.light_energy = 0.9 * f
		_ember_mat.emission_energy_multiplier = lerpf(0.0, 3.0, (t - c * 0.25) / (c * 0.4))
	if t >= c * 0.75:
		_lighter.visible = false
	# 0.75c : the big satisfied puff
	if t >= c * 0.75 and not _puff.emitting and _puff.get_meta("done", false) == false:
		_puff.restart()
		_puff.emitting = true
		_puff.set_meta("done", true)
	# lit: ember pulses (drags) and trails wisps until the smoke break ends
	var smoking := t >= c * 0.5 and t < _cig_total
	_wisps.emitting = smoking
	_ember_light.visible = smoking
	if smoking:
		var drag := 0.5 + 0.5 * sin(t * 2.2)
		_ember_mat.emission_energy_multiplier = 2.0 + drag * 3.0
		_ember_light.light_energy = 0.15 + drag * 0.3
	if t >= _cig_total:
		_cig_t = -1.0
		_cigar.visible = false
		_lighter.visible = false
		_wisps.emitting = false
		_ember_light.visible = false
		_puff.set_meta("done", false)


static func _ease(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


# ------------------------------------------------------------------ builders
func _load_meta() -> void:
	var f := FileAccess.open(META_PATH, FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
	_meta = d if d is Dictionary else {}


## Head anchor sits at the eyes (on the face surface), axes = x right, y up, -z forward.
func _mouth_offset() -> Vector3:
	var st: Dictionary = (_meta.get("stages", {}) as Dictionary).get("0", {})
	if st.has("eyes") and st.has("mouth"):
		return _v3(st["mouth"]) - _v3(st["eyes"])
	return Vector3(0, -0.07, 0.0)


func _head_scale() -> float:
	var st: Dictionary = (_meta.get("stages", {}) as Dictionary).get("0", {})
	return float(st.get("head_w", 0.2)) / 0.2


func _build_glasses() -> void:
	var k := _head_scale()
	glasses = Node3D.new()
	glasses.name = "Shades"
	glasses.position = Vector3(0, 0.0, -0.012)
	glasses.visible = false
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.02, 0.02, 0.025)
	black.metallic = 0.9
	black.roughness = 0.15
	for sx: float in [-1.0, 1.0]:
		var lens := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.075, 0.04, 0.02) * k
		lens.mesh = lm
		lens.material_override = black
		lens.position = Vector3(sx * 0.042 * k, 0, 0.012 * absf(sx) * k)
		lens.rotation.y = sx * -0.25
		glasses.add_child(lens)
	var bridge := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.19, 0.012, 0.015) * k
	bridge.mesh = bm
	bridge.material_override = black
	bridge.position = Vector3(0, 0.016 * k, 0.01 * k)
	glasses.add_child(bridge)


func _build_cigar() -> void:
	_cigar = Node3D.new()
	_cigar.name = "Cigar"
	_cigar.position = _mouth_offset() + Vector3(0.025, 0.0, -0.005)
	_cigar.rotation = Vector3(-0.15, -0.35, 0)
	_cigar.visible = false
	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.013
	cm.bottom_radius = 0.015
	cm.height = 0.16
	cm.radial_segments = 6
	cm.rings = 1
	body.mesh = cm
	var brown := StandardMaterial3D.new()
	brown.albedo_color = Color(0.32, 0.18, 0.08)
	body.material_override = brown
	body.rotation.x = PI * 0.5
	body.position.z = -0.08
	_cigar.add_child(body)
	_ember = MeshInstance3D.new()
	var em := SphereMesh.new()
	em.radius = 0.016
	em.height = 0.032
	em.radial_segments = 6
	em.rings = 3
	_ember.mesh = em
	_ember_mat = StandardMaterial3D.new()
	_ember_mat.albedo_color = Color(0.3, 0.05, 0.0)
	_ember_mat.emission_enabled = true
	_ember_mat.emission = Color(1.0, 0.35, 0.05)
	_ember.material_override = _ember_mat
	_ember.position.z = -0.165
	_cigar.add_child(_ember)
	_ember_light = OmniLight3D.new()
	_ember_light.light_color = Color(1.0, 0.45, 0.1)
	_ember_light.omni_range = 0.55
	_ember_light.visible = false
	_ember.add_child(_ember_light)
	# lighter: rides in the free (left) fist, the arm brings it up to the tip
	_lighter = Node3D.new()
	_lighter.name = "Lighter"
	_lighter.visible = false
	var lb := MeshInstance3D.new()
	var lbm := BoxMesh.new()
	lbm.size = Vector3(0.035, 0.06, 0.02)
	lb.mesh = lbm
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.75, 0.75, 0.78)
	steel.metallic = 0.9
	lb.material_override = steel
	lb.position.y = 0.02
	_lighter.add_child(lb)
	_flame = MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.018
	fm.height = 0.06
	_flame.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(1.0, 0.75, 0.2)
	_flame.material_override = fmat
	_flame.position.y = 0.08
	_flame.visible = false
	_lighter.add_child(_flame)
	_flame_light = OmniLight3D.new()
	_flame_light.light_color = Color(1.0, 0.6, 0.2)
	_flame_light.omni_range = 0.9
	_flame_light.visible = false
	_flame.add_child(_flame_light)
	_puff = _smoke(36, 1.4, 0.9, 0.35, true)
	_puff.position = _mouth_offset() + Vector3(0.0, 0.0, -0.04)
	_wisps = _smoke(10, 2.2, 0.25, 0.12, false)
	_ember.add_child(_wisps)


func _smoke(amount: int, life: float, speed: float, size: float, burst: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = burst
	p.explosiveness = 0.9 if burst else 0.0
	p.emitting = false
	p.local_coords = false
	p.direction = Vector3(0, 0.6, -1) if burst else Vector3.UP
	p.spread = 35.0 if burst else 12.0
	p.initial_velocity_min = speed * 0.6
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, 0.35, 0)
	p.damping_min = 0.8
	p.damping_max = 1.6
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var soft := GradientTexture2D.new()  # round soft puff instead of a hard square
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	var sg := Gradient.new()
	sg.set_color(0, Color(1, 1, 1, 1))
	sg.set_color(1, Color(1, 1, 1, 0))
	soft.gradient = sg
	m.albedo_texture = soft
	q.material = m
	p.mesh = q
	var grad := Gradient.new()
	grad.set_color(0, Color(0.85, 0.85, 0.85, 0.55))
	grad.set_color(1, Color(0.6, 0.6, 0.6, 0.0))
	p.color_ramp = grad
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = curve
	return p
