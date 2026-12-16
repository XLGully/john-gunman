class_name FxPool
extends Node3D
## Shared, reused, capped one-shot effects for everyone in the scene: particle bursts,
## flash lights, explosion visuals and bullet holes. Purely cosmetic and local: never
## touches gameplay, so in co-op every peer runs its own pool.
##
## Cost control, in order:
##   1. Each burst kind has a draw distance. Small detail (drops, dust) goes first.
##   2. Each kind has a cap. When it is full, effects further than STEAL_M from every
##      local camera are dropped; nearer ones restart the oldest burst of that kind.
##   3. Nodes are reused, so a mag dump allocates nothing once the pool has warmed up.
##
## Distance is measured to the nearest LOCAL player's camera, so splitscreen works too.
## Sizes, counts and colours are presentation constants, not gameplay numbers.

enum Kind { SPARK, DUST, POP, BLOOD, DROPS, GORE, CHUNK, MIST, DEBRIS, SMOKE, AURA_SPARK, CONFETTI }
enum Look { SOLID, GLOW, FLARE, PUFF }

const STEAL_M := 16.0
const MAX_LIGHTS := 6
const LIGHT_FAR_M := 45.0
const MAX_BLASTS := 12
const MAX_HOLES := 160
const CONFETTI_COLORS := [Color(1.0, 0.2, 0.3), Color(0.2, 0.8, 1.0), Color(1.0, 0.85, 0.1), Color(0.4, 1.0, 0.35), Color(0.85, 0.35, 1.0), Color(1, 1, 1)]

# cap = most alive at once, far = draw distance (m), n = particles per burst,
# size / speed = random range, grav = downward pull, damp = drag.
const KINDS: Dictionary = {
	Kind.SPARK: {"cap": 18, "far": 45.0, "n": 8, "life": 0.22, "size": Vector2(0.6, 1.3), "speed": Vector2(6.0, 15.0), "spread": 35.0, "grav": 14.0, "damp": 0.0, "look": Look.GLOW},
	Kind.DUST: {"cap": 10, "far": 20.0, "n": 4, "life": 0.3, "size": Vector2(0.07, 0.14), "speed": Vector2(0.8, 2.2), "spread": 50.0, "grav": -0.4, "damp": 3.0, "look": Look.SOLID},
	Kind.POP: {"cap": 16, "far": 60.0, "n": 1, "life": 0.07, "size": Vector2(0.9, 1.1), "speed": Vector2.ZERO, "spread": 0.0, "grav": 0.0, "damp": 0.0, "look": Look.FLARE},
	Kind.BLOOD: {"cap": 18, "far": 45.0, "n": 8, "life": 0.28, "size": Vector2(0.05, 0.11), "speed": Vector2(3.0, 7.0), "spread": 26.0, "grav": 9.0, "damp": 2.0, "look": Look.SOLID},
	Kind.DROPS: {"cap": 8, "far": 14.0, "n": 3, "life": 0.3, "size": Vector2(0.06, 0.12), "speed": Vector2(0.5, 1.5), "spread": 60.0, "grav": 0.0, "damp": 4.0, "look": Look.SOLID},
	Kind.GORE: {"cap": 10, "far": 50.0, "n": 20, "life": 0.5, "size": Vector2(0.07, 0.16), "speed": Vector2(4.0, 10.0), "spread": 50.0, "grav": 13.0, "damp": 1.5, "look": Look.SOLID},
	Kind.CHUNK: {"cap": 10, "far": 28.0, "n": 7, "life": 0.7, "size": Vector2(0.08, 0.14), "speed": Vector2(4.0, 9.0), "spread": 45.0, "grav": 16.0, "damp": 0.5, "look": Look.SOLID},
	Kind.MIST: {"cap": 4, "far": 14.0, "n": 4, "life": 0.3, "size": Vector2(0.2, 0.3), "speed": Vector2(0.6, 1.4), "spread": 80.0, "grav": -0.3, "damp": 3.5, "look": Look.SOLID},
	Kind.DEBRIS: {"cap": 8, "far": 50.0, "n": 18, "life": 0.6, "size": Vector2(0.08, 0.2), "speed": Vector2(7.0, 16.0), "spread": 75.0, "grav": 22.0, "damp": 1.0, "look": Look.SOLID},
	Kind.SMOKE: {"cap": 6, "far": 32.0, "n": 6, "life": 0.65, "size": Vector2(1.0, 1.7), "speed": Vector2(1.0, 2.6), "spread": 70.0, "grav": -1.5, "damp": 2.5, "look": Look.PUFF},
	Kind.AURA_SPARK: {"cap": 14, "far": 60.0, "n": 26, "life": 0.6, "size": Vector2(1.0, 2.2), "speed": Vector2(6.0, 14.0), "spread": 180.0, "grav": 12.0, "damp": 3.0, "look": Look.GLOW},
	Kind.CONFETTI: {"cap": 10, "far": 30.0, "n": 24, "life": 1.3, "size": Vector2(0.8, 1.2), "speed": Vector2(3.5, 8.0), "spread": 70.0, "grav": 5.0, "damp": 2.0, "look": Look.SOLID},
}

