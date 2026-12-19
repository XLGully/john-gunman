class_name CommandoRig
extends SkeletonModifier3D
## Procedural animation for the commando skeleton (bones from art/commando/build_rig.py).
##
##   * idle breathing, walk / run cycle (stride synced to ground speed), hips turn into
##     strafes while the chest keeps facing the fight
##   * one-handed hip fire: two-bone IK puts the right hand on the gun grip and points the
##     gun at the aim point. The aim is clamped to a field of fire relative to the chest
##     (yaw / pitch limits) and the torso lags mouse turns, so the arm visibly swings the
##     gun across the field of fire before the body catches up
##   * recoil: every shot snaps the hand back and the muzzle up, then it springs back
##   * free left hand: swings with the stride, or IK to the mouth for the cigar
##
## This node is a pure function of the state fields below, which CommandoModel fills each
## frame (it owns timing, springs and gameplay reads). Positions are in SKELETON space
## unless named *_global.

const HIPS := "Hips"
const SPINE := "Spine"
const CHEST := "Chest"
const NECK := "Neck"
const HEAD := "Head"
const ARM := ["UpperArm_L", "LowerArm_L", "Hand_L", "UpperArm_R", "LowerArm_R", "Hand_R"]
const LEG := ["UpperLeg_L", "LowerLeg_L", "Foot_L", "UpperLeg_R", "LowerLeg_R", "Foot_R"]

# Presentation constants (pose feel, not gameplay numbers).
const AIM_YAW_RIGHT := deg_to_rad(70.0)   ## gun arm swings this far right of the chest
const AIM_YAW_LEFT := deg_to_rad(-45.0)   ## ...and this far across the body
const AIM_PITCH_UP := deg_to_rad(65.0)
const AIM_PITCH_DOWN := deg_to_rad(-55.0)
const HOLD_REACH := 0.8      ## grip distance from the shoulder, share of arm length
const HOLD_DROP := 0.5       ## pulls the grip below the aim line (hip fire, not shouldered)
const HOLD_OUT := 0.22       ## pushes the grip out to the right of the body
const HOLD_PITCH_SHARE := 0.3  ## how much of the aim pitch lifts / drops the grip
const GUN_CANT := deg_to_rad(-8.0)  ## roll the gun a touch inward
const GRIP_TILT := deg_to_rad(25.0) ## hand points this far below the barrel line
const HEAD_YAW_MAX := deg_to_rad(65.0)
const HEAD_PITCH_MAX := deg_to_rad(40.0)
const TUCK_SLACK := deg_to_rad(12.0)
const NEAR_AIM_M := 1.6      ## closer aim points than this use the clamped aim line instead

# ---- state set by CommandoModel each frame
var aim_global := Vector3.ZERO
var has_aim := false
var aim_w := 1.0           ## 1 = gun up and tracking, 0 = arm relaxed (downed)
var phase := 0.0           ## gait phase, radians
var move_k := 0.0          ## 0 idle .. 1 moving
var run_k := 0.0           ## 0 walk .. 1 sprint
var move_dir := Vector3.FORWARD  ## horizontal travel direction, skeleton space
var hips_yaw := 0.0        ## torso lag + strafe turn (rad); legs follow it, the gun does not
var t := 0.0               ## seconds, for breathing
var recoil := 0.0          ## 0 .. ~1.6, snaps up per shot and decays
var recoil_m := 0.07       ## hand travel per unit recoil
var recoil_pitch := deg_to_rad(9.0)  ## muzzle climb per unit recoil
var cigar_w := 0.0         ## 0 = left arm swings, 1 = left hand at cigar_target
var cigar_target_global := Vector3.ZERO
var pose_mode := POSE_NONE ## traversal pose (Traversal.Mode mapped by CommandoModel)
var pose_w := 0.0          ## blend into pose_mode, 0..1
var rope_hand_global := Vector3.ZERO  ## left hand grips the rope here while swinging
# ---- hold style (defaults = the hero's one-handed hip fire; VillainModel shoulders AKs)
var hold_reach := HOLD_REACH
var hold_drop := HOLD_DROP
var hold_out := HOLD_OUT
var hold_pitch_share := HOLD_PITCH_SHARE
var tucked := false        ## heavy gun at the hip: stock runs between ribs and arm, elbow flared
var tuck := Vector3(-0.05, -0.34, 0.225)    ## grip from the shoulder, level aim: right, up, forward (m)
var tuck_up := Vector3(0.055, 0.07, 0.04)    ## added when aiming straight up
var tuck_down := Vector3(-0.015, -0.215, 0.025)  ## ...straight down
var tuck_right := Vector3(-0.055, 0.015, -0.075)  ## ...90 degrees to the gun side
var tuck_left := Vector3(0.095, 0.065, 0.275)   ## ...90 degrees across the body
var tuck_slide := Vector3(0.03, 0.04, 0.06)  ## ...on his knees: the ammo box clears his thighs
var tuck_elbow := Vector3(2.0, 0.39, 0.36)  ## elbow direction from the shoulder
var yaw_left := AIM_YAW_LEFT   ## how far the gun may lead the chest across the body
var twist_share := Vector2(0.45, 0.45)   ## how much of an aim to the left / right the torso takes
var support_w := 0.0       ## 1 = left hand on the gun at support_local (gun frame, -Z barrel)
var support_local := Vector3.ZERO
var hit_kick := Vector3.ZERO  ## skeleton space: chest and head snap this way (rad per metre)
var hips_drop := 0.0       ## crouch (m), for slams and stagger
var arms_w := 0.0          ## 1 = both hands go to arm_target_*_global (boss swings, roars)
var arm_target_l_global := Vector3.ZERO
var arm_target_r_global := Vector3.ZERO

