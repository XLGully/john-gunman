class_name Juice
extends Node
## Steroids: per-player mass, 1 to 100. 100 is CRITICAL MASS. (Director, decisions log #47.)
## It goes up by playing well - kills, captains, medals, chained stunts - and from the green
## crates in levels (world/steroid_crate.gd). It never drains on its own, and getting downed costs juice.down_loss.
## The body grows smoothly with it, and swaps to a bigger build at 25, 50, 75 and 100
## (Events.juice_stage_changed). Damage rises with it too (Player.get_damage_mult).

const MIN_MASS := 1.0
const MAX_MASS := 100.0
const STAGE_NAMES: Array[String] = ["FRESH RECRUIT", "FIRST CYCLE", "BULKING", "JUICED", "CRITICAL MASS"]

var owner_player: Node
var mass := MIN_MASS
var stage := 0


## 0 at mass 1, 1 at Critical Mass.
func ratio() -> float:
	return (mass - MIN_MASS) / (MAX_MASS - MIN_MASS)


func is_critical() -> bool:
	return mass >= MAX_MASS


func add(amount: float) -> void:
	if amount > 0.0:
		amount *= Tuning.get_mod("juice.gain_mult", 1.0)
	mass = clampf(mass + amount, MIN_MASS, MAX_MASS)
	var s := stage_for(mass)
	if s != stage:
		var up := s > stage
		stage = s
		Events.juice_stage_changed.emit(owner_player, stage, up)


static func stage_for(m: float) -> int:
	return clampi(floori(m / 25.0 + 0.0001), 0, 4)
