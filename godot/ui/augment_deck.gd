class_name AugmentDeck
extends Control
## The augment pick screen for ONE player: a solid steel shutter slams open, the cards are
## dealt face down, flip over in their suit colour, and the chosen one goes off with a bang.
## Holds no run state. The HUD that owns it feeds it offers and listens for the two requests,
## so in co-op each local player gets their own deck. Runs in real time (slow-mo can't drag it).
## The pick counts the moment it is clicked; the send-off plays over the game afterwards.

signal pick_requested(card_id: String)
signal reroll_requested(slot: int)

const GAP := 34.0
const CARDS_TOP := 208.0
const REROLL_TOP := 650.0
const BAND_TOP := 112.0
const BAND_BOTTOM := 756.0
const SIDE_ROOM := 120.0    ## free page units kept beside the cards before they shrink
const MAX_BITS := 280       ## cap on flying sparks
const DEAL_FROM := 0.24
const DEAL_STEP := 0.11
const SUIT_SOUND := {AugmentCard.Suit.GOLD: "gold", AugmentCard.Suit.CAMO: "camo", AugmentCard.Suit.RED: "red", AugmentCard.Suit.BLUE: "blue"}

var _slot := 0
var _row := Control.new()
var _fx := Control.new()
var _cards: Array[AugmentCard] = []
var _rerolls: Array[RerollButton] = []
var _tweens: Array[Tween] = []
var _bits: Array[Dictionary] = []
var _waves: Array[Dictionary] = []
var _voices: Array[AudioStreamPlayer] = []
var _voice := 0
var _title := ""
var _title_k := 0.0   ## 0 hidden, 1 settled; overshoots while it stamps in
var _band := 0.0      ## 0 shut, 1 open
var _slash := 0.0     ## white-hot line before the shutter opens
var _shake := 0.0
var _clock := 0.0
var _last_ms := 0
var _open := false
var _leaving := false
var _next: Array = []  ## an offer that arrived while the last pick was still going off


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_fx.material = add
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	for i in range(6):
		var v := AudioStreamPlayer.new()
		_voices.append(v)
		add_child(v)


## Builds sounds, pictograms and the card shader while the level loads, so the first deal
## doesn't stutter through its own opening.
func _ready() -> void:
	for kind: String in ["open", "deal", "flip", "hover", "reroll", "gold", "camo", "red", "blue"]:
		ProceduralSfx.card(kind)
	for id: String in AugmentIcons.SHAPES:
		AugmentIcons.texture(id)
	var warm := AugmentCard.new()  # drawn for a moment, a pixel big, then gone
	warm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	warm.setup({"max_rank": 3}, 3)
	warm.face_up = true
	warm.scale = Vector2(0.003, 0.003)
	warm.pivot_offset = Vector2.ZERO
	add_child(warm)
	visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	warm.queue_free()
	if _cards.is_empty():
		visible = false


## True while there is a choice to make (not during the send-off).
func is_open() -> bool:
	return _open


## cards: the offer. ranks: the rank each would give. rerolls: which can still be rerolled.
func show_offer(cards: Array, ranks: Array[int], rerolls: Array[bool], title: String) -> void:
	if cards.is_empty():
		_hide_now()
		return
	if _leaving:
		_next = [cards.duplicate(), ranks, rerolls, title]
		_open = true
		return
	var changed := _changed_slot(cards)
	if _open and changed >= 0:
		_title = title
		_swap(changed, cards[changed] as Dictionary, ranks[changed], rerolls[changed])
		return
	_deal(cards, ranks, rerolls, title)


## The choice is made: that card goes off, the rest drop away, the shutter closes.
func send_off(card_id: String) -> void:
	_open = false
	_next = []
	if visible and not _leaving:
		_play_send_off(card_id)


