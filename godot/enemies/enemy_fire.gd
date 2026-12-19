class_name EnemyFire
extends Node3D
## Every bullet the bad guys have in the air. One per scene, shared by henchmen, captains
## and dying men squeezing the trigger.
##
## Gameplay  : _physics_process sweeps each round from its old spot to its new one, so it
##             hurts whichever Player it reaches, when it gets there. No player is special:
##             in co-op the host runs this and the clients only need fire() for the visuals.
## Cosmetics : slug + short hot tail (two MultiMeshes, two draw calls), muzzle pop, wall
##             sparks and the gunshots. None of it changes who gets hurt.
## Audio     : all enemy guns share a few voices, a minimum gap and a loudness ceiling
##             (enemy_fire.gun_max_db) so a crowd never climbs over a hero's M60.
##
## Numbers live in tuning_ext.json "enemy_fire". Colours and mesh sizes are presentation.

const SLUG_COLOR := Color(1.0, 0.62, 0.34)
const TAIL_COLOR := Color(1.0, 0.55, 0.16)
const MUZZLE_POP := Color(1.0, 0.75, 0.4)
const SLUG_RADIUS := 0.035
const SLUG_LENGTH := 0.24
const TAIL_RADIUS := 0.022
const HOLE_NEAR_M := 14.0  # scorch marks further away are not worth recycling a hero's
var _ak: AudioStream
var _pistol: AudioStream


class Bullet:
	var pos: Vector3
	var prev: Vector3
	var dir: Vector3
	var left: float       ## metres of range to go
	var flown := 0.0
	var damage: float     ## 0 = harmless (dying burst)
	var shooter_id: int   ## he may be dead before it lands
	var spent := false    ## landed this tick; drawn once more, then gone


static var _inst: EnemyFire = null

var _bullets: Array[Bullet] = []
var _slugs: MultiMesh
var _tails: MultiMesh
var _voices: Array[AudioStreamPlayer3D] = []
var _hit_voice: AudioStreamPlayer3D
var _gun_wait := 0.0   ## real seconds until the next gunshot may sound
var shots_heard := 0   ## tests


## The one in the running scene (made on first use, freed with the scene).
static func of(ctx: Node) -> EnemyFire:
	if ctx == null or not ctx.is_inside_tree():
		return null
	var parent: Node = ctx.get_tree().current_scene
	if parent == null:
		parent = ctx.get_tree().root
	if is_instance_valid(_inst) and _inst.get_parent() == parent and not _inst.is_queued_for_deletion():
		return _inst
	_inst = EnemyFire.new()
	_inst.name = "EnemyFire"
	_inst.top_level = true
	parent.add_child(_inst)
	return _inst


## Where to aim so a round meets someone who keeps moving as he is now.
static func lead(from: Vector3, target: Vector3, velocity: Vector3) -> Vector3:
	var speed := maxf(Tuning.get_float("enemy_fire.speed_mps"), 1.0)
	return target + velocity * (from.distance_to(target) / speed)


func _ready() -> void:
	var slug := CapsuleMesh.new()
	slug.radius = SLUG_RADIUS
	slug.height = SLUG_LENGTH
	slug.radial_segments = 8
	slug.rings = 2
	_slugs = _make_layer(slug, SLUG_COLOR, 1.15)
	var tail := CylinderMesh.new()  # a cone: fat at the slug, nothing at the far end
	tail.top_radius = TAIL_RADIUS
	tail.bottom_radius = 0.0
	tail.height = 1.0
	tail.radial_segments = 6
	tail.rings = 0
	_tails = _make_layer(tail, TAIL_COLOR, 1.25)

	_ak = StudioConfig.sound_stream("res://audio/weapons/ak.wav")
	_pistol = StudioConfig.sound_stream("res://audio/weapons/pistol.wav")
	for i in range(maxi(1, Tuning.get_int("enemy_fire.gun_voices"))):
		var v := AudioStreamPlayer3D.new()
		v.max_db = Tuning.get_float("enemy_fire.gun_max_db")
		v.max_distance = Tuning.get_float("enemy_fire.gun_hear_m")
		v.unit_size = Tuning.get_float("enemy_fire.gun_unit_size_m")
		v.attenuation_filter_cutoff_hz = 20500.0  # stays a crisp tak at range, clear of the thump
		add_child(v)
		_voices.append(v)
	_hit_voice = AudioStreamPlayer3D.new()
	_hit_voice.stream = ProceduralSfx.flesh_hit()
	_hit_voice.pitch_scale = 0.7  # duller than a hero's own hits landing
	_hit_voice.max_polyphony = 2
	_hit_voice.volume_db = Tuning.get_float("enemy_fire.hit_player_volume_db")
	_hit_voice.max_db = _hit_voice.volume_db
	add_child(_hit_voice)


