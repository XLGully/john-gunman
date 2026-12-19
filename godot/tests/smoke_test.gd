extends SceneTree
## Headless logic smoke test for the core economy. Run:
##   godot --headless --path /home/claude/minigun-game/godot -s res://tests/smoke_test.gd
## Loads tuning, simulates kills into Combo + Aura and asserts the medal multiplier,
## style timing windows, aura capacity fill, activation-only-when-full, per-kill extension,
## the duration cap, and upgrade modifiers. Prints PASS and exits 0, or FAIL and exits 1.
##
## Note: a --script entry point is compiled before autoloads register, so this file
## reaches autoloads through the tree and loads game scripts with load() (untyped).

const EPS := 0.0001

var _ran := false
var _checks := 0
var _fails: Array[String] = []
var _medals: Array[String] = []
var _ended := 0


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	_run()
	Engine.time_scale = 1.0
	if _fails.is_empty():
		print("SMOKE TEST: PASS (%d checks)" % _checks)
		quit(0)
	else:
		print("SMOKE TEST: FAIL (%d of %d checks failed)" % [_fails.size(), _checks])
		for f in _fails:
			print("  - " + f)
		quit(1)
	return true


func check(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("  ok    " + label)
	else:
		print("  FAIL  " + label)
		_fails.append(label)


func near(a: float, b: float) -> bool:
	return absf(a - b) <= EPS * maxf(1.0, absf(b))


func _new_node(path: String) -> Node:
	var n: Node = (load(path) as GDScript).new()
	n.set("auto_tick", false)
	root.add_child(n)
	return n


func _run() -> void:
	var T: Node = root.get_node("Tuning")
	var E: Node = root.get_node("Events")
	var RS: Node = root.get_node("RunState")
	E.connect("medal_earned", func(_p: Node, m: String, _b: bool) -> void: _medals.append(m))
	E.connect("aura_ended", func(_p: Node) -> void: _ended += 1)

	print("[tuning]")
	check(T.get("loaded_ok"), "tuning.json loaded")
	check(near(T.get_float("aura.capacity"), 1500.0), "aura.capacity == 1500 (from contract)")
	check(near(T.get_float("m60.fire_rate_rpm"), 250.0), "m60.fire_rate_rpm == 250 (base, before the wind-up)")
	check(T.has_value("style.handshake_range_m"), "tuning_ext.json merged under contract")
	check(not T.has_value("does.not_exist"), "unknown keys report missing")

	print("[input map]")
	var actions := ["move_forward", "move_back", "move_left", "move_right", "sprint", "roll", "fire", "aura",
		"style_quip", "reload", "melee", "style_handshake", "swap_weapon", "toggle_camera", "toggle_help",
		"release_mouse", "restart_run", "reload_tuning", "debug_clear_wave"]
	var missing: Array[String] = []
	for act: String in actions:
		if not InputMap.has_action(act) or InputMap.action_get_events(act).is_empty():
			missing.append(act)
	check(missing.is_empty(), "all %d input actions bound in project.godot %s" % [actions.size(), str(missing) if not missing.is_empty() else ""])
	var fire_ev := InputMap.action_get_events("fire")
	check(not fire_ev.is_empty() and fire_ev[0] is InputEventMouseButton and (fire_ev[0] as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT, "fire is LMB")
	var aura_ev := InputMap.action_get_events("aura")
	check(not aura_ev.is_empty() and aura_ev[0] is InputEventKey and (aura_ev[0] as InputEventKey).physical_keycode == KEY_Q, "aura is Q")
	var cam_ev := InputMap.action_get_events("toggle_camera")
	check(not cam_ev.is_empty() and (cam_ev[0] as InputEventKey).physical_keycode == KEY_V, "camera toggle is V")

	var melee_ev := InputMap.action_get_events("melee")
	var melee_keys: Array = melee_ev.filter(func(e: InputEvent) -> bool: return e is InputEventKey).map(func(e: InputEvent) -> int: return (e as InputEventKey).physical_keycode)
	check(melee_keys == [KEY_F, KEY_3], "melee is F, and 3 (the Counter-Strike knife key)")
	check(melee_ev.any(func(e: InputEvent) -> bool: return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_LEFT_SHOULDER), "left bumper triggers melee")
	var keys := {}
	var clashes: Array[String] = []
	for act: String in actions:
		for ev: InputEvent in InputMap.action_get_events(act):
			var k := ev as InputEventKey
			if k != null and keys.has(k.physical_keycode):
				clashes.append("%s / %s" % [act, keys[k.physical_keycode]])
			elif k != null:
				keys[k.physical_keycode] = act
	check(clashes.is_empty(), "no two actions share a key %s" % str(clashes))

	var every: int = T.get_int("combo.medal_every_kills")
	var step: float = T.get_float("combo.medal_mult_step")
	var max_mult: float = T.get_float("combo.max_mult")
	var bonus: float = T.get_float("style.mult_bonus")
	var window: float = T.get_float("style.window_s")
	var timer_s: float = T.get_float("combo.timer_s")

	print("[combo: one multiplier, medal every %d kills]" % every)
	var c = _new_node("res://systems/combo.gd")
	check(near(c.mult(), 1.0) and c.kills == 0, "fresh combo is x1 with 0 kills")
	var ladder_ok := true
	var top_kill := int((max_mult - 1.0) / step) * every + every * 2
	for k in range(1, top_kill + 1):
		var score: float = c.register_kill(10.0)
		var expected := minf(1.0 + floorf(float(k) / every) * step, max_mult)
		if not near(c.mult(), expected) or not near(score, 10.0 * expected):
			ladder_ok = false
			print("    mismatch at kill %d: mult %s expected %s, score %s" % [k, c.mult(), expected, score])
	check(ladder_ok, "mult = 1 + floor(streak/%d) x %.0f, capped x%.0f; score = 10 x mult" % [every, step, max_mult])
	var names: Dictionary = T.get_value("medals.named_streaks", {})
	var top_name := 0
	for key: String in names:
		top_name = maxi(top_name, int(key))
	check(top_name == 50 and names.get("50") == "EXTINCTION LEVEL EVENT" and names.get("30") == "LAST ACTION HERO", "Last Action Hero at 30 and Extinction Level Event at 50")
	var expected_count := floori(float(top_kill) / every)
	for key: String in names:
		if int(key) > 0 and int(key) <= top_kill and int(key) % every != 0:
			expected_count += 1
	check(_medals.size() == expected_count, "regular and named medals emit once each")
	var special = _new_node("res://systems/combo.gd")
	T.apply_modifier("medals.named_streaks", {"67": "SPECIAL"})
	special.kills = 66
	var previous_multiplier: float = special.mult()
	special.register_kill(10.0)
	check(_medals.back() == "67 STREAK  SPECIAL", "67 displays the custom medal")
	check(near(special.mult(), previous_multiplier) and special.window_kind() != "medal", "custom medal leaves multiplier and timing alone")
	T.apply_modifier("medals.named_streaks", names)
	check(near(c.mult(), max_mult), "multiplier caps at x%.0f" % max_mult)
	c.tick(timer_s * 0.9)
	check(c.kills == top_kill, "chain survives %.2fs (timer %.1fs)" % [timer_s * 0.9, timer_s])
	c.register_kill(10.0)
	c.tick(timer_s * 0.9)
	check(c.kills == top_kill + 1, "a kill refreshes the timer")
	c.tick(timer_s * 0.2)
	check(c.kills == 0 and near(c.mult(), 1.0), "timer lapse resets to x1")

	print("[style timing windows]")
	var s = _new_node("res://systems/combo.gd")
	check(s.window_kind() == "" and near(s.add_style("cigar"), 0.0) and near(s.mult(), 1.0), "style outside any window scores nothing")
	s.register_kill(10.0)
	check(s.window_kind() == "", "a single kill opens no window")
	s.reset()
	for i in range(every - 1):
		s.register_kill(10.0)
		s.tick(0.5)  # slow kills: no multi-kill
	s.style_bonus = bonus
	s.register_kill(10.0)
	check(s.window_kind() == "medal" and near(s.window_ratio(), 1.0), "medal opens the medal window")
	check(near(s.add_style("cigar"), bonus) and near(s.mult(), 1.0 + step + 2.0 * bonus), "cigar in the medal window: +%.0f (x%s)" % [bonus, s.mult()])
	check(near(s.add_style("handshake"), 0.0), "one bonus per medal window")
	for i in range(every):
		s.register_kill(10.0)
	s.tick(window * 0.5)
	check(s.window_kind() == "medal" and near(s.window_ratio(), 0.5), "window bar shrinks (ratio %.2f)" % s.window_ratio())
	s.tick(window * 0.6)
	check(s.window_kind() == "" and near(s.add_style("dont_look"), 0.0), "style after the window expires scores nothing")
	s.frozen = true
	s.tick(timer_s * 3.0)
	check(s.kills == every * 2, "frozen combo timer never lapses")
	print("[cigar smoke break]")
	var h = _new_node("res://systems/combo.gd")
	h.register_kill(10.0)
	h.hold(8.0)
	h.tick(7.5)
	check(h.kills == 1, "smoke break holds the combo through a 7.5 s lull")
	h.tick(0.6)
	h.tick(timer_s * 1.1)
	check(h.kills == 0, "after the hold the timer runs out normally")
	var idle = _new_node("res://systems/combo.gd")
	idle.hold(8.0)
	check(near(idle.hold_left(), 0.0), "no hold without an active combo")
	s.frozen = false
	s.tick(timer_s * 1.1)
	check(s.kills == 0 and near(s.mult(), 1.0) and near(s.style_bonus, 0.0), "lapse resets style bonus too (x1)")
	var cap = _new_node("res://systems/combo.gd")
	for i in range(int((max_mult - 1.0) / step) * every):
		cap.register_kill(10.0)
	check(near(cap.mult(), max_mult) and near(cap.add_style("cigar"), 0.0) and near(cap.mult(), max_mult), "style cannot push past x%.0f" % max_mult)

	print("[aura]")
	var a = _new_node("res://systems/aura.gd")
	var capacity: float = T.get_float("aura.capacity")
	var charge_scale: float = T.get_float("aura.charge_scale")
	var need_score := capacity / charge_scale
	a.add_charge(need_score - 20.0)
	check(not a.is_ready(), "not ready below capacity (meter %.0f / %.0f)" % [a.meter, capacity])
	check(not a.try_activate() and a.state == 0, "activation refused when not full")
	a.drain(50.0)
	check(near(a.meter, (need_score - 20.0) * charge_scale - 50.0), "drain reduces the meter while charging")
	a.add_charge(need_score)
	check(a.is_ready() and near(a.meter, capacity), "meter fills to capacity and clamps (score x charge_scale %.2f)" % charge_scale)
	check(a.try_activate(), "activation allowed when full")
	var shield_size: float = a.shield_capacity()
	check(shield_size > 0 and near(a.overshield, shield_size), "Aura grants a personal overshield")
	check(near(a.absorb_damage(shield_size * 0.5), 0.0) and near(a.overshield, shield_size * 0.5), "shield takes damage before health")
	check(near(a.absorb_damage(shield_size), shield_size * 0.5), "only excess damage reaches health")
	a.overshield = shield_size
	check(a.state == 1 and near(Engine.time_scale, T.get_float("aura.slowmo_time_scale")), "slow-mo intro at time_scale %.2f" % Engine.time_scale)
	check(not a.try_activate(), "cannot re-activate while active")
	check(near(a.meter, 0.0), "full meter spent (no partial spend)")
	var intro: float = T.get_float("aura.slowmo_intro_s")
	a.tick(intro * 0.25 * 0.5, intro * 0.5)
	check(a.state == 1, "still in intro after %.2f real s" % (intro * 0.5))
	a.tick(intro * 0.25 * 0.6, intro * 0.6)
	var sustain: float = T.get_float("aura.sustain_time_scale")
	check(sustain > 0.0 and sustain < 1.0 and sustain > T.get_float("aura.slowmo_time_scale"), "aura.sustain_time_scale %.2f is a lighter slow-mo than the intro" % sustain)
	check(a.state == 2 and near(Engine.time_scale, sustain), "intro ends after %.1f REAL seconds, sustained slow-mo at %.2f" % [intro, Engine.time_scale])
	if T.get_bool("aura.compensate_owner_time"):
		check(near(a.time_compensation(), 1.0 / sustain), "owner time compensation x%.3f (moves at normal feel)" % a.time_compensation())
	var el0: float = a.elapsed
	a.tick(0.5 * sustain, 0.5)
	check(near(a.elapsed - el0, 0.5), "aura duration counts REAL seconds under slow-mo")
	var base_d: float = T.get_float("aura.base_duration_s")
	var ext: float = T.get_float("aura.per_kill_extend_s")
	var cap_d: float = T.get_float("aura.duration_cap_s")
	check(near(a.total_duration, base_d), "base duration %.1fs" % base_d)
	check(near(a.get_damage_mult(), T.get_float("aura.damage_mult")), "damage x%.1f during aura" % T.get_float("aura.damage_mult"))
	a.on_kill()
	check(near(a.total_duration, base_d + ext), "one kill extends by %.2fs" % ext)
	for i in range(200):
		a.on_kill()
	check(near(a.total_duration, cap_d), "extension capped at %.1fs" % cap_d)
	a.add_charge(10000.0)
	check(near(a.meter, 0.0), "no charging while aura is active")
	var to_cap: float = cap_d - a.elapsed - 0.05
	a.tick(to_cap, to_cap)
	check(a.state == 2, "still active just before the cap")
	a.tick(0.1, 0.1)
	check(near(a.overshield, 0.0), "unspent shield expires with Aura")
	check(a.state == 0 and near(a.meter, 0.0) and _ended == 1, "aura ends at the cap, meter empty, aura_ended emitted")
	check(near(Engine.time_scale, 1.0) and near(a.time_compensation(), 1.0), "time scale back to 1.0 after the aura")
	check(near(a.get_damage_mult(), 1.0), "damage back to x1 after aura")
	a.on_kill()
	check(near(a.total_duration, 0.0), "kills after the aura do not extend anything")

	print("[combo -> aura stream simulation]")
	var sc = _new_node("res://systems/combo.gd")
	var sa = _new_node("res://systems/aura.gd")
	var kills_to_full := 0
	while not sa.is_ready() and kills_to_full < 5000:
		sa.add_charge(sc.register_kill(T.get_float("combo.score_henchman")))
		kills_to_full += 1
	check(sa.is_ready(), "one unbroken chain fills the meter after %d henchman kills" % kills_to_full)
	var kps_fast := 5.0
	var t_fast := _simulate_aura(sc, sa, kps_fast)
	check(absf(t_fast - cap_d) <= 0.1, "aura at %.0f kills/s runs into the cap: %.2fs (cap %.1fs)" % [kps_fast, t_fast, cap_d])
	# slow killing: duration solves d = base + ext * kps * d  ->  d = base / (1 - ext * kps)
	var kps_slow := 1.0
	var expect_slow := base_d / (1.0 - ext * kps_slow)
	sa.add_charge(1.0e7)
	var t_slow := _simulate_aura(sc, sa, kps_slow)
	check(absf(t_slow - expect_slow) <= 1.0 / kps_slow + 0.1, "aura at %.0f kill/s lasts %.2fs (expected ~%.2fs, under the cap)" % [kps_slow, t_slow, expect_slow])
	check(sc.kills > kills_to_full, "combo never dropped during aura (%d kills)" % sc.kills)

	_aura_charge_balance(T)

	print("[upgrades -> Tuning modifiers]")
	RS.reset_run()
	var pool = RS.get("pool")
	var icons: GDScript = load("res://ui/augment_icons.gd")
	var suits: Dictionary = (load("res://ui/augment_card.gd") as GDScript).get_script_constant_map()["SUIT_OF"]
	var bare: Array = []
	for entry in pool.get("cards"):
		if not icons.call("has", str(entry["id"])) or icons.call("texture", str(entry["id"])) == null or not suits.has(entry.get("pool")):
			bare.append(entry["id"])
	check(bare.is_empty(), "every card has a pictogram and a colour %s" % str(bare))
	var offer: Array = RS.offer_upgrades()
	var ids := {}
	for card in offer:
		ids[str(card["id"])] = true
	check(offer.size() == int(pool.get("pick_count")) and ids.size() == offer.size(), "offer has %d distinct cards" % offer.size())
	var first_id := str(offer[0]["id"])
	check(RS.pick_upgrade(first_id) and RS.has_upgrade(first_id), "picking a card from the offer works")
	var top := int(pool.find(first_id).get("max_rank", 1))
	while RS.picked.count(first_id) < top:
		RS.picked.append(first_id)
	var repeated := false
	for i in range(40):
		for card in RS.offer_upgrades():
			if str(card["id"]) == first_id:
				repeated = true
	check(not repeated, "a card at max rank is not offered again")
	RS.reset_run()
	RS.offer_upgrades()
	var made := 0
	while RS.has_pending_offer() and made < 20:
		RS.pick_upgrade(str(RS.current_offer[0]["id"]))
		made += 1
	check(made == int(pool.get("picks_per_offer")) and made == 1, "a section break gives %d pick" % made)
	RS.offer_upgrades()
	var before: Array = RS.current_offer.duplicate()
	var swapped: bool = RS.reroll_card(1)
	check(swapped and RS.current_offer[1] != before[1] and RS.current_offer[0] == before[0] and RS.current_offer[2] == before[2], "reroll swaps only that card")
	check(not RS.reroll_card(1) and RS.can_reroll(0) and RS.can_reroll(2), "each card rerolls once")
	RS.reset_run()
	RS.picked.append("iron_grip")
	var always := true
	for i in range(40):
		var has_up := false
		for card in RS.offer_upgrades():
			has_up = has_up or str(card["id"]) == "iron_grip"
		always = always and has_up
	check(always, "a rank-up of an owned card is always on offer")
	_mass_scale(T)
	_belt_ranks(T, RS)
	_carry_over(T, RS)
	_fall_damage(T)
	_flow_bonus(T)
	RS.reset_run()
	var ua = _new_node("res://systems/aura.gd")
	var uc = _new_node("res://systems/combo.gd")
	for id in ["deep_reserves", "directors_cut", "heavy_barrel", "slow_burn", "showman", "overflow", "fast_charge"]:
		pool.apply_card(pool.find(id))
	check(near(ua.capacity(), capacity * 1.4), "Deep Reserves: capacity %.0f" % ua.capacity())
	check(near(ua.max_meter(), capacity * 1.4 * 1.5), "Overflow: meter overfills to 150%")
	check(near(ua.duration_cap(), cap_d + 8.0) and near(ua.per_kill_extend(), ext + 0.2), "Director's Cut: cap %.1f, +%.2fs per kill" % [ua.duration_cap(), ua.per_kill_extend()])
	check(near(T.get_mod("m60.fire_rate_mult", 1.0), 1.2), "Heavy Barrel: fire_rate_mult 1.2")
	check(near(uc.timer_max(), timer_s + 1.0), "Slow Burn: combo timer %.1fs" % uc.timer_max())
	check(near(uc.window_s(), window + 1.0), "Slow Burn: style window %.1fs" % uc.window_s())
	for i in range(every):
		uc.register_kill(10.0)
	check(near(uc.add_style("cigar"), bonus + 1.0), "Showman: in-window style adds +%.0f" % (bonus + 1.0))
	ua.add_charge(10.0)
	check(near(ua.meter, 10.0 * charge_scale * 1.25), "Fast Charge: charge x1.25")
	ua.add_charge(1.0e7)
	ua.try_activate()
	check(near(ua.power, 1.4 * 1.5), "blowout power scales with spent meter (%.2f)" % ua.power)
	ua.force_end()
	T.apply_modifier("combo.timer_s", timer_s + 5.0)
	check(near(T.get_float("combo.timer_s"), timer_s + 5.0), "a modifier on an existing key overrides it")
	RS.reset_run()
	check(near(ua.capacity(), capacity) and near(T.get_float("combo.timer_s"), timer_s), "reset_run clears every modifier")
	check(near(T.get_float("aura.capacity"), capacity), "base contract value never mutated")

	print("[m60 pierce + damage]")
	var M: GDScript = load("res://weapons/m60.gd")
	var dmg: float = T.get_float("m60.damage")
	var fo: float = T.get_float("m60.pierce_damage_falloff")
	var hp: float = T.get_float("henchman.health")
	var pc: int = T.get_int("m60.pierce_count")
	var hits: int = M.pierce_hits(pc, 0)
	check(hits == 1 + pc and hits >= 3 and hits <= 4, "a round hits %d enemies (passes through %d)" % [hits, pc])
	check(M.pierce_hits(pc, 3) == hits + 3, "Penetrator upgrade stacks on base pierce")
	check(near(M.pierce_damage(dmg, 0, fo), dmg), "first body takes full damage")
	check(near(M.pierce_damage(dmg, 1, fo), dmg * (1.0 - fo)) and near(M.pierce_damage(dmg, 2, fo), dmg * (1.0 - fo) * (1.0 - fo)), "falloff %.2f compounds per body pierced" % fo)
	check(near(M.pierce_damage(dmg, 3, 1.5), 0.0) and near(M.pierce_damage(dmg, -1, fo), dmg), "pierce damage clamps (never negative, never boosted)")
	check(near(dmg, 5.0), "base damage 5: %d rounds for a henchman, %d to the head" % [ceili(hp / dmg), ceili(hp / dmg / T.get_float("headshot.damage_mult"))])
	var sc_chance: float = T.get_float("henchman.yeet_chance")
	check(sc_chance > 0.0 and sc_chance <= 0.2, "screaming yeets are rare (henchman.yeet_chance %.3f)" % sc_chance)


## Activates `aura` (must be full) and kills at `kps` until it ends. Returns active seconds.
func _simulate_aura(combo, aura, kps: float) -> float:
	var T: Node = root.get_node("Tuning")
	var intro: float = T.get_float("aura.slowmo_intro_s")
	if not aura.try_activate():
		return -1.0
	aura.tick(intro * T.get_float("aura.slowmo_time_scale"), intro)
	var dt := 0.01
	var t := 0.0
	var next_kill := 1.0 / kps
	while aura.state != 0 and t < 1000.0:
		combo.frozen = aura.is_active()
		combo.tick(dt)
		if t >= next_kill:
			next_kill += 1.0 / kps
			aura.add_charge(combo.register_kill(T.get_float("combo.score_henchman")))
			aura.on_kill()
		aura.tick(dt, dt)
		t += dt
	combo.frozen = false
	Engine.time_scale = 1.0
	return t


# ------------------------------------------------------------------ aura charge balance
## Scoring model from the spec (decisions #31): score per kill = base x mult, where
## mult = 1 + floor(streak / STREAK_STEP) (a medal every 5 kills, +1 each); the streak
## resets when the combo lapses (every lull between waves is longer than the combo timer).
## Style +1 bonuses are left out: they only make it faster. Modelled independently of
## combo.gd so the aura numbers are checked against the design, not the implementation.
const STREAK_STEP := 5
const CHAIN_KILLS_MIN := 35
const CHAIN_KILLS_MAX := 45
const RUN_ACTIVATIONS_MIN := 4
const RUN_ACTIVATIONS_MAX := 5
const RUN_KPS := [1.5, 2.0]  # checked steady kill rates (combo timer 3 s: every wave is one chain)
const RUN_KPS_INFO := [1.0, 2.5, 3.0]  # printed only: fast killers sit at the 25 s cap and spend more kills inside aura


## streak_inclusive: the multiplier counts the kill being scored (kill 5 already x2);
## otherwise it counts the kills before it (kill 6 is the first x2). Both are checked.
func _streak_mult(streak: int, streak_inclusive: bool) -> float:
	var s := streak if streak_inclusive else streak - 1
	return 1.0 + floorf(float(maxi(s, 0)) / float(STREAK_STEP))


func _mass_scale(T) -> void:
	print("[steroids: mass 1 to 100]")
	var j = _new_node("res://systems/juice.gd")
	check(near(j.mass, 1.0) and j.stage == 0, "starts at mass 1, stage 0")
	j.add(24.0)
	check(near(j.mass, 25.0) and j.stage == 1, "mass 25 is body stage 1")
	j.add(74.5)
	check(j.stage == 3 and not j.is_critical(), "mass 99.5 is not Critical Mass yet")
	j.add(50.0)
	check(near(j.mass, 100.0) and j.stage == 4 and j.is_critical(), "caps at 100 = Critical Mass, stage 4")
	j.add(-T.get_float("juice.down_loss"))
	check(near(j.mass, 100.0 - T.get_float("juice.down_loss")) and j.stage == 3, "going down costs mass")
	j.add(-500.0)
	check(near(j.mass, 1.0), "never below 1")


func _belt_ranks(T, RS) -> void:
	print("[belts]")
	var g = (load("res://weapons/m60.gd") as GDScript).new()
	T.clear_modifiers()
	var sizes := [g.belt_size()]
	for i in range(3):
		RS.pool.apply_card(RS.pool.find("extended_mag"), i + 1)
		sizes.append(g.belt_size())
	check(sizes == [80, 150, 220, 300], "belt 80, Extended Mag ranks %s" % str(sizes))
	T.clear_modifiers()
	g.free()


func _fall_damage(T) -> void:
	print("[fall damage]")
	var L = load("res://systems/landing.gd")
	var g: float = T.get_float("movement.gravity_mps2") * T.get_float("movement.fall_gravity_mult")
	check(near(L.damage_share(sqrt(2.0 * g * 3.0)), 0.0), "a 3 m drop is free")
	var ten: float = L.damage_share(sqrt(2.0 * g * 10.0))
	check(ten > 0.3 and ten < 0.7, "a 10 m drop costs %d%%" % roundi(ten * 100.0))
	check(near(L.damage_share(99.0), 1.0), "a huge drop costs the whole bar")


func _carry_over(T, RS) -> void:
	print("[upgrades carry over between levels]")
	RS.start_fresh()
	RS.begin_level()
	RS.current_offer.assign([RS.pool.find("extended_mag")])
	RS.pick_upgrade("extended_mag")
	RS.begin_level()
	check(RS.picked.is_empty() and near(T.get_mod("m60.belt_add", 0.0), 0.0), "leaving a level early banks nothing")
	RS.current_offer.assign([RS.pool.find("extended_mag")])
	RS.pick_upgrade("extended_mag")
	RS.run_complete = true
	RS.carried = RS.picked.duplicate()
	RS.current_offer.assign([RS.pool.find("extended_mag")])
	RS.pick_upgrade("extended_mag")  # the level-end pick counts too
	RS.begin_level()
	check(RS.picked.count("extended_mag") == 2 and near(T.get_mod("m60.belt_add", 0.0), 140.0), "the next level starts with both ranks")
	RS.current_offer.assign([RS.pool.find("extended_mag")])
	RS.pick_upgrade("extended_mag")
	check(near(T.get_mod("m60.belt_add", 0.0), 220.0), "and the third rank lands on top")
	RS.start_fresh()
	RS.begin_level()
	check(RS.picked.is_empty(), "start fresh clears it")


func _flow_bonus(T) -> void:
	print("[flow]")
	var f = _new_node("res://systems/combo.gd")
	f.register_kill(10.0)
	f.tick(T.get_float("combo.timer_s") * 0.8)
	check(near(f.add_flow(2.0), 2.0) and near(f.mult(), 3.0) and near(f.timer_ratio(), 1.0), "a chained stunt adds to the multiplier and refills the timer")
	f.stunt_hold = true
	f.tick(T.get_float("combo.timer_s") * 3.0)
	check(f.kills == 1, "the combo waits while on a rail or rope")
	f.stunt_hold = false
	f.tick(T.get_float("combo.timer_s") * 1.1)
	check(f.kills == 0 and near(f.mult(), 1.0), "then it can lapse again, flow bonus and all")


func _aura_charge_balance(T: Node) -> void:
	print("[aura charge balance: streak model 10 x (1 + floor(streak/5)) -> aura]")
	var capacity: float = T.get_float("aura.capacity")
	var cs: float = T.get_float("aura.charge_scale")
	var base: float = T.get_float("combo.score_henchman")
	print("    capacity %.0f / charge_scale %.2f = %.0f score to fill" % [capacity, cs, capacity / cs])
	for inclusive: bool in [true, false]:
		var a = _new_node("res://systems/aura.gd")
		var score := 0.0
		var kills := 0
		var log_line := ""
		while not a.is_ready() and kills < 1000:
			kills += 1
			var s := base * _streak_mult(kills, inclusive)
			score += s
			a.add_charge(s)
			if kills % 5 == 0:
				log_line += " %d:%.0f%%" % [kills, 100.0 * a.ratio()]
		print("    %s: meter by kill%s" % ["mult counts this kill" if inclusive else "mult counts prior kills", log_line])
		check(kills >= CHAIN_KILLS_MIN and kills <= CHAIN_KILLS_MAX,
			"first Pure Aura after %d unbroken henchman kills (score %.0f; target %d-%d)" % [kills, score, CHAIN_KILLS_MIN, CHAIN_KILLS_MAX])
		a.queue_free()

	var henchmen := 0
	for sec in T.get_array("sections"):
		for w in sec["waves"]:
			henchmen += int(w["henchmen"])
	var target: int = T.get_int("aura.target_activations_per_run")
	check(target >= RUN_ACTIVATIONS_MIN and target <= RUN_ACTIVATIONS_MAX, "aura.target_activations_per_run = %d" % target)
	for kps: float in RUN_KPS:
		var r := _simulate_run(T, kps)
		check(int(r["activations"]) >= RUN_ACTIVATIONS_MIN and int(r["activations"]) <= RUN_ACTIVATIONS_MAX,
			"solo run (%d henchmen + %d captains) at %.1f kills/s: %d activations, %d kills spent inside aura, first at kill %d" %
			[henchmen, int(r["captains"]), kps, int(r["activations"]), int(r["aura_kills"]), int(r["first"])])
	for kps: float in RUN_KPS_INFO:
		var r := _simulate_run(T, kps)
		print("    info: at %.1f kills/s: %d activations, %d kills inside aura" % [kps, int(r["activations"]), int(r["aura_kills"])])
	Engine.time_scale = 1.0


## Solo run through tuning_ext.json sections at a steady kill rate. The aura pops the
## moment it is full; aura kills extend it and do not charge; lulls tick the aura down.
func _simulate_run(T: Node, kps: float) -> Dictionary:
	var a = _new_node("res://systems/aura.gd")
	var lull: float = T.get_float("waves.lull_s")
	var hs: float = T.get_float("combo.score_henchman")
	var cs: float = T.get_float("combo.score_captain")
	var streak := 0
	var aura_kills := 0
	var kill_n := 0
	var first := -1
	var captains := 0
	for sec in T.get_array("sections"):
		for w in sec["waves"]:
			var h := int(w["henchmen"])
			var c := int(w["captains"])
			captains += c
			if not a.is_active():
				streak = 0  # lull outlasted the combo timer
			var order: Array[bool] = []  # true = captain, spread through the wave
			for i in range(h):
				order.append(false)
			for i in range(c):
				order.insert((i + 1) * order.size() / (c + 1), true)
			for is_cap: bool in order:
				a.tick(1.0 / kps, 1.0 / kps)
				streak += 1
				kill_n += 1
				var s := (cs if is_cap else hs) * _streak_mult(streak, true)
				if a.is_active():
					a.on_kill()
					aura_kills += 1
				else:
					a.add_charge(s)
					if a.try_activate() and first < 0:
						first = kill_n
			a.tick(lull, lull)
	var acts: int = a.activations
	a.force_end()
	a.queue_free()
	Engine.time_scale = 1.0
	return {"activations": acts, "aura_kills": aura_kills, "first": first, "captains": captains}
