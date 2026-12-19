class_name AugmentCard
extends Control
## One augment card: solid suit-coloured face, pictogram, rank pips, name and text. The pool
## in upgrades.json picks the suit: aura gold, weapon commando camo, movement and body red,
## multiplier blue. The rank this pick gives sets the finish: 2 shiny, 3 holographic. Presentation only; AugmentDeck owns the timing and the player's choice.

signal clicked
signal hovered

const SIZE := Vector2(300, 420)
const CUT := 26.0
const ICON_AT := Vector2(150, 134)
const ICON_R := 70.0
const PANEL_INK := Color("0b0d10")
enum Suit { GOLD, CAMO, RED, BLUE, BACK }
const SUIT_OF := {"aura": Suit.GOLD, "weapon": Suit.CAMO, "movement": Suit.RED, "body": Suit.RED, "multiplier": Suit.BLUE}
## deep, base, bright, and the glow used for rims, sparks and the click
const COLORS := {
	Suit.GOLD: [Color("6b3d00"), Color("e09a12"), Color("ffe07a"), Color("ffc93c")],
	Suit.CAMO: [Color("26361a"), Color("4c6a2c"), Color("8b9a55"), Color("a4e04a")],
	Suit.RED: [Color("5c0508"), Color("c4161c"), Color("ff6a4d"), Color("ff4a36")],
	Suit.BLUE: [Color("071f5c"), Color("1557c8"), Color("67c8ff"), Color("4fb4ff")],
	Suit.BACK: [Color("101318"), Color("242a33"), Color("8b97a5"), Color("ffffff")],
}

var suit: Suit = Suit.GOLD
var glow := Color.WHITE
var card_id := ""
var live := false:  ## takes the mouse only once dealt
	set(v):
		live = v
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if v else Control.CURSOR_ARROW
		_aim(v and get_global_rect().has_point(get_global_mouse_position()))
var hover := 0.0
var flash := 0.0
var face_up := false:
	set(v):
		face_up = v
		_dress()

var _pool := ""
var _title := ""
var _rank := 1
var _top := 1
var _icon: Texture2D
var _mat := ShaderMaterial.new()
var _face := Control.new()
var _ink := Control.new()
var _foil := Control.new()
var _foil_mat := ShaderMaterial.new()
var _text := Label.new()
var _aimed := false
var _pressed := false
var _lean := 0.0  ## -0.5 to 0.5: which side of the card the mouse is on
var _seed := 0.0


func setup(card: Dictionary, rank: int) -> void:
	card_id = str(card.get("id", ""))
	_pool = str(card.get("pool", ""))
	suit = SUIT_OF.get(_pool, Suit.GOLD)
	glow = COLORS[suit][3]
	_title = str(card.get("name", "?")).to_upper()
	_top = int(card.get("max_rank", 1))
	_rank = mini(rank, _top)
	_icon = AugmentIcons.texture(card_id)
	_text.text = str(card.get("text", ""))
	_seed = float(absi(card_id.hash()) % 97)
	_dress()


func _init() -> void:
	size = SIZE
	custom_minimum_size = SIZE
	pivot_offset = SIZE * 0.5
	mouse_filter = Control.MOUSE_FILTER_STOP
	_mat.shader = preload("res://ui/augment_card.gdshader")
	_face.material = _mat
	_face.draw.connect(_draw_plate.bind(_face))
	_ink.draw.connect(_draw_ink)
	_foil_mat.shader = preload("res://ui/augment_foil.gdshader")
	_foil.material = _foil_mat
	_foil.draw.connect(_draw_plate.bind(_foil))
	for c: Control in [_face, _ink, _foil]:
		c.size = SIZE
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	_text.position = Vector2(26, 292)
	_text.size = Vector2(248, 100)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.add_theme_font_size_override("font_size", 16)
	_text.add_theme_color_override("font_color", Color("f3f5f7"))
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_text)
	_foil.move_to_front()


func _ready() -> void:
	mouse_entered.connect(_aim.bind(true))
	mouse_exited.connect(_aim.bind(false))


func _aim(on: bool) -> void:
	on = on and live
	if on and not _aimed:
		hovered.emit()
	_aimed = on
	if not on:
		_pressed = false


func _gui_input(event: InputEvent) -> void:
	var mm := event as InputEventMouseMotion
	if mm != null:
		_lean = clampf(mm.position.x / SIZE.x - 0.5, -0.5, 0.5)
		_aim(true)
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or not live:
		return
	accept_event()
	if mb.pressed:
		_pressed = true
	elif _pressed:
		_pressed = false
		if _aimed:
			clicked.emit()


## real: unscaled seconds, so slow motion can't drag the menu.
func tick(real: float, clock: float) -> void:
	hover = move_toward(hover, 1.0 if _aimed else 0.0, real * (5.0 if _aimed else 7.0))
	if live:
		var k := ease(hover, 0.35)
		scale = Vector2.ONE * (1.0 + 0.07 * k - (0.05 if _pressed else 0.0))
		rotation = lerpf(rotation, _lean * 0.07 if _aimed else 0.0, minf(real * 12.0, 1.0))
	_mat.set_shader_parameter("hover", hover)
	_mat.set_shader_parameter("clock", clock)
	_mat.set_shader_parameter("flash", flash)
	_foil_mat.set_shader_parameter("hover", hover)
	_foil_mat.set_shader_parameter("clock", clock + _seed)
	_foil_mat.set_shader_parameter("lean", rotation / 0.07)
	_ink.queue_redraw()
	queue_redraw()


