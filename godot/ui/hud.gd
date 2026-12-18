class_name Hud
extends CanvasLayer
## Code-built HUD for the LOCAL player (bind_player). Layout:
##   bottom-left  : the scoring cluster, bottom to top:
##                  aura bar (glows "Q - PURE AURA" when full) > aura label >
##                  thin combo timer line and numeric multiplier
##   bottom-centre: health + weapon
##                  with a thin steroid mass bar (1-100) under the aura bar
##   centre       : crosshair, reload timing and named medals during combat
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
var _health_bar: ProgressBar
var _weapon_label: Label
var _help: Label
var _cards_root: Control
var _pick_title: Label
var _cards_box: HBoxContainer
var _aura_tint: ColorRect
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
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.reload_beat.connect(_on_reload_beat)
	_build_reload_bar()

	# --- health + weapon (bottom-centre)
	var mid_box := VBoxContainer.new()
	_place(mid_box, 0.5, 1, 0.5, 1, -160, -80, 160, -24)
	_root.add_child(mid_box)
	_weapon_label = _label("M60  UNLIMITED", 20, Color.WHITE)
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid_box.add_child(_weapon_label)
	_health_bar = _bar(Color(0.35, 0.9, 0.35), Vector2(320, 14))
	mid_box.add_child(_health_bar)

	# --- controls help (top-left)
	_help = _label("WASD walk   SHIFT sprint (running away costs aura)   SPACE grab rail or rope\n"
		+ "LMB fire (hipfire only)   Q Pure Aura (full meter)   G swap power weapon\n"
		+ "R reload (R again in the marked zone slams the belt in)   E cigar (smoke break holds the combo)   3 handshake (dummy)\n"
		+ "SPACE near a yellow rail: GRIND   SPACE at a rope end: SWING (SPACE again lets go)   C / Ctrl: KNEE SLIDE  - chain them for FLOW\n"
		+ "V third/first person   ESC free mouse   F5 restart   F7 reload tuning   F8 skip wave   F2 levels   F3 medal voice   F4 medal/mult text   F1 help", 15, DIM)
	_place(_help, 0, 0.33, 0, 0.33, 16, 0, 760, 90)
	_root.add_child(_help)
	_help.visible = false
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

	Events.upgrade_offered.connect(_on_upgrade_offered)
	Events.upgrade_picked.connect(_on_upgrade_picked)


func bind_player(p: Player) -> void:
	player = p


func set_director(d: WaveDirector) -> void:
	director = d


func is_picking_upgrade() -> bool:
	return _cards_root.visible


var _help_wanted := false


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F4:
		# F4 toggles the numeric multiplier and named medals.
		HypeAnnouncer.text_visible = not HypeAnnouncer.text_visible  # persists across F5 restarts
		return
	if event.is_action_pressed("toggle_help"):
		_help_wanted = not _help_wanted
		_help.visible = _help_wanted and not _cards_root.visible


func _help_layer_visible(allowed: bool) -> void:
	_help.visible = allowed and _help_wanted


func _process(delta: float) -> void:
	_t += delta
	var text_a := 1.0 if HypeAnnouncer.text_visible else 0.0
	_combo_mult.self_modulate.a = text_a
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
	if player.downed:
		_weapon_label.text = "DOWNED"


func _fmt_mult(m: float) -> String:
	return str(int(m)) if is_equal_approx(m, roundf(m)) else "%.1f" % m


# ------------------------------------------------------------------ events
func _for_me(p: Node) -> bool:
	return p == null or p == player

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


func _on_upgrade_picked(_card_id: String) -> void:
	_cards_root.visible = false
	_help_layer_visible(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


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
