class_name Hud
extends CanvasLayer
## HUD for the LOCAL player (bind_player): "Orbit" (QD-Orbit-HUD-v2, decisions log #71).
## Laid out on the design's 1600x900 page, which scales with the view height so it also fits
## a splitscreen view. The drawn pieces hold no game state: this script feeds them.
##   HudHealth (top-centre)  : health, with the overshield added onto the same bar
##   HudDose (top-left)      : steroids
##   HudOrbit (bottom-left)  : aura ring around the burning xN, combo timer, medals, smoke prompt
##   HudAmmo (bottom-right)  : launcher, M60, rounds left, belt
##   HudCenter               : crosshair, kill mark, reload rail
##   top-right               : hostiles. Top-centre under the health: section / wave, PA text
##   centre, over all        : augment cards (AugmentDeck), downed. F1 toggles the controls list.
## Each movable piece sits in its own holder, placed by HudLayout from this seat's Settings.
## The big medal callout is HypeAnnouncer.

const PAGE_H := 900.0
const DIM := Color(0.85, 0.87, 0.9, 0.75)
const CAPTAIN := Color(1.0, 0.82, 0.2)  ## captain kill marker

var player: Player = null
var director: WaveDirector = null

var _root: Control
var _holders: Dictionary = {}  ## HudLayout piece id -> Control
var _health: HudHealth
var _dose: HudDose
var _orbit: HudOrbit
var _ammo: HudAmmo
var _center: HudCenter
var _style_pop: Label
var _head_pop: Label
var _land_cue: Label
var _land_audio: AudioStreamPlayer
var _last_mult := 1.0
var _hint_left := 0.0      ## seconds the reload result stays up
var _wave_label: Label
var _hostiles_label: Label
var _pa_label: Label
var _splash: Label
var _downed_label: Label
var _keys_help := ""
var _help: Label
var _deck: AugmentDeck
var _aura_tint: ColorRect
var _message_label: Label
var _kill_tween: Tween
var _t := 0.0


