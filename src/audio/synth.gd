class_name Synth
extends RefCounted
## Makes every sound of the game from formulas. It takes a while, so AudioDirector
## calls it from another thread: nothing here touches shared state.
## The speaker of a phone plays almost nothing below 200 Hz, so even the deepest
## sounds carry something above that.

const RATE: int = 22050
const PEAK: float = 0.88
const LOOP: StringName = &"ambient"
const SECONDS: Dictionary[StringName, float] = {
	&"absorb": 0.3,
	&"launch": 0.45,
	&"impact": 0.55,
	&"explosion": 1.5,
	&"hurt": 0.45,
	&"burst": 2.2,
	&"overload": 0.34,
	&"ambient": 2.8,
}


static func render(kind: StringName) -> AudioStreamWAV:
	var count: int = roundi(SECONDS[kind] * RATE)
	var samples: PackedFloat32Array = []
	samples.resize(count)
	match kind:
		&"absorb":
			_absorb(samples)
		&"launch":
			_launch(samples)
		&"impact":
			_impact(samples)
		&"explosion":
			_explosion(samples, 78.0, 3.4, 11)
		&"hurt":
			_hurt(samples)
		&"burst":
			_explosion(samples, 105.0, 2.0, 23)
			_add_dive(samples)
		&"overload":
			_overload(samples)
		&"ambient":
			_ambient(samples)
	if kind != LOOP:
		_fade_out(samples)
	return _to_wav(samples, kind == LOOP)


## A drop that goes up: something small gets sucked in.
static func _absorb(samples: PackedFloat32Array) -> void:
	var phase: float = 0.0
	var air: float = 0.0
	var rng: RandomNumberGenerator = _random(3)
	for i: int in samples.size():
		var t: float = float(i) / samples.size()
		phase += (170.0 + 620.0 * t * t) / RATE
		air += (rng.randf_range(-1.0, 1.0) - air) * (0.05 + 0.35 * t)
		var body: float = sin(TAU * phase) + 0.35 * sin(TAU * phase * 2.01)
		samples[i] = (body * 0.7 + air * 1.1) * minf(t * 14.0, 1.0) * (1.0 - t) * (1.0 - t)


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


## Short, harsh and going down.
static func _hurt(samples: PackedFloat32Array) -> void:
	var phase: float = 0.0
	var held: float = 0.0
	var rng: RandomNumberGenerator = _random(17)
	for i: int in samples.size():
		var t: float = float(i) / RATE
		phase += (70.0 + 210.0 * exp(-t * 9.0)) / RATE
		if i % 9 == 0:
			held = rng.randf_range(-1.0, 1.0)
		samples[i] = tanh((sin(TAU * phase) + 0.6 * sin(TAU * phase * 1.414)) * 3.0) * 0.7 * exp(-t * 8.0) \
				+ held * 0.5 * exp(-t * 16.0)


## Two quick beeps, the second one higher.
static func _overload(samples: PackedFloat32Array) -> void:
	for i: int in samples.size():
		var t: float = float(i) / RATE
		var second: bool = t >= 0.12
		var pitch: float = 988.0 if second else 740.0
		var own: float = t - 0.12 if second else t
		var wave: float = sin(TAU * pitch * t) + 0.3 * sin(TAU * pitch * 3.0 * t) + 0.12 * sin(TAU * pitch * 5.0 * t)
		samples[i] = wave * minf(own * 300.0, 1.0) * exp(-own * 15.0)


## A deep chord that breathes. Every frequency fits a whole number of times in the
## loop, so the seam cannot be heard.
static func _ambient(samples: PackedFloat32Array) -> void:
	var notes: Array[float] = [55.0, 110.0, 110.7, 164.8, 165.5, 246.9, 329.6, 392.0]
	var levels: Array[float] = [0.7, 0.7, 0.6, 0.45, 0.4, 0.3, 0.22, 0.14]
	for note: int in notes.size():
		var turns: float = roundf(notes[note] * SECONDS[LOOP])
		var breaths: float = 1.0 + note % 3
		var shift: float = note * 1.3
		for i: int in samples.size():
			var t: float = TAU * i / samples.size()
			samples[i] += (sin(t * turns) + 0.3 * sin(t * turns * 2.0) + 0.16 * sin(t * turns * 3.0)) \
					* levels[note] * (0.65 + 0.35 * sin(t * breaths + shift))


static func _fade_out(samples: PackedFloat32Array) -> void:
	var length: int = roundi(samples.size() * 0.12)
	for i: int in length:
		samples[samples.size() - 1 - i] *= float(i) / length


static func _to_wav(samples: PackedFloat32Array, loops: bool) -> AudioStreamWAV:
	var peak: float = 0.0001
	for sample: float in samples:
		peak = maxf(peak, absf(sample))
	var bytes: PackedByteArray = []
	bytes.resize(samples.size() * 2)
	for i: int in samples.size():
		bytes.encode_s16(i * 2, roundi(samples[i] / peak * PEAK * 32767.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	if loops:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav


static func _random(key: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = key
	return rng
