extends Node
## Builds the piece scenes and the example levels in code, using the same snapping as the
## editor. Run through build_kit.gd. Reading a level here is a good way to see how the
## pieces go together.

const N := Vector3.FORWARD
const S := Vector3.BACK
const E := Vector3.RIGHT
const W := Vector3.LEFT

var _root: KitSection


func build_pieces() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(KitCatalog.DIR))
	var n := 0
	for cat: String in KitCatalog.ROWS:
		for row: Array in KitCatalog.ROWS[cat]:
			var p := (load("res://world/kit/%s.gd" % row[2]) as GDScript).new() as KitPiece
			p.name = (row[1] as String).replace(" ", "").replace("-", "")
			for k: String in row[3]:
				p.set(k, row[3][k])
			_save(p, KitCatalog.path(row[0]))
			p.free()
			n += 1
	print("KIT: %d pieces saved" % n)


func build_levels(only: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(KitLevel.DIR))
	var all: Dictionary = {"01": _cern_entrance, "02": _metro, "03": _laser_lab, "04": _gangways, "05": _grind_stairs,
		"06": _caverns, "07": _collider_chamber, "08": _full_run, "09": _splash_course, "10": _swing_shaft, "11": _throne_room}
	for id: String in all:
		if only == "" or only.split(",").has(id):
			(all[id] as Callable).call()


func _save(n: Node, path: String) -> void:
	var ps := PackedScene.new()
	var err := ps.pack(n)
	if err == OK:
		err = ResourceSaver.save(ps, path)
	if err != OK:
		push_error("KIT: could not save %s (%s)" % [path, error_string(err)])


# ------------------------------------------------------------------ building blocks
func _begin(title: String, intro: String) -> void:
	_root = KitSection.new()
	_root.name = title.replace(" ", "").replace(":", "").replace(",", "")
	_root.title = title
	_root.intro_text = intro
	add_child(_root)


func _finish(file: String) -> void:
	var joined := KitSnap.refresh(_root)
	var bad := KitSnap.problems(_root)
	_save(_root, KitLevel.DIR.path_join(file))
	print("KIT: %s: %d pieces, %d joined openings%s" % [file, KitSnap.pieces(_root).size(), joined,
		"" if bad.is_empty() else "  PROBLEMS: " + ", ".join(bad)])
	remove_child(_root)
	_root.free()


func _make(id: String, props: Dictionary) -> KitPiece:
	var p := (load(KitCatalog.path(id)) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as KitPiece
	for k: String in props:
		p.set(k, props[k])
	_root.add_child(p, true)
	p.owner = _root
	return p


## A piece at a position, running (or facing) along dir.
func _put(id: String, pos: Vector3, dir: Vector3 = N, props: Dictionary = {}) -> KitPiece:
	var p := _make(id, props)
	p.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP).orthonormalized(), pos)
	return p


## A piece joined to opening `at` of another piece.
func _join(id: String, to: KitPiece, at: int, props: Dictionary = {}, mine: int = 0) -> KitPiece:
	var p := _make(id, props)
	p.global_transform = KitSnap.joined(to.global_transform * (to.get_snaps()[at]["xf"] as Transform3D), p.get_snaps()[mine]["xf"])
	return p


func _door(pos: Vector3, out: Vector3, fight: int) -> void:
	_put("enemy_door", pos, out, {"section": fight})


## Small green steroid crate, its label facing `face`.
func _dose(pos: Vector3, face: Vector3) -> void:
	_put("steroid_crate", pos, face)


func _zone(pos: Vector3, dir: Vector3, fight: int, title: String, henchmen: Array, captains: Array, size: Vector3 = Vector3(8, 4, 2)) -> void:
	_put("wave_zone", pos, dir, {"section": fight, "zone_name": title, "henchmen": PackedInt32Array(henchmen),
		"captains": PackedInt32Array(captains), "zone_size": size})


## Section In on the first piece's entrance, Section Out on `last`'s opening.
func _ends(last: KitPiece, at: int) -> void:
	_put("section_in", Vector3.ZERO, S)
	if last != null:
		var xf := last.global_transform * (last.get_snaps()[at]["xf"] as Transform3D)
		_put("section_out", xf.origin, -xf.basis.z)


## Door marker across an opening of a piece.
func _across(id: String, p: KitPiece, at: int, fight: int) -> void:
	var xf := p.global_transform * (p.get_snaps()[at]["xf"] as Transform3D)
	_put(id, xf.origin, -xf.basis.z, {"section": fight})


