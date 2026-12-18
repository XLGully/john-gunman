class_name AuraQuips
extends RefCounted
## One rotation per player and trigger. The last line in each pool cannot repeat.
const START: Array[String] = [
	"You're about to be disentangled.",
	"You're about to be Swiss cheese.",
	"Consider this your exit interview.",
	"Visiting hours are over.",
	"Hope you've got health insurance.",
	"Time to conduct a field experiment.",
	"Let's give those Swiss boys some data.",
	"I came to split atoms and kick ass. I'm all out of atoms.",
	"Accelerate this!",
	"I've got a PhD in kicking ass.",
	"Yeah, I've got a PhD. Pretty Huge Deltoids.",
	"I've got a PhD in Applied Violence.",
	"Peer review this, asshole!",
	"I'm here to conduct a little weapons-grade research.",
	"I've got clearance to violate the laws of physics.",
	"I'm here to accelerate the peace process.",
	"Let's turn some bad guys into background radiation.",
]
const END: Array[String] = [
	"I just disproved the theory of your survival.",
	"You were here. Now you're theoretical.",
	"Looks like you weren't so elementary after all.",
	"Now you're none of my conCERN.",
	"E equals MC goodbye.",
	"Hypothesis confirmed. You're dead.",
]
const EXPLOSION: Array[String] = [
	"That's what I call a violent collision.",
	"Rest in particles.",
	"Now that's a Big Bang!",
]

const BLAST_COOLDOWN_MS := 12000
var _last: Dictionary = {}
var _blast_ready_ms := 0


func pick(start: bool) -> String:
	_blast_ready_ms = Time.get_ticks_msec() + BLAST_COOLDOWN_MS
	return _choose("start", START) if start else _choose("end", END)


func blast_line(cause: String, now_ms: int) -> String:
	if now_ms < _blast_ready_ms or cause not in ["grenade", "prop", "explosive_tip"]:
		return ""
	_blast_ready_ms = now_ms + BLAST_COOLDOWN_MS
	return _choose("explosion", EXPLOSION)


func _choose(pool: String, lines: Array[String]) -> String:
	var index := randi_range(0, lines.size() - 1)
	if index == _last.get(pool, -1):
		index = (index + 1) % lines.size()
	_last[pool] = index
	return lines[index]
