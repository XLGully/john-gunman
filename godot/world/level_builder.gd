class_name LevelBuilder
extends Node3D
## Builds the whole grey-box run in code (no hand-made scenes). The run descends
## along -Z:
##   1. SERVICE TUNNEL   z +2..-60   8 m wide, 5 m high, 36 m sightline, S-bend chokepoint
##   2. BRIDGE ROOM      z -60..-112 30 m wide, 12 m high, 22 m pit spanned by a 3 m bridge,
##                       blue beam-pipe magnet, side gantries, rappel drops
##   3. CAVERN           corridor z -112..-124, cavern z -124..-172, 40 m wide, catwalks,
##                       redacted blast door (opens on run complete)
## Explosive barrels sit at every chokepoint. Level geometry is layout, not tuning.
##
## Static geometry is parented to a NavigationRegion3D and baked from static colliders
## (layer "world" only). Doors live on the "doors" layer, so the navmesh runs through
## doorways and stays valid after they open.

var nav_region: NavigationRegion3D
var sections: Array[Dictionary] = []
var player_spawn := Vector3(0, 0.1, -2.0)
var player_spawn_yaw := 0.0
var dummy_spawn := Vector3(1.5, 0.0, -2.0)
var final_door: Node3D
var reveal_label: Label3D
## The strongbox past the final door with the pick for the next level.
var augment_container: AugmentContainer
## Navmesh bake bounds. Subclass levels set this to cover their own footprint.
var nav_bake_aabb := AABB(Vector3(-22, -2, -175), Vector3(44, 16, 180))
## HUD line shown when the level starts.
var intro_text := "Walk down the tunnel. Hold the trigger. Be cool."

var _m_floor: StandardMaterial3D
var _m_wall: StandardMaterial3D
var _m_ceiling: StandardMaterial3D
var _m_trim: StandardMaterial3D
var _m_door: StandardMaterial3D
var _m_blue: StandardMaterial3D
var _m_dark: StandardMaterial3D
var _m_strip: StandardMaterial3D
var _m_crate: StandardMaterial3D
var _m_hazard: StandardMaterial3D


## Where player number `slot` (0-3) stands around a start or checkpoint, so four players
## never land inside each other. Slot 0 is the spot itself.
static func spread(at: Vector3, yaw: float, slot: int) -> Vector3:
	var o: Vector3 = [Vector3.ZERO, Vector3(-1.3, 0, 0), Vector3(0, 0, 1.3), Vector3(-1.3, 0, 1.3)][posmod(slot, 4)]
	return at + o.rotated(Vector3.UP, yaw)


func build() -> void:
	_make_materials()
	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavRegion"
	add_child(nav_region)
	var names := Tuning.get_array("sections")
	_build_tunnel(_section_name(names, 0))
	_build_bridge_room(_section_name(names, 1))
	_build_cavern(_section_name(names, 2))
	_bake_navmesh()


func _section_name(names: Array, i: int) -> String:
	if i < names.size() and names[i] is Dictionary:
		return str((names[i] as Dictionary).get("name", "SECTION %d" % (i + 1)))
	return "SECTION %d" % (i + 1)