func _enabled(key: String) -> bool:
	return bool(StudioConfig.get_value("hud", key, true))


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var theme := Theme.new()
	theme.default_font = HudArt.FONT
	_root.theme = theme
	add_child(_root)
	get_viewport().size_changed.connect(_fit)
	_fit()


	_aura_tint = ColorRect.new()
	_aura_tint.color = Color(1.0, 0.8, 0.2, 0.06)
	_aura_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_aura_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aura_tint.visible = false
	_root.add_child(_aura_tint)

	_health = HudHealth.new()
	_dose = HudDose.new()
	_orbit = HudOrbit.new()
	_ammo = HudAmmo.new()
	_center = HudCenter.new()
	for id: String in HudLayout.PIECES:
		if id == "callout":
			continue  # HypeAnnouncer owns that one
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_holders[id] = holder
		_root.add_child(holder)
	for pair: Array in [["health", _health], ["steroids", _dose], ["combo", _orbit], ["ammo", _ammo]]:
		(pair[1] as Control).set_anchors_preset(Control.PRESET_FULL_RECT)
		_holders[pair[0]].add_child(pair[1])
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_center)

	_style_pop = _label("", 22, HudArt.SHIELD)
	_place(_style_pop, 0, 1, 0, 1, 290, -222, 900, -190)  # beside the ring
	_style_pop.pivot_offset = Vector2(0, 16)
	_style_pop.modulate.a = 0.0
	_holders["combo"].add_child(_style_pop)
	_head_pop = _label("", 20, HudArt.HEALTH)  # just above the crosshair
	_head_pop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_head_pop, 0.5, 0.5, 0.5, 0.5, -260, -78, 260, -46)
	_head_pop.modulate.a = 0.0
	_root.add_child(_head_pop)
	_land_cue = _label("", 28, HudArt.GOLD)  # falling: when to hit the slide key
	_land_cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_land_cue, 0.5, 0.5, 0.5, 0.5, -260, -124, 260, -84)
	_land_cue.visible = false
	_root.add_child(_land_cue)
	_land_audio = AudioStreamPlayer.new()
	add_child(_land_audio)
	Events.headshot.connect(_on_headshot)
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.landed.connect(_on_landed)
	Events.reload_beat.connect(_on_reload_beat)
	Events.juice_stage_changed.connect(_on_mass_stage)

	_hostiles_label = _label("", 24, HudArt.HOSTILE, HudArt.EDGE)
	_hostiles_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_hostiles_label, 1, 0, 1, 0, -326, 32, -26, 64)
	_holders["hostiles"].add_child(_hostiles_label)
	_wave_label = _label("", 20, HudArt.WHITE)
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_wave_label, 0, 0, 1, 0, 0, 86, 0, 114)
	_holders["wave"].add_child(_wave_label)
	_pa_label = _label("", 18, HudArt.SHIELD)
	_pa_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pa_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(_pa_label, 0.2, 0, 0.8, 0, 0, 120, 0, 170)
	_holders["pa"].add_child(_pa_label)
	_message_label = _label("", 20, Color.WHITE)
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(_message_label, 0.5, 0, 0.5, 0, -360, 706, 360, 762)
	_holders["messages"].add_child(_message_label)

	_splash = _label("", 72, HudArt.GOLD)
	_splash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_splash, 0, 0.3, 1, 0.3, 0, 0, 0, 90)
	_splash.modulate.a = 0.0
	_root.add_child(_splash)
	_downed_label = _label("DOWNED", 80, HudArt.HEALTH)
	_downed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_downed_label, 0, 0.42, 1, 0.42, 0, 0, 0, 100)
	_downed_label.visible = false
	_root.add_child(_downed_label)

	# --- controls help (top-left)
	_help = _label("WASD move   SHIFT sprint   LMB fire\n"
		+ "R reload, R again in the bright zone\n"
		+ "SPACE grab a rail or rope, again to let go\n"
		+ "C / Ctrl knee slide (land with it to walk off a fall)\n"
		+ "F melee   Q Pure Aura   E cigar   H handshake\n"
		+ "G swap weapon   V view   ESC menu\n"
		+ "F2 levels   F5 restart   F8 skip wave\n"
		+ "F3 voice lines   F4 medal text   F6 dev tweaks\n"
		+ "F1 hide this list", 13, DIM)
	_keys_help = _help.text
	_help.add_theme_font_override("font", ThemeDB.fallback_font)
	_place(_help, 0, 0, 0, 0, 36, 150, 396, 380)
	_holders["controls"].add_child(_help)
	_help.visible = _help_wanted()

	# --- augment cards (centre): this player's own deck
	_deck = AugmentDeck.new()
	_deck.set_anchors_preset(Control.PRESET_FULL_RECT)
	_deck.pick_requested.connect(func(card_id: String) -> void: RunState.pick_upgrade(card_id))
	_deck.reroll_requested.connect(func(slot: int) -> void: RunState.reroll_card(slot))
	_root.add_child(_deck)

	Events.wave_started.connect(_on_wave_started)
	Events.wave_cleared.connect(_on_wave_cleared)
	Events.medal_earned.connect(_on_medal)
	Events.style_action.connect(_on_style_action)
	Events.hud_message.connect(_on_hud_message)
	Events.upgrade_offered.connect(_on_upgrade_offered)
	Events.upgrade_picked.connect(_on_upgrade_picked)
	Events.steroid_crate_taken.connect(_on_steroid_crate)
	Events.run_completed.connect(_on_run_completed)
	Events.settings_changed.connect(_on_settings_changed)
	for id: String in ["health", "steroids", "ammo", "hostiles", "wave", "messages", "controls"]:
		_holders[id].visible = _enabled(id)
	_holders["pa"].visible = _enabled("announcements")
	_splash.visible = _enabled("announcements")
	_fit()