# ------------------------------------------------------------------ 1
func _cern_entrance() -> void:
	_begin("CERN entrance", "The heli is leaving without you. Good. Go in through the front door.")
	var ext := {"look": 3}
	var plaza := _put("plaza", Vector3.ZERO, N, {"width": 8, "depth": 8})
	_put("helipad", Vector3(-8, 0, -8))
	_put("helicopter", Vector3(-8, 0.05, -8), Vector3(0.5, 0, -1))
	_put("player_start", Vector3(2, 0, -6))
	for x: float in [-15.0, 15.0]:
		_put("floodlight", Vector3(x, 0, -1), Vector3(-signf(x), 0, -1))
		_put("floodlight", Vector3(x, 0, -31), Vector3(-signf(x), 0, 1))
	for p: Vector3 in [Vector3(6, 0, -14), Vector3(-5, 0, -19), Vector3(9, 0, -24), Vector3(-11, 0, -25)]:
		_put("crates", p, Vector3(p.z, 0, p.x).normalized())
	for p: Vector3 in [Vector3(7.5, 0, -15.5), Vector3(-6, 0, -27), Vector3(-5, 0, -27.4)]:
		_put("gas_tank" if p.x > 0.0 else "element_cell", p)
	_zone(Vector3(0, 0, -11), N, 1, "FRONT DOOR", [12, 16], [0, 1], Vector3(32, 4, 2))
	for x: float in [-11.0, 11.0]:
		_door(Vector3(x, 0, -32), S, 1)
		_door(Vector3(signf(x) * 16.0, 0, -22), Vector3(-signf(x), 0, 0), 1)
	_dose(Vector3(14, 0, -12), W)
	_across("blast_door", plaza, 1, 1)
	var hall := _join("room", plaza, 1, {"width": 7, "depth": 5, "height": 8, "look": 5})
	var o := Vector3(0, 0, -32)
	_put("desk", o + Vector3(0, 0, -11), N, ext)
	_put("sign", o + Vector3(0, 6.3, -19.8), N, {"text": "WELCOME TO CERN\nVISITORS WILL BE SHOT"})
	for p: Vector3 in [Vector3(-7, 0, -6), Vector3(7, 0, -6), Vector3(-7, 0, -14), Vector3(7, 0, -14)]:
		_put("pillar", o + p, N, {"look": 5})
	_put("crates", o + Vector3(-5, 0, -9))
	_put("crates", o + Vector3(5.5, 0, -10), E)
	_put("cryo_tank", o + Vector3(-12, 0, -17.5))
	_put("cryo_tank", o + Vector3(12, 0, -17.5))
	_zone(o + Vector3(0, 0, -3.5), N, 2, "RECEPTION", [14, 18], [1, 1], Vector3(28, 4, 2))
	for p: Array in [[Vector3(-14, 0, -5), E], [Vector3(14, 0, -5), W], [Vector3(-14, 0, -15), E], [Vector3(14, 0, -15), W], [Vector3(9, 0, -20), S], [Vector3(-9, 0, -20), S]]:
		_door(o + (p[0] as Vector3), p[1], 2)
	_dose(o + Vector3(12.5, 0, -2), W)
	_across("blast_door", hall, 1, 2)
	var t := _join("tunnel", hall, 1, {"cells": 3, "look": 3})
	var dome := _join("dome", t, 1)
	o = Vector3(0, 0, -64)
	_zone(o + Vector3(0, 0, -4), N, 3, "THE GLOBE", [16, 22], [1, 2], Vector3(9, 4, 2))
	for a: float in [60.0, 120.0, 240.0, 300.0]:
		var d := Vector3(sin(deg_to_rad(a)), 0, cos(deg_to_rad(a)))
		_door(o + Vector3(0, 0, -12) + d * 11.85, -d, 3)
	for p: Vector3 in [Vector3(-4.5, 0, -9), Vector3(5, 0, -13), Vector3(-3, 0, -17)]:
		_put("console", o + p)
	for p: Vector3 in [Vector3(6, 0, -18), Vector3(7, 0, -18.6), Vector3(-7, 0, -8)]:
		_put("element_cell", o + p)
	_across("breach_door", dome, 1, 3)
	var last := _join("collider_tunnel", dome, 1, {"cells": 3})
	_ends(last, 1)
	_finish("01_cern_entrance.tscn")