var rock := Vector2.ZERO   ## shoulders thrown about: x = twist, y = side lean (rad)

enum { POSE_NONE, POSE_GRIND, POSE_SWING, POSE_SLIDE, POSE_KNEEL }

# ---- rig data (setup)
var palm_along := 0.07  ## palm centre: along the hand (m)
var palm_out := 0.025   ## ...and out of the palm (m)
var _ok := false
var _idx: Dictionary = {}
var _rest: Dictionary = {}     ## name -> rest global Transform3D
var _len: Dictionary = {}      ## "L" / "R" -> Vector2(upper, lower)
var _hand_f := {}              ## side -> rest finger direction
var _hand_p := {}              ## side -> rest palm normal
var _fg := Basis()             ## hand frame expressed in gun axes

# ---- results (tests / debug)
var gun_xf := Transform3D()     ## skeleton-space gun frame (-Z = barrel) at the grip
var aim_dir_clamped := Vector3.FORWARD
var hand_target := Vector3.ZERO


func setup(sk: Skeleton3D) -> bool:
	_ok = false
	_idx.clear()
	for n: String in [HIPS, SPINE, CHEST, NECK, HEAD] + ARM + LEG:
		var i := sk.find_bone(n)
		if i < 0:
			push_warning("CommandoRig: bone '%s' missing" % n)
			return false
		_idx[n] = i
		_rest[n] = sk.get_bone_global_rest(i)
	for s: String in ["L", "R"]:
		var a: Vector3 = _rest["UpperArm_" + s].origin
		var b: Vector3 = _rest["LowerArm_" + s].origin
		var c: Vector3 = _rest["Hand_" + s].origin
		_len[s] = Vector2(a.distance_to(b), b.distance_to(c))
		# rest hand frame: fingers continue the forearm; palm faces the body midline
		var f := (c - b).normalized()
		var side := Vector3.LEFT if s == "R" else Vector3.RIGHT
		var p := (side - f * side.dot(f)).normalized()
		_hand_f[s] = f
		_hand_p[s] = p
	# in the grip: fingers point along the barrel tilted down, palm faces the gun's left (-X)
	var fg := (Basis(Vector3.RIGHT, -GRIP_TILT) * Vector3.FORWARD).normalized()
	_fg = _frame(fg, Vector3.LEFT)
	_ok = true
	return true


## Hand-bone-local transform of the gun socket: the frame that ends up at the palm with
## -Z down the barrel once the IK has placed the hand.
func gun_socket_local(side: String = "R") -> Transform3D:
	var hr: Transform3D = _rest["Hand_" + side]
	var fr := _frame(_hand_f[side], _hand_p[side])
	var palm: Vector3 = hr.origin + _hand_f[side] * palm_along + _hand_p[side] * palm_out
	return hr.affine_inverse() * Transform3D(fr * _fg.inverse(), palm)


