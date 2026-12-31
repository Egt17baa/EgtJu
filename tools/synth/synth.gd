class_name Synth
extends RefCounted
## Makes from formulas every sound that is not in assets/: the effects are here, those of the
## steps that are walked in SynthStory, those of the station and of the robot in SynthStation, the voices in
## SynthVoices and the music in SynthMusic. tools/bake_audio.gd writes them to assets/vortice/audio, and none of this goes into the game.
## The speaker of a phone plays almost nothing below 200 Hz, so even the deepest
## sounds carry something above that.

const RATE: int = 22050
const PEAK: float = 0.88
## Length of each one.
const SECONDS: Dictionary[StringName, float] = {
	&"press": 0.12,
	&"focus": 0.06,
	&"absorb": 0.2,
	&"pad_echo": 12.0,
	&"pad_home": 12.0,
	&"bells": 15.0,
	&"voice_eco": 0.42,
	&"voice_log": 0.05,
	&"motif": 3.6,
	&"motif_home": 4.2,
	&"title": 2.8,
	&"ambient": 3.0,
	&"klaxon": 1.6,
	&"servo": 0.8,
	&"goal": 0.6,
	&"glove": 4.0,
	&"launch": 0.45,
	&"impact": 0.55,
	&"shield": 0.6,
	&"clang": 0.5,
	&"explosion": 1.5,
	&"hurt": 0.75,
	&"burst": 2.2,
	&"overload": 0.34,
	&"alert": 0.5,
	&"voice_sentinel": 0.11,
	&"voice_ibarra": 0.09,
	&"voice_vega": 0.05,
	&"voice_vega_4": 0.05,
	&"voice_guardian": 0.22,
	&"hover": 1.0,
	&"drone_shot": 0.42,
	&"cannon": 0.7,
	&"thud": 0.6,
	&"crunch": 0.5,
	&"wreck": 1.7,
	&"clink": 0.4,
	&"whizz": 0.45,
	&"cleared": 2.2,
	&"upgrade": 1.7,
	&"core": 4.0,
	&"pulse_level": SynthMusic.LEVEL_BAR,
	&"pulse_menu": SynthMusic.MENU_BAR,
	&"heavy_step": 0.9,
	&"roar": 2.4,
	&"cage_close": 3.6,
	&"cage_open": 3.6,
	&"choice": 3.4,
	&"strain": 4.0,
	&"drag": 3.0,
	&"bees": 3.0,
	&"fountain": 4.0,
	&"creak": 1.3,
	&"engine_torn": 2.4,
	&"set_down": 0.8,
	&"blanket": 0.8,
	&"air_out": 2.8,
	&"air_in": 2.7,
	&"floor_breaks": 2.4,
	&"let_go": 1.2,
	&"weight": 1.2,
	&"landing": 0.6,
	&"water_take": 1.4,
	&"water_pour": 1.8,
	&"drip": 0.24,
	&"ram_rise": 1.0,
	&"ram": 1.0,
	&"barrels": 1.4,
	&"vent": 1.5,
	&"mach_hum": 3.0,
	&"mach_fan": 4.0,
	&"mach_pipe": 5.0,
	&"mach_field": 4.0,
	&"mach_rail": 1.7,
	&"mach_knock": 1.0,
	&"mach_relay": 0.4,
	&"mach_cable": 2.4,
	&"servo_turn": 0.34,
	&"servo_stop": 0.26,
	&"step_tile": 0.2,
	&"step_plate": 0.3,
	&"step_grate": 0.3,
	&"step_stone": 0.2,
	&"step_dust": 0.28,
	&"gen_feed": 0.6,
	&"gen_loop": 4.0,
	&"gen_start": 3.0,
	&"gen_stop": 2.4,
	&"gen_arc": 0.6,
	&"gen_pulse": 1.3,
	&"gen_repair": 1.2,
	&"march": SynthMusic.MENU_BAR,
	&"rush": SynthMusic.LEVEL_BAR,
	&"heart": SynthMusic.LEVEL_BAR,
	&"glass": SynthMusic.LEVEL_BAR * 2.0,
}
## These start again when they end, with no seam.
const LOOPS: Array[StringName] = [&"ambient", &"glove", &"alert", &"hover", &"core", &"pad_echo", &"pad_home",
		&"bells", &"pulse_level", &"pulse_menu", &"strain", &"drag", &"bees", &"fountain", &"mach_hum", &"mach_fan", &"mach_pipe", &"mach_field",
		&"gen_loop", &"march", &"rush", &"heart", &"glass"]