# =========================================================== section 1
func _build_tunnel(title: String) -> void:
	var geo := nav_region
	_box(geo, Vector3(0, -0.5, -29), Vector3(8, 1, 62), _m_floor)
	_box(geo, Vector3(0, 5.5, -29), Vector3(10, 1, 62), _m_ceiling)
	_box(geo, Vector3(-4.5, 2.5, -29), Vector3(1, 5, 62), _m_wall)
	_box(geo, Vector3(4.5, 2.5, -29), Vector3(1, 5, 62), _m_wall)
	_box(geo, Vector3(0, 2.5, 2.5), Vector3(10, 5, 1), _m_wall)
	# S-bend chokepoint after a 36 m sightline
	_box(geo, Vector3(-1.5, 2.5, -36), Vector3(5, 5, 1), _m_wall)
	_box(geo, Vector3(1.5, 2.5, -42), Vector3(5, 5, 1), _m_wall)
	_hazard_stripe(Vector3(-1.5, 0.02, -35.4), Vector3(5, 0.02, 0.2))
	_hazard_stripe(Vector3(1.5, 0.02, -41.4), Vector3(5, 0.02, 0.2))
	# pipes and cable tray: CERN service-tunnel dressing
	_deco_cylinder(Vector3(-3.6, 4.3, -29), 0.25, 62, _m_trim, Vector3(PI * 0.5, 0, 0))
	_deco_cylinder(Vector3(-3.6, 3.7, -29), 0.15, 62, _m_blue, Vector3(PI * 0.5, 0, 0))
	_deco_box(Vector3(3.7, 4.2, -29), Vector3(0.5, 0.12, 62), _m_trim)
	for z: float in [-5.0, -15.0, -25.0, -32.0, -39.0, -47.0, -55.0]:
		_ceiling_light(Vector3(0, 4.9, z), 12.0, 1.3)
	# spawn dressing: maintenance doors and a ceiling vent
	_maint_door(Vector3(-3.97, 1.1, -48), PI * 0.5)
	_maint_door(Vector3(3.97, 1.1, -52), -PI * 0.5)
	_deco_box(Vector3(2.5, 4.97, -45), Vector3(1.2, 0.06, 1.2), _m_dark)
	_sign(Vector3(-3.95, 2.6, -4), "SERVICE TUNNEL 3\nSECRET//NOFORN", PI * 0.5, 40)
	_sign(Vector3(3.95, 2.6, -24), "AUTHORISED PERSONNEL ONLY", -PI * 0.5, 32)
	# explosives: a cluster near the start (chains, don't-look practice) and at the bend
	for p: Vector3 in [Vector3(-3.2, 0, -20), Vector3(-3.2, 0, -21.2), Vector3(-2.4, 0, -20.6),
			Vector3(2.6, 0, -34.8), Vector3(-2.6, 0, -43.2), Vector3(3.0, 0, -55)]:
		_barrel(p)
	var door := _door(Vector3(0, 2.5, -60), Vector3(8, 5, 0.6), "TOP SECRET//SCI//ORCON")
	sections.append({
		"name": title,
		"trigger": _trigger(Vector3(0, 2, -12), Vector3(8, 4, 2)),
		"spawns": PackedVector3Array([Vector3(-3.2, 0.1, -48), Vector3(3.2, 0.1, -52),
			Vector3(0, 0.1, -58), Vector3(2.5, 4.2, -45), Vector3(-2, 0.1, -57)]),
		"exit_door": door,
		"checkpoint": Vector3(0, 0.1, -3),
	})