static var _inst: FxPool = null

var _now := 0.0
var _bursts: Dictionary = {}   ## Kind -> {nodes: Array[CPUParticles3D], until: PackedFloat64Array, next: int}
var _meshes: Dictionary = {}
var _mats: Dictionary = {}
var _shrink: Curve
var _grow: Curve
var _lights: Array[OmniLight3D] = []
var _light_peak := PackedFloat32Array()
var _light_left := PackedFloat32Array()
var _light_time := PackedFloat32Array()
var _blasts: Array[Explosion] = []
var _next_blast := 0
var _holes: MultiMesh
var _hole_until := PackedFloat64Array()
var _next_hole := 0
var _cams: Array[Vector3] = []
var _cams_frame := -1


## The pool of the running scene (made on first use, freed with the scene).
static func of(ctx: Node) -> FxPool:
	if ctx == null or not ctx.is_inside_tree():
		return null
	var parent: Node = ctx.get_tree().current_scene
	if parent == null:
		parent = ctx.get_tree().root
	if is_instance_valid(_inst) and _inst.get_parent() == parent and not _inst.is_queued_for_deletion():
		return _inst
	_inst = FxPool.new()
	_inst.name = "FxPool"
	_inst.top_level = true
	parent.add_child(_inst)
	return _inst


func _ready() -> void:
	_shrink = Curve.new()
	_shrink.add_point(Vector2(0.0, 1.0))
	_shrink.add_point(Vector2(1.0, 0.0))
	_grow = Curve.new()
	_grow.add_point(Vector2(0.0, 0.45))
	_grow.add_point(Vector2(0.3, 0.9))
	_grow.add_point(Vector2(1.0, 1.0))
	_build_holes()


func _process(delta: float) -> void:
	_now += delta
	for i in range(_lights.size()):
		if _light_left[i] <= 0.0:
			continue
		_light_left[i] = maxf(_light_left[i] - delta, 0.0)
		var k := _light_left[i] / _light_time[i]
		_lights[i].light_energy = _light_peak[i] * k * k
		_lights[i].visible = _light_left[i] > 0.0
	for i in range(_hole_until.size()):
		if _hole_until[i] > 0.0 and _now >= _hole_until[i]:
			_hole_until[i] = 0.0
			_holes.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


## Metres from pos to the nearest local camera (0 when there is none, e.g. in tests).
func view_distance(pos: Vector3) -> float:
	var frame := Engine.get_process_frames()
	if frame != _cams_frame:
		_cams_frame = frame
		_cams.clear()
		for n in get_tree().get_nodes_in_group("players"):
			var p := n as Player
			if p != null and p.is_local and p.camera != null:
				_cams.append(p.camera.global_position)
		if _cams.is_empty():
			var cam := get_viewport().get_camera_3d()
			if cam != null:
				_cams.append(cam.global_position)
	var best := INF
	for c in _cams:
		best = minf(best, c.distance_squared_to(pos))
	return sqrt(best) if best < INF else 0.0


