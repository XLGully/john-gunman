extends LevelBuilder
## LEVEL B: THE PLAZA. Built in code, runs along -Z like the original.
##   1. SERVICE LINE ZERO  z +2.5..-58.5  tiled subway service tunnel (8 m wide, 28 m
##                         sightline) that splits in a Y round a tiled divider into two
##                         8.5 m routes with jut-wall chokepoints, rejoining under two
##                         back balconies (y 3.5, ramps down). Exit door z -58.5.
##   2. CRYO STORE B       z -58.5..-111.5, 36 m wide, 14 m high. Two rows of storage
##                         tanks, a catwalk ring at y 5 (side catwalks, back catwalk,
##                         cross bridge) with four stair ramps down. Exit door z -111.5.
##   3. THE PLAZA          corridor z -111.5..-123.5, cavern z -123.5..-200, 70 m wide,
##                         30 m high. Three buildings at the back (left, domed centre,
##                         right), a 7 m high bridge spanning their fronts, two grand
##                         staircases flanking the plaza up to the bridge landings, wall
##                         gantries at y 13 ramping down to the landings, a monorail and a
##                         crater light as backdrop. Exit: the centre building's door.
## All raised floors reach the ground through navmesh ramps (<= 27 deg); steps are
## decoration only (agent_max_climb is 0.25 m). Explosive barrels at every chokepoint.

const S1_NAME := "SERVICE LINE ZERO"
const S2_NAME := "CRYO STORE B"
const S3_NAME := "THE PLAZA"

var _m_tile: StandardMaterial3D
var _m_tile_band: StandardMaterial3D
var _m_rock: StandardMaterial3D
var _m_rock_floor: StandardMaterial3D
var _m_steel: StandardMaterial3D
var _m_concrete: StandardMaterial3D
var _m_warm: StandardMaterial3D
var _m_window: StandardMaterial3D
var _m_magma: StandardMaterial3D
var _m_white: StandardMaterial3D
var _m_grime: StandardMaterial3D
var _m_void: StandardMaterial3D

const WARM := Color(1.0, 0.72, 0.42)


func build() -> void:
	_make_materials()
	_make_plaza_materials()
	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavRegion"
	add_child(nav_region)
	player_spawn = Vector3(0, 0.1, -2.0)
	dummy_spawn = Vector3(1.5, 0.0, -2.0)
	intro_text = "Service Line Zero. Take either branch. Hold the trigger. Be cool."
	nav_bake_aabb = AABB(Vector3(-37, -1.5, -202), Vector3(74, 17, 206))
	_build_service_line()
	_build_cryo_store()
	_build_plaza()
	_bake_navmesh()


