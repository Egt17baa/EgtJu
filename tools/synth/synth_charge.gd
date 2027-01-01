class_name SynthCharge
extends RefCounted
## What the vortex sounds like while it takes and holds scrap: air that gathers. A bed for as long as it holds
## something, a swell for what comes in and the warning of the overload. It is heard more than anything else in the
## game, so nothing in it has an edge, all of it is warm and its notes, D and F, are at home in all of the music.

const RATE: float = Synth.RATE
const KINDS: Array[StringName] = [&"bed_air", &"swell_air", &"warn_air"]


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
