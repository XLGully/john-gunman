class_name M60
extends Node3D
## M60: hitscan, hipfire only, no spin-up, no heat. Fed by big belts (m60.belt_rounds).
##
## Reload    : R, or by itself when the belt runs out. While he swaps belts a marker runs
##             along a bar; R again in the marked zone: dead centre ("perfect") slams the
##             belt in at once, anywhere else in it ("good") halves what is left. Miss and it
##             jams a moment. Never a fire-rate boost.
##             A perfect one also adds m60.reload_perfect_mult_bonus to the multiplier, if at
##             least m60.reload_bonus_min_spent of the belt was gone (no topping up for free).
##             Spare belts are endless. Pure Aura finishes a reload on the spot and the belt doesn't
##             run down while it lasts.
## Rate      : m60.fire_rate_rpm * fire_rate_mult (Heavy Barrel)
##             * wind-up: base rate for the first m60.ramp_slow_rounds of a burst, then up to
##               m60.ramp_top_mult over the next m60.ramp_rounds. Letting go starts it over
##             * Momentum bonus (combo_fire_rate_bonus_at_max scaled by combo)
##             * Hair Trigger ramp (hold_ramp_max_mult over m60.hold_ramp_time_s)
## Accuracy  : random direction inside a cone of m60.hipfire_spread_deg
## Pierce    : every round passes through up to 1 + m60.pierce_count (+ upgrade m60.pierce)
##             enemies, losing m60.pierce_damage_falloff of its damage per body passed.
##             World, doors and explosive props stop it.
## Upgrades  : pierce, ricochet_chance, explosive_every, burn_s, knockback (via Henchman)
## Feel      : travelling tracers, randomized muzzle flash (light + star burst + cone),
##             ejected brass, viewmodel kick, ramping camera shake (Player.add_fire_shake),
##             wall sparks / dust / bullet holes, red puffs + thwap on bodies. Numbers: feel.*

const TRACER_COLOR := Color(1.0, 0.85, 0.4)
const RICOCHET_COLOR := Color(0.7, 0.9, 1.0)

var owner_player: Player = null
var trigger_held := false
var shots_fired := 0

var belt := 0              ## rounds left on this belt
var reloading := false
var reload_tried := false  ## one go at the timing per reload
var reload_hit := false    ## ...and it landed
var zone_at := 0.5         ## centre of this reload's timing zone, 0..1 along the bar
var _reload_t := 0.0
var _reload_len := 1.0
var _accum := 1.0
var _belt_audio: AudioStreamPlayer3D
var _belt_mesh: Node3D     ## the belt hanging off the gun (hidden while he swaps it)
var _hold_t := 0.0
var burst := 0             ## rounds fired since the trigger was last pulled
var _muzzle: Marker3D
var _flash_light: OmniLight3D
var _flash_mesh: MeshInstance3D
var _flash_root: Node3D
var _flash_cone: MeshInstance3D
var _flash_prongs: Array[Node3D] = []
var _flash_t := 0.0
var _audio: AudioStreamPlayer3D
var _hit_audio: AudioStreamPlayer3D
var _head_audio: AudioStreamPlayer3D
var _rico_audio: AudioStreamPlayer3D
var _last_rico_ms := -100000
var _body: MeshInstance3D
var _kick := 0.0
var _kick_roll := 0.0
var _model: Node3D        ## BOAR-60 visual (art/weapons/boar60.glb), null = grey-box fallback
var _belt_feed: Node3D    ## where a new belt goes in
var _eject: Node3D        ## casing ejection port

const MODEL_PATH := "res://art/weapons/boar60.glb"
const BOX_GRIP := Vector3(0.0, -0.09, -0.1)  ## palm point on the grey-box gun


