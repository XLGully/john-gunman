extends LevelBuilder
## Level C: THE COLLIDER. A snaking run from the LHC beam tunnel up into a detector
## cavern (director's sketch, bottom drawing). The run heads along -Z:
##   1. THE COLLIDER   z +3..-118   12 m wide, 7 m high LHC tunnel. 73 m straight sightline,
##                     then a gentle S-curve (R 70 m) that shifts the tunnel 6 m right. A
##                     2.4 m blue cryo-magnet beam pipe runs along the right wall: the
##                     level's spine. Service gantries over the pipe and cross-bridges
##                     overhead (enemies spawn there and drop). Refuge alcove with the
##                     grenade launcher at z -64.
##   2. THE SWITCHBACK z -118..-174 66 x 56 m hall of stacked concrete shielding blocks,
##                     20 m high. Route snakes: lane 1 (right), turn, lane 2 back left
##                     across a 3 m bridge over a 40 m shaft, out the top-left corner.
##                     Raised tiers (y 5) on both sides with ramps down, drop gantries
##                     at y 10 over lane 2.
##   3. THE DETECTOR   z -174..-245 60 x 60 m cavern, 30 m high, around a 25 m octagonal
##                     ring detector on a knee-high plinth; the beam pipe threads it.
##                     Raw-concrete enemy terraces (y 5, back tier y 10) with doorways,
##                     side gantries (y 10), crane bridge (y 14). Redacted exit door
##                     in the foot of the back tier, left, with the augment vault inside.
## Enemy entrances read as dark doorways / window openings with a sill (director's
## "concrete compound raid" vibe). Perches without ramps sit on the doors layer (no
## navmesh island): henchmen on them walk straight at the player and step off. No perch
## has player-reachable floor beneath it; in the tight tunnel, enemies jump down at once.

const SEC_NAMES := ["THE COLLIDER", "THE SWITCHBACK", "THE DETECTOR"]

# tunnel cross-section (local x = right of travel)
const TW := 12.0
const TH := 7.0
const PIPE_X := 4.8
const PIPE_Y := 1.7
const PIPE_R := 1.2
# tunnel path: straight to z -70, then two R 70 arcs of 0.3 rad (right, then back)
const T_Z0 := 3.0
const T_STRAIGHT_Z := -70.0
const T_R := 70.0
const T_TURN := 0.3
const T_NECK_Z := -117.5

var _m_steel: StandardMaterial3D
var _m_grate: StandardMaterial3D
var _m_concrete: StandardMaterial3D
var _m_seam: StandardMaterial3D
var _m_grime: StandardMaterial3D
var _m_yoke: StandardMaterial3D
var _m_red: StandardMaterial3D
var _final_light_pos := Vector3.ZERO
## Finale: the General walks out in front of the detector plinth and the beam fires out of
## the core at him (WaveDirector._start_boss, enemies/general_boss.gd).
var boss_spawn := Vector3(-31.0, 0.1, -204.5)
var boss_beam_origin := Vector3(-31.0, 12.5, -209.8)


func build() -> void:
	_make_materials()
	_make_collider_materials()
	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavRegion"
	add_child(nav_region)
	player_spawn = Vector3(0, 0.1, -2.0)
	dummy_spawn = Vector3(1.5, 0.0, -2.0)
	intro_text = "Follow the beam pipe. Hold the trigger. Mind the gap."
	nav_bake_aabb = AABB(Vector3(-66, -2, -250), Vector3(100, 20, 256))
	_build_collider_tunnel(SEC_NAMES[0])
	_build_switchback(SEC_NAMES[1])
	_build_detector(SEC_NAMES[2])
	_bake_navmesh()


func _make_collider_materials() -> void:
	_m_steel = _mat(Color(0.78, 0.8, 0.83))
	_m_steel.metallic = 0.85
	_m_steel.roughness = 0.3
	_m_grate = _mat(Color(0.2, 0.21, 0.22))
	_m_grate.metallic = 0.7
	_m_concrete = _mat(Color(0.52, 0.52, 0.5))
	_m_seam = _mat(Color(0.12, 0.12, 0.13))
	_m_grime = _mat(Color(0.27, 0.26, 0.23))
	_m_wall = _mat(Color(0.46, 0.45, 0.42))  # raw concrete shell, CERN metal on top
	_m_yoke = _mat(Color(0.36, 0.38, 0.42))
	_m_yoke.metallic = 0.6
	_m_blue.albedo_color = Color(0.08, 0.32, 0.9)
	_m_blue.metallic = 0.5
	_m_blue.roughness = 0.35
	_m_red = StandardMaterial3D.new()
	_m_red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_m_red.albedo_color = Color(1.0, 0.2, 0.1)


# =========================================================== tunnel path
func _right(a: float) -> Vector3:
	return Vector3(cos(a), 0, sin(a))


func _fwd(a: float) -> Vector3:
	return Vector3(sin(a), 0, -cos(a))


func _len_straight() -> float:
	return T_Z0 - T_STRAIGHT_Z


func _len_arc() -> float:
	return T_R * T_TURN


func _arc_end() -> Vector3:
	var c2 := Vector3(T_R, 0, T_STRAIGHT_Z) - _right(T_TURN) * (2.0 * T_R)
	return c2 + _right(0.0) * T_R


func _s_end() -> float:
	return _len_straight() + 2.0 * _len_arc() + (_arc_end().z - T_NECK_Z)


## Tunnel centreline (floor level) at path distance s.
func _tp(s: float) -> Vector3:
	var l0 := _len_straight()
	var la := _len_arc()
	if s <= l0:
		return Vector3(0, 0, T_Z0 - s)
	var c1 := Vector3(T_R, 0, T_STRAIGHT_Z)
	if s <= l0 + la:
		return c1 - _right((s - l0) / T_R) * T_R
	if s <= l0 + 2.0 * la:
		var c2 := c1 - _right(T_TURN) * (2.0 * T_R)
		return c2 + _right(T_TURN - (s - l0 - la) / T_R) * T_R
	return _arc_end() + Vector3(0, 0, -(s - l0 - 2.0 * la))


