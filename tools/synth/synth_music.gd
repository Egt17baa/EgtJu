class_name SynthMusic
extends RefCounted
## What the two pieces of music do not have: pads for when they are silent, a pulse to
## push them on, and the few notes that say «buenos días».

## Of level_music and menu_intro_music: the pulses go along with them.
const LEVEL_BAR: float = 3.11835
const MENU_BAR: float = 4.00157
## G, C, D: a greeting that stays in the air. With the last C, it has been answered.
const MOTIF: Array[Vector2] = [Vector2(0.0, 392.0), Vector2(0.42, 523.25), Vector2(0.84, 587.33)]
const MOTIF_HOME: Array[Vector2] = [Vector2(0.0, 392.0), Vector2(0.42, 523.25), Vector2(0.84, 587.33),
		Vector2(1.55, 523.25), Vector2(1.55, 329.63), Vector2(1.55, 261.63)]


static func fill(kind: StringName, samples: PackedFloat32Array, rate: int) -> void:
	match kind:
		&"pad_home":
			# D, A, F: cold and alone.
			_pad(samples, rate, [Vector2(73.4, 0.5), Vector2(146.8, 0.8), Vector2(147.1, 0.6), Vector2(220.0, 0.6),
					Vector2(220.4, 0.4), Vector2(349.2, 0.3), Vector2(440.0, 0.16)], 0.45)
		&"pad_echo":
			# G, D, C, with no third: neither sad nor happy. It comes in waves, each one an
			# echo of the last.
			_pad(samples, rate, [Vector2(98.0, 0.8), Vector2(98.3, 0.6), Vector2(146.8, 0.5), Vector2(196.0, 0.6),
					Vector2(196.4, 0.5), Vector2(261.6, 0.35), Vector2(293.7, 0.3), Vector2(392.0, 0.15)], 0.3)
			_add_echoes(samples)
		&"bells":
			for note: Vector3 in [Vector3(0.6, 587.3, 1.0), Vector3(1.4, 440.0, 0.6), Vector3(5.1, 698.5, 0.8),
					Vector3(5.9, 659.3, 0.6), Vector3(9.8, 440.0, 0.8), Vector3(10.5, 587.3, 0.5),
					Vector3(12.9, 880.0, 0.35)] as Array[Vector3]:
				Synth.chime(samples, note.x, note.y, note.z, 1.6, rate, true)
				# From the other end of the station.
				Synth.chime(samples, note.x + 0.45, note.y, note.z * 0.3, 1.8, rate, true)
		&"pulse_level":
			_pulse(samples, 4, 73.4)
		&"pulse_menu":
			_pulse(samples, 8, 65.4)
		&"march":
			_march(samples)
		&"rush":
			_rush(samples)
		&"heart":
			_heart(samples)
		&"glass":
			# D minor, slowly, with nothing to hold it: each note comes a little before or after its beat.
			for note: Vector3 in [Vector3(0.0, 587.3, 0.8), Vector3(0.79, 880.0, 0.5), Vector3(1.60, 698.5, 0.65), Vector3(2.71, 1174.7, 0.3),
					Vector3(3.14, 659.3, 0.75), Vector3(3.93, 880.0, 0.5), Vector3(4.70, 523.3, 0.65), Vector3(5.83, 1046.5, 0.28)] as Array[Vector3]:
				Synth.chime(samples, note.x, note.y, note.z, 1.9, rate, true)
				Synth.chime(samples, note.x + 0.39, note.y, note.z * 0.35, 2.2, rate, true)
		&"core":
			_core(samples)
		&"motif":
			_play(samples, rate, MOTIF, 2.2)
		&"motif_home":
			_play(samples, rate, MOTIF_HOME, 1.7)
		&"goal":
			Synth.chime(samples, 0.0, 587.3, 0.8, 9.0, rate)
			Synth.chime(samples, 0.11, 880.0, 1.0, 8.0, rate)
		&"upgrade":
			for i: int in 5:
				Synth.chime(samples, i * 0.09, [293.7, 440.0, 587.3, 740.0, 1174.7][i], 0.6 + 0.1 * i, 3.6, rate)
		&"cleared":
			for note: float in [146.8, 220.0, 293.7, 370.0, 440.0] as Array[float]:
				Synth.chime(samples, (note - 146.8) * 0.0006, note, 0.6, 2.2, rate)
		&"choice":
			for note: Vector2 in [Vector2(98.0, 1.0), Vector2(196.0, 0.8), Vector2(233.1, 0.35), Vector2(392.0, 0.5),
					Vector2(541.0, 0.3)] as Array[Vector2]:
				Synth.chime(samples, 0.0, note.x, note.y, 1.3 + note.x * 0.002, rate)
		&"title":
			_title(samples)