# =========================================================== section 2
func _build_bridge_room(title: String) -> void:
	var geo := nav_region
	# front wall with the tunnel opening
	_box(geo, Vector3(-9.75, 6, -60.5), Vector3(11.5, 12, 1), _m_wall)
	_box(geo, Vector3(9.75, 6, -60.5), Vector3(11.5, 12, 1), _m_wall)
	_box(geo, Vector3(0, 8.5, -60.5), Vector3(8, 7, 1), _m_wall)
	# ledges, pit, bridge
	_box(geo, Vector3(0, -0.5, -67), Vector3(30, 1, 14), _m_floor)
	_box(geo, Vector3(0, -0.5, -104), Vector3(30, 1, 16), _m_floor)
	_box(geo, Vector3(0, -20.5, -73.5), Vector3(30, 39, 1), _m_wall)
	_box(geo, Vector3(0, -20.5, -96.5), Vector3(30, 39, 1), _m_wall)
	_box(geo, Vector3(0, -40.5, -85), Vector3(30, 1, 22), _m_dark)
	_box(geo, Vector3(0, -0.4, -85), Vector3(3, 0.8, 22), _m_trim)
	_hazard_stripe(Vector3(0, 0.02, -74.3), Vector3(3, 0.02, 0.3))
	_hazard_stripe(Vector3(0, 0.02, -95.7), Vector3(3, 0.02, 0.3))
	for z: float in [-80.0, -90.0]:
		for x: float in [-1.3, 1.3]:
			_deco_box(Vector3(x, -19.4, z), Vector3(0.4, 38, 0.4), _m_trim)
	_box(geo, Vector3(-15.5, -14, -86), Vector3(1, 52, 52), _m_wall)
	_box(geo, Vector3(15.5, -14, -86), Vector3(1, 52, 52), _m_wall)
	_box(geo, Vector3(0, 12.5, -86), Vector3(32, 1, 52), _m_ceiling)
	# back wall with the exit
	_box(geo, Vector3(-9.75, 6, -112.5), Vector3(11.5, 12, 1), _m_wall)
	_box(geo, Vector3(9.75, 6, -112.5), Vector3(11.5, 12, 1), _m_wall)
	_box(geo, Vector3(0, 8.5, -112.5), Vector3(8, 7, 1), _m_wall)
	# side gantries over the far ledge (enemies shoot from above)
	_box(geo, Vector3(-12.5, 3.75, -105), Vector3(5, 0.5, 14), _m_trim)
	_box(geo, Vector3(12.5, 3.75, -105), Vector3(5, 0.5, 14), _m_trim)
	for z: float in [-99.0, -111.0]:
		_box(geo, Vector3(-10.5, 1.75, z), Vector3(0.4, 3.5, 0.4), _m_trim)
		_box(geo, Vector3(10.5, 1.75, z), Vector3(0.4, 3.5, 0.4), _m_trim)
	# the beam pipe: blue magnet housing running the length of the room
	_cylinder_body(geo, Vector3(13, 1.4, -86), 1.2, 52, _m_blue)
	_sign(Vector3(13, 2.9, -66), "LHC SECTOR 7 - CRYOGENIC MAGNET\nDO NOT LICK", 0.0, 32)
	_light(Vector3(0, -15, -85), Color(0.3, 0.5, 1.0), 2.5, 30.0)
	for p: Vector3 in [Vector3(-8, 10, -66), Vector3(8, 10, -66), Vector3(0, 10, -85),
			Vector3(-8, 10, -104), Vector3(8, 10, -104)]:
		_ceiling_light(p, 20.0, 1.6)
	for p: Vector3 in [Vector3(2.4, 0, -72.8), Vector3(-2.4, 0, -72.8), Vector3(2.4, 0, -97.2),
			Vector3(-2.4, 0, -97.2), Vector3(-12, 4, -104), Vector3(12, 4, -106),
			Vector3(-9, 0, -70), Vector3(-9.9, 0, -70.6)]:
		_barrel(p)
	var pickup := Pickup.new()
	pickup.kind = Pickup.KIND_GRENADE_LAUNCHER
	add_child(pickup)
	pickup.position = Vector3(-11, 0, -64)
	_maint_door(Vector3(-8, 1.1, -111.95), 0.0)
	_maint_door(Vector3(8, 1.1, -111.95), 0.0)
	var door := _door(Vector3(0, 2.5, -112), Vector3(8, 5, 0.6), "TS//SI-GAMMA//HCS//BIGOT LIST ONLY")
	sections.append({
		"name": title,
		"trigger": _trigger(Vector3(0, 2, -64), Vector3(30, 4, 2)),
		"spawns": PackedVector3Array([Vector3(-8, 0.1, -110), Vector3(8, 0.1, -110), Vector3(0, 0.1, -109),
			Vector3(-12.5, 4.2, -104), Vector3(12.5, 4.2, -108), Vector3(-6, 10, -71), Vector3(6, 10, -71)]),
		"exit_door": door,
		"checkpoint": Vector3(0, 0.1, -63),
	})