# ------------------------------------------------------------------ 2
func _metro() -> void:
	_begin("Underground metro", "Mind the gap. Mind the henchmen. Mostly the henchmen.")
	var t0 := _put("metro_tunnel", Vector3.ZERO, N, {"cells": 4})
	_put("player_start", Vector3(0, 0.1, -3))
	var a := _join("station", t0, 1, {"cells": 8})
	_put("train", Vector3(0, 0, -26), N)
	_zone(Vector3(0, 0, -17.5), N, 1, "PLATFORM 9", [14, 20], [1, 1])
	for s: float in [-1.0, 1.0]:
		for z: float in [-26.0, -34.0, -42.0]:
			_door(Vector3(s * 10, 1, z), Vector3(-s, 0, 0), 1)
		_put("crates", Vector3(s * 7.5, 1, -23), E)
		_put("element_cell", Vector3(s * 5.5, 1, -37))
	_dose(Vector3(9, 1, -20), W)
	_across("blast_door", a, 1, 1)
	var t1 := _join("metro_tunnel", a, 1, {"cells": 3, "lhc_pipe": true})
	var c := _join("corner_left", t1, 1, {"look": 1})
	var t2 := _join("metro_tunnel", c, 1, {"cells": 4, "lhc_pipe": true})
	_put("crates", t2.to_global(Vector3(-2, 0, -8)), W)
	var b := _join("station", t2, 1, {"cells": 9, "station_name": "BEAM LINE\nNO SERVICE"})
	_zone(b.to_global(Vector3(0, 0, -2)), W, 2, "BEAM LINE", [18, 24], [1, 2])
	for s: float in [-1.0, 1.0]:
		for z: float in [-10.0, -18.0, -30.0]:
			_door(b.to_global(Vector3(s * 10, 1, z)), b.global_basis * Vector3(-s, 0, 0), 2)
		_put("gas_tank", b.to_global(Vector3(s * 8, 1, -22)), W)
		_put("crates", b.to_global(Vector3(s * 2.2, 0, -14 - s * 4)), N)
	_dose(b.to_global(Vector3(-9, 1, -24.5)), b.global_basis * E)
	_across("blast_door", b, 1, 2)
	var last := _join("metro_tunnel", b, 1, {"cells": 2})
	_ends(last, 1)
	_finish("02_metro.tscn")


# ------------------------------------------------------------------ 3
func _laser_lab() -> void:
	_begin("Laser lab", "Anything glowing red is at neck height. C to knee slide.")
	var c0 := _put("white_corridor", Vector3.ZERO, N, {"cells": 8})
	_put("player_start", Vector3(0, 0, -3))
	_zone(Vector3(0, 0, -7), N, 1, "CLEAN CORRIDOR", [10, 14], [0, 1])
	for p: Vector3 in [Vector3(-2, 0, -13), Vector3(2, 0, -20)]:
		_put("crates", p, N, {"look": 5})
	for p: Vector3 in [Vector3(1.6, 0, -13.5), Vector3(2.6, 0, -14.1), Vector3(-2.4, 0, -22)]:
		_put("element_cell", p)
	var room0 := _join("room", c0, 1, {"width": 5, "depth": 3, "height": 6, "look": 5})
	for s: float in [-1.0, 1.0]:
		_door(Vector3(s * 10, 0, -38), Vector3(-s, 0, 0), 1)
		_door(Vector3(s * 7.5, 0, -44), S, 1)
	_dose(Vector3(-8.5, 0, -42), E)
	_across("blast_door", room0, 1, 1)
	var lz := _join("white_corridor", room0, 1, {"cells": 7})
	for z: float in [-8.0, -16.0, -24.0]:
		_put("laser_gate", lz.to_global(Vector3(0, 0, z)), N, {"look": 5})
	var lab := _join("room", lz, 1, {"width": 8, "depth": 7, "height": 12})
	var o := lab.global_position
	_zone(o + Vector3(0, 0, -4), N, 2, "TANK ROOM", [18, 26], [1, 2], Vector3(32, 4, 2))
	for s: float in [-1.0, 1.0]:
		for z: float in [-7.0, -14.0, -21.0]:
			_put("liquid_tank" if z != -14.0 else "cryo_tank", o + Vector3(s * 11, 0, z))
		_put("gas_tank", o + Vector3(s * 4.5, 0, -18))
		_put("console", o + Vector3(s * 4, 0, -10))
		_door(o + Vector3(s * 16, 0, -10), Vector3(-s, 0, 0), 2)
		_door(o + Vector3(s * 16, 0, -24), Vector3(-s, 0, 0), 2)
		_door(o + Vector3(s * 8, 0, -28), S, 2)
		var g := _put("gantry", o + Vector3(s * 14, 4, -8), N, {"cells": 4, "legs": 4})
		_door(o + Vector3(s * 16, 4, -14), Vector3(-s, 0, 0), 2)
		_join("stairs", g, 0, {}, 1)
	_dose(o + Vector3(14.5, 0, -26.8), W)
	_across("breach_door", lab, 1, 2)
	var bz := _join("tunnel", lab, 1, {"cells": 5})
	for z: float in [-6.0, -14.0]:
		_put("blade_gate", bz.to_global(Vector3(0, 0, z)))
	var prize := _join("room", bz, 1, {"width": 4, "depth": 3, "height": 6})
	_put("weapon", prize.to_global(Vector3(0, 0, -6)))
	_put("sign", prize.to_global(Vector3(5, 3, -11.8)), N, {"text": "EMERGENCY\nORDNANCE"})
	var last := _join("tunnel", prize, 1, {"cells": 2})
	_ends(last, 1)
	_finish("03_laser_lab.tscn")