## Bone-local transform whose axes match skeleton axes at rest (x right, y up, -z
## forward), placed at `at_skel`: for things like shades and the cigar.
func rest_aligned_local(bone: String, at_skel: Vector3) -> Transform3D:
	var r: Transform3D = _rest[bone]
	return r.affine_inverse() * Transform3D(Basis(), at_skel)


func bone_index(n: String) -> int:
	return _idx.get(n, -1)


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or not sk.is_inside_tree():
		return
	if not _ok and not setup(sk):
		return
	sk.reset_bone_poses()
	var to_sk := sk.global_transform.affine_inverse()
	var aim := to_sk * aim_global
	var mv := Vector3(move_dir.x, 0.0, move_dir.z)
	mv = mv.normalized() if mv.length_squared() > 0.0001 else Vector3.FORWARD

	# ---------------------------------------------------------------- hips
	var walk_a := lerpf(0.55, 0.85, run_k) * move_k
	var phl := phase
	var phr := phase + PI
	var bob := lerpf(0.035, 0.065, run_k) * move_k * (absf(cos(phase)) - 1.0)
	var breath := sin(t * 1.7) * (1.0 - move_k)
	var hips_rest: Transform3D = _rest[HIPS]
	var sway := Vector3(0.012 * sin(t * 0.8) * (1.0 - move_k), bob + breath * 0.004, 0.0)
	# traversal poses: the skeleton root drops and leans (knee slide leans back, grind crouches)
	var pw := pose_w if pose_mode != POSE_NONE else 0.0
	var drop := 0.0
	var pose_lean := 0.0
	match pose_mode:
		POSE_SLIDE:  # both knees down
			drop = (_rest["LowerLeg_L"] as Transform3D).origin.y - 0.06
			pose_lean = 0.35
		POSE_GRIND:
			drop = 0.16
			pose_lean = -0.12
		POSE_SWING:
			pose_lean = -0.08
		POSE_KNEEL:  # both knees on the floor, torso thrown back
			drop = (_rest["LowerLeg_L"] as Transform3D).origin.y - 0.04
			pose_lean = 0.7
	sway.y -= drop * pw + hips_drop
	var hips_turn := Basis(Vector3.UP, hips_yaw + 0.10 * sin(phase) * move_k)
	var lean := Basis(Vector3.RIGHT, -lerpf(0.04, 0.16, run_k) * move_k + pose_lean * pw)
	var hp := sk.get_bone_parent(_idx[HIPS])
	var parent_b := sk.get_bone_global_pose(hp).basis if hp >= 0 else Basis()
	var parent_o := sk.get_bone_global_pose(hp) if hp >= 0 else Transform3D()
	sk.set_bone_pose_position(_idx[HIPS], parent_o.affine_inverse() * (hips_rest.origin + sway))
	sk.set_bone_pose_rotation(_idx[HIPS], (parent_b.inverse() * (hips_turn * lean * hips_rest.basis)).get_rotation_quaternion())
	var body_yaw := Basis(Vector3.UP, hips_yaw)
	var right := body_yaw * Vector3.RIGHT

	# ---------------------------------------------------------------- legs
	var swing_axis := mv.cross(Vector3.UP).normalized()
	for s: String in ["L", "R"]:
		var ph := phl if s == "L" else phr
		var up_leg: int = _idx["UpperLeg_" + s]
		var lo_leg: int = _idx["LowerLeg_" + s]
		var foot: int = _idx["Foot_" + s]
		_rot_global(sk, up_leg, Basis(swing_axis, walk_a * sin(ph)))
		var knee := 0.06 + lerpf(0.75, 1.35, run_k) * move_k * maxf(0.0, cos(ph)) + 0.15 * move_k
		_rot_global(sk, lo_leg, Basis(right, -knee))
		# foot stays near level, toes off at the back of the stride
		var toe := -0.35 * move_k * maxf(0.0, -sin(ph))
		var fr: Transform3D = _rest["Foot_" + s]
		_set_global_basis(sk, foot, Basis(right, toe) * body_yaw * fr.basis)
		if pw > 0.001:
			_pose_leg(sk, s, body_yaw, pw)

	# ---------------------------------------------------------------- spine / chest
	var chest_now := sk.get_bone_global_pose(_idx[CHEST])
	var fwd_h := (body_yaw * Vector3.FORWARD)
	var to_aim := aim - chest_now.origin
	var aim_yaw_rel := 0.0
	var aim_pitch := 0.0
	if has_aim and to_aim.length() > 0.3:
		var flat := Vector3(to_aim.x, 0.0, to_aim.z)
		aim_yaw_rel = fwd_h.signed_angle_to(flat, Vector3.UP) if flat.length() > 0.01 else 0.0
		aim_pitch = atan2(to_aim.y, flat.length())
	aim_yaw_rel *= aim_w
	aim_pitch *= aim_w
	# counter the hips turn and lean into the aim; breathe; the shot pushes the chest back
	var twist := clampf(aim_yaw_rel * (twist_share.x if aim_yaw_rel > 0.0 else twist_share.y) - 0.10 * sin(phase) * move_k, -0.7, 0.7)
	var pitch := clampf(aim_pitch, -0.6, 0.6) * 0.22 + 0.012 * breath + recoil * 0.035
	_rot_global(sk, _idx[SPINE], Basis(Vector3.UP, twist * 0.5) * Basis(right, pitch * 0.5 + lerpf(0.0, -0.05, run_k) * move_k))
	_rot_global(sk, _idx[CHEST], Basis(Vector3.UP, twist * 0.5) * Basis(right, pitch * 0.5))
	var hk := Vector3(hit_kick.x, 0.0, hit_kick.z)
	if hk.length_squared() > 1e-6:
		var kick_axis := Vector3.UP.cross(hk).normalized()
		_rot_global(sk, _idx[SPINE], Basis(kick_axis, hk.length() * 0.6))
		_rot_global(sk, _idx[HEAD], Basis(kick_axis, hk.length() * 0.8))

	if rock != Vector2.ZERO:
		var r := Basis(Vector3.UP, rock.x * 0.5) * Basis(body_yaw * Vector3.FORWARD, rock.y * 0.5)
		_rot_global(sk, _idx[SPINE], r)
		_rot_global(sk, _idx[CHEST], r)

	# ---------------------------------------------------------------- head look
	var head_g := sk.get_bone_global_pose(_idx[HEAD])
	var hfwd := _current_forward(sk, HEAD)
	if has_aim and aim_w > 0.01:
		var want := (aim - head_g.origin)
		if want.length() > 0.3:
			var flat2 := Vector3(want.x, 0.0, want.z)
			var hflat := Vector3(hfwd.x, 0.0, hfwd.z)
			var yaw := clampf(hflat.signed_angle_to(flat2, Vector3.UP), -HEAD_YAW_MAX, HEAD_YAW_MAX) if flat2.length() > 0.01 and hflat.length() > 0.01 else 0.0
			var pch := clampf(atan2(want.y, flat2.length()) - atan2(hfwd.y, hflat.length()), -HEAD_PITCH_MAX, HEAD_PITCH_MAX)
			var hr := Basis(Vector3.UP, yaw * 0.8 * aim_w)
			var side_ax := (hr * Basis(Vector3.UP, 0.0) * hflat.normalized()).cross(Vector3.UP).normalized() if hflat.length() > 0.01 else right
			_rot_global(sk, _idx[NECK], Basis(Vector3.UP, yaw * 0.3 * aim_w) * Basis(side_ax, pch * 0.3 * aim_w))
			_rot_global(sk, _idx[HEAD], Basis(Vector3.UP, yaw * 0.5 * aim_w) * Basis(side_ax, pch * 0.6 * aim_w))

	# ---------------------------------------------------------------- right arm: the gun
	_solve_gun_arm(sk, aim, body_yaw)

	# ---------------------------------------------------------------- left arm: swing / cigar
	_solve_free_arm(sk, phl, body_yaw)

	# ---------------------------------------------------------------- arm override (boss)
	if arms_w > 0.001:
		var to_sk2 := sk.global_transform.affine_inverse()
		for s: String in ["L", "R"]:
			var hand_now := sk.get_bone_global_pose(_idx["Hand_" + s]).origin
			var tgt := to_sk2 * (arm_target_l_global if s == "L" else arm_target_r_global)
			var sh2 := sk.get_bone_global_pose(_idx["UpperArm_" + s]).origin
			var out2 := (body_yaw * (Vector3.LEFT if s == "L" else Vector3.RIGHT))
			_two_bone(sk, s, hand_now.lerp(tgt, arms_w), sh2 + out2 * 0.6 + Vector3.DOWN * 0.3 - body_yaw * Vector3.FORWARD * 0.3)


