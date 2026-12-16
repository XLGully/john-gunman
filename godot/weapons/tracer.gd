class_name Tracer
extends MeshInstance3D
## Short-lived stretched box between two points (bullet tracers, ricochets), or a
## travelling streak (spawn_moving) that flies from muzzle to impact.

static var _box: BoxMesh = null
static var _materials: Dictionary = {}

var _life := 0.05
var _moving := false
var _from := Vector3.ZERO
var _dir := Vector3.FORWARD
var _dist := 0.0
var _travel := 0.0
var _seg := 1.0
var _speed := 1.0
var _width := 0.04


static func spawn(ctx: Node, from: Vector3, to: Vector3, color: Color, width: float, life: float) -> void:
	if ctx == null or not ctx.is_inside_tree():
		return
	var length := from.distance_to(to)
	if length < 0.05:
		return
	var parent: Node = ctx.get_tree().current_scene
	if parent == null:
		parent = ctx.get_tree().root
	var t := Tracer.new()
	t._life = life
	t.mesh = _get_box()
	t.material_override = _get_material(color)
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(t)
	var dir := (to - from) / length
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	var b := Basis.looking_at(dir, up) * Basis.from_scale(Vector3(width, width, length))
	t.global_transform = Transform3D(b, (from + to) * 0.5)


## A bright streak of length seg_len travelling from `from` to `to` at speed m/s.
static func spawn_moving(ctx: Node, from: Vector3, to: Vector3, color: Color, width: float,
		seg_len: float, speed: float) -> void:
	if ctx == null or not ctx.is_inside_tree():
		return
	var length := from.distance_to(to)
	if length < 0.05 or speed <= 0.0:
		return
	var parent: Node = ctx.get_tree().current_scene
	if parent == null:
		parent = ctx.get_tree().root
	var t := Tracer.new()
	t._moving = true
	t._from = from
	t._dir = (to - from) / length
	t._dist = length
	t._seg = maxf(seg_len, 0.05)
	t._speed = speed
	t._width = width
	t._life = (length + t._seg) / speed
	t.mesh = _get_box()
	t.material_override = _get_material(color)
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(t)
	t._place()


## Fatter streak that stays fat while it travels (_place rebuilds the transform).
func widen(mult: float) -> void:
	_width *= mult
	if _moving:
		_place()
	else:
		global_transform.basis = global_transform.basis * Basis.from_scale(Vector3(mult, mult, 1.0))


func _place() -> void:
	var head := minf(_travel + _seg, _dist)
	var tail := minf(_travel, _dist)
	var seg_l := maxf(head - tail, 0.01)
	var up := Vector3.UP if absf(_dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	var b := Basis.looking_at(_dir, up) * Basis.from_scale(Vector3(_width, _width, seg_l))
	global_transform = Transform3D(b, _from + _dir * (tail + head) * 0.5)


static func _get_box() -> BoxMesh:
	if _box == null:
		_box = BoxMesh.new()
		_box.size = Vector3.ONE
	return _box


static func _get_material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = color
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 3.0
		_materials[key] = m
	return _materials[key]


func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	if _moving:
		# first frame: the streak starts at the muzzle, so the shot reads instantly
		_travel += _speed * delta
		_place()