# ------------------------------------------------------------------ flow
func _changed_slot(cards: Array) -> int:
	if cards.size() != _cards.size():
		return -1
	var found := -1
	for i in range(cards.size()):
		if str((cards[i] as Dictionary).get("id", "")) != _cards[i].card_id:
			if found >= 0:
				return -1
			found = i
	return found


func _deal(cards: Array, ranks: Array[int], rerolls: Array[bool], title: String) -> void:
	_clear()
	_slot = 0
	_open = true
	visible = true
	_last_ms = Time.get_ticks_msec()
	_title = title
	_title_k = 0.0
	_band = 0.0
	_slash = 0.0
	_lay_out(cards.size())
	_play("open", -4.0)
	var t := _tween()
	t.tween_property(self, "_slash", 1.0, 0.09)
	t.tween_property(self, "_band", 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "_title_k", 1.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var flips_at := DEAL_FROM + DEAL_STEP * float(cards.size()) + 0.18
	for i in range(cards.size()):
		var c := AugmentCard.new()
		c.setup(cards[i] as Dictionary, ranks[i])
		c.clicked.connect(_on_clicked.bind(i))
		c.hovered.connect(func() -> void: _play("hover", -14.0))
		_cards.append(c)
		_row.add_child(c)
		var rr := RerollButton.new()
		rr.glow = c.glow
		rr.ready_to_use = rerolls[i]
		rr.modulate.a = 0.0
		rr.position = Vector2(_slot_x(i) + (AugmentCard.SIZE.x - RerollButton.SIZE) * 0.5, REROLL_TOP)
		rr.clicked.connect(_on_reroll.bind(i))
		_rerolls.append(rr)
		_row.add_child(rr)
		var home := Vector2(_slot_x(i), CARDS_TOP)
		c.position = home + Vector2((float(i) - 1.0) * 260.0, -900.0)
		c.rotation = -0.9 + 0.7 * float(i)
		c.scale = Vector2(1.5, 1.5)
		var d := _tween().set_parallel()
		var at := DEAL_FROM + DEAL_STEP * float(i)
		d.tween_property(c, "position", home, 0.17).set_delay(at).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		d.tween_property(c, "rotation", 0.0, 0.17).set_delay(at)
		d.tween_property(c, "scale", Vector2.ONE, 0.17).set_delay(at).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		d.tween_callback(_on_landed.bind(i)).set_delay(at + 0.17)
		_flip(c, flips_at + 0.10 * float(i))
		var r := _tween()
		r.tween_property(rr, "modulate:a", 1.0, 0.15).set_delay(flips_at + 0.10 * float(i) + 0.2)
	var go := _tween()
	go.tween_interval(flips_at + 0.10 * float(cards.size()) + 0.14)
	go.tween_callback(_set_live.bind(true))


func _on_landed(i: int) -> void:
	_shake = 9.0
	_play("deal", -5.0)
	_burst(_centre(i) + Vector2(0, 200), Color("d9e7ec"), AugmentCard.Suit.BACK, 10, 420.0)


## Turns a card over: edge-on, swap sides, back with a flash of its own colour.
func _flip(c: AugmentCard, delay: float) -> void:
	var t := _tween()
	if delay > 0.0:
		t.tween_interval(delay)
	t.tween_property(c, "scale", Vector2(0.02, 1.12), 0.08).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		c.face_up = true
		c.flash = 0.9
		_play("flip", -7.0, 1.0 + 0.1 * float(_cards.find(c)))
		_burst(c.position + AugmentCard.SIZE * 0.5, c.glow, c.suit, 22, 620.0))
	t.tween_property(c, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(c, "flash", 0.0, 0.24)


func _input(event: InputEvent) -> void:
	if not _open or not is_visible_in_tree() or not event is InputEventJoypadButton:
		return
	if event.button_index == JOY_BUTTON_START:
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or _leaving or _cards.is_empty() or not _cards[_slot].live:
		return
	Pad.active = true
	match event.button_index:
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			_cards[_slot]._aim(false)
			_slot = posmod(_slot + (1 if event.button_index == JOY_BUTTON_DPAD_RIGHT else -1), _cards.size())
			_cards[_slot]._aim(true)
		JOY_BUTTON_A:
			_on_clicked(_slot)
		JOY_BUTTON_X:
			if _rerolls[_slot].live and _rerolls[_slot].ready_to_use:
				_on_reroll(_slot)


func _set_live(on: bool) -> void:
	for i in range(_cards.size()):
		_cards[i].live = on
		_rerolls[i].live = on


func _on_clicked(slot: int) -> void:
	if not _open or _leaving:
		return
	var id := _cards[slot].card_id
	# go off first: the answer may be another offer, which then waits its turn
	_play_send_off(id)
	pick_requested.emit(id)


func _on_reroll(slot: int) -> void:
	if _open and not _leaving:
		reroll_requested.emit(slot)


func _swap(slot: int, card: Dictionary, rank: int, can_reroll: bool) -> void:
	var c := _cards[slot]
	c.live = false
	_rerolls[slot].live = false
	_rerolls[slot].ready_to_use = can_reroll
	_play("reroll", -6.0)
	_shake = 5.0
	c.card_id = str(card.get("id", ""))
	var t := _tween()
	t.tween_property(c, "scale", Vector2(0.02, 1.1), 0.08)
	t.tween_callback(func() -> void:
		c.face_up = false
		c.setup(card, rank)
		_rerolls[slot].glow = c.glow)
	t.tween_property(c, "scale", Vector2(1.06, 1.06), 0.09)
	t.tween_callback(_flip.bind(c, 0.06))
	t.tween_interval(0.36)
	t.tween_callback(func() -> void:
		c.live = true
		_rerolls[slot].live = true)


func _play_send_off(card_id: String) -> void:
	_leaving = true
	_kill_tweens()
	_set_live(false)
	_band = 1.0
	_title_k = 1.0
	for i in range(_cards.size()):
		var c := _cards[i]
		_rerolls[i].visible = false
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.position = Vector2(_slot_x(i), CARDS_TOP)
		if c.card_id != card_id:
			var away := _tween().set_parallel()
			away.tween_property(c, "position:y", 1000.0, 0.3).set_delay(0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			away.tween_property(c, "rotation", 0.5 if i % 2 == 0 else -0.5, 0.35)
			away.tween_property(c, "modulate", Color(0.25, 0.25, 0.28), 0.12)
			continue
		c.face_up = true
		c.move_to_front()
		c.flash = 1.0
		c.rotation = 0.0
		c.scale = Vector2(0.86, 0.86)
		_shake = 16.0
		_play(SUIT_SOUND.get(c.suit, "gold"), -2.0)
		_burst(_centre(i), c.glow, c.suit, 90, 1150.0)
		_waves.append({"at": _centre(i), "age": 0.0, "color": c.glow})
		_waves.append({"at": _centre(i), "age": -0.07, "color": Color.WHITE})
		var t := _tween()
		t.tween_property(c, "scale", Vector2(1.16, 1.16), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(c, "flash", 0.0, 0.22)
		t.tween_interval(0.14)
		t.tween_property(c, "scale", Vector2(0.05, 0.05), 0.16).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(c, "position:y", 560.0, 0.16).set_ease(Tween.EASE_IN)
	var shut := _tween()
	shut.tween_interval(0.36)
	shut.tween_property(self, "_band", 0.0, 0.12).set_ease(Tween.EASE_IN)
	shut.tween_property(self, "_slash", 0.0, 0.08)
	shut.tween_callback(_after_send_off)


func _after_send_off() -> void:
	var next := _next
	_hide_now()
	if not next.is_empty():
		var ranks: Array[int] = []
		ranks.assign(next[1])
		var rerolls: Array[bool] = []
		rerolls.assign(next[2])
		_deal(next[0], ranks, rerolls, next[3])


func _hide_now() -> void:
	_clear()
	_open = false
	visible = false


func _clear() -> void:
	_kill_tweens()
	for c in _cards:
		c.queue_free()
	for r in _rerolls:
		r.queue_free()
	_cards.clear()
	_rerolls.clear()
	_bits.clear()
	_waves.clear()
	_next = []
	_leaving = false
	_shake = 0.0


# ------------------------------------------------------------------ layout and drawing
func _slot_x(i: int) -> float:
	return float(i) * (AugmentCard.SIZE.x + GAP)


## Centre of a slot, in row units.
func _centre(i: int) -> Vector2:
	return Vector2(_slot_x(i), CARDS_TOP) + AugmentCard.SIZE * 0.5


func _lay_out(count: int) -> void:
	var w := _slot_x(count) - GAP
	var k := clampf((size.x - SIDE_ROOM) / maxf(w, 1.0), 0.3, 1.0)  # narrow splitscreen views
	var mid := (BAND_TOP + BAND_BOTTOM) * 0.5
	_row.scale = Vector2(k, k)
	_row.position = Vector2((size.x - w * k) * 0.5, mid - mid * k)
	_fx.scale = _row.scale
	_fx.position = _row.position  # sparks don't shake: moving this layer every frame made it blink
	_row.position += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake


func _process(_delta: float) -> void:
	if not visible:
		return
	var now := Time.get_ticks_msec()
	var real := minf(float(now - _last_ms) / 1000.0, 0.05)
	_last_ms = now
	_clock += real
	for t: Tween in _tweens.duplicate():
		if not t.is_valid() or not t.custom_step(real):
			_tweens.erase(t)
	_shake = move_toward(_shake, 0.0, real * 60.0)
	_lay_out(maxi(_cards.size(), 1))
	for c in _cards:
		c.tick(real, _clock)
	for r in _rerolls:
		r.tick(real)
	for i in range(_bits.size() - 1, -1, -1):
		var b := _bits[i]
		b["age"] += real
		if b["age"] >= b["life"]:
			_bits.remove_at(i)
			continue
		b["v"] = (b["v"] as Vector2) * exp(-3.2 * real) + Vector2(0, 900.0 * real)
		b["p"] += (b["v"] as Vector2) * real
	for i in range(_waves.size() - 1, -1, -1):
		_waves[i]["age"] += real
		if _waves[i]["age"] > 0.4:
			_waves.remove_at(i)
	queue_redraw()
	_fx.queue_redraw()


func _draw() -> void:
	var mid := (BAND_TOP + BAND_BOTTOM) * 0.5
	var half := (BAND_BOTTOM - BAND_TOP) * 0.5 * _band
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.6 * clampf(_band, 0.0, 1.0)))
	if half > 0.5:
		var band := Rect2(0, mid - half, size.x, half * 2.0)
		draw_rect(band, Color("12161c"))
		# brushed plates and a warm spill of light behind the cards
		var x := fmod(size.x * 0.5, 160.0) - 160.0
		while x < size.x:
			draw_rect(Rect2(x, band.position.y, 158, band.size.y), Color("171c24"))
			x += 160.0
		for i in range(6):
			var g := 60.0 * float(i)
			draw_rect(Rect2(0, mid - half + (half * 0.16) * float(i), size.x, maxf(half * (2.0 - 0.32 * float(i)), 0.0)), Color(0.35, 0.42, 0.5, 0.028 + 0.00002 * g))
		for y: float in [band.position.y, band.end.y - 12.0]:
			draw_rect(Rect2(0, y, size.x, 12), Color("0b0d10"))
			var hx := -24.0 + fmod(_clock * 22.0, 48.0)
			while hx < size.x:
				draw_colored_polygon(PackedVector2Array([Vector2(hx, y + 12), Vector2(hx + 12, y), Vector2(hx + 36, y), Vector2(hx + 24, y + 12)]), HudArt.AURA)
				hx += 48.0
	if _slash > 0.0 and _band < 0.98:
		var w := size.x * _slash
		var a := 1.0 - clampf(_band, 0.0, 1.0)
		draw_rect(Rect2((size.x - w) * 0.5, mid - 7, w, 14), Color(1.0, 0.8, 0.35, 0.5 * a))
		draw_rect(Rect2((size.x - w) * 0.5, mid - 2.5, w, 5), Color(1, 1, 1, a))
	if Pad.active and not _leaving and not _cards.is_empty():
		var hint := "D-PAD   CARD %d / %d      A   PICK      X   REROLL" % [_slot + 1, _cards.size()]
		HudArt.text(self, Vector2(size.x * 0.5, 810), hint, 24, HudArt.GOLD, 0.5, 2.0)
		if _cards[_slot].live:
			HudArt.text(self, Vector2(_row.position.x + _centre(_slot).x * _row.scale.x, BAND_BOTTOM - 14), "SELECTED", 18, HudArt.GOLD, 0.5, 2.0)
	if _title_k > 0.0 and _band > 0.5 and not _leaving:
		var s := 1.0 + (1.0 - _title_k) * 1.4
		var px := 34
		var fit := minf(1.0, (size.x - 40.0) / HudArt.FONT.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		draw_set_transform(Vector2(size.x * 0.5, BAND_TOP + 64.0), 0.0, Vector2(s, s) * fit)
		HudArt.text(self, Vector2.ZERO, _title, px, Color(Color.WHITE, clampf(_title_k, 0.0, 1.0)), 0.5, 2.0)
		draw_set_transform(Vector2.ZERO)


func _draw_fx() -> void:
	for w in _waves:
		var k := clampf(float(w["age"]) / 0.4, 0.0, 1.0)
		if k > 0.0:
			_fx.draw_arc(w["at"], 120.0 + 620.0 * ease(k, 0.4), 0, TAU, 72, Color(w["color"] as Color, (1.0 - k) * 0.8), 26.0 * (1.0 - k) + 1.0, true)
	for b in _bits:
		var k := 1.0 - float(b["age"]) / float(b["life"])
		var p: Vector2 = b["p"]
		var c := Color(b["color"] as Color, minf(k * 2.0, 1.0))
		var s := float(b["size"]) * (0.4 + 0.6 * k)
		match int(b["suit"]):
			AugmentCard.Suit.GOLD:  # twinkling four-point stars
				var tw := s * (1.1 + 0.5 * sin(float(b["age"]) * 30.0 + s))
				_fx.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -tw), p + Vector2(tw, -tw) * 0.22, p + Vector2(tw, 0), p + Vector2(tw, tw) * 0.22,
					p + Vector2(0, tw), p + Vector2(-tw, tw) * 0.22, p + Vector2(-tw, 0), p + Vector2(-tw, -tw) * 0.22]), c)
			AugmentCard.Suit.CAMO:  # tumbling brass and scraps
				var d := Vector2.from_angle(float(b["age"]) * float(b["spin"])) * s
				var n := d.orthogonal() * 0.45
				_fx.draw_colored_polygon(PackedVector2Array([p - d - n, p + d - n, p + d + n, p - d + n]), c)
			AugmentCard.Suit.BLUE:  # little multiplier crosses
				_fx.draw_line(p - Vector2(s, s) * 0.7, p + Vector2(s, s) * 0.7, c, 4.0)
				_fx.draw_line(p - Vector2(s, -s) * 0.7, p + Vector2(s, -s) * 0.7, c, 4.0)
			_:  # speed streaks
				_fx.draw_line(p, p - (b["v"] as Vector2) * 0.045, c, maxf(s * 0.4, 1.5))


