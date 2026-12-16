class_name Explosion
extends Node3D
## Area damage + ragdoll launch + VFX. detonate() is the one entry point used by
## barrels, grenades, explosive tips and the aura-end shockwave.
##
## Instigator rules: if the instigator is a Player with Pure Aura active, radius is
## scaled by aura.explosion_scale and damage by the aura damage multiplier.

## Visuals are FxPool-owned and reused: a fast fireball and shock ring here, plus the
## pool's flash light, debris and smoke for real blasts (with_sound).

const BALL_S := 0.22      ## fireball: full size almost at once, gone before it hides anyone
const RING_S := 0.32
const SOUND_TAIL_S := 1.2
const DEBRIS_COLOR := Color(0.16, 0.14, 0.12)
const EMBER_COLOR := Color(1.0, 0.55, 0.15)
const SMOKE_COLOR := Color(0.2, 0.19, 0.18, 0.4)

## Hot centre, ragged edge that burns away from the rim inwards: reads as fire, not as a
## dome, and you can see enemies through it almost at once.
const FIRE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, blend_mix;
instance uniform vec4 tint : source_color = vec4(1.0, 0.5, 0.12, 1.0);
instance uniform float burn = 0.0;
instance uniform float seed_v = 0.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 q = lp * 4.0 + vec3(seed_v);
	float n = sin(q.x * 1.7 + sin(q.y * 2.3)) * sin(q.y * 1.9 + sin(q.z * 2.1)) * sin(q.z * 1.8 + sin(q.x * 2.7));
	n += 0.5 * sin(q.x * 4.1 + q.y * 3.3) * sin(q.z * 4.7 - q.x * 2.0);
	float body = facing + 0.28 * n;
	float a = smoothstep(burn, burn + 0.3, body);
	vec3 hot = mix(tint.rgb, vec3(1.0, 0.92, 0.65), smoothstep(burn + 0.35, burn + 0.85, body) * (1.0 - burn));
	ALBEDO = hot * mix(2.4, 1.1, burn);
	ALPHA = a * (1.0 - burn * burn) * 0.9;
}
"""

static var _fire_mat: ShaderMaterial = null
static var _sphere: SphereMesh = null
static var _torus: TorusMesh = null

var _life := 0.0
var _t := 0.0
var _radius := 4.0
var _color := Color(1.0, 0.55, 0.15)
var _ball: MeshInstance3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _boom: AudioStreamPlayer3D


static func detonate(ctx: Node, pos: Vector3, radius: float, damage: float, instigator: Node,
		flags: int, launch_mult: float = 1.0) -> void:
	if ctx == null or not ctx.is_inside_tree():
		return
	var tree := ctx.get_tree()
	var p := instigator as Player
	if p != null:
		radius *= p.get_explosion_scale()
		damage *= p.get_damage_mult()
	flags |= GameConst.HIT_EXPLOSION

	for n in tree.get_nodes_in_group("enemies") + tree.get_nodes_in_group("dying"):
		var h := n as Henchman
		if h != null and h.global_position.distance_to(pos) <= radius:
			h.take_hit(damage, instigator, pos, flags, launch_mult)
	for n in tree.get_nodes_in_group("explosive_props"):
		var prop := n as ExplosiveProp
		if prop != null and prop.global_position.distance_to(pos) <= radius:
			prop.take_hit(damage, instigator, pos, flags)
	var corpse_speed := Tuning.get_float("henchman.ragdoll_impulse") * Tuning.get_float("explosions.ragdoll_launch_mult") * launch_mult
	for n in tree.get_nodes_in_group("corpses"):
		var c := n as RigidBody3D
		if c != null:
			var d := c.global_position.distance_to(pos)
			if d <= radius:
				var dir := (c.global_position - pos + Vector3.UP * 0.6).normalized()
				c.linear_velocity += dir * corpse_speed * (1.0 - 0.5 * d / maxf(radius, 0.01))
				c.angular_velocity += Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	var player_scale := Tuning.get_float("explosions.player_damage_scale")
	if player_scale > 0.0:
		for n in tree.get_nodes_in_group("players"):
			var pl := n as Player
			if pl != null and pl.global_position.distance_to(pos) <= radius:
				pl.take_damage(damage * player_scale, null)

	var is_shockwave := (flags & GameConst.HIT_SHOCKWAVE) != 0
	spawn_vfx(ctx, pos, radius, Color(1.0, 0.85, 0.3) if is_shockwave else Color(1.0, 0.5, 0.12), not is_shockwave)
	if not is_shockwave:
		Events.explosion.emit(pos, radius, instigator)


## Visual (and optional boom) only. Also used for the handshake pulse. with_sound marks a
## real blast, which also throws debris and leaves a little fast-clearing smoke.
static func spawn_vfx(ctx: Node, pos: Vector3, radius: float, color: Color, with_sound: bool) -> void:
	var pool := FxPool.of(ctx)
	if pool == null:
		return
	pool.take_blast()._play(pos, radius, color, with_sound)
	pool.flash(pos + Vector3.UP * 0.3, color, 10.0, radius * 3.0, 0.25)
	if not with_sound:
		return
	var size := clampf(radius / 4.0, 0.5, 1.6)
	pool.burst(FxPool.Kind.POP, pos, Vector3.UP, Color(1.0, 0.9, 0.7), radius * 1.3)
	pool.burst(FxPool.Kind.DEBRIS, pos, Vector3.UP, DEBRIS_COLOR, size)
	pool.burst(FxPool.Kind.SPARK, pos, Vector3.UP, EMBER_COLOR, size * 1.6)
	pool.burst(FxPool.Kind.SMOKE, pos, Vector3.UP, SMOKE_COLOR, size)


func _ready() -> void:
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radius = 1.0
		_sphere.height = 2.0
		_sphere.radial_segments = 16
		_sphere.rings = 8
		_torus = TorusMesh.new()
		_torus.inner_radius = 0.93
		_torus.outer_radius = 1.0
		_torus.rings = 32
		_torus.ring_segments = 6
		var sh := Shader.new()
		sh.code = FIRE_SHADER
		_fire_mat = ShaderMaterial.new()
		_fire_mat.shader = sh
	_ball = _make_mesh(_sphere, _fire_mat)
	_ring_mat = _make_material()
	_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ring = _make_mesh(_torus, _ring_mat)
	_boom = AudioStreamPlayer3D.new()
	_boom.unit_size = 12.0
	add_child(_boom)
	visible = false
	set_process(false)


func _make_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _make_mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _play(pos: Vector3, radius: float, color: Color, with_sound: bool) -> void:
	_t = 0.0
	_radius = radius
	_color = color
	_life = RING_S
	global_position = pos
	visible = true
	set_process(true)
	_ball.set_instance_shader_parameter("tint", color)
	_ball.set_instance_shader_parameter("seed_v", randf() * 20.0)
	_boom.stop()
	if with_sound:
		_life = SOUND_TAIL_S
		_boom.stream = ProceduralSfx.boom()
		_boom.pitch_scale = randf_range(0.85, 1.1)
		_boom.play()
	_update_shape()


func _process(delta: float) -> void:
	_t += delta
	if _t >= _life:
		visible = false
		set_process(false)
		return
	_update_shape()


func _update_shape() -> void:
	var k := clampf(_t / BALL_S, 0.0, 1.0)
	_ball.visible = k < 1.0
	if _ball.visible:
		_ball.scale = Vector3.ONE * _radius * lerpf(0.35, 1.0, 1.0 - pow(1.0 - k, 4.0))
		_ball.set_instance_shader_parameter("burn", k)
	var r := clampf(_t / RING_S, 0.0, 1.0)
	_ring.visible = r < 1.0
	if _ring.visible:
		var w := _radius * 1.25 * maxf(1.0 - pow(1.0 - r, 3.0), 0.1)
		_ring.scale = Vector3(w, 1.0, w)
		var c := _color * 1.6
		c.a = (1.0 - r) * 0.8
		_ring_mat.albedo_color = c
