class_name ProceduralSfx
extends RefCounted
## Placeholder sounds synthesised at startup (16-bit mono AudioStreamWAV).
## No recorded or copyrighted audio ships with the prototype. Replace each
## generator with the real asset when the sound pass lands (see Henchman
## DEATH_SCREAM_LIBRARY_DIR for the scream hook).

const RATE := 22050
const GUNSHOT_VARIANTS := 4
const THUD_VARIANTS := 3
const RICOCHET_VARIANTS := 6
const MAX_YELPS_PER_SECOND := 6  # presentation rate limit, not a gameplay number
const MAX_THUDS_PER_SECOND := 14  # presentation rate limit for the quiet death pops

static var _cache: Dictionary = {}
static var _yelp_times: Array[int] = []
static var _thud_times: Array[int] = []


## M60 report: click transient + noise crack + falling-pitch thump + short tail,
## soft-clipped for loudness. Several seeded variants; M60 wraps them in an
## AudioStreamRandomizer so every shot differs slightly.
static func gunshot(variant: int = 0) -> AudioStreamWAV:
	var v := posmod(variant, GUNSHOT_VARIANTS)
	var key := "gunshot_%d" % v
	if not _cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 5 + v * 31
		var n := int(RATE * 0.24)
		var samples := PackedFloat32Array()
		samples.resize(n)
		var lp_body := 0.0
		var lp_tail := 0.0
		var prev_noise := 0.0
		var phase := 0.0
		var thump_hz := rng.randf_range(105.0, 135.0)
		for i in range(n):
			var t := float(i) / RATE
			var noise := rng.randf_range(-1.0, 1.0)
			var crack := (noise - prev_noise) * 0.5 * exp(-t * 70.0)  # crude high-pass
			prev_noise = noise
			lp_body = lerpf(lp_body, noise, 0.35)
			lp_tail = lerpf(lp_tail, noise, 0.06)
			var body := lp_body * exp(-t * 22.0)
			var tail := lp_tail * exp(-t * 9.0) * minf(t * 60.0, 1.0)
			phase += lerpf(thump_hz, 42.0, minf(t * 12.0, 1.0)) / RATE
			var thump := sin(TAU * phase) * exp(-t * 16.0)
			var click := (1.0 if i < 24 else 0.0) * rng.randf_range(0.6, 1.0)
			var x := click * 0.9 + crack * 1.4 + body * 1.3 + thump * 1.1 + tail * 1.2
			samples[i] = tanh(x * 1.6) * 0.95
		_cache[key] = _to_wav(samples)
	return _cache[key]


## Henchman's rifle: a short dry "tak" with next to no low end, so it sits beside the
## M60's thump instead of on top of it.
static func enemy_gunshot(variant: int = 0) -> AudioStreamWAV:
	var v := posmod(variant, GUNSHOT_VARIANTS)
	var key := "enemy_gunshot_%d" % v
	if not _cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 900 + v * 23
		var n := int(RATE * 0.16)
		var samples := PackedFloat32Array()
		samples.resize(n)
		var lp := 0.0
		var lp_slow := 0.0
		var phase := 0.0
		var knock_hz := rng.randf_range(330.0, 400.0)
		for i in range(n):
			var t := float(i) / RATE
			lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.5)
			lp_slow = lerpf(lp_slow, lp, 0.08)
			var snap := (lp - lp_slow) * exp(-t * 48.0)  # band of noise, lows taken out
			phase += lerpf(knock_hz, 190.0, minf(t * 20.0, 1.0)) / RATE
			var knock := sin(TAU * phase) * exp(-t * 42.0)
			var tail := (lp - lp_slow) * exp(-t * 18.0) * 0.18
			samples[i] = tanh((snap * 1.5 + knock * 0.6 + tail) * minf(t * 2000.0, 1.0) * 1.3) * 0.85 * minf(float(n - i) / 200.0, 1.0)
		_cache[key] = _to_wav(samples)
	return _cache[key]


