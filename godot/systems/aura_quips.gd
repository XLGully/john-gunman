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
	"Let's split your brains from your skull.",
	"I'm authorised to use unreasonable force.",
	"Due process? You're due being obliterated.",
	"I AM the military-industrial complex.",
	"Open wide. Here comes democracy.",
	"Let's introduce your internal organs to American foreign policy.",
	"I'm about to put the terror in counter-terrorism.",
	"Your organisation's about to undergo some radical restructuring.",
	"I'm sending you back to the periodic table.",
	"According to my calculations, you're screwed.",
]
const END: Array[String] = [
	"I just disproved the theory of your survival.",
	"You were here. Now you're theoretical.",
	"Looks like you weren't so elementary after all.",
	"Now you're none of my conCERN.",
	"E equals MC goodbye.",
	"Hypothesis confirmed. You're dead.",
	"That concludes today's demonstration.",
	"Class dismissed.",
	"I've just discovered a new element. Deadium.",
	"Another breakthrough in particle separation.",
	"For every action, there's a belt-fed reaction.",
	"Somebody's gotta justify the budget.",
	"National security has been restored.",
	"I'll let the press secretary handle this one.",
	"That's gonna need some redacting.",
	"Another successful peacekeeping operation.",
	"That's what I call a peaceful transition of power.",
	"Congress is gonna love this.",
	"I'd like to thank the American taxpayer.",
	"No further questions.",
	"That's gonna be a hell of a Freedom of Information request.",
	"Another victory for quiet diplomacy.",
	"We'll blame that one on the Russians.",
	"I got the Swiss considering picking a side.",
	"I just set particle physics back sixty years.",
	"You've been atomically discharged.",
	"That's what we call a significant reduction in sample size.",
	"Another successful application of the scientific method.",
]
const EXPLOSION: Array[String] = [
	"That's what I call a violent collision.",
	"Rest in particles.",
	"Now that's a Big Bang!",
	"That shit registered in Luxembourg.",
	"Another tragic industrial accident.",
	"Looks like we found the God particle. And sent you to meet him.",
	"That's how we split the atom in America.",
	"Now we're doing high-energy physics.",
	"I think I just proved the expanding universe theory.",
	"You have the right to remain scattered.",
	"Say hello to your constituent parts.",
	"Opps wanted some initiative. Blew up their entire quadrant. I'm moving like Oppenheimer.",
]