## The ones with nothing high in them need fewer samples.
const RATES: Dictionary[StringName, int] = {&"pad_echo": 8000, &"pad_home": 8000, &"core": 8000, &"glove": 8000,
		&"bells": 11025, &"motif": 11025, &"motif_home": 11025, &"cleared": 11025, &"choice": 11025, &"goal": 11025,
		&"upgrade": 11025, &"glass": 11025}


static func render(kind: StringName) -> AudioStreamWAV:
	var rate: int = RATES.get(kind, RATE)
	var samples: PackedFloat32Array = []
	samples.resize(roundi(SECONDS[kind] * rate))
	match kind:
		&"absorb":
			_absorb(samples)
		&"launch":
			_launch(samples)
		&"impact":
			_impact(samples)
		&"shield":
			_shield(samples)
		&"clang":
			_clang(samples)
		&"explosion":
			_explosion(samples, 78.0, 3.4, 11)
		&"hurt":
			_hurt(samples)
		&"burst":
			_explosion(samples, 105.0, 2.0, 23)
			_add_dive(samples)
		&"overload":
			_overload(samples)
		&"alert":
			_alert(samples)
		&"ambient":
			_ambient(samples)
		&"glove":
			_glove(samples)
		&"hover":
			_hover(samples)
		&"drone_shot":
			_drone_shot(samples)
		&"cannon":
			_cannon(samples)
		&"thud":
			_thud(samples)
		&"whizz":
			_whizz(samples)
		&"crunch":
			_crunch(samples)
		&"wreck":
			_wreck(samples)
		&"clink":
			_clink(samples)
		&"heavy_step":
			_heavy_step(samples)
		&"roar":
			_roar(samples)
		&"servo":
			_servo(samples)
		&"klaxon":
			_klaxon(samples)
		&"cage_close":
			_sweep(samples, 520.0, 42.0)
		&"cage_open":
			_sweep(samples, 60.0, 760.0)
		&"press":
			chime(samples, 0.0, 880.0, 1.0, 45.0)
			chime(samples, 0.03, 1320.0, 0.6, 50.0)
		&"focus":
			chime(samples, 0.0, 1100.0, 1.0, 90.0)
		&"strain", &"drag", &"bees", &"fountain", &"creak", &"engine_torn", &"set_down", &"blanket", &"air_out", &"air_in", \
				&"floor_breaks", &"let_go", &"weight", &"landing", &"water_take", &"water_pour", &"drip", &"ram_rise", \
				&"ram", &"barrels", &"vent":
			SynthStory.fill(kind, samples)
		_:
			if String(kind).begins_with("voice_"):
				SynthVoices.fill(kind, samples)
			elif kind in SynthStation.KINDS:
				SynthStation.fill(kind, samples)
			else:
				SynthMusic.fill(kind, samples, rate)
	if kind not in LOOPS:
		_fade_out(samples)
	return _to_wav(samples, rate, kind in LOOPS)


## A clean note that fades away: a sine with a little of its octave and of its twelfth.
## With wraps, what does not fit goes on from the beginning, as loops need.
static func chime(samples: PackedFloat32Array, at: float, pitch: float, level: float, decay: float,
		rate: int = RATE, wraps: bool = false) -> void:
	var first: int = roundi(at * rate)
	# Until it is a thousandth.
	var count: int = roundi(6.9 / decay * rate)
	if not wraps:
		count = mini(count, samples.size() - first)
	for i: int in count:
		var t: float = float(i) / rate
		var turn: float = TAU * pitch * t
		samples[(first + i) % samples.size()] += (sin(turn) + 0.28 * sin(turn * 2.0) * exp(-t * decay)
				+ 0.12 * sin(turn * 3.0) * exp(-t * decay * 2.0)) * level * exp(-t * decay) * minf(t * 400.0, 1.0)