## Quiet body-drop "thup" for the common death (no scream).
static func death_thud(variant: int) -> AudioStreamWAV:
	var v := posmod(variant, THUD_VARIANTS)
	var key := "thud_%d" % v
	if not _cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 300 + v
		var n := int(RATE * 0.16)
		var samples := PackedFloat32Array()
		samples.resize(n)
		var lp := 0.0
		var phase := 0.0
		var start_hz := rng.randf_range(150.0, 210.0)
		for i in range(n):
			var t := float(i) / RATE
			lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
			phase += lerpf(start_hz, 55.0, minf(t * 9.0, 1.0)) / RATE
			var env := exp(-t * 28.0) * minf(t * 400.0, 1.0)
			samples[i] = tanh((sin(TAU * phase) * 0.9 + lp * 0.8) * env * 1.4)
		_cache[key] = _to_wav(samples)
	return _studio_wav(key)


## Classic movie ricochet "pee-yowww": a sharp metallic tick, then a bright whine
## that swoops down in pitch with a fast doppler wobble and a ringing FM partial.
## Original synthesis (no recorded audio). Variants differ in length, sweep and wobble.
static func ricochet(variant: int) -> AudioStreamWAV:
	var v := posmod(variant, RICOCHET_VARIANTS)
	var key := "rico_%d" % v
	if not _cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 3100 + v * 17
		var seconds := rng.randf_range(0.38, 0.7)
		var start_hz := rng.randf_range(2600.0, 3600.0)
		var end_hz := rng.randf_range(700.0, 1200.0)
		var wob_hz := rng.randf_range(18.0, 34.0)
		var wob_depth := rng.randf_range(0.02, 0.05)
		var fm_ratio := rng.randf_range(1.38, 1.62)
		var n := int(RATE * seconds)
		var samples := PackedFloat32Array()
		samples.resize(n)
		var phase := 0.0
		var fm_phase := 0.0
		var hp_prev := 0.0
		for i in range(n):
			var t := float(i) / RATE
			var k := t / seconds
			# fast drop first, then a long glide: the "yowww"
			var hz := lerpf(start_hz, end_hz, 1.0 - pow(1.0 - k, 2.2))
			hz *= 1.0 + sin(TAU * wob_hz * t) * wob_depth * (1.0 - k)
			fm_phase += hz * fm_ratio / RATE
			phase += (hz + sin(TAU * fm_phase) * hz * 0.18) / RATE
			var whine_env := minf(t * 120.0, 1.0) * pow(1.0 - k, 1.6)
			var whine := sin(TAU * phase) * 0.8 + sin(TAU * phase * 2.0) * 0.15
			# metallic impact tick: high-passed noise burst, a few ms
			var noise := rng.randf_range(-1.0, 1.0)
			var hp := noise - hp_prev
			hp_prev = noise
			var tick := hp * exp(-t * 900.0) * 0.9
			samples[i] = tanh((whine * whine_env + tick) * 1.2) * 0.9
		_cache[key] = _to_wav(samples)
	return _studio_wav(key)


