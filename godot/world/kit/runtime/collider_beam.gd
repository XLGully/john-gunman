class_name ColliderBeam
extends Node3D
## Live half of KitBeamChamber: idles as a thin flicker across the gap, then blazes along the
## whole line while the boss is being hit by the beam.

var length := 40.0
var _core: MeshInstance3D
var _light: OmniLight3D
var _t := 0.0


func _ready() -> void:
	_core = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 8
	cm.rings = 0
	_core.mesh = cm
	_core.material_override = KitTheme.mat(0, "beam")
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core.rotation.z = PI * 0.5
	add_child(_core)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.45, 1.0, 0.8)
	_light.omni_range = 18.0
	add_child(_light)


func _process(delta: float) -> void:
	_t += delta
	var hot := false
	for n in get_tree().get_nodes_in_group("boss"):
		var b := n as GeneralBoss
		if b != null and (b.stage == GeneralBoss.Stage.BEAM or b.stage == GeneralBoss.Stage.RIP):
			hot = true
	var flick := 0.7 + 0.3 * sin(_t * 41.0) * sin(_t * 17.0)
	var r := 0.3 * (0.8 + flick * 0.5) if hot else 0.025 * flick
	_core.scale = Vector3(r, length if hot else 8.0, r)
	_light.light_energy = 7.0 * flick if hot else 0.4