# =========================================================== section 1
func _build_service_line() -> void:
	var geo := nav_region
	# --- entry tunnel: 8 m wide, 5 m high, z +2.5..-26
	_box(geo, Vector3(0, -0.5, -11.75), Vector3(8, 1, 28.5), _m_floor)
	_box(geo, Vector3(0, 5.5, -11.75), Vector3(10, 1, 28.5), _m_ceiling)
	_box(geo, Vector3(-4.5, 2.5, -11.75), Vector3(1, 5, 28.5), _m_tile)
	_box(geo, Vector3(4.5, 2.5, -11.75), Vector3(1, 5, 28.5), _m_tile)
	_box(geo, Vector3(0, 2.5, 2.5), Vector3(10, 5, 1), _m_tile)
	for x: float in [-3.97, 3.97]:
		_deco_box(Vector3(x, 1.2, -11.75), Vector3(0.06, 0.35, 28.5), _m_tile_band)
		_deco_box(Vector3(x, 3.6, -11.75), Vector3(0.06, 0.12, 28.5), _m_tile_band)
	for z: float in [-4.0, -11.0, -18.0, -24.0]:
		_ceiling_light(Vector3(0, 4.9, z), 11.0, 1.1)
	_deco_cylinder(Vector3(-3.5, 4.4, -11.75), 0.2, 28.5, _m_steel, Vector3(PI * 0.5, 0, 0))
	_deco_cylinder(Vector3(-3.0, 4.5, -11.75), 0.12, 28.5, _m_blue, Vector3(PI * 0.5, 0, 0))
	_deco_box(Vector3(3.6, 4.3, -11.75), Vector3(0.5, 0.12, 28.5), _m_steel)
	_sign(Vector3(-3.95, 2.4, -5), "LINE 0  -  CERN INTERNAL\nSERVICE STAFF ONLY", PI * 0.5, 40)
	_sign(Vector3(3.95, 2.4, -16), "MIND THE GAP\n(AND THE HENCHMEN)", -PI * 0.5, 36)
	# don't-look barrel cluster (autopilot uses it too)
	for p: Vector3 in [Vector3(-3.2, 0, -20), Vector3(-3.2, 0, -21.2), Vector3(-2.4, 0, -20.6)]:
		_barrel(p)

	# --- Y split hall: 20 m wide, 8 m high, z -26..-58.5
	_box(geo, Vector3(0, -0.5, -42.25), Vector3(20, 1, 32.5), _m_floor)
	_box(geo, Vector3(0, 8.5, -42.25), Vector3(22, 1, 32.5), _m_ceiling)
	_box(geo, Vector3(-10.5, 4, -42.25), Vector3(1, 8, 32.5), _m_tile)
	_box(geo, Vector3(10.5, 4, -42.25), Vector3(1, 8, 32.5), _m_tile)
	_box(geo, Vector3(-7, 4, -26), Vector3(6, 8, 1), _m_tile)
	_box(geo, Vector3(7, 4, -26), Vector3(6, 8, 1), _m_tile)
	_box(geo, Vector3(0, 6.5, -26), Vector3(8, 3, 1), _m_tile)
	for x: float in [-9.97, 9.97]:
		_deco_box(Vector3(x, 1.2, -42.25), Vector3(0.06, 0.35, 32.5), _m_tile_band)
	# the divider (the Y): a waist-high tiled platform wall you can shoot over, with a
	# full-height signal cabin in the middle that truly splits the two routes
	_box(geo, Vector3(0, 0.5, -41), Vector3(3, 1, 16), _m_tile)
	_hazard_stripe(Vector3(0, 1.02, -41), Vector3(3, 0.04, 16))
	_box(geo, Vector3(0, 4, -41.5), Vector3(3, 8, 7), _m_tile)
	_deco_box(Vector3(-1.53, 1.6, -41.5), Vector3(0.06, 0.35, 7), _m_tile_band)
	_deco_box(Vector3(1.53, 1.6, -41.5), Vector3(0.06, 0.35, 7), _m_tile_band)
	_sign(Vector3(0, 3.2, -37.95), "<  PLATFORM 1      PLATFORM 2  >\nALL TRAINS TO [REDACTED]", 0.0, 36)
	# chokepoints: jut walls narrow each route to 4.5 m
	_box(geo, Vector3(-8, 1.5, -41), Vector3(4, 3, 0.8), _m_tile)
	_box(geo, Vector3(3.5, 1.5, -45), Vector3(4, 3, 0.8), _m_tile)
	_hazard_stripe(Vector3(-8, 3.02, -41), Vector3(4, 0.04, 0.8))
	_hazard_stripe(Vector3(3.5, 3.02, -45), Vector3(4, 0.04, 0.8))
	# disused track inlay down the left route (flat deco)
	_deco_box(Vector3(-5.8, 0.01, -42), Vector3(2.6, 0.02, 30), _m_dark)
	for x: float in [-6.5, -5.1]:
		_deco_box(Vector3(x, 0.03, -42), Vector3(0.1, 0.04, 30), _m_steel)
	# benches as low cover
	_box(geo, Vector3(7, 0.45, -34), Vector3(2.4, 0.9, 0.7), _m_crate)
	_box(geo, Vector3(-3.6, 0.45, -50), Vector3(2.4, 0.9, 0.7), _m_crate)
	# back balconies (gantries) at y 3.5 with ramps down the outer walls
	for sx: float in [-1.0, 1.0]:
		_box(geo, Vector3(7.5 * sx, 3.3, -55.5), Vector3(5, 0.4, 5), _m_steel)
		_ramp(geo, Vector3(9 * sx, 0, -44.5), Vector3(9 * sx, 3.5, -53), 2.0, _m_steel)
		_railing(Vector3(5.05 * sx, 3.5, -55.5), Vector3(0.08, 1.0, 5))
		_railing(Vector3(6.5 * sx, 3.5, -53.05), Vector3(3, 1.0, 0.08))
		_deco_box(Vector3(5.3 * sx, 1.55, -53.2), Vector3(0.3, 3.1, 0.3), _m_steel)
		_hazard_stripe(Vector3(7.5 * sx, 3.52, -53.15), Vector3(5, 0.03, 0.2))
		_work_light(Vector3(7.5 * sx, 6.5, -55.5), 12.0, 1.6)
	# spill openings: dark doorways henchmen pour out of (spawns sit on their sills)
	_opening(Vector3(-9.97, 0, -36), Vector2(1.8, 2.4), PI * 0.5, false)
	_opening(Vector3(9.97, 0, -38), Vector2(1.8, 2.4), -PI * 0.5, false)
	for sx: float in [-1.0, 1.0]:
		_opening(Vector3(7.5 * sx, 3.5, -57.97), Vector2(2.4, 2.6), 0.0, false)  # balcony doors
		_opening(Vector3(5.6 * sx, 0, -57.97), Vector2(1.8, 2.4), 0.0, false)  # under-balcony doors
	for p: Vector3 in [Vector3(-5, 7.9, -30), Vector3(5, 7.9, -30), Vector3(-6, 7.9, -40),
			Vector3(6, 7.9, -40), Vector3(-6, 7.9, -48), Vector3(6, 7.9, -48), Vector3(0, 7.9, -55)]:
		_ceiling_light(p, 13.0, 1.2)
	_light(Vector3(0, 2.0, -57.5), Color(1.0, 0.2, 0.1), 1.2, 8.0)
	# explosives at the route mouths, the chokepoints and on the balconies
	for p: Vector3 in [Vector3(-2.3, 0, -31), Vector3(2.3, 0, -31), Vector3(-9.3, 0, -40),
			Vector3(2.6, 0, -44.1),
			Vector3(-9.4, 3.5, -57.4), Vector3(9.4, 3.5, -57.4)]:
		_barrel(p)

	# --- shared wall between section 1 and 2 (x -18..18), door 6 m wide
	_box(geo, Vector3(-10.5, 7, -58.5), Vector3(15, 14, 1), _m_concrete)
	_box(geo, Vector3(10.5, 7, -58.5), Vector3(15, 14, 1), _m_concrete)
	_box(geo, Vector3(0, 9.5, -58.5), Vector3(6, 9, 1), _m_concrete)
	var door := _door(Vector3(0, 2.5, -58.5), Vector3(6, 5, 0.6), "CRYO STORE B\nTOP SECRET//NOFORN")
	sections.append({
		"name": S1_NAME,
		"pa_line": "PA: Unauthorised commuters on Service Line Zero. Security to all platforms.",
		"trigger": _trigger(Vector3(0, 2, -12), Vector3(8, 4, 2)),
		"spawns": PackedVector3Array([Vector3(-7.5, 3.6, -57.0), Vector3(7.5, 3.6, -57.0),
			Vector3(-5.6, 0.1, -57.0), Vector3(5.6, 0.1, -57.0), Vector3(-9.2, 0.1, -36),
			Vector3(9.2, 0.1, -38), Vector3(-7.0, 3.6, -56.6), Vector3(7.0, 3.6, -56.6)]),
		"exit_door": door,
		"checkpoint": Vector3(0, 0.1, -3),
		"waves": [{"henchmen": 18, "captains": 1}, {"henchmen": 22, "captains": 1},
			{"henchmen": 26, "captains": 2}],
	})


