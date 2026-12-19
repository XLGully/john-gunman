class_name KitLevel
extends LevelBuilder
## Plays a level made from kit pieces: loads the scene, joins the pieces, welds handrails into
## long grind rails, hangs the ropes, and turns markers into waves, doors and pickups.

const DIR := "res://world/kit/levels"
const WELD_DIST := 0.25
const OUT_GAP := 2.2  ## middle of the augment container to the sealed end of the last tunnel
const WELD_DOT := 0.64  ## rails bend up to ~50 degrees and stay one rail

var scene_path := ""
var boss_spawn: Variant = null
var boss_beam_origin: Variant = null
var rails: Array[GrindRail] = []
var ropes: Array[SwingRope] = []
var _blast_doors: Array[Array] = []    ## per fight: Array of StaticBody3D
var _breach_doors: Array[Array] = []   ## per fight: Array of BreachDoor
var _opened := 0


## Every saved kit level as {id, number, name, script, scene} entries for main.gd's level list.
static func find_levels() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f in ResourceLoader.list_directory(DIR):
		if f.get_extension() == "tscn" or f.get_extension() == "scn":
			out.append(entry(DIR.path_join(f)))
	return out


static func entry(path: String) -> Dictionary:
	var name_ := path.get_file().get_basename().capitalize()
	var ps := load(path) as PackedScene
	if ps != null:
		var st := ps.get_state()
		for i in range(st.get_node_property_count(0)):
			if st.get_node_property_name(0, i) == &"title":
				name_ = str(st.get_node_property_value(0, i))
	return {"id": path, "number": KitSection.number_of(path), "name": name_, "script": "res://world/kit/kit_level.gd", "scene": path}


func build() -> void:
	_make_materials()
	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavRegion"
	add_child(nav_region)
	KitPiece.hold_builds = true
	var root := (load(scene_path) as PackedScene).instantiate() as Node3D
	nav_region.add_child(root)
	KitPiece.hold_builds = false
	KitSnap.refresh(root, true)
	if root is KitSection:
		intro_text = (root as KitSection).intro_text
	var list := KitSnap.pieces(root)
	_bounds(list)
	_rails_and_ropes(list)
	_live_parts(list)
	_fights(list)
	_bake_navmesh()
	Events.section_cleared.connect(_on_section_cleared)


func _bounds(list: Array[KitPiece]) -> void:
	var box := AABB()
	var first := true
	for p in list:
		if p.mesh == null:
			continue
		var b := p.global_transform * p.nav_bounds()
		box = b if first else box.merge(b)
		first = false
	nav_bake_aabb = box.grow(1.0)


# ------------------------------------------------------------------ rails and ropes
func _rails_and_ropes(list: Array[KitPiece]) -> void:
	var lines: Array[PackedVector3Array] = []
	for p in list:
		for r in p.get_rails():
			lines.append(p.global_transform * r)
		for r in p.get_ropes():
			var rope := SwingRope.new()
			rope.rope_length = float(r["length"])
			add_child(rope)
			rope.global_position = p.global_transform * (r["anchor"] as Vector3)
			ropes.append(rope)
	for pts in weld(lines):
		var rail := GrindRail.new()
		rail.draw_geometry = false  # Kit pieces already render the welded path.
		rail.setup(pts)
		add_child(rail)
		rails.append(rail)


## Joins lines whose ends touch and run roughly the same way.
static func weld(lines: Array[PackedVector3Array]) -> Array[PackedVector3Array]:
	var left := lines.duplicate()
	var out: Array[PackedVector3Array] = []
	while not left.is_empty():
		var cur: PackedVector3Array = left.pop_back()
		var grew := true
		while grew:
			grew = false
			for i in range(left.size()):
				var j := _weld_pair(cur, left[i])
				if not j.is_empty():
					cur = j
					left.remove_at(i)
					grew = true
					break
		out.append(_straighten(cur))
	return out


