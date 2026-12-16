@tool
class_name TrapZone
extends Area3D
## Live half of KitTrap: animated lasers or blades plus the hit test. A player inside who is
## not knee sliding takes traps.damage and is thrown back the way they came.

const LASER_HEIGHTS: Array[float] = [1.3, 1.75, 2.2, 2.65, 3.1]
const BLADE_X: Array[float] = [-2.4, 0.0, 2.4]
const BLADE_Y := 2.5
const BLADE_R := 1.2

var blades := false
var _t := 0.0
var _movers: Array[Node3D] = []
var _cooldowns: Dictionary = {}


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	collision_layer = 0
	collision_mask = GameConst.LAYER_PLAYERS
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(7.6, 2.4, 0.3)
	cs.shape = b
	cs.position.y = 2.4
	add_child(cs)
	if blades:
		for x in BLADE_X:
			var arm := _mesh(BoxMesh.new(), "steel")
			(arm.mesh as BoxMesh).size = Vector3(0.14, 1.6, 0.14)
			arm.position = Vector3(x, BLADE_Y + 0.8, 0.12)
			var d := _blade()
			d.position = Vector3(x, BLADE_Y, 0)
			_movers.append(d)
	else:
		for y in LASER_HEIGHTS:
			var m := _mesh(BoxMesh.new(), "laser")
			(m.mesh as BoxMesh).size = Vector3(7.0, 0.045, 0.045)
			m.position.y = y
			_movers.append(m)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.15, 0.1)
	l.light_energy = 1.4
	l.omni_range = 7.0
	l.position.y = 2.2
	add_child(l)


func _mesh(m: Mesh, mat: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = KitTheme.mat(0, mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Toothed saw disc, flat-shaded.
func _blade() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	for s: float in [-1.0, 1.0]:
		st.set_normal(Vector3(0, 0, s))
		for i in range(16):
			var a0 := TAU * i / 16.0
			var a1 := TAU * (i + 1) / 16.0
			var p0 := Vector3(cos(a0), sin(a0), 0) * BLADE_R * 0.8
			var p1 := Vector3(cos(a1), sin(a1), 0) * BLADE_R * 0.8
			var tip := Vector3(cos(a1), sin(a1), 0) * BLADE_R
			for tri: Array in [[Vector3.ZERO, p0, p1], [p0, tip, p1]]:
				var order: Array = [0, 2, 1] if s > 0.0 else [0, 1, 2]
				for k: int in order:
					st.add_vertex((tri[k] as Vector3) + Vector3(0, 0, s * 0.02))
	return _mesh(st.commit(), "steel")


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	for i in range(_movers.size()):
		if blades:
			_movers[i].rotation.z = _t * 14.0 * (1.0 if i % 2 == 0 else -1.0)
		else:
			_movers[i].scale = Vector3(1.0, 1.0 + 0.5 * sin(_t * 23.0 + i * 1.7), 1.0 + 0.5 * sin(_t * 19.0 + i))
	for b in get_overlapping_bodies():
		var p := b as Player
		if p == null or p.is_downed() or p.traversal.mode != Traversal.Mode.NONE or _t < float(_cooldowns.get(p, 0.0)):
			continue
		_cooldowns[p] = _t + Tuning.get_float("traps.retrigger_s")
		var side := signf(to_local(p.global_position).z)
		var back := global_basis.z.normalized() * (side if side != 0.0 else 1.0)
		p.traversal.knock(back * Tuning.get_float("traps.knockback_mps"))
		p.take_damage(Tuning.get_float("traps.damage"), self)
		ImpactFx.flesh_hit(p, p.get_chest_position(), back)
		Events.hud_message.emit(p, "SLIDE UNDER IT  (C)", 1.5)