## One round from `from` along `dir`. `barrel_from` is a point behind the muzzle that is
## surely on the shooter's side of any wall the barrel pokes through.
func fire(shooter: Node, barrel_from: Vector3, from: Vector3, dir: Vector3, range_m: float,
		damage: float, pistol: bool, volume_db: float) -> void:
	var b := Bullet.new()
	b.dir = dir.normalized()
	b.prev = from
	b.pos = from
	b.left = range_m
	b.damage = damage
	b.shooter_id = shooter.get_instance_id() if shooter != null else 0
	if _bullets.size() >= Tuning.get_int("enemy_fire.max_bullets"):
		_bullets.pop_front()
	_bullets.append(b)
	var fx := FxPool.of(self)
	if fx != null:
		fx.burst(FxPool.Kind.POP, from + b.dir * 0.08, b.dir, MUZZLE_POP, 0.45)
	_gunshot(from, pistol, volume_db)
	# somebody or something is already between his chest and the muzzle
	var r := _sweep(barrel_from, from)
	if not r.is_empty():
		_land(b, r)


func live_bullets() -> int:
	return _bullets.size()


func _physics_process(delta: float) -> void:
	var step := Tuning.get_float("enemy_fire.speed_mps") * delta
	var keep: Array[Bullet] = []
	for b in _bullets:
		if b.spent:
			continue
		keep.append(b)
		b.prev = b.pos
		var to := b.pos + b.dir * minf(step, b.left)
		var r := _sweep(b.pos, to)
		if r.is_empty():
			b.flown += b.pos.distance_to(to)
			b.left -= step
			b.pos = to
			b.spent = b.left <= 0.0
		else:
			_land(b, r)
	_bullets = keep


func _sweep(from: Vector3, to: Vector3) -> Dictionary:
	if from.is_equal_approx(to):
		return {}
	return get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to, GameConst.MASK_ENEMY_SHOT))


func _land(b: Bullet, r: Dictionary) -> void:
	var at: Vector3 = r["position"]
	b.flown += b.pos.distance_to(at)
	b.pos = at
	b.spent = true
	var victim := r["collider"] as Player
	if victim != null:
		if b.damage > 0.0 and not victim.is_downed():
			victim.take_damage(b.damage, instance_from_id(b.shooter_id) as Node if is_instance_id_valid(b.shooter_id) else null)
			_hit_voice.global_position = at
			_hit_voice.play()
		ImpactFx.player_hit(self, at, b.dir)
		return
	ImpactFx.enemy_wall_hit(self, at, r["normal"], b.dir)
	var fx := FxPool.of(self)
	if fx != null and r["collider"] is StaticBody3D and fx.view_distance(at) < HOLE_NEAR_M:
		fx.bullet_hole(at, r["normal"], Tuning.get_float("enemy_fire.hole_lifetime_s"))


## Crowds are rationed: one shot per gap, only on a free voice, none from out of earshot.
func _gunshot(at: Vector3, pistol: bool, volume_db: float) -> void:
	if _gun_wait > 0.0:
		return
	var fx := FxPool.of(self)
	if fx != null and fx.view_distance(at) > Tuning.get_float("enemy_fire.gun_hear_m"):
		return
	for v in _voices:
		if v.playing:
			continue
		_gun_wait = Tuning.get_float("enemy_fire.gun_gap_s")
		shots_heard += 1
		v.stream = _pistol if pistol else _ak
		v.pitch_scale = randf_range(0.93, 1.07)
		v.volume_db = volume_db
		v.global_position = at
		v.play()
		return


# ------------------------------------------------------------------ drawing
func _process(delta: float) -> void:
	_gun_wait -= delta / maxf(Engine.time_scale, 0.05)  # sounds do not slow down with the aura
	var k := Engine.get_physics_interpolation_fraction()
	var tail_m := Tuning.get_float("enemy_fire.tail_m")
	var n := mini(_bullets.size(), _slugs.instance_count)
	for i in range(n):
		var b := _bullets[i]
		var at := b.prev.lerp(b.pos, k)
		var up := Vector3.UP if absf(b.dir.y) < 0.98 else Vector3.RIGHT
		# both meshes stand along +Y: turn +Y to the flight direction
		var basis_y := Basis.looking_at(b.dir, up) * Basis(Vector3.RIGHT, -PI * 0.5)
		_slugs.set_instance_transform(i, Transform3D(basis_y, at))
		var len_m := clampf(b.flown - b.prev.distance_to(b.pos) * (1.0 - k), 0.05, tail_m)  # never behind the muzzle
		_tails.set_instance_transform(i, Transform3D(basis_y * Basis.from_scale(Vector3(1.0, len_m, 1.0)), at - b.dir * len_m * 0.5))
	_slugs.visible_instance_count = n
	_tails.visible_instance_count = n


func _make_layer(mesh: Mesh, color: Color, glow: float) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = Tuning.get_int("enemy_fire.max_bullets")
	mm.visible_instance_count = 0
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r * glow, color.g * glow, color.b * glow)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)  # spread over the whole level
	add_child(mi)
	return mm