## A soft tap, as of something that lands on a cushion: round, with nothing high in it.
static func _absorb(samples: PackedFloat32Array) -> void:
	var phase: float = 0.0
	for i: int in samples.size():
		var t: float = float(i) / RATE
		phase += (205.0 + 70.0 * exp(-t * 40.0)) / RATE
		var rise: float = 1.0 - exp(-t * 260.0)
		samples[i] = (sin(TAU * phase) + 0.3 * sin(TAU * phase * 1.5) * exp(-t * 30.0)) * rise * exp(-t * 26.0)


## A punch and a tail that whistles away.
static func _launch(samples: PackedFloat32Array) -> void:
	var low: float = 0.0
	var high: float = 0.0
	var air: float = 0.0
	var rng: RandomNumberGenerator = _random(5)
	for i: int in samples.size():
		var t: float = float(i) / RATE
		low += (52.0 + 340.0 * exp(-t * 32.0)) / RATE
		high += (320.0 + 1500.0 * exp(-t * 9.0)) / RATE
		air += (rng.randf_range(-1.0, 1.0) - air) * (0.12 + 0.6 * exp(-t * 14.0))
		samples[i] = tanh(sin(TAU * low) * 1.9 * exp(-t * 11.0)) \
				+ (fmod(high, 1.0) * 2.0 - 1.0) * 0.16 * exp(-t * 13.0) + air * 0.9 * exp(-t * 9.0)


## Metal against something solid.
static func _impact(samples: PackedFloat32Array) -> void:
	var thump: float = 0.0
	var air: float = 0.0
	var rng: RandomNumberGenerator = _random(9)
	for i: int in samples.size():
		var t: float = float(i) / RATE
		thump += (48.0 + 170.0 * exp(-t * 38.0)) / RATE
		air += (rng.randf_range(-1.0, 1.0) - air) * 0.5
		var ring: float = sin(TAU * 517.0 * t) * exp(-t * 13.0) + 0.6 * sin(TAU * 1183.0 * t) * exp(-t * 19.0) \
				+ 0.4 * sin(TAU * 1907.0 * t) * exp(-t * 27.0)
		samples[i] = (tanh(sin(TAU * thump) * 2.2 * exp(-t * 12.0)) + ring * 0.6
				+ air * 1.6 * exp(-t * 32.0)) * minf(t * 1500.0, 1.0)


## Something thrown at a plate too thick for it: short, dull and with no low end, so that
## it tells at once that it did nothing.
static func _clang(samples: PackedFloat32Array) -> void:
	var air: float = 0.0
	var rng: RandomNumberGenerator = _random(61)
	for i: int in samples.size():
		var t: float = float(i) / RATE
		air += (rng.randf_range(-1.0, 1.0) - air) * 0.3
		var ring: float = sin(TAU * 311.0 * t) * exp(-t * 16.0) + 0.7 * sin(TAU * 438.0 * t) * exp(-t * 21.0) \
				+ 0.35 * sin(TAU * 827.0 * t) * exp(-t * 34.0)
		samples[i] = (tanh(ring * 1.6) + air * 1.2 * exp(-t * 60.0)) * minf(t * 900.0, 1.0)


## A roar that gets darker, over a very low blow.
static func _explosion(samples: PackedFloat32Array, pitch: float, decay: float, key: int) -> void:
	var blow: float = 0.0
	var dark: float = 0.0
	var darker: float = 0.0
	var crackle: float = 0.0
	var rng: RandomNumberGenerator = _random(key)
	for i: int in samples.size():
		var t: float = float(i) / RATE
		var bright: float = 0.05 + 0.6 * exp(-t * decay * 2.2)
		var noise: float = rng.randf_range(-1.0, 1.0)
		dark += (noise - dark) * bright
		darker += (dark - darker) * bright
		if noise > 0.9985:
			crackle = 1.0
		crackle *= 0.985
		blow += (27.0 + pitch * exp(-t * 7.0)) / RATE
		samples[i] = tanh((darker * 8.0 + sin(TAU * blow) * 0.9) * exp(-t * decay) * minf(t * 400.0, 1.0) * 1.6) \
				+ crackle * noise * 0.22 * exp(-t * decay * 0.8)


