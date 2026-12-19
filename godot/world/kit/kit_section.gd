@tool
class_name KitSection
extends Node3D
## Root of a kit level. Save the scene in res://world/kit/levels/ and it shows up in the
## game's level picker. The number at the front of the file name (09_my_level.tscn) is the level's
## number everywhere; leave it out of the title. Press F6 (Run Current Scene) to play the one you are editing.
##
## Whole sections also join together: drop saved sections into a new level and they connect
## Section Out to Section In. Fight numbers start again at 1 in each, the game adds them up.

@export var title: String = "My level"
## Line shown when the level starts.
@export var intro_text: String = "Walk in. Hold the trigger. Be cool."


## A level's number, from the front of its file name. 0 when it has none.
static func number_of(path: String) -> int:
	var head := path.get_file().get_slice("_", 0)
	return head.to_int() if head.is_valid_int() else 0


## How a level is written wherever levels are listed: "09  Splash course".
static func label(number: int, title_: String) -> String:
	return "%02d  %s" % [number, title_] if number > 0 else title_


func _ready() -> void:
	if Engine.is_editor_hint() or get_tree().current_scene != self:
		return
	# run on its own (F6): hand over to the real game with this level picked
	RunState.level_id = scene_file_path
	get_tree().change_scene_to_file.call_deferred("res://main.tscn")


func get_snaps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in KitSnap.pieces(self):
		var m := p as KitMarker
		if m != null and KitSection.of(m) == self and (m.kind == KitMarker.Kind.SECTION_IN or m.kind == KitMarker.Kind.SECTION_OUT):
			var xf := m.transform  # relative to this root, also before it is in the tree
			var up := m.get_parent()
			while up != null and up != self:
				if up is Node3D:
					xf = (up as Node3D).transform * xf
				up = up.get_parent()
			out.append({"xf": xf, "kind": "section"})
	return out


## The section a node belongs to (nearest KitSection above it).
static func of(n: Node) -> KitSection:
	var p := n.get_parent()
	while p != null and not p is KitSection:
		p = p.get_parent()
	return p as KitSection
