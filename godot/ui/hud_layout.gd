class_name HudLayout
extends RefCounted
## Which HUD pieces can be moved, and where each one sits by design (page units, 900 high).
## A player's own placement is an offset and a scale on top of that, kept per seat in
## Settings. With nothing moved the HUD is exactly the designed one (decisions log #71).
## The crosshair, reload rail and kill marks stay on the aim point.

const PIECES := {
	"health": "HEALTH",
	"steroids": "STEROIDS",
	"combo": "AURA, MULTIPLIER, MEDALS",
	"ammo": "GUN AND BELT",
	"hostiles": "HOSTILES",
	"wave": "WAVE",
	"pa": "LOUDSPEAKER",
	"callout": "MEDAL CALLOUT",
	"messages": "MESSAGES",
	"controls": "CONTROLS LIST",
}
const SCALE_MIN := 0.5
const SCALE_MAX := 1.6


## Designed place of a piece on a page of this size.
static func home(id: String, page: Vector2) -> Rect2:
	match id:
		"health": return Rect2(page.x * 0.5 - 231, 28, 462, 54)
		"steroids": return Rect2(34, 28, 302, 54)
		"combo": return Rect2(34, page.y - 400, 252, 392)
		"ammo": return Rect2(page.x - 376, page.y - 186, 340, 156)
		"hostiles": return Rect2(page.x - 306, 30, 260, 36)
		"wave": return Rect2(page.x * 0.5 - 220, 86, 440, 28)
		"pa": return Rect2(page.x * 0.2, 120, page.x * 0.6, 50)
		"callout": return Rect2(page.x * 0.5 - 400, 144, 800, 96)
		"messages": return Rect2(page.x * 0.5 - 370, 706, 740, 110)
		"controls": return Rect2(36, 150, 360, 190)
	return Rect2(Vector2.ZERO, page)


## Where it ends up for this seat. A moved piece is always kept whole on the page.
static func placed(id: String, seat: int, page: Vector2) -> Rect2:
	var d := Settings.hud_piece(seat, id)
	var r := home(id, page)
	var offset: Vector2 = d["offset"]
	var s := clampf(float(d["scale"]), SCALE_MIN, SCALE_MAX)
	if offset == Vector2.ZERO and is_equal_approx(s, 1.0):
		return r
	var out := Rect2(r.get_center() + offset - r.size * s * 0.5, r.size * s)
	out.position = out.position.clamp(Vector2.ZERO, (page - out.size).max(Vector2.ZERO))
	return out


## Moves a page-sized holder so what it draws lands in placed(). k = pixels per page unit.
static func apply(holder: Control, id: String, seat: int, page: Vector2, k: float = 1.0) -> void:
	var from := home(id, page)
	var to := placed(id, seat, page)
	var s := to.size.x / from.size.x
	holder.size = page * k
	holder.pivot_offset = Vector2.ZERO
	holder.scale = Vector2.ONE * s
	holder.position = (to.position - from.position * s) * k
