extends CanvasLayer
## Runs above the paused level picker. The player's clock drives the captions.
signal completed

const TRACK := "res://audio/voice/opening.mp3"
const CUES := [
	[1.65,5.959,"STEVE: John. You ever heard of a man named Viktor Trenbolov?"],
	[6.189,7.932,"JOHN: The Anabolian?"],
	[8.092,12.592,"STEVE: That's right. Former general in the Anabolian People's Army."],
	[12.832,15.228,"STEVE: Three-time Mr Anabolia."],
	[15.868,20.709,"STEVE: For years, he's been making a fortune exporting illegal steroids,"],
	[20.899,29.251,"STEVE: counterfeit protein supplements and second-hand gym equipment out of the Democratic People's Republic of Greater Anabolia."],
	[29.761,39.069,"STEVE: Six hours ago, Trenbolov and a group of men from his old command seized the entire CERN research complex on the Franco-Swiss border."],
	[39.309,42.366,"STEVE: They're holding hundreds of scientists hostage."],
	[42.596,47.224,"STEVE: He's got the world's most powerful particle accelerator at his disposal."],
	[47.474,52.222,"JOHN: What's a guy like Trenbolov want with a particle accelerator?"],
	[52.662,54.365,"STEVE: Mass, John."],
	[54.705,55.778,"JOHN: Mass?"],
	[56.018,58.01,"STEVE: Unlimited mass."],
	[58.74,66.993,"STEVE: Our intelligence suggests he's trying to manipulate the Higgs field to achieve something previously thought physically impossible."],
	[67.673,70.76,"STEVE: One hundred per cent muscle mass."],
	[71.62,73.466,"JOHN: Jesus Christ."],
	[73.766,77.914,"STEVE: If he succeeds, the consequences could be catastrophic."],
	[78.154,83.543,"STEVE: We're talking about a fundamental disruption to the very fabric of the universe."],
	[83.713,88.287,"JOHN: Since when does Trenbolov understand particle physics?"],
	[88.487,91.727,"STEVE: He doesn't. That's what concerns us."],
	[92.207,102.928,"STEVE: At 0430 hours this morning, the President personally authorised a covert special forces operation deep inside Swiss territory."],
	[103.268,107.542,"STEVE: The Pentagon's calling it Operation Quiet Diplomacy."],
	[107.792,110.598,"JOHN: Have the Swiss requested our assistance?"],
	[110.798,114.007,"STEVE: They've specifically requested we stay out of it."],
	[114.197,115.799,"JOHN: When do we leave?"],
	[116.029,119.456,"STEVE: We've been in Swiss airspace for twenty minutes."],
	[120.436,128.61599999999999,"HQ: Your orders are simple. Infiltrate that facility, rescue the scientists and neutralise Trenbolov and his men before he activates the accelerator."],
	[128.836,130.498,"JOHN: What about backup?"],
	[130.808,132.697,"HQ: John. You are the backup."],
	[133.117,140.386,"HQ: Officially, the United States has no knowledge of this operation. If you're captured, the government will deny any knowledge of your existence."],
	[140.61599999999999,142.56,"JOHN: What about my pension?"],
	[142.91,143.55,"HQ: That too."],
	[145.07,146.887,"HQ: And John. One more thing."],
	[147.067,147.915,"JOHN: Yeah?"],
	[148.155,156.599,"STEVE: Intel suggests Trenbolov's been stockpiling experimental performance-enhancing substances throughout the facility."],
	[157.019,161.861,"STEVE: Whatever you do, stay away from those steroids."],
	[162.691,164.369,"JOHN: No promises."],
]
var audio := AudioStreamPlayer.new()
var caption := Label.new()
var heading := Label.new()
var status := Label.new()
var done := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 110
	if not StudioConfig.get_value("voice", "story", true):
		finish.call_deferred()
		return
	var bg := ColorRect.new()
	bg.color = Color("081318")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_add_text(status, 0.17, 17, Color("7ee3c4"))
	_add_text(heading, 0.35, 35, Color("f0efe0"))
	_add_text(caption, 0.65, 24, Color.WHITE)
	var skip := Button.new()
	skip.text = "SKIP BRIEFING   [ESC / MENU]"
	skip.pressed.connect(finish)
	bg.add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 30)
	audio.bus = &"Dialogue"
	caption.visible = StudioConfig.get_value("voice", "subtitles", true)
	add_child(audio)
	audio.finished.connect(finish)
	audio.stream = StudioConfig.sound_stream(TRACK)
	audio.play()


func _add_text(label: Label, y: float, font_size: int, colour: Color) -> void:
	get_child(0).add_child(label)
	label.anchor_left = 0.08
	label.anchor_right = 0.92
	label.anchor_top = y
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)


func _process(_delta: float) -> void:
	var t := audio.get_playback_position()
	if not audio.playing:
		finish()
		return
	status.text = "B.I.C.E.P.S.    /    CLASSIFIED    /    SWISS AIRSPACE"
	heading.text = "MISSION BRIEFING"
	if t >= 165.0:
		status.text = "GENEVA, SWITZERLAND    /    0600 HOURS"
		heading.text = "JOHN GUNMAN\nOPERATION QUIET DIPLOMACY"
	elif t >= 120.0 and t < 148.0:
		heading.text = "SECURE RADIO   /   HQ"
	elif t >= 92.0:
		heading.text = "OPERATION QUIET DIPLOMACY"
	elif t >= 29.7:
		heading.text = "TARGET   /   CERN"
	caption.text = ""
	for cue: Array in CUES:
		if t >= cue[0] and t < cue[1]:
			caption.text = cue[2]
			break


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_START, JOY_BUTTON_A, JOY_BUTTON_B]:
		get_viewport().set_input_as_handled()
		finish()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER]:
		get_viewport().set_input_as_handled()
		finish()


func finish() -> void:
	if done:
		return
	done = true
	audio.stop()
	queue_free()
	completed.emit()
