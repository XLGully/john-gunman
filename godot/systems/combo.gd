class_name Combo
extends Node
## Per-player combo: ONE multiplier "xN" (director correction, decisions log #31).
##
##   mult = min(1 + medals * combo.medal_mult_step + style_bonus, combo.max_mult)
##   medals      = floor(streak / combo.medal_every_kills)   (5, 10, 15 ... unbounded)
##   style_bonus = + style.mult_bonus per style action landed INSIDE a timing window
##
##                 + whatever chained stunts earned (add_flow, see Traversal)
##                 + m60.reload_perfect_mult_bonus per perfect reload (add_perfect_reload)
##
## Timing window (style.window_s, shown as a prompt with a shrinking bar): opens on every
## medal; any style action inside it scores (one per window).
## stunt_hold: the timer waits while you are on a rail or rope.
## Cigar hold: hold(seconds) freezes the combo timer (smoke break bridges a lull).
## Outside a window a style action still plays but scores nothing.
##
## Every kill (and every landed style action) refreshes the timer (combo.timer_s +
## combo.timer_add). Timer lapse or being downed resets to x1. There is no banking:
## score streams into the aura meter as it is earned (see Player).

const STYLE_ACTIONS: Array[String] = ["cigar", "handshake", "dont_look"]
const WINDOW_MEDAL := "medal"

var owner_player: Node = null
var auto_tick := true
var frozen := false  ## true during Pure Aura: the chain cannot drop

var kills := 0  ## current streak
var best_kills := 0
var best_mult := 1.0
var timer := 0.0
var style_bonus := 0.0
var traversal_bonus := 0.0  ## set by Traversal while grinding / swinging / sliding
var time_since_kill := INF

var _medal_window_t := 0.0
var stunt_hold := false
var _hold_t := 0.0


func _process(delta: float) -> void:
	if auto_tick:
		tick(delta)


func timer_max() -> float:
	return Tuning.get_float("combo.timer_s") + Tuning.get_mod("combo.timer_add", 0.0)


func window_s() -> float:
	return Tuning.get_float("style.window_s") + Tuning.get_mod("style.window_add", 0.0)


func medal_count() -> int:
	return floori(float(kills) / float(maxi(Tuning.get_int("combo.medal_every_kills"), 1)))


## The one multiplier a kill scores at.
func mult() -> float:
	var m := 1.0 + Tuning.get_mod("combo.base_mult_add", 0.0) + float(medal_count()) * Tuning.get_float("combo.medal_mult_step") + style_bonus + traversal_bonus
	return minf(m, Tuning.get_float("combo.max_mult"))


## Compatibility aliases (weapons/m60.gd Momentum reads base_mult). Both = mult().
func base_mult() -> float:
	return mult()


func total_mult() -> float:
	return mult()


func is_active() -> bool:
	return kills > 0 or style_bonus > 0.0


func timer_ratio() -> float:
	if not is_active():
		return 0.0
	return clampf(timer / maxf(timer_max(), 0.001), 0.0, 1.0)


## Registers a kill and returns the score it is worth (base_score * mult()).
func register_kill(base_score: float) -> float:
	kills += 1
	best_kills = maxi(best_kills, kills)
	timer = timer_max()
	time_since_kill = 0.0
	var every := maxi(Tuning.get_int("combo.medal_every_kills"), 1)
	if kills % every == 0:
		_award_medal()
	else:
		# A named milestone between scoring ticks is cosmetic only.
		var names: Dictionary = Tuning.get_value("medals.named_streaks", {})
		if names.has(str(kills)):
			_emit_streak_label()
	best_mult = maxf(best_mult, mult())
	_emit_changed()
	return base_score * mult()


## Which timing window is open right now: "medal" or "".
func window_kind() -> String:
	if _medal_window_t > 0.0:
		return WINDOW_MEDAL
	return ""


## 1 -> 0 over the open window (0 when none is open). Drives the HUD timer bar.
func window_ratio() -> float:
	var left := 0.0
	if _medal_window_t > 0.0:
		left = _medal_window_t
	return clampf(left / maxf(window_s(), 0.001), 0.0, 1.0)


func is_in_window() -> bool:
	return _medal_window_t > 0.0


## Smoke break: freezes the combo timer for `seconds` and tops it up, so a cigar
## can carry the streak through a lull between waves.
func hold(seconds: float) -> void:
	if not is_active():
		return
	_hold_t = maxf(_hold_t, seconds)
	timer = timer_max()


func hold_left() -> float:
	return _hold_t


## A style action happened. Inside a window it bumps the multiplier by
## style.mult_bonus (+ style.mult_bonus_add) and consumes that window; outside it
## scores nothing. Returns the multiplier gain actually applied.
func add_style(action: String) -> float:
	if not STYLE_ACTIONS.has(action):
		push_warning("Combo: unknown style action '%s'" % action)
		return 0.0
	var in_window := is_in_window()
	var applied := 0.0
	if in_window:
		var before := mult()
		style_bonus += Tuning.get_float("style.mult_bonus") + Tuning.get_mod("style.mult_bonus_add", 0.0)
		applied = mult() - before
		_medal_window_t = 0.0
		timer = timer_max()
		best_mult = maxf(best_mult, mult())
	Events.style_action.emit(owner_player, action, applied, in_window)
	if in_window:
		_emit_changed()
	return applied


## Chained stunts: adds straight to the multiplier (it lasts as long as the combo) and
## tops the timer up. Returns the gain actually applied.
func add_flow(gain: float) -> float:
	var before := mult()
	style_bonus += gain
	timer = timer_max()
	best_mult = maxf(best_mult, mult())
	_emit_changed()
	return mult() - before


## A dead-centre reload: adds to the multiplier like a stunt does. Returns the gain applied.
func add_perfect_reload() -> float:
	var gain := add_flow(Tuning.get_float("m60.reload_perfect_mult_bonus"))
	Events.style_action.emit(owner_player, "perfect_reload", gain, true)
	return gain


func tick(dt: float) -> void:
	time_since_kill += dt
	_medal_window_t = maxf(_medal_window_t - dt, 0.0)
	if _hold_t > 0.0:
		_hold_t = maxf(_hold_t - dt, 0.0)
		return
	if is_active() and not frozen and not stunt_hold:
		timer -= dt
		if timer <= 0.0:
			reset()


func reset() -> void:
	_medal_window_t = 0.0
	_hold_t = 0.0
	if kills == 0 and style_bonus == 0.0 and timer == 0.0:
		return
	kills = 0
	style_bonus = 0.0
	timer = 0.0
	_emit_changed()


func _award_medal() -> void:
	_medal_window_t = window_s()
	_emit_streak_label()
	Events.style_window_opened.emit(owner_player, WINDOW_MEDAL, window_s())


func _emit_streak_label() -> void:
	var named: Variant = Tuning.get_value("medals.named_streaks", {})
	var label := "%d STREAK" % kills
	if named is Dictionary and (named as Dictionary).has(str(kills)):
		label += "  " + str((named as Dictionary)[str(kills)])
	Events.medal_earned.emit(owner_player, label, kills >= Tuning.get_int("medals.splash_threshold"))


func notify_changed() -> void:
	_emit_changed()


func _emit_changed() -> void:
	Events.combo_changed.emit(owner_player, kills, mult())