## On top of the explosion, a voice that dives.
static func _add_dive(samples: PackedFloat32Array) -> void:
	var phase: float = 0.0
	for i: int in samples.size():
		var t: float = float(i) / RATE
		phase += (40.0 + 900.0 * exp(-t * 3.2)) / RATE
		samples[i] += (sin(TAU * phase) + 0.5 * sin(TAU * phase * 1.503)) * 0.4 * exp(-t * 2.1)


## A blow that is felt in the chest: a fall to the very bottom and a crunch. Then its body,
## which is what a phone can play of it: plates that ring and a rumble that rattles.
static func _hurt(samples: PackedFloat32Array) -> void:
	var low: float = 0.0
	var air: float = 0.0
	var rumble_high: float = 0.0
	var rumble: float = 0.0
	var rumble_low: float = 0.0
	var rng: RandomNumberGenerator = _random(17)
	for i: int in samples.size():
		var t: float = float(i) / RATE
		low += (50.0 + 210.0 * exp(-t * 13.0)) / RATE
		var noise: float = rng.randf_range(-1.0, 1.0)
		air += (noise - air) * (0.05 + 0.4 * exp(-t * 22.0))
		# Between some 300 and 900 Hz.
		rumble_high += (noise - rumble_high) * 0.22
		rumble += (rumble_high - rumble) * 0.22
		rumble_low += (rumble - rumble_low) * 0.08
		var plates: float = sin(TAU * 287.0 * t) * exp(-t * 4.5) + 0.8 * sin(TAU * 431.0 * t) * exp(-t * 5.0) \
				+ 0.6 * sin(TAU * 618.0 * t) * exp(-t * 5.5) + 0.35 * sin(TAU * 803.0 * t) * exp(-t * 8.0)
		var rattle: float = 0.65 + 0.35 * sin(TAU * 23.0 * t + 3.0 * exp(-t * 6.0))
		var tail: float = (plates * 0.5 + (rumble - rumble_low) * 3.4 * exp(-t * 4.5)) * rattle
		var body: float = sin(TAU * low) + 0.55 * sin(TAU * low * 2.0) * exp(-t * 3.0)
		samples[i] = (tanh(body * 3.0) * exp(-t * 5.5) + tanh(air * 7.0) * 1.1 * exp(-t * 9.0) + tail) \
				* minf(t * 1200.0, 1.0)


## Two round knocks on wood and glass, the second one higher: it is noticed, it does not hurt.
static func _overload(samples: PackedFloat32Array) -> void:
	for i: int in samples.size():
		var t: float = float(i) / RATE
		for note: Vector2 in [Vector2(0.0, 523.3), Vector2(0.13, 698.5)] as Array[Vector2]:
			var own: float = t - note.x
			if own > 0.0:
				samples[i] += (sin(TAU * note.y * own) + 0.22 * sin(TAU * note.y * 2.0 * own) * exp(-own * 25.0)) \
						* (1.0 - exp(-own * 160.0)) * exp(-own * 15.0)


## The air of a large metal place, and the hum of its wires. The hum fits a whole number
## of times in the loop.
static func _ambient(samples: PackedFloat32Array) -> void:
	_noise_loop(samples, 0.035, 41)
	var length: float = SECONDS[&"ambient"]
	for note: Vector2 in [Vector2(73.4, 0.25), Vector2(110.0, 0.35), Vector2(146.8, 0.3), Vector2(220.0, 0.2),
			Vector2(220.7, 0.16)] as Array[Vector2]:
		var turns: float = roundf(note.x * length)
		for i: int in samples.size():
			var t: float = TAU * i / samples.size()
			samples[i] += (sin(t * turns) + 0.3 * sin(t * turns * 2.0)) * note.y * (0.8 + 0.2 * sin(t + note.x))


