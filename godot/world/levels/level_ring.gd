extends LevelBuilder
## Level A: THE RING. A service corridor bends into a C-shaped beam-ring corridor that
## wraps the west half of a tall circular core chamber; the exit leaves from the
## north-east. Everything is built from boxes in code (curves = rings of box segments).
##
## Plan (x east, -z north). Ring / chamber centre RC = (-14, -89).
##   1. SERVICE CORRIDOR   x -4.5..4.5, z +2..-59 (61 m sightline, 6 m high), then a 90° left
##                         elbow into a 9 m stub (z -59..-69). East wall ledge (y 2.6) with
##                         a ramp. Exit door at x = -14 (the ring mouth).
##   2. THE RING           corridor r 20..30 (10 m wide, 8 m high) from a = 270° (south)
##                         round the west to a = 90° (north). Three outer-wall gantries
##                         (deck y 3, r 25..30) each with a 12 m ramp descending toward the
##                         player, plus an inner drop ledge. Crowds pour round the curve
##                         (44 m chord sightline). Two sealed core doors in the inner wall.
##   3. THE CORE           chamber r 18, 20 m tall. Floor rim r 11..18, pit r < 11 (fatal),
##                         reactor pillar r 2.5 on a core platform r 5.5. Balcony (y 4.5,
##                         r 15..18) in four arcs joined to the rim by four wall ramps; two
##                         upper bridges balcony -> upper core ring; four lower bridges
##                         rim -> core. Exit: north stub -> corridor -> redacted blast door.
## Angles: a = 0° east, 90° north (-z), 180° west, 270° south.
##
## Core doors are baked into the navmesh as obstacles (so ring henchmen never path into a
## sealed chamber), and the navmesh is re-baked when they open.

const RC := Vector3(-14.0, 0.0, -89.0)
const RING_IN := 20.0
const RING_OUT := 30.0
const RING_H := 8.0
const GANTRY_Y := 3.0
const CH_R := 18.0
const CH_H := 20.0
const PIT_R := 11.0
const CORE_R := 5.5
const PILLAR_R := 2.5
const BALC_Y := 4.5
const BALC_IN := 15.0

var _core_door_a: StaticBody3D
var _core_door_b: StaticBody3D

var _m_steel: StandardMaterial3D
var _m_panel: StandardMaterial3D
var _m_grate: StandardMaterial3D
var _m_core: StandardMaterial3D
var _m_red: StandardMaterial3D
var _m_concrete: StandardMaterial3D
var _m_grime: StandardMaterial3D


func build() -> void:
	_make_materials()
	_make_ring_materials()
	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavRegion"
	add_child(nav_region)
	player_spawn = Vector3(0, 0.1, -2.0)
	dummy_spawn = Vector3(1.5, 0.0, -2.0)
	intro_text = "Service Corridor 7. Follow the light strips. Hold the trigger."
	nav_bake_aabb = AABB(Vector3(-47, -2, -149), Vector3(56, 26, 153))
	_build_corridor()
	_build_ring()
	_build_core()
	_build_exit()
	_bake_navmesh()