# =========================================================== section 3
func _build_cavern(title: String) -> void:
	var geo := nav_region
	# connecting corridor
	_box(geo, Vector3(0, -0.5, -118), Vector3(8, 1, 12), _m_floor)
	_box(geo, Vector3(0, 5.5, -118), Vector3(10, 1, 12), _m_ceiling)
	_box(geo, Vector3(-4.5, 2.5, -118), Vector3(1, 5, 12), _m_wall)
	_box(geo, Vector3(4.5, 2.5, -118), Vector3(1, 5, 12), _m_wall)
	_ceiling_light(Vector3(0, 4.9, -118), 10.0, 1.2)
	_sign(Vector3(-3.95, 2.6, -116), "SPECIAL ACCESS REQUIRED\nUNACKNOWLEDGED SAP", PI * 0.5, 36)
	# cavern shell
	_box(geo, Vector3(-12.25, 8, -124.5), Vector3(16.5, 16, 1), _m_wall)
	_box(geo, Vector3(12.25, 8, -124.5), Vector3(16.5, 16, 1), _m_wall)
	_box(geo, Vector3(0, 10.5, -124.5), Vector3(8, 11, 1), _m_wall)
	_box(geo, Vector3(0, -0.5, -148), Vector3(40, 1, 48), _m_floor)
	_box(geo, Vector3(0, 16.5, -148), Vector3(42, 1, 48), _m_ceiling)
	_box(geo, Vector3(-20.5, 8, -148), Vector3(1, 16, 48), _m_wall)
	_box(geo, Vector3(20.5, 8, -148), Vector3(1, 16, 48), _m_wall)
	for x: float in [-13.75, 13.75]:  # the gap is the final door, with the augment vault behind it
		_box(geo, Vector3(x, 8, -172.5), Vector3(14.5, 16, 1), _m_wall)
	_box(geo, Vector3(0, 12.25, -172.5), Vector3(13, 7.5, 1), _m_wall)
	# catwalks: two tiers, henchmen stacked on them
	_box(geo, Vector3(-17, 4.75, -148), Vector3(6, 0.5, 40), _m_trim)
	_box(geo, Vector3(17, 4.75, -148), Vector3(6, 0.5, 40), _m_trim)
	_box(geo, Vector3(0, 4.75, -168), Vector3(28, 0.5, 4), _m_trim)
	_box(geo, Vector3(0, 10.75, -170), Vector3(20, 0.5, 3), _m_trim)
	for z: float in [-132.0, -144.0, -156.0, -166.0]:
		_box(geo, Vector3(-14.3, 2.25, z), Vector3(0.5, 4.5, 0.5), _m_trim)
		_box(geo, Vector3(14.3, 2.25, z), Vector3(0.5, 4.5, 0.5), _m_trim)
	# temporary cover
	for c: Array in [[Vector3(-5, 0.6, -138), Vector3(2.5, 1.2, 1.2)], [Vector3(6, 0.6, -142), Vector3(2, 1.2, 1.2)],
			[Vector3(0, 0.75, -150), Vector3(3, 1.5, 1)], [Vector3(-8, 0.6, -156), Vector3(2, 1.2, 1.2)],
			[Vector3(9, 0.6, -158), Vector3(2, 1.2, 1.2)]]:
		_box(geo, c[0], c[1], _m_crate)
	for p: Vector3 in [Vector3(-10, 13, -134), Vector3(10, 13, -134), Vector3(-10, 13, -150),
			Vector3(10, 13, -150), Vector3(0, 13, -162)]:
		_ceiling_light(p, 22.0, 1.8)
	_light(Vector3(0, 9, -166), Color(1.0, 0.15, 0.1), 2.0, 16.0)
	for p: Vector3 in [Vector3(3, 0, -125.6), Vector3(-3, 0, -125.6), Vector3(-5, 0, -139.5),
			Vector3(6, 0, -143.6), Vector3(0.5, 0, -151.5), Vector3(-0.5, 0, -151.9),
			Vector3(-17, 5, -146), Vector3(17, 5, -152)]:
		_barrel(p)
	# the redacted blast door: opens on run complete for the reveal
	final_door = Node3D.new()
	add_child(final_door)
	final_door.position = Vector3(0, 4, -171.6)
	var slab := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(12, 8, 0.6)
	slab.mesh = sm
	slab.material_override = _m_door
	final_door.add_child(slab)
	for y: float in [1.5, 0.5, -0.5]:
		var bar := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(7, 0.6, 0.05)
		bar.mesh = bb
		bar.material_override = _m_dark
		bar.position = Vector3(0, y, 0.33)
		final_door.add_child(bar)
	var door_sign := _sign(Vector3(0, 6.6, -171.25), "[ REDACTED ]", 0.0, 64)
	door_sign.reparent(final_door)
	reveal_label = Label3D.new()
	reveal_label.text = "PROJECT [REDACTED]: DEEP STATE TOP SECRET\n(you are not cleared to read this)"
	reveal_label.font_size = 56
	reveal_label.pixel_size = 0.008
	reveal_label.outline_size = 10
	reveal_label.modulate = Color(0.4, 1.0, 0.45)
	reveal_label.visible = false
	add_child(reveal_label)
	_vault(Vector3(0, 0, -172), Vector3(12, 8, 10), Vector3(12, 8, 0.6))
	sections.append({
		"name": title,
		"trigger": _trigger(Vector3(0, 2, -127), Vector3(40, 4, 2)),
		"spawns": PackedVector3Array([Vector3(-10, 0.1, -166), Vector3(10, 0.1, -166), Vector3(0, 0.1, -164),
			Vector3(-17, 5.2, -140), Vector3(17, 5.2, -135), Vector3(-17, 5.2, -160), Vector3(17, 5.2, -160),
			Vector3(0, 5.2, -168), Vector3(-6, 11.2, -170), Vector3(6, 11.2, -170)]),
		"exit_door": null,
		"checkpoint": Vector3(0, 0.1, -116),
	})