## The pull of the glove: a low chord that breathes, with a little warm air. It may last a
## minute, so nothing in it whistles, hisses nor beats fast.
static func _glove(samples: PackedFloat32Array) -> void:
	_noise_loop(samples, 0.06, 43)
	# Turns in the whole loop, and how loud. Two of each, a quarter of a turn a second apart:
	# they swell and fade by themselves.
	const NOTES: Array[Vector2] = [Vector2(440, 0.55), Vector2(660, 0.4), Vector2(661, 0.3), Vector2(880, 0.65),
			Vector2(881, 0.45), Vector2(1320, 0.26), Vector2(1322, 0.16)]
	for i: int in samples.size():
		var t: float = TAU * i / samples.size()
		var breath: float = 0.78 + 0.22 * sin(t)
		var chord: float = 0.0
		for note: Vector2 in NOTES:
			chord += sin(t * note.x) * note.y
		samples[i] = (chord * 0.4 + samples[i] * 0.09) * breath


## Two rotors that do not turn quite the same.
static func _hover(samples: PackedFloat32Array) -> void:
	_noise_loop(samples, 0.3, 47)
	for i: int in samples.size():
		var t: float = TAU * i / samples.size()
		var blades: float = 0.6 + 0.4 * sin(t * 23.0)
		samples[i] = samples[i] * 0.4 * blades + (tanh(sin(t * 174.0) * 2.0) + 0.7 * tanh(sin(t * 181.0) * 2.0)
				+ 0.5 * sin(t * 522.0)) * 0.4 * blades


## The sound of danger, and only of danger: two notes that alternate quickly, a tritone
## apart. EnemySounds makes it go up until the shot comes.
static func _alert(samples: PackedFloat32Array) -> void:
	# Of the loop: each note lasts one sixth.
	const NOTES: int = 6
	for i: int in samples.size():
		var t: float = float(i) / samples.size()
		var place: float = t * NOTES
		var turns: float = 460.0 if int(place) % 2 == 0 else 325.0
		var own: float = place - floorf(place)
		var wave: float = sin(TAU * turns * t) + 0.45 * sin(TAU * turns * 3.0 * t) + 0.25 * sin(TAU * turns * 5.0 * t)
		samples[i] = wave * minf(own * 14.0, 1.0) * minf((1.0 - own) * 7.0, 1.0)


## Scrap that takes the shot: a solid clang, and its bits that fall around.
static func _shield(samples: PackedFloat32Array) -> void:
	var low: float = 0.0
	var bits: float = 0.0
	var rng: RandomNumberGenerator = _random(29)
	for i: int in samples.size():
		var t: float = float(i) / RATE
		low += (70.0 + 210.0 * exp(-t * 28.0)) / RATE
		var ring: float = sin(TAU * 392.0 * t) * exp(-t * 11.0) + 0.75 * sin(TAU * 587.0 * t) * exp(-t * 13.0) \
				+ 0.5 * sin(TAU * 1013.0 * t) * exp(-t * 17.0) + 0.25 * sin(TAU * 1570.0 * t) * exp(-t * 24.0)
		if t > 0.05 and rng.randf() < 0.0022:
			bits = rng.randf_range(0.4, 1.0)
		bits *= 0.992
		samples[i] = (tanh(sin(TAU * low) * 2.6) * exp(-t * 13.0) + tanh(ring * 1.3) * 0.75
				+ bits * sin(TAU * 1240.0 * t) * 0.22 * exp(-t * 4.0)
				+ rng.randf_range(-1.0, 1.0) * 0.4 * exp(-t * 70.0)) * minf(t * 1500.0, 1.0)


## Small, but it kicks: it falls from a spit to a thump.
static func _drone_shot(samples: PackedFloat32Array) -> void:
	var phase: float = 0.0
	var air: float = 0.0
	var rng: RandomNumberGenerator = _random(31)
	for i: int in samples.size():
		var t: float = float(i) / RATE
		phase += (78.0 + 620.0 * exp(-t * 24.0)) / RATE
		air += (rng.randf_range(-1.0, 1.0) - air) * (0.08 + 0.4 * exp(-t * 30.0))
		samples[i] = (tanh(sin(TAU * phase) * 2.0 + sin(TAU * phase * 2.0)) * exp(-t * 9.0)
				+ 0.6 * sin(TAU * phase * 2.51) * exp(-t * 13.0)
				+ air * 1.5 * exp(-t * 18.0)) * minf(t * 1200.0, 1.0)