# Match by subtitle so editing pool order never changes which recording plays.
const CLIPS := {
	"You're about to be disentangled.": "activation/activation_01_disentangled.wav",
	"You're about to be Swiss cheese.": "activation/activation_02_swiss_cheese.wav",
	"Consider this your exit interview.": "activation/activation_03_exit_interview.wav",
	"Visiting hours are over.": "activation/activation_04_visiting_hours.wav",
	"Hope you've got health insurance.": "activation/activation_05_health_insurance.wav",
	"Time to conduct a field experiment.": "activation/activation_06_field_experiment.wav",
	"Let's give those Swiss boys some data.": "activation/activation_07_swiss_data.wav",
	"I came to split atoms and kick ass. I'm all out of atoms.": "activation/activation_08_split_atoms.wav",
	"Accelerate this!": "activation/activation_09_accelerate_this.wav",
	"I've got a PhD in kicking ass.": "activation/activation_10_phd_kicking_ass.wav",
	"Yeah, I've got a PhD. Pretty Huge Deltoids.": "activation/activation_11_pretty_huge_deltoids.wav",
	"I've got a PhD in Applied Violence.": "activation/activation_12_applied_violence.wav",
	"Peer review this, asshole!": "activation/activation_13_peer_review.wav",
	"I'm here to conduct a little weapons-grade research.": "activation/activation_14_weapons_grade_research.wav",
	"I've got clearance to violate the laws of physics.": "activation/activation_15_laws_of_physics.wav",
	"I'm here to accelerate the peace process.": "activation/activation_16_peace_process.wav",
	"Let's turn some bad guys into background radiation.": "activation/activation_17_background_radiation.wav",
	"Let's split your brains from your skull.": "activation/activation_18_split_your_brains.wav",
	"I'm authorised to use unreasonable force.": "activation/activation_19_unreasonable_force.wav",
	"Due process? You're due being obliterated.": "activation/activation_20_due_process.wav",
	"I AM the military-industrial complex.": "activation/activation_21_military_industrial_complex.wav",
	"Open wide. Here comes democracy.": "activation/activation_22_democracy.wav",
	"Let's introduce your internal organs to American foreign policy.": "activation/activation_23_foreign_policy.wav",
	"I'm about to put the terror in counter-terrorism.": "activation/activation_24_counter_terrorism.wav",
	"Your organisation's about to undergo some radical restructuring.": "activation/activation_25_radical_restructuring.wav",
	"I just disproved the theory of your survival.": "expiration/expiration_01_theory_of_survival.wav",
	"You were here. Now you're theoretical.": "expiration/expiration_02_theoretical.wav",
	"Looks like you weren't so elementary after all.": "expiration/expiration_03_elementary.wav",
	"Now you're none of my conCERN.": "expiration/expiration_04_concern.wav",
	"E equals MC goodbye.": "expiration/expiration_05_mc_goodbye.wav",
	"Hypothesis confirmed. You're dead.": "expiration/expiration_06_hypothesis_confirmed.wav",
	"That concludes today's demonstration.": "expiration/expiration_07_demonstration.wav",
	"Class dismissed.": "expiration/expiration_08_class_dismissed.wav",
	"I've just discovered a new element. Deadium.": "expiration/expiration_09_deadium.wav",
	"Another breakthrough in particle separation.": "expiration/expiration_10_particle_separation.wav",
	"For every action, there's a belt-fed reaction.": "expiration/expiration_11_belt_fed_reaction.wav",
	"Somebody's gotta justify the budget.": "expiration/expiration_12_justify_the_budget.wav",
	"National security has been restored.": "expiration/expiration_13_national_security.wav",
	"I'll let the press secretary handle this one.": "expiration/expiration_14_press_secretary.wav",
	"That's gonna need some redacting.": "expiration/expiration_15_redacting.wav",
	"Another successful peacekeeping operation.": "expiration/expiration_16_peacekeeping.wav",
	"That's what I call a peaceful transition of power.": "expiration/expiration_17_transition_of_power.wav",
	"Congress is gonna love this.": "expiration/expiration_18_congress.wav",
	"I'd like to thank the American taxpayer.": "expiration/expiration_19_taxpayer.wav",
	"No further questions.": "expiration/expiration_20_no_further_questions.wav",
	"That's gonna be a hell of a Freedom of Information request.": "expiration/expiration_21_freedom_of_information.wav",
	"Another victory for quiet diplomacy.": "expiration/expiration_22_quiet_diplomacy.wav",
	"We'll blame that one on the Russians.": "expiration/expiration_23_blame_the_russians.wav",
	"I got the Swiss considering picking a side.": "expiration/expiration_24_swiss_picking_sides.wav",
	"I just set particle physics back sixty years.": "expiration/expiration_25_sixty_years.wav",
	"That's what I call a violent collision.": "explosive_kill/explosive_kill_01_violent_collision.wav",
	"Rest in particles.": "explosive_kill/explosive_kill_02_rest_in_particles.wav",
	"Now that's a Big Bang!": "explosive_kill/explosive_kill_03_big_bang.wav",
	"That shit registered in Luxembourg.": "explosive_kill/explosive_kill_04_luxembourg.wav",
	"Another tragic industrial accident.": "explosive_kill/explosive_kill_05_industrial_accident.wav",
	"Looks like we found the God particle. And sent you to meet him.": "explosive_kill/explosive_kill_06_god_particle.wav",
	"That's how we split the atom in America.": "explosive_kill/explosive_kill_07_split_the_atom.wav",
	"Now we're doing high-energy physics.": "explosive_kill/explosive_kill_08_high_energy_physics.wav",
	"I think I just proved the expanding universe theory.": "explosive_kill/explosive_kill_09_expanding_universe.wav",
	"You have the right to remain scattered.": "explosive_kill/explosive_kill_10_remain_scattered.wav",
	"Say hello to your constituent parts.": "explosive_kill/explosive_kill_11_constituent_parts.wav",
	"I'm sending you back to the periodic table.": "activation/activation_26_periodic_table.wav",
	"You've been atomically discharged.": "expiration/expiration_26_atomically_discharged.wav",
	"According to my calculations, you're screwed.": "activation/activation_27_calculations.wav",
	"That's what we call a significant reduction in sample size.": "expiration/expiration_27_sample_size.wav",
	"Another successful application of the scientific method.": "expiration/expiration_28_scientific_method.wav",
	"Opps wanted some initiative. Blew up their entire quadrant. I'm moving like Oppenheimer.": "explosive_kill/explosive_kill_12_oppenheimer.wav",
}


# Also loaded by standalone SceneTree tests before autoload names are registered.
static func _studio() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("StudioConfig")


static func recording(line: String) -> AudioStream:
	if not CLIPS.has(line):
		return null
	var path := "res://audio/voice/john_gunman/" + str(CLIPS[line])
	return _studio().sound_stream(path)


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
	var disabled: Array = _studio().get_value("voice", "disabled_lines", [])
	if not disabled.is_empty():
		lines = lines.filter(func(line): return line not in disabled)
		if lines.is_empty():
			return ""
	var index := randi_range(0, lines.size() - 1)
	if index == _last.get(pool, -1):
		index = (index + 1) % lines.size()
	_last[pool] = index
	return lines[index]
