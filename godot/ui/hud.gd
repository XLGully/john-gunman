class_name Hud
extends CanvasLayer
## Code-built HUD for the LOCAL player (bind_player). Layout:
##   bottom-left  : the scoring cluster, bottom to top:
##                  aura bar (glows "Q - PURE AURA" when full) > aura label >
##                  thin combo timer line > big "xN" multiplier (medal + style pops
##                  beside it) > style timing-window prompt with a shrinking bar
##   bottom-centre: health + weapon
##                  with a thin steroid mass bar (1-100) under the aura bar
##   centre       : crosshair, belt reload bar, headshot and flow pops, aura quip, upgrade cards, downed, PURE AURA splash
##   top-centre   : section / wave / PA text, hostiles left
##   top-left     : controls (F1 toggles)

const GOLD := Color(1.0, 0.82, 0.2)
const CYAN := Color(0.4, 0.9, 1.0)
const RED := Color(1.0, 0.3, 0.25)
const GREEN := Color(0.55, 1.0, 0.35)
const DIM := Color(0.75, 0.75, 0.75, 0.7)

var player: Player = null
var director: WaveDirector = null

var _root: Control
var _combo_mult: Label
var _combo_bar: ProgressBar
var _medal_pop: Label
var _style_pop: Label
var _head_pop: Label
var _prompt_label: Label
var _prompt_bar: ProgressBar
var _aura_label: Label
var _aura_bar: ProgressBar
var _aura_fill: StyleBoxFlat
var _aura_glow: ColorRect
var _last_mult := 1.0
var _mass_bar: ProgressBar
var _mass_label: Label
var _mass_fill: StyleBoxFlat
var _reload_root: Control
var _reload_zone: ColorRect
var _reload_perfect: ColorRect
var _reload_mark: ColorRect
var _reload_label: Label
var _flow_pop: Label
var _health_bar: ProgressBar
var _weapon_label: Label
var _wave_label: Label
var _hostiles_label: Label
var _pa_label: Label
var _quip_label: Label
var _splash: Label
var _downed_label: Label
var _help: Label
var _cards_root: Control
var _pick_title: Label
var _cards_box: HBoxContainer
var _aura_tint: ColorRect
var _message_label: Label
var _kill_mark: Control      ## X around the crosshair when YOUR kill lands
var _kill_tween: Tween
var _t := 0.0


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_aura_tint = ColorRect.new()
	_aura_tint.color = Color(1.0, 0.8, 0.2, 0.07)
	_aura_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_aura_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aura_tint.visible = false
	_root.add_child(_aura_tint)

	_build_crosshair()

	# --- scoring cluster (bottom-left): offsets from the bottom-left corner
	_aura_glow = ColorRect.new()
	_aura_glow.color = Color(1.0, 0.85, 0.3, 0.0)
	_aura_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_aura_glow, 0, 1, 0, 1, 16, -88, 452, -16)
	_root.add_child(_aura_glow)
	_aura_bar = _bar(GOLD, Vector2(420, 24))
	_aura_fill = _aura_bar.get_theme_stylebox("fill") as StyleBoxFlat
	_place(_aura_bar, 0, 1, 0, 1, 24, -48, 444, -24)
	_root.add_child(_aura_bar)
	_mass_bar = _bar(GREEN, Vector2(420, 6))
	_mass_fill = _mass_bar.get_theme_stylebox("fill") as StyleBoxFlat
	_place(_mass_bar, 0, 1, 0, 1, 24, -20, 444, -14)
	_root.add_child(_mass_bar)
	_mass_label = _label("NATTY  1", 20, GREEN)
	_place(_mass_label, 0, 1, 0, 1, 456, -34, 760, -6)
	_root.add_child(_mass_label)
	_aura_label = _label("AURA 0%", 24, GOLD)
	_place(_aura_label, 0, 1, 0, 1, 24, -84, 444, -50)
	_root.add_child(_aura_label)
	_combo_bar = _bar(Color.WHITE, Vector2(300, 4))
	_place(_combo_bar, 0, 1, 0, 1, 24, -94, 324, -90)
	_root.add_child(_combo_bar)
	_combo_mult = _label("x1", 84, GOLD)
	_place(_combo_mult, 0, 1, 0, 1, 24, -200, 224, -94)
	_combo_mult.pivot_offset = Vector2(0, 100)
	_root.add_child(_combo_mult)
	_medal_pop = _label("", 30, GOLD)
	_place(_medal_pop, 0, 1, 0, 1, 210, -184, 700, -148)
	_medal_pop.modulate.a = 0.0
	_medal_pop.pivot_offset = Vector2(0, 18)
	_root.add_child(_medal_pop)
	_style_pop = _label("", 26, CYAN)
	_place(_style_pop, 0, 1, 0, 1, 210, -146, 700, -112)
	_style_pop.modulate.a = 0.0
	_root.add_child(_style_pop)
	_head_pop = _label("", 24, Color(1.0, 0.35, 0.25))  # just above the crosshair
	_head_pop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_head_pop, 0.5, 0.5, 0.5, 0.5, -160, -74, 160, -40)
	_head_pop.modulate.a = 0.0
	_root.add_child(_head_pop)
	Events.headshot.connect(_on_headshot)
	Events.enemy_killed.connect(_on_enemy_killed)
	_flow_pop = _label("", 34, CYAN)
	_flow_pop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_flow_pop, 0.5, 0.5, 0.5, 0.5, -400, 96, 400, 140)
	_flow_pop.pivot_offset = Vector2(400, 20)
	_flow_pop.modulate.a = 0.0
	_root.add_child(_flow_pop)
	Events.flow_chained.connect(_on_flow)
	Events.reload_beat.connect(_on_reload_beat)
	Events.juice_rank_changed.connect(_on_mass_rank)
	_build_reload_bar()
	_prompt_label = _label("", 30, CYAN)
	_place(_prompt_label, 0, 1, 0, 1, 24, -262, 700, -222)
	_root.add_child(_prompt_label)
	_prompt_bar = _bar(CYAN, Vector2(420, 8))
	_place(_prompt_bar, 0, 1, 0, 1, 24, -218, 444, -210)
	_root.add_child(_prompt_bar)

	# --- health + weapon (bottom-centre)
	var mid_box := VBoxContainer.new()
	_place(mid_box, 0.5, 1, 0.5, 1, -160, -80, 160, -24)
	_root.add_child(mid_box)
	_weapon_label = _label("M60  UNLIMITED", 20, Color.WHITE)
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid_box.add_child(_weapon_label)
	_health_bar = _bar(Color(0.35, 0.9, 0.35), Vector2(320, 14))
	mid_box.add_child(_health_bar)

	# --- top-centre text
	_wave_label = _label("", 34, Color.WHITE)
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_wave_label, 0, 0, 1, 0, 0, 24, 0, 70)
	_root.add_child(_wave_label)
	_hostiles_label = _label("", 20, RED)
	_hostiles_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_hostiles_label, 0, 0, 1, 0, 0, 70, 0, 100)
	_root.add_child(_hostiles_label)
	_pa_label = _label("", 20, Color(0.75, 1.0, 0.75))
	_pa_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pa_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(_pa_label, 0.2, 0, 0.8, 0, 0, 104, 0, 160)
	_root.add_child(_pa_label)
	_message_label = _label("", 22, Color.WHITE)
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_message_label, 0, 0.62, 1, 0.62, 0, 0, 0, 30)
	_root.add_child(_message_label)

	# --- one-liner pop (centre-low) + aura splash
	_quip_label = _label("", 40, Color.WHITE)
	_quip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_quip_label, 0, 0.68, 1, 0.68, 0, 0, 0, 50)
	_root.add_child(_quip_label)
	_splash = _label("", 72, GOLD)
	_splash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_splash, 0, 0.3, 1, 0.3, 0, 0, 0, 90)
	_splash.modulate.a = 0.0
	_root.add_child(_splash)
	_downed_label = _label("DOWNED", 80, RED)
	_downed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_downed_label, 0, 0.42, 1, 0.42, 0, 0, 0, 100)
	_downed_label.visible = false
	_root.add_child(_downed_label)

	# --- controls help (top-left)
	_help = _label("WASD walk   SHIFT sprint (running away costs aura)   SPACE grab rail or rope\n"
		+ "LMB fire (hipfire only)   Q Pure Aura (full meter)   G swap power weapon\n"
		+ "R reload (R again in the marked zone slams the belt in)   E cigar (smoke break holds the combo)   3 handshake (dummy)\n"
		+ "SPACE near a yellow rail: GRIND   SPACE at a rope end: SWING (SPACE again lets go)   C / Ctrl: KNEE SLIDE  - chain them for FLOW\n"
		+ "V third/first person   ESC free mouse   F5 restart   F7 reload tuning   F8 skip wave   F2 levels   F3 medal voice   F4 medal/mult text   F1 hide", 15, DIM)
	_place(_help, 0, 0.33, 0, 0.33, 16, 0, 760, 90)
	_root.add_child(_help)

	# --- upgrade cards (centre)
	_cards_root = VBoxContainer.new()
	_place(_cards_root, 0.5, 0.5, 0.5, 0.5, -520, -170, 520, 170)
	_cards_root.visible = false
	_root.add_child(_cards_root)
	_pick_title = _label("SECTION CLEARED - PICK ONE", 32, GOLD)
	_pick_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cards_root.add_child(_pick_title)
	_cards_box = HBoxContainer.new()
	_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_box.add_theme_constant_override("separation", 20)
	_cards_root.add_child(_cards_box)

	Events.wave_started.connect(_on_wave_started)
	Events.wave_cleared.connect(_on_wave_cleared)
	Events.medal_earned.connect(_on_medal)
	Events.one_liner_said.connect(_on_one_liner)
	Events.style_action.connect(_on_style_action)
	Events.hud_message.connect(_on_hud_message)
	Events.upgrade_offered.connect(_on_upgrade_offered)
	Events.upgrade_picked.connect(_on_upgrade_picked)
	Events.run_completed.connect(_on_run_completed)