func _solve_gun_arm(sk: Skeleton3D, aim: Vector3, body_yaw: Basis) -> void:
	var sh := sk.get_bone_global_pose(_idx["UpperArm_R"]).origin
	var chest_fwd := _current_forward(sk, CHEST)
	chest_fwd = Vector3(chest_fwd.x, 0.0, chest_fwd.z).normalized()
	if chest_fwd.length_squared() < 0.5:
		chest_fwd = body_yaw * Vector3.FORWARD
	var chest_right := chest_fwd.cross(Vector3.UP).normalized()
	# aim line from the shoulder, clamped to the field of fire
	var d := chest_fwd
	if has_aim and (aim - sh).length() > 0.05:
		d = (aim - sh).normalized()
	var yaw := atan2(d.dot(chest_right), d.dot(chest_fwd))
	var pitch := asin(clampf(d.y, -1.0, 1.0))
	yaw = clampf(yaw, yaw_left, AIM_YAW_RIGHT) * aim_w
	pitch = clampf(pitch, AIM_PITCH_DOWN, AIM_PITCH_UP) * aim_w
	var dc := (chest_fwd * cos(yaw) + chest_right * sin(yaw)) * cos(pitch) + Vector3.UP * sin(pitch)
	aim_dir_clamped = dc
	var l: Vector2 = _len["R"]
	var reach := (l.x + l.y) * hold_reach
	# the grip only follows part of the pitch: aiming high tips the barrel up from the hip
	# instead of hoisting the gun into his face
	var hp := pitch * hold_pitch_share
	var dh := (chest_fwd * cos(yaw) + chest_right * sin(yaw)) * cos(hp) + Vector3.UP * sin(hp)
	# aiming high also swings the gun out wide so the receiver clears his face
	var out := hold_out + 0.45 * maxf(0.0, sin(pitch)) * (hold_out / HOLD_OUT)
	var hold_dir := (dh + Vector3.DOWN * hold_drop + chest_right * out).normalized()
	var relaxed_dir := (Vector3.DOWN + chest_right * 0.18 + chest_fwd * 0.25).normalized()
	var grip := sh + hold_dir.slerp(relaxed_dir, 1.0 - aim_w) * reach
	var pole := sh + Vector3.DOWN * 0.6 + chest_right * 0.5 - dc * 0.2
	if tucked:
		var o := tuck + (tuck_up if pitch > 0.0 else tuck_down) * absf(sin(pitch)) + (tuck_right if yaw > 0.0 else tuck_left) * absf(sin(yaw))
		if pose_mode == POSE_SLIDE:
			o += tuck_slide * pose_w
		o *= (l.x + l.y) / 0.47
		var hip := sh + chest_right * o.x + Vector3.UP * o.y + chest_fwd * o.z
		grip = hip.lerp(grip, 1.0 - aim_w)
		pole = sh + chest_right * tuck_elbow.x + Vector3.UP * tuck_elbow.y + chest_fwd * tuck_elbow.z
	# barrel direction: at the aim point from the grip, unless it is too close to read
	var gf := dc
	if has_aim and aim_w > 0.5 and (aim - grip).length() > NEAR_AIM_M:
		gf = (aim - grip).normalized()
		if tucked and gf.angle_to(dc) > TUCK_SLACK:  # whipped round: the ammo box waits for the body to turn
			gf = dc
	gf = gf.slerp((chest_fwd + Vector3.DOWN * 0.8).normalized(), 1.0 - aim_w)
	# recoil: hand snaps back along the barrel, muzzle climbs
	grip += -gf * recoil * recoil_m + Vector3.UP * recoil * recoil_m * 0.35
	var g_right := gf.cross(Vector3.UP)
	g_right = g_right.normalized() if g_right.length_squared() > 0.0001 else chest_right
	gf = gf.rotated(g_right, recoil * recoil_pitch)
	var g := Basis.looking_at(gf, Vector3.UP).rotated(gf, GUN_CANT) if absf(gf.y) < 0.995 else Basis.looking_at(gf, chest_fwd)
	g = g.orthonormalized()
	hand_target = grip
	gun_xf = Transform3D(g, grip)
	# wrist position that puts the palm on the grip
	var ft := g * _fg
	var wrist := grip - ft.x * palm_along - ft.y * palm_out
	_two_bone(sk, "R", wrist, pole)
	var fr := _frame(_hand_f["R"], _hand_p["R"])
	var hr: Transform3D = _rest["Hand_R"]
	_set_global_basis(sk, _idx["Hand_R"], ft * fr.inverse() * hr.basis)


