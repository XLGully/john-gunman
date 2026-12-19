class_name AugmentIcons
extends RefCounted
## Pictograms for the augment cards (one per id in data/upgrades.json) and the reroll button.
## Each is a few SVG shapes on a 64x64 grid, drawn white so the card can tint them, and turned
## into a texture on first use. No image files, so nothing to import.
## Shorthand: {l} = white line, {t} = thin white line, {k} = cut-out (dark), {kl} = dark line.

const PX := 192.0  ## texture size; icons show at up to 120 page units
const FALLBACK := "star"
const INK := "#0b0d10"

const _BULLET := "M%d 46V28q0-12 5-18q5 6 5 18V46z"

const SHAPES := {
	# --- weapon
	"heavy_barrel": "<rect x='3' y='26' width='44' height='20' rx='3' fill='#fff'/><rect x='46' y='21' width='14' height='30' rx='3' fill='#fff'/><circle cx='14' cy='36' r='3.6' {k}/><circle cx='25' cy='36' r='3.6' {k}/><circle cx='36' cy='36' r='3.6' {k}/><path d='M8 16h24M18 8h24' {t}/>",
	"momentum": "<path d='M9 48a25 25 0 1 1 46 0' {l}/><path d='M32 40L46 22' {l}/><circle cx='32' cy='40' r='5.5' fill='#fff'/><path d='M17 38h3M22 25l2 2M32 20v3' {t}/><path d='M22 54h20' {l}/>",
	"penetrator": "<path d='M2 32h30' {l}/><path d='M36 23h10q11 2 16 9q-5 7-16 9H36z' fill='#fff'/><path d='M14 8v15M14 41v15M28 8v15M28 41v15' {l}/>",
	"ricochet": "<path d='M6 55h52' {l}/><path d='M7 12L29 45L52 17' {l}/><path d='M38 16l15-1l1 15' {l}/><path d='M20 45l-5-4M38 46l6-4' {t}/>",
	"incendiary": "<path d='M33 3c3 12 18 18 18 36a19 20 0 0 1-38 0c0-9 5-13 8-20c3 3 5 5 5 9c6-6 8-14 7-25z' fill='#fff'/><path d='M26 55V42q0-8 6-13q6 5 6 13v13z' {k}/>",
	"explosive_tips": "<path d='M32 1l5 10l10-6l-2 12l13 1l-10 8l10 8l-13 1l2 8H17l2-8l-13-1l10-8l-10-8l13-1l-2-12l10 6z' fill='#fff'/><path d='M24 46V30q0-10 8-16q8 6 8 16v16z' {k}/><path d='M27.500 44V31q0-7 4.500-11q4.500 4 4.500 11v13z' fill='#fff'/><rect x='24' y='48' width='16' height='13' rx='2' fill='#fff'/>",
	"knockback": "<path d='M3 32h19M14 22l10 10l-10 10' {l}/><circle cx='49' cy='13' r='7' fill='#fff'/><path d='M45 23L36 39M44 25L58 30M43 27L32 22M36 39L50 46M36 39L42 56' {l}/>",
	"hair_trigger": "<path d='M4 10h56v12H4z' fill='#fff'/><path d='M12 22c0 24 8 32 22 32s20-10 20-32' {l}/><path d='M36 22c1 10-1 15-9 20' {l}/>",
	"tight_grouping": "<circle cx='32' cy='32' r='22' {l}/><path d='M32 2v15M32 47v15M2 32h15M47 32h15' {l}/><circle cx='28' cy='30' r='3.600' fill='#fff'/><circle cx='36' cy='29' r='3.600' fill='#fff'/><circle cx='32' cy='37' r='3.600' fill='#fff'/>",
	"extended_mag": "{b4}{b18}{b32}<path d='M2 36h44' {kl}/><rect x='4' y='49' width='10' height='6' fill='#fff'/><rect x='18' y='49' width='10' height='6' fill='#fff'/><rect x='32' y='49' width='10' height='6' fill='#fff'/><path d='M54 22v16M46 30h16' {l}/>",
	# --- aura
	"fast_charge": "<rect x='5' y='15' width='48' height='34' rx='6' {l}/><rect x='55' y='25' width='6' height='14' rx='2' fill='#fff'/><path d='M33 17L17 35h10l-3 13l17-18H30z' fill='#fff'/>",
	"deep_reserves": "<path d='M14 14v36c0 5 8 9 18 9s18-4 18-9V14' {l}/><ellipse cx='32' cy='13' rx='18' ry='7' {l}/><path d='M19 30c4 3 22 3 26 0v19c-3 5-23 5-26 0z' fill='#fff'/><path d='M32 36v13M25.500 42.500h13' {kl}/>",
	"directors_cut": "<rect x='6' y='27' width='52' height='31' rx='4' fill='#fff'/><path d='M5 20L55 6l3 10L8 30z' fill='#fff'/><path d='M17 17l7 8M30 13l7 8M43 9.500l7 8' {kl}/><path d='M27 35v16l14-8z' {k}/>",
	"overflow": "<rect x='16' y='31' width='32' height='29' rx='4' {l}/><path d='M19 38q6-5 13 0t13 0v19H19z' fill='#fff'/><path d='M32 4v15M22 13L32 3l10 10' {l}/><path d='M7 34q5 7 0 11q-5-4 0-11zM57 34q5 7 0 11q-5-4 0-11z' fill='#fff'/><path d='M14 26h36' {l}/>",
	"not_today": "<path d='M20 34V14M29 32V7M38 32V9M47 35V16' fill='none' stroke='#fff' stroke-width='7.500' stroke-linecap='round'/><path d='M16.300 30h34.400v12c0 12-8 19-17 19c-8 0-13-4-17-11L6.500 37c-2-5 4-8 7-4l2.800 4z' fill='#fff'/>",
	"main_character": "<path d='M32 2v8M11 10l5 6M53 10l-5 6M2 30h8M54 30h8' {l}/><circle cx='32' cy='24' r='9' fill='#fff'/><path d='M12 60c0-16 8-24 20-24s20 8 20 24z' fill='#fff'/><path d='M32 41l3 6.500l7 .8l-5.200 4.700l1.400 7l-6.200-3.500l-6.200 3.500l1.400-7l-5.200-4.700l7-.8z' {k}/>",
	"personal_space": "<circle cx='32' cy='24' r='6' fill='#fff'/><path d='M22 46c0-9 4-13 10-13s10 4 10 13z' fill='#fff'/><path d='M17 17a21 21 0 0 0 0 30M47 17a21 21 0 0 1 0 30' {l}/><path d='M8 9a32 32 0 0 0 0 46M56 9a32 32 0 0 1 0 46' {l}/>",
	"untouchable": "<path d='M6 56V34a26 26 0 0 1 52 0v22z' {l}/><circle cx='32' cy='27' r='6.500' fill='#fff'/><path d='M20 53c0-11 5-16 12-16s12 5 12 16z' fill='#fff'/>",
	# --- multiplier
	"showman": "<path d='M32 3l8.500 18.500l20 2.400l-14.800 13.800l3.900 19.900L32 47.700L14.400 57.600l3.900-19.900L3.500 23.900l20-2.400z' fill='#fff'/><path d='M32 25v15M24.500 32.500h15' {kl}/>",
	"slow_burn": "<circle cx='32' cy='37' r='22' {l}/><path d='M26 5h12M32 5v9M50 15l5 5' {l}/><path d='M32 28c2 5 8 7 8 14a8 8 0 0 1-16 0c0-4 2-5 3-8l3 3c2-2 2-5 2-9z' fill='#fff'/>",
	"headliner": "<path d='M6 34l20 22M26 34L6 56' fill='none' stroke='#fff' stroke-width='7' stroke-linecap='round'/><path d='M46 57V14M33 26L46 11l13 15' fill='none' stroke='#fff' stroke-width='7' stroke-linecap='round' stroke-linejoin='round'/>",
	"slide_show": "<circle cx='25' cy='13' r='7' fill='#fff'/><path d='M25 24L21 41L40 41L55 50M24 28L40 30M21 41L9 50' {l}/><path d='M4 59h56' {t}/><path d='M3 22h9M2 32h8' {t}/>",
	"rail_baron": "<circle cx='33' cy='11' r='7' fill='#fff'/><path d='M32 21L30 35M32 24L15 21M32 24L49 27M30 35L19 45M30 35L43 41L42 50' {l}/><path d='M4 48L60 60' {l}/><path d='M9 38l-6-3M12 35l-2-7' {t}/>",
	"high_flyer": "<path d='M54 3L34 27' {l}/><circle cx='26' cy='20' r='7' fill='#fff'/><path d='M34 27L25 33L20 46L34 52M20 46L9 56M25 33L38 22' {l}/><path d='M60 26q-4 20-18 30' {t}/><path d='M50 56l-9 1l1-9' {t}/>",
	# --- movement
	"iron_grip": "<path d='M32 2v60' fill='none' stroke='#fff' stroke-width='6' stroke-linecap='round'/><g fill='#fff' stroke='#0b0d10' stroke-width='2.500'><rect x='13' y='13' width='33' height='11' rx='5.500'/><rect x='12' y='23' width='36' height='11' rx='5.500'/><rect x='13' y='33' width='34' height='11' rx='5.500'/><rect x='15' y='43' width='29' height='10' rx='5'/><path d='M44 14c10 0 12 7 12 17s-3 17-11 18z'/></g>",
	"kneepads": "<path d='M16 10q16-7 32 0l3 18q-2 18-19 28q-17-10-19-28z' fill='#fff'/><path d='M22 20q10-4 20 0M21 30q11 8 22 0' {kl}/><path d='M3 18h9M3 38h11M52 18h9M50 38h11' {l}/>",
	"second_wind": "<circle cx='41' cy='10' r='7' fill='#fff'/><path d='M37 20L29 37L41 44L37 59M29 37L23 48L11 49M36 22L25 24L19 33M37 22L46 31L56 28' {l}/><path d='M3 14h17M2 24h10M3 38h8' {t}/>",
	# --- body
	"thick_skin": "<path d='M32 3L56 11v18c0 16-10 26-24 32C18 55 8 45 8 29V11z' fill='#fff'/><path d='M32 18v26M19 31h26' fill='none' stroke='#0b0d10' stroke-width='7' stroke-linecap='round'/>",
	"extra_strength": "<rect x='12' y='14' width='9' height='36' rx='3' fill='#fff'/><rect x='43' y='14' width='9' height='36' rx='3' fill='#fff'/><rect x='3' y='21' width='7' height='22' rx='3' fill='#fff'/><rect x='54' y='21' width='7' height='22' rx='3' fill='#fff'/><rect x='20' y='28' width='24' height='8' fill='#fff'/>",
	# --- interface
	"reroll": "<path d='M53 27A22 22 0 0 0 13 21M11 37a22 22 0 0 0 40 6' fill='none' stroke='#fff' stroke-width='6.500' stroke-linecap='round'/><path d='M9 7v17h17zM55 57V40H38z' fill='#fff'/>",
	"star": "<path d='M32 3l8.500 18.500l20 2.400l-14.800 13.800l3.900 19.900L32 47.700L14.400 57.600l3.900-19.900L3.500 23.900l20-2.400z' fill='#fff'/>",
}

static var _cache: Dictionary = {}


static func has(id: String) -> bool:
	return SHAPES.has(id)


static func texture(id: String) -> Texture2D:
	var key := id if SHAPES.has(id) else FALLBACK
	if not _cache.has(key):
		var img := Image.new()
		var err := img.load_svg_from_string(svg(key), PX / 64.0)
		if err != OK:
			push_error("AugmentIcons: '%s' did not parse (%d)" % [key, err])
			return null
		img.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


static func svg(id: String) -> String:
	var line := "fill='none' stroke='%s' stroke-width='%s' stroke-linecap='round' stroke-linejoin='round'"
	var body: String = SHAPES[id]
	for x: int in [4, 18, 32]:
		body = body.replace("{b%d}" % x, "<path d='%s' fill='#fff'/>" % (_BULLET % x))
	body = body.replace("{l}", line % ["#fff", "5.5"]).replace("{t}", line % ["#fff", "3.8"])
	body = body.replace("{kl}", line % [INK, "4.5"]).replace("{k}", "fill='%s'" % INK)
	return "<svg xmlns='http://www.w3.org/2000/svg' width='64' height='64' viewBox='0 0 64 64'>%s</svg>" % body


static func clear_cache() -> void:
	_cache.clear()