func _ready() -> void:
	var gun_mat := StandardMaterial3D.new()
	gun_mat.albedo_color = Color(0.12, 0.13, 0.12)
	gun_mat.metallic = 0.6
	gun_mat.roughness = 0.5
	_muzzle = Marker3D.new()
	_muzzle.position = Vector3(0, 0.01, -1.17)
	add_child(_muzzle)
	_load_model()
	belt = belt_size()
	if _model == null:  # grey-box fallback
		_body = _make_box(Vector3(0.09, 0.12, 0.95), Vector3(0, 0, -0.35), gun_mat)
		_make_box(Vector3(0.05, 0.05, 0.4), Vector3(0, 0.01, -0.95), gun_mat)  # barrel
		_make_box(Vector3(0.14, 0.12, 0.16), Vector3(0.09, -0.05, -0.25), gun_mat)  # belt box
		_make_box(Vector3(0.06, 0.16, 0.08), Vector3(0, -0.12, -0.1), gun_mat)  # grip
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.75, 0.35)
	_flash_light.omni_range = 7.0
	_flash_light.light_energy = 0.0
	_muzzle.add_child(_flash_light)
	_flash_root = Node3D.new()
	_muzzle.add_child(_flash_root)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.85, 0.5)
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.7, 0.3)
	fm.emission_energy_multiplier = 8.0
	_flash_mesh = MeshInstance3D.new()
	var q := SphereMesh.new()
	q.radius = 0.07
	q.height = 0.14
	_flash_mesh.mesh = q
	_flash_mesh.material_override = fm
	_flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash_root.add_child(_flash_mesh)
	# forward cone of flame
	_flash_cone = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.07
	cone.height = 0.35
	cone.radial_segments = 8
	cone.rings = 1
	_flash_cone.mesh = cone
	_flash_cone.material_override = fm
	_flash_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash_cone.rotation.x = -PI * 0.5
	_flash_root.add_child(_flash_cone)
	# star prongs around the muzzle
	var prong_mesh := BoxMesh.new()
	prong_mesh.size = Vector3(0.022, 0.16, 0.022)
	for i in range(4):
		var pivot := Node3D.new()
		pivot.rotation.z = TAU * float(i) / 4.0
		_flash_root.add_child(pivot)
		var prong := MeshInstance3D.new()
		prong.mesh = prong_mesh
		prong.material_override = fm
		prong.position.y = 0.08
		prong.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(prong)
		_flash_prongs.append(pivot)
	_flash_root.visible = false
	_audio = AudioStreamPlayer3D.new()
	var rnd := AudioStreamRandomizer.new()
	rnd.add_stream(-1, StudioConfig.sound_stream("res://audio/weapons/m60.wav"))
	rnd.random_pitch = 1.0 + Tuning.get_float("feel.gunshot_pitch_var")
	rnd.random_volume_offset_db = 1.5
	_audio.stream = rnd
	_audio.max_polyphony = 8
	_audio.volume_db = Tuning.get_float("feel.gunshot_volume_db")
	_muzzle.add_child(_audio)
	_hit_audio = AudioStreamPlayer3D.new()
	_hit_audio.top_level = true
	_hit_audio.stream = ProceduralSfx.flesh_hit()
	_hit_audio.max_polyphony = 4
	_hit_audio.volume_db = Tuning.get_float("feel.impact_hit_volume_db")
	add_child(_hit_audio)
	_head_audio = AudioStreamPlayer3D.new()
	_head_audio.top_level = true
	_head_audio.stream = ProceduralSfx.headshot()
	_head_audio.max_polyphony = 3
	_head_audio.unit_size = 14.0
	_head_audio.volume_db = Tuning.get_float("feel.headshot_volume_db")
	add_child(_head_audio)
	_rico_audio = AudioStreamPlayer3D.new()
	_rico_audio.top_level = true
	var rr := AudioStreamRandomizer.new()
	for v in range(ProceduralSfx.RICOCHET_VARIANTS):
		rr.add_stream(-1, ProceduralSfx.ricochet(v))
	rr.random_pitch = 1.0 + Tuning.get_float("feel.ricochet_pitch_var")
	rr.random_volume_offset_db = 2.0
	_rico_audio.stream = rr
	_rico_audio.max_polyphony = 3
	_rico_audio.volume_db = Tuning.get_float("feel.ricochet_volume_db")
	_rico_audio.unit_size = 6.0
	add_child(_rico_audio)
	_belt_audio = AudioStreamPlayer3D.new()
	_belt_audio.volume_db = Tuning.get_float("feel.reload_volume_db")
	add_child(_belt_audio)