# ------------------------------------------------------------------ 4
func _gangways() -> void:
	_begin("Gangways and ropes", "SPACE grabs a rope or a railing. Do not look down. It will look back.")
	var t := _put("tunnel", Vector3.ZERO, N, {"cells": 3})
	_put("player_start", Vector3(0, 0, -3))
	var r := _join("pit_room", t, 1, {"width": 6, "depth": 12, "height": 20, "pit_start": 4, "pit_cells": 4})
	var o := r.global_position
	# near side: stairs up to a deck across the room, and on up to a top deck
	_put("gantry", o + Vector3(-12, 4, -14), E, {"cells": 6, "legs": 4})
	_put("gantry", o + Vector3(-12, 4, -34), E, {"cells": 6, "legs": 4})
	for s: float in [-1.0, 1.0]:
		_put("stairs", o + Vector3(s * 10, 0, -4), N)
		_put("rope_gap", o + Vector3(s * 10, 4, -16), N, {"hanger": 6.5})
		_put("gantry", o + Vector3(s * 10, 4, -24), N, {"cells": 2})
		_put("stairs", o + Vector3(s * 6, 4, -36), N, {"down": true})
	_put("stairs", o + Vector3(2, 4, -12), S)
	_put("gantry", o + Vector3(4, 8, -2), W, {"cells": 2})
	_put("gantry", o + Vector3(-2, 8, -4), N, {"cells": 4})
	_put("rope_gap", o + Vector3(-2, 8, -20), N, {"hanger": 2.5})
	_put("gantry", o + Vector3(-2, 8, -28), N, {"cells": 1})
	_put("stairs", o + Vector3(0, 8, -30), E, {"down": true})
	for p: Vector3 in [Vector3(-6, 0, -13.5), Vector3(5, 0, -39), Vector3(6, 0, -39.6), Vector3(10, 4, -34)]:
		_put("element_cell", o + p)
	_put("gas_tank", o + Vector3(0, 0, -36))
	_put("crates", o + Vector3(-4, 0, -9))
	_put("crates", o + Vector3(10, 0, -45), E)
	_zone(o + Vector3(0, 0, -3), N, 1, "THE GANGWAYS", [16, 22, 26], [1, 1, 2], Vector3(24, 4, 2))
	for s: float in [-1.0, 1.0]:
		_door(o + Vector3(s * 12, 0, -42), Vector3(-s, 0, 0), 1)
		_door(o + Vector3(s * 12, 4, -34), Vector3(-s, 0, 0), 1)
		_door(o + Vector3(s * 8, 0, -48), S, 1)
	_dose(o + Vector3(-3.2, 8, -1.0), E)
	_dose(o + Vector3(5.4, 0, -46.8), S)
	_across("blast_door", r, 1, 1)
	var last := _join("tunnel", r, 1, {"cells": 2})
	_ends(last, 1)
	_finish("04_gangways.tscn")


# ------------------------------------------------------------------ 5
func _grind_stairs() -> void:
	_begin("Grind down", "Hop on the handrail with SPACE. Keep shooting.")
	var h := _put("hex_hall", Vector3.ZERO, N, {"cells": 10})
	_put("player_start", Vector3(0, 0.1, -3))
	var top := _join("room", h, 1, {"width": 5, "depth": 4, "height": 8, "look": 4})
	var o := top.global_position
	_zone(Vector3(0, 0, -10), N, 1, "THE LONG HALL", [12, 16], [0, 1])
	for s: float in [-1.0, 1.0]:
		_door(o + Vector3(s * 10, 0, -5), Vector3(-s, 0, 0), 1)
		_door(o + Vector3(s * 10, 0, -12), Vector3(-s, 0, 0), 1)
		_put("cryo_tank", o + Vector3(s * 8, 0, -14.5))
	_dose(o + Vector3(8.8, 0, -2), W)
	_across("blast_door", top, 1, 1)
	var st := _join("tunnel_stairs", top, 1, {"units": 8, "look": 4})
	var bottom := _join("room", st, 1, {"width": 8, "depth": 8, "height": 12, "look": 4})
	o = bottom.global_position
	for s: float in [-1.0, 1.0]:  # the rails run on across the floor
		_put("railing", o + Vector3(s * 3.2, 0, 0), N, {"cells": 4})
	_zone(top.to_global(Vector3(0, 0, -15)), N, 2, "GRIND DOWN", [20, 28], [1, 2])
	for s: float in [-1.0, 1.0]:
		_door(o + Vector3(s * 16, 0, -8), Vector3(-s, 0, 0), 2)
		_door(o + Vector3(s * 16, 0, -22), Vector3(-s, 0, 0), 2)
		_door(o + Vector3(s * 9, 0, -32), S, 2)
		_put("liquid_tank", o + Vector3(s * 12, 0, -15))
		_put("crates", o + Vector3(s * 7, 0, -12), E)
		_put("pipe_stack", o + Vector3(s * 5, 0, -22), E)
	for p: Vector3 in [Vector3(0, 0, -14), Vector3(0.9, 0, -14.6), Vector3(-0.8, 0, -14.8), Vector3(9, 0, -26)]:
		_put("element_cell", o + p)
	_dose(o + Vector3(-14, 0, -29), E)
	_across("blast_door", bottom, 1, 2)
	var last := _join("collider_tunnel", bottom, 1, {"cells": 2})
	_ends(last, 1)
	_finish("05_grind_down.tscn")


