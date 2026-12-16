class_name AuraFx
extends Node3D
## Pure Aura presentation for ONE player (attached by Player._ready). Pure listener:
## reads Events.aura_activated / aura_ended / enemy_killed and the owner's Aura state,
## never changes gameplay. Slow-mo itself is driven by Aura (aura.sustain_time_scale).
##
## World (everyone sees): shield light in the hero's muscle grooves (aura_shield.gdshader),
##   a halo and shafts of golden light behind him, rising embers and a glow light,
##   activation shockwave rings + spark fountain, per-kill spark and confetti bursts with a
##   flash, fat glowing tracers, and a full blowout at the end (three staggered rings, a
##   circle of spark bursts). Bursts and flash lights come from FxPool, so four auras at
##   once share one budget.
## Screen (local player only): CanvasLayer + ColorRect shader grade (gold tint,
##   saturation boost, vignette, chromatic pulse, shockwave ripple), cinematic letterbox
##   bars, FOV punch + camera shake on activation / kill / end, "PURE AURA" title card
##   and an aura kill tally.
##
## Screen FX run in REAL time (ignore Engine.time_scale); world particles run in game
## time on purpose so sparks and confetti hang in the slow-mo.
## TODO(co-op): remote players get the world FX only; their own screen grade and
## slow-mo compensation land with networking (see Aura header).

# Presentation constants (look and feel, not gameplay numbers).
const GOLD := Color(1.0, 0.76, 0.2)
const HOT := Color(1.0, 0.95, 0.72)
const SCREEN_LAYER := 5   # above the 3D view, below the HUD (layer 10)
const TITLE_LAYER := 12   # title card above the HUD
const FOV_SUSTAIN := 6.0
const FOV_PUNCH_ACTIVATE := 22.0
const FOV_PUNCH_KILL := 2.2
const FOV_PUNCH_END := 16.0
const FOV_PUNCH_MAX := 26.0
const SHAKE_ACTIVATE := 0.22
const SHAKE_KILL := 0.035
const SHAKE_END := 0.3
const INTENSITY_INTRO := 1.0
const INTENSITY_ACTIVE := 0.75
const LETTERBOX_INTRO := 0.12
const LETTERBOX_ACTIVE := 0.045
const ENDING_WARN_S := 2.0
const TRACER_WIDTH_MULT := 3.5
const TRACER_OWNER_RADIUS := 2.5
const PULSE_KILL := 0.18          # per-kill screen pulse: a tick, not a constant haze
const PULSE_KILL_CAPTAIN := 0.5
const BLOWOUT_POINTS := 6
const RING_TIME_S := 0.7