## A heavy gun: the punch, the air that it pushes and the tail of a large room.
static func _cannon(samples: PackedFloat32Array) -> void:
	var low: float = 0.0
	var air: float = 0.0
	var rng: RandomNumberGenerator = _random(67)
	for i: int in samples.size():
		var t: float = float(i) / RATE
		low += (56.0 + 300.0 * exp(-t * 20.0)) / RATE
		air += (rng.randf_range(-1.0, 1.0) - air) * (0.05 + 0.5 * exp(-t * 20.0))
		var body: float = sin(TAU * low) + 0.6 * sin(TAU * low * 2.0)
		samples[i] = (tanh(body * 3.0) * exp(-t * 7.0) + tanh(air * 5.0) * exp(-t * 8.0)
				+ 0.6 * sin(TAU * 247.0 * t) * exp(-t * 10.0)) * minf(t * 1500.0, 1.0)


## A shot that ends against the scenery: dull, with some grit that falls.
static func _thud(samples: PackedFloat32Array) -> void:
	var low: float = 0.0
	var air: float = 0.0
	var rng: RandomNumberGenerator = _random(71)
	for i: int in samples.size():
		var t: float = float(i) / RATE
		low += (62.0 + 190.0 * exp(-t * 24.0)) / RATE
		air += (rng.randf_range(-1.0, 1.0) - air) * (0.1 + 0.3 * exp(-t * 28.0))
		var grit: float = rng.randf_range(-1.0, 1.0) if rng.randf() < 0.02 else 0.0
		samples[i] = (tanh(sin(TAU * low) * 2.4 + sin(TAU * low * 2.0) * 1.2) * exp(-t * 10.0) + air * 2.2 * exp(-t * 11.0)
				+ grit * 0.5 * exp(-t * 7.0)) * minf(t * 1200.0, 1.0)


## Plate that gives under a blow: it creaks in jumps, over a dry knock.
static func _crunch(samples: PackedFloat32Array) -> void:
	_add_tearing(samples, 83, 0.0, 95.0, 9.0, 1.0)
	var low: float = 0.0
	for i: int in samples.size():
		var t: float = float(i) / RATE
		low += (70.0 + 220.0 * exp(-t * 40.0)) / RATE
		samples[i] = tanh(samples[i] * 1.3 + sin(TAU * low) * 1.7 * exp(-t * 17.0)) * minf(t * 2500.0, 1.0)


## A machine that comes apart: a dry crack, the blow, and then its plates tearing for a while.
static func _wreck(samples: PackedFloat32Array) -> void:
	_add_tearing(samples, 89, 0.03, 60.0, 2.6, 0.75)
	var low: float = 0.0
	var air: float = 0.0
	var crack: float = 0.0
	var rng: RandomNumberGenerator = _random(97)
	for i: int in samples.size():
		var t: float = float(i) / RATE
		var noise: float = rng.randf_range(-1.0, 1.0)
		low += (41.0 + 250.0 * exp(-t * 19.0)) / RATE
		air += (noise - air) * (0.04 + 0.5 * exp(-t * 16.0))
		crack += (noise - crack) * 0.24
		var body: float = sin(TAU * low) + 0.5 * sin(TAU * low * 2.0) * exp(-t * 4.0)
		var frame: float = sin(TAU * 139.0 * t) * exp(-t * 6.0) + 0.6 * sin(TAU * 211.0 * t) * exp(-t * 8.0) \
				+ 0.4 * sin(TAU * 373.0 * t) * exp(-t * 11.0)
		samples[i] = tanh(crack * 4.6 * exp(-t * 48.0) + tanh(body * 3.2) * 1.05 * exp(-t * 6.5) + air * 2.6 * exp(-t * 9.0)
				+ frame * 0.4 + samples[i] * 0.85)


## A small hard piece on a metal floor, that touches it twice more.
static func _clink(samples: PackedFloat32Array) -> void:
	for i: int in samples.size():
		var t: float = float(i) / RATE
		for touch: Vector2 in [Vector2(0.0, 1.0), Vector2(0.105, 0.45), Vector2(0.17, 0.2)] as Array[Vector2]:
			var own: float = t - touch.x
			if own > 0.0:
				samples[i] += (sin(TAU * 1370.0 * own) * exp(-own * 26.0) + 0.7 * sin(TAU * 2210.0 * own) * exp(-own * 34.0)
						+ 0.5 * sin(TAU * 3490.0 * own) * exp(-own * 48.0) + 0.6 * sin(TAU * 610.0 * own) * exp(-own * 60.0)) \
						* touch.y * minf(own * 3000.0, 1.0)


