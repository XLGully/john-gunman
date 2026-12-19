class_name GameConst
extends RefCounted
## Engine plumbing constants (physics layers, hit flags). No gameplay numbers here.

# Physics layers (bit values). Names mirror [layer_names] in project.godot.
const LAYER_WORLD := 1
const LAYER_PLAYERS := 2
const LAYER_ENEMIES := 4
const LAYER_CORPSES := 8
const LAYER_PROPS := 16
const LAYER_TRIGGERS := 32
const LAYER_DOORS := 64
const LAYER_DEBRIS := 128

# What a bullet can hit.
const MASK_HITSCAN := LAYER_WORLD | LAYER_ENEMIES | LAYER_PROPS | LAYER_DOORS
# What an enemy bullet can hit.
const MASK_ENEMY_SHOT := LAYER_WORLD | LAYER_PLAYERS | LAYER_PROPS | LAYER_DOORS

# Hit flags passed to take_hit().
const HIT_BULLET := 1
const HIT_SUSTAINED := 2
const HIT_EXPLOSION := 4
const HIT_PROP := 8
const HIT_GRENADE := 16
const HIT_SHOCKWAVE := 32
const HIT_BURN := 64
const HIT_TIP := 128
const HIT_FALL := 256
const HIT_HEAD := 512
const HIT_MELEE := 1024


## Kill cause string used by Events.enemy_killed.
static func cause_from_flags(flags: int) -> String:
	if (flags & HIT_FALL) != 0:
		return "fall"
	if (flags & HIT_PROP) != 0:
		return "prop"
	if (flags & HIT_GRENADE) != 0:
		return "grenade"
	if (flags & HIT_SHOCKWAVE) != 0:
		return "shockwave"
	if (flags & HIT_TIP) != 0:
		return "explosive_tip"
	if (flags & HIT_BURN) != 0:
		return "burn"
	if (flags & HIT_HEAD) != 0:
		return "headshot"
	if (flags & HIT_MELEE) != 0:
		return "melee"
	return "bullet"