func _burst(at: Vector2, color: Color, suit: int, count: int, speed: float) -> void:
	for i in range(mini(count, MAX_BITS - _bits.size())):
		var v := Vector2.from_angle(randf() * TAU) * speed * randf_range(0.35, 1.0)
		var tint := color.lerp(Color.WHITE, randf() * 0.6)
		if suit == AugmentCard.Suit.CAMO and i % 2 == 0:
			tint = Color("ffb84a")  # brass
		_bits.append({"p": at + v.normalized() * Vector2(130, 180) * randf_range(0.3, 1.0), "v": v, "age": 0.0, "life": randf_range(0.3, 0.75),
			"size": randf_range(6.0, 15.0), "spin": randf_range(-18.0, 18.0), "color": tint, "suit": suit})


## Paused tweens, stepped by _process on the capped real clock: slow-mo can't drag them and
## one long frame can't skip the show.
func _tween() -> Tween:
	var t := create_tween()
	t.pause()
	_tweens.append(t)
	return t


func _kill_tweens() -> void:
	for t in _tweens:
		if t.is_valid():
			t.kill()
	_tweens.clear()


func _play(kind: String, db: float, pitch: float = 1.0) -> void:
	var v := _voices[_voice]
	_voice = (_voice + 1) % _voices.size()
	v.stream = ProceduralSfx.card(kind)
	v.volume_db = db
	v.pitch_scale = pitch
	v.play()