static func _weld_pair(a: PackedVector3Array, b: PackedVector3Array) -> PackedVector3Array:
	var rev_b := b.duplicate()
	rev_b.reverse()
	for c: PackedVector3Array in [b, rev_b]:
		if a[a.size() - 1].distance_to(c[0]) < WELD_DIST and _runs_on(a, c):
			return a + c.slice(1)
		if c[c.size() - 1].distance_to(a[0]) < WELD_DIST and _runs_on(c, a):
			return c + a.slice(1)
	return PackedVector3Array()


static func _runs_on(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	return (a[a.size() - 1] - a[a.size() - 2]).normalized().dot((b[1] - b[0]).normalized()) > WELD_DOT


static func _straighten(a: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array([a[0]])
	for i in range(1, a.size() - 1):
		if (a[i] - out[out.size() - 1]).normalized().dot((a[i + 1] - a[i]).normalized()) < 0.9999:
			out.append(a[i])
	out.append(a[a.size() - 1])
	return out


# ------------------------------------------------------------------ traps, tanks, beam
func _live_parts(list: Array[KitPiece]) -> void:
	for p in list:
		if p is KitTrap:
			var t := TrapZone.new()
			t.blades = (p as KitTrap).kind == KitTrap.Kind.BLADES
			add_child(t)
			t.global_transform = p.global_transform
		elif p is KitTank:
			var s := ScienceProp.new()
			s.tank = p
			add_child(s)
			s.global_transform = p.global_transform
		elif p is KitSpinner:
			var sp := SpinnerBody.new()
			sp.piece = p
			add_child(sp)
		elif p is KitWater:
			var w := WaterZone.new()
			w.size = Vector2((p as KitWater).width, (p as KitWater).depth) * KitPiece.CELL
			add_child(w)
			w.global_transform = p.global_transform
		elif p is KitBeamChamber:
			var c := p as KitBeamChamber
			var b := ColliderBeam.new()
			b.length = c.cells * KitPiece.CELL
			add_child(b)
			b.global_transform = c.global_transform * Transform3D(Basis(), Vector3(0, KitBeamChamber.AXIS_Y, 0))
			boss_beam_origin = c.global_transform * c.beam_origin()


# ------------------------------------------------------------------ markers
func _fights(list: Array[KitPiece]) -> void:
	# fight numbers restart in every joined section: shift each by the ones before it
	var count: Dictionary = {}
	var order: Array[KitSection] = []
	for p in list:
		var m := p as KitMarker
		if m != null and m.kind == KitMarker.Kind.WAVE_ZONE:
			var s := KitSection.of(m)
			if not order.has(s):
				order.append(s)
			count[s] = maxi(int(count.get(s, 0)), m.section)
	var offset: Dictionary = {}
	var total := 0
	for s in order:
		offset[s] = total
		total += int(count[s])
	var zones: Array = []
	var doors: Array = []
	var checks: Dictionary = {}
	for i in range(total):
		zones.append(null)
		doors.append([])
		_blast_doors.append([])
		_breach_doors.append([])
	var have_start := false
	var vault_rank := -1
	var vault_at := Transform3D.IDENTITY
	for p in list:
		var m := p as KitMarker
		if m == null:
			continue
		var at := m.global_transform
		var n := int(offset.get(KitSection.of(m), 0)) + m.section - 1
		var in_range := n < total
		match m.kind:
			KitMarker.Kind.PLAYER_START:
				if not have_start:
					have_start = true
					player_spawn = at.origin + Vector3.UP * 0.1
					player_spawn_yaw = at.basis.get_euler().y
					dummy_spawn = at * Vector3(1.5, 0, 0)
			KitMarker.Kind.WAVE_ZONE:
				zones[n] = m
			KitMarker.Kind.ENEMY_DOOR:
				if in_range:
					var d := SpawnDoor.new()
					d.hold_ledge = m.hold_ledge
					add_child(d)
					d.global_transform = at
					(doors[n] as Array).append(d)
			KitMarker.Kind.BLAST_DOOR:
				var b := _door(Vector3.ZERO, Vector3(8, 5, 0.6), "SEALED")
				b.global_transform = at * Transform3D(Basis(), Vector3(0, 2.5, 0))
				if in_range:
					_blast_doors[n].append(b)
			KitMarker.Kind.BREACH_DOOR:
				var b := BreachDoor.new()
				b.piece = m
				add_child(b)
				b.global_transform = at
				if in_range:
					_breach_doors[n].append(b)
				else:
					b.unlock()
			KitMarker.Kind.WEAPON:
				var w := Pickup.new()
				w.kind = Pickup.KIND_GRENADE_LAUNCHER
				add_child(w)
				w.global_position = at.origin
			KitMarker.Kind.CHECKPOINT:
				checks[n] = at
			KitMarker.Kind.BOSS_START:
				boss_spawn = at.origin + Vector3.UP * 0.1
			KitMarker.Kind.STEROIDS:
				var c := SteroidCrate.new()
				add_child(c)
				c.global_transform = at * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
			KitMarker.Kind.SECTION_OUT, KitMarker.Kind.AUGMENT:
				# joined levels each have their own: the last section's wins, a placed one first
				var placed := m.kind == KitMarker.Kind.AUGMENT
				var rank := order.find(KitSection.of(m)) * 2 + (1 if placed else 0)
				if rank > vault_rank:
					vault_rank = rank
					vault_at = at * (Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) if placed else Transform3D(Basis(), Vector3(0, 0, OUT_GAP)))
	if vault_rank >= 0:
		augment_container = AugmentContainer.new()
		nav_region.add_child(augment_container)
		augment_container.global_transform = vault_at
	for i in range(total):
		var z := zones[i] as KitMarker
		if z == null:
			push_warning("Kit level: fight %d has no zone, skipped" % (i + 1))
			continue
		_add_fight(z, doors[i], i, checks.get(i, z.global_transform))
	if sections.size() < total:  # keep door lists lined up with the fights that exist
		for i in range(total - 1, -1, -1):
			if zones[i] == null:
				_blast_doors.remove_at(i)
				_breach_doors.remove_at(i)


func _add_fight(z: KitMarker, doors: Array, i: int, back_at: Transform3D) -> void:
	var at := z.global_transform
	var trig := _trigger(Vector3.ZERO, z.zone_size)
	trig.global_transform = at * Transform3D(Basis(), Vector3(0, z.zone_size.y * 0.5, 0))
	var waves: Array = []
	for w in range(z.henchmen.size()):
		waves.append({"henchmen": z.henchmen[w], "captains": z.captains[w] if w < z.captains.size() else 0})
	var points := PackedVector3Array()
	for d: SpawnDoor in doors:
		points.append(d.global_transform * Vector3(0, 0.1, -1.2))
	sections.append({
		"name": z.zone_name,
		"pa_line": z.pa_line,  # "" = say nothing (null would play the old CERN lines)
		"trigger": trig,
		"spawns": points,
		"spawn_doors": doors,
		"exit_door": _blast_doors[i][0] if not _blast_doors[i].is_empty() else null,
		"checkpoint": back_at.origin + Vector3.UP * 0.1,
		"checkpoint_yaw": back_at.basis.get_euler().y,
		"waves": waves,
	})


func _on_section_cleared(i: int) -> void:
	if i < _breach_doors.size():
		for d: BreachDoor in _breach_doors[i]:
			if is_instance_valid(d):
				d.unlock()
				Events.hud_message.emit(null, "DOOR UNLOCKED. SHOOT IT DOWN.", 3.0)


## The director calls this once per cleared fight; a fight can have several doors.
func open_door(_door_node: Node3D) -> void:
	if _opened < _blast_doors.size():
		for d: Node3D in _blast_doors[_opened]:
			super.open_door(d)
	_opened += 1


func reveal() -> void:
	open_door(null)
