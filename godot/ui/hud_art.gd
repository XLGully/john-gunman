class_name HudArt
extends RefCounted
## The look of the Orbit HUD (QD-Orbit-HUD-v2, decisions log #71): palette, font, baked art and
## drawing helpers, shared with the menus. The PNGs in ui/hud_art are baked at 2x straight
## from the design file's own vector code; sizes are its numbers on a 1600x900 page.

const FONT: FontFile = preload("res://ui/hud_art/Audiowide-Regular.ttf")
const AURA := Color("ffb535")  ## augment cards only; the HUD and menus use GOLD
const GOLD := Color("ffca55")
const HEALTH := Color("ff413e")
const DOSE := Color("90ffd3")
const SHIELD := Color("79eaff")
const HOSTILE := Color("ff786b")
const WHITE := Color("fafcff")
const HOT := Color("ff7647")      ## multiplier bar from three quarters up
const LOW := Color("ff5941")      ## nearly out of rounds
const TRACK := Color("35404d")
const INK := Color("080e17")
const EDGE := Color("050911")     ## behind every piece of text
const HEAT_MID := Color("ffce28")
const HEAT_HOT := Color("ff4525")

const M60_ART: Texture2D = preload("res://ui/hud_art/m60.png")
const LAUNCHER: Texture2D = preload("res://ui/hud_art/launcher.png")
const ROUND: Texture2D = preload("res://ui/hud_art/round_thin.png")
const PIN: Texture2D = preload("res://ui/hud_art/pin_small.png")
## The same flame baked at several heights: its base keeps its width as it grows.
const FLAMES := {12: preload("res://ui/hud_art/flame_12.png"), 25: preload("res://ui/hud_art/flame_25.png"),
	45: preload("res://ui/hud_art/flame_45.png"), 75: preload("res://ui/hud_art/flame_75.png"),
	110: preload("res://ui/hud_art/flame_110.png"), 150: preload("res://ui/hud_art/flame_150.png")}
const MEDALS := {
	5: preload("res://ui/medals/excessive_force.svg"),
	10: preload("res://ui/medals/international_incident.svg"),
	20: preload("res://ui/medals/geneva_suggestion.svg"),
	30: preload("res://ui/medals/last_action_hero.svg"),
	40: preload("res://ui/medals/singularity.svg"),
	50: preload("res://ui/medals/extinction_level_event.svg"),
}


## Colour of the multiplier: blue when low, gold at half, red at the top (k = 0..1).
static func heat(k: float) -> Color:
	return SHIELD.lerp(HEAT_MID, k * 2.0) if k < 0.5 else HEAT_MID.lerp(HEAT_HOT, k * 2.0 - 1.0)


## Baked art is 2x, so it draws at half its pixel size.
static func art(ci: CanvasItem, tex: Texture2D, at: Vector2, tint: Color = Color.WHITE) -> void:
	ci.draw_texture_rect(tex, Rect2(at, tex.get_size() * 0.5), false, tint)


## Text on a baseline, like SVG. align: 0 left, 0.5 centre, 1 right. stroke = SVG stroke-width.
static func text(ci: CanvasItem, at: Vector2, s: String, px: int, color: Color, align: float = 0.0, stroke: float = 0.0, stroke_color: Color = INK) -> void:
	var w := FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at - Vector2(w * align, 0)
	var edge := int(roundf(stroke * OUTLINE_PER_STROKE))
	ci.draw_string_outline(FONT, p + Vector2(0, 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, edge + 4, Color(0, 0, 0, 0.22 * color.a))
	if edge > 0:
		ci.draw_string_outline(FONT, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, edge, Color(stroke_color, stroke_color.a * color.a))
	ci.draw_string(FONT, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


const OUTLINE_PER_STROKE := 2.0  ## Godot outline size for an SVG stroke-width


## Hairline gauge: ink edge, grey track, flat fill cut into segments. `extra` (0..) is drawn
## in `extra_color` straight after the fill and may run past the end, which grows the track.
static func meter(ci: CanvasItem, r: Rect2, ratio: float, color: Color, segments: int = 0, extra: float = 0.0, extra_color: Color = SHIELD) -> void:
	var fill := r.size.x * clampf(ratio, 0.0, 1.0)
	var more := r.size.x * maxf(extra, 0.0)
	var w := maxf(r.size.x, fill + more)
	ci.draw_rect(Rect2(r.position - Vector2(2, 0), Vector2(w + 4, r.size.y + 4)), Color(0, 0, 0, 0.35))
	ci.draw_rect(Rect2(r.position - Vector2(2, 2), Vector2(w + 4, r.size.y + 4)), INK)
	ci.draw_rect(Rect2(r.position, Vector2(w, r.size.y)), TRACK)
	if fill > 0.0:
		ci.draw_rect(Rect2(r.position, Vector2(fill, r.size.y)), color)
	if more > 0.0:
		ci.draw_rect(Rect2(r.position + Vector2(fill, 0), Vector2(more, r.size.y)), extra_color)
	if segments > 0:
		var step := r.size.x / segments
		var x := step
		while x < w - 1.0:
			ci.draw_rect(Rect2(r.position + Vector2(x - 1.0, 0), Vector2(2, r.size.y)), INK)
			x += step


## A row of 17 flickering flames standing on `base`'s origin, about 208 units wide before its
## scale. fire 0..1 sets their height. Leaves the draw transform changed.
static func flames(ci: CanvasItem, base: Transform2D, fire: float, t: float) -> void:
	if fire <= 0.0:
		return
	for z in range(17):
		var h := fire * (75.0 + cos(z * 14.0) * 50.0 + float(z % 4) * 20.0)
		var baked := 150
		for size_h: int in FLAMES:
			if absf(size_h - h) < absf(baked - h):
				baked = size_h
		# 0.32 s each way between full size and scale(.84,.66) skewX(6deg)
		var k := 0.5 - 0.5 * cos(PI * (t + z * 0.14) / 0.32)
		var sx := lerpf(1.0, 0.84, k)
		var sy := lerpf(1.0, 0.66, k) * h / float(baked)
		var lean := tan(deg_to_rad(6.0)) * k * sx * h / float(baked)
		ci.draw_set_transform_matrix(base * Transform2D(Vector2(sx, 0), Vector2(lean, sy), Vector2(z * 13 - 104, 0)))
		art(ci, FLAMES[baked], Vector2(-30, -baked - 6))


## Cue fade: 1 -> 0.61 -> 1, eased, like the design's prompts.
static func fade(t: float, period: float = 1.9) -> float:
	return 0.805 + 0.195 * cos(TAU * t / period)