## How many bursts of every kind are playing (tests / profiling).
func live_bursts() -> int:
	var n := 0
	for kind: int in _bursts:
		for t: float in _bursts[kind]["until"]:
			n += int(t > _now)
	return n


static func burst_cap() -> int:
	var n := 0
	for kind: int in KINDS:
		n += int(KINDS[kind]["cap"])
	return n


## Plays one burst. scale multiplies particle size and speed. Returns false if it was
## too far away or lost out to the cap.
func burst(kind: Kind, pos: Vector3, dir: Vector3, color: Color, scale_by: float = 1.0) -> bool:
	var c: Dictionary = KINDS[kind]
	var d := view_distance(pos)
	if d > float(c["far"]):
		return false
	if not _bursts.has(kind):
		_bursts[kind] = {"nodes": [] as Array[CPUParticles3D], "until": PackedFloat64Array(), "next": 0}
	var ring: Dictionary = _bursts[kind]
	var nodes: Array[CPUParticles3D] = ring["nodes"]
	var until: PackedFloat64Array = ring["until"]
	var i: int = ring["next"]
	if nodes.is_empty() or until[i] > _now:
		if nodes.size() < int(c["cap"]):
			i = nodes.size()
			nodes.append(_make_burst(kind, c))
			until.append(0.0)
		elif d > STEAL_M:
			return false
	if i == int(ring["next"]):
		ring["next"] = (i + 1) % nodes.size()
	until[i] = _now + float(c["life"]) * 1.05
	ring["until"] = until
	var p := nodes[i]
	var size: Vector2 = c["size"]
	var speed: Vector2 = c["speed"]
	p.scale_amount_min = size.x * scale_by
	p.scale_amount_max = size.y * scale_by
	p.initial_velocity_min = speed.x * scale_by
	p.initial_velocity_max = speed.y * scale_by
	p.direction = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.UP
	p.color = color
	p.global_position = pos
	p.visible = true
	p.restart()
	return true


func _make_burst(kind: Kind, c: Dictionary) -> CPUParticles3D:
	var look: Look = c["look"]
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = int(c["n"])
	p.lifetime = float(c["life"])
	p.local_coords = false
	p.spread = float(c["spread"])
	p.gravity = Vector3(0.0, -float(c["grav"]), 0.0)
	p.damping_min = float(c["damp"])
	p.damping_max = float(c["damp"])
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.material_override = _material(look)
	match look:
		Look.GLOW:  # thin streaks that point where they fly
			p.mesh = _mesh("streak")
			p.particle_flag_align_y = true
			p.scale_amount_curve = _shrink
		Look.FLARE:
			p.mesh = _mesh("quad")
			p.scale_amount_curve = _shrink
		Look.PUFF:
			p.mesh = _mesh("quad")
			p.scale_amount_curve = _grow
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = 0.7
			var fade := Gradient.new()
			fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
			fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
			p.color_ramp = fade
		_:
			p.mesh = _mesh("confetti" if kind == Kind.CONFETTI else "cube")
			p.angle_min = 0.0
			p.angle_max = 360.0
			p.particle_flag_rotate_y = kind == Kind.CONFETTI
			p.scale_amount_curve = _shrink
	if kind == Kind.CONFETTI:
		p.angular_velocity_min = -720.0
		p.angular_velocity_max = 720.0
		var ramp := Gradient.new()
		ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		var offsets := PackedFloat32Array()
		for i in range(CONFETTI_COLORS.size()):
			offsets.append(float(i) / float(CONFETTI_COLORS.size()))
		ramp.offsets = offsets
		ramp.colors = PackedColorArray(CONFETTI_COLORS)
		p.color_initial_ramp = ramp
	p.finished.connect(p.hide)
	add_child(p)
	return p