# ------------------------------------------------------------------ 6
func _caverns() -> void:
	_begin("The hollow mountain", "Somebody paid for all this rock to be somewhere else.")
	var cave := {"look": 2}
	var t0 := _put("cave_tunnel", Vector3.ZERO, N, {"cells": 3})
	_put("player_start", Vector3(0, 0.1, -3))
	var ch := _join("cave_room", t0, 1, {"width": 6, "depth": 6})
	var o := ch.global_position
	_zone(o + Vector3(0, 0, -3), N, 1, "THE DIG", [14, 18], [0, 1], Vector3(24, 4, 2))
	for s: float in [-1.0, 1.0]:
		_door(o + Vector3(s * 12, 0, -8), Vector3(-s, 0, 0), 1)
		_door(o + Vector3(s * 12, 0, -17), Vector3(-s, 0, 0), 1)
		_door(o + Vector3(s * 8, 0, -24), S, 1)
		_put("rocks", o + Vector3(s * 5, 0, -9 - s * 2))
		_put("crystals", o + Vector3(s * 9, 0, -21))
	_put("element_cell", o + Vector3(1.5, 0, -13))
	_put("gas_tank", o + Vector3(-5, 0, -17))
	_dose(o + Vector3(9.6, 0, -4), W)
	_across("blast_door", ch, 1, 1)
	var t1 := _join("cave_tunnel", ch, 1, {"cells": 2})
	var c := _join("corner_right", t1, 1, cave)
	var t2 := _join("cave_tunnel", c, 1, {"cells": 4})
	_put("crystals", t2.to_global(Vector3(-2.8, 0, -7)), E)
	var cav := _join("cavern", t2, 1, {})
	var at := func(p: Vector3) -> Vector3: return cav.to_global(p)
	var dir := func(d: Vector3) -> Vector3: return cav.global_basis * d
	# tier 1 (4 m): a horseshoe round the hall; tier 2 (8 m): along the walls, with a bridge
	_put("gantry", at.call(Vector3(-20, 4, -42)), dir.call(E), {"cells": 10, "legs": 4})
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0, 0)
		_put("gantry", at.call(Vector3(s * 18, 4, -8)), dir.call(N), {"cells": 8, "legs": 4})
		_put("stairs", at.call(Vector3(s * 8, 0, -10)), dir.call(out))
		_put("gantry_square", at.call(Vector3(s * 22, 4, -8)), dir.call(N), {"legs": 4})
		_put("stairs", at.call(Vector3(s * 22, 4, -12)), dir.call(N))
		_put("gantry", at.call(Vector3(s * 22, 8, -20)), dir.call(N), {"cells": 5})
		_put("gantry", at.call(Vector3(s * 20, 8, -30)), dir.call(-out), {"cells": 4})
		_put("gantry_square", at.call(Vector3(s * 6, 4, -44)), dir.call(N), {"legs": 4})
		_door(at.call(Vector3(s * 24, 8, -26)), dir.call(-out), 2)
		_door(at.call(Vector3(s * 24, 8, -34)), dir.call(-out), 2)
		_door(at.call(Vector3(s * 6, 4, -48)), dir.call(S), 2)
		_door(at.call(Vector3(s * 24, 0, -30)), dir.call(-out), 2)
		_door(at.call(Vector3(s * 11, 0, -48)), dir.call(S), 2)
		_put("liquid_tank", at.call(Vector3(s * 10, 0, -20)))
		_put("gas_tank", at.call(Vector3(s * 13, 0, -36)))
		_put("crates", at.call(Vector3(s * 5, 0, -16)), dir.call(E))
		_put("pipe_stack", at.call(Vector3(s * 7, 0, -32)), dir.call(E))
		_put("console", at.call(Vector3(s * 3, 0, -25)), dir.call(S))
		_put("element_cell", at.call(Vector3(s * 18, 4, -24)))
	_put("rope_gap", at.call(Vector3(-4, 8, -30)), dir.call(E), {"hanger": 6.0})
	_put("element_cell", at.call(Vector3(0, 0, -28)))
	_put("element_cell", at.call(Vector3(0.9, 0, -28.6)))
	_zone(at.call(Vector3(0, 0, -5)), dir.call(N), 2, "THE HOLLOW MOUNTAIN", [24, 32, 40], [1, 2, 3], Vector3(28, 4, 2))
	_dose(at.call(Vector3(17, 0, -41)), dir.call(W))
	_across("blast_door", cav, 1, 2)
	var last := _join("cave_tunnel", cav, 1, {"cells": 3})
	_ends(last, 1)
	_finish("06_hollow_mountain.tscn")