# =========================================================== section 2
func _build_cryo_store() -> void:
	var geo := nav_region
	_box(geo, Vector3(0, -0.5, -85), Vector3(36, 1, 53), _m_floor)
	_box(geo, Vector3(0, 14.5, -85), Vector3(38, 1, 53), _m_ceiling)
	_box(geo, Vector3(-18.5, 7, -85), Vector3(1, 14, 53), _m_concrete)
	_box(geo, Vector3(18.5, 7, -85), Vector3(1, 14, 53), _m_concrete)
	_box(geo, Vector3(-10.5, 7, -111.5), Vector3(15, 14, 1), _m_concrete)
	_box(geo, Vector3(10.5, 7, -111.5), Vector3(15, 14, 1), _m_concrete)
	_box(geo, Vector3(0, 9.2, -111.5), Vector3(6, 9.6, 1), _m_concrete)
	for x: float in [-17.97, 17.97]:
		_deco_box(Vector3(x, 0.6, -85), Vector3(0.06, 1.2, 53), _m_tile_band)
	# storage tanks: two rows each side, split by the cross bridge
	for sx: float in [-1.0, 1.0]:
		for z: float in [-72.0, -80.0, -94.0, -102.0]:
			_tank(geo, Vector3(10.5 * sx, 0, z), 2.2, 9.0)
		_deco_cylinder(Vector3(10.5 * sx, 8.0, -87), 0.3, 34, _m_steel, Vector3(PI * 0.5, 0, 0))
	_sign(Vector3(-8.25, 3.0, -72), "LIQUID HELIUM\nNOT FOR BALLOONS", PI * 0.5, 32)
	_sign(Vector3(8.25, 3.0, -94), "CRYO STORE B\nDO NOT TAP", -PI * 0.5, 32)
	# catwalk ring at y 5: side catwalks, back catwalk, cross bridge
	for sx: float in [-1.0, 1.0]:
		_box(geo, Vector3(16.5 * sx, 4.8, -91), Vector3(3, 0.4, 40), _m_steel)
		_railing(Vector3(15.05 * sx, 5.0, -91), Vector3(0.08, 1.0, 40))
		for z: float in [-76.0, -90.0, -104.0]:
			_box(geo, Vector3(15.3 * sx, 2.3, z), Vector3(0.4, 4.6, 0.4), _m_steel)
		# front stairs: side catwalk down to the entrance (towards the player)
		_ramp(geo, Vector3(16.5 * sx, 0, -60.8), Vector3(16.5 * sx, 5, -71), 3.0, _m_steel)
		# back stairs: back catwalk down into the centre aisle
		_ramp(geo, Vector3(5.5 * sx, 0, -97), Vector3(5.5 * sx, 5, -108), 3.0, _m_steel)
		_work_light(Vector3(16.5 * sx, 9, -72), 14.0, 1.5)
		_work_light(Vector3(16.5 * sx, 9, -100), 14.0, 1.5)
	_box(geo, Vector3(0, 4.8, -109.5), Vector3(36, 0.4, 3), _m_steel)
	_railing(Vector3(0, 5.0, -108.05), Vector3(4, 1.0, 0.08))
	_box(geo, Vector3(0, 4.8, -86.5), Vector3(30, 0.4, 3), _m_steel)
	_railing(Vector3(0, 5.0, -85.05), Vector3(30, 1.0, 0.08))
	_hazard_stripe(Vector3(0, 5.02, -85.15), Vector3(30, 0.03, 0.2))
	for x: float in [-4.0, 4.0]:
		_box(geo, Vector3(x, 2.3, -86.5), Vector3(0.4, 4.6, 0.4), _m_steel)
	for p: Vector3 in [Vector3(-6, 13.6, -66), Vector3(6, 13.6, -66), Vector3(0, 13.6, -78),
			Vector3(0, 13.6, -95), Vector3(0, 13.6, -106)]:
		_ceiling_light(p, 20.0, 1.3)
	_light(Vector3(0, 1.5, -87), Color(0.3, 0.6, 1.0), 1.5, 16.0)
	for x: float in [-14.0, 14.0]:
		_opening(Vector3(x, 0, -110.97), Vector2(2.0, 2.6), 0.0, false)  # ground doors
	for x: float in [-12.0, 0.0, 12.0]:
		_opening(Vector3(x, 5.0, -110.97), Vector2(2.2, 2.6), 0.0, false)  # catwalk doors
	_opening(Vector3(-17.97, 5.0, -98), Vector2(2.0, 2.6), PI * 0.5, false)
	_opening(Vector3(17.97, 5.0, -92), Vector2(2.0, 2.6), -PI * 0.5, false)
	for x: float in [-6.0, 6.0]:
		_opening(Vector3(x, 8.5, -110.97), Vector2(3.0, 1.6), 0.0, true)  # empty window holes
	_grime(Vector3(-17.97, 0, -85), PI * 0.5, 50.0, 14.0)
	_grime(Vector3(17.97, 0, -85), -PI * 0.5, 50.0, 14.0)
	var pickup := Pickup.new()
	pickup.kind = Pickup.KIND_GRENADE_LAUNCHER
	add_child(pickup)
	pickup.position = Vector3(-11, 0, -64)  # inside the trigger (autopilot relies on it)
	for p: Vector3 in [Vector3(-14.6, 0, -59.6), Vector3(14.6, 0, -59.6), Vector3(-0.8, 5.0, -87.6),
			Vector3(0.6, 5.0, -87.6), Vector3(-8, 0, -95.8), Vector3(8, 0, -95.8),
			Vector3(2.5, 0, -80), Vector3(-2.5, 0, -91), Vector3(-9.5, 5.0, -110.4)]:
		_barrel(p)
	var door := _door(Vector3(0, 2.2, -111.5), Vector3(6, 4.4, 0.6), "TS//SI-GAMMA//PLAZA ACCESS")
	sections.append({
		"name": S2_NAME,
		"pa_line": "PA: Cryo Store B is a no-firearms area. That includes machine guns.",
		"trigger": _trigger(Vector3(0, 2, -63), Vector3(34, 4, 4)),
		"spawns": PackedVector3Array([Vector3(-12, 5.1, -110.2), Vector3(12, 5.1, -110.2),
			Vector3(0, 5.1, -110.2), Vector3(-17.0, 5.1, -98), Vector3(17.0, 5.1, -92),
			Vector3(-8, 5.1, -86.5), Vector3(8, 5.1, -86.5), Vector3(-14, 0.1, -110.2),
			Vector3(14, 0.1, -110.2)]),
		"exit_door": door,
		"checkpoint": Vector3(0, 0.1, -61),
		"waves": [{"henchmen": 24, "captains": 1}, {"henchmen": 28, "captains": 2},
			{"henchmen": 32, "captains": 2}],
	})