func _solve_free_arm(sk: Skeleton3D, ph: float, body_yaw: Basis) -> void:
	var sh := sk.get_bone_global_pose(_idx["UpperArm_L"]).origin
	var fwd := body_yaw * Vector3.FORWARD
	var right := body_yaw * Vector3.RIGHT
	var l: Vector2 = _len["L"]
	# arm swings opposite the left leg; fist held a little forward, elbow back
	var swing := -sin(ph) * lerpf(0.35, 0.6, run_k) * move_k
	var hang := (Vector3.DOWN + (-right) * 0.2 + fwd * (0.18 + swing + 0.15 * run_k)).normalized()
	var reach := (l.x + l.y) * lerpf(0.9, 0.78, run_k * move_k)
	var target := sh + hang * reach
	var pole := sh + Vector3.DOWN * 0.3 - fwd * 0.8 - right * 0.2
	var pw := pose_w if pose_mode != POSE_NONE else 0.0
	if pose_mode == POSE_SWING and pw > 0.001:  # hang off the rope with the free hand
		var rh := sk.global_transform.affine_inverse() * rope_hand_global
		target = target.lerp(rh, pw)
		pole = pole.lerp(sh + Vector3.DOWN * 0.4 - right * 0.8, pw)
	elif pose_mode == POSE_GRIND and pw > 0.001:  # balance arm out wide
		target = target.lerp(sh - right * reach * 0.85 + Vector3.UP * 0.12 + fwd * 0.1, pw)
		pole = pole.lerp(sh + Vector3.DOWN * 0.6 - fwd * 0.3, pw)
	if support_w > 0.001:
		target = target.lerp(gun_xf * support_local, support_w)
		pole = pole.lerp(sh + Vector3.DOWN * 0.7 - right * 0.4 - fwd * 0.1, support_w)
	if cigar_w > 0.001:
		var ct := sk.global_transform.affine_inverse() * cigar_target_global
		target = target.lerp(ct, cigar_w)
		pole = pole.lerp(sh + Vector3.DOWN * 0.8 - right * 0.6 - fwd * 0.1, cigar_w)
	_two_bone(sk, "L", target, pole)