func bind_player(p: Player) -> void:
	player = p


func set_director(d: WaveDirector) -> void:
	director = d


func is_picking_upgrade() -> bool:
	return _cards_root.visible


var _help_wanted := true


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F4:
		# F4: hide / show the multiplier number, medal and style pops and the big medal callouts
		HypeAnnouncer.text_visible = not HypeAnnouncer.text_visible  # persists across F5 restarts
		_flash(_message_label, "Medal text %s (F4)" % ("on" if HypeAnnouncer.text_visible else "off"), 1.5)
		return
	if event.is_action_pressed("toggle_help"):
		_help_wanted = not _help_wanted
		_help.visible = _help_wanted and not _cards_root.visible


func _help_layer_visible(allowed: bool) -> void:
	_help.visible = allowed and _help_wanted


func _process(delta: float) -> void:
	_t += delta
	var text_a := 1.0 if HypeAnnouncer.text_visible else 0.0
	for l: Label in [_combo_mult, _medal_pop, _style_pop, _head_pop, _flow_pop]:
		l.self_modulate.a = text_a
	if player == null:
		return
	var c := player.combo
	var active := c.is_active()
	var m := c.mult()
	_combo_mult.text = "x%s" % _fmt_mult(m)
	_combo_mult.modulate = Color.WHITE if active else Color(1, 1, 1, 0.45)
	if m > _last_mult + 0.001:
		_pop(_combo_mult)
	_last_mult = m
	_combo_bar.value = 1.0 if (c.frozen or c.hold_left() > 0.0) and active else c.timer_ratio()
	_combo_bar.visible = active

	var kind := c.window_kind()
	var smoke_hint := kind == "" and active and c.hold_left() <= 0.0 and not c.frozen 		and c.timer_ratio() < 0.5 and player.style.cigar_ready()
	var tv := player.traversal
	var flow := kind == "" and tv.flow_links() > 0 and tv.mode == Traversal.Mode.NONE
	_prompt_label.visible = kind != "" or smoke_hint or flow
	_prompt_bar.visible = kind != "" or flow
	if flow:
		_prompt_label.text = "KEEP IT FLOWING - next rail, rope or slide"
		_prompt_label.modulate = Color.WHITE
		_prompt_bar.value = tv.flow_ratio()
	elif smoke_hint:
		_prompt_label.text = "[E] SMOKE BREAK - keep the combo alive"
		_prompt_label.modulate = Color(1, 0.7, 0.35, 0.6 + 0.2 * sin(_t * 6.0))
	elif kind != "":
		var txt := "[E] LIGHT A CIGAR"
		if player.style.find_handshake_partner() != null:
			txt += "   [3] SHAKE HANDS"
		_prompt_label.text = txt
		_prompt_bar.value = c.window_ratio()
		_prompt_label.modulate = Color(1, 1, 1, 0.75 + 0.25 * sin(_t * 12.0))

	var a := player.aura
	_aura_bar.value = minf(a.ratio(), 1.0)
	_aura_tint.visible = a.is_active()
	_aura_glow.color.a = 0.0
	if a.is_active():
		_aura_label.text = "PURE AURA  %.1fs" % a.remaining()
		_aura_fill.bg_color = Color(1.0, 0.95, 0.5)
	elif a.is_ready():
		var pulse := 0.5 + 0.5 * sin(_t * 8.0)
		_aura_label.text = "Q - PURE AURA" + ("  (%d%%)" % roundi(a.ratio() * 100.0) if a.ratio() > 1.001 else "")
		_aura_fill.bg_color = Color(1.0, 0.82 + 0.18 * pulse, 0.2 + 0.6 * pulse)
		_aura_glow.color.a = 0.15 + 0.3 * pulse
	else:
		_aura_label.text = "AURA %d%%" % floori(a.ratio() * 100.0)
		if player.draining_aura:
			_aura_label.text += "   - draining"
		_aura_fill.bg_color = GOLD
	_aura_label.modulate = RED if player.draining_aura else Color.WHITE

	var j := player.juice
	_mass_bar.value = j.ratio()
	_mass_label.text = "%s  %d" % [Juice.RANK_NAMES[j.rank_index], floori(j.mass)]
	_mass_fill.bg_color = GREEN.lerp(Color(1.0, 0.45, 0.2), 0.5 + 0.5 * sin(_t * 8.0)) if j.is_critical() else GREEN
	_update_reload_bar(player.m60)
	_health_bar.value = player.health_ratio()
	if player.current_weapon == "gl":
		_weapon_label.text = player.grenade_launcher.status_text()
	else:
		var left := player.m60.belt
		_weapon_label.text = ("M60  UNLIMITED" if a.is_active() else "M60  %d / %d" % [left, player.m60.belt_size()]) + ("    [G] drum GL" if player.has_grenade_launcher else "")
		_weapon_label.self_modulate = RED if not a.is_active() and left < player.m60.belt_size() / 6 else Color.WHITE
	if player.style.is_exposed():
		_weapon_label.text += "   (exposed)"
	_downed_label.visible = player.downed

	if director != null and RunState.wave_active:
		_hostiles_label.text = "HOSTILES: %d" % director.remaining_in_wave()
	else:
		_hostiles_label.text = ""