# ------------------------------------------------------------------ 7
func _collider_chamber() -> void:
	_begin("Collider chamber (boss)", "That is the beam. Do not stand in the beam. Make HIM stand in the beam.")
	var h := _put("hex_hall", Vector3.ZERO, N, {"cells": 6})
	_put("player_start", Vector3(0, 0.1, -3))
	var r := _join("room", h, 1, {"width": 10, "depth": 12, "height": 18, "look": 4})
	var o := r.global_position
	_put("beam_chamber", o + Vector3(0, 0, -28), N, {"cells": 10, "shaft_height": 18})
	# boss stand in the gap between the magnets, short stairs front and back
	_put("gantry", o + Vector3(0, 2, -24), N, {"cells": 2, "width": 2, "legs": 2, "look": 4})
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0, 0)
		_put("stairs", o + Vector3(s * 2, 0, -20), N, {"units": 1})
		_put("stairs", o + Vector3(s * 2, 2, -32), N, {"units": 1, "down": true})
		# upper catwalks over the beam line
		_put("gantry", o + Vector3(s * 18, 6, -4), N, {"cells": 10, "legs": 6})
		_put("stairs", o + Vector3(s * 4, 0, -10), out, {"units": 3})
		for z: float in [-14.0, -34.0]:
			_door(o + Vector3(s * 20, 6, z), -out, 1)
		_door(o + Vector3(s * 20, 0, -16), -out, 1)
		_door(o + Vector3(s * 20, 0, -40), -out, 1)
		_door(o + Vector3(s * 10, 0, -48), S, 1)
		_put("liquid_tank", o + Vector3(s * 12, 0, -20))
		_put("cryo_tank", o + Vector3(s * 14, 0, -36))
		_put("gas_tank", o + Vector3(s * 9, 0, -41))
		_put("console", o + Vector3(s * 6, 0, -17.5), S)
		_put("crates", o + Vector3(s * 8, 0, -5), N)
		for k in range(3):
			_put("element_cell", o + Vector3(s * (4.5 + k * 1.1), 0, -14 + k * 0.3))
	_put("gantry", o + Vector3(-20, 6, -46), E, {"cells": 10, "legs": 6})
	_put("boss_start", o + Vector3(0, 2, -28), S)
	_zone(o + Vector3(0, 0, -3), N, 1, "COLLIDER CHAMBER", [24, 32, 40], [1, 2, 3], Vector3(40, 4, 2))
	_dose(o + Vector3(-17, 0, -3.5), E)
	_dose(o + Vector3(17, 0, -45), W)
	_across("blast_door", r, 1, 1)
	var last := _join("tunnel", r, 1, {"cells": 3, "look": 4})
	_ends(last, 1)
	_finish("07_collider_chamber.tscn")