func bind_player(p: Player) -> void:
	player = p
	_fit()
	_help_layer_visible(not _deck.is_open())


func _seat() -> int:
	return player.seat if player != null else 0


func _on_settings_changed(changed_seat: int, key: String) -> void:
	if changed_seat != _seat():
		return
	if key == "hud_layout":
		_fit()
	elif key == "show_controls":
		_help_layer_visible(not _deck.is_open())


func set_director(d: WaveDirector) -> void:
	director = d


func is_picking_upgrade() -> bool:
	return _deck.is_open()


func _help_wanted() -> bool:
	return Settings.get_player(_seat(), "show_controls")


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F4:
		# F4: hide / show the multiplier number, medal and style pops and the big medal callouts
		var on := not bool(Settings.get_player(_seat(), "medal_text"))
		Settings.set_player(_seat(), "medal_text", on)
		_flash(_message_label, "Medal and multiplier text %s (F4)" % ("on" if on else "off"), 1.5)
		return
	if event.is_action_pressed("toggle_help"):
		Settings.set_player(_seat(), "show_controls", not _help_wanted())


func _help_layer_visible(allowed: bool) -> void:
	_help.visible = allowed and _help_wanted()


func _process(delta: float) -> void:
	if _help.visible:
		_help.text = Pad.guide() if Pad.active else _keys_help
	_t += delta
	var texts: bool = Settings.get_player(_seat(), "medal_text")
	_style_pop.self_modulate.a = 1.0 if texts and _enabled("style") else 0.0
	_head_pop.self_modulate.a = 1.0 if texts and _enabled("headshot") else 0.0
	if player == null:
		return
	_feed_orbit(texts)
	_feed_vitals()
	_feed_ammo()
	_feed_center(delta)
	var lc := player.landing.cue
	_land_cue.visible = _enabled("landing") and lc != Landing.Cue.NONE
	_land_cue.text = ("[B] " if Pad.active else "[C] ") + ("SLIDE!" if lc == Landing.Cue.NOW else "GET READY")
	_land_cue.modulate = Color.WHITE if lc == Landing.Cue.NOW else Color(1, 1, 1, 0.45)
	_aura_tint.visible = _enabled("aura_tint") and player.aura.is_active()
	_downed_label.visible = _enabled("downed") and player.downed
	if director != null and RunState.wave_active:
		_hostiles_label.text = "HOSTILES: %d" % director.remaining_in_wave()
	else:
		_hostiles_label.text = ""


func _feed_orbit(texts: bool) -> void:
	var c := player.combo
	var a := player.aura
	var active := c.is_active()
	var m := c.mult()
	if m > _last_mult + 0.001:
		_tween_prop(_orbit, "pop", 1.3, 1.0, 0.16)
	_last_mult = m
	_orbit.mult = m
	_orbit.mult_max = Tuning.get_float("combo.max_mult")
	_orbit.active = active
	_orbit.show_number = texts and _enabled("combo")
	var held := c.hold_left() > 0.0
	_orbit.timer = 1.0 if c.frozen or held else c.timer_ratio()

	_orbit.aura = minf(a.ratio(), 1.0)
	_orbit.aura_full = a.is_ready()
	_orbit.aura_on = a.is_active()
	_orbit.draining = player.draining_aura
	_orbit.aura_text = "AURA %.1fs" % a.remaining() if a.is_active() else "AURA %d%%" % floori(a.ratio() * 100.0 + 0.001)

	_orbit.cue = ""
	_orbit.cue_sub = ""
	_orbit.cue_fades = false
	var window := c.window_kind() != ""
	if player.style.is_exposed():
		_orbit.cue = "COMBO HELD" if active and held else "SMOKE BREAK"
		_orbit.cue_sub = "CAN'T FIRE"
	elif active and held:
		_orbit.cue = "COMBO HELD"
	elif active and player.style.cigar_ready():
		_orbit.cue = "[LEFT] SMOKE" if Pad.active else "[E] SMOKE"
		_orbit.cue_sub = "+%s MULT" % _fmt_mult(Tuning.get_float("style.mult_bonus") + Tuning.get_mod("style.mult_bonus_add", 0.0)) if window else "HOLD COMBO"
		_orbit.cue_fades = true
	if window and not player.style.is_exposed() and player.style.find_handshake_partner() != null:
		_orbit.cue_sub = "[RIGHT] HANDSHAKE" if Pad.active else "[H] HANDSHAKE"

	if c.kills == 0 and not _orbit.medals.is_empty():
		_orbit.medals.clear()
	_orbit.show_medals = texts and _enabled("medals")
	_orbit.refresh(_t)