## Metal that tears does it in jumps: each one is a knock on a plate of its own. rate: how
## many a second at first; decay: how fast they get rarer and quieter.
static func _add_tearing(samples: PackedFloat32Array, key: int, from: float, rate: float, decay: float, level: float) -> void:
	var rng: RandomNumberGenerator = _random(key)
	var at: float = from
	while at < float(samples.size()) / RATE - 0.02:
		var left: float = exp(-(at - from) * decay * 0.5)
		var pitch: float = rng.randf_range(260.0, 1150.0)
		var loud: float = rng.randf_range(0.35, 1.0) * level * left
		var fade: float = rng.randf_range(35.0, 90.0)
		var first: int = roundi(at * RATE)
		for i: int in mini(roundi(5.0 / fade * RATE), samples.size() - first):
			var t: float = float(i) / RATE
			samples[first + i] += (sin(TAU * pitch * t) + 0.7 * sin(TAU * pitch * 1.47 * t) + 0.5 * sin(TAU * pitch * 2.63 * t)
					+ rng.randf_range(-0.8, 0.8) * exp(-t * 120.0)) * loud * exp(-t * fade) * minf(t * 4000.0, 1.0)
		at += rng.randf_range(0.4, 1.6) / (rate * left)


## A shot that goes by: air that comes, and leaves lower than it came.
static func _whizz(samples: PackedFloat32Array) -> void:
	var phase: float = 0.0
	var air: float = 0.0
	var rng: RandomNumberGenerator = _random(73)
	for i: int in samples.size():
		var t: float = float(i) / RATE
		var pitch: float = lerpf(820.0, 300.0, smoothstep(0.08, 0.26, t))
		phase += pitch / RATE
		air += (rng.randf_range(-1.0, 1.0) - air) * 0.12
		var near: float = exp(-pow((t - 0.15) / 0.075, 2.0))
		samples[i] = (air * 2.4 * (0.6 + 0.4 * sin(TAU * phase)) + 0.35 * sin(TAU * phase)
				+ 0.3 * sin(TAU * phase * 0.5)) * near


## Tons of metal on a metal floor.
static func _heavy_step(samples: PackedFloat32Array) -> void:
	var low: float = 0.0
	var air: float = 0.0
	var rng: RandomNumberGenerator = _random(37)
	for i: int in samples.size():
		var t: float = float(i) / RATE
		low += (38.0 + 130.0 * exp(-t * 18.0)) / RATE
		air += (rng.randf_range(-1.0, 1.0) - air) * (0.06 + 0.4 * exp(-t * 25.0))
		var ring: float = sin(TAU * 187.0 * t) * exp(-t * 7.0) + 0.5 * sin(TAU * 293.0 * t) * exp(-t * 9.0) \
				+ 0.3 * sin(TAU * 641.0 * t) * exp(-t * 16.0)
		samples[i] = (tanh(sin(TAU * low) * 3.0) * exp(-t * 6.0) + ring * 0.35 + air * 1.4 * exp(-t * 9.0)) * minf(t * 600.0, 1.0)


## A machine that complains: a very low voice that rises and breaks.
static func _roar(samples: PackedFloat32Array) -> void:
	var phase: float = 0.0
	var air: float = 0.0
	var rng: RandomNumberGenerator = _random(53)
	for i: int in samples.size():
		var t: float = float(i) / samples.size()
		phase += (58.0 + 46.0 * sin(PI * minf(t * 1.6, 1.0)) + 5.0 * sin(TAU * 27.0 * t)) / RATE
		air += (rng.randf_range(-1.0, 1.0) - air) * 0.18
		var throat: float = sin(TAU * phase + 2.4 * sin(TAU * phase * 1.5)) + 0.6 * sin(TAU * phase * 3.02 + sin(TAU * phase))
		samples[i] = tanh((throat + air * 1.6) * 1.6) * minf(t * 9.0, 1.0) * pow(1.0 - t, 1.3)