# =========================================================== section 1
func _build_corridor() -> void:
	var geo := nav_region
	# shell: straight 61 m corridor, then the elbow stub running west to the ring mouth
	_box(geo, Vector3(0, -0.5, -34), Vector3(10, 1, 73), _m_floor)
	_box(geo, Vector3(-9.75, -0.5, -64), Vector3(9.5, 1, 12), _m_floor)
	_box(geo, Vector3(0, 6.5, -28.25), Vector3(10, 1, 61.5), _m_ceiling)
	_box(geo, Vector3(-4.75, 8.5, -64), Vector3(19.5, 1, 12), _m_ceiling)
	_box(geo, Vector3(0, 3, 2.5), Vector3(10, 6, 1), _m_wall)
	_box(geo, Vector3(-5, 3, -27.75), Vector3(1, 6, 60.5), _m_wall)
	_box(geo, Vector3(5, 3, -28), Vector3(1, 6, 61), _m_wall)
	_box(geo, Vector3(5, 4, -64.25), Vector3(1, 8, 11.5), _m_wall)
	_box(geo, Vector3(-9.25, 4, -58.5), Vector3(9.5, 8, 1), _m_wall)
	_box(geo, Vector3(0, 7, -58.5), Vector3(9, 2, 1), _m_wall)
	_box(geo, Vector3(-4.25, 4, -69.5), Vector3(19.5, 8, 1), _m_wall)
	# vertical light-strip wall panels, baseboard trim, cable tray, beam-line pipe
	var z := -2.0
	while z > -57.0:
		for side: float in [-1.0, 1.0]:
			_deco_box(Vector3(side * 4.47, 3.0, z), Vector3(0.06, 3.6, 0.22), _m_strip)
			_deco_box(Vector3(side * 4.44, 3.0, z - 2.0), Vector3(0.08, 4.4, 3.2), _m_panel)
		z -= 4.0
	for side: float in [-1.0, 1.0]:
		_deco_box(Vector3(side * 4.42, 0.15, -28), Vector3(0.12, 0.3, 60), _m_hazard)
		_deco_box(Vector3(side * 4.42, 5.4, -28), Vector3(0.14, 0.08, 60), _m_strip)
	_deco_cylinder(Vector3(-3.7, 5.6, -28), 0.28, 60, _m_blue, Vector3(PI * 0.5, 0, 0))
	_deco_box(Vector3(3.6, 5.5, -28), Vector3(0.6, 0.12, 60), _m_trim)
	_deco_box(Vector3(0, 0.02, -28), Vector3(0.15, 0.02, 60), _m_strip)
	for zz: float in [-6.0, -16.0, -26.0, -36.0, -46.0, -54.0]:
		_ceiling_light(Vector3(0, 5.9, zz), 13.0, 1.2)
	_ceiling_light(Vector3(-1, 7.9, -64), 14.0, 1.4)
	_ceiling_light(Vector3(-10, 7.9, -64), 12.0, 1.2)
	_light(Vector3(-12.5, 6.0, -64), Color(1.0, 0.2, 0.15), 1.6, 8.0)
	# east-wall ledge (henchmen appear above the sightline) and its ramp down
	_box(geo, Vector3(3.35, 2.45, -51), Vector3(2.3, 0.3, 12), _m_grate)
	_hazard_stripe(Vector3(2.22, 2.62, -51), Vector3(0.08, 0.04, 12))
	_ramp(geo, Vector3(3.35, 2.6, -45.2), Vector3(3.35, 0.0, -35.0), 2.2, _m_grate)
	for zz: float in [-46.0, -51.0, -56.0]:
		_deco_box(Vector3(2.35, 1.15, zz), Vector3(0.2, 2.3, 0.2), _m_trim)
	# the bend: hazard chevrons, maintenance hatches
	_hazard_stripe(Vector3(0, 0.02, -58.4), Vector3(9, 0.02, 0.3))
	# henchman entrances: dark doorways they spill out of, a short throw from the field of fire
	_doorway(Vector3(-4.45, 0.0, -50), PI * 0.5, 1.6, 2.4, 0.0)
	_doorway(Vector3(4.45, 2.6, -50), -PI * 0.5, 1.4, 2.3, 0.0)
	_doorway(Vector3(4.45, 2.6, -55), -PI * 0.5, 1.4, 2.3, 0.0)
	_doorway(Vector3(-8, 0.0, -68.95), 0.0, 1.8, 2.6, 0.0)
	_doorway(Vector3(-9, 0.0, -59.05), PI, 1.8, 2.6, 0.0)
	_doorway(Vector3(4.45, 0.0, -66), -PI * 0.5, 1.8, 2.6, 0.0)
	_doorway(Vector3(-4.45, 1.2, -38), PI * 0.5, 1.6, 1.1, 1.2)
	# raw concrete in the elbow: the service corridor gives way to the old works
	_deco_box(Vector3(-4.75, 1.5, -68.95), Vector3(19.4, 3.0, 0.06), _m_concrete)
	_deco_box(Vector3(-9.25, 1.5, -59.05), Vector3(9.4, 3.0, 0.06), _m_concrete)
	_deco_box(Vector3(4.45, 1.5, -64.25), Vector3(0.06, 3.0, 11.4), _m_concrete)
	_sign(Vector3(-4.45, 2.8, -6), "SERVICE CORRIDOR 7\nBEAM SECTOR 4 ACCESS", PI * 0.5, 40)
	_sign(Vector3(4.45, 2.8, -30), "RADIATION AREA\nDO NOT LOITER. DO NOT LICK.", -PI * 0.5, 32)
	_sign(Vector3(4.45, 4.6, -64), "RING ACCESS ->", -PI * 0.5, 40)
	# explosives: the don't-look cluster near the start, then the bend chokepoint
	for p: Vector3 in [Vector3(-3.2, 0, -20), Vector3(-3.2, 0, -21.2), Vector3(-2.4, 0, -20.6),
			Vector3(-3.7, 0, -44), Vector3(-3.8, 0, -57.6), Vector3(-3.0, 0, -57.9),
			Vector3(3.9, 0, -62.2), Vector3(-12.9, 0, -59.9)]:
		_barrel(p)
	# grenade launcher locker in the elbow (autopilot fetches it at (-11, -64))
	var pickup := Pickup.new()
	pickup.kind = Pickup.KIND_GRENADE_LAUNCHER
	add_child(pickup)
	pickup.position = Vector3(-11, 0, -64)
	_deco_box(Vector3(-12.6, 1.2, -68.7), Vector3(1.4, 2.4, 0.5), _m_red)
	_sign(Vector3(-12.6, 2.7, -68.4), "EMERGENCY\nORDNANCE", 0.0, 28)
	# ring mouth door (opens after section 1)
	var door := _door(Vector3(-14, 3, -64), Vector3(10, 6, 0.6), "BEAM RING - INTERLOCK SEALED")
	door.rotation.y = PI * 0.5
	_box(geo, Vector3(-14, 7, -64), Vector3(0.6, 2, 10), _m_wall)
	sections.append({
		"name": "SERVICE CORRIDOR 7",
		"pa_line": "PA: Intruders in Service Corridor 7. Please remain still while we shoot you.",
		"trigger": _trigger(Vector3(0, 2, -12), Vector3(9, 4, 2)),
		"spawns": PackedVector3Array([Vector3(3.6, 2.7, -50), Vector3(3.6, 2.7, -55),
			Vector3(-9, 0.1, -60.3), Vector3(-8, 0.1, -67.7), Vector3(3.3, 0.1, -66),
			Vector3(-3.3, 0.1, -50)]),
		"exit_door": door,
		"checkpoint": Vector3(0, 0.1, -3),
		"waves": [{"henchmen": 14, "captains": 0}, {"henchmen": 18, "captains": 1},
			{"henchmen": 22, "captains": 2}],
	})