func _fmt_mult(m: float) -> String:
	return str(int(m)) if is_equal_approx(m, roundf(m)) else "%.1f" % m


# ------------------------------------------------------------------ events
func _for_me(p: Node) -> bool:
	return p == null or p == player


func _on_wave_started(section_index: int, wave_index: int, wave_count: int) -> void:
	_flash(_wave_label, "SECTION %d  -  WAVE %d / %d" % [section_index + 1, wave_index + 1, wave_count], 3.0)


func _on_wave_cleared(_section_index: int, _wave_index: int) -> void:
	_flash(_wave_label, "WAVE CLEARED", 2.5)


func _on_medal(p: Node, medal: String, big: bool) -> void:
	if not _for_me(p):
		return
	# The announcer presents named streaks with their icons. Keep non-streak awards here.
	if medal.get_slice("  ", 0).ends_with(" STREAK"):
		return
	_medal_pop.add_theme_font_size_override("font_size", 42 if big else 30)
	_flash(_medal_pop, "MEDAL  " + medal, 3.0 if big else 1.8)
	_pop(_medal_pop, 1.7 if big else 1.4)
	_medal_pop.self_modulate = Color(1.8, 1.8, 1.8, _medal_pop.self_modulate.a)  # white-hot, then gold
	create_tween().set_ignore_time_scale(true).tween_property(_medal_pop, "self_modulate",
		Color(1, 1, 1, _medal_pop.self_modulate.a), 0.2)