func _feed_vitals() -> void:
	_health.health = maxf(player.health, 0.0)
	_health.health_max = Tuning.get_float("player.health")
	_health.shield = player.aura.overshield if player.aura.is_active() else 0.0
	_health.refresh(_t)
	_dose.dose = player.juice.mass
	_dose.dose_name = _steroid_name(player.juice.stage)
	_dose.refresh()


## Nearly out: the belt number goes red and the reload prompt shows.
func _belt_low() -> bool:
	return not player.aura.is_active() and player.m60.belt < player.m60.belt_size() / 6


func _feed_ammo() -> void:
	var g := player.grenade_launcher
	_ammo.left = player.m60.belt
	_ammo.belt_size = player.m60.belt_size()
	_ammo.unlimited = player.aura.is_active()
	_ammo.low = _belt_low()
	_ammo.has_launcher = player.has_grenade_launcher
	_ammo.launcher_out = player.current_weapon == "gl"
	_ammo.launcher_text = ("[Y] %d/%d" if Pad.active else "[G] %d/%d") % [g.in_drum, Tuning.get_int("grenade_launcher.drum")]
	if _ammo.unlimited:
		_ammo.launcher_text = "[Y]" if Pad.active else "[G]"
	elif g.reserve > 0:
		_ammo.launcher_text += " +%d" % g.reserve
	_ammo.refresh(_t)


func _feed_center(delta: float) -> void:
	var g := player.m60
	_hint_left = maxf(_hint_left - delta / maxf(Engine.time_scale, 0.05), 0.0)
	_center.rail = g.reloading and g.visible
	_center.progress = g.reload_progress()
	_center.zone_at = g.zone_at
	_center.zone_w = Tuning.get_float("m60.reload_zone_w")
	_center.perfect_w = Tuning.get_float("m60.reload_perfect_w")
	_center.pin_color = HudArt.DOSE if g.reload_hit else (HudArt.HEALTH if g.reload_tried else Color.WHITE)
	if _hint_left <= 0.0:
		var low := g.visible and not g.reloading and not player.downed and _belt_low()
		_center.hint = ("[X] RELOAD" if Pad.active else "[R] RELOAD") if low else ""
		_center.hint_fades = low
	if _center.rail and not g.reload_tried:
		_center.hint = "[X] TIME IT" if Pad.active else "[R] TIME IT"
		_center.hint_fades = false
	_center.refresh(_t)


func _steroid_name(stage: int) -> String:
	var names: Array = Tuning.get_value("hud.steroid_names", [])
	return str(names[stage]) if stage < names.size() else Juice.STAGE_NAMES[stage]


func _fmt_mult(m: float) -> String:
	return str(int(m)) if is_equal_approx(m, roundf(m)) else "%.1f" % m


# ------------------------------------------------------------------ events
func _for_me(p: Node) -> bool:
	return p == null or p == player


func _on_wave_started(section_index: int, wave_index: int, wave_count: int) -> void:
	_flash(_wave_label, "SECTION %d  -  WAVE %d / %d" % [section_index + 1, wave_index + 1, wave_count], 3.0)


func _on_wave_cleared(_section_index: int, _wave_index: int) -> void:
	_flash(_wave_label, "WAVE CLEARED", 2.5)


