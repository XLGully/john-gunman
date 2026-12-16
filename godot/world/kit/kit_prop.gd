@tool
class_name KitProp
extends KitPiece
## Cover and set dressing.

enum Kind { CRATES, DESK, PILLAR, CONSOLE, TRAIN, HELIPAD, HELICOPTER, FLOODLIGHT, CRYSTALS, SIGN, ROCKS, PIPE_STACK, PALM }

@export var kind: Kind = Kind.CRATES:
	set(v):
		kind = v
		queue_rebuild()
## Height in metres (pillar).
@export_range(2, 28, 1) var height: int = 8:
	set(v):
		height = v
		queue_rebuild()
## Words (sign). It reads from its +Z side.
@export_multiline var text: String = "RESTRICTED AREA":
	set(v):
		text = v
		queue_rebuild()


func _build() -> void:
	match kind:
		Kind.PALM:
			_palm()
		Kind.CRATES:
			_crate(Vector3(0, 0.6, 0), Vector3(2.2, 1.2, 1.4), 0.0)
			_crate(Vector3(1.7, 0.45, 0.5), Vector3(0.9, 0.9, 0.9), 0.4)
			_crate(Vector3(-0.3, 1.55, 0), Vector3(1.1, 0.7, 1.0), 0.2)
		Kind.DESK:
			_box(Vector3(0, 0.55, 0), Vector3(6, 1.1, 0.9), "panel")
			_box(Vector3(0, 1.15, 0.1), Vector3(6.4, 0.1, 1.3), "trim")
			_box(Vector3(0, 0.6, 0.47), Vector3(5.6, 0.1, 0.05), "glow", false)
			for x: float in [-1.8, 1.8]:
				_box(Vector3(x, 1.5, -0.1), Vector3(0.8, 0.55, 0.1), "dark", false)
				_box(Vector3(x, 1.5, -0.16), Vector3(0.7, 0.45, 0.02), "crystal", false)
		Kind.PILLAR:
			_box(Vector3(0, height * 0.5, 0), Vector3(1.2, height, 1.2), "wall")
			for y: float in [0.3, height - 0.3]:
				_box(Vector3(0, y, 0), Vector3(1.6, 0.6, 1.6), "trim", y < 1.0)
			_box(Vector3(0, 2.2, 0), Vector3(1.24, 0.12, 1.24), "glow", false)
		Kind.CONSOLE:
			_box(Vector3(0, 0.5, 0), Vector3(2.4, 1.0, 0.9), "steel")
			_hull([Vector3(-1.2, 1, 0.45), Vector3(1.2, 1, 0.45), Vector3(1.2, 1, -0.45), Vector3(-1.2, 1, -0.45),
				Vector3(-1.2, 1.05, 0.4), Vector3(1.2, 1.05, 0.4), Vector3(1.2, 1.5, -0.45), Vector3(-1.2, 1.5, -0.45)], "trim")
			for x: float in [-0.75, 0.0, 0.75]:
				_box(Vector3(x, 1.3, 0), Vector3(0.55, 0.03, 0.4), "crystal" if x != 0.0 else "alert", false, Basis(Vector3.RIGHT, 0.5))
			_light(Vector3(0, 1.9, 0.5), Color(0.4, 0.9, 1.0), 0.5, 3.0)
		Kind.TRAIN:
			_box(Vector3(0, 2.05, -6), Vector3(2.8, 3.0, 12), "white")
			_box(Vector3(0, 1.35, -6), Vector3(2.86, 0.5, 12.04), "red", false)
			_box(Vector3(0, 0.35, -6), Vector3(2.2, 0.6, 11), "dark")
			_box(Vector3(0, 3.65, -6), Vector3(2.3, 0.25, 11.4), "steel", false)
			for i in range(5):
				for s: float in [-1.0, 1.0]:
					_box(Vector3(s * 1.41, 2.5, -1.6 - i * 2.2), Vector3(0.06, 0.9, 1.5), "glow" if i % 3 != 1 else "dark", false)
			for z: float in [0.02, -12.02]:
				_box(Vector3(0, 2.6, z), Vector3(2.2, 1.0, 0.06), "dark", false)
				for s: float in [-1.0, 1.0]:
					_box(Vector3(s * 0.9, 1.0, z), Vector3(0.35, 0.25, 0.1), "glow", false)
		Kind.HELIPAD:
			_cyl(Vector3(0, 0.03, 0), 6.5, 0.06, "panel", false, Basis.IDENTITY, 20)
			_ring(Vector3(0, 0.05, 0), 6.2, 5.7, 0.08, "hazard", Basis.IDENTITY, 20)
			for x: float in [-1.5, 1.5]:
				_box(Vector3(x, 0.07, 0), Vector3(0.7, 0.04, 4.6), "white", false)
			_box(Vector3(0, 0.07, 0), Vector3(3, 0.04, 0.7), "white", false)
			for i in range(8):
				var a := TAU * i / 8.0
				_cyl(Vector3(cos(a) * 6.8, 0.12, sin(a) * 6.8), 0.14, 0.24, "alert" if i % 2 == 0 else "glow", false, Basis.IDENTITY, 6)
		Kind.HELICOPTER:
			_box(Vector3(0, 1.75, 0.2), Vector3(2.1, 1.9, 4.2), "panel")
			_hull([Vector3(-1.05, 0.8, -1.9), Vector3(1.05, 0.8, -1.9), Vector3(0.6, 1.0, -3.5), Vector3(-0.6, 1.0, -3.5),
				Vector3(-1.05, 2.7, -1.9), Vector3(1.05, 2.7, -1.9), Vector3(0.6, 1.5, -3.5), Vector3(-0.6, 1.5, -3.5)], "dark")
			_hull([Vector3(-0.45, 1.9, 2.3), Vector3(0.45, 1.9, 2.3), Vector3(0.15, 2.2, 7.4), Vector3(-0.15, 2.2, 7.4),
				Vector3(-0.45, 2.6, 2.3), Vector3(0.45, 2.6, 2.3), Vector3(0.15, 2.5, 7.4), Vector3(-0.15, 2.5, 7.4)], "panel")
			_box(Vector3(0, 3.0, 7.1), Vector3(0.12, 1.6, 0.8), "red", false)
			_box(Vector3(0.2, 3.0, 7.2), Vector3(0.05, 2.0, 0.14), "dark", false, Basis(Vector3.RIGHT, 0.6))
			_cyl(Vector3(0, 3.0, 0.3), 0.18, 0.7, "steel")
			for k in range(2):
				_box(Vector3(0, 3.35, 0.3), Vector3(0.32, 0.05, 11.0), "dark", false, Basis(Vector3.UP, 0.5 + k * PI * 0.5))
			for s: float in [-1.0, 1.0]:
				_box(Vector3(s * 1.25, 0.2, 0.2), Vector3(0.12, 0.12, 4.6), "steel", false)
				for z: float in [-1.0, 1.4]:
					_box(Vector3(s * 1.15, 0.55, z), Vector3(0.1, 0.75, 0.1), "steel", false)
				_box(Vector3(s * 1.07, 1.9, 0.4), Vector3(0.04, 1.2, 1.5), "dark", false)
		Kind.FLOODLIGHT:
			_box(Vector3(0, 3, 0), Vector3(0.2, 6, 0.2), "steel")
			_box(Vector3(0, 6.1, 0), Vector3(2.0, 0.9, 0.4), "dark", false)
			_box(Vector3(0, 6.1, -0.23), Vector3(1.8, 0.7, 0.04), "glow", false)
			_light(Vector3(0, 5.6, -2.0), KitTheme.glow_color(look), 2.4, 16.0)
		Kind.CRYSTALS:
			for i in range(6):
				var a := TAU * i / 6.0 + hash01(i, 1)
				var h := 0.8 + hash01(i, 2) * 2.2
				var b := Basis(Vector3(cos(a), 0, sin(a)), 0.15 + hash01(i, 3) * 0.5)
				_cyl(Vector3(sin(a) * 0.5, h * 0.4, -cos(a) * 0.5), 0.28, h, "crystal" if i % 2 == 0 else "cryo_glass", false, b, 5, 0.02)
			_box(Vector3(0, 0.6, 0), Vector3(1.4, 1.2, 1.4), "")
			_light(Vector3(0, 1.8, 0), Color(0.3, 0.9, 1.0), 1.8, 9.0)
		Kind.SIGN:
			var lines := text.split("\n").size()
			_box(Vector3.ZERO, Vector3(4.2, 0.5 + 0.5 * lines, 0.12), "dark", false)
			_label(Vector3(0, 0, 0.08), text, 0.0, 56)
		Kind.ROCKS:
			for i in range(4):
				var r := 0.5 + hash01(i, 7) * 0.7
				_cyl(Vector3((hash01(i, 8) - 0.5) * 2.6, r * 0.6, (hash01(i, 9) - 0.5) * 1.6), r, r * 1.4, "wall", true,
					Basis(Vector3(1, 0, 0.5).normalized(), (hash01(i, 10) - 0.5) * 0.5), 6, r * 0.55)
		Kind.PIPE_STACK:
			for p: Vector2 in [Vector2(-0.8, 0.4), Vector2(0, 0.4), Vector2(0.8, 0.4), Vector2(-0.4, 1.1), Vector2(0.4, 1.1)]:
				_ring(Vector3(p.x, p.y, 0), 0.4, 0.3, 4.0, "blue" if p.y > 1.0 else "steel", Basis(Vector3.RIGHT, PI * 0.5), 10, "dark")
			_box(Vector3(0, 0.7, 0), Vector3(2.3, 1.4, 4.0), "")


func _palm() -> void:
	for i in range(6):
		_cyl(Vector3(0.05 * i * i * 0.5, 0.4 + i * 0.8, 0), 0.24 - i * 0.015, 0.85, "wood", i < 3, Basis(Vector3(0, 0, 1), -0.05 * i), 6, 0.2 - i * 0.015)
	var top := Vector3(0.65, 5.0, 0)
	for i in range(8):
		var d := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0))
		var s := d.cross(Vector3.UP) * 0.38
		var mid := top + d * 1.3 + Vector3.UP * 0.45
		var tip := top + d * 2.7 - Vector3.UP * 0.7
		for up: Vector3 in [Vector3.UP, Vector3.DOWN]:
			_quad(top, mid - s, tip, mid + s, "leaf", up)


func _crate(c: Vector3, s: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	_box(c, s, "crate", true, b)
	for y: float in [-0.5, 0.5]:
		_box(c + Vector3(0, y * (s.y - 0.12), 0), Vector3(s.x + 0.05, 0.12, s.z + 0.05), "trim", false, b)
