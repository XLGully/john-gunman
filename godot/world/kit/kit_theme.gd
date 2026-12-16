@tool
class_name KitTheme
extends RefCounted
## Shared flat-colour materials for the level kit, one palette per look.
## Change a colour here and every piece with that look follows.

enum Look { FACILITY, METRO, CAVE, EXTERIOR, COLLIDER, WHITE, SHAFT, THRONE }

const PALETTES := {
	Look.FACILITY: {"floor": Color(0.2, 0.22, 0.25), "wall": Color(0.38, 0.41, 0.46), "ceiling": Color(0.24, 0.26, 0.3),
		"trim": Color(0.28, 0.31, 0.36), "panel": Color(0.16, 0.18, 0.23), "glow": Color(0.85, 0.93, 1.0)},
	Look.METRO: {"floor": Color(0.24, 0.23, 0.22), "wall": Color(0.62, 0.58, 0.47), "ceiling": Color(0.3, 0.29, 0.27),
		"trim": Color(0.3, 0.14, 0.11), "panel": Color(0.17, 0.2, 0.19), "glow": Color(1.0, 0.88, 0.62)},
	Look.CAVE: {"floor": Color(0.23, 0.19, 0.17), "wall": Color(0.36, 0.29, 0.25), "ceiling": Color(0.27, 0.22, 0.2),
		"trim": Color(0.35, 0.25, 0.15), "panel": Color(0.2, 0.16, 0.14), "glow": Color(1.0, 0.62, 0.28)},
	Look.EXTERIOR: {"floor": Color(0.2, 0.22, 0.28), "wall": Color(0.46, 0.46, 0.47), "ceiling": Color(0.4, 0.41, 0.43),
		"trim": Color(0.72, 0.73, 0.75), "panel": Color(0.22, 0.3, 0.2), "glow": Color(1.0, 0.75, 0.45)},
	Look.COLLIDER: {"floor": Color(0.13, 0.15, 0.18), "wall": Color(0.24, 0.29, 0.33), "ceiling": Color(0.15, 0.18, 0.21),
		"trim": Color(0.34, 0.39, 0.43), "panel": Color(0.1, 0.12, 0.15), "glow": Color(0.45, 1.0, 0.85)},
	Look.WHITE: {"floor": Color(0.13, 0.13, 0.15), "wall": Color(0.8, 0.82, 0.84), "ceiling": Color(0.74, 0.76, 0.79),
		"trim": Color(0.88, 0.89, 0.9), "panel": Color(0.66, 0.69, 0.73), "glow": Color(0.95, 0.98, 1.0)},
	Look.SHAFT: {"floor": Color(0.15, 0.17, 0.3), "wall": Color(0.15, 0.17, 0.36), "ceiling": Color(0.1, 0.11, 0.24),
		"trim": Color(0.21, 0.24, 0.46), "panel": Color(0.09, 0.1, 0.25), "glow": Color(0.9, 0.86, 1.0)},
	Look.THRONE: {"floor": Color(0.17, 0.17, 0.18), "wall": Color(0.16, 0.2, 0.24), "ceiling": Color(0.1, 0.1, 0.12),
		"trim": Color(0.13, 0.13, 0.15), "panel": Color(0.11, 0.17, 0.22), "glow": Color(1.0, 0.8, 0.5)},
}
const COMMON := {
	"dark": Color(0.035, 0.035, 0.045), "blue": Color(0.12, 0.3, 0.85), "hazard": Color(0.95, 0.75, 0.05),
	"red": Color(0.7, 0.1, 0.07), "wood": Color(0.42, 0.24, 0.14), "crate": Color(0.45, 0.36, 0.22),
	"grate": Color(0.25, 0.28, 0.33), "steel": Color(0.5, 0.54, 0.6), "white": Color(0.8, 0.82, 0.84),
	"paint_green": Color(0.2, 0.62, 0.32), "paint_pink": Color(0.9, 0.35, 0.5), "paint_white": Color(0.85, 0.85, 0.82),
	"paint_blue": Color(0.2, 0.42, 0.75), "paint_orange": Color(0.92, 0.45, 0.12), "leaf": Color(0.16, 0.42, 0.15),
	"rail": Color(0.95, 0.8, 0.15), "rope": Color(0.55, 0.42, 0.25), "rubber": Color(0.08, 0.08, 0.09),
}
## Far scenery: drawn through the fog.
const SCENERY := ["night", "ridge", "star"]
const METAL := ["grate", "steel", "rail", "blue"]
## Unshaded, glowing.
const GLOWS := {
	"laser": Color(1.0, 0.08, 0.05), "ember": Color(1.0, 0.42, 0.12), "beam": Color(0.45, 1.0, 0.8),
	"acid": Color(0.35, 1.0, 0.25), "cryo": Color(0.45, 0.8, 1.0), "gas": Color(1.0, 0.55, 0.15),
	"element": Color(0.85, 0.3, 1.0), "crystal": Color(0.3, 0.9, 1.0), "marker": Color(0.3, 1.0, 0.45),
	"night": Color(0.008, 0.01, 0.035), "ridge": Color(0.06, 0.075, 0.14),
	"alert": Color(1.0, 0.2, 0.1), "cool": Color(0.5, 0.85, 1.0), "star": Color(0.75, 0.8, 1.0),
}
## Unshaded, see-through.
const CLEAR := {
	"glass": Color(0.7, 0.9, 1.0, 0.16), "window": Color(0.5, 0.7, 1.0, 0.04), "water": Color(0.06, 0.36, 0.42, 0.82), "foam": Color(0.5, 0.9, 0.9, 0.25), "shaft": Color(0.5, 1.0, 0.9, 0.07), "zone": Color(0.3, 1.0, 0.45, 0.14),
	"acid_glass": Color(0.35, 1.0, 0.3, 0.5), "cryo_glass": Color(0.45, 0.8, 1.0, 0.5),
	"gas_glass": Color(1.0, 0.6, 0.2, 0.4), "element_glass": Color(0.85, 0.35, 1.0, 0.45),
}

static var _cache: Dictionary = {}


static func glow_color(look: int) -> Color:
	return PALETTES[look]["glow"]


static func mat(look: int, key: String) -> StandardMaterial3D:
	var id := "%d/%s" % [look, key]
	if _cache.has(id):
		return _cache[id]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	var pal: Dictionary = PALETTES[look]
	if key == "glow" or GLOWS.has(key):
		var c: Color = pal["glow"] if key == "glow" else GLOWS[key]
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.6
		if SCENERY.has(key):
			m.disable_fog = true
			m.emission_enabled = key == "star"
	elif CLEAR.has(key):
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = CLEAR[key]
	else:
		m.albedo_color = pal[key] if pal.has(key) else COMMON.get(key, Color.MAGENTA)
		m.roughness = 0.85
		if METAL.has(key):
			m.metallic = 0.5
			m.roughness = 0.5
	_cache[id] = m
	return m