## Tunnel heading at s (0 = -Z, positive turns toward +X).
func _ta(s: float) -> float:
	var l0 := _len_straight()
	var la := _len_arc()
	if s <= l0:
		return 0.0
	if s <= l0 + la:
		return (s - l0) / T_R
	if s <= l0 + 2.0 * la:
		return T_TURN - (s - l0 - la) / T_R
	return 0.0


## Tunnel-local point (lx right of centreline, ly up) to world.
func _tw(s: float, lx: float, ly: float) -> Vector3:
	return _tp(s) + _right(_ta(s)) * lx + Vector3.UP * ly


# =========================================================== geometry helpers
func _rbox(center: Vector3, sz: Vector3, yaw: float, mat: Material) -> StaticBody3D:
	var b := _box(nav_region, center, sz, mat)
	b.rotation.y = -yaw
	return b


func _slab(lo: Vector3, hi: Vector3, mat: Material) -> StaticBody3D:
	return _box(nav_region, (lo + hi) * 0.5, hi - lo, mat)


## Drop-off perch (gantry without a ramp). It sits on the doors layer, which every
## body collides with but the navmesh bake skips: a henchman up here has no navmesh
## island to hover on, so it walks straight at the player and steps off the ledge.
func _perch(b: StaticBody3D) -> StaticBody3D:
	b.collision_layer = GameConst.LAYER_DOORS
	return b


func _rdeco(center: Vector3, sz: Vector3, yaw: float, mat: Material) -> MeshInstance3D:
	var mi := _deco_box(center, sz, mat)
	mi.rotation.y = -yaw
	return mi


func _deco_slab(lo: Vector3, hi: Vector3, mat: Material) -> MeshInstance3D:
	return _deco_box((lo + hi) * 0.5, hi - lo, mat)


## Walkable ramp: `from` and `to` are the ends of the top-surface centreline.
func _ramp(from: Vector3, to: Vector3, width: float, mat: Material) -> void:
	var d := to - from
	var fwd := d.normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	var up := side.cross(fwd).normalized()
	var thick := 0.5
	var b := _box(nav_region, (from + to) * 0.5 - up * (thick * 0.5), Vector3(width, thick, d.length() + 0.2), mat)
	b.basis = Basis(side, up, -fwd)
	# yellow edge stripes so ramps read from a distance
	for sx: float in [-1.0, 1.0]:
		var st := _deco_box((from + to) * 0.5 + side * (sx * (width * 0.5 - 0.15)) + up * 0.02, Vector3(0.2, 0.02, d.length()), _m_hazard)
		st.basis = Basis(side, up, -fwd)