## A medal joins the row (the last three of this combo show), stamped with its kill count.
func _on_medal(p: Node, medal: String, big: bool) -> void:
	if not _for_me(p):
		return
	var streak := int(medal.get_slice(" ", 0))
	if not HudArt.MEDALS.has(streak):
		return
	_orbit.medals.append(streak)
	_tween_prop(_orbit, "medal_pop", 1.6 if big else 1.35, 1.0, 0.18)


## Crosshair kill confirm: snaps in, gone in a blink. Red for a headshot, gold for a captain.
func _on_enemy_killed(_enemy: Node3D, killer: Node, is_captain: bool, cause: String) -> void:
	if player == null or killer != player:
		return
	var tint := Color.WHITE
	if is_captain:
		tint = CAPTAIN
	elif cause == "headshot":
		tint = HudArt.HEALTH
	if _kill_tween != null and _kill_tween.is_valid():
		_kill_tween.kill()
	_center.kill_color = tint
	_center.kill_scale = 1.6 if is_captain else 1.35
	_kill_tween = create_tween().set_ignore_time_scale(true)
	_kill_tween.tween_property(_center, "kill_scale", 1.0, 0.07)
	_kill_tween.tween_property(_center, "kill_color:a", 0.0, 0.12)


func _on_headshot(p: Node, _enemy: Node3D, killed: bool) -> void:
	if killed and _for_me(p):
		_flash(_head_pop, "HEADSHOT  x%s SCORE" % _fmt_mult(Tuning.get_float("combo.score_headshot_bonus")), 0.6)


func _on_landed(p: Node, _impact: float, share: float, clean: bool) -> void:
	if p != player:
		return
	_land_audio.stream = ProceduralSfx.belt("perfect") if clean else ProceduralSfx.death_thud(0)
	_land_audio.volume_db = -6.0 if clean else 2.0
	_land_audio.play()
	if not clean:
		player.add_fire_shake(INF)
	if not _enabled("landing"):
		return
	if clean:
		_flash(_message_label, "CLEAN LANDING", 1.2)
	else:
		_flash(_message_label, "HARD LANDING  -%d%%   slide as you land to walk it off" % roundi(share * 100.0), 2.2)


func _on_mass_stage(p: Node, stage: int, up: bool) -> void:
	if _for_me(p) and up:
		_tween_prop(_dose, "pop", 2.0, 1.0, 0.9)
		_flash(_message_label, _steroid_name(stage), 2.5)


func _on_reload_beat(p: Node, beat: String) -> void:
	if not _for_me(p):
		return
	var say := {"good": "FAST RELOAD", "perfect": "PERFECT RELOAD", "jam": "MISSED TIMING", "done": "RELOADED"}
	_hint_left = 1.3 if say.has(beat) else 0.0
	_center.hint = str(say.get(beat, ""))
	_center.hint_fades = false


func _on_style_action(p: Node, action: String, gain: float, in_window: bool) -> void:
	if not _for_me(p):
		return
	var names := {"cigar": "CIGAR", "handshake": "FIRM HANDSHAKE", "dont_look": "DON'T LOOK BACK", "perfect_reload": "PERFECT RELOAD"}
	var label := str(names.get(action, action))
	if in_window:
		_style_pop.add_theme_color_override("font_color", HudArt.SHIELD)
		_flash(_style_pop, "%s  +%s" % [label, _fmt_mult(gain)] if gain > 0.0 else "%s  (MAX)" % label, 1.8)
		_pop(_style_pop)
	else:
		_style_pop.add_theme_color_override("font_color", DIM)
		_flash(_style_pop, "%s  - no bonus, wait for the prompt" % label, 1.5)


func _on_hud_message(p: Node, text: String, seconds: float) -> void:
	if not _for_me(p):
		return
	if text.begins_with("PA:"):
		_flash(_pa_label, text, seconds)
	elif text.begins_with("SECTION"):
		_flash(_wave_label, text, seconds)
	else:
		_flash(_message_label, text, seconds)