## Movie ricochet whine on some wall/metal hits: random chance plus a minimum gap
## so a sustained burst gives an occasional "pee-yowww", never a constant whine.
func _maybe_ricochet_sound(pos: Vector3) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_rico_ms < int(Tuning.get_float("feel.ricochet_min_gap_s") * 1000.0):
		return
	if randf() >= Tuning.get_float("feel.ricochet_sound_chance"):
		return
	_last_rico_ms = now
	_rico_audio.global_position = pos
	_rico_audio.play()


## BOAR-60 (original design, origin = right-hand grip, barrel -Z). Its sockets place the
## muzzle and the ejection port; the belt sways on its own loop.
func _load_model() -> void:
	if not ResourceLoader.exists(MODEL_PATH):
		return
	var ps := load(MODEL_PATH) as PackedScene
	if ps == null:
		return
	_model = ps.instantiate() as Node3D
	add_child(_model)
	var mz := _model.find_child("socket_muzzle", true, false) as Node3D
	if mz != null:
		_muzzle.position = _rel_pos(mz)
	_eject = _model.find_child("socket_eject", true, false) as Node3D
	_belt_mesh = _model.find_child("boar60_belt", true, false) as Node3D
	_belt_feed = _model.find_child("socket_belt_feed", true, false) as Node3D
	for n in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in range(mi.get_surface_override_material_count()):
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m != null:
				m = m.duplicate() as BaseMaterial3D
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
				mi.set_surface_override_material(i, m)
	var ap := _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null and ap.has_animation("belt_sway_loop"):
		ap.get_animation("belt_sway_loop").loop_mode = Animation.LOOP_LINEAR
		ap.play("belt_sway_loop")


func _rel_pos(n: Node3D) -> Vector3:
	var xf := Transform3D()
	var cur: Node = n
	while cur != null and cur != self:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf.origin


## Where the firing hand's palm sits, in gun space (the hand IK mounts the gun here).
func grip_offset() -> Vector3:
	return Vector3.ZERO if _model != null else BOX_GRIP


func get_muzzle_position() -> Vector3:
	return _muzzle.global_position


## Where this burst is in its wind-up: 1 = base rate.
func ramp_mult() -> float:
	var k := float(burst - Tuning.get_int("m60.ramp_slow_rounds")) / maxf(Tuning.get_float("m60.ramp_rounds"), 1.0)
	return lerpf(1.0, Tuning.get_float("m60.ramp_top_mult"), clampf(k, 0.0, 1.0))


func shots_per_second() -> float:
	var rate := Tuning.get_float("m60.fire_rate_rpm") / 60.0
	rate *= Tuning.get_mod("m60.fire_rate_mult", 1.0) * ramp_mult()
	var momentum := Tuning.get_mod("m60.combo_fire_rate_bonus_at_max", 0.0)
	if momentum > 0.0 and owner_player != null:
		var top := Tuning.get_float("combo.max_mult")
		var k := clampf((owner_player.combo.mult() - 1.0) / maxf(top - 1.0, 0.001), 0.0, 1.0)
		rate *= 1.0 + momentum * k
	var ramp_max := Tuning.get_mod("m60.hold_ramp_max_mult", 1.0)
	if ramp_max > 1.0:
		var k2 := clampf(_hold_t / maxf(Tuning.get_float("m60.hold_ramp_time_s"), 0.01), 0.0, 1.0)
		rate *= lerpf(1.0, ramp_max, k2)
	return rate


# ------------------------------------------------------------------ belt and reload
func belt_size() -> int:
	return maxi(1, Tuning.get_int("m60.belt_rounds") + roundi(Tuning.get_mod("m60.belt_add", 0.0)))


func is_firing() -> bool:
	return trigger_held and not reloading


## 0..1 along the reload bar.
func reload_progress() -> float:
	return clampf(_reload_t / maxf(_reload_len, 0.01), 0.0, 1.0) if reloading else 0.0


## Where the left hand brings the new belt.
func belt_feed_position() -> Vector3:
	return _belt_feed.global_position if _belt_feed != null else global_position + global_basis.y * 0.15


