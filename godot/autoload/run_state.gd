extends Node
## RunState autoload: per-run progress (section index, picked upgrades, pending
## upgrade offer). Upgrade effects from res://data/upgrades.json are applied as
## Tuning modifiers through UpgradePool - base numbers are never touched.
##
## Co-op note: upgrades are run-wide for now (one modifier layer). Per-player
## upgrades would move the modifier layer onto each Player; see NETWORKING_TODO.md.

const LEVEL_END_OFFER_S := 3.0  ## let RUN COMPLETE land before the cards come up
const UPGRADES_PATH := "res://data/upgrades.json"

## Which level main.gd builds (see main.gd LEVELS). Survives F5 restarts.
var level_id := ""
var section_index := 0
var wave_active := false
var run_complete := false
var picked: Array[String] = []
## Cards banked by finishing levels; every level starts with these (director, log #51).
## Lasts until the game closes or start_fresh(). A level you leave early banks nothing.
var carried: Array[String] = []
var current_offer: Array[Dictionary] = []
var rerolls: Array[int] = []  ## rerolls left for each card slot of current_offer
var picks_left := 0  ## picks still to make at this section break
var pool := UpgradePool.new()
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	if not pool.load_from(UPGRADES_PATH):
		push_error("RunState: could not load %s" % UPGRADES_PATH)
	Tuning.reloaded.connect(reapply_upgrades)
	Events.run_completed.connect(_on_level_finished)
	Events.augment_container_opened.connect(_on_container_opened)


func reset_run() -> void:
	section_index = 0
	wave_active = false
	run_complete = false
	picked.clear()
	current_offer.clear()
	picks_left = 0
	Tuning.clear_modifiers()


## Start of any level: a clean run plus the cards carried in from earlier ones.
func begin_level() -> void:
	reset_run()
	picked = carried.duplicate()
	reapply_upgrades()


func start_fresh() -> void:
	carried.clear()


## Level finished: bank this level's cards. One more pick for the next level waits in the
## augment container past the final door; a level built without one offers it on the spot.
func _on_level_finished() -> void:
	carried = picked.duplicate()
	if not get_tree().get_nodes_in_group(AugmentContainer.GROUP).is_empty():
		return
	var level := get_tree().current_scene
	await get_tree().create_timer(LEVEL_END_OFFER_S, true, false, true).timeout
	if run_complete and get_tree().current_scene == level:
		offer_upgrades()


## Upgrades are still run-wide (see the note at the top), so only the local player's visit
## opens the cards; with per-player upgrades this becomes one offer per player.
func _on_container_opened(player: Node) -> void:
	if not (player as Player).is_local or has_pending_offer():
		return
	if offer_upgrades().is_empty():
		Events.hud_message.emit(player, "EMPTY. You already have everything.  -  F2 for the next level", 12.0)


## Starts a section break: picks_per_offer picks from pick_count cards each (never a
## card already at max rank). upgrade_picked fires once, after the last pick.
func offer_upgrades() -> Array[Dictionary]:
	picks_left = pool.picks_per_offer
	return _draw_offer()


func _draw_offer() -> Array[Dictionary]:
	current_offer = pool.draw(pool.pick_count, picked, rng)
	pool.ensure_rank_up(current_offer, picked, rng)
	rerolls.clear()
	for i in range(current_offer.size()):
		rerolls.append(pool.rerolls_per_card)
	Events.upgrade_offered.emit(current_offer)
	return current_offer


func can_reroll(slot: int) -> bool:
	return slot >= 0 and slot < current_offer.size() and slot < rerolls.size() and rerolls[slot] > 0


## Swaps one offered card for another (rerolls_per_card times per slot).
func reroll_card(slot: int) -> bool:
	if not can_reroll(slot):
		return false
	var other := pool.draw_other(current_offer, picked, rng)
	if other.is_empty():
		return false
	rerolls[slot] -= 1
	current_offer[slot] = other
	Events.upgrade_offered.emit(current_offer)
	return true


func has_pending_offer() -> bool:
	return not current_offer.is_empty()


func pick_upgrade(card_id: String) -> bool:
	for card in current_offer:
		if str(card.get("id", "")) == card_id:
			picked.append(card_id)
			pool.apply_card(card, picked.count(card_id))
			current_offer.clear()
			picks_left -= 1
			if picks_left > 0 and not _draw_offer().is_empty():
				return true
			picks_left = 0
			if run_complete:
				carried = picked.duplicate()
			Events.upgrade_picked.emit(card_id)
			return true
	push_warning("RunState: card '%s' is not in the current offer" % card_id)
	return false


func has_upgrade(card_id: String) -> bool:
	return picked.has(card_id)


## After a tuning hot-reload the modifier layer is rebuilt from the picked list.
func reapply_upgrades() -> void:
	Tuning.clear_modifiers()
	var ranks := {}
	for card_id in picked:
		ranks[card_id] = int(ranks.get(card_id, 0)) + 1
		var card := pool.find(card_id)
		if not card.is_empty():
			pool.apply_card(card, ranks[card_id])