func _on_run_completed() -> void:
	_splash.text = "RUN COMPLETE"
	_splash.modulate.a = 1.0
	var next := "Your augment is in the container past the final door." if not get_tree().get_nodes_in_group(AugmentContainer.GROUP).is_empty() else "Your upgrades carry on: F2 for the next level."
	_flash(_message_label, "Best multiplier: x%s.   %s" % [_fmt_mult(player.combo.best_mult) if player != null else "1", next], 30.0)


func _on_steroid_crate(p: Node, mass: float) -> void:
	if p == player:
		_flash(_message_label, "STEROIDS  +%d" % roundi(mass) if mass >= 0.5 else "STEROIDS  -  already maxed", 2.0)


func _on_upgrade_offered(cards: Array) -> void:
	var ranks: Array[int] = []
	var rerolls: Array[bool] = []
	for i in range(cards.size()):
		ranks.append(RunState.picked.count(str((cards[i] as Dictionary).get("id", ""))) + 1)
		rerolls.append(RunState.can_reroll(i))
	var why := "LEVEL CLEARED" if RunState.run_complete else "SECTION CLEARED"
	_deck.show_offer(cards, ranks, rerolls, "%s - %d PICKS LEFT" % [why, RunState.picks_left] if RunState.picks_left > 1 else why + " - PICK ONE")
	_help_layer_visible(not _deck.is_open())
	if _deck.is_open():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if RunState.run_complete:  # the cards are what the level-end text pointed at
			_splash.modulate.a = 0.0
			_flash(_message_label, "", 0.01)


func _on_upgrade_picked(card_id: String) -> void:
	_deck.send_off(card_id)
	_help_layer_visible(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var card := RunState.pool.find(card_id)
	_flash(_message_label, "TAKEN: %s%s" % [str(card.get("name", card_id)), ("  -  Menu > Levels" if Pad.active else "  -  F2 for the next level") if RunState.run_complete else ""], 12.0 if RunState.run_complete else 2.0)


# ------------------------------------------------------------------ building blocks
## Quick scale punch for feedback pops (presentation only, real time so slow-mo can't drag it).
func _pop(c: Control, from: float = 1.35) -> void:
	if c.has_meta("pop"):
		var old: Tween = c.get_meta("pop")
		if old != null and old.is_valid():
			old.kill()
	c.scale = Vector2(from, from)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(c, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	c.set_meta("pop", tw)


func _flash(l: Control, text: String, seconds: float) -> void:
	if l is Label:
		(l as Label).text = text
	l.modulate.a = 1.0
	var key := "tween"
	if l.has_meta(key):
		var old: Tween = l.get_meta(key)
		if old != null and old.is_valid():
			old.kill()
	var tw := create_tween()
	tw.tween_interval(maxf(seconds, 0.1))
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	l.set_meta(key, tw)


func _label(text: String, font_px: int, color: Color, edge: Color = HudArt.INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", edge)
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.3))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Page units are 1600x900: same proportions at any window or splitscreen size.
func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	var k := maxf(view.y / PAGE_H, 0.01)
	_root.scale = Vector2(k, k)
	get_viewport().oversampling_override = k  # text stays sharp at any size
	_root.size = view / k
	for id: String in _holders:
		HudLayout.apply(_holders[id], id, _seat(), _root.size)


## Snap a drawn piece's value and ease it back (real time, so slow-mo can't drag it).
func _tween_prop(o: Object, prop: String, from: float, to: float, seconds: float) -> void:
	var key := "tw_" + prop
	if o.has_meta(key):
		var old: Tween = o.get_meta(key)
		if old != null and old.is_valid():
			old.kill()
	o.set(prop, from)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(o, prop, to, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	o.set_meta(key, tw)


func _place(c: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, o_r: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = o_r
	c.offset_bottom = ob