## R: starts a reload, or takes the one shot at the timing zone.
func press_reload() -> void:
	if not reloading:
		start_reload()
		return
	if reload_tried:
		return
	reload_tried = true
	var off := absf(reload_progress() - zone_at)
	if off <= Tuning.get_float("m60.reload_perfect_w") * 0.5:
		var spent := 1.0 - float(belt) / float(belt_size())
		_finish_reload("perfect")
		if spent >= Tuning.get_float("m60.reload_bonus_min_spent"):
			owner_player.combo.add_perfect_reload()
	elif off <= Tuning.get_float("m60.reload_zone_w") * 0.5:
		reload_hit = true
		_reload_len = _reload_t + (_reload_len - _reload_t) * Tuning.get_float("m60.reload_good_mult")
		_beat("good")
	else:
		_reload_len += Tuning.get_float("m60.reload_jam_s")
		_beat("jam")


func start_reload() -> bool:
	if reloading or belt >= belt_size() or owner_player == null or not owner_player.can_fire() or owner_player.is_aura_active():
		return false
	reloading = true
	reload_tried = false
	reload_hit = false
	_reload_t = 0.0
	_reload_len = Tuning.get_float("m60.reload_s") * Tuning.get_mod("m60.reload_mult", 1.0)
	zone_at = randf_range(Tuning.get_float("m60.reload_zone_min"), Tuning.get_float("m60.reload_zone_max"))
	owner_player.combo.hold(_reload_len)  # swapping belts never costs you the combo
	_beat("start")
	return true


## Full belt, no reload (Pure Aura).
func refill() -> void:
	belt = belt_size()
	reloading = false
	if _belt_mesh != null:
		_belt_mesh.visible = true


func _finish_reload(beat: String) -> void:
	refill()
	_beat(beat)


func _beat(beat: String) -> void:
	_belt_audio.stream = ProceduralSfx.belt(beat)
	_belt_audio.play()
	Events.reload_beat.emit(owner_player, beat)


func _tick_reload(dt: float) -> void:
	if not reloading:
		return
	if owner_player.is_downed():
		reloading = false
		return
	if not visible:
		return  # swapped to the launcher: finish when he comes back to it
	_reload_t += dt
	if _belt_mesh != null:
		_belt_mesh.visible = reload_progress() < 0.12 or reload_progress() >= 0.79
	if _reload_t >= _reload_len:
		_finish_reload("done")


func _physics_process(delta: float) -> void:
	if owner_player == null:
		return
	var comp := owner_player.get_time_compensation()
	_tick_reload(delta * comp)
	if belt <= 0 and visible:
		start_reload()
	if trigger_held and not reloading and belt > 0 and owner_player.can_fire():
		_hold_t += delta
		_accum += delta * shots_per_second() * comp
		var guard := 0
		while _accum >= 1.0 and guard < 8 and belt > 0:
			_accum -= 1.0
			guard += 1
			_fire_shot()
	else:
		_hold_t = 0.0
		burst = 0
		# The next press fires at once, but clicking fast never beats holding the trigger.
		_accum = minf(_accum + delta * shots_per_second() * comp, 1.0)


func _process(delta: float) -> void:
	_flash_light.light_energy = move_toward(_flash_light.light_energy, 0.0, delta * 80.0)
	_flash_t -= delta
	if _flash_t <= 0.0:
		_flash_root.visible = false
	# viewmodel kick: spring back toward rest
	var k := minf(1.0, delta * Tuning.get_float("feel.gun_kick_recover"))
	_kick = lerpf(_kick, 0.0, k)
	_kick_roll = lerpf(_kick_roll, 0.0, k)
	var kick_m := maxf(Tuning.get_float("feel.gun_kick_m"), 0.0001)
	position = Vector3(0.0, _kick * 0.15, _kick)
	rotation = Vector3(deg_to_rad(Tuning.get_float("feel.gun_kick_pitch_deg")) * _kick / kick_m, 0.0, _kick_roll)


## Damage a round deals to the n-th enemy it reaches (0 = first body hit).
static func pierce_damage(base: float, pierced: int, falloff: float) -> float:
	return base * pow(clampf(1.0 - falloff, 0.0, 1.0), maxi(pierced, 0))


