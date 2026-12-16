@tool
class_name KitSnap
extends RefCounted
## Joins kit pieces together. Two openings connect when they sit in the same place and face
## opposite ways. Used by the editor plugin, the level loader and the example builder.

## Which opening kinds can meet.
const FITS := {"tunnel": ["tunnel", "hex"], "hex": ["hex", "tunnel"], "deck": ["deck"], "section": ["section"]}


static func pieces(root: Node) -> Array[KitPiece]:
	var out: Array[KitPiece] = []
	_collect(root, out)
	return out


static func _collect(n: Node, out: Array[KitPiece]) -> void:
	if n is KitPiece:
		out.append(n)
	for c in n.get_children():
		_collect(c, out)


## World transform that puts an item's opening `local` face to face with `target` (world).
static func joined(target: Transform3D, local: Transform3D) -> Transform3D:
	return (target * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * local.affine_inverse()).orthonormalized()


## Works out what is joined to what. Rebuilds the pieces that changed (all of them when
## `all` is on). Returns how many openings are joined.
static func refresh(root: Node, all: bool = false) -> int:
	var list := pieces(root)
	var cells: Dictionary = {}
	var states: Array[PackedInt32Array] = []
	for i in range(list.size()):
		var snaps := list[i].get_snaps()
		var st := PackedInt32Array()
		st.resize(snaps.size())
		states.append(st)
		for k in range(snaps.size()):
			var w := list[i].global_transform * (snaps[k]["xf"] as Transform3D)
			var key := Vector3i((w.origin * 2.0).round())
			if not cells.has(key):
				cells[key] = []
			(cells[key] as Array).append([i, k, -w.basis.z, snaps[k]["kind"]])
	var count := 0
	for key: Vector3i in cells:
		var group: Array = cells[key]
		for a: Array in group:
			for b: Array in group:
				if a[0] != b[0] and (a[2] as Vector3).dot(b[2]) < -0.9 and (FITS[a[3]] as Array).has(b[3]):
					if states[a[0]][a[1]] == KitPiece.FREE:
						count += 1
					if a[3] == b[3]:
						states[a[0]][a[1]] = KitPiece.JOINED
					elif states[a[0]][a[1]] == KitPiece.FREE:
						states[a[0]][a[1]] = KitPiece.JOINED_OTHER_KIND
	for i in range(list.size()):
		if all or list[i].snap_state != states[i]:
			list[i].snap_state = states[i]
			list[i].rebuild()
	return count


## Openings of a piece, or the in / out markers of a whole section.
static func snaps_of(n: Node3D) -> Array[Dictionary]:
	if n is KitPiece:
		return (n as KitPiece).get_snaps()
	if n is KitSection:
		return (n as KitSection).get_snaps()
	return []


## For placing things: a whole section also fits straight onto a tunnel opening.
static func meets(a: String, b: String) -> bool:
	return (FITS[a] as Array).has(b) or (a == "section" and b != "deck") or (b == "section" and a != "deck")


## Moves `item` so the closest pair of matching openings between it and anything else under
## `root` meets, if they are within `reach` metres. Returns the new transform, or null.
static func find_snap(root: Node, item: Node3D, reach: float) -> Variant:
	var mine := snaps_of(item)
	if mine.is_empty():
		return null
	var others: Array[Node3D] = []
	_collect_items(root, item, others)
	var best: Variant = null
	var best_score := INF
	for o in others:
		for t in snaps_of(o):
			var tw := o.global_transform * (t["xf"] as Transform3D)
			for m in mine:
				if not meets(m["kind"], t["kind"]):
					continue
				var mw := item.global_transform * (m["xf"] as Transform3D)
				var d := mw.origin.distance_to(tw.origin)
				if d > reach:
					continue
				# prefer the opening that already faces the right way
				var score := d + (1.0 + (-mw.basis.z).dot(-tw.basis.z)) * 1.5
				if score < best_score:
					best_score = score
					best = joined(tw, m["xf"])
	return best


static func _collect_items(n: Node, skip: Node, out: Array[Node3D]) -> void:
	if n == skip:
		return
	if n is KitPiece or (n is KitSection and n.get_parent() is KitSection):
		out.append(n)
	if not (n is KitSection and not out.is_empty() and out.back() == n):
		for c in n.get_children():
			_collect_items(c, skip, out)


## Plain-language list of what would stop a level from working. Empty = good to play.
static func problems(root: Node) -> PackedStringArray:
	var out := PackedStringArray()
	var starts := 0
	var boss := false
	var zones: Dictionary = {}
	var doors: Dictionary = {}
	var lowest := INF
	for p in pieces(root):
		lowest = minf(lowest, p.global_position.y)
		var m := p as KitMarker
		if m == null:
			continue
		var owner_section := KitSection.of(m)
		var key := "%d/%d" % [owner_section.get_instance_id() if owner_section != null else 0, m.section]
		match m.kind:
			KitMarker.Kind.PLAYER_START:
				starts += 1
			KitMarker.Kind.BOSS_START:
				boss = true
			KitMarker.Kind.WAVE_ZONE:
				if zones.has(key):
					out.append("Two fight zones are both number %d. Give each its own number." % m.section)
				zones[key] = m
			KitMarker.Kind.ENEMY_DOOR:
				doors[key] = true
	if starts == 0:
		out.append("No Player Start. Add one from Gameplay.")
	if zones.is_empty():
		out.append("No Fight Zone, so nothing will attack. Add one from Gameplay.")
	for key: String in zones:
		if not doors.has(key):
			var z: KitMarker = zones[key]
			out.append("Fight %d (%s) has no Enemy Door with number %d." % [z.section, z.zone_name, z.section])
	for key: String in doors:
		if not zones.has(key):
			out.append("An Enemy Door is set to fight %s, but there is no zone with that number." % key.get_slice("/", 1))
	if lowest < -20.0:
		out.append("Something sits below -20 m. Players are sent back to the checkpoint at -25 m, so raise the level.")
	if boss and zones.is_empty():
		out.append("The boss appears after the last fight, so he needs at least one Fight Zone.")
	return out