# =========================================================== augment vault
## Black-and-gold room behind the final door, with the augment container at the far end.
## `front` is the middle of the doorway on the floor, the room runs along -Z, `size` is inside
## (w, h, d). The level leaves a hole for it and calls this once final_door and reveal_label
## exist; the door slab itself only becomes solid here.
func _vault(front: Vector3, size: Vector3, slab: Vector3, with_floor: bool = true) -> void:
	var black := _mat(Color(0.035, 0.035, 0.045))
	black.roughness = 0.3
	var gold := _mat(Color(0.85, 0.6, 0.22))
	gold.metallic = 0.5
	gold.roughness = 0.35
	var mid := front + Vector3(0, 0, -size.z * 0.5)
	if with_floor:
		_box(nav_region, mid + Vector3.DOWN * 0.5, Vector3(size.x + 1.0, 1, size.z + 1.0), black)
	else:
		_deco_box(mid + Vector3.UP * 0.01, Vector3(size.x, 0.02, size.z), black)
	_box(nav_region, mid + Vector3.UP * (size.y + 0.25), Vector3(size.x + 1.0, 0.5, size.z), black)
	_box(nav_region, mid + Vector3(0, size.y * 0.5, -size.z * 0.5 - 0.25), Vector3(size.x + 1.0, size.y, 0.5), black)
	for s: float in [-1.0, 1.0]:
		_box(nav_region, mid + Vector3(s * (size.x * 0.5 + 0.25), size.y * 0.5, 0), Vector3(0.5, size.y, size.z), black)
		_deco_box(mid + Vector3(s * (size.x * 0.5 - 0.02), 0.5, 0), Vector3(0.06, 0.08, size.z), gold)
		_deco_box(mid + Vector3(s * (size.x * 0.5 - 0.02), size.y - 0.3, 0), Vector3(0.06, 0.08, size.z), _m_strip)
		var z := 1.0
		while z < size.z:
			_deco_box(front + Vector3(s * (size.x * 0.5 - 0.04), size.y * 0.5, -z), Vector3(0.1, size.y, 0.12), gold)
			z += 2.0
	_light(mid + Vector3.UP * (size.y - 0.8), Color(1.0, 0.88, 0.68), 1.4, maxf(size.x, size.z) + 2.0)
	augment_container = AugmentContainer.new()
	nav_region.add_child(augment_container)
	augment_container.position = front + Vector3(0, 0, 2.2 - size.z)
	if reveal_label != null:
		reveal_label.pixel_size *= 0.6
		# over the container's front edge, so its roof never hides the text
		reveal_label.position = front + Vector3(0, (3.3 + size.y) * 0.5, 3.5 - size.z)
	var body := StaticBody3D.new()
	body.collision_layer = GameConst.LAYER_DOORS
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = slab
	cs.shape = bs
	body.add_child(cs)
	final_door.add_child(body)
	nav_bake_aabb = nav_bake_aabb.merge(AABB(front + Vector3(-size.x * 0.5, -1, -size.z), size + Vector3(0, 1, 0)))