## How many enemies one round can hit: the first plus pierce_count plus upgrades.
static func pierce_hits(pierce_count: int, upgrade_pierce: int) -> int:
	return 1 + maxi(pierce_count, 0) + maxi(upgrade_pierce, 0)


func _fire_shot() -> void:
	shots_fired += 1
	burst += 1
	if not owner_player.is_aura_active():
		belt -= 1
	# the hit ray starts inside the hero (close enemies can't swallow it); tracers start
	# at the muzzle of the gun in his hand
	var muzzle := _muzzle.global_position
	var origin := owner_player.get_fire_origin(muzzle)
	var aim := owner_player.get_aim_point()
	var dir := aim - origin
	if dir.length() < 0.5:
		dir = owner_player.get_aim_direction()
	dir = spread_direction(dir.normalized(), deg_to_rad(Tuning.get_float("m60.hipfire_spread_deg") * Tuning.get_mod("m60.spread_mult", 1.0)))
	var range_m := Tuning.get_float("m60.range_m")
	var damage := Tuning.get_float("m60.damage") * owner_player.get_damage_mult()
	var flags := GameConst.HIT_BULLET
	if _hold_t >= Tuning.get_float("m60.sustained_fire_s"):
		flags |= GameConst.HIT_SUSTAINED
	var max_hits := pierce_hits(Tuning.get_int("m60.pierce_count"), int(Tuning.get_mod("m60.pierce", 0.0)))
	var falloff := Tuning.get_float("m60.pierce_damage_falloff")
	var pierced := 0
	var burn_s := Tuning.get_mod("m60.burn_s", 0.0)
	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = [owner_player.get_rid()]
	var end_point := origin + dir * range_m
	var from := origin
	var hit_world := false
	var world_normal := Vector3.UP
	var guard := 0
	while guard < 12:
		guard += 1
		var q := PhysicsRayQueryParameters3D.create(from, origin + dir * range_m, GameConst.MASK_HITSCAN, exclude)
		var r := space.intersect_ray(q)
		if r.is_empty():
			break
		var col: Object = r["collider"]
		var hit_pos: Vector3 = r["position"]
		var h := col as Henchman
		if h != null:
			var dmg := pierce_damage(damage, pierced, falloff)
			if h.is_headshot(origin, dir):
				h.take_hit(dmg * h.headshot_damage_mult(), owner_player, origin, flags | GameConst.HIT_HEAD)
				_head_audio.global_position = hit_pos
				_head_audio.play()
				Events.headshot.emit(owner_player, h, h.health <= 0.0)
			else:
				h.take_hit(dmg, owner_player, origin, flags)
			if burn_s > 0.0:
				h.apply_burn(burn_s, owner_player)
			ImpactFx.flesh_hit(self, hit_pos, dir)
			if pierced == 0:
				_hit_audio.global_position = hit_pos
				_hit_audio.play()
			pierced += 1
			if pierced >= max_hits:
				end_point = hit_pos
				break
			exclude.append(h.get_rid())
			from = hit_pos
			continue
		var prop := col as ExplosiveProp
		if prop != null:
			prop.take_hit(damage, owner_player, origin, flags)
			if burn_s > 0.0:
				prop.apply_burn(burn_s, owner_player)
			ImpactFx.wall_hit(self, hit_pos, r["normal"], dir)
			end_point = hit_pos
			break
		end_point = hit_pos
		hit_world = true
		world_normal = r["normal"]
		break

	Tracer.spawn_moving(self, muzzle, end_point, TRACER_COLOR, Tuning.get_float("feel.tracer_width_m"),
		Tuning.get_float("feel.tracer_length_m"), Tuning.get_float("feel.tracer_speed_mps"))
	if hit_world:
		ImpactFx.wall_hit(self, end_point, world_normal, dir)
		ImpactFx.bullet_hole(self, end_point, world_normal, Tuning.get_float("feel.bullet_hole_lifetime_s"))
		_maybe_ricochet_sound(end_point)
		_try_ricochet(end_point, damage, flags)
	var every := int(Tuning.get_mod("m60.explosive_every", 0.0))
	if every > 0 and shots_fired % every == 0:
		Explosion.detonate(self, end_point, Tuning.get_float("m60.explosive_tip_radius_m"),
			Tuning.get_float("m60.explosive_tip_damage"), owner_player, GameConst.HIT_TIP)

	_muzzle_flash()
	_audio.play()
	# fire-rate cards must not stack up extra climb: the kick per second stays the same
	var rate_k := minf(1.0, Tuning.get_float("m60.fire_rate_rpm") / 60.0 * ramp_mult() / maxf(shots_per_second(), 0.01))
	owner_player.add_recoil(Tuning.get_float("m60.recoil_kick") * Tuning.get_mod("m60.recoil_mult", 1.0) * rate_k)
	owner_player.add_fire_shake(_hold_t)
	var kick_m := Tuning.get_float("feel.gun_kick_m")
	_kick = minf(_kick + kick_m * randf_range(0.7, 1.2), kick_m * 2.0)
	if kick_m > 0.0:
		_kick_roll = clampf(_kick_roll + randf_range(-0.04, 0.04), -0.08, 0.08)
	var eject_every := maxi(1, Tuning.get_int("m60.casing_eject_every"))
	if shots_fired % eject_every == 0:
		var right := global_basis.x
		var vel := right * randf_range(2.0, 3.2) + Vector3.UP * randf_range(1.5, 2.5) + owner_player.velocity
		var port := _eject.global_position if _eject != null else global_position + right * 0.08 + Vector3.UP * 0.05
		Casing.eject(self, Transform3D(global_basis, port), vel)