## Notes that breathe, each at its own pace. Everything fits a whole number of times in the
## loop, so the seam cannot be heard. notes: pitch and level.
static func _pad(samples: PackedFloat32Array, rate: int, notes: Array[Vector2], depth: float) -> void:
	var count: int = samples.size()
	var length: float = float(count) / rate
	for n: int in notes.size():
		var step: float = TAU * roundf(notes[n].x * length) / count
		var breath: float = TAU * (1.0 + n % 3) / count
		for i: int in count:
			var turn: float = step * i
			samples[i] += (sin(turn) + 0.32 * sin(turn * 2.0) + 0.14 * sin(turn * 3.0)) * notes[n].y \
					* (1.0 - depth + depth * sin(breath * i + n * 1.9))


## Three times in the loop it swells, and each time it dies down in steps.
static func _add_echoes(samples: PackedFloat32Array) -> void:
	for i: int in samples.size():
		var t: float = fposmod(3.0 * i / samples.size(), 1.0)
		var wave: float = 0.0
		for echo: int in 3:
			var own: float = (t - echo * 0.24) / 0.3
			if own > 0.0 and own < 1.0:
				wave = maxf(wave, sin(PI * own) * pow(0.55, echo))
		samples[i] *= 0.4 + 0.6 * wave


## A bass that runs in sixteenths, with a soft blow on each beat.
static func _pulse(samples: PackedFloat32Array, beats: int, pitch: float) -> void:
	var count: int = samples.size()
	var steps: int = beats * 4
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 71
	for step: int in steps:
		var first: int = count * step / steps
		var is_beat: bool = step % 4 == 0
		var note: float = pitch * (1.5 if step % 8 == 6 else 2.0 if step % 4 == 2 else 1.0)
		var level: float = 1.0 if is_beat else 0.55 if step % 2 == 0 else 0.35
		var kick: float = 0.0
		for i: int in roundi(0.3 * Synth.RATE):
			var t: float = float(i) / Synth.RATE
			var turn: float = TAU * note * t
			var value: float = (sin(turn) + 0.6 * sin(turn * 2.0) + 0.45 * sin(turn * 3.0) + 0.35 * sin(turn * 5.0) + 0.2 * sin(turn * 7.0)) \
					* level * exp(-t * 19.0)
			if is_beat:
				kick += (46.0 + 150.0 * exp(-t * 30.0)) / Synth.RATE
				value += tanh(sin(TAU * kick) * 2.0) * exp(-t * 14.0) * 1.1
			if step % 2 == 1:
				value += rng.randf_range(-0.18, 0.18) * exp(-t * 70.0)
			samples[(first + i) % count] += value * minf(t * 300.0, 1.0)


## What comes with the miniboss: tons that walk, one step on each beat and a drag before the first one.
static func _march(samples: PackedFloat32Array) -> void:
	var count: int = samples.size()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 73
	for blow: Vector3 in [Vector3(0.0, 1.0, 1.0), Vector3(4.0, 0.62, 1.0), Vector3(8.0, 0.85, 1.0), Vector3(11.0, 0.35, 1.5), Vector3(12.0, 0.62, 1.0),
			Vector3(14.0, 0.42, 1.5), Vector3(15.0, 0.5, 1.5)] as Array[Vector3]:
		var first: int = roundi(count * blow.x / 16.0)
		var kick: float = 0.0
		var air: float = 0.0
		for i: int in roundi(0.9 * Synth.RATE):
			var t: float = float(i) / Synth.RATE
			kick += (49.0 * blow.z + 120.0 * exp(-t * 26.0)) / Synth.RATE
			air += (rng.randf_range(-1.0, 1.0) - air) * 0.18
			# The skin of the drum, which is what a phone can play, and a plate far behind.
			var skin: float = sin(TAU * 196.0 * blow.z * t) * exp(-t * 15.0) * 0.5 + sin(TAU * 311.1 * t) * exp(-t * 9.0) * 0.16
			samples[(first + i) % count] += (tanh(sin(TAU * kick) * 2.2) * exp(-t * 7.5) + skin + air * 1.3 * exp(-t * 26.0)) \
					* blow.y * minf(t * 500.0, 1.0)
	# A low note that swells into the next bar: C, with its fifth.
	for i: int in count:
		var part: float = float(i) / count
		var swell: float = pow(sin(PI * part), 2.0) * (0.4 + 0.6 * part)
		for note: Vector2 in [Vector2(65.4, 0.5), Vector2(98.0, 0.34), Vector2(196.0, 0.3), Vector2(261.6, 0.16)] as Array[Vector2]:
			samples[i] += sin(TAU * roundf(note.x * count / Synth.RATE) * part) * note.y * swell * 0.7