## Plates that slide and lock.
static func _servo(samples: PackedFloat32Array) -> void:
	var phase: float = 0.0
	var rng: RandomNumberGenerator = _random(59)
	for i: int in samples.size():
		var t: float = float(i) / RATE
		phase += (190.0 + 330.0 * smoothstep(0.0, 0.5, t)) / RATE
		var motor: float = tanh(sin(TAU * phase) * 1.6) * 0.35 + 0.2 * sin(TAU * phase * 4.03)
		var after: float = t - 0.52
		samples[i] = (motor + rng.randf_range(-0.12, 0.12)) * minf(t * 30.0, 1.0) * (1.0 - smoothstep(0.48, 0.54, t))
		if after > 0.0:
			samples[i] += (sin(TAU * 233.0 * after) + 0.6 * sin(TAU * 571.0 * after) + rng.randf_range(-0.6, 0.6)) * exp(-after * 22.0)


## The alarm of the station: old, slow and tired. Nothing like the one of danger.
static func _klaxon(samples: PackedFloat32Array) -> void:
	for i: int in samples.size():
		var t: float = float(i) / RATE
		var pitch: float = 311.0 if t < 0.7 else 247.0
		var own: float = t if t < 0.7 else t - 0.7
		var wave: float = sin(TAU * pitch * t) + 0.4 * sin(TAU * pitch * 2.0 * t) + 0.25 * sin(TAU * pitch * 3.0 * t)
		samples[i] = wave * minf(own * 25.0, 1.0) * minf((0.7 - own) * 12.0, 1.0) if own < 0.7 else 0.0


## Something huge that stops, or that lets go.
static func _sweep(samples: PackedFloat32Array, from: float, to: float) -> void:
	var phase: float = 0.0
	var air: float = 0.0
	var rng: RandomNumberGenerator = _random(61)
	for i: int in samples.size():
		var t: float = float(i) / samples.size()
		var pitch: float = from * pow(to / from, t)
		phase += pitch / RATE
		air += (rng.randf_range(-1.0, 1.0) - air) * clampf(pitch / 1500.0, 0.02, 0.6)
		var loudness: float = pow(1.0 - t, 0.7) if to < from else pow(t, 1.4) * (1.0 - smoothstep(0.8, 1.0, t))
		samples[i] = (sin(TAU * phase) + 0.5 * sin(TAU * phase * 1.498) + 0.3 * sin(TAU * phase * 2.01) + air * 1.5) \
				* loudness * minf(t * 20.0, 1.0)


## Noise without a seam: its end blends with what would come before its beginning.
static func _noise_loop(samples: PackedFloat32Array, brightness: float, key: int) -> void:
	var rng: RandomNumberGenerator = _random(key)
	var blend: int = samples.size() / 5
	var before: PackedFloat32Array = []
	before.resize(blend)
	var value: float = 0.0
	for i: int in blend + samples.size():
		value += (rng.randf_range(-1.0, 1.0) - value) * brightness
		if i < blend:
			before[i] = value
		else:
			samples[i - blend] = value
	var first: int = samples.size() - blend
	var gain: float = 0.9 / sqrt(brightness)
	for i: int in blend:
		var turn: float = PI / 2.0 * i / blend
		samples[first + i] = samples[first + i] * cos(turn) + before[i] * sin(turn)
	for i: int in samples.size():
		samples[i] *= gain


static func _fade_out(samples: PackedFloat32Array) -> void:
	var length: int = roundi(samples.size() * 0.12)
	for i: int in length:
		samples[samples.size() - 1 - i] *= float(i) / length


static func _to_wav(samples: PackedFloat32Array, rate: int, loops: bool) -> AudioStreamWAV:
	var peak: float = 0.0001
	for sample: float in samples:
		peak = maxf(peak, absf(sample))
	var bytes: PackedByteArray = []
	bytes.resize(samples.size() * 2)
	for i: int in samples.size():
		bytes.encode_s16(i * 2, roundi(samples[i] / peak * PEAK * 32767.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = bytes
	if loops:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav


static func _random(key: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = key
	return rng
