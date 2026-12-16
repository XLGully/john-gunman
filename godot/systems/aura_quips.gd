class_name AuraQuips
extends RefCounted
## The only one-liners in the game: one when Pure Aura starts, one when it ends
## (director, decisions log #45). Deadpan and original, never film quotes.

const START: Array[String] = [
	"Overtime starts now.",
	"Clear my schedule.",
	"Somebody dim the sun.",
	"This meeting is now a briefing.",
	"I don't have a permit for this.",
	"Hold my calls.",
	"Consider this your exit interview.",
	"Visiting hours are over.",
]
const END: Array[String] = [
	"Clocking out.",
	"Reduced headcount.",
	"That's classified now.",
	"Send the bill to Geneva.",
	"HR will be in touch.",
	"Somebody mop this up.",
	"Meeting adjourned.",
	"And that was before lunch.",
]

static var _last := ""


static func pick(start: bool) -> String:
	var from := START if start else END
	var line: String = from[randi() % from.size()]
	if line == _last:
		line = from[(from.find(line) + 1) % from.size()]
	_last = line
	return line
