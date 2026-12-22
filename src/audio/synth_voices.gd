class_name SynthVoices
extends RefCounted
## One syllable of each character, without words. Speech repeats it with the text, each
## time at another pitch.


static func fill(kind: StringName, samples: PackedFloat32Array) -> void:
	match kind:
		&"voice_eco":
			_eco(samples)
		&"voice_ibarra":
			_ibarra(samples)
		&"voice_sentinel":
			_sentinel(samples)
		&"voice_guardian":
			_guardian(samples)
		&"voice_vega":
			_tick(samples, 740.0)
		&"voice_vega_4":
			_tick(samples, 1108.7)
		&"voice_log":
			_tick(samples, 1760.0)


## Deep, round and with no edges, as someone close; and then, far away, its own echo. The
## high harmonics are what the speaker of a phone can give of it.
static func _eco(samples: PackedFloat32Array) -> void:
	const PITCH: float = 131.0
	var rate: float = Synth.RATE
	var delay: int = roundi(0.15 * rate)
	for i: int in samples.size():
		var t: float = float(i) / rate
		var body: float = pow(sin(PI * minf(t / 0.17, 1.0)), 1.5)
		var turn: float = TAU * PITCH * t
		samples[i] = (sin(turn) + 0.6 * sin(turn * 2.0) + 0.5 * sin(turn * 3.0) + 0.24 * sin(turn * 4.0)
				+ 0.1 * sin(turn * 5.0)) * body
	for i: int in range(delay, samples.size()):
		samples[i] += samples[i - delay] * 0.24


## A person: the buzz of a throat through a mouth, short and with no room around it.
static func _ibarra(samples: PackedFloat32Array) -> void:
	const PITCH: float = 205.0
	var mouth: Array[Vector3] = [Vector3(620.0, 90.0, 1.0), Vector3(1250.0, 120.0, 0.5), Vector3(2600.0, 180.0, 0.2)]
	for i: int in samples.size():
		var t: float = float(i) / Synth.RATE
		var value: float = 0.0
		for harmonic: int in range(1, 16):
			var pitch: float = PITCH * harmonic
			var level: float = 0.06
			for shape: Vector3 in mouth:
				level += shape.z / (1.0 + pow((pitch - shape.x) / shape.y, 2.0))
			value += sin(TAU * pitch * t * (1.0 - 0.35 * t)) * level / sqrt(harmonic)
		samples[i] = value * minf(t * 160.0, 1.0) * exp(-t * 26.0)


## A loudspeaker with good manners: square, but filed down.
static func _sentinel(samples: PackedFloat32Array) -> void:
	for i: int in samples.size():
		var t: float = float(i) / Synth.RATE
		var turn: float = TAU * 294.0 * t
		var square: float = sin(turn) + sin(turn * 3.0) / 3.0 + sin(turn * 5.0) / 6.0 + sin(turn * 7.0) / 12.0
		samples[i] = square * (0.75 + 0.25 * sin(TAU * 58.0 * t)) * minf(t * 200.0, 1.0) * minf((0.11 - t) * 40.0, 1.0)


static func _guardian(samples: PackedFloat32Array) -> void:
	var phase: float = 0.0
	for i: int in samples.size():
		var t: float = float(i) / Synth.RATE
		phase += (62.0 - 40.0 * t) / Synth.RATE
		var throat: float = sin(TAU * phase) + 0.8 * sin(TAU * phase * 2.0) + 0.7 * sin(TAU * phase * 3.0) \
				+ 0.5 * sin(TAU * phase * 5.0) + 0.3 * sin(TAU * phase * 7.0)
		samples[i] = tanh(throat * 1.8) * minf(t * 90.0, 1.0) * exp(-t * 11.0)


## Almost nothing.
static func _tick(samples: PackedFloat32Array, pitch: float) -> void:
	Synth.chime(samples, 0.0, pitch, 1.0, 110.0)