# =========================================================== section 2
func _build_ring() -> void:
	var geo := nav_region
	_arc(geo, RING_IN - 1.0, RING_OUT + 1.0, 90, 270, -1.0, 0.0, _m_floor, 7.5, true)
	_arc(geo, RING_OUT, RING_OUT + 1.0, 90, 270, 0.0, RING_H, _m_concrete, 7.5, true)
	_arc(geo, RING_IN - 1.0, RING_OUT + 1.0, 90, 270, RING_H, RING_H + 0.6, _m_ceiling, 7.5, true)
	# outer wall: dark panels with vertical light strips, a dashed light band up high
	var a := 93.75
	while a < 270.0:
		_arc(self, RING_OUT - 0.08, RING_OUT, a - 1.5, a + 1.5, 0.6, 2.4, _m_strip, 3.0, false)
		_arc(self, RING_OUT - 0.1, RING_OUT, a - 3.4, a + 3.4, 4.0, 7.2, _m_panel, 6.8, false)
		_arc(self, RING_OUT - 0.12, RING_OUT, a - 1.0, a + 1.0, 6.6, 6.8, _m_strip, 2.0, false)
		a += 7.5
	_arc(self, RING_IN, RING_IN + 0.1, 90, 270, 0.0, 0.3, _m_hazard, 15.0, false)
	# the beam pipe: blue magnet line hung along the inner wall
	a = 90.0
	while a < 270.0:
		var am := a + 5.0
		var p := _polar(am, RING_IN + 0.9, 6.0)
		_deco_cylinder(p, 0.45, 2.0 * (RING_IN + 0.9) * tan(deg_to_rad(5.0)) + 0.05, _m_blue,
			Vector3(PI * 0.5, deg_to_rad(am), 0))
		a += 10.0
	for la: float in [100.0, 125.0, 150.0, 175.0, 200.0, 225.0, 250.0]:
		_ceiling_light(_polar(la, 25.0, RING_H - 0.1), 18.0, 1.4)
	_light(_polar(180.0, 26.0, 1.0), Color(0.3, 0.5, 1.0), 1.2, 14.0)
	# gantries along the outer wall, each with a ramp that runs down toward the player
	for g: Array in [[100.0, 122.0], [150.0, 172.0], [200.0, 222.0]]:
		_ring_gantry(g[0], g[1])
	# inner drop ledge in sight of the player's stand
	_arc(geo, RING_IN, RING_IN + 2.6, 224, 238, GANTRY_Y - 0.3, GANTRY_Y, _m_grate, 7.0, true)
	_arc(self, RING_IN + 2.55, RING_IN + 2.65, 224, 238, GANTRY_Y, GANTRY_Y + 0.04, _m_hazard, 7.0, false)
	var lr_m := 21.6
	var lr_end := sqrt(lr_m * lr_m + 25.0)
	var lr_span := 2.0 * rad_to_deg(atan(5.0 / lr_m))
	_ramp(geo, _polar(224.5, lr_end, GANTRY_Y), _polar(224.5 - lr_span, lr_end, 0.0), 1.8, _m_grate)
	# signage
	_sign(_polar(262.0, RING_OUT - 0.05, 3.2), "LHC RING SECTOR 4\nBEAM ACTIVE - KEEP MOVING", deg_to_rad(262.0 - 90.0), 40)
	_sign(_polar(186.0, RING_OUT - 0.05, 4.4), "CRYO LINE 4B\nCONTENTS: VERY COLD, VERY SECRET", deg_to_rad(186.0 - 90.0), 32)
	_sign(_polar(135.0, RING_OUT - 0.05, 4.4), "YOU ARE HERE\n(UNFORTUNATELY)", deg_to_rad(135.0 - 90.0), 36)
	# henchman entrances: doorways onto every gantry, doorways under the decks, windows in
	# the inner wall; each opens a few metres from the field of fire
	for da: float in [106.0, 115.0, 156.0, 165.0, 206.0, 215.0]:
		_doorway(_polar(da, RING_OUT - 0.15, GANTRY_Y), deg_to_rad(da - 90.0), 1.6, 2.4, 0.0)
	for da: float in [110.0, 160.0, 210.0]:
		_doorway(_polar(da, RING_OUT - 0.15, 0.0), deg_to_rad(da - 90.0), 1.8, 2.4, 0.0)
	_doorway(_polar(231.0, RING_IN + 0.05, GANTRY_Y), deg_to_rad(231.0 + 90.0), 1.6, 2.4, 0.0)
	for wa: float in [140.0, 185.0]:
		_doorway(_polar(wa, RING_IN + 0.05, 1.1), deg_to_rad(wa + 90.0), 2.0, 1.2, 1.1)
	# explosives against the walls at the ramp feet and on the gantry decks
	for b: Array in [[192.0, 20.7, 0.0], [193.6, 20.7, 0.0], [150.0, 20.7, 0.0], [176.0, 29.3, 0.0],
			[218.0, 29.0, GANTRY_Y], [161.0, 29.2, GANTRY_Y], [110.0, 29.2, GANTRY_Y], [128.0, 20.8, 0.0]]:
		_barrel(_polar(b[0], b[1], b[2]))
	var trig := _trigger(_polar(250.0, 23.5, 2.0), Vector3(10, 4, 6))
	trig.rotation.y = deg_to_rad(250.0)
	sections.append({
		"name": "THE RING",
		"pa_line": "PA: Ring sector staff, defend the loop. Overtime is approved.",
		"trigger": trig,
		"spawns": PackedVector3Array([
			_polar(206, 28.9, 3.1), _polar(215, 28.9, 3.1), _polar(231, 21.1, 3.1),
			_polar(156, 28.9, 3.1), _polar(165, 28.9, 3.1), _polar(106, 28.9, 3.1), _polar(115, 28.9, 3.1),
			_polar(210, 28.9, 0.1), _polar(160, 28.9, 0.1), _polar(110, 28.9, 0.1),
			_polar(140, 21.1, 0.1), _polar(185, 21.1, 0.1)]),
		"exit_door": null,  # set in _build_core
		"checkpoint": Vector3(-8, 0.1, -64),
		"waves": [{"henchmen": 22, "captains": 1}, {"henchmen": 28, "captains": 2},
			{"henchmen": 34, "captains": 3}],
	})