# ------------------------------------------------------------------ all of them, joined
func _full_run() -> void:
	_begin("Full run (all sections joined)", "From the front door to the beam. Try to look good doing it.")
	var prev: KitSection = null
	for f: String in ["01_cern_entrance", "02_metro", "03_laser_lab", "04_gangways", "05_grind_down", "06_hollow_mountain", "07_collider_chamber"]:
		var s := (load(KitLevel.DIR.path_join(f + ".tscn")) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as KitSection
		_root.add_child(s, true)
		s.owner = _root
		if prev != null:
			var target := prev.global_transform * (prev.get_snaps().back()["xf"] as Transform3D)
			s.global_transform = KitSnap.joined(target, s.get_snaps()[0]["xf"])
		prev = s
	_finish("08_full_run.tscn")


# ------------------------------------------------------------------ 9
func _splash_course() -> void:
	_begin("Splash course", "Staff fitness course. Slide under the arms. Do not get wet.")
	var crater := _put("room", Vector3.ZERO, N, {"width": 14, "depth": 20, "height": 14, "look": 2, "ceiling": false, "pit_start": 3, "pit_cells": 14})
	_put("player_start", Vector3(0, 0, -4))
	_put("water", Vector3(0, -2.5, -40), N, {"width": 14, "depth": 14})
	# 1: the big spinning deck, two laser arms
	_put("gantry", Vector3(0, 0, -12), N, {"cells": 1, "legs": 4, "rails_ends": false})
	_put("spinner", Vector3(0, 0, -24.15), N, {"radius": 8.2, "arms": 2, "speed_deg": 14.0, "arm_speed_deg": -42.0})
	_put("island", Vector3(0, 0, -36.4), N, {"width": 3, "depth": 2, "paint": 1})
	# 2: the plank, swinging under two hanging gates
	_put("plank", Vector3(0, 0, -52.6), N, {"radius": 12.0, "speed_deg": 18.0, "plank_width": 4.0})
	_put("gantry", Vector3(0, 0, -64.8), N, {"cells": 1, "rails_ends": false})  # landing for the far tip
	for s: float in [-1.0, 1.0]:
		_put("laser_gate" if s < 0.0 else "blade_gate", Vector3(s * 7.6, 0, -52.6), N, {"hanging": true})
		# the fast way: two grinds in a row down each side
		_put("railing", Vector3(s * 18, 0, -11), N, {"cells": 5})
		_put("island", Vector3(s * 18, 0, -36), N, {"width": 2, "depth": 2, "paint": 0 if s < 0.0 else 4})
		_put("railing", Vector3(s * 18, 0, -41), N, {"cells": 7})
		# goons on ledges all round the crater
		for z: float in [-18.0, -46.0]:
			_put("gantry", Vector3(s * 26, 2, z), N, {"cells": 3})
			_put("ledge_door", Vector3(s * 28, 2, z - 6.0), Vector3(-s, 0, 0), {"section": 1 if z > -30.0 else 2})
		_put("gantry", Vector3(s * 26, 6, -32), N, {"cells": 3})
		_put("ledge_door", Vector3(s * 28, 6, -38), Vector3(-s, 0, 0), {"section": 1})
		_put("palm", Vector3(s * 10, 0, -4))
		_put("palm", Vector3(s * 23, 0, -7), E)
		_put("palm", Vector3(s * 12, 0, -75), S)
		_put("palm", Vector3(s * 22, 0, -71))
		_put("floodlight", Vector3(s * 25, 0, -2), Vector3(-s, 0, -1.5))
		_put("floodlight", Vector3(s * 25, 0, -78), Vector3(-s, 0, 1.5))
		_door(Vector3(s * 14, 0, -80), S, 2)
	_put("rocks", Vector3(-7, 0, -71))
	_put("crates", Vector3(7, 0, -72))
	_put("element_cell", Vector3(8.8, 0, -72.4))
	_put("gas_tank", Vector3(-11, 0, -73))
	_put("checkpoint", Vector3(0, 0, -9), N, {"section": 1})
	_zone(Vector3(0, 0, -24), N, 1, "THE SPINNER", [10, 14], [0, 1], Vector3(16, 4, 16))
	_put("checkpoint", Vector3(0, 0, -35.5), N, {"section": 2})
	_zone(Vector3(0, -2, -56), N, 2, "THE PLANK", [14, 18], [1, 1], Vector3(56, 8, 48))
	_dose(Vector3(20.5, 0, -40), W)
	_dose(Vector3(-15, 0, -77), S)
	_across("blast_door", crater, 1, 2)
	var last := _join("cave_tunnel", crater, 1, {"cells": 2})
	_ends(last, 1)
	_finish("09_splash_course.tscn")


# ------------------------------------------------------------------ 10
func _swing_shaft() -> void:
	_begin("Magnet shaft", "Swing. Grind. Swing. The floor is a rumour.")
	var sh := {"look": 6}
	var t := _put("tunnel", Vector3.ZERO, N, {"cells": 2, "look": 6})
	_put("player_start", Vector3(0, 0, -3))
	var r := _join("shaft", t, 1, {"width": 8, "depth": 22, "height": 28, "pit_start": 2, "pit_cells": 18})
	var o := r.global_position
	var big := {"gap_cells": 3, "hook_height": 20.0, "hanger": 7.0, "look": 6}
	# ledges and what joins them: swing, swing, grind, swing, climb, swing
	_put("long_rope_gap", o + Vector3(-8, 0, -8), N, big)
	_put("gantry", o + Vector3(-8, 0, -20), N, {"cells": 2, "width": 2, "look": 6, "rails_ends": false})
	_put("long_rope_gap", o + Vector3(-4, 0, -24), E, big)
	_put("gantry", o + Vector3(12, 0, -20), N, {"cells": 2, "width": 2, "look": 6, "rails_ends": false, "rails_left": false})
	_put("railing", o + Vector3(12, 0, -27), N, {"cells": 5, "rise": -4})
	_put("gantry", o + Vector3(12, -4, -48), N, {"cells": 2, "width": 2, "look": 6, "rails_left": false, "rails_ends": false})
	_put("long_rope_gap", o + Vector3(8, -4, -52), W, big.merged({"hook_height": 22.0, "hanger": 9.0}, true))
	_put("gantry", o + Vector3(-8, -4, -48), N, {"cells": 2, "width": 2, "look": 6, "rails_right": false})
	_put("stairs", o + Vector3(-10, -4, -56), N, sh)
	_put("gantry", o + Vector3(-10, 0, -64), N, {"cells": 1, "look": 6})
	_put("long_rope_gap", o + Vector3(-10, 0, -68), N, big)
	# gantries of goons, on both walls and right across
	for e: Array in [[-1.0, 8.0, -10.0, 1], [1.0, 6.0, -16.0, 1], [-1.0, 6.0, -34.0, 1], [1.0, 10.0, -34.0, 1], [-1.0, 4.0, -60.0, 2], [1.0, 4.0, -60.0, 2], [1.0, 8.0, -70.0, 2]]:
		var s: float = e[0]
		_put("gantry", o + Vector3(s * 14, e[1], float(e[2]) + 6.0), N, {"cells": 3, "look": 6})
		_put("ledge_door", o + Vector3(s * 16, e[1], e[2]), Vector3(-s, 0, 0), {"section": e[3]})
	for e: Array in [[12.0, -40.0, 1], [8.0, -76.0, 2]]:
		_put("gantry", o + Vector3(-16, e[0], e[1]), E, {"cells": 8, "look": 6})
		for s: float in [-1.0, 1.0]:
			_put("ledge_door", o + Vector3(s * 16, e[0], e[1]), Vector3(-s, 0, 0), {"section": e[2]})
	_put("checkpoint", o + Vector3(-7, 0, -5), N, {"section": 1})
	_zone(o + Vector3(0, 0, -3), N, 1, "MAGNET SHAFT", [14, 18], [0, 1], Vector3(32, 4, 4))
	_put("checkpoint", o + Vector3(12, -4, -52), W, {"section": 2})
	_zone(o + Vector3(0, -6, -66), N, 2, "THE FAR SIDE", [16, 20], [1, 1], Vector3(32, 14, 44))
	for s: float in [-1.0, 1.0]:
		_door(o + Vector3(s * 10, 0, -88), S, 2)
	_put("element_cell", o + Vector3(13, 0, -22))
	_put("element_cell", o + Vector3(6, 0, -86))
	_dose(o + Vector3(13.5, 0, -5), W)
	_dose(o + Vector3(-13.5, 0, -85), E)
	_across("blast_door", r, 1, 2)
	var last := _join("tunnel", r, 1, {"cells": 2, "look": 6})
	_ends(last, 1)
	_finish("10_magnet_shaft.tscn")


# ------------------------------------------------------------------ 11
func _throne_room() -> void:
	_begin("Throne room", "He has a throne. In a research facility. Ruin it.")
	var h := _put("hex_hall", Vector3.ZERO, N, {"cells": 7})
	_put("player_start", Vector3(0, 0.1, -3))
	var hall := _join("throne_hall", h, 1)
	var o := hall.global_position
	_zone(o + Vector3(0, 4, -4), N, 1, "THE THRONE ROOM", [18, 26, 34], [1, 2, 4], Vector3(48, 4, 7))
	for s: float in [-1.0, 1.0]:
		_door(o + Vector3(s * 16, 4, 0), N, 1)
		_door(o + Vector3(s * 19, 0, -8), N, 1)
		_door(o + Vector3(s * 24, 0, -12.5), Vector3(-s, 0, 0), 1)
		_put("console", o + Vector3(s * 13, 0, -32), Vector3(s, 0, 1))
		_put("console", o + Vector3(s * 5.5, 0, -18), S)
		_put("element_cell", o + Vector3(s * 20.5, 0, -24))
		_put("cryo_tank", o + Vector3(s * 20, 0, -38))
		_put("element_cell", o + Vector3(s * 13.5, 0, -47))
	_dose(o + Vector3(21.5, 4, -2.5), W)
	_dose(o + Vector3(-21, 0, -44), E)
	_across("blast_door", hall, 1, 1)
	_across("blast_door", hall, 2, 1)
	var last := _join("tunnel", hall, 2, {"cells": 2, "look": 7})
	_ends(last, 1)
	_finish("11_throne_room.tscn")