## Crosshair kill confirm: snaps in, gone in a blink. Red for a headshot, gold for a captain.
func _on_enemy_killed(_enemy: Node3D, killer: Node, is_captain: bool, cause: String) -> void:
	if player == null or killer != player:
		return
	var tint := Color.WHITE
	if is_captain:
		tint = GOLD
	elif cause == "headshot":
		tint = RED
	_kill_mark.modulate = tint
	_kill_mark.scale = Vector2(1.6, 1.6) if is_captain else Vector2(1.35, 1.35)
	if _kill_tween != null and _kill_tween.is_valid():
		_kill_tween.kill()
	_kill_tween = create_tween().set_ignore_time_scale(true)
	_kill_tween.tween_property(_kill_mark, "scale", Vector2.ONE, 0.07)
	_kill_tween.tween_property(_kill_mark, "modulate:a", 0.0, 0.12)


func _on_headshot(p: Node, _enemy: Node3D, killed: bool) -> void:
	if killed and _for_me(p):
		_flash(_head_pop, "HEADSHOT  x%s SCORE" % _fmt_mult(Tuning.get_float("combo.score_headshot_bonus")), 0.6)


func _on_one_liner(p: Node, line: String) -> void:
	if not _for_me(p):
		return
	var clip := AuraQuips.recording(line)
	_flash(_quip_label, "\"%s\"" % line, maxf(2.5, clip.get_length()) if clip else 2.5)


