class_name UpgradePool
extends RefCounted
## Loads the roguelite card pool (res://data/upgrades.json), draws offers and
## applies card effects as Tuning modifiers. See Tuning.apply_modifier for the
## stacking rules (override / _mult / _add / set).

var cards: Array[Dictionary] = []
var pick_count := 3
var picks_per_offer := 1
var rerolls_per_card := 0


func load_from(path: String) -> bool:
	if not FileAccess.file_exists(path):
		push_error("UpgradePool: missing %s" % path)
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_error("UpgradePool: %s is not a JSON object" % path)
		return false
	var data: Dictionary = parsed
	pick_count = int(data.get("pick_count", 3))
	picks_per_offer = maxi(int(data.get("picks_per_offer", 1)), 1)
	rerolls_per_card = maxi(int(data.get("rerolls_per_card", 0)), 0)
	cards.clear()
	var raw: Variant = data.get("cards", [])
	if raw is Array:
		for c: Variant in raw:
			if c is Dictionary:
				cards.append(c as Dictionary)
	return not cards.is_empty()


func find(card_id: String) -> Dictionary:
	for c in cards:
		if str(c.get("id", "")) == card_id:
			return c
	return {}


## Up to `count` distinct cards, none already taken `max_rank` times (default 1)
## according to `exclude` (the picked list, one entry per rank taken).
func draw(count: int, exclude: Array[String], rng: RandomNumberGenerator) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for c in cards:
		if exclude.count(str(c.get("id", ""))) < int(c.get("max_rank", 1)):
			candidates.append(c)
	# Fisher-Yates with the run's RNG so offers are reproducible from a seed.
	for i in range(candidates.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Dictionary = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp
	var result: Array[Dictionary] = []
	for i in range(mini(count, candidates.size())):
		result.append(candidates[i])
	return result


## A replacement for one card of `offer`: not maxed and not already on the table. {} if none.
func draw_other(offer: Array[Dictionary], picked: Array[String], rng: RandomNumberGenerator) -> Dictionary:
	for c in draw(cards.size(), picked, rng):
		if not offer.has(c):
			return c
	return {}


## Makes sure `offer` holds a rank-up of a card in `picked` when one is still available,
## so rank 3 is reachable within a run.
func ensure_rank_up(offer: Array[Dictionary], picked: Array[String], rng: RandomNumberGenerator) -> void:
	var ups: Array[Dictionary] = []
	for c in cards:
		var have := picked.count(str(c.get("id", "")))
		if have > 0 and have < int(c.get("max_rank", 1)):
			if offer.has(c):
				return
			ups.append(c)
	if not ups.is_empty() and not offer.is_empty():
		offer[rng.randi_range(0, offer.size() - 1)] = ups[rng.randi_range(0, ups.size() - 1)]


## rank: which rank this pick is (1-based). The last rank also applies max_rank_effect.
func apply_card(card: Dictionary, rank: int = 1) -> void:
	_apply(card.get("effect", {}))
	if rank >= int(card.get("max_rank", 1)) and card.has("max_rank_effect"):
		_apply(card["max_rank_effect"])


func _apply(effect: Variant) -> void:
	if not (effect is Dictionary):
		return
	for key: Variant in (effect as Dictionary).keys():
		Tuning.apply_modifier(str(key), (effect as Dictionary)[key])