## Leg directions for the traversal poses, blended in by w (skeleton space, body frame).
func _pose_leg(sk: Skeleton3D, s: String, body_yaw: Basis, w: float) -> void:
	var fwd := body_yaw * Vector3.FORWARD
	var right := body_yaw * Vector3.RIGHT
	var out := right if s == "R" else -right
	var thigh := Vector3.DOWN
	var shin := Vector3.DOWN
	match pose_mode:
		POSE_SLIDE:  # rock-star slide: both knees on the floor, spread, shins trailing
			thigh = (Vector3.DOWN + fwd * 0.25 + out * 0.3)
			shin = (-fwd + Vector3.DOWN * 0.08 + out * 0.1)
		POSE_GRIND:  # surf crouch, feet apart along the rail
			var along := fwd if s == "L" else -fwd
			thigh = (Vector3.DOWN * 0.8 + fwd * 0.45 + along * 0.25 + out * 0.2)
			shin = (Vector3.DOWN * 0.9 - fwd * 0.35 + along * 0.15)
		POSE_KNEEL:  # knees planted, shins folded back along the floor
			thigh = (Vector3.DOWN + fwd * 0.2 + out * 0.2)
			shin = (-fwd + Vector3.DOWN * 0.05 + out * 0.1)
		POSE_SWING:  # legs together, knees up a little
			thigh = (Vector3.DOWN * 0.7 + fwd * 0.7 + out * 0.08)
			shin = (Vector3.DOWN * 0.9 - fwd * 0.35)
	var ul: int = _idx["UpperLeg_" + s]
	var ll: int = _idx["LowerLeg_" + s]
	var fb: int = _idx["Foot_" + s]
	var a := sk.get_bone_global_pose(ul).origin
	var b := sk.get_bone_global_pose(ll).origin
	_aim_bone(sk, ul, b - a, (b - a).normalized().slerp(thigh.normalized(), w))
	b = sk.get_bone_global_pose(ll).origin
	var c := sk.get_bone_global_pose(fb).origin
	_aim_bone(sk, ll, c - b, (c - b).normalized().slerp(shin.normalized(), w))


