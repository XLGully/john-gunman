class_name SpinnerBody
extends StaticBody3D
## Live half of KitSpinner: turns the deck (players standing on it are carried round) and the
## sweeping arms, and knocks back anyone an arm catches who is not knee sliding.
## A plain static body moved by hand: _carry() moves riders exactly, with no engine platform
## velocity on top. The angle depends only on `clock`, so co-op only needs the host to share that one number.

var piece: KitSpinner
var clock := 0.0
var _arms: Node3D
var _cooldowns: Dictionary = {}


func _ready() -> void:
	collision_layer = GameConst.LAYER_WORLD
	collision_mask = 0
	var deck := KitPiece.new()
	deck.look = piece.look
	add_child(deck)
	KitSpinner.build_deck(deck, piece)
	deck._commit()
	var cs := CollisionShape3D.new()
	if piece.shape == KitSpinner.Shape.DISC:
		var c := CylinderShape3D.new()
		c.radius = piece.radius
		c.height = KitSpinner.THICK
		cs.shape = c
	else:
		var b := BoxShape3D.new()
		b.size = Vector3(piece.plank_width, KitSpinner.THICK, piece.radius * 2.0)
		cs.shape = b
		cs.rotation.y = deg_to_rad(piece.start_deg)
	cs.position.y = -KitSpinner.THICK * 0.5
	add_child(cs)
	if piece.arms > 0:
		_arms = Node3D.new()
		_arms.top_level = true
		add_child(_arms)
		_arms.global_transform = piece.global_transform
		var m := KitPiece.new()
		m.look = piece.look
		_arms.add_child(m)
		KitSpinner.build_arms(m, piece)
		m._commit()
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.2, 0.12)
		l.light_energy = 1.6
		l.omni_range = piece.radius + 3.0
		l.position.y = 3.2
		_arms.add_child(l)


func _physics_process(delta: float) -> void:
	clock += delta
	var was := global_transform
	global_transform = piece.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(piece.speed_deg) * clock), Vector3.ZERO)
	_carry(global_transform * was.affine_inverse())
	if _arms == null:
		return
	_arms.global_transform = piece.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(piece.arm_speed_deg) * clock), Vector3.ZERO)
	for n in get_tree().get_nodes_in_group("players"):
		var p := n as Player
		if p != null and not p.is_downed() and p.traversal.mode == Traversal.Mode.NONE and clock >= float(_cooldowns.get(p, 0.0)):
			_check(p)


## Moves whoever stands on the deck by exactly what the deck moved.
func _carry(step: Transform3D) -> void:
	for n in get_tree().get_nodes_in_group("players"):
		var p := n as Player
		if p == null or p.traversal.is_attached():
			continue
		var at := to_local(p.global_position)
		if at.y > -0.2 and at.y < 0.25 and _over_deck(at):
			p.global_position = step * p.global_position
			if p.traversal.mode == Traversal.Mode.SLIDE:  # a slide stays true to the deck
				p.traversal._slide_dir = step.basis * p.traversal._slide_dir


func _over_deck(at: Vector3) -> bool:
	if piece.shape == KitSpinner.Shape.DISC:
		return Vector2(at.x, at.z).length() < piece.radius + 0.2
	var q := at.rotated(Vector3.UP, -deg_to_rad(piece.start_deg))
	return absf(q.x) < piece.plank_width * 0.5 + 0.2 and absf(q.z) < piece.radius + 0.2


func _check(p: Player) -> void:
	var at := _arms.global_transform.affine_inverse() * p.global_position
	if at.y < -0.3 or at.y > 2.0:
		return
	var r := Vector2(at.x, at.z).length()
	if r < 0.5 or r > piece.radius:
		return
	for i in range(piece.arms):
		var local := at.rotated(Vector3.UP, -TAU * i / piece.arms)  # this arm lies along -Z
		if local.z < 0.0 and absf(local.x) < Tuning.get_float("spinner.arm_hit_m"):
			_cooldowns[p] = clock + Tuning.get_float("traps.retrigger_s")
			var dir := _arms.global_basis * Vector3.RIGHT.rotated(Vector3.UP, TAU * i / piece.arms)
			dir *= -signf(piece.arm_speed_deg)  # the way the arm is travelling
			p.traversal.knock(dir.normalized() * Tuning.get_float("spinner.arm_knockback_mps"))
			p.take_damage(Tuning.get_float("traps.damage"), self)
			ImpactFx.flesh_hit(p, p.get_chest_position(), dir)
			Events.hud_message.emit(p, "SLIDE UNDER THE ARM  (C)", 1.5)
			return