func _dress() -> void:
	var look: Suit = suit if face_up else Suit.BACK
	_mat.set_shader_parameter("kind", int(look))
	_mat.set_shader_parameter("seed", _seed)
	for i in range(3):
		var c: Color = COLORS[look][i]
		_mat.set_shader_parameter(["deep", "base", "bright"][i], Vector3(c.r, c.g, c.b))
	_text.visible = face_up and StudioConfig.get_value("hud", "augment_details", true)
	_foil.visible = face_up and _rank >= 2
	_foil_mat.set_shader_parameter("finish", clampi(_rank - 1, 0, 2))
	_foil_mat.set_shader_parameter("tint", Vector3(glow.r, glow.g, glow.b))
	_face.queue_redraw()
	_ink.queue_redraw()


## Card outline grown by g: top-right and bottom-left corners cut, like the HUD's plates.
static func outline(g: float) -> PackedVector2Array:
	var a := Vector2(-g, -g)
	var b := SIZE + Vector2(g, g)
	var c := CUT + g * 0.4
	return PackedVector2Array([a, Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), b, Vector2(a.x + c, b.y), Vector2(a.x, b.y - c)])


func _draw_plate(on: Control) -> void:
	var pts := outline(0.0)
	var uv := PackedVector2Array()
	for p in pts:
		uv.append(p / SIZE)
	on.draw_polygon(pts, PackedColorArray([Color.WHITE]), uv)


func _ring(pts: PackedVector2Array, color: Color, width: float) -> void:
	pts.append(pts[0])
	pts.append(pts[1])
	_ink.draw_polyline(pts, color, width, true)


func _draw() -> void:  # behind the face: drop shadow, then the coloured halo on hover
	var sh := outline(6.0)
	for i in range(sh.size()):
		sh[i] += Vector2(0, 12.0 + 8.0 * hover)
	draw_colored_polygon(sh, Color(0, 0, 0, 0.45))
	if hover > 0.01:
		for g: float in [22.0, 15.0, 9.0]:
			draw_colored_polygon(outline(g * hover), Color(glow, 0.20 * hover))


func _draw_ink() -> void:
	var rim := Color.WHITE.lerp(glow, 0.35) if face_up else Color("5a6672")
	if not face_up:
		_ink.draw_circle(SIZE * 0.5, 62, PANEL_INK)
		_ink.draw_arc(SIZE * 0.5, 62, 0, TAU, 48, Color("8b97a5"), 4, true)
		_stamp(AugmentIcons.texture("star"), SIZE * 0.5, 76, Color("d9e7ec"))
		_ring(outline(-2.0), Color("8b97a5"), 4)
		return
	# header: what kind of card, and the rank this pick would give
	var head := PackedVector2Array([Vector2(0, 0), Vector2(SIZE.x - CUT, 0), Vector2(SIZE.x, CUT), Vector2(SIZE.x, 42), Vector2(0, 42)])
	_ink.draw_colored_polygon(head, PANEL_INK)
	HudArt.text(_ink, Vector2(18, 28), _pool.to_upper(), 17, glow)
	if _top > 1:
		for i in range(_top):
			var at := Vector2(SIZE.x - 34 - (_top - 1 - i) * 22, 23)
			var gem := PackedVector2Array([at + Vector2(0, -8), at + Vector2(8, 0), at + Vector2(0, 8), at + Vector2(-8, 0)])
			if i < _rank:
				var fresh := i == _rank - 1
				_ink.draw_colored_polygon(gem, Color.WHITE.lerp(glow, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)) if fresh else glow)
			gem.append(gem[0])
			_ink.draw_polyline(gem, glow, 2, true)
	# medallion and pictogram
	if StudioConfig.get_value("hud", "augment_art", true):
		var r := ICON_R + 5.0 * hover
		_ink.draw_circle(ICON_AT + Vector2(0, 4), r + 5, Color(0, 0, 0, 0.4))
		_ink.draw_circle(ICON_AT, r, PANEL_INK)
		_ink.draw_arc(ICON_AT, r, 0, TAU, 64, glow, 5, true)
		_ink.draw_arc(ICON_AT, r - 7, 0, TAU, 64, Color(glow, 0.35), 1.5, true)
		_stamp(_icon, ICON_AT, 90.0 + 12.0 * ease(hover, 0.35), Color.WHITE.lerp(glow, 0.28))
	# name plate and text panel
	_ink.draw_colored_polygon(PackedVector2Array([Vector2(0, 226), Vector2(SIZE.x, 226), SIZE, Vector2(CUT, SIZE.y), Vector2(0, SIZE.y - CUT)]), PANEL_INK)
	_ink.draw_rect(Rect2(0, 226, SIZE.x, 5), glow)
	var px := 25
	while px > 14 and HudArt.FONT.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 262.0:
		px -= 1
	HudArt.text(_ink, Vector2(150, 266), _title, px, glow.lerp(Color.WHITE, 0.25 + 0.5 * hover), 0.5)
	_ink.draw_line(Vector2(90, 282), Vector2(210, 282), Color(glow, 0.5), 2)
	_ring(outline(-2.0), rim, 4.0 + 2.0 * hover)
	if flash > 0.0:
		_ink.draw_colored_polygon(outline(0.0), Color(1, 1, 1, flash))


func _stamp(tex: Texture2D, at: Vector2, px: float, tint: Color) -> void:
	if tex != null:
		_ink.draw_texture_rect(tex, Rect2(at - Vector2(px, px) * 0.5, Vector2(px, px)), false, tint)