## A swarm: small wings of metal in sixteenths, never twice as loud, over a bass that runs.
static func _rush(samples: PackedFloat32Array) -> void:
	const LOUD: Array[float] = [0.8, 0.3, 0.5, 0.35, 0.7, 0.3, 0.6, 0.45]
	var count: int = samples.size()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 79
	for step: int in 16:
		var first: int = roundi(count * step / 16.0)
		var note: float = 146.8 * [1.0, 1.0, 1.1892, 1.0, 1.4983, 1.0, 1.1892, 1.3348][step % 8]
		var air: float = 0.0
		for i: int in roundi(0.2 * Synth.RATE):
			var t: float = float(i) / Synth.RATE
			var noise: float = rng.randf_range(-1.0, 1.0)
			air += (noise - air) * 0.45
			samples[(first + i) % count] += ((noise - air) * 0.36 * exp(-t * 60.0)
					+ (sin(TAU * note * t) + 0.5 * sin(TAU * note * 2.0 * t) + 0.3 * sin(TAU * note * 3.0 * t)) * exp(-t * 24.0)) \
					* LOUD[step % 8] * minf(t * 600.0, 1.0)


## In the dark one hears oneself: two beats of a heart in each half of the bar.
static func _heart(samples: PackedFloat32Array) -> void:
	var count: int = samples.size()
	for beat: Vector2 in [Vector2(0.0, 1.0), Vector2(1.5, 0.6), Vector2(8.0, 0.9), Vector2(9.5, 0.55)] as Array[Vector2]:
		var first: int = roundi(count * beat.x / 16.0)
		var phase: float = 0.0
		for i: int in roundi(0.6 * Synth.RATE):
			var t: float = float(i) / Synth.RATE
			phase += (58.0 + 70.0 * exp(-t * 28.0)) / Synth.RATE
			samples[(first + i) % count] += (tanh(sin(TAU * phase) * 1.8) * exp(-t * 11.0) + 0.4 * sin(TAU * phase * 3.0) * exp(-t * 16.0)) \
					* beat.y * minf(t * 250.0, 1.0)


## The heart of the fragment: two beats and a long rest, over a voice that never stops.
static func _core(samples: PackedFloat32Array) -> void:
	var count: int = samples.size()
	for i: int in count:
		var t: float = 4.0 * i / count
		var beat: float = 0.0
		for at: float in [0.3, 0.72, 2.3, 2.72] as Array[float]:
			var own: float = t - at
			if own > 0.0:
				beat += minf(own * 14.0, 1.0) * exp(-own * 5.0) * (1.0 if at in [0.3, 2.3] else 0.6)
		var turn: float = TAU * t
		samples[i] = (sin(turn * 49.0) + 0.8 * sin(turn * 98.0) + 0.5 * sin(turn * 147.0) + 0.4 * sin(turn * 196.0)
				+ 0.35 * sin(turn * 343.0) + 0.2 * sin(turn * 490.0)) \
				* (0.16 + beat) + (sin(turn * 293.75) + sin(turn * 294.25)) * 0.07 * (1.0 + sin(turn * 0.5))


static func _play(samples: PackedFloat32Array, rate: int, notes: Array[Vector2], decay: float) -> void:
	for note: Vector2 in notes:
		Synth.chime(samples, note.x, note.y, 0.8, decay, rate)
		for echo: int in range(1, 4):
			Synth.chime(samples, note.x + echo * 0.36, note.y, 0.8 * pow(0.34, echo), decay, rate)


static func _title(samples: PackedFloat32Array) -> void:
	var low: float = 0.0
	for i: int in samples.size():
		var t: float = float(i) / Synth.RATE
		low += (41.0 + 60.0 * exp(-t * 9.0)) / Synth.RATE
		samples[i] = tanh(sin(TAU * low) * 2.4) * exp(-t * 2.6) * minf(t * 200.0, 1.0)
	for note: Vector2 in [Vector2(146.8, 0.45), Vector2(220.0, 0.35), Vector2(293.7, 0.25), Vector2(587.3, 0.1)] as Array[Vector2]:
		Synth.chime(samples, 0.0, note.x, note.y, 1.7)