## Outer-wall gantry deck over [a0, a1] plus a ramp descending from its a1 end toward
## higher angles (toward the player's stand at 250°).
func _ring_gantry(a0: float, a1: float) -> void:
	var geo := nav_region
	_arc(geo, 25.0, RING_OUT, a0, a1, GANTRY_Y - 0.3, GANTRY_Y, _m_grate, 5.5, true)
	_arc(self, 24.95, 25.05, a0, a1, GANTRY_Y, GANTRY_Y + 0.04, _m_hazard, 5.5, false)
	_arc(self, 24.9, 25.0, a0, a1, GANTRY_Y - 0.3, GANTRY_Y, _m_strip, 5.5, false)
	var am := a0 + 2.0
	while am < a1:
		_deco_box(_polar(am, 25.3, (GANTRY_Y - 0.3) * 0.5), Vector3(0.2, GANTRY_Y - 0.3, 0.2), _m_trim)
		am += 6.5
	var rm := 26.3
	var half_len := 6.0
	var r_end := sqrt(rm * rm + half_len * half_len)
	var span := 2.0 * rad_to_deg(atan(half_len / rm))
	var top_a := a1 - 0.5
	_ramp(geo, _polar(top_a, r_end, GANTRY_Y), _polar(top_a + span, r_end, 0.0), 2.2, _m_grate)