# =========================================================== doors / reveal
func open_door(door: Node3D) -> void:
	if door == null or not is_instance_valid(door):
		return
	var body := door as StaticBody3D
	if body != null:
		body.collision_layer = 0
	var tw := create_tween()
	tw.tween_property(door, "position:y", door.position.y + 5.2, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func reveal() -> void:
	if final_door != null:
		var tw := create_tween()
		tw.tween_property(final_door, "position:y", final_door.position.y + 9.0, 3.0).set_trans(Tween.TRANS_SINE)
	if reveal_label != null:
		reveal_label.visible = true
	_light(Vector3(0, 4, -170), Color(1.0, 0.8, 0.45), 2.0, 14.0)


# =========================================================== navmesh
func _bake_navmesh() -> void:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = GameConst.LAYER_WORLD
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.filter_baking_aabb = nav_bake_aabb
	nav_region.navigation_mesh = nm
	nav_region.bake_navigation_mesh(false)


# =========================================================== helpers
func _make_materials() -> void:
	_m_floor = _mat(Color(0.22, 0.23, 0.25))
	_m_wall = _mat(Color(0.42, 0.44, 0.46))
	_m_ceiling = _mat(Color(0.3, 0.31, 0.33))
	_m_trim = _mat(Color(0.3, 0.32, 0.3))
	_m_trim.metallic = 0.6
	_m_door = _mat(Color(0.16, 0.17, 0.18))
	_m_door.metallic = 0.7
	_m_blue = _mat(Color(0.12, 0.3, 0.85))
	_m_blue.metallic = 0.4
	_m_dark = _mat(Color(0.04, 0.04, 0.05))
	_m_crate = _mat(Color(0.45, 0.36, 0.22))
	_m_hazard = _mat(Color(0.95, 0.75, 0.05))
	_m_strip = StandardMaterial3D.new()
	_m_strip.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_m_strip.albedo_color = Color(0.9, 0.95, 1.0)
	_m_strip.emission_enabled = true
	_m_strip.emission = Color(0.9, 0.95, 1.0)
	_m_strip.emission_energy_multiplier = 2.0


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m


func _box(parent: Node, center: Vector3, sz: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = GameConst.LAYER_WORLD
	body.collision_mask = 0
	parent.add_child(body)
	body.position = center
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	shape.shape = bs
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	return body


func _cylinder_body(parent: Node, center: Vector3, radius: float, length: float, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = GameConst.LAYER_WORLD
	body.collision_mask = 0
	parent.add_child(body)
	body.position = center
	body.rotation.x = PI * 0.5
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = radius
	cs.height = length
	shape.shape = cs
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	mi.mesh = cm
	mi.material_override = mat
	body.add_child(mi)


func _deco_box(center: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	add_child(mi)
	mi.position = center
	return mi


func _deco_cylinder(center: Vector3, radius: float, length: float, mat: Material, rot: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = mat
	add_child(mi)
	mi.position = center
	mi.rotation = rot


func _hazard_stripe(center: Vector3, sz: Vector3) -> void:
	_deco_box(center, sz, _m_hazard)


func _light(pos: Vector3, color: Color, energy: float, light_range: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.shadow_enabled = false
	add_child(l)
	l.position = pos
	return l


func _ceiling_light(pos: Vector3, light_range: float, energy: float) -> void:
	_deco_box(pos + Vector3.UP * 0.05, Vector3(1.4, 0.06, 0.25), _m_strip)
	_light(pos - Vector3.UP * 0.3, Color(0.85, 0.92, 1.0), energy, light_range)


func _sign(pos: Vector3, text: String, rot_y: float, font_px: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = font_px
	l.pixel_size = 0.006
	l.outline_size = 6
	l.modulate = Color(1.0, 0.9, 0.3)
	add_child(l)
	l.position = pos
	l.rotation.y = rot_y
	return l


func _maint_door(pos: Vector3, rot_y: float) -> void:
	var mi := _deco_box(pos, Vector3(1.4, 2.2, 0.08), _m_door)
	mi.rotation.y = rot_y
	var s := _sign(pos + Vector3.UP * 1.35, "MAINT.", rot_y, 28)
	s.modulate = Color(0.9, 0.9, 0.9)


func _barrel(pos: Vector3) -> void:
	var b := ExplosiveProp.new()
	add_child(b)
	b.position = pos


func _door(center: Vector3, sz: Vector3, sign_text: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = GameConst.LAYER_DOORS
	body.collision_mask = 0
	add_child(body)
	body.position = center
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	shape.shape = bs
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = _m_door
	body.add_child(mi)
	var stripe := MeshInstance3D.new()
	var stb := BoxMesh.new()
	stb.size = Vector3(sz.x, 0.25, 0.02)
	stripe.mesh = stb
	stripe.material_override = _m_hazard
	stripe.position = Vector3(0, -sz.y * 0.5 + 0.5, sz.z * 0.5 + 0.01)
	body.add_child(stripe)
	var l := Label3D.new()
	l.text = sign_text
	l.font_size = 44
	l.pixel_size = 0.006
	l.outline_size = 6
	l.modulate = Color(1.0, 0.25, 0.2)
	l.position = Vector3(0, 0.9, sz.z * 0.5 + 0.02)
	body.add_child(l)
	return body


func _trigger(center: Vector3, sz: Vector3) -> Area3D:
	var a := Area3D.new()
	a.collision_layer = GameConst.LAYER_TRIGGERS
	a.collision_mask = GameConst.LAYER_PLAYERS
	a.monitorable = false
	add_child(a)
	a.position = center
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	shape.shape = bs
	a.add_child(shape)
	return a