# =========================================================== section 3
func _build_plaza() -> void:
	var geo := nav_region
	# --- connecting corridor
	_box(geo, Vector3(0, -0.5, -117.5), Vector3(8, 1, 12), _m_floor)
	_box(geo, Vector3(0, 5.5, -117.5), Vector3(10, 1, 12), _m_ceiling)
	_box(geo, Vector3(-4.5, 2.5, -117.5), Vector3(1, 5, 12), _m_concrete)
	_box(geo, Vector3(4.5, 2.5, -117.5), Vector3(1, 5, 12), _m_concrete)
	_ceiling_light(Vector3(0, 4.9, -117.5), 10.0, 1.1)
	_sign(Vector3(-3.95, 2.6, -115), "SPECIAL ACCESS REQUIRED\nVISITORS WILL BE REDACTED", PI * 0.5, 36)

	# --- cavern shell: 70 x 76.5 m, 30 m high, dark rock
	_box(geo, Vector3(0, -0.5, -161.75), Vector3(70, 1, 76.5), _m_rock_floor)
	_box(geo, Vector3(0, 30.5, -161.75), Vector3(72, 1, 78), _m_rock)
	_box(geo, Vector3(-35.5, 15, -161.75), Vector3(1, 30, 78), _m_rock)
	_box(geo, Vector3(35.5, 15, -161.75), Vector3(1, 30, 78), _m_rock)
	_box(geo, Vector3(0, 15, -200.5), Vector3(72, 30, 1), _m_rock)
	_box(geo, Vector3(-19.5, 15, -124), Vector3(31, 30, 1), _m_rock)
	_box(geo, Vector3(19.5, 15, -124), Vector3(31, 30, 1), _m_rock)
	_box(geo, Vector3(0, 17.5, -124), Vector3(8, 25, 1), _m_rock)
	# rough rock buttresses so the walls do not read as flat boxes (deco only)
	for i in range(8):
		var z := -130.0 - i * 9.0
		var h := 18.0 + float(i % 3) * 4.0
		_deco_box(Vector3(-34.6, h * 0.5 + 14.0, z), Vector3(1.6, h, 5.5), _m_rock)
		_deco_box(Vector3(34.6, h * 0.5 + 14.0, z - 4.0), Vector3(1.6, h, 5.5), _m_rock)

	# --- the three buildings at the back (fronts at z -178)
	for sx: float in [-1.0, 1.0]:
		_box(geo, Vector3(21 * sx, 8, -189), Vector3(18, 16, 22), _m_concrete)
		_deco_box(Vector3(21 * sx, 14.6, -177.95), Vector3(14, 0.5, 0.08), _m_window)
		# raw-concrete facade riddled with openings that spill henchmen onto the bridge
		_opening(Vector3(21 * sx, 0, -177.97), Vector2(3.0, 3.2), 0.0, false)  # ground door
		_opening(Vector3(15 * sx, 7, -177.97), Vector2(2.2, 2.8), 0.0, false)  # bridge doors
		_opening(Vector3(21 * sx, 7, -177.97), Vector2(2.2, 2.8), 0.0, false)
		for wx: float in [14.0, 18.5, 23.5, 28.0]:
			_opening(Vector3(wx * sx, 11.2, -177.97), Vector2(2.4, 1.5), 0.0, true)  # window holes
		_opening(Vector3(30 * sx, 7, -177.97), Vector2(2.2, 2.8), 0.0, false)  # landing door (rock)
		_grime(Vector3(21 * sx, 0, -177.96), 0.0, 18.0, 16.0)
		# gantry doorways cut into the cavern wall
		for gz: float in [-131.0, -144.0]:
			_opening(Vector3(34.97 * sx, 13, gz - (2.0 if sx > 0 else 0.0)), Vector2(2.2, 2.6), -PI * 0.5 * sx, false)
		_hazard_stripe(Vector3(21 * sx, 16.05, -178.1), Vector3(18, 0.1, 0.3))
		# rock fill between buildings and round the landings (no hidden pockets)
		_box(geo, Vector3(10.5 * sx, 8, -189), Vector3(3, 16, 22), _m_rock)
		_box(geo, Vector3(32.5 * sx, 8, -189), Vector3(5, 16, 22), _m_rock)
	# the centre building is hollow at the bottom: the augment vault behind the final door
	for sx: float in [-1.0, 1.0]:
		_box(geo, Vector3(6.75 * sx, 5.5, -189), Vector3(4.5, 11, 22), _m_concrete)
	_box(geo, Vector3(0, 8.75, -189), Vector3(9, 4.5, 22), _m_concrete)
	_box(geo, Vector3(0, 3.25, -194.25), Vector3(9, 6.5, 11.5), _m_concrete)
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 8.5
	sm.height = 17.0
	dome.mesh = sm
	dome.material_override = _m_steel
	add_child(dome)
	dome.position = Vector3(0, 11, -189)
	_deco_box(Vector3(0, 10.2, -177.95), Vector3(16, 0.5, 0.1), _m_window)
	_sign(Vector3(0, 9.0, -177.9), "OPERATIONS", 0.0, 72)
	_light(Vector3(0, 20, -181), Color(1.0, 0.3, 0.2), 2.0, 14.0)

	# --- the bridge: y 7, x -24..24, in front of the buildings
	_box(geo, Vector3(0, 6.8, -174.5), Vector3(48, 0.4, 7), _m_steel)
	_railing(Vector3(0, 7.0, -171.05), Vector3(48, 1.0, 0.08))
	_hazard_stripe(Vector3(0, 7.02, -171.2), Vector3(48, 0.03, 0.25))
	_deco_box(Vector3(0, 6.3, -171.0), Vector3(48, 0.6, 0.12), _m_hazard)
	for x: float in [-17.0, -8.0, 8.0, 17.0]:
		_box(geo, Vector3(x, 3.3, -174.5), Vector3(0.9, 6.6, 0.9), _m_steel)
	for x: float in [-12.0, 0.0, 12.0]:
		_work_light(Vector3(x, 5.6, -174.5), 11.0, 1.3)  # under-bridge glow
	# --- landings (y 7) and the flanking grand staircases
	for sx: float in [-1.0, 1.0]:
		_box(geo, Vector3(29.5 * sx, 3.5, -170.5), Vector3(11, 7, 15), _m_concrete)
		_hazard_stripe(Vector3(29.5 * sx, 7.02, -163.15), Vector3(11, 0.03, 0.25))
		# grand staircase: 6 m wide, 20 m run, plaza floor to the landing
		_ramp(geo, Vector3(27 * sx, 0, -143), Vector3(27 * sx, 7, -163), 6.0, _m_concrete)
		_deco_box(Vector3(23.95 * sx, 4.5, -153), Vector3(0.12, 0.1, 21.3), _m_hazard).rotation.x = atan2(7.0, 20.0)
		# high wall gantry at y 13 and its ramp down to the landing
		_box(geo, Vector3(33.5 * sx, 12.8, -138), Vector3(3, 0.4, 22), _m_steel)
		_railing(Vector3(32.05 * sx, 13.0, -138), Vector3(0.08, 1.0, 22))
		_ramp(geo, Vector3(33.5 * sx, 7, -165), Vector3(33.5 * sx, 13, -149), 3.0, _m_steel)
		for z: float in [-129.0, -138.0, -147.0]:
			_deco_box(Vector3(32.3 * sx, 6.4, z), Vector3(0.3, 12.8, 0.3), _m_steel)
		_work_light(Vector3(33.5 * sx, 16.5, -131), 14.0, 1.6)
		_work_light(Vector3(33.5 * sx, 16.5, -146), 14.0, 1.6)
		_work_light(Vector3(29.5 * sx, 10.5, -170), 14.0, 1.8)
		_work_light(Vector3(27 * sx, 4.0, -141), 10.0, 1.2)
		_sign(Vector3(33.7 * sx, 15.0, -138), "GANTRY %s - HARD HATS OPTIONAL" % ("WEST" if sx < 0 else "EAST"), PI * 0.5 * -sx, 40)

	# --- plaza floor: central plinth with a villain globe, crates as cover
	_tank(geo, Vector3(0, 0, -150), 3.0, 1.4)
	var globe := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 1.8
	gm.height = 3.6
	globe.mesh = gm
	globe.material_override = _m_blue
	add_child(globe)
	globe.position = Vector3(0, 3.2, -150)
	_light(Vector3(0, 3.2, -150), Color(0.3, 0.5, 1.0), 1.5, 9.0)
	for c: Array in [[Vector3(-12, 0.6, -137), Vector3(2.5, 1.2, 1.2)], [Vector3(11, 0.6, -139), Vector3(2, 1.2, 1.2)],
			[Vector3(-7, 0.6, -160), Vector3(2.5, 1.2, 1.2)], [Vector3(8, 0.6, -162), Vector3(2.5, 1.2, 1.2)],
			[Vector3(-18, 0.6, -152), Vector3(1.2, 1.2, 2.5)], [Vector3(18, 0.6, -150), Vector3(1.2, 1.2, 2.5)]]:
		_box(geo, c[0], c[1], _m_crate)
	# plaza ground markings
	_deco_box(Vector3(0, 0.01, -150), Vector3(14, 0.02, 0.25), _m_hazard)
	_deco_box(Vector3(0, 0.01, -150), Vector3(0.25, 0.02, 14), _m_hazard)
	for p: Vector3 in [Vector3(-14, 6.5, -132), Vector3(14, 6.5, -132), Vector3(-10, 6.5, -158),
			Vector3(10, 6.5, -158), Vector3(0, 6.5, -140)]:
		_lamp_post(p)

	# --- backdrop: crater opening with a warm glow, and a monorail across the cavern
	var crater := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 9.0
	cm.bottom_radius = 9.0
	cm.height = 0.2
	crater.mesh = cm
	crater.material_override = _m_magma
	add_child(crater)
	crater.position = Vector3(-6, 29.9, -150)
	_light(Vector3(-6, 24, -150), Color(1.0, 0.55, 0.25), 2.5, 34.0)
	_deco_box(Vector3(0, 21, -158), Vector3(70, 0.8, 1.0), _m_steel)
	for x: float in [-20.0, 0.0, 20.0]:
		_deco_box(Vector3(x, 25.8, -158), Vector3(0.4, 9.2, 0.4), _m_steel)
	_deco_box(Vector3(12, 19.6, -158), Vector3(9, 2.2, 2.6), _m_white)
	_deco_box(Vector3(12, 19.7, -156.65), Vector3(7, 0.7, 0.05), _m_window)
	_deco_box(Vector3(12, 18.4, -158), Vector3(9, 0.15, 2.7), _m_hazard)
	_sign(Vector3(12, 20.5, -156.6), "MONORAIL 2  -  STAFF CANTEEN", 0.0, 40)

	# --- explosives: stair feet, stair tops, bridge, gantries, plinth
	for p: Vector3 in [Vector3(-31, 0, -142), Vector3(-23, 0, -142), Vector3(23, 0, -142),
			Vector3(31, 0, -142), Vector3(-25, 7, -164.5), Vector3(25, 7, -164.5),
			Vector3(-10, 7, -172), Vector3(10, 7, -172), Vector3(-33.5, 13, -133),
			Vector3(33.5, 13, -135), Vector3(3.6, 0, -146), Vector3(-3.6, 0, -154)]:
		_barrel(p)

	# --- the exit: centre building door, opens on run complete
	final_door = Node3D.new()
	add_child(final_door)
	final_door.position = Vector3(0, 3, -177.6)
	var slab := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(8, 6, 0.6)
	slab.mesh = bm
	slab.material_override = _m_door
	final_door.add_child(slab)
	for y: float in [1.5, 0.5, -0.5]:
		var bar := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(5, 0.5, 0.05)
		bar.mesh = bb
		bar.material_override = _m_dark
		bar.position = Vector3(0, y, 0.33)
		final_door.add_child(bar)
	var door_sign := _sign(Vector3(0, 5.2, -177.25), "[ REDACTED ]", 0.0, 56)
	door_sign.reparent(final_door)
	reveal_label = Label3D.new()
	reveal_label.text = "PROJECT [REDACTED]: DEEP STATE TOP SECRET\n(you are not cleared to read this)"
	reveal_label.font_size = 48
	reveal_label.pixel_size = 0.008
	reveal_label.outline_size = 10
	reveal_label.modulate = Color(0.4, 1.0, 0.45)
	reveal_label.visible = false
	add_child(reveal_label)
	_vault(Vector3(0, 0, -178), Vector3(8, 6, 10), Vector3(8, 6, 0.6), false)
	sections.append({
		"name": S3_NAME,
		"pa_line": "PA: Welcome to the plaza. Every window is a henchman. Every henchman is a window... of opportunity.",
		"trigger": _trigger(Vector3(0, 2, -128), Vector3(68, 4, 3)),
		"spawns": PackedVector3Array([Vector3(-34.0, 13.1, -131), Vector3(34.0, 13.1, -133),
			Vector3(-15, 7.1, -177.0), Vector3(15, 7.1, -177.0), Vector3(-30, 7.1, -177.0),
			Vector3(30, 7.1, -177.0), Vector3(-34.0, 13.1, -144), Vector3(34.0, 13.1, -146),
			Vector3(-21, 7.1, -177.0), Vector3(21, 7.1, -177.0), Vector3(-21, 0.1, -177.0),
			Vector3(21, 0.1, -177.0)]),
		"exit_door": null,
		"checkpoint": Vector3(0, 0.1, -117),
		"waves": [{"henchmen": 28, "captains": 2}, {"henchmen": 34, "captains": 2},
			{"henchmen": 40, "captains": 3}],
	})