# =========================================================== section 3
func _build_core() -> void:
	var geo := nav_region
	# chamber wall: 24 segments of 15°, two entrances (135°, 225°) facing the ring
	for k in range(24):
		var c := float(k) * 15.0
		if is_equal_approx(c, 135.0) or is_equal_approx(c, 225.0):
			_arc(geo, CH_R, RING_IN, c - 7.5, c + 7.5, 4.2, CH_H, _m_concrete, 15.0, true)
		else:
			_arc(geo, CH_R, RING_IN, c - 7.5, c + 7.5, 0.0, CH_H, _m_concrete, 15.0, true)
	_vcyl(self, Vector3(RC.x, CH_H + 0.5, RC.z), RING_IN, 1.0, _m_ceiling, false)
	# rim floor, pit, reactor pillar and core platforms
	_arc(geo, PIT_R, CH_R + 0.5, 0, 360, -1.0, 0.0, _m_floor, 15.0, true)
	_arc(self, PIT_R - 0.05, PIT_R + 0.05, 0, 360, -0.01, 0.03, _m_hazard, 15.0, false)
	_arc(self, PIT_R - 0.5, PIT_R, 0, 360, -32.0, -1.0, _m_dark, 15.0, false)
	_vcyl(self, Vector3(RC.x, -32.5, RC.z), PIT_R, 1.0, _m_dark, false)
	_vcyl(geo, Vector3(RC.x, (CH_H - 32.0) * 0.5, RC.z), PILLAR_R, CH_H + 32.0, _m_steel, true)
	_vcyl(geo, Vector3(RC.x, -0.5, RC.z), CORE_R, 1.0, _m_floor, true)
	_vcyl(geo, Vector3(RC.x, BALC_Y - 0.15, RC.z), CORE_R, 0.3, _m_grate, true)
	for y: float in [-20.0, -12.0, -6.0, 2.0, 7.0, 10.0, 13.0, 16.0]:
		_vcyl(self, Vector3(RC.x, y, RC.z), PILLAR_R + 0.12, 0.5, _m_core, false)
	_light(Vector3(RC.x, 9.0, RC.z), Color(0.35, 0.55, 1.0), 2.4, 26.0)
	_light(Vector3(RC.x, -14.0, RC.z), Color(0.3, 0.5, 1.0), 2.5, 30.0)
	# lower bridges rim -> core at player level
	for a: float in [0.0, 90.0, 180.0, 270.0]:
		_radial_box(geo, a, CORE_R - 1.0, PIT_R + 0.6, -0.5, 0.0, 3.0, _m_trim)
		for s: float in [-1.0, 1.0]:
			var off := Vector3(sin(deg_to_rad(a)), 0, cos(deg_to_rad(a))) * 1.45 * s
			_radial_deco(a, CORE_R, PIT_R, 0.0, 0.04, 0.1, _m_hazard, off)
	# balcony: four arcs centred on 45/135/225/315, joined to the rim by wall ramps in
	# the gaps (each ramp top meets the next arc), so nobody up there is stranded
	for c: float in [45.0, 135.0, 225.0, 315.0]:
		_arc(geo, BALC_IN, CH_R + 0.2, c - 22.0, c + 22.0, BALC_Y - 0.3, BALC_Y, _m_grate, 7.4, true)
		_arc(self, BALC_IN - 0.05, BALC_IN + 0.05, c - 22.0, c + 22.0, BALC_Y, BALC_Y + 0.04, _m_hazard, 7.4, false)
		_arc(self, BALC_IN - 0.1, BALC_IN, c - 22.0, c + 22.0, BALC_Y - 0.3, BALC_Y, _m_strip, 7.4, false)
		for pa: float in [c - 16.0, c, c + 16.0]:
			_deco_box(_polar(pa, BALC_IN + 0.3, (BALC_Y - 0.3) * 0.5), Vector3(0.25, BALC_Y - 0.3, 0.25), _m_trim)
	var rm := 16.0
	var half_len := 7.0
	var r_end := sqrt(rm * rm + half_len * half_len)
	var half_span := rad_to_deg(atan(half_len / rm))
	for g: float in [0.0, 90.0, 180.0, 270.0]:
		_ramp(geo, _polar(g + half_span, r_end, BALC_Y), _polar(g - half_span, r_end, 0.0), 2.4, _m_grate)
	# upper bridges balcony -> upper core ring (over the rim and the pit)
	for a: float in [45.0, 315.0]:
		_radial_box(geo, a, CORE_R - 1.0, BALC_IN + 0.8, BALC_Y - 0.3, BALC_Y, 3.0, _m_trim)
		for s: float in [-1.0, 1.0]:
			var off := Vector3(sin(deg_to_rad(a)), 0, cos(deg_to_rad(a))) * 1.45 * s
			_radial_deco(a, CORE_R, BALC_IN, BALC_Y, BALC_Y + 0.04, 0.1, _m_hazard, off)
	# wall dressing: tall light strips, dashed band, ceiling lights
	for k in range(24):
		var c := float(k) * 15.0 + 7.5
		_arc(self, CH_R - 0.08, CH_R, c - 1.2, c + 1.2, 6.0, 15.0, _m_strip, 2.4, false)
		_arc(self, CH_R - 0.1, CH_R, c - 5.5, c + 5.5, 6.0, 15.0, _m_panel, 11.0, false)
		_arc(self, CH_R - 0.1, CH_R, c - 2.0, c + 2.0, 16.5, 16.8, _m_strip, 4.0, false)
	for a: float in [0.0, 90.0, 180.0, 270.0]:
		_ceiling_light(_polar(a, 12.0, CH_H - 0.2), 24.0, 1.7)
	for a: float in [45.0, 135.0, 225.0, 315.0]:
		_light(_polar(a, 16.5, BALC_Y + 3.0), Color(0.85, 0.92, 1.0), 1.1, 12.0)
	_light(_polar(10.0, 16.0, 12.0), Color(1.0, 0.15, 0.1), 1.6, 14.0)
	_sign(_polar(0.0, CH_R - 0.12, 9.5), "REACTOR CORE ACCESS\nCLEARANCE: OMEGA-BLACK", deg_to_rad(-90.0), 56)
	_sign(_polar(180.0, CH_R - 0.12, 3.0), "MIND THE PIT\n(SERIOUSLY)", deg_to_rad(90.0), 40)
	_sign(_polar(225.0, CH_R - 0.12, 2.6), "CORE FLOOR", deg_to_rad(135.0), 32)
	# explosives at the bridge heads, ramp feet and on the balcony
	for b: Array in [[30.0, 4.8, 0.0], [330.0, 4.8, 0.0], [150.0, 4.8, 0.0], [60.0, 17.2, 0.0],
			[300.0, 17.2, 0.0], [45.0, 17.4, BALC_Y], [315.0, 17.4, BALC_Y], [200.0, 12.2, 0.0],
			[201.5, 12.4, 0.0]]:
		_barrel(_polar(b[0], b[1], b[2]))
	# the two core doors: navmesh obstacles until they open (see open_door)
	_core_door_a = _core_door(225.0, "CORE - SEALED")
	_core_door_b = _core_door(135.0, "CORE - SEALED")
	sections[1]["exit_door"] = _core_door_a
	var trig := _trigger(_polar(225.0, 14.0, 2.0), Vector3(4, 4, 6))
	trig.rotation.y = deg_to_rad(225.0)
	# henchman entrances: a doorway behind every balcony spawn, ground doors under the far
	# balcony, hatches in the reactor pillar on both core levels
	var spawns := PackedVector3Array()
	for c: float in [45.0, 135.0, 225.0, 315.0]:
		for da: float in [c - 12.0, c + 12.0]:
			_doorway(_polar(da, CH_R - 0.15, BALC_Y), deg_to_rad(da - 90.0), 1.6, 2.4, 0.0)
			spawns.append(_polar(da, 17.0, BALC_Y + 0.1))
	for da: float in [30.0, 330.0]:
		_doorway(_polar(da, CH_R - 0.15, 0.0), deg_to_rad(da - 90.0), 1.8, 2.6, 0.0)
		spawns.append(_polar(da, 16.9, 0.1))
	for h: Array in [[90.0, BALC_Y], [270.0, BALC_Y], [0.0, 0.0], [180.0, 0.0]]:
		_doorway(_polar(h[0], PILLAR_R + 0.05, h[1]), deg_to_rad(float(h[0]) + 90.0), 1.3, 2.2, 0.0)
		spawns.append(_polar(h[0], 3.6, float(h[1]) + 0.1))
	sections.append({
		"name": "THE CORE",
		"pa_line": "PA: Do NOT touch the core. Do not look at the core. Do not shoot near the core.",
		"trigger": trig,
		"spawns": spawns,
		"exit_door": null,
		"checkpoint": _polar(235.0, 24.0, 0.1),
		"waves": [{"henchmen": 30, "captains": 2}, {"henchmen": 36, "captains": 2},
			{"henchmen": 44, "captains": 3}],
	})


