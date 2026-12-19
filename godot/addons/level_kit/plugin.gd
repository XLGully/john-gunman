@tool
extends EditorPlugin
## Level Kit: a panel of pieces that click together in the 3D view.
## - Click a piece in the panel: it joins the opening marked with the orange arrow on the
##   selected piece, or lands in front of the camera if nothing is selected.
## - Drag a piece near another: it snaps on when you let go. Otherwise it lands on the grid.
## - Enemy doors jump onto the nearest wall.
## Everything goes through undo.

const SNAP_REACH := 2.5
const WALL_REACH := 3.0
const GRID := 1.0

var _dock: Control
var _gizmo: EditorNode3DGizmoPlugin
var _arrow: MeshInstance3D
var _item: Node3D                 ## the selected piece or section
var _host: Node3D                 ## what new pieces join or land in (the last one with openings)
var _opening := 0                 ## which of its openings the next piece joins
var _from := Transform3D()        ## where it was when the mouse went down
var _refresh_queued := false


func _enter_tree() -> void:
	_dock = (load("res://addons/level_kit/dock.gd") as GDScript).new()
	_dock.name = "Level Kit"
	_dock.set("plugin", self)
	add_control_to_dock(DOCK_SLOT_LEFT_UR, _dock)
	_gizmo = (load("res://addons/level_kit/pick_gizmo.gd") as GDScript).new()
	add_node_3d_gizmo_plugin(_gizmo)
	EditorInterface.get_selection().selection_changed.connect(_on_selection)
	get_undo_redo().history_changed.connect(queue_refresh)
	scene_changed.connect(_on_scene_changed)


func _exit_tree() -> void:
	_clear_arrow()
	EditorInterface.get_selection().selection_changed.disconnect(_on_selection)
	get_undo_redo().history_changed.disconnect(queue_refresh)
	scene_changed.disconnect(_on_scene_changed)
	remove_node_3d_gizmo_plugin(_gizmo)
	remove_control_from_docks(_dock)
	_dock.free()


func level() -> KitSection:
	return EditorInterface.get_edited_scene_root() as KitSection


# ------------------------------------------------------------------ selection and openings
func _handles(object: Object) -> bool:
	return object is KitPiece or object is KitSection


func _on_scene_changed(_root: Node) -> void:
	_on_selection()
	queue_refresh()


func _on_selection() -> void:
	var sel := EditorInterface.get_selection().get_selected_nodes()
	var n: Node3D = null
	if sel.size() == 1 and (sel[0] is KitPiece or (sel[0] is KitSection and sel[0] != level())):
		n = sel[0]
	_item = n
	if n == null:
		_host = null
	elif n != _host and not KitSnap.snaps_of(n).is_empty():  # a crate or trap keeps its room as host
		_host = n
		_opening = _best_opening(n)
	_place_arrow()
	_dock.call("show_selection", _host_ok(), _opening)


func _host_ok() -> Node3D:
	return _host if _host != null and is_instance_valid(_host) and _host.is_inside_tree() else null


## The first free opening that is not the way in.
func _best_opening(n: Node3D) -> int:
	if n == null:
		return 0
	var snaps := KitSnap.snaps_of(n)
	for skip_first: bool in [true, false]:
		for i in range(snaps.size()):
			if (i > 0 or not skip_first) and _is_free(n, i):
				return i
	return 0


func _is_free(n: Node3D, i: int) -> bool:
	return not n is KitPiece or (n as KitPiece).state(i) == KitPiece.FREE


func next_opening() -> void:
	if _host_ok() == null:
		return
	var count := KitSnap.snaps_of(_host).size()
	for step in range(count):
		_opening = (_opening + 1) % count
		if _is_free(_host, _opening):
			break
	_place_arrow()
	_dock.call("show_selection", _host, _opening)


func _clear_arrow() -> void:
	if _arrow != null and is_instance_valid(_arrow):
		_arrow.queue_free()
	_arrow = null


## Orange arrow on the opening the next piece will join. Never saved (it has no owner).
func _place_arrow() -> void:
	_clear_arrow()
	if _host_ok() == null:
		return
	var snaps := KitSnap.snaps_of(_host)
	if _opening >= snaps.size():
		return
	_arrow = MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(1.6, 2.2, 0.3)
	_arrow.mesh = pm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.5, 0.05)
	m.no_depth_test = true
	_arrow.material_override = m
	_host.add_child(_arrow, false, Node.INTERNAL_MODE_BACK)
	var xf: Transform3D = snaps[_opening]["xf"]
	_arrow.transform = xf * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 1.2, -1.4))