func _on_flow(p: Node, links: int, names: Array, gain: float) -> void:
	if not _for_me(p):
		return
	var tail := names.slice(maxi(0, names.size() - 3))
	_flash(_flow_pop, "FLOW x%d   %s%s" % [links, " > ".join(PackedStringArray(tail)), "   +%s" % _fmt_mult(gain) if gain > 0.0 else ""], 1.6)
	_pop(_flow_pop)


func _on_mass_rank(p: Node, rank_index: int, up: bool) -> void:
	if _for_me(p) and up:
		_flash(_message_label, Juice.RANK_NAMES[rank_index], 2.5)


# --- belt reload: a marker runs along the bar, hit R inside the zone
const RELOAD_W := 260.0


func _build_reload_bar() -> void:
	_reload_root = Control.new()
	_reload_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_reload_root, 0.5, 0.5, 0.5, 0.5, -RELOAD_W * 0.5, 50, RELOAD_W * 0.5, 62)
	_reload_root.visible = false
	_root.add_child(_reload_root)
	var back := _rect(Color(0, 0, 0, 0.6))
	back.size = Vector2(RELOAD_W, 12)
	_reload_zone = _rect(Color(0.75, 0.78, 0.8, 0.85))
	_reload_perfect = _rect(GOLD)
	_reload_mark = _rect(Color.WHITE)
	_reload_mark.size = Vector2(4, 24)
	_reload_label = _label("", 18, Color.WHITE)
	_reload_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_reload_label, 0.5, 0.5, 0.5, 0.5, -160, 64, 160, 90)
	_reload_label.modulate.a = 0.0
	_root.add_child(_reload_label)