## Two-bone IK: rotates UpperArm/LowerArm of `side` so the hand bone head lands on
## `target`, bending the elbow toward `pole`.
func _two_bone(sk: Skeleton3D, side: String, target: Vector3, pole: Vector3) -> void:
	var bu: int = _idx["UpperArm_" + side]
	var bl: int = _idx["LowerArm_" + side]
	var bh: int = _idx["Hand_" + side]
	var l: Vector2 = _len[side]
	var s := sk.get_bone_global_pose(bu).origin
	var e := sk.get_bone_global_pose(bl).origin
	var to := target - s
	var dist := clampf(to.length(), absf(l.x - l.y) + 0.001, (l.x + l.y) * 0.999)
	var dir := to.normalized() if to.length_squared() > 1e-8 else Vector3.DOWN
	var pv := pole - s
	var bend := pv - dir * pv.dot(dir)
	if bend.length_squared() < 1e-8:
		bend = dir.cross(Vector3.RIGHT)
	bend = bend.normalized()
	var cos_a := clampf((l.x * l.x + dist * dist - l.y * l.y) / (2.0 * l.x * dist), -1.0, 1.0)
	var a := acos(cos_a)
	var e_want := s + (dir * cos(a) + bend * sin(a)) * l.x
	_aim_bone(sk, bu, e - s, e_want - s)
	var e2 := sk.get_bone_global_pose(bl).origin
	var w := sk.get_bone_global_pose(bh).origin
	_aim_bone(sk, bl, w - e2, (s + dir * dist) - e2)


func _aim_bone(sk: Skeleton3D, b: int, from_v: Vector3, to_v: Vector3) -> void:
	if from_v.length_squared() < 1e-10 or to_v.length_squared() < 1e-10:
		return
	var f := from_v.normalized()
	var tv := to_v.normalized()
	if f.dot(tv) > 0.999999:
		return
	_rot_global(sk, b, Basis(Quaternion(f, tv)))


## Pre-multiplies a skeleton-space rotation onto bone b's current global pose (pivot =
## the bone head); children follow.
func _rot_global(sk: Skeleton3D, b: int, r: Basis) -> void:
	_set_global_basis(sk, b, r * sk.get_bone_global_pose(b).basis)


func _set_global_basis(sk: Skeleton3D, b: int, want: Basis) -> void:
	var p := sk.get_bone_parent(b)
	var pb := sk.get_bone_global_pose(p).basis if p >= 0 else Basis()
	sk.set_bone_pose_rotation(b, (pb.orthonormalized().inverse() * want.orthonormalized()).get_rotation_quaternion())


## Where a bone that faced -Z at rest faces now.
func _current_forward(sk: Skeleton3D, bone: String) -> Vector3:
	var r: Transform3D = _rest[bone]
	var g := sk.get_bone_global_pose(_idx[bone])
	return (g.basis * (r.basis.inverse() * Vector3.FORWARD)).normalized()


## Orthonormal frame with columns (f, p', f x p') where p' is p made perpendicular to f.
static func _frame(f: Vector3, p: Vector3) -> Basis:
	var fx := f.normalized()
	var py := (p - fx * p.dot(fx)).normalized()
	return Basis(fx, py, fx.cross(py))
