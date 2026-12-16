@tool
class_name KitTank
extends KitPiece
## Science props that burst when shot. Each kind has its own health, blast and colour
## (tuning "science_props"), and they chain with each other and with red barrels.

enum Kind {
	LIQUID_TANK,    ## 4 m glass tank of something green
	GAS_TANK,       ## fat pressure sphere, the biggest bang
	CRYO_TANK,      ## blue coolant: henchmen caught in the cloud freeze up for a moment
	ELEMENT_CELL,   ## waist-high canister of an unstable element, goes off at a touch
}
const KEYS := ["liquid", "gas", "cryo", "element"]

@export var kind: Kind = Kind.LIQUID_TANK:
	set(v):
		kind = v
		queue_rebuild()

var burst := false


func tuning_key() -> String:
	return "science_props." + KEYS[kind]


## Collision cylinder: x = radius, y = height.
func body_size() -> Vector2:
	return [Vector2(1.2, 4.0), Vector2(1.5, 3.4), Vector2(0.9, 3.2), Vector2(0.38, 1.25)][kind]


func blast_color() -> Color:
	return KitTheme.GLOWS[["acid", "gas", "cryo", "element"][kind]]


func _build() -> void:
	var r := body_size().x
	var h := body_size().y
	var liquid: String = ["acid_glass", "gas_glass", "cryo_glass", "element_glass"][kind]
	var glow: String = ["acid", "gas", "cryo", "element"][kind]
	if burst:
		_cyl(Vector3(0, 0.2, 0), r, 0.4, "steel", false, Basis.IDENTITY, 10)
		for i in range(5):
			var a := TAU * i / 5.0
			_cyl(Vector3(cos(a) * r * 0.85, 0.6, sin(a) * r * 0.85), 0.16, 0.5 + hash01(i, kind) * 0.6, "dark", false, Basis.IDENTITY, 3, 0.0)
		if kind != Kind.GAS_TANK:
			_cyl(Vector3(0, 0.02, 0), r * 2.2, 0.03, liquid, false, Basis.IDENTITY, 9)
		return
	match kind:
		Kind.GAS_TANK:
			for i in range(4):
				var a := TAU * (i + 0.5) / 4.0
				_box(Vector3(cos(a) * 1.0, 0.5, sin(a) * 1.0), Vector3(0.25, 1.0, 0.25), "steel", false)
			for k in range(4):  # faceted sphere
				var t0 := -PI * 0.5 + PI * k / 4.0
				var t1 := t0 + PI / 4.0
				_cyl(Vector3(0, 1.9 + (sin(t0) + sin(t1)) * 0.75, 0), maxf(cos(t0) * 1.5, 0.01), (sin(t1) - sin(t0)) * 1.5,
					"red" if k == 1 or k == 2 else "white", false, Basis.IDENTITY, 10, maxf(cos(t1) * 1.5, 0.0))
			_ring(Vector3(0, 1.9, 0), 1.58, 1.4, 0.3, "hazard", Basis.IDENTITY, 10)
			_cyl(Vector3(0, 3.5, 0), 0.15, 0.4, "steel")
		Kind.ELEMENT_CELL:
			_cyl(Vector3(0, 0.12, 0), r, 0.24, "white", false, Basis.IDENTITY, 6)
			_cyl(Vector3(0, 0.62, 0), r * 0.72, 0.8, liquid, false, Basis.IDENTITY, 6)
			_cyl(Vector3(0, 0.62, 0), r * 0.32, 0.74, glow, false, Basis.IDENTITY, 5)
			_cyl(Vector3(0, 1.12, 0), r, 0.22, "white", false, Basis.IDENTITY, 6, r * 0.7)
			for i in range(3):
				var a := TAU * i / 3.0
				_box(Vector3(cos(a) * r * 0.85, 0.62, sin(a) * r * 0.85), Vector3(0.07, 0.9, 0.07), "dark", false)
		_:
			_cyl(Vector3(0, 0.3, 0), r, 0.6, "steel", false, Basis.IDENTITY, 12)
			_cyl(Vector3(0, h - 0.25, 0), r, 0.5, "steel", false, Basis.IDENTITY, 12, r * 0.75)
			_cyl(Vector3(0, h * 0.5, 0), r * 0.9, h - 1.1, "glass", false, Basis.IDENTITY, 12)
			_cyl(Vector3(0, h * 0.46, 0), r * 0.82, h - 1.5, liquid, false, Basis.IDENTITY, 12)
			for i in range(6):
				_cyl(Vector3((hash01(i, 1) - 0.5) * r, 0.9 + hash01(i, 2) * (h - 2.0), (hash01(i, 3) - 0.5) * r), 0.1, 0.2, glow, false, Basis.IDENTITY, 5)
			for i in range(4):
				var a := TAU * (i + 0.5) / 4.0
				_box(Vector3(cos(a) * r * 0.95, h * 0.5, sin(a) * r * 0.95), Vector3(0.12, h - 0.6, 0.12), "trim", false)
			_cyl(Vector3(0, h + 0.6, 0), 0.22, 1.2, "steel")
	_light(Vector3(0, h * 0.5, 0), blast_color(), 1.0 if kind != Kind.ELEMENT_CELL else 0.5, 5.0 if kind != Kind.ELEMENT_CELL else 2.5)
