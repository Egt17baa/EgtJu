class_name SynthCharge
extends RefCounted
## What the vortex sounds like while it takes and holds scrap, in three characters: air that gathers, soft
## glass and a deep purr. Of each one: a bed for as long as it holds something, a swell for what comes in and
## the warning of the overload. It is heard more than anything else in the game, so nothing in it has an edge,
## all of it is warm and its notes, D, F, G and C, are at home in all of the music.

const RATE: float = Synth.RATE
const KINDS: Array[StringName] = [&"bed_air", &"swell_air", &"warn_air", &"bed_glass", &"swell_glass", &"warn_glass",
		&"bed_magnet", &"swell_magnet", &"warn_magnet"]


static func fill(kind: StringName, samples: PackedFloat32Array) -> void:
	match kind:
		&"bed_air":
			_breath(samples, 601, 130.0, 430.0, 3.0)
		&"swell_air":
			_breath(samples, 607, 210.0, 720.0, 7.0)
		&"warn_air":
			# In, and out: the breath of something that is too full.
			var air: PackedFloat32Array = SynthStory._band(samples.size(), 613, 170.0, 520.0)
			_swells(samples, [Vector4(0.0, 0.17, 146.8, 0.42), Vector4(0.17, 0.2, 174.6, 0.42)], 0.25)
			for i: int in samples.size():
				var t: float = i / RATE
				samples[i] += air[i] * 1.9 * (_bump(t, 0.0, 0.17) * 0.75 + _bump(t, 0.17, 0.2))
		&"bed_glass":
			_choir(samples, [Vector3(146.8, 0.5, 1.0), Vector3(220.0, 0.32, 2.0), Vector3(293.7, 0.5, 3.0), Vector3(392.0, 0.3, 2.0)], 617)
		&"swell_glass":
			_glasses(samples)
		&"warn_glass":
			# From G to D: it falls, as whoever asks one to let go.
			_swells(samples, [Vector4(0.0, 0.2, 392.0, 0.75), Vector4(0.15, 0.27, 293.7, 1.0)], 0.12)
		&"bed_magnet":
			_purr(samples, 146.8, 6.0, 619)
		&"swell_magnet":
			_purr(samples, 220.0, 9.0, 631)
		&"warn_magnet":
			_swells(samples, [Vector4(0.0, 0.17, 174.6, 0.9), Vector4(0.15, 0.24, 146.8, 1.0)], 0.6)


## From nothing to nothing, without a corner.
static func _bump(t: float, from: float, length: float) -> float:
	var part: float = (t - from) / length
	return pow(sin(PI * pow(part, 0.75)), 2.0) if part > 0.0 and part < 1.0 else 0.0


## Round notes: from when, for how long, how high and how loud. rich: how much of what is over each one.
static func _swells(samples: PackedFloat32Array, notes: Array[Vector4], rich: float) -> void:
	for note: Vector4 in notes:
		for i: int in samples.size():
			var t: float = i / RATE
			var turn: float = TAU * note.z * (t - note.x)
			samples[i] += (sin(turn) + rich * sin(turn * 2.0) + rich * 0.4 * sin(turn * 3.0)) * _bump(t, note.x, note.y) * note.w


## Air with no pitch that comes in gusts, so many in the loop.
static func _breath(samples: PackedFloat32Array, key: int, from: float, to: float, gusts: float) -> void:
	var low: PackedFloat32Array = SynthStory._band(samples.size(), key, from, to * 0.6, true)
	var high: PackedFloat32Array = SynthStory._band(samples.size(), key + 2, from * 1.8, to, true)
	for i: int in samples.size():
		var t: float = TAU * i / samples.size()
		var gust: float = 0.5 + 0.3 * sin(t * gusts + 0.9 * sin(t * 2.0)) + 0.2 * sin(t * (gusts - 2.0) + 1.0)
		samples[i] = low[i] * (1.1 - 0.4 * gust) + high[i] * gust * 0.8


## Notes that come and go by themselves, each at its own time, with a little air under them. Of each one: its
## pitch, how loud and how many times it comes in the loop.
static func _choir(samples: PackedFloat32Array, notes: Array[Vector3], key: int) -> void:
	var length: float = samples.size() / RATE
	var air: PackedFloat32Array = SynthStory._band(samples.size(), key, 150.0, 480.0, true)
	for i: int in samples.size():
		var t: float = TAU * i / samples.size()
		var value: float = air[i] * 0.55
		for note: Vector3 in notes:
			var turn: float = t * roundf(note.x * length) + 0.35 * sin(t * 13.0 + note.x)
			value += (sin(turn) + 0.12 * sin(turn * 2.0)) * note.y * (0.55 + 0.45 * sin(t * note.z + note.x))
		samples[i] = value


## Many small glasses that somebody strokes: none of them is struck.
static func _glasses(samples: PackedFloat32Array) -> void:
	const NOTES: Array[float] = [293.7, 392.0, 349.2, 523.3, 440.0, 293.7, 587.3, 392.0]
	var rng: RandomNumberGenerator = SynthStory._random(641)
	for i: int in 22:
		var pitch: float = NOTES[(i * 3) % NOTES.size()]
		var first: int = roundi((i + rng.randf_range(-0.3, 0.3)) / 22.0 * samples.size())
		var level: float = rng.randf_range(0.5, 1.0) * 293.7 / pitch
		for j: int in roundi(1.6 * RATE):
			var t: float = j / RATE
			var turn: float = TAU * pitch * t
			samples[posmod(first + j, samples.size())] += (sin(turn) + 0.1 * sin(turn * 2.0) * exp(-t * 5.0)) * level \
					* smoothstep(0.0, 0.09, t) * exp(-t * 2.8) * (1.0 - smoothstep(1.2, 1.6, t))


## A deep cat: round notes that throb slowly, never fast enough to be rough. throbs: in a second.
static func _purr(samples: PackedFloat32Array, pitch: float, throbs: float, key: int) -> void:
	var length: float = samples.size() / RATE
	var fur: PackedFloat32Array = SynthStory._band(samples.size(), key, pitch, pitch * 2.6, true)
	for i: int in samples.size():
		var t: float = TAU * i / samples.size()
		var throb: float = 0.72 + 0.28 * sin(t * roundf(throbs * length) + 1.4 * sin(t * 3.0))
		var turn: float = t * 2.0 * roundf(pitch * length / 2.0) + 0.5 * sin(t * 5.0)
		var body: float = sin(turn) + 0.55 * sin(turn * 1.5 + 1.0) * (0.6 + 0.4 * sin(t)) + 0.3 * sin(turn * 2.0) + 0.1 * sin(turn * 3.0)
		samples[i] = (body * 0.8 + fur[i] * 1.5) * throb
