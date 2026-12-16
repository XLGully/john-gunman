class_name CameraArm
extends Node3D
## Third-person camera boom. Child of the player's head pivot; the camera sits on it.
## A small ball is swept head -> shoulder -> up -> back, so every leg starts somewhere
## known to be clear. (A plain SpringArm3D started at the shoulder, which is outside the
## player's capsule: next to a wall it began INSIDE the wall and saw through it.)
## Squeezed against a wall the camera slides in and rises to look over the hero.

# Presentation constants (feel of the camera rig, not gameplay numbers).
const SIDE := 1.05
const UP := 0.3
const UP_SQUEEZED := 0.75   ## height when the shoulder side is fully blocked
const BACK := 3.2
const RADIUS := 0.2         ## > near-plane corner distance plus shake offset, < capsule radius
const EASE_OUT := 9.0       ## per second; pulling in is instant
const HIDE_BODY_M := 0.55   ## closer to the head than this and the hero would fill the view

var body: Node3D            ## the player (excluded from the sweep)
var too_close := false      ## hide the hero model while true

var _side := SIDE
var _up := UP
var _back := BACK
var _q := PhysicsShapeQueryParameters3D.new()


func setup(player: CollisionObject3D) -> void:
	body = player
	var ball := SphereShape3D.new()
	ball.radius = RADIUS
	_q.shape = ball
	_q.collision_mask = GameConst.LAYER_WORLD | GameConst.LAYER_DOORS
	_q.exclude = [player.get_rid()]


func _physics_process(delta: float) -> void:
	update(delta)


func update(delta: float) -> void:
	var pivot := get_parent() as Node3D
	var b := pivot.global_basis.orthonormalized()
	var at := pivot.global_position
	var k := 1.0 - exp(-EASE_OUT * delta)
	_side = _reach(at, b.x, SIDE, _side, k)
	at += b.x * _side
	_up = _reach(at, b.y, lerpf(UP_SQUEEZED, UP, _side / SIDE), _up, k)
	at += b.y * _up
	_back = _reach(at, b.z, BACK, _back, k)
	at += b.z * _back
	global_position = at
	too_close = at.distance_to(pivot.global_position) < HIDE_BODY_M


## How far the ball gets from `from` along `dir`: never past a wall, eased when opening up.
func _reach(from: Vector3, dir: Vector3, want: float, now: float, k: float) -> float:
	_q.transform = Transform3D(Basis(), from)
	_q.motion = dir * want
	var free := get_world_3d().direct_space_state.cast_motion(_q)
	return minf(want * free[0], lerpf(now, want, k))