## Headshot: a helmet "dink" (two detuned bells) over a short pop.
static func headshot() -> AudioStreamWAV:
	if not _cache.has("headshot"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		var n := int(RATE * 0.28)
		var samples := PackedFloat32Array()
		samples.resize(n)
		for i in range(n):
			var t := float(i) / RATE
			var bell := sin(TAU * 2350.0 * t) * 0.5 + sin(TAU * 3720.0 * t) * 0.3
			var pop := rng.randf_range(-1.0, 1.0) * exp(-t * 90.0)
			samples[i] = tanh((bell * exp(-t * 16.0) + pop) * 1.1) * 0.8
		_cache["headshot"] = _to_wav(samples)
	return _studio_wav("headshot")


## Belt swap: "start" = cover up and old belt out, "good" / "done" = belt in and cover
## slammed, "perfect" = the same with a bright ring, "jam" = dull clunk.
static func belt(beat: String) -> AudioStreamWAV:
	var key := "belt_" + beat
	if not _cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 300 + beat.length()
		var n := int(RATE * 0.5)
		var samples := PackedFloat32Array()
		samples.resize(n)
		# [time, pitch, loudness] of each metal knock
		var knocks: Array = {"start": [[0.0, 900.0, 0.5], [0.12, 620.0, 0.6], [0.3, 300.0, 0.35]],
			"jam": [[0.0, 190.0, 0.9], [0.09, 150.0, 0.6]]}.get(beat, [[0.0, 700.0, 0.6], [0.1, 420.0, 1.0]])
		for i in range(n):
			var t := float(i) / RATE
			var v := 0.0
			for k: Array in knocks:
				var dt := t - float(k[0])
				if dt >= 0.0:
					v += (sin(TAU * float(k[1]) * dt) * 0.5 + sin(TAU * float(k[1]) * 2.76 * dt) * 0.3
						+ rng.randf_range(-1.0, 1.0) * exp(-dt * 60.0)) * exp(-dt * 28.0) * float(k[2])
			if beat == "perfect":
				v += (sin(TAU * 1760.0 * t) + sin(TAU * 2637.0 * t) * 0.6) * exp(-t * 9.0) * 0.35
			samples[i] = tanh(v * 1.2) * 0.8
		_cache[key] = _to_wav(samples)
	return _studio_wav(key)


## Placeholder punch: "swing" = a rush of air, "hit" = a deep smack. Real ones go in audio/melee.
static func melee(beat: String) -> AudioStreamWAV:
	var key := "melee_" + beat
	if not _cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		var n := int(RATE * 0.28)
		var samples := PackedFloat32Array()
		samples.resize(n)
		var lp := 0.0
		for i in range(n):
			var t := float(i) / RATE
			var k := float(i) / float(n)
			if beat == "hit":
				lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.35)
				samples[i] = tanh((sin(TAU * (120.0 - 170.0 * t) * t) * 1.2 * exp(-t * 14.0) + lp * 1.6 * exp(-t * 40.0)) * 1.6) * 0.9 * (1.0 - k)
			else:
				lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.06 + 0.16 * sin(k * PI))
				samples[i] = lp * sin(k * PI) * 1.1
		_cache[key] = _to_wav(samples)
	return _studio_wav(key)


## Augment card screen. "open" shutter slam, "deal" card thump, "flip", "hover", "reroll", and
## one pick per suit: "gold" bells, "camo" bolt and shot, "red" rising rush, "blue" arcade run.
static func card(kind: String) -> AudioStreamWAV:
	var key := "card_" + kind
	if not _cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 900 + kind.hash() % 1000
		# [start, pitch, pitch at the end, decay, loudness, noise loudness] of each layer
		var layers: Array = {
			"open": [[0.0, 150.0, 45.0, 9.0, 0.9, 0.5], [0.16, 90.0, 40.0, 12.0, 0.9, 0.7]],
			"deal": [[0.0, 210.0, 60.0, 26.0, 0.9, 0.6]],
			"flip": [[0.0, 500.0, 1300.0, 34.0, 0.25, 0.5]],
			"hover": [[0.0, 1250.0, 1500.0, 60.0, 0.4, 0.1]],
			"reroll": [[0.0, 420.0, 900.0, 24.0, 0.3, 0.3], [0.07, 520.0, 1100.0, 24.0, 0.3, 0.3], [0.14, 640.0, 1400.0, 20.0, 0.35, 0.3]],
			"gold": [[0.0, 120.0, 45.0, 10.0, 0.9, 0.3], [0.0, 1046.5, 1046.5, 5.0, 0.4, 0.0], [0.05, 1318.5, 1318.5, 5.0, 0.35, 0.0], [0.10, 1568.0, 1568.0, 4.0, 0.4, 0.0]],
			"camo": [[0.0, 820.0, 700.0, 40.0, 0.5, 0.5], [0.08, 480.0, 400.0, 34.0, 0.6, 0.5], [0.17, 140.0, 42.0, 9.0, 1.1, 1.0]],
			"red": [[0.0, 180.0, 900.0, 7.0, 0.45, 0.5], [0.16, 130.0, 42.0, 9.0, 1.1, 0.6]],
			"blue": [[0.0, 110.0, 45.0, 11.0, 0.8, 0.2], [0.0, 659.3, 659.3, 14.0, 0.4, 0.0], [0.06, 880.0, 880.0, 14.0, 0.4, 0.0], [0.12, 1108.7, 1108.7, 12.0, 0.4, 0.0], [0.18, 1760.0, 1760.0, 7.0, 0.45, 0.0]],
		}.get(kind, [])
		var n := int(RATE * (0.12 if kind in ["hover", "flip"] else 0.7))
		var samples := PackedFloat32Array()
		samples.resize(n)
		var phases := PackedFloat32Array()
		phases.resize(layers.size())
		var lp := 0.0
		for i in range(n):
			var t := float(i) / RATE
			lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.3)
			var v := 0.0
			for l in range(layers.size()):
				var a: Array = layers[l]
				var dt := t - float(a[0])
				if dt < 0.0:
					continue
				phases[l] += lerpf(float(a[1]), float(a[2]), minf(dt * 8.0, 1.0)) / RATE
				v += (sin(TAU * phases[l]) * float(a[4]) + lp * float(a[5]) * exp(-dt * 12.0)) * exp(-dt * float(a[3])) * minf(dt * 900.0, 1.0)
			samples[i] = tanh(v * 1.3) * 0.8 * minf(float(n - i) / 400.0, 1.0)
		_cache[key] = _to_wav(samples)
	return _studio_wav(key)


