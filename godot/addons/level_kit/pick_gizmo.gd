@tool
extends EditorNode3DGizmoPlugin
## Lets you click a kit piece anywhere on its surface to select it, and draws a small blue
## tick on every opening that is still free.


func _init() -> void:
	create_material("free", Color(0.3, 0.7, 1.0), false, true)


func _get_gizmo_name() -> String:
	return "Level Kit openings"


func _has_gizmo(node: Node3D) -> bool:
	return node is KitPiece


func _redraw(gizmo: EditorNode3DGizmo) -> void:
	gizmo.clear()
	var p := gizmo.get_node_3d() as KitPiece
	if p == null or p.mesh == null:
		return
	gizmo.add_collision_triangles(p.mesh.generate_triangle_mesh())
	var lines := PackedVector3Array()
	var snaps := p.get_snaps()
	for i in range(snaps.size()):
		if p.state(i) != KitPiece.FREE or (snaps[i]["kind"] == "deck" and p is KitRoom):
			continue
		var xf: Transform3D = snaps[i]["xf"]
		lines.append_array([xf * Vector3(-0.8, 0.2, 0), xf * Vector3(0, 0.2, -1.0), xf * Vector3(0, 0.2, -1.0), xf * Vector3(0.8, 0.2, 0)])
	if not lines.is_empty():
		gizmo.add_lines(lines, get_material("free", gizmo))