# ------------------------------------------------------------------ adding pieces
func add_piece(path: String, fight: int, look: int) -> void:
	var root := level()
	if root == null:
		_dock.call("say", "Open or make a kit level first (New level, at the top).")
		return
	if path == root.scene_file_path:
		_dock.call("say", "That is the level you are editing.")
		return
	var n := (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	if n == null:
		return
	if n is KitMarker:
		(n as KitMarker).section = fight
	elif n is KitPiece and look >= 0:
		(n as KitPiece).look = look as KitTheme.Look
	var target: Variant = null
	if _host_ok() != null:
		var from := KitSnap.snaps_of(_host)
		if _opening < from.size():
			target = _join_to(_host, from[_opening], n)
	if target == null:
		target = _in_front_of_camera(n)
	var ur := get_undo_redo()
	ur.create_action("Add %s" % n.name, UndoRedo.MERGE_DISABLE, root)
	ur.add_do_method(root, "add_child", n, true)
	ur.add_do_property(n, "owner", root)
	ur.add_do_property(n, "global_transform", target)
	ur.add_do_reference(n)
	ur.add_undo_method(root, "remove_child", n)
	ur.commit_action()
	_refresh()
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(n)
	EditorInterface.edit_node(n)


## Where a new item goes when it joins `to`. Doors and traps sit across the opening; null =
## this piece does not join that kind of opening.
func _join_to(to: Node3D, open: Dictionary, n: Node3D) -> Variant:
	var at := to.global_transform * (open["xf"] as Transform3D)
	for s in KitSnap.snaps_of(n):
		if KitSnap.meets(open["kind"], s["kind"]):
			return KitSnap.joined(at, s["xf"])
	var m := n as KitMarker
	if m != null and [KitMarker.Kind.BLAST_DOOR, KitMarker.Kind.BREACH_DOOR, KitMarker.Kind.SECTION_IN, KitMarker.Kind.SECTION_OUT].has(m.kind):
		return at
	if to is KitPiece and KitSnap.snaps_of(n).is_empty():  # traps, cover, zones: middle of the selected piece
		var snaps := (to as KitPiece).get_snaps()
		var a := to.global_transform * (snaps[0]["xf"] as Transform3D)
		var mid := (a.origin + at.origin) * 0.5 if _opening != 0 else a.origin + a.basis.z * 4.0
		var xf := Transform3D(Basis.looking_at(a.basis.z, Vector3.UP), mid)
		if m != null and m.kind == KitMarker.Kind.ENEMY_DOOR:
			var wall: Variant = _on_wall(xf, 14.0)
			return wall if wall != null else xf
		return xf
	return null


func _in_front_of_camera(n: Node3D) -> Transform3D:
	var root := level()
	if KitSnap.pieces(root).is_empty():
		return Transform3D()
	var cam := EditorInterface.get_editor_viewport_3d(0).get_camera_3d()
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var hit := _ray(from, from + dir * 200.0)
	var p: Vector3 = hit["position"] if not hit.is_empty() else from + dir * 15.0
	var yaw := snappedf(cam.global_rotation.y, PI * 0.5)
	var xf := Transform3D(Basis(Vector3.UP, yaw), p.snappedf(GRID))
	if not hit.is_empty():
		xf.origin.y = snappedf((hit["position"] as Vector3).y, 0.5)
	var m := n as KitMarker
	if m != null and m.kind == KitMarker.Kind.ENEMY_DOOR:
		var wall: Variant = _on_wall(xf)
		if wall != null:
			return wall
	return xf


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var space := level().get_world_3d().direct_space_state
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, GameConst.LAYER_WORLD)) if space != null else {}


## Nearest wall within reach, as a transform with its back to that wall.
func _on_wall(xf: Transform3D, reach: float = WALL_REACH) -> Variant:
	var best: Variant = null
	var best_d := INF
	var eye := xf.origin + Vector3.UP * 1.2
	for i in range(8):
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0)
		# start a little behind, so a door already on (or just inside) the wall still finds it
		var hit := _ray(eye - dir * 0.8, eye + dir * reach)
		if hit.is_empty() or absf((hit["normal"] as Vector3).y) > 0.2:
			continue
		var at: Vector3 = hit["position"]
		if at.distance_to(eye) < best_d:
			best_d = at.distance_to(eye)
			var nrm := Vector3(hit["normal"].x, 0, hit["normal"].z).normalized()
			best = Transform3D(Basis.looking_at(nrm, Vector3.UP), Vector3(at.x, xf.origin.y, at.z))
	return best


# ------------------------------------------------------------------ dragging
func _forward_3d_gui_input(_cam: Camera3D, event: InputEvent) -> int:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and _item != null and is_instance_valid(_item):
		if mb.pressed:
			_from = _item.global_transform
		else:
			_drop.call_deferred()
	return AFTER_GUI_INPUT_PASS


func _drop() -> void:
	if _item == null or not is_instance_valid(_item) or not _item.is_inside_tree() or _item.global_transform.is_equal_approx(_from):
		return
	snap_item(_item)
	_from = _item.global_transform