## Bullet-into-body "thwap" (short, mid-heavy).
static func flesh_hit() -> AudioStreamWAV:
	if not _cache.has("flesh"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 41
		var n := int(RATE * 0.07)
		var samples := PackedFloat32Array()
		samples.resize(n)
		var lp := 0.0
		for i in range(n):
			var t := float(i) / RATE
			lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.4)
			var env := exp(-t * 55.0)
			samples[i] = tanh((lp * 1.2 + sin(TAU * 210.0 * t) * 0.6) * env * 1.5)
		_cache["flesh"] = _to_wav(samples)
	return _studio_wav("flesh")


static func boom() -> AudioStreamWAV:
	if not _cache.has("boom"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 9
		var n := int(RATE * 1.1)
		var samples := PackedFloat32Array()
		samples.resize(n)
		var lp := 0.0
		for i in range(n):
			var t := float(i) / RATE
			var env := exp(-t * 3.2) * minf(t * 200.0, 1.0)
			lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.08)
			var rumble := sin(TAU * (55.0 - 20.0 * t) * t)
			samples[i] = clampf((lp * 3.0 + rumble * 0.5) * env, -1.0, 1.0)
		_cache["boom"] = _to_wav(samples)
	return _studio_wav("boom")


## Drops the generated streams (called when the main scene exits, so nothing is
## left referenced at shutdown). They are rebuilt lazily on next use.
static func clear_cache() -> void:
	_cache.clear()
	_yelp_times.clear()
	_thud_times.clear()


## Simple global rate limit so a 20-kill explosion does not play 20 screams.
static func can_yelp() -> bool:
	return _rate_ok(_yelp_times, MAX_YELPS_PER_SECOND)


## Same idea for the quiet death thuds, so a 30-kill blast is one crunch, not 30.
static func can_thud() -> bool:
	return _rate_ok(_thud_times, MAX_THUDS_PER_SECOND)


static func _rate_ok(times: Array[int], max_per_second: int) -> bool:
	var now := Time.get_ticks_msec()
	while not times.is_empty() and now - times[0] > 1000:
		times.pop_front()
	if times.size() >= max_per_second:
		return false
	times.append(now)
	return true


static func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	return wav

static func _studio_wav(key: String) -> AudioStreamWAV:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		var studio := tree.root.get_node_or_null("StudioConfig")
		if studio != null:
			var wav := studio.sound_stream("sfx/" + key) as AudioStreamWAV
			if wav != null:
				return wav
	return _cache[key]
