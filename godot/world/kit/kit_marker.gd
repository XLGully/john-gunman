@tool
class_name KitMarker
extends KitPiece
## Gameplay pieces: where the player starts, where waves begin, the doors enemies walk out
## of, the doors that open, weapons, and the boss. The green shapes and labels only show in
## the editor; the level loader turns each marker into the real thing.

enum Kind {
	PLAYER_START,
	WAVE_ZONE,     ## walk in = this section's waves start
	ENEMY_DOOR,    ## henchmen walk out along the arrow; put its back against a wall
	BLAST_DOOR,    ## slides open once its section is cleared
	BREACH_DOOR,   ## once its section is cleared, shoot it down
	WEAPON,        ## drum grenade launcher
	BOSS_START,    ## the General waits here after the last wave of the level
	SECTION_IN,    ## where this section joins the one before
	SECTION_OUT,   ## where the next section joins on
	CHECKPOINT,    ## where players come back after a fall during this fight (else: the fight zone)
	STEROIDS,      ## small green crate: a dose of mass for every player
	AUGMENT,       ## the container with the end-of-level augment (else: just inside the last SECTION_OUT)
}

@export var kind: Kind = Kind.WAVE_ZONE:
	set(v):
		kind = v
		notify_property_list_changed()
		queue_rebuild()
## Which fight this belongs to: 1 is the first wave zone, 2 the second...
@export_range(1, 12) var section: int = 1:
	set(v):
		section = v
		queue_rebuild()
## Enemy doors only: whoever comes out stays on this ledge and shoots, instead of hunting you.
@export var hold_ledge: bool = false:
	set(v):
		hold_ledge = v
		queue_rebuild()
@export_group("Waves")
## Name shown when the fight starts.
@export var zone_name: String = "SECTION":
	set(v):
		zone_name = v
		queue_rebuild()
## Henchmen in each wave: one number per wave.
@export var henchmen: PackedInt32Array = PackedInt32Array([10, 14])
## Captains in each wave.
@export var captains: PackedInt32Array = PackedInt32Array([0, 1])
## Size of the trigger area in metres.
@export var zone_size: Vector3 = Vector3(8, 4, 2):
	set(v):
		zone_size = v
		queue_rebuild()
## Villain PA line when the fight starts (empty = none).
@export var pa_line: String = ""


func _validate_property(property: Dictionary) -> void:
	super._validate_property(property)
	if ["zone_name", "henchmen", "captains", "zone_size", "pa_line"].has(property["name"]) and kind != Kind.WAVE_ZONE:
		property["usage"] = PROPERTY_USAGE_STORAGE
	if property["name"] == "hold_ledge" and kind != Kind.ENEMY_DOOR:
		property["usage"] = PROPERTY_USAGE_STORAGE
	if property["name"] == "section" and [Kind.PLAYER_START, Kind.WEAPON, Kind.BOSS_START, Kind.SECTION_IN, Kind.SECTION_OUT, Kind.STEROIDS, Kind.AUGMENT].has(kind):
		property["usage"] = PROPERTY_USAGE_STORAGE