## Snap a dragged item: opening to opening, door to wall, or just onto the grid.
func snap_item(item: Node3D) -> void:
	if not bool(_dock.get("snapping")) or level() == null:
		return
	var xf := item.global_transform
	var want: Variant = KitSnap.find_snap(level(), item, SNAP_REACH)
	var m := item as KitMarker
	if want == null and m != null and m.kind == KitMarker.Kind.ENEMY_DOOR:
		want = _on_wall(xf)
	if want == null:
		var moved := not xf.origin.is_equal_approx(_from.origin)
		var yaw := snappedf(xf.basis.get_euler().y, PI / 12.0)
		want = Transform3D(Basis(Vector3.UP, yaw), xf.origin.snappedf(GRID * 0.5) if moved else xf.origin)
	_move(item, xf, want, "Snap %s" % item.name)


func _move(item: Node3D, from: Transform3D, to: Transform3D, what: String) -> void:
	if to.is_equal_approx(from):
		queue_refresh()
		return
	var ur := get_undo_redo()
	ur.create_action(what, UndoRedo.MERGE_DISABLE, level())
	ur.add_do_property(item, "global_transform", to)
	ur.add_undo_property(item, "global_transform", from)
	ur.commit_action()
	_refresh()


## Quarter turn. A joined piece turns about the opening it hangs on.
func turn() -> void:
	if _item == null:
		return
	var xf := _item.global_transform
	_move(_item, xf, Transform3D(Basis(Vector3.UP, PI * 0.5) * xf.basis, xf.origin), "Turn %s" % _item.name)
	_place_arrow()


# ------------------------------------------------------------------ keeping joins up to date
func queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	var root := level()
	if root == null or not root.is_inside_tree():
		return
	KitSnap.refresh(root)
	if not is_instance_valid(_item) or not _item.is_inside_tree():
		_item = null
	if _host_ok() != null:
		if not _is_free(_host, _opening):
			_opening = _best_opening(_host)
		_place_arrow()
	_dock.call("show_selection", _host_ok(), _opening)


# ------------------------------------------------------------------ levels
func new_level(title: String) -> void:
	var file := title.to_snake_case().validate_filename()
	var number := LAST_BUILT_IN_LEVEL + 1
	var used := false
	for f in ResourceLoader.list_directory(KitLevel_DIR):
		number = maxi(number, KitSection.number_of(f) + 1)
		var bare := f.get_basename()
		if KitSection.number_of(f) > 0:
			bare = bare.substr(bare.find("_") + 1)
		used = used or bare == file
	var path := KitLevel_DIR.path_join("%02d_%s.tscn" % [number, file])
	if file == "" or used:
		_dock.call("say", "Pick a new name: that one is empty or already used.")
		return
	var root := KitSection.new()
	root.name = title.to_pascal_case().validate_node_name()
	root.title = title
	var tunnel := _starter(root, "tunnel", Transform3D())
	_starter(root, "player_start", Transform3D(Basis(), Vector3(0, 0, -3)))
	var room := _starter(root, "room", Transform3D(Basis(), Vector3(0, 0, -12)))
	room.set("width", 5)
	room.set("depth", 5)
	_starter(root, "wave_zone", Transform3D(Basis(), Vector3(0, 0, -15)))
	_starter(root, "enemy_door", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-10, 0, -24)))
	_starter(root, "enemy_door", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(10, 0, -24)))
	tunnel.name = "Entrance"
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	var err := ResourceSaver.save(ps, path)
	if err != OK:
		_dock.call("say", "Could not save the level: %s" % error_string(err))
		return
	EditorInterface.get_resource_filesystem().scan()
	EditorInterface.open_scene_from_path(path)
	EditorInterface.set_main_screen_editor("3D")
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(level().get_node("Room"))
	_dock.call("say", "Made %s. Press F over the 3D view to look at it." % KitSection.label(number, title))


const KitLevel_DIR := "res://world/kit/levels"
const LAST_BUILT_IN_LEVEL := 15  ## 12-15 are the code-built levels in main.gd LEVELS


func _starter(root: Node3D, id: String, xf: Transform3D) -> Node3D:
	var n := (load(KitCatalog.path(id)) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	root.add_child(n, true)
	n.owner = root
	n.transform = xf
	return n


func show_ceilings(on: bool) -> void:
	KitPiece.editor_ceilings = on
	if level() != null:
		KitSnap.refresh(level(), true)


func check() -> PackedStringArray:
	var root := level()
	if root == null:
		return PackedStringArray(["Open or make a kit level first."])
	KitSnap.refresh(root)
	return KitSnap.problems(root)


func play() -> void:
	if level() == null:
		_dock.call("say", "Open or make a kit level first.")
		return
	EditorInterface.save_scene()
	EditorInterface.play_current_scene()