## Solid cylinder along a horizontal heading (beam pipe).
func _pipe_body(center: Vector3, r: float, length: float, yaw: float, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = GameConst.LAYER_WORLD
	body.collision_mask = 0
	nav_region.add_child(body)
	body.position = center
	body.rotation = Vector3(PI * 0.5, -yaw, 0)
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = r
	cs.height = length
	shape.shape = cs
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = length
	cm.radial_segments = 24
	mi.mesh = cm
	mi.material_override = mat
	body.add_child(mi)


## Octagonal ring (flat bottom) in the XY plane, deco only.
func _oct_ring(center: Vector3, apothem: float, band: float, depth: float, mat: Material) -> void:
	var edge := 2.0 * (apothem + band) * tan(PI / 8.0)
	for k in range(8):
		var th := -PI * 0.5 + float(k) * PI * 0.25
		var n := Vector3(cos(th), sin(th), 0)
		var mi := _deco_box(center + n * (apothem + band * 0.5), Vector3(edge, band, depth), mat)
		mi.rotation.z = th + PI * 0.5


## Enemy entrance: a dark recess in a wall with a raw-concrete frame and a sill step
## they spill out over. `pos` is the bottom centre on the wall face, `rot_y` faces the
## opening into the room (0 = facing +Z). Deco only: the wall behind stays solid.
func _doorway(pos: Vector3, rot_y: float, w: float, h: float) -> void:
	var b := Basis(Vector3.UP, rot_y)
	var fwd := b * Vector3(0, 0, 1)
	var rt := b * Vector3(1, 0, 0)
	var parts: Array[Array] = [
		[Vector3(0, h * 0.5, 0.04), Vector3(w, h, 0.06), _m_dark],
		[Vector3(-w * 0.5 - 0.2, h * 0.5, 0.12), Vector3(0.4, h + 0.4, 0.24), _m_concrete],
		[Vector3(w * 0.5 + 0.2, h * 0.5, 0.12), Vector3(0.4, h + 0.4, 0.24), _m_concrete],
		[Vector3(0, h + 0.2, 0.14), Vector3(w + 0.8, 0.4, 0.28), _m_concrete],
		[Vector3(0, 0.06, 0.25), Vector3(w, 0.12, 0.5), _m_grime],
	]
	for p: Array in parts:
		var o: Vector3 = p[0]
		var mi := _deco_box(pos + rt * o.x + Vector3.UP * o.y + fwd * o.z, p[1], p[2])
		mi.basis = b


func _face(dir: Vector3) -> float:
	return atan2(dir.x, dir.z)


## Vertical white light strip on a wall (light-strip hall mood).
func _vstrip(pos: Vector3, height: float, rot_y: float) -> void:
	var mi := _deco_box(pos, Vector3(0.35, height, 0.06), _m_strip)
	mi.rotation.y = rot_y


# =========================================================== section 1
func _tun_seg(s0: float, s1: float, left_wall: bool) -> void:
	var sm := (s0 + s1) * 0.5
	var a := _ta(sm)
	var ln := s1 - s0 + 0.4
	_rbox(_tw(sm, 0, -0.5), Vector3(TW, 1, ln), a, _m_floor)
	_rbox(_tw(sm, 0, TH + 0.5), Vector3(TW + 2.0, 1, ln), a, _m_ceiling)
	if left_wall:
		_rbox(_tw(sm, -TW * 0.5 - 0.5, TH * 0.5), Vector3(1, TH, ln), a, _m_wall)
	_rbox(_tw(sm, TW * 0.5 + 0.5, TH * 0.5), Vector3(1, TH, ln), a, _m_wall)
	_pipe_body(_tw(sm, PIPE_X, PIPE_Y), PIPE_R, s1 - s0 + 0.05, a, _m_blue)
	# continuous ceiling strip lights, walkway line, cable tray, small service pipes
	for lx: float in [-2.5, 1.0]:
		_rdeco(_tw(sm, lx, TH - 0.03), Vector3(0.3, 0.05, s1 - s0 - 0.6), a, _m_strip)
	_rdeco(_tw(sm, PIPE_X - PIPE_R - 0.4, 0.015), Vector3(0.18, 0.02, s1 - s0), a, _m_hazard)
	if left_wall:
		_rdeco(_tw(sm, -5.7, 5.6), Vector3(0.6, 0.12, s1 - s0), a, _m_trim)
		var c1 := _deco_box(_tw(sm, -5.75, 4.9), Vector3(0.2, 0.2, s1 - s0), _m_blue)
		c1.rotation.y = -a
		_rdeco(_tw(sm, -5.75, 4.5), Vector3(0.14, 0.14, s1 - s0), a, _m_hazard)
		_rdeco(_tw(sm, -5.98, 0.7), Vector3(0.04, 1.4, s1 - s0), a, _m_grime)  # grimy kick band


func _build_collider_tunnel(title: String) -> void:
	var s_end := _s_end()
	_tun_seg(0.0, 63.0, true)
	_tun_seg(63.0, 71.0, false)  # refuge alcove opening on the left
	_tun_seg(71.0, _len_straight(), true)
	var s := _len_straight()
	while s < _len_straight() + 2.0 * _len_arc() - 0.01:
		_tun_seg(s, s + 3.0, true)
		s += 3.0
	_tun_seg(_len_straight() + 2.0 * _len_arc(), s_end, true)
	_slab(Vector3(-7, 0, T_Z0), Vector3(7, TH, T_Z0 + 1.0), _m_wall)
	# beam pipe end cap on the start wall
	_deco_cylinder(_tw(0.4, PIPE_X, PIPE_Y), PIPE_R + 0.2, 0.8, _m_steel, Vector3(PI * 0.5, 0, 0))

	# ribs, magnet interconnects, supports, lights along the whole tunnel
	var rs := 3.0
	while rs < s_end - 1.0:
		var a := _ta(rs)
		_rdeco(_tw(rs, -5.85, TH * 0.5), Vector3(0.3, TH, 0.5), a, _m_trim)
		_rdeco(_tw(rs, 5.85, TH * 0.5 + 1.8), Vector3(0.3, TH - 3.6, 0.5), a, _m_trim)
		_rdeco(_tw(rs, 0, TH - 0.15), Vector3(TW, 0.3, 0.5), a, _m_trim)
		_deco_cylinder(_tw(rs, PIPE_X, PIPE_Y), PIPE_R + 0.14, 0.5, _m_steel, Vector3(PI * 0.5, -a, 0))
		_rdeco(_tw(rs, PIPE_X, 0.25), Vector3(1.6, 0.5, 0.6), a, _m_steel)
		rs += 6.0
	var ls := 6.0
	while ls < s_end:
		_light(_tw(ls, 0, TH - 0.6), Color(0.85, 0.92, 1.0), 1.4, 13.0)
		ls += 10.0
	# the magnet glows faintly blue under the strip lights
	for gs: float in [30.0, 80.0, 110.0]:
		_light(_tw(gs, PIPE_X - 1.5, 3.0), Color(0.3, 0.5, 1.0), 0.9, 8.0)

	# refuge alcove (grenade launcher), left wall z -60..-68
	_slab(Vector3(-15, -1, -68), Vector3(-6, 0, -60), _m_floor)
	_slab(Vector3(-15, 0, -61), Vector3(-6, TH, -60), _m_wall)
	_slab(Vector3(-15, 0, -68), Vector3(-6, TH, -67), _m_wall)
	_slab(Vector3(-15, 0, -67), Vector3(-14, TH, -61), _m_wall)
	_slab(Vector3(-15, TH, -68), Vector3(-6, TH + 1, -60), _m_ceiling)
	_ceiling_light(Vector3(-10, TH - 0.1, -64), 9.0, 1.2)
	_hazard_stripe(Vector3(-6.2, 0.02, -64), Vector3(0.3, 0.02, 6))
	_sign(Vector3(-13.95, 3.2, -64), "REFUGE ALCOVE 64\nEMERGENCY EQUIPMENT", PI * 0.5, 36)
	var pickup := Pickup.new()
	pickup.kind = Pickup.KIND_GRENADE_LAUNCHER
	add_child(pickup)
	pickup.position = Vector3(-11, 0, -64)

	# service gantry over the pipe (straight), cross-bridge, cross-bridge in the curve,
	# gantry over the pipe in the second bend. The tunnel is too tight for perch
	# stand-offs (henchmen stop within 6 m of the player and the deck eats the bullets),
	# so here enemies spawn at the deck edge and jump straight down onto the walkway.
	_perch(_rbox(_tw(46.0, 4.8, 4.25), Vector3(2.4, 0.3, 12.0), 0.0, _m_grate))
	_rbox(_tw(46.0, 4.8, 3.1), Vector3(2.4, 2.0, 12.0), 0.0, _m_steel)  # magnet service module
	_gantry_dressing(40.0, 52.0)
	_rdeco(_tw(58.0, -1.5, 4.25), Vector3(9.0, 0.3, 3.0), 0.0, _m_grate)
	_bridge_dressing(58.0)
	_rdeco(_tw(84.0, -1.5, 4.25), Vector3(9.0, 0.3, 3.0), _ta(84.0), _m_grate)
	_bridge_dressing(84.0)
	var gs2 := 98.0
	while gs2 < 110.0:
		_perch(_rbox(_tw(gs2 + 1.5, 4.8, 4.25), Vector3(2.4, 0.3, 3.4), _ta(gs2 + 1.5), _m_grate))
		_rbox(_tw(gs2 + 1.5, 4.8, 3.1), Vector3(2.4, 2.0, 3.4), _ta(gs2 + 1.5), _m_steel)
		gs2 += 3.0
	_gantry_dressing(98.0, 110.0)

	# dressing: maintenance doors, signs, sector valve before the door
	# enemy entrances: window openings onto the perches, doorways at floor level
	for ws: float in [43.0, 50.0, 101.0, 108.0]:
		_doorway(_tw(ws, TW * 0.5 - 0.02, 4.4), _face(-_right(_ta(ws))), 1.8, 2.2)
	for ws: float in [58.0, 84.0]:
		_doorway(_tw(ws, -TW * 0.5 + 0.02, 4.4), _face(_right(_ta(ws))), 2.0, 2.2)
	for ws: float in [92.0, 116.0]:
		_doorway(_tw(ws, -TW * 0.5 + 0.02, 0.0), _face(_right(_ta(ws))), 2.0, 2.6)
	_maint_door(_tw(50.0, -5.97, 1.1), PI * 0.5)
	_sign(_tw(4.0, -5.95, 3.0), "LHC SECTOR 4-5\nBEAM ON = DO NOT ENTER", PI * 0.5, 40)
	_sign(_tw(18.0, PIPE_X, PIPE_Y + PIPE_R + 0.5), "SUPERCONDUCTING DIPOLE MB-4471\n1.9 K - DO NOT HUG", 0.0, 30)
	_sign(_tw(36.0, -5.95, 3.0), "PERSONNEL ON BEAM LINE\nARE NOT A VALID TARGET", PI * 0.5, 32)
	_sign(_tw(96.0, -5.95, 3.0), "SECTOR VALVE AHEAD\nAUTHORISED (EVIL) STAFF ONLY", PI * 0.5 - _ta(96.0), 32)

	# explosives: the start cluster (don't-look practice), under each perch, the neck
	for p: Vector3 in [Vector3(-3.2, 0, -20), Vector3(-3.2, 0, -21.2), Vector3(-2.4, 0, -20.6)]:
		_barrel(p)
	for bp: Vector2 in [Vector2(46.0, -4.8), Vector2(56.0, 2.6), Vector2(57.0, 2.6), Vector2(82.0, -4.6),
			Vector2(83.0, -4.6), Vector2(104.0, -5.0), Vector2(117.0, 2.4), Vector2(117.8, 1.6)]:
		_barrel(_tw(bp.x, bp.y, 0.0))

	var door_c := _tw(s_end, -1.2, TH * 0.5)
	var door := _door(Vector3(door_c.x, TH * 0.5, -118.0), Vector3(9.6, TH, 0.6), "SECTOR 4-5 // CLASSIFIED BEYOND THIS POINT")
	sections.append({
		"name": title,
		"pa_line": "PA: Do not touch the beam pipe. It is very expensive and you are very not.",
		"trigger": _trigger(Vector3(0, 2, -12), Vector3(TW, 4, 2)),
		"spawns": PackedVector3Array([
			_tw(43.0, 2.6, 4.0), _tw(50.0, 2.6, 4.0),
			_tw(56.0, -4.6, 3.6), _tw(56.0, -1.5, 3.6),
			_tw(82.0, -4.6, 3.6), _tw(82.0, -1.5, 3.6),
			_tw(101.0, 2.6, 4.0), _tw(108.0, 2.6, 4.0),
			_tw(92.0, -5.0, 0.1), _tw(116.0, -5.0, 0.1),
		]),
		"exit_door": door,
		"checkpoint": Vector3(0, 0.1, -3),
		"waves": [{"henchmen": 18, "captains": 1}, {"henchmen": 22, "captains": 1}, {"henchmen": 26, "captains": 2}],
	})


func _gantry_dressing(s0: float, s1: float) -> void:
	var s := s0
	while s <= s1 + 0.01:
		var a := _ta(s)
		_rdeco(_tw(s, 3.3, 4.9), Vector3(0.06, 1.0, 0.06), a, _m_hazard)
		_rdeco(_tw(s, 4.2, 5.7), Vector3(0.08, 2.6, 0.08), a, _m_trim)
		s += 3.0
	var sm := (s0 + s1) * 0.5
	_rdeco(_tw(sm, 3.3, 5.4), Vector3(0.06, 0.06, s1 - s0), _ta(sm), _m_hazard)


func _bridge_dressing(s: float) -> void:
	var a := _ta(s)
	for lx: float in [-5.0, -1.5, 2.5]:
		_rdeco(_tw(s, lx, 5.7), Vector3(0.1, 2.6, 0.1), a, _m_trim)
	_rdeco(_tw(s, -1.5, 4.12), Vector3(9.0, 0.08, 0.15), a, _m_hazard)
	_light(_tw(s, 0, 3.6), Color(1.0, 0.75, 0.3), 0.8, 7.0)


# =========================================================== section 2
func _build_switchback(title: String) -> void:
	var ceil_y := 20.0
	var door_x0 := _tw(_s_end(), -TW * 0.5, 0).x
	var door_x1 := _tw(_s_end(), PIPE_X - PIPE_R, 0).x
	# floor (shaft hole x -7..7, z -140..-150)
	_slab(Vector3(-36, -1, -140), Vector3(30, 0, -118), _m_floor)
	_slab(Vector3(-36, -1, -174), Vector3(30, 0, -150), _m_floor)
	_slab(Vector3(-36, -1, -150), Vector3(-7, 0, -140), _m_floor)
	_slab(Vector3(7, -1, -150), Vector3(30, 0, -140), _m_floor)
	# hall shell
	_slab(Vector3(-37, 0, -174), Vector3(-36, ceil_y, -118), _m_wall)
	_slab(Vector3(30, 0, -174), Vector3(31, ceil_y, -118), _m_wall)
	_slab(Vector3(-37, ceil_y, -175), Vector3(31, ceil_y + 1, -117), _m_ceiling)
	_slab(Vector3(-37, 0, -118.5), Vector3(door_x0, ceil_y, -117.5), _m_wall)
	_slab(Vector3(door_x1, 0, -118.5), Vector3(31, ceil_y, -117.5), _m_wall)
	_slab(Vector3(door_x0, TH, -118.5), Vector3(door_x1, ceil_y, -117.5), _m_wall)
	_slab(Vector3(-26, 0, -175), Vector3(31, ceil_y, -174), _m_wall)
	_slab(Vector3(-36, 6, -175), Vector3(-26, ceil_y, -174), _m_wall)
	# the shaft: 40 m drop, below the kill plane
	_slab(Vector3(-8, -41, -150), Vector3(-7, -1, -140), _m_wall)
	_slab(Vector3(7, -41, -150), Vector3(8, -1, -140), _m_wall)
	_slab(Vector3(-8, -41, -140), Vector3(8, -1, -139), _m_wall)
	_slab(Vector3(-8, -41, -151), Vector3(8, -1, -150), _m_wall)
	_slab(Vector3(-8, -42, -151), Vector3(8, -41, -139), _m_dark)
	_light(Vector3(0, -12, -145), Color(0.3, 0.5, 1.0), 2.5, 26.0)
	for y: float in [-4.0, -10.0, -16.0, -22.0]:
		_deco_slab(Vector3(-6.95, y, -149.9), Vector3(-6.9, y + 0.15, -140.1), _m_strip)
		_deco_slab(Vector3(6.9, y, -149.9), Vector3(6.95, y + 0.15, -140.1), _m_strip)
	# the narrow bridge (no rails: mind the gap)
	_slab(Vector3(-7.2, -0.6, -146.5), Vector3(7.2, 0, -143.5), _m_trim)
	_hazard_stripe(Vector3(-7.0, 0.02, -145), Vector3(0.3, 0.02, 3))
	_hazard_stripe(Vector3(7.0, 0.02, -145), Vector3(0.3, 0.02, 3))
	for bx: float in [-4.0, 0.0, 4.0]:
		_deco_slab(Vector3(bx - 0.2, -8, -144.2), Vector3(bx + 0.2, -0.6, -143.8), _m_trim)
		_deco_slab(Vector3(bx - 0.2, -8, -146.2), Vector3(bx + 0.2, -0.6, -145.8), _m_trim)
	# knee rails along the shaft edge beside the bridge
	_slab(Vector3(-7.2, 0, -143.4), Vector3(-7.0, 1.0, -140), _m_hazard)
	_slab(Vector3(-7.2, 0, -150), Vector3(-7.0, 1.0, -146.6), _m_hazard)
	_slab(Vector3(7.0, 0, -143.4), Vector3(7.2, 1.0, -140), _m_hazard)

	# stacked shielding blocks
	_block(Vector3(-36, 0, -128), Vector3(0, ceil_y, -118))      # lane-1 filler stack
	_block(Vector3(-36, 0, -140), Vector3(-12, ceil_y, -128))    # row-1 tall stack
	_block(Vector3(-12, 0, -140), Vector3(20, 5, -128))          # row-1 tier (y 5)
	_block(Vector3(20, 0, -130), Vector3(24, 5, -128))           # landing A
	_block(Vector3(-26, 0, -166), Vector3(30, 5, -150))          # row-2 tier (y 5)
	_block(Vector3(-26, 0, -174), Vector3(30, ceil_y, -166))     # row-2 tall stack
	_block(Vector3(-26, 0, -150), Vector3(-22, 5, -146.5))       # landing B
	_block(Vector3(7, 0, -150), Vector3(12, 5, -146.5))          # landing C
	_ramp(Vector3(22, 0, -140), Vector3(22, 5, -130), 4.0, _m_trim)
	_ramp(Vector3(-10, 0, -148.25), Vector3(-22, 5, -148.25), 3.5, _m_trim)
	_ramp(Vector3(24, 0, -148.25), Vector3(12, 5, -148.25), 3.5, _m_trim)
	# tier edge stripes
	_hazard_stripe(Vector3(4, 5.02, -139.8), Vector3(32, 0.02, 0.3))
	_hazard_stripe(Vector3(2, 5.02, -150.2), Vector3(56, 0.02, 0.3))

	# drop gantries over lane 2 (y 10)
	_perch(_slab(Vector3(14, 9.7, -150), Vector3(17, 10, -140), _m_grate))
	_perch(_slab(Vector3(-20, 9.7, -150), Vector3(-17, 10, -140), _m_grate))
	for gx: float in [15.5, -18.5]:
		for gz: float in [-141.0, -149.0]:
			_deco_box(Vector3(gx, 15, gz), Vector3(0.1, 10, 0.1), _m_trim)
		_deco_box(Vector3(gx, 9.66, -145), Vector3(3, 0.06, 10.0), _m_hazard).scale = Vector3(1.0, 1.0, 1.0)
		_light(Vector3(gx, 9.2, -145), Color(1.0, 0.75, 0.3), 1.0, 9.0)

	# light strips, ceiling lights
	for z: float in [-122.0, -132.0, -142.0, -152.0, -162.0, -170.0]:
		_vstrip(Vector3(29.95, 8, z), 12.0, -PI * 0.5)
	for z: float in [-142.0, -148.0, -156.0, -164.0]:
		_vstrip(Vector3(-35.95, 8, z), 12.0, PI * 0.5)
	for x: float in [-30.0, -20.0, -8.0, 8.0, 20.0]:
		_vstrip(Vector3(x, 12, -165.95), 14.0, 0.0)
		_vstrip(Vector3(x if x > -12.0 else -14.0, 12, -140.05), 12.0, PI)
	for p: Vector3 in [Vector3(15, 19, -123), Vector3(4, 19, -134), Vector3(25, 19, -140), Vector3(0, 19, -145),
			Vector3(-25, 19, -145), Vector3(15, 19, -158), Vector3(-12, 19, -158), Vector3(-31, 19, -165)]:
		_ceiling_light(p, 24.0, 1.7)
	_light(Vector3(-31, 5, -172), Color(1.0, 0.15, 0.1), 1.6, 12.0)
	_sign(Vector3(-0.05, 3.5, -123), "SHIELDING STACK B\nDO NOT CLIMB", -PI * 0.5, 40)
	_sign(Vector3(0, 3.0, -150.05), "SHAFT PZ-9 // 40 M\nWATCH YOUR STEP", PI, 36)
	_sign(Vector3(0, 3.0, -139.95), "SHAFT PZ-9 // 40 M\nWATCH YOUR STEP", 0.0, 36)
	_sign(Vector3(-31, 7.2, -173.95), "DETECTOR CAVERN ->\nNO PHOTOGRAPHY. NO WITNESSES.", 0.0, 36)
	# enemy entrances cut into the stacks: doorways onto the tiers, a window onto the
	# drop gantry, ground doors in the far wall
	_doorway(Vector3(-11.98, 5, -134), PI * 0.5, 2.0, 2.6)
	_doorway(Vector3(-5, 5, -128.02), PI, 2.0, 2.6)
	for dx: float in [-16.0, 0.0, 20.0]:
		_doorway(Vector3(dx, 5, -165.98), 0.0, 2.2, 2.6)
	_doorway(Vector3(-18.5, 10, -140.02), PI, 2.0, 2.2)
	_doorway(Vector3(-35.98, 0, -144), PI * 0.5, 2.2, 2.6)
	_doorway(Vector3(-35.98, 0, -166), PI * 0.5, 2.2, 2.6)
	for dx: float in [-28.0, -8.0, 10.0, 26.0]:
		_doorway(Vector3(dx, 10, -165.98), 0.0, 1.6, 1.6)  # dead windows up the stack

	# explosives: both bridge ends, ramp feet, tier edges, the far lane
	for p: Vector3 in [Vector3(-8.6, 0, -141.0), Vector3(-9.4, 0, -141.6), Vector3(-8.6, 0, -142.4),
			Vector3(8.6, 0, -141.0), Vector3(9.4, 0, -141.6), Vector3(19.0, 0, -140.8), Vector3(19.0, 0, -141.9),
			Vector3(-28, 0, -141), Vector3(-28.8, 0, -141.6), Vector3(-34, 0, -160),
			Vector3(0, 5, -151.2), Vector3(-14, 5, -151.2), Vector3(6, 5, -138.6)]:
		_barrel(p)

	var door := _door(Vector3(-31, 3, -174.5), Vector3(10, 6, 0.6), "TS//SI-GAMMA//HCS//BIGOT LIST ONLY")
	sections.append({
		"name": title,
		"pa_line": "PA: Shielding blocks are load-bearing. Please aim around them.",
		"trigger": _trigger(Vector3(25, 2, -143), Vector3(10, 4, 2)),
		"spawns": PackedVector3Array([
			Vector3(-10.8, 5.1, -134), Vector3(-5, 5.1, -129.2),
			Vector3(0, 5.1, -164.8), Vector3(20, 5.1, -164.8), Vector3(-16, 5.1, -164.8),
			Vector3(15.5, 10.1, -145), Vector3(-18.5, 10.1, -141.2),
			Vector3(-34.8, 0.1, -144), Vector3(-34.8, 0.1, -166),
		]),
		"exit_door": door,
		"checkpoint": Vector3(25, 0.1, -123),
		"waves": [{"henchmen": 24, "captains": 1}, {"henchmen": 28, "captains": 2}, {"henchmen": 32, "captains": 2}],
	})


## Enemy-only gallery: solid concrete to the floor, capped with a doors-layer deck so
## the top bakes no navmesh island (enemies on it walk straight off the edge).
func _terrace(lo: Vector3, hi: Vector3) -> void:
	_block(lo, Vector3(hi.x, hi.y - 0.3, hi.z))
	_perch(_slab(Vector3(lo.x, hi.y - 0.3, lo.z), hi, _m_grate))


## Concrete shielding stack: solid block with dark seams every 2.5 m.
func _block(lo: Vector3, hi: Vector3) -> void:
	_slab(lo, hi, _m_concrete)
	var y := lo.y + 2.5
	while y < hi.y - 0.5:
		_deco_slab(Vector3(lo.x - 0.03, y - 0.06, lo.z - 0.03), Vector3(hi.x + 0.03, y + 0.06, hi.z + 0.03), _m_seam)
		y += 2.5


# =========================================================== section 3
func _build_detector(title: String) -> void:
	var cx := -31.0
	var ceil_y := 30.0
	# connecting corridor from the switchback
	_slab(Vector3(-36, -1, -184), Vector3(-26, 0, -174), _m_floor)
	_slab(Vector3(-37, 0, -184), Vector3(-36, 6, -175), _m_wall)
	_slab(Vector3(-26, 0, -184), Vector3(-25, 6, -175), _m_wall)
	_slab(Vector3(-37, 6, -185), Vector3(-25, 7, -175), _m_ceiling)
	_ceiling_light(Vector3(-31, 5.9, -179), 10.0, 1.2)
	_sign(Vector3(-35.95, 3.0, -179), "EXPERIMENT [REDACTED]\nNOT A WEAPON (OFFICIALLY)", PI * 0.5, 34)
	# cavern shell x -62..0, z -184..-245
	_slab(Vector3(-62, -1, -245), Vector3(0, 0, -184), _m_floor)
	_slab(Vector3(-62, 0, -245), Vector3(-61, ceil_y, -184), _m_wall)
	_slab(Vector3(-1, 0, -245), Vector3(0, ceil_y, -184), _m_wall)
	_slab(Vector3(-62, 0, -245), Vector3(0, ceil_y, -244), _m_wall)
	_slab(Vector3(-62, 0, -185), Vector3(-36, ceil_y, -184), _m_wall)
	_slab(Vector3(-26, 0, -185), Vector3(0, ceil_y, -184), _m_wall)
	_slab(Vector3(-36, 6, -185), Vector3(-26, ceil_y, -184), _m_wall)
	_slab(Vector3(-62, ceil_y, -245), Vector3(0, ceil_y + 1, -184), _m_ceiling)

	# the detector: octagonal ring stack around the beam line, axis along z
	var dc := Vector3(cx, 12.5, -219)
	var body := StaticBody3D.new()
	body.collision_layer = GameConst.LAYER_WORLD
	body.collision_mask = 0
	nav_region.add_child(body)
	body.position = dc
	body.rotation.x = PI * 0.5
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 12.4
	cyl.height = 18.0
	shape.shape = cyl
	body.add_child(shape)
	# plinth wider than the ring: no overhang near the floor for anyone to hide under
	_slab(Vector3(cx - 13, 0, -229), Vector3(cx + 13, 0.8, -209), _m_concrete)
	_hazard_stripe(Vector3(cx, 0.82, -209.15), Vector3(26, 0.02, 0.3))
	_deco_slab(Vector3(cx - 13.03, 0, -229.03), Vector3(cx + 13.03, 0.3, -208.97), _m_grime)
	for i in range(5):
		var zc := -211.5 - float(i) * 3.6
		_oct_ring(Vector3(cx, dc.y, zc), 9.8, 2.8, 3.0, _m_yoke)
		_oct_ring(Vector3(cx, dc.y, zc), 6.6, 2.6, 3.0, _m_blue)
		_oct_ring(Vector3(cx, dc.y, zc), 3.4, 2.4, 3.0, _m_steel)
		if i < 4:
			_oct_ring(Vector3(cx, dc.y, zc - 1.8), 12.3, 0.2, 0.3, _m_strip)
	_oct_ring(Vector3(cx, dc.y, -209.95), 9.5, 0.25, 0.1, _m_hazard)
	_oct_ring(Vector3(cx, dc.y, -209.95), 6.3, 0.25, 0.1, _m_hazard)
	_deco_cylinder(Vector3(cx, dc.y, -219), 3.4, 17.0, _m_dark, Vector3(PI * 0.5, 0, 0))
	# the beam line threads the cavern and the detector
	_deco_cylinder(Vector3(cx, dc.y, -214.5), 0.6, 61.0, _m_steel, Vector3(PI * 0.5, 0, 0))
	for z: float in [-188.0, -196.0, -204.0, -232.0, -240.0]:
		_deco_cylinder(Vector3(cx, dc.y, z), 0.85, 3.0, _m_blue, Vector3(PI * 0.5, 0, 0))
	for fx: float in [-8.0, 8.0]:
		_deco_slab(Vector3(cx + fx - 1.5, 0, -227), Vector3(cx + fx + 1.5, 4.5, -211), _m_trim)
	_light(Vector3(cx, dc.y, -206), Color(0.3, 0.55, 1.0), 3.0, 22.0)
	_light(Vector3(cx, 3, -205), Color(1.0, 0.85, 0.4), 1.2, 14.0)

	# raw-concrete terraces (enemy galleries, y 5 and y 10) along the walls: solid to the
	# floor so nobody stands under a perch, no ramps (enemies spill off the edges)
	_terrace(Vector3(-61, 0, -236), Vector3(-55, 5, -196))
	_terrace(Vector3(-7, 0, -236), Vector3(-1, 5, -196))
	_terrace(Vector3(-61, 0, -244), Vector3(-54.5, 5, -236))  # the gap is the final door
	_terrace(Vector3(-45.5, 0, -244), Vector3(-1, 5, -236))
	_perch(_slab(Vector3(-54.5, 4.7, -244), Vector3(-45.5, 5, -236), _m_grate))
	_terrace(Vector3(-61, 5, -244), Vector3(-1, 10, -241))
	_hazard_stripe(Vector3(-55.15, 5.02, -216), Vector3(0.3, 0.02, 40))
	_hazard_stripe(Vector3(-6.85, 5.02, -216), Vector3(0.3, 0.02, 40))
	_hazard_stripe(Vector3(-31, 5.02, -236.15), Vector3(48, 0.02, 0.3))
	_hazard_stripe(Vector3(-31, 10.02, -241.15), Vector3(60, 0.02, 0.3))
	for z: float in [-200.0, -212.0, -224.0]:
		_deco_slab(Vector3(-55.1, 5, z - 0.05), Vector3(-55.0, 6.1, z + 0.05), _m_steel)
		_deco_slab(Vector3(-7.0, 5, z - 0.05), Vector3(-6.9, 6.1, z + 0.05), _m_steel)
	_deco_slab(Vector3(-55.1, 6.0, -236), Vector3(-55.0, 6.1, -196), _m_steel)
	_deco_slab(Vector3(-7.0, 6.0, -236), Vector3(-6.9, 6.1, -196), _m_steel)
	# side gantries (y 10) over the terraces: drop-off perches
	_perch(_slab(Vector3(-61, 9.7, -216), Vector3(-57, 10, -206), _m_grate))
	_perch(_slab(Vector3(-5, 9.7, -216), Vector3(-1, 10, -206), _m_grate))
	# crane bridge (y 14), deco: henchmen jump off it straight down to the floor
	_deco_slab(Vector3(-61, 13.7, -202), Vector3(-1, 14, -199), _m_grate)
	_hazard_stripe(Vector3(-31, 14.02, -199.15), Vector3(60, 0.02, 0.3))
	_hazard_stripe(Vector3(-31, 14.02, -201.85), Vector3(60, 0.02, 0.3))
	for x: float in [-55.0, -43.0, -19.0, -7.0]:
		_deco_box(Vector3(x, 22, -200.5), Vector3(0.12, 16, 0.12), _m_trim)
	_deco_slab(Vector3(-61, 14, -200.7), Vector3(-1, 14.9, -200.3), _m_hazard)  # crane girder
	_light(Vector3(-31, 13.4, -200.5), Color(1.0, 0.8, 0.4), 1.5, 16.0)

	# lights: high bays, wall strips, red warning by the exit
	for p: Vector3 in [Vector3(-48, 29, -194), Vector3(-14, 29, -194), Vector3(-48, 29, -219), Vector3(-14, 29, -219),
			Vector3(-48, 29, -238), Vector3(-14, 29, -238), Vector3(-31, 29, -232)]:
		_ceiling_light(p, 34.0, 2.0)
	for z: float in [-192.0, -204.0, -220.0, -232.0]:
		_vstrip(Vector3(-60.95, 18, z), 18.0, PI * 0.5)
		_vstrip(Vector3(-1.05, 18, z), 18.0, -PI * 0.5)
	for x: float in [-56.0, -44.0, -18.0, -6.0]:
		_vstrip(Vector3(x, 20, -243.95), 16.0, 0.0)
	_light(Vector3(-50, 6.5, -233), Color(1.0, 0.15, 0.1), 2.0, 12.0)
	_deco_slab(Vector3(-60.98, 0, -244), Vector3(-60.94, 2.0, -185), _m_grime)
	_deco_slab(Vector3(-1.06, 0, -244), Vector3(-1.02, 2.0, -185), _m_grime)
	_deco_slab(Vector3(-61, 0, -243.98), Vector3(-1, 2.0, -243.94), _m_grime)
	# enemy entrances: doorways and window openings at every level of the cavern wall
	for y: float in [14.0, 10.0]:
		var zz := -200.5 if y > 12.0 else -211.0
		_doorway(Vector3(-60.98, y, zz), PI * 0.5, 2.0, 2.2)
		_doorway(Vector3(-1.02, y, zz), -PI * 0.5, 2.0, 2.2)
	_doorway(Vector3(-60.98, 5, -232), PI * 0.5, 2.0, 2.6)
	_doorway(Vector3(-1.02, 5, -232), -PI * 0.5, 2.0, 2.6)
	for dx: float in [-36.0, -24.0]:
		_doorway(Vector3(dx, 10, -243.98), 0.0, 2.0, 2.4)
	_doorway(Vector3(-42, 5, -240.98), 0.0, 2.2, 2.6)
	_doorway(Vector3(-20, 5, -240.98), 0.0, 2.2, 2.6)
	_doorway(Vector3(cx, 0, -235.98), 0.0, 2.6, 3.0)
	_doorway(Vector3(-54.98, 0, -215), PI * 0.5, 2.2, 2.6)
	_doorway(Vector3(-7.02, 0, -215), -PI * 0.5, 2.2, 2.6)
	_doorway(Vector3(-58, 0, -195.98), 0.0, 2.2, 2.6)
	_doorway(Vector3(-4, 0, -195.98), 0.0, 2.2, 2.6)

	# explosives: entrance, terrace feet, around the plinth, on the terraces
	for p: Vector3 in [Vector3(-28.5, 0, -186.5), Vector3(-33.5, 0, -186.5), Vector3(-45.5, 0, -231.0),
			Vector3(-44.4, 0, -231.3), Vector3(-16.5, 0, -231.0), Vector3(-16.5, 0, -235.0),
			Vector3(-38, 0, -207.5), Vector3(-24, 0, -207.5), Vector3(-38.6, 0, -206.8),
			Vector3(-58, 5, -210), Vector3(-4, 5, -228), Vector3(-30, 5, -239.2), Vector3(-52, 0, -192)]:
		_barrel(p)

	# the redacted exit, at floor level under the back terrace so players can walk in
	final_door = Node3D.new()
	add_child(final_door)
	final_door.position = Vector3(-50, 2.1, -235.65)
	var slab := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(8, 4.2, 0.6)
	slab.mesh = sm
	slab.material_override = _m_door
	final_door.add_child(slab)
	for y: float in [0.6, -0.1, -0.8]:
		var bar := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(5, 0.5, 0.05)
		bar.mesh = bb
		bar.material_override = _m_dark
		bar.position = Vector3(0, y, 0.33)
		final_door.add_child(bar)
	var door_sign := _sign(Vector3(-50, 3.6, -235.3), "[ REDACTED ]", 0.0, 64)
	door_sign.reparent(final_door)
	reveal_label = Label3D.new()
	reveal_label.text = "PROJECT [REDACTED]: DEEP STATE TOP SECRET\n(you are not cleared to read this)"
	reveal_label.font_size = 56
	reveal_label.pixel_size = 0.006
	reveal_label.outline_size = 10
	reveal_label.modulate = Color(0.4, 1.0, 0.45)
	reveal_label.visible = false
	add_child(reveal_label)
	_vault(Vector3(-50, 0, -236), Vector3(8, 4.2, 7.5), Vector3(8, 4.2, 0.6), false)
	_final_light_pos = Vector3(-50, 3.5, -233)

	sections.append({
		"name": title,
		"pa_line": "PA: The detector is calibrating. Please die quietly so it can concentrate.",
		"trigger": _trigger(Vector3(cx, 2, -190), Vector3(30, 4, 2)),
		"spawns": PackedVector3Array([
			Vector3(-45, 13.4, -200.5), Vector3(-17, 13.4, -200.5),
			Vector3(-59.8, 10.1, -211), Vector3(-2.2, 10.1, -211),
			Vector3(-36, 10.1, -242.8), Vector3(-24, 10.1, -242.8),
			Vector3(-42, 5.1, -239.8), Vector3(-20, 5.1, -239.8), Vector3(-59.8, 5.1, -232),
			Vector3(cx, 0.1, -234.8), Vector3(-53.8, 0.1, -215), Vector3(-8.2, 0.1, -215),
			Vector3(-58, 0.1, -194.8), Vector3(-4, 0.1, -194.8),
		]),
		"exit_door": null,
		"checkpoint": Vector3(cx, 0.1, -178),
		"waves": [{"henchmen": 28, "captains": 2}, {"henchmen": 34, "captains": 2}, {"henchmen": 40, "captains": 3}],
	})


func reveal() -> void:
	if final_door != null:
		var tw := create_tween()
		tw.tween_property(final_door, "position:y", final_door.position.y - 4.5, 3.0).set_trans(Tween.TRANS_SINE)
	if reveal_label != null:
		reveal_label.visible = true
	_light(_final_light_pos, Color(1.0, 0.8, 0.45), 2.0, 14.0)