func _build() -> void:
	var editing := previewing()
	if kind == Kind.BREACH_DOOR:
		_breach_door()
	elif not editing:
		return
	match kind:
		Kind.PLAYER_START:
			_cyl(Vector3(0, 0.92, 0), 0.4, 1.85, "marker", false, Basis.IDENTITY, 8)
			_arrow(0.1, 1.6)
			_label(Vector3(0, 2.4, 0), "PLAYER START", 0.0, 60, Color(0.4, 1.0, 0.5), true)
		Kind.WAVE_ZONE:
			_box(Vector3(0, zone_size.y * 0.5, 0), zone_size, "zone", false)
			_label(Vector3(0, zone_size.y + 0.5, 0), "FIGHT %d: %s" % [section, zone_name], 0.0, 70, Color(0.4, 1.0, 0.5), true)
		Kind.ENEMY_DOOR:
			SpawnDoor.build_frame(self)
			for s: float in [-1.0, 1.0]:
				_box(Vector3(s * SpawnDoor.W * 0.25, SpawnDoor.H * 0.5, -0.1), Vector3(SpawnDoor.W * 0.5 - 0.02, SpawnDoor.H, 0.06), "steel", false)
			_arrow(0.1, 1.8)
			_label(Vector3(0, 3.1, -0.3), "ENEMIES %d%s" % [section, " (stay)" if hold_ledge else ""], 0.0, 56, Color(1.0, 0.45, 0.3), true)
		Kind.BLAST_DOOR:
			_box(Vector3(0, 2.5, 0), Vector3(8, 5, 0.6), "dark", false)
			_box(Vector3(0, 0.5, 0), Vector3(8, 0.25, 0.64), "hazard", false)
			_label(Vector3(0, 2.8, 0.5), "OPENS AFTER FIGHT %d" % section, 0.0, 64, Color(1.0, 0.8, 0.3), true)
		Kind.BREACH_DOOR:
			_label(Vector3(0, 2.8, 0.5), "SHOOT DOWN AFTER FIGHT %d" % section, 0.0, 64, Color(1.0, 0.8, 0.3), true)
		Kind.WEAPON:
			_box(Vector3(0, 0.8, 0), Vector3(0.3, 0.3, 1.2), "marker", false)
			_label(Vector3(0, 1.7, 0), "GRENADE LAUNCHER", 0.0, 56, Color(0.4, 1.0, 0.5), true)
		Kind.BOSS_START:
			_cyl(Vector3(0, 1.3, 0), 0.7, 2.6, "alert", false, Basis.IDENTITY, 8)
			_label(Vector3(0, 3.2, 0), "BOSS", 0.0, 80, Color(1.0, 0.35, 0.25), true)
		Kind.CHECKPOINT:
			_cyl(Vector3(0, 0.05, 0), 1.6, 0.1, "marker", false, Basis.IDENTITY, 12)
			_arrow(0.12, 1.2)
			_label(Vector3(0, 1.6, 0), "CHECKPOINT %d" % section, 0.0, 60, Color(0.4, 1.0, 0.5), true)
		Kind.STEROIDS:
			_box(Vector3(0, 0.22, 0), Vector3(0.86, 0.44, 0.54), "marker", false)
			_arrow(0.05, 0.9)
			_label(Vector3(0, 1.3, 0), "STEROIDS", 0.0, 56, Color(0.4, 1.0, 0.5), true)
		Kind.AUGMENT:
			_box(Vector3(0, 1.6, 0), Vector3(4.6, 3.1, 2.4), "dark", false)
			_box(Vector3(0, 1.6, -1.25), Vector3(1.2, 1.2, 0.1), "hazard", false)
			_arrow(0.1, 3.2)
			_label(Vector3(0, 3.8, 0), "AUGMENT CONTAINER", 0.0, 64, Color(1.0, 0.8, 0.3), true)
		_:
			_arrow(0.1, 2.2)
			_label(Vector3(0, 5.6, 0), "SECTION IN" if kind == Kind.SECTION_IN else "SECTION OUT", 0.0, 64, Color(0.4, 0.8, 1.0), true)


func _arrow(y: float, l: float) -> void:
	_box(Vector3(0, y, -l * 0.5), Vector3(0.18, 0.05, l), "marker", false)
	_tri(Vector3(-0.45, y, -l), Vector3(0.45, y, -l), Vector3(0, y, -l - 0.7), "marker", Vector3.UP)
	_tri(Vector3(-0.45, y, -l), Vector3(0.45, y, -l), Vector3(0, y, -l - 0.7), "marker", Vector3.DOWN)


func _breach_door() -> void:
	_box(Vector3(0, 2.5, 0), Vector3(8, 5, 0.5), "dark", false)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(s * 2.0, 2.5, 0), Vector3(3.7, 4.6, 0.6), "steel", false)
		_box(Vector3(s * 2.0, 0.6, 0), Vector3(3.7, 0.4, 0.64), "hazard", false)
		for k: float in [-1.0, 1.0]:
			_box(Vector3(s * 2.0, 2.6, 0), Vector3(0.3, 4.2, 0.66), "trim", false, Basis(Vector3(0, 0, 1), k * 0.7))
	_box(Vector3(0, 2.6, 0), Vector3(1.5, 1.5, 0.7), "red", false)