## A quick shadowless flash. At most MAX_LIGHTS at once for the whole scene.
func flash(pos: Vector3, color: Color, energy: float, light_range: float, seconds: float) -> void:
	var d := view_distance(pos)
	if d > LIGHT_FAR_M or seconds <= 0.0:
		return
	var slot := -1
	for i in range(_lights.size()):
		if _light_left[i] <= 0.0:
			slot = i
			break
	if slot < 0:
		if _lights.size() < MAX_LIGHTS:
			var made := OmniLight3D.new()
			made.shadow_enabled = false
			add_child(made)
			_lights.append(made)
			_light_peak.append(0.0)
			_light_left.append(0.0)
			_light_time.append(1.0)
			slot = _lights.size() - 1
		elif d > STEAL_M:
			return
		else:  # take over the dimmest one
			slot = 0
			for i in range(1, _lights.size()):
				if _lights[i].light_energy < _lights[slot].light_energy:
					slot = i
	var l := _lights[slot]
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.visible = true
	l.global_position = pos
	_light_peak[slot] = energy
	_light_left[slot] = seconds
	_light_time[slot] = seconds


## A reusable explosion visual; at the cap the oldest one restarts.
func take_blast() -> Explosion:
	for b in _blasts:
		if not b.visible:
			return b
	if _blasts.size() < MAX_BLASTS:
		var made := Explosion.new()
		add_child(made)
		_blasts.append(made)
		return made
	_next_blast = (_next_blast + 1) % _blasts.size()
	return _blasts[_next_blast]


## A dark scorch quad flush with the surface. All of them are one draw call.
func bullet_hole(pos: Vector3, normal: Vector3, lifetime: float) -> void:
	if normal.length_squared() < 0.01 or lifetime <= 0.0:
		return
	var n := normal.normalized()
	var up := Vector3.UP if absf(n.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	# QuadMesh faces +Z; point +Z along the normal, nudged off the surface against z-fighting.
	var b := Basis.looking_at(-n, up).rotated(n, randf() * TAU)
	_holes.set_instance_transform(_next_hole, Transform3D(b, pos + n * 0.01))
	_hole_until[_next_hole] = _now + lifetime
	_next_hole = (_next_hole + 1) % MAX_HOLES


func _build_holes() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.09)
	_holes = MultiMesh.new()
	_holes.transform_format = MultiMesh.TRANSFORM_3D
	_holes.mesh = quad
	_holes.instance_count = MAX_HOLES
	_hole_until.resize(MAX_HOLES)
	for i in range(MAX_HOLES):
		_holes.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.05, 0.045, 0.04)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _holes
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)  # spread over the whole level
	add_child(mi)


func _mesh(id: String) -> Mesh:
	if not _meshes.has(id):
		if id == "quad":
			_meshes[id] = QuadMesh.new()
		else:
			var b := BoxMesh.new()
			b.size = {"streak": Vector3(0.022, 0.2, 0.022), "confetti": Vector3(0.14, 0.015, 0.09)}.get(id, Vector3.ONE)
			_meshes[id] = b
	return _meshes[id]


func _material(look: Look) -> StandardMaterial3D:
	if not _mats.has(look):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		if look == Look.SOLID:
			m.vertex_color_is_srgb = true
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		elif look == Look.GLOW:
			m.albedo_color = Color(2.2, 2.2, 2.2)  # over 1 so the environment glow picks it up
		else:
			m.albedo_texture = soft_dot()
			m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			m.billboard_keep_scale = true
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.disable_receive_shadows = true
			if look == Look.FLARE:
				m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				m.albedo_color = Color(2.0, 2.0, 2.0)
		_mats[look] = m
	return _mats[look]


static var _dot: GradientTexture2D = null

static func soft_dot() -> GradientTexture2D:
	if _dot == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		_dot = GradientTexture2D.new()
		_dot.width = 64
		_dot.height = 64
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)
		_dot.gradient = g
	return _dot
