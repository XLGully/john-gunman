@tool
class_name KitSpinner
extends KitPiece
## Rotating platform you ride. A round deck, or a long plank that swings from bank to bank
## like a clock hand. Laser or blade arms can sweep round above it at neck height: knee slide
## under them (C) or get knocked off. The origin is the pivot, level with the deck.
## The moving half is runtime/spinner_body.gd; hit numbers in tuning "spinner" and "traps".

enum Shape { DISC, PLANK }

@export var shape: Shape = Shape.DISC:
	set(v):
		shape = v
		queue_rebuild()
## Disc radius, or half the plank's length, in metres.
@export_range(3.0, 20.0, 0.1) var radius: float = 8.0:
	set(v):
		radius = v
		queue_rebuild()
## Plank width in metres.
@export_range(2.0, 6.0, 0.5) var plank_width: float = 3.0:
	set(v):
		plank_width = v
		queue_rebuild()
## Deck speed in degrees per second (negative = the other way).
@export_range(-60.0, 60.0, 1.0) var speed_deg: float = 12.0
## Which way a plank points at the start, in degrees.
@export_range(0.0, 180.0, 15.0) var start_deg: float = 0.0:
	set(v):
		start_deg = v
		queue_rebuild()
@export_group("Arms")
@export_range(0, 4) var arms: int = 0:
	set(v):
		arms = v
		queue_rebuild()
@export_range(-120.0, 120.0, 1.0) var arm_speed_deg: float = -50.0
## Saw blades along the arms instead of lasers.
@export var blades: bool = false:
	set(v):
		blades = v
		queue_rebuild()
@export_group("")
## How far the base goes down in metres.
@export_range(1, 24, 1) var drop: int = 4:
	set(v):
		drop = v
		queue_rebuild()

const THICK := 0.5


func _build() -> void:
	# fixed base: a stepped pyramid the deck turns on
	var r := minf(radius * 0.5, 4.0)
	_cyl(Vector3(0, -THICK - 0.2 - (drop - 0.7) * 0.5, 0), r, drop - 0.7, "paint_blue", true, Basis.IDENTITY, 4, r * 0.45)
	_cyl(Vector3(0, -THICK - 0.1, 0), r * 0.4, 0.2, "steel", false, Basis.IDENTITY, 12)
	if previewing():
		build_deck(self, self)
		build_arms(self, self)


## The turning deck, drawn into any KitPiece (the preview, or the live body's mesh).
static func build_deck(p: KitPiece, s: KitSpinner) -> void:
	if s.shape == Shape.DISC:
		p._cyl(Vector3(0, -THICK * 0.5, 0), s.radius, THICK, "paint_white", false, Basis.IDENTITY, 24)
		for i in range(12):  # wedges, so you can see it turn
			if i % 2 == 0:
				var a := TAU * i / 12.0
				var b := TAU * (i + 1) / 12.0
				p._tri(Vector3(0, 0.01, 0), Vector3(cos(a), 0, sin(a)) * (s.radius - 0.2) + Vector3.UP * 0.01,
					Vector3(cos(b), 0, sin(b)) * (s.radius - 0.2) + Vector3.UP * 0.01, "paint_orange", Vector3.UP)
		p._ring(Vector3(0, -0.1, 0), s.radius + 0.06, s.radius - 0.3, 0.24, "hazard", Basis.IDENTITY, 24)
		return
	var b := Basis(Vector3.UP, deg_to_rad(s.start_deg))
	p._box(Vector3(0, -THICK * 0.5, 0), Vector3(s.plank_width, THICK, s.radius * 2.0), "paint_blue", false, b)
	for k in range(int(s.radius)):
		for side: float in [-1.0, 1.0]:
			p._box(b * Vector3(0, 0.01, side * (k + 0.5)), Vector3(s.plank_width - 0.3, 0.03, 0.45), "paint_white", false, b)
	for side: float in [-1.0, 1.0]:
		p._box(b * Vector3(0, -THICK * 0.5, side * (s.radius - 0.6)), Vector3(s.plank_width + 0.08, THICK + 0.06, 1.2), "paint_orange", false, b)
	p._cyl(Vector3(0, -0.1, 0), s.plank_width * 0.75, 0.26, "steel", false, Basis.IDENTITY, 12)


static func build_arms(p: KitPiece, s: KitSpinner) -> void:
	if s.arms == 0:
		return
	p._cyl(Vector3(0, 1.8, 0), 0.35, 3.6, "steel", false, Basis.IDENTITY, 8)
	p._cyl(Vector3(0, 3.7, 0), 0.5, 0.3, "alert", false, Basis.IDENTITY, 8)
	for i in range(s.arms):
		var b := Basis(Vector3.UP, TAU * i / s.arms)
		var l := s.radius - 0.4
		p._box(b * Vector3(0, 3.1, -l * 0.5), Vector3(0.22, 0.22, l), "trim", false, b)
		if s.blades:
			for k in range(int(l / 2.2)):
				var z := -1.9 - k * 2.2
				p._cyl(b * Vector3(0, 2.2, z), 0.95, 0.07, "steel", false, b * Basis(Vector3(0, 0, 1), PI * 0.5), 12)
				p._box(b * Vector3(0.12, 2.7, z), Vector3(0.1, 0.9, 0.1), "trim", false, b)
		else:
			for y: float in [1.3, 1.75, 2.2, 2.65]:
				p._box(b * Vector3(0, y, -l * 0.5), Vector3(0.06, 0.06, l), "laser", false, b)
			p._box(b * Vector3(0, 2.15, -l), Vector3(0.2, 2.1, 0.16), "trim", false, b)