const GRADE_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float intensity = 0.0;
uniform float pulse = 0.0;
uniform float wave = -1.0;
uniform float time_s = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 0.76, 0.2, 1.0);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - vec2(0.5);
	float r = length(c);
	if (wave >= 0.0) {
		float ring = smoothstep(0.09, 0.0, abs(r - wave * 0.9));
		uv -= normalize(c + vec2(0.0001)) * ring * 0.03 * (1.0 - wave);
	}
	vec2 off = c * (0.007 * intensity + 0.04 * pulse) * (0.75 + 0.25 * sin(time_s * 4.0));
	vec3 col;
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, 1.0 + 0.75 * intensity);
	col = mix(col, col * tint.rgb * 1.4, 0.45 * intensity);
	col *= 1.0 + 0.15 * intensity;
	float vig = smoothstep(0.3, 0.85, r);
	col = mix(col, tint.rgb * 0.1, vig * (0.6 * intensity + 0.3 * pulse));
	col += tint.rgb * pulse * 0.22 * (1.0 - r);
	COLOR = vec4(col, 1.0);
}
"""

const RAYS_PATH := "res://systems/holy_rays.gdshader"
const RAYS_SIZE_M := 2.6

var player: Player = null

var _intensity := 0.0
var _pulse := 0.0
var _fov_punch := 0.0
var _shake := 0.0
var _letterbox := 0.0
var _wave := -1.0
var _t := 0.0
var _base_fov := 75.0
var _cam_dirty := false
var _aura_kills := 0
var _tracer_hooked := false

# world
var _rays: MeshInstance3D
var _rays_mat: ShaderMaterial
var _embers: CPUParticles3D
var _glow: OmniLight3D
var _spark_mat: StandardMaterial3D
var _tracer_mat: StandardMaterial3D
var _spark_mesh: BoxMesh

# screen (local only)
var _screen: CanvasLayer
var _grade: ColorRect
var _grade_mat: ShaderMaterial
var _bar_top: ColorRect
var _bar_bottom: ColorRect
var _title_layer: CanvasLayer
var _title: Label
var _title_echo: Label
var _subtitle: Label
var _tally: Label
var _title_tween: Tween


func setup(p: Player) -> void:
	player = p
	name = "AuraFx"


func _ready() -> void:
	_build_shared_resources()
	_build_world_fx()
	if player != null and player.is_local:
		_build_screen_fx()
		_base_fov = player.camera.fov
	Events.aura_activated.connect(_on_aura_activated)
	Events.aura_ended.connect(_on_aura_ended)
	Events.enemy_killed.connect(_on_enemy_killed)


func _exit_tree() -> void:
	_hook_tracers(false)


# ------------------------------------------------------------------ build
func _build_shared_resources() -> void:
	_spark_mesh = BoxMesh.new()
	_spark_mesh.size = Vector3(0.035, 0.3, 0.035)
	_spark_mat = StandardMaterial3D.new()
	_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spark_mat.vertex_color_use_as_albedo = true
	_spark_mat.emission_enabled = true
	_spark_mat.emission = GOLD
	_spark_mat.emission_energy_multiplier = 4.0
	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_mat.albedo_color = HOT * 2.0  # over 1 so the glow picks it up
	_tracer_mat.emission_enabled = true
	_tracer_mat.emission = GOLD
	_tracer_mat.emission_energy_multiplier = 9.0


func _build_world_fx() -> void:
	_rays = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	_rays.mesh = qm
	_rays.scale = Vector3.ONE * RAYS_SIZE_M
	_rays.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	_rays.position.y = 1.35
	_rays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rays_mat = ShaderMaterial.new()
	_rays_mat.shader = load(RAYS_PATH) as Shader
	_rays.material_override = _rays_mat
	_rays.visible = false
	add_child(_rays)

	_embers = CPUParticles3D.new()
	_embers.amount = 56
	_embers.lifetime = 1.3
	_embers.local_coords = false
	_embers.emitting = false
	_embers.mesh = _spark_mesh
	_embers.material_override = _spark_mat
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_embers.emission_sphere_radius = 0.75
	_embers.direction = Vector3.UP
	_embers.spread = 25.0
	_embers.gravity = Vector3(0, 2.5, 0)
	_embers.initial_velocity_min = 0.6
	_embers.initial_velocity_max = 2.2
	_embers.scale_amount_min = 0.35
	_embers.scale_amount_max = 0.8
	_embers.particle_flag_align_y = true
	_embers.color = GOLD
	_embers.position.y = 0.9
	add_child(_embers)

	_glow = OmniLight3D.new()
	_glow.light_color = GOLD
	_glow.light_energy = 0.0
	_glow.omni_range = 6.0
	_glow.position.y = 1.2
	_glow.visible = false
	add_child(_glow)


func _build_screen_fx() -> void:
	_screen = CanvasLayer.new()
	_screen.layer = SCREEN_LAYER
	add_child(_screen)
	_grade = ColorRect.new()
	_grade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = GRADE_SHADER
	_grade_mat = ShaderMaterial.new()
	_grade_mat.shader = sh
	_grade_mat.set_shader_parameter("tint", GOLD)
	_grade.material = _grade_mat
	_grade.visible = false
	_screen.add_child(_grade)
	_bar_top = _make_bar(true)
	_bar_bottom = _make_bar(false)

	_title_layer = CanvasLayer.new()
	_title_layer.layer = TITLE_LAYER
	add_child(_title_layer)
	_title_echo = _make_label(132, Color(1.0, 0.9, 0.5, 0.0), 0)
	_title = _make_label(132, GOLD, 22)
	_subtitle = _make_label(30, HOT, 8)
	_subtitle.offset_top = 120.0
	_subtitle.offset_bottom = 120.0
	_tally = _make_label(34, HOT, 8)
	_tally.anchor_top = 0.16
	_tally.anchor_bottom = 0.16
	_tally.vertical_alignment = VERTICAL_ALIGNMENT_TOP


func _make_bar(top: bool) -> ColorRect:
	var b := ColorRect.new()
	b.color = Color.BLACK
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.anchor_left = 0.0
	b.anchor_right = 1.0
	b.anchor_top = 0.0 if top else 1.0
	b.anchor_bottom = 0.0 if top else 1.0
	b.visible = false
	_screen.add_child(b)
	return b


func _make_label(size: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0.12, 0.04, 0.0))
	l.modulate.a = 0.0
	_title_layer.add_child(l)
	return l


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if player == null or player.aura == null:
		return
	var rd := delta / maxf(Engine.time_scale, 0.0001)
	_t += rd
	var aura := player.aura
	var target := 0.0
	var box := 0.0
	if aura.state == Aura.State.INTRO:
		target = INTENSITY_INTRO
		box = LETTERBOX_INTRO
	elif aura.state == Aura.State.ACTIVE:
		target = INTENSITY_ACTIVE
		box = LETTERBOX_ACTIVE
		if aura.remaining() < ENDING_WARN_S:
			target *= 0.55 + 0.45 * absf(sin(_t * 10.0))  # flicker: it's about to blow
	_intensity = move_toward(_intensity, target, rd * 2.5)
	_letterbox = move_toward(_letterbox, box, rd * 0.4)
	_pulse = move_toward(_pulse, 0.0, rd * 2.2)
	_fov_punch *= exp(-rd * 5.0)
	_shake *= exp(-rd * 7.0)

	# world: shield skin and holy light
	var on := _intensity > 0.01 or _pulse > 0.01
	_rays.visible = on and not (player.first_person and player.is_local)
	player.model.set_shield(_intensity + 0.8 * _pulse if on else 0.0, _t)
	_glow.visible = on
	_embers.emitting = aura.is_active()
	if on:
		_rays.scale = Vector3.ONE * RAYS_SIZE_M * (1.0 + 0.03 * sin(_t * 2.0) + 0.5 * _pulse)
		# full glory for the intro, calmer once you need to see the fight
		var glory := 1.0 if aura.state == Aura.State.INTRO else 0.55
		_rays_mat.set_shader_parameter("strength", glory * _intensity + 0.5 * _pulse)
		_rays_mat.set_shader_parameter("time_s", _t)
		_glow.light_energy = 1.3 * _intensity + 2.2 * _pulse

	if _screen != null:
		_update_screen()


func _update_screen() -> void:
	var on := _intensity > 0.001 or _pulse > 0.001 or _wave >= 0.0
	_grade.visible = on
	if on:
		_grade_mat.set_shader_parameter("intensity", _intensity)
		_grade_mat.set_shader_parameter("pulse", _pulse)
		_grade_mat.set_shader_parameter("wave", _wave)
		_grade_mat.set_shader_parameter("time_s", _t)
	var vh := get_viewport().get_visible_rect().size.y
	var h := _letterbox * vh
	_bar_top.visible = h > 0.5
	_bar_bottom.visible = h > 0.5
	_bar_top.offset_bottom = h
	_bar_bottom.offset_top = -h

	var cam := player.camera
	if cam == null:
		return
	var punch := _fov_punch + FOV_SUSTAIN * _intensity
	if punch > 0.01 or _shake > 0.001:
		cam.fov = _base_fov + punch
		cam.h_offset = randf_range(-1.0, 1.0) * _shake
		cam.v_offset = randf_range(-1.0, 1.0) * _shake
		_cam_dirty = true
	elif _cam_dirty:
		cam.fov = _base_fov
		cam.h_offset = 0.0
		cam.v_offset = 0.0
		_cam_dirty = false


# ------------------------------------------------------------------ events
func _on_aura_activated(p: Node, synced: bool) -> void:
	if p != player:
		return
	_aura_kills = 0
	_pulse = 1.0
	_fov_punch = FOV_PUNCH_ACTIVATE
	_shake = SHAKE_ACTIVATE * Tuning.get_float("feel.aura_shake_mult")
	var at := player.global_position
	_spawn_ring(at + Vector3.UP * 0.15, Tuning.get_float("aura.panic_radius_m"), GOLD, RING_TIME_S * 1.4)
	_spawn_ring(at + Vector3.UP * 1.0, Tuning.get_float("aura.panic_radius_m") * 0.6, HOT, RING_TIME_S)
	_spawn_ring(at + Vector3.UP * 0.4, Tuning.get_float("aura.panic_radius_m") * 0.8, HOT, RING_TIME_S * 1.2, 0.14)
	for h: float in [0.4, 1.2, 2.0]:  # a fountain of sparks
		_spawn_burst(at + Vector3.UP * h, 1.3, true)
	_hook_tracers(true)
	if _screen != null:
		_run_wave()
		_show_title("PURE AURA", "SYNCHRONIZED" if synced else "", 2.2)
		_tally.text = ""
		_tally.modulate.a = 0.0


func _on_aura_ended(p: Node) -> void:
	if p != player:
		return
	_hook_tracers(false)
	_pulse = 1.0
	_fov_punch = FOV_PUNCH_END
	_shake = SHAKE_END * Tuning.get_float("feel.aura_shake_mult")
	var r := Tuning.get_float("aura.end_shockwave_radius_m") * maxf(player.aura.power, 1.0)
	var at := player.global_position
	_spawn_ring(at + Vector3.UP * 0.2, r, HOT, RING_TIME_S)
	_spawn_ring(at + Vector3.UP * 1.2, r * 1.6, GOLD, RING_TIME_S * 1.6)
	_spawn_ring(at + Vector3.UP * 0.5, r * 1.3, HOT, RING_TIME_S * 1.2, 0.12)
	_spawn_burst(at + Vector3.UP * 1.0, 1.6, true)
	for i in range(BLOWOUT_POINTS):  # the blast front lights up all round the hero
		var a := TAU * float(i) / float(BLOWOUT_POINTS)
		_spawn_burst(at + Vector3(cos(a) * r * 0.5, 0.6, sin(a) * r * 0.5), 1.0, false)
	if _screen != null:
		_run_wave()
		_show_title("%d KILLS" % _aura_kills, "IN PURE AURA", 1.6)
		_tally.modulate.a = 0.0


func _on_enemy_killed(enemy: Node3D, killer: Node, is_captain: bool, _cause: String) -> void:
	if killer != player or not player.aura.is_active() or enemy == null:
		return
	_aura_kills += 1
	_spawn_burst(enemy.global_position + Vector3.UP * 1.0, 1.4 if is_captain else 1.0, is_captain)
	_pulse = maxf(_pulse, PULSE_KILL_CAPTAIN if is_captain else PULSE_KILL)
	var calm := Tuning.get_float("feel.aura_shake_mult")
	_fov_punch = minf(_fov_punch + FOV_PUNCH_KILL * calm * (2.5 if is_captain else 1.0), FOV_PUNCH_MAX)
	_shake = maxf(_shake, SHAKE_KILL * calm * (3.0 if is_captain else 1.0))
	if _tally != null:
		_tally.text = "AURA KILLS  %d" % _aura_kills
		_tally.modulate.a = 1.0
		_tally.pivot_offset = _tally.size * 0.5
		_tally.scale = Vector2(1.35, 1.35)
		var tw := create_tween().set_ignore_time_scale(true)
		tw.tween_property(_tally, "scale", Vector2.ONE, 0.15)


# ------------------------------------------------------------------ spawners
func _world_parent() -> Node:
	var s := get_tree().current_scene
	return s if s != null else get_tree().root


## Flat expanding torus, real time (the activation ring must read even at 0.25x).
func _spawn_ring(at: Vector3, radius: float, color: Color, time_s: float, delay_s: float = 0.0) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	tm.rings = 48
	ring.mesh = tm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 5.0
	ring.material_override = m
	_world_parent().add_child(ring)
	ring.global_position = at
	ring.scale = Vector3(0.2, 1.0, 0.2)
	var tw := ring.create_tween().set_ignore_time_scale(true)
	if delay_s > 0.0:
		ring.visible = false
		tw.tween_interval(delay_s)
	tw.tween_callback(ring.show)
	tw.tween_property(ring, "scale", Vector3(radius, 3.0, radius), time_s).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, time_s).set_ease(Tween.EASE_IN)
	tw.tween_callback(ring.queue_free)


## Kill burst: hot sparks + confetti + a flash. Game time: it hangs in the slow-mo.
func _spawn_burst(at: Vector3, size: float, big: bool) -> void:
	var pool := FxPool.of(self)
	if pool == null:
		return
	pool.burst(FxPool.Kind.POP, at, Vector3.UP, GOLD, 1.6 * size)
	pool.burst(FxPool.Kind.AURA_SPARK, at, Vector3.UP, HOT, size)
	pool.burst(FxPool.Kind.CONFETTI, at, Vector3.UP, Color.WHITE, size * (1.15 if big else 0.9))
	pool.flash(at, GOLD, minf(6.0 * size, 7.0), 4.0 * size, 0.3)


# ------------------------------------------------------------------ screen helpers
func _run_wave() -> void:
	_wave = 0.0
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(self, "_wave", 1.0, 0.6).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_wave", -1.0, 0.0)


func _show_title(title: String, sub: String, hold_s: float) -> void:
	if _title_tween != null and _title_tween.is_valid():
		_title_tween.kill()
	var center := get_viewport().get_visible_rect().size * 0.5
	_title.text = title
	_title_echo.text = title
	_subtitle.text = sub
	for l: Label in [_title, _title_echo, _subtitle]:
		l.pivot_offset = center
	_title.scale = Vector2(2.6, 2.6)
	_title.modulate.a = 0.0
	_title_echo.scale = Vector2.ONE
	_title_echo.modulate.a = 0.0
	_subtitle.modulate.a = 0.0
	var tw := create_tween().set_ignore_time_scale(true)
	_title_tween = tw
	# slam in
	tw.tween_property(_title, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_title, "modulate:a", 1.0, 0.12)
	# echo ghost blows outward off the impact
	tw.tween_callback(func() -> void: _title_echo.modulate.a = 0.8)
	tw.tween_property(_title_echo, "scale", Vector2(1.7, 1.7), 0.45).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_title_echo, "modulate:a", 0.0, 0.45)
	tw.parallel().tween_property(_subtitle, "modulate:a", 1.0, 0.3)
	tw.tween_interval(maxf(hold_s - 0.65, 0.1))
	# drift and fade
	tw.tween_property(_title, "scale", Vector2(1.12, 1.12), 0.5)
	tw.parallel().tween_property(_title, "modulate:a", 0.0, 0.5)
	tw.parallel().tween_property(_subtitle, "modulate:a", 0.0, 0.4)


# ------------------------------------------------------------------ fat tracers
func _hook_tracers(on: bool) -> void:
	if not is_inside_tree() or on == _tracer_hooked:
		return
	_tracer_hooked = on
	if on:
		get_tree().node_added.connect(_on_node_added)
	else:
		get_tree().node_added.disconnect(_on_node_added)


func _on_node_added(n: Node) -> void:
	if n is Tracer:
		_fatten_tracer.call_deferred(n)


## Tracer.spawn sets the transform after add_child, hence the deferred call. Only this
## player's shots (tracer origin near our muzzle) get the fat glowing treatment.
func _fatten_tracer(t: Tracer) -> void:
	if not is_instance_valid(t) or not t.is_inside_tree() or player == null or player.m60 == null:
		return
	var xf := t.global_transform
	var origin := xf.origin + xf.basis.z * 0.5
	if origin.distance_to(player.m60.get_muzzle_position()) > TRACER_OWNER_RADIUS:
		return
	t.widen(TRACER_WIDTH_MULT)
	t.material_override = _tracer_mat