## Round reroll button under a card: just the two chasing arrows. They turn on hover, spin on
## click, and go dark with a line through them once used.
class RerollButton extends Control:
	signal clicked

	const SIZE := 72.0
	var glow := Color.WHITE
	var ready_to_use := true
	var live := false:
		set(v):
			live = v
			mouse_default_cursor_shape = CURSOR_POINTING_HAND if v and ready_to_use else CURSOR_ARROW
	var _aimed := false
	var _pressed := false
	var _hover := 0.0
	var _turn := 0.0
	var _spin := 0.0

	func _init() -> void:
		size = Vector2(SIZE, SIZE)
		pivot_offset = size * 0.5
		mouse_entered.connect(func() -> void: _aimed = true)
		mouse_exited.connect(func() -> void:
			_aimed = false
			_pressed = false)

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
			return
		accept_event()
		if not live or not ready_to_use:
			return
		if mb.pressed:
			_pressed = true
		elif _pressed:
			_pressed = false
			_spin = 26.0
			clicked.emit()

	func tick(real: float) -> void:
		var on := _aimed and live and ready_to_use
		_hover = move_toward(_hover, 1.0 if on else 0.0, real * 7.0)
		_spin = move_toward(_spin, 0.0, real * 48.0)
		_turn += (_spin + 3.2 * _hover) * real
		scale = Vector2.ONE * (1.0 + 0.14 * _hover - (0.12 if _pressed else 0.0))
		queue_redraw()

	func _draw() -> void:
		var mid := size * 0.5
		var r := SIZE * 0.5
		var lit := ready_to_use or _spin > 0.0
		if _hover > 0.0:
			draw_circle(mid, r + 8.0 * _hover, Color(glow, 0.3 * _hover))
		draw_circle(mid, r, Color("0b0d10"))
		draw_arc(mid, r - 2, 0, TAU, 48, (Color("d9e7ec").lerp(glow, _hover)) if lit else Color("39424d"), 4, true)
		draw_set_transform(mid, _turn)
		var tint := Color.WHITE.lerp(glow, _hover) if lit else Color("4a5562")
		draw_texture_rect(AugmentIcons.texture("reroll"), Rect2(-21, -21, 42, 42), false, tint)
		draw_set_transform(Vector2.ZERO)
		if not lit:
			draw_line(mid + Vector2(-20, 20), mid + Vector2(20, -20), Color("0b0d10"), 10, true)
			draw_line(mid + Vector2(-20, 20), mid + Vector2(20, -20), Color("4a5562"), 4, true)
