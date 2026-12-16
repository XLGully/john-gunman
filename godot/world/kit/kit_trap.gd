@tool
class_name KitTrap
extends KitPiece
## Knee-slide hazard across an 8 m tunnel. Lasers or spinning saw blades fill the space above
## waist height: slide under (C) or get hurt and thrown back. Henchmen know where to duck.
## The moving parts and the damage live in runtime/trap_zone.gd; numbers in tuning "traps".

enum Kind { LASERS, BLADES }

@export var kind: Kind = Kind.LASERS:
	set(v):
		kind = v
		queue_rebuild()


## Hang it from above instead of standing on posts (over moving platforms).
@export var hanging: bool = false:
	set(v):
		hanging = v
		queue_rebuild()


func _build() -> void:
	for s: float in [-1.0, 1.0]:
		if hanging:
			_box(Vector3(s * 3.8, 2.55, 0), Vector3(0.4, 2.7, 0.7), "trim", false)
			_box(Vector3(s * 3.8, 10.0, 0), Vector3(0.15, 12.0, 0.15), "steel", false)
		else:
			_box(Vector3(s * 3.8, 1.9, 0), Vector3(0.4, 3.8, 0.7), "trim", false)
		_box(Vector3(s * 3.57, 2.5, 0), Vector3(0.1, 2.4, 0.3), "hazard", false)
		if kind == Kind.LASERS:
			for y in TrapZone.LASER_HEIGHTS:
				_box(Vector3(s * 3.5, y, 0), Vector3(0.2, 0.16, 0.22), "alert", false)
	_box(Vector3(0, 3.95, 0), Vector3(8, 0.3, 0.7), "trim", false)
	for x in range(0 if hanging else 8):
		_box(Vector3(x - 3.5, 0.015, 0), Vector3(0.5, 0.02, 1.2), "hazard", false)
	for s: float in [-1.0, 1.0]:
		_label(Vector3(0, 4.45, s * 0.4), "SLIDE", 0.0 if s > 0.0 else PI, 90, Color(1.0, 0.35, 0.2))
	if not previewing():
		return
	if kind == Kind.LASERS:
		for y in TrapZone.LASER_HEIGHTS:
			_box(Vector3(0, y, 0), Vector3(7, 0.05, 0.05), "laser", false)
	else:
		for x in TrapZone.BLADE_X:
			_cyl(Vector3(x, TrapZone.BLADE_Y, 0), TrapZone.BLADE_R, 0.06, "steel", false, Basis(Vector3.RIGHT, PI * 0.5), 14)