# =========================================================== doors / reveal
## Doors sink into the floor (no clipping through catwalks above them).
func open_door(door: Node3D) -> void:
	if door == null or not is_instance_valid(door):
		return
	var body := door as StaticBody3D
	if body != null:
		body.collision_layer = 0
	var tw := create_tween()
	tw.tween_property(door, "position:y", door.position.y - 5.6, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func reveal() -> void:
	if final_door != null:
		var tw := create_tween()
		tw.tween_property(final_door, "position:y", final_door.position.y - 6.5, 3.0).set_trans(Tween.TRANS_SINE)
	if reveal_label != null:
		reveal_label.visible = true
	_light(Vector3(0, 3, -180), Color(1.0, 0.8, 0.45), 2.0, 14.0)


# =========================================================== plaza helpers
func _make_plaza_materials() -> void:
	_m_tile = _mat(Color(0.78, 0.79, 0.74))
	_m_tile.roughness = 0.35
	_m_tile_band = _mat(Color(0.12, 0.35, 0.3))
	_m_rock = _mat(Color(0.2, 0.17, 0.15))
	_m_rock.roughness = 1.0
	_m_rock_floor = _mat(Color(0.26, 0.23, 0.2))
	_m_steel = _mat(Color(0.4, 0.42, 0.44))
	_m_steel.metallic = 0.7
	_m_steel.roughness = 0.5
	_m_concrete = _mat(Color(0.47, 0.45, 0.41))  # raw, grimy concrete
	_m_concrete.roughness = 1.0
	_m_grime = _mat(Color(0.12, 0.11, 0.09, 0.55))
	_m_grime.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_m_void = _mat(Color(0.01, 0.01, 0.012))
	_m_void.roughness = 1.0
	_m_white = _mat(Color(0.85, 0.85, 0.82))
	_m_warm = _emissive(WARM, 2.5)
	_m_window = _emissive(Color(0.55, 0.85, 1.0), 1.6)
	_m_magma = _emissive(Color(1.0, 0.5, 0.18), 3.0)


func _emissive(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


## Walkable ramp (navmesh slope) from `bottom` to `top` (centre line of the top surface),
## with decorative step treads on top. Keep slopes under ~30 degrees.
func _ramp(parent: Node, bottom: Vector3, top: Vector3, width: float, mat: Material) -> void:
	const THICK := 0.4
	var run := top - bottom
	var fwd := run.normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	var up := side.cross(fwd).normalized()
	var length := run.length() + 0.3
	var body := StaticBody3D.new()
	body.collision_layer = GameConst.LAYER_WORLD
	body.collision_mask = 0
	parent.add_child(body)
	body.transform = Transform3D(Basis(side, up, -fwd), (bottom + top) * 0.5 - up * (THICK * 0.5))
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, THICK, length)
	shape.shape = bs
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bs.size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	# step treads: horizontal slabs whose front edges sit on the slope (visual only)
	var flat := Vector3(run.x, 0, run.z)
	var steps := maxi(2, int(run.y / 0.3))
	var tread := flat.length() / float(steps)
	var flat_dir := flat.normalized()
	for i in range(steps):
		var t := (float(i) + 0.5) / float(steps)
		var p := bottom + run * t
		var step := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(width, 0.12, tread)
		step.mesh = sbm
		step.material_override = _m_hazard if i % 4 == 0 else mat
		add_child(step)
		step.transform = Transform3D(Basis(side, Vector3.UP, -flat_dir), p + Vector3.UP * 0.02)


## Vertical cylinder with collision (storage tank, plinth).
func _tank(parent: Node, base: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = GameConst.LAYER_WORLD
	body.collision_mask = 0
	parent.add_child(body)
	body.position = base + Vector3.UP * height * 0.5
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = radius
	cs.height = height
	shape.shape = cs
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	mi.mesh = cm
	mi.material_override = _m_steel
	body.add_child(mi)
	if height > 3.0:
		_deco_cylinder(base + Vector3.UP * (height * 0.3), radius + 0.03, 0.3, _m_hazard, Vector3.ZERO)
		_deco_cylinder(base + Vector3.UP * (height + 0.2), radius * 0.4, 0.4, _m_dark, Vector3.ZERO)


## Rail along an edge; `base` is the walkway surface point under its centre (deco).
func _railing(base: Vector3, sz: Vector3) -> MeshInstance3D:
	var top := _deco_box(base + Vector3.UP * sz.y, Vector3(maxf(sz.x, 0.08), 0.08, maxf(sz.z, 0.08)), _m_hazard)
	_deco_box(base + Vector3.UP * sz.y * 0.5, Vector3(maxf(sz.x, 0.04), 0.04, maxf(sz.z, 0.04)), _m_steel)
	return top


func _work_light(pos: Vector3, light_range: float, energy: float) -> void:
	_deco_box(pos + Vector3.UP * 0.2, Vector3(0.6, 0.3, 0.4), _m_warm)
	_light(pos, WARM, energy, light_range)


func _lamp_post(top: Vector3) -> void:
	_deco_box(Vector3(top.x, top.y * 0.5, top.z), Vector3(0.25, top.y, 0.25), _m_steel)
	_work_light(top, 18.0, 1.6)


## A dark doorway or empty window hole in a wall, with a concrete frame and a step or
## sill henchmen spill over (all deco; the wall behind is solid). `base` sits on the wall
## face at the opening's floor level; `rot_y` turns its outward normal (+Z) into the room.
func _opening(base: Vector3, size: Vector2, rot_y: float, window: bool) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = base
	root.rotation.y = rot_y
	var y0 := 0.9 if window else 0.0
	var parts: Array[Array] = [
		[Vector3(0, y0 + size.y * 0.5, 0.03), Vector3(size.x, size.y, 0.06), _m_void],
		[Vector3(0, y0 + size.y + 0.15, 0.1), Vector3(size.x + 0.6, 0.3, 0.2), _m_concrete],
		[Vector3(-size.x * 0.5 - 0.15, y0 + size.y * 0.5, 0.1), Vector3(0.3, size.y + 0.3, 0.2), _m_concrete],
		[Vector3(size.x * 0.5 + 0.15, y0 + size.y * 0.5, 0.1), Vector3(0.3, size.y + 0.3, 0.2), _m_concrete],
	]
	if window:
		parts.append([Vector3(0, y0 - 0.1, 0.2), Vector3(size.x + 0.4, 0.2, 0.4), _m_concrete])  # sill
	else:
		parts.append([Vector3(0, 0.06, 0.35), Vector3(size.x + 0.2, 0.12, 0.7), _m_concrete])  # step
		parts.append([Vector3(0, 0.13, 0.62), Vector3(size.x + 0.2, 0.02, 0.12), _m_hazard])
	for part: Array in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = part[1]
		mi.mesh = bm
		mi.material_override = part[2]
		mi.position = part[0]
		root.add_child(mi)


## Water stains / soot streaks down a raw-concrete wall (deco).
func _grime(base: Vector3, rot_y: float, width: float, height: float) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = base
	root.rotation.y = rot_y
	var n := int(width / 3.0)
	for i in range(n):
		var x := -width * 0.5 + (float(i) + 0.5) * width / float(n) + sin(float(i) * 7.3) * 0.6
		var h := height * (0.35 + 0.3 * absf(sin(float(i) * 3.1)))
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.5 + 0.6 * absf(cos(float(i) * 1.7)), h, 0.02)
		mi.mesh = bm
		mi.material_override = _m_grime
		mi.position = Vector3(x, height - h * 0.5, 0.02)
		root.add_child(mi)