func _core_door(a: float, text: String) -> StaticBody3D:
	var door := _door(_polar(a, (CH_R + RING_IN) * 0.5, 2.1), Vector3(5.4, 4.2, 0.6), text)
	door.rotation.y = deg_to_rad(a + 90.0)
	door.reparent(nav_region)
	door.collision_layer = GameConst.LAYER_WORLD | GameConst.LAYER_DOORS
	for s: float in [-1.0, 1.0]:
		var p := _polar(a + s * 7.3, RING_IN + 0.05, 2.1)
		var post := _deco_box(p, Vector3(0.3, 4.2, 0.12), _m_hazard)
		post.rotation.y = deg_to_rad(a + 90.0)
	return door


# =========================================================== exit / finale
func _build_exit() -> void:
	var geo := nav_region
	_box(geo, Vector3(-4.75, -0.5, -114), Vector3(20.5, 1, 12), _m_floor)
	_box(geo, Vector3(0, -0.5, -133.5), Vector3(10, 1, 27), _m_floor)
	_box(geo, Vector3(-4.75, 8.5, -114), Vector3(19.5, 1, 12), _m_ceiling)
	_box(geo, Vector3(0, 6.5, -133), Vector3(10, 1, 27), _m_ceiling)
	_box(geo, Vector3(-4.25, 4, -108.5), Vector3(19.5, 8, 1), _m_wall)
	_box(geo, Vector3(-9.25, 4, -119.5), Vector3(9.5, 8, 1), _m_wall)
	_box(geo, Vector3(0, 7, -119.5), Vector3(9, 2, 1), _m_wall)
	_box(geo, Vector3(5, 4, -113.75), Vector3(1, 8, 11.5), _m_wall)
	_box(geo, Vector3(5, 3, -133), Vector3(1, 6, 27), _m_wall)
	_box(geo, Vector3(-5, 3, -133), Vector3(1, 6, 27), _m_wall)
	_box(geo, Vector3(0, 3, -147), Vector3(10, 6, 1), _m_wall)
	var z := -122.0
	while z > -144.0:
		for side: float in [-1.0, 1.0]:
			_deco_box(Vector3(side * 4.47, 3.0, z), Vector3(0.06, 3.6, 0.22), _m_strip)
		z -= 4.0
	_ceiling_light(Vector3(-6, 7.9, -114), 14.0, 1.2)
	_ceiling_light(Vector3(0, 5.9, -128), 12.0, 1.0)
	_light(Vector3(0, 5.0, -141), Color(1.0, 0.15, 0.1), 2.0, 12.0)
	_sign(Vector3(-4.45, 2.8, -126), "EXIT? NO.\nFACILITY [REDACTED] ->", PI * 0.5, 36)
	final_door = Node3D.new()
	add_child(final_door)
	final_door.position = Vector3(0, 3, -145.9)
	var slab := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(9, 6, 0.6)
	slab.mesh = sm
	slab.material_override = _m_door
	final_door.add_child(slab)
	for y: float in [1.2, 0.3, -0.6]:
		var bar := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(6, 0.5, 0.05)
		bar.mesh = bb
		bar.material_override = _m_dark
		bar.position = Vector3(0, y, 0.33)
		final_door.add_child(bar)
	var door_sign := _sign(Vector3(0, 5.2, -145.55), "[ REDACTED ]", 0.0, 56)
	door_sign.reparent(final_door)
	reveal_label = Label3D.new()
	reveal_label.text = "PROJECT [REDACTED]\nBEAM ENERGY DIVERTED TO: [REDACTED]\n(you are not cleared to read this)"
	reveal_label.font_size = 48
	reveal_label.pixel_size = 0.008
	reveal_label.outline_size = 10
	reveal_label.modulate = Color(0.4, 1.0, 0.45)
	reveal_label.position = Vector3(0, 3, -146.4)
	reveal_label.visible = false
	add_child(reveal_label)


func open_door(door: Node3D) -> void:
	super.open_door(door)
	if door != null and door == _core_door_a:
		super.open_door(_core_door_b)
		_bake_navmesh()  # the sealed core was a navmesh obstacle; let henchmen through


func reveal() -> void:
	if final_door != null:
		var tw := create_tween()
		tw.tween_property(final_door, "position:y", final_door.position.y + 7.0, 3.0).set_trans(Tween.TRANS_SINE)
	if reveal_label != null:
		reveal_label.visible = true
	_light(Vector3(0, 3, -144), Color(0.3, 1.0, 0.4), 3.0, 14.0)


# =========================================================== helpers
func _make_ring_materials() -> void:
	# cool grey-blue metal palette
	_m_floor = _mat(Color(0.17, 0.19, 0.23))
	_m_floor.metallic = 0.4
	_m_wall = _mat(Color(0.34, 0.38, 0.45))
	_m_wall.metallic = 0.5
	_m_ceiling = _mat(Color(0.2, 0.22, 0.27))
	_m_trim = _mat(Color(0.28, 0.31, 0.37))
	_m_trim.metallic = 0.7
	_m_steel = _mat(Color(0.3, 0.34, 0.42))
	_m_steel.metallic = 0.8
	_m_steel.roughness = 0.45
	_m_panel = _mat(Color(0.12, 0.14, 0.19))
	_m_grate = _mat(Color(0.24, 0.27, 0.33))
	_m_grate.metallic = 0.7
	_m_red = _mat(Color(0.6, 0.1, 0.08))
	_m_concrete = _mat(Color(0.4, 0.39, 0.37))
	_m_concrete.roughness = 1.0
	_m_grime = _mat(Color(0.1, 0.09, 0.08))
	_m_core = StandardMaterial3D.new()
	_m_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_m_core.albedo_color = Color(0.4, 0.65, 1.0)
	_m_core.emission_enabled = true
	_m_core.emission = Color(0.35, 0.6, 1.0)
	_m_core.emission_energy_multiplier = 3.0


## Point at angle a_deg (0 = east, 90 = north/-z) and radius r around the ring centre.
func _polar(a_deg: float, r: float, y: float) -> Vector3:
	var a := deg_to_rad(a_deg)
	return Vector3(RC.x + r * cos(a), y, RC.z - r * sin(a))


## Annular band r_in..r_out, angles a0..a1, heights y0..y1, built from box segments of
## at most `step` degrees. solid = static collider (parented to `parent`), else mesh only.
func _arc(parent: Node, r_in: float, r_out: float, a0: float, a1: float, y0: float, y1: float,
		mat: Material, step: float, solid: bool) -> void:
	var count := maxi(1, ceili(absf(a1 - a0) / step - 0.001))
	var d := (a1 - a0) / float(count)
	for i in range(count):
		var s0 := a0 + d * float(i)
		var am := s0 + d * 0.5
		var tang := 2.0 * r_out * tan(deg_to_rad(absf(d) * 0.5)) + 0.04
		var center := _polar(am, (r_in + r_out) * 0.5, (y0 + y1) * 0.5)
		var sz := Vector3(r_out - r_in, y1 - y0, tang)
		var n: Node3D
		if solid:
			n = _box(parent, center, sz, mat)
		else:
			n = _deco_box(center, sz, mat)
		n.rotation.y = deg_to_rad(am)


## Radial slab (bridge) along angle a from radius r0 to r1.
func _radial_box(parent: Node, a: float, r0: float, r1: float, y0: float, y1: float, width: float,
		mat: Material) -> void:
	var b := _box(parent, _polar(a, (r0 + r1) * 0.5, (y0 + y1) * 0.5), Vector3(r1 - r0, y1 - y0, width), mat)
	b.rotation.y = deg_to_rad(a)


func _radial_deco(a: float, r0: float, r1: float, y0: float, y1: float, width: float, mat: Material,
		offset: Vector3) -> void:
	var m := _deco_box(_polar(a, (r0 + r1) * 0.5, (y0 + y1) * 0.5) + offset, Vector3(r1 - r0, y1 - y0, width), mat)
	m.rotation.y = deg_to_rad(a)


## Walkable ramp whose top surface runs from `bottom` to `top`.
func _ramp(parent: Node, top: Vector3, bottom: Vector3, width: float, mat: Material) -> StaticBody3D:
	var thick := 0.3
	var dir := top - bottom
	var b := Basis.looking_at(dir.normalized(), Vector3.UP)
	var mid := (top + bottom) * 0.5 - b.y * thick * 0.5
	var body := _box(parent, mid, Vector3(width, thick, dir.length() + 0.6), mat)
	body.basis = b
	var stripe := _deco_box(mid + b.y * (thick * 0.5 + 0.01), Vector3(0.12, 0.02, dir.length()), _m_hazard)
	stripe.basis = b
	return body


## Vertical cylinder (pillar / platform). solid adds a static collider under `parent`.
func _vcyl(parent: Node, center: Vector3, radius: float, height: float, mat: Material, solid: bool) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 40
	mi.mesh = cm
	mi.material_override = mat
	if not solid:
		add_child(mi)
		mi.position = center
		return
	var body := StaticBody3D.new()
	body.collision_layer = GameConst.LAYER_WORLD
	body.collision_mask = 0
	parent.add_child(body)
	body.position = center
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = radius
	cs.height = height
	shape.shape = cs
	body.add_child(shape)
	body.add_child(mi)


## Henchman entrance dressing on a wall face: a dark recess (door, or window when
## sill > 0) in a raw concrete frame, a step / sill they spill over, grime and a
## warning lamp. base = bottom centre on the wall face; rot_y turns local +z to face out.
## Visual only: the walkable floor / deck in front is what the navmesh uses.
func _doorway(base: Vector3, rot_y: float, w: float, h: float, sill: float) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = base
	root.rotation.y = rot_y
	var parts: Array[Array] = [
		[Vector3(0, h * 0.5, 0.04), Vector3(w, h, 0.08), _m_dark],
		[Vector3(0, h + 0.2, 0.16), Vector3(w + 0.7, 0.4, 0.32), _m_concrete],
		[Vector3(-(w * 0.5 + 0.17), h * 0.5, 0.16), Vector3(0.34, h + 0.05, 0.32), _m_concrete],
		[Vector3(w * 0.5 + 0.17, h * 0.5, 0.16), Vector3(0.34, h + 0.05, 0.32), _m_concrete],
		[Vector3(0, h + 0.62, 0.12), Vector3(0.22, 0.14, 0.14), _m_red],
	]
	if sill > 0.0:
		parts.append([Vector3(0, -0.08, 0.3), Vector3(w + 0.5, 0.16, 0.6), _m_concrete])
		parts.append([Vector3(0, -sill * 0.5, 0.06), Vector3(w + 0.7, sill, 0.12), _m_grime])
	else:
		parts.append([Vector3(0, 0.09, 0.4), Vector3(w + 0.3, 0.18, 0.5), _m_concrete])
		parts.append([Vector3(0, 0.02, 1.0), Vector3(w + 0.4, 0.02, 0.9), _m_grime])
	for part: Array in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = part[1]
		mi.mesh = bm
		mi.material_override = part[2]
		root.add_child(mi)
		mi.position = part[0]
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.35, 0.15)
	l.light_energy = 0.5
	l.omni_range = 3.0
	root.add_child(l)
	l.position = Vector3(0, h + 0.5, 0.5)