func _rect(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reload_root.add_child(r)
	return r


func _update_reload_bar(g: M60) -> void:
	_reload_root.visible = g.reloading and g.visible
	if not _reload_root.visible:
		return
	var zw := Tuning.get_float("m60.reload_zone_w") * RELOAD_W
	var pw := Tuning.get_float("m60.reload_perfect_w") * RELOAD_W
	_reload_zone.size = Vector2(zw, 12)
	_reload_zone.position.x = g.zone_at * RELOAD_W - zw * 0.5
	_reload_perfect.size = Vector2(pw, 12)
	_reload_perfect.position.x = g.zone_at * RELOAD_W - pw * 0.5
	_reload_mark.position = Vector2(g.reload_progress() * RELOAD_W - 2.0, -6)
	_reload_mark.color = GREEN if g.reload_hit else (RED if g.reload_tried else Color.WHITE)


func _on_reload_beat(p: Node, beat: String) -> void:
	if not _for_me(p):
		return
	var say := {"start": ["R  in the zone", Color.WHITE], "good": ["FAST", Color.WHITE], "perfect": ["PERFECT RELOAD", GOLD], "jam": ["JAMMED", RED]}
	if not say.has(beat):
		_reload_label.modulate.a = 0.0
		return
	_reload_label.add_theme_color_override("font_color", say[beat][1])
	_flash(_reload_label, say[beat][0], 2.6 if beat == "start" else 1.0)


func _on_style_action(p: Node, action: String, gain: float, in_window: bool) -> void:
	if not _for_me(p):
		return
	var names := {"cigar": "CIGAR", "handshake": "FIRM HANDSHAKE", "dont_look": "DON'T LOOK BACK"}
	var label := str(names.get(action, action))
	if in_window:
		_style_pop.add_theme_color_override("font_color", CYAN)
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
	_flash(_message_label, "Best multiplier: x%s.   Your upgrades carry on: F2 for the next level." % (_fmt_mult(player.combo.best_mult) if player != null else "1"), 30.0)


func _on_upgrade_offered(cards: Array) -> void:
	for child in _cards_box.get_children():
		child.queue_free()
	for i in range(cards.size()):
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 10)
		col.add_child(_make_card(cards[i] as Dictionary))
		var rr := Button.new()
		rr.focus_mode = Control.FOCUS_NONE
		rr.custom_minimum_size = Vector2(0, 40)
		rr.add_theme_font_size_override("font_size", 18)
		rr.disabled = not RunState.can_reroll(i)
		rr.text = "REROLLED" if rr.disabled else "REROLL"
		rr.pressed.connect(func() -> void: RunState.reroll_card(i))
		col.add_child(rr)
		_cards_box.add_child(col)
	var why := "LEVEL CLEARED" if RunState.run_complete else "SECTION CLEARED"
	_pick_title.text = "%s - %d PICKS LEFT" % [why, RunState.picks_left] if RunState.picks_left > 1 else why + " - PICK ONE"
	_cards_root.visible = not cards.is_empty()
	_help_layer_visible(not _cards_root.visible)
	if _cards_root.visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_upgrade_picked(card_id: String) -> void:
	_cards_root.visible = false
	_help_layer_visible(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var card := RunState.pool.find(card_id)
	_flash(_message_label, "TAKEN: %s%s" % [str(card.get("name", card_id)), "  -  F2 for the next level" if RunState.run_complete else ""], 12.0 if RunState.run_complete else 2.0)


func _make_card(card: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(300, 220)
	b.focus_mode = Control.FOCUS_NONE
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 14
	box.offset_top = 14
	box.offset_right = -14
	box.offset_bottom = -14
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	var pool_name := str(card.get("pool", "")).to_upper()
	var top := int(card.get("max_rank", 1))
	var rank_txt := "  -  RANK %d / %d" % [RunState.picked.count(str(card.get("id", ""))) + 1, top] if top > 1 else ""
	var tag := _label(pool_name + " CARD" + rank_txt, 14, CYAN if pool_name == "AURA" else Color(1.0, 0.6, 0.3))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tag)
	var title := _label(str(card.get("name", "?")), 28, GOLD)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(title)
	var body := _label(str(card.get("text", "")), 18, Color.WHITE)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(body)
	var card_id := str(card.get("id", ""))
	b.pressed.connect(func() -> void: RunState.pick_upgrade(card_id))
	return b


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


func _flash(l: Label, text: String, seconds: float) -> void:
	l.text = text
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


func _label(text: String, font_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", maxi(4, int(font_px / 6.0)))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _bar(color: Color, min_size: Vector2) -> ProgressBar:
	var b := ProgressBar.new()
	b.min_value = 0.0
	b.max_value = 1.0
	b.step = 0.0
	b.show_percentage = false
	b.custom_minimum_size = min_size
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(3)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fill)
	return b


func _place(c: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, o_r: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = o_r
	c.offset_bottom = ob


func _build_crosshair() -> void:
	var center := Control.new()
	_place(center, 0.5, 0.5, 0.5, 0.5, 0, 0, 0, 0)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	for r: Rect2 in [Rect2(-14, -1, 9, 2), Rect2(5, -1, 9, 2), Rect2(-1, -14, 2, 9), Rect2(-1, 5, 2, 9), Rect2(-1, -1, 2, 2)]:
		var cr := ColorRect.new()
		cr.color = Color(1, 1, 1, 0.85)
		cr.position = r.position
		cr.size = r.size
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(cr)
	_kill_mark = Control.new()  # four short diagonals outside the crosshair, so the aim point stays clear
	_kill_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kill_mark.modulate.a = 0.0
	center.add_child(_kill_mark)
	for i in range(4):
		var arm := ColorRect.new()
		arm.color = Color.WHITE
		arm.size = Vector2(10, 2.5)
		arm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arm.rotation = PI * 0.25 + PI * 0.5 * i
		arm.position = Vector2.from_angle(arm.rotation) * 13.0
		_kill_mark.add_child(arm)