# A different flash every shot: random light punch, burst size, prong lengths, spin.
func _muzzle_flash() -> void:
	_flash_light.light_energy = randf_range(Tuning.get_float("feel.muzzle_light_energy_min"),
		Tuning.get_float("feel.muzzle_light_energy_max"))
	var sc := randf_range(Tuning.get_float("feel.muzzle_flash_scale_min"), Tuning.get_float("feel.muzzle_flash_scale_max"))
	_flash_root.visible = true
	_flash_t = Tuning.get_float("feel.muzzle_flash_s")
	_flash_root.rotation.z = randf() * TAU
	_flash_root.scale = Vector3.ONE * sc
	_flash_mesh.scale = Vector3.ONE * randf_range(0.7, 1.3)
	var cone_len := randf_range(0.6, 1.6)
	_flash_cone.scale = Vector3(randf_range(0.8, 1.2), cone_len, randf_range(0.8, 1.2))
	_flash_cone.position.z = -0.175 * cone_len
	for pivot in _flash_prongs:
		pivot.scale = Vector3(1.0, randf_range(0.4, 1.6), 1.0)
		pivot.visible = randf() < 0.85


# Ricochet Rounds: a share of hits on metal (the tunnel is all metal) bounce on.
func _try_ricochet(at: Vector3, damage: float, flags: int) -> void:
	var chance := Tuning.get_mod("m60.ricochet_chance_add", 0.0)
	if chance <= 0.0 or randf() >= chance:
		return
	var radius := Tuning.get_float("m60.ricochet_radius_m")
	var best: Henchman = null
	var best_d := radius
	for n in get_tree().get_nodes_in_group("enemies"):
		var h := n as Henchman
		if h == null:
			continue
		var d := h.global_position.distance_to(at)
		if d < best_d:
			best_d = d
			best = h
	if best == null:
		return
	var target := best.get_chest_position()
	var q := PhysicsRayQueryParameters3D.create(at + (target - at).normalized() * 0.05, target, GameConst.LAYER_WORLD | GameConst.LAYER_DOORS)
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return
	best.take_hit(damage, owner_player, at, flags)
	Tracer.spawn(self, at, target, RICOCHET_COLOR, 0.03, 0.06)


static func spread_direction(dir: Vector3, max_angle: float) -> Vector3:
	if max_angle <= 0.0:
		return dir
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var right := dir.cross(up).normalized()
	var up2 := right.cross(dir).normalized()
	var a := max_angle * sqrt(randf())
	var phi := randf() * TAU
	return (dir * cos(a) + (right * cos(phi) + up2 * sin(phi)) * sin(a)).normalized()


func _make_box(sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi
