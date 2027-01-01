class_name SynthNexo
extends RefCounted
## The voice of Nexo: short round notes, that slide as those of a small animal would and never as words. It goes up when it
## asks and down when it is calm, or sad. It is heard for hours, so it has nothing sharp: its highest note is a C6, and over
## two thousand hertz there is almost nothing. Its notes, D, F, A and C, are at home in all of the music.

const RATE: float = Synth.RATE
const A4: float = 440.0
const C5: float = 523.3
const D5: float = 587.3
const F5: float = 698.5
const G5: float = 784.0
const A5: float = 880.0
const C6: float = 1046.5
## Of each call, its notes: from when, for how long, the pitch where it begins, in its middle and where it ends, how loud and
## how open its mouth gets.
const CALLS: Dictionary[StringName, Array] = {
	&"nexo_hello_1": [[0.0, 0.14, A4, D5, D5, 0.8, 0.3], [0.16, 0.34, D5, F5, D5, 1.0, 0.8]],
	&"nexo_hello_2": [[0.0, 0.11, D5, D5, C5, 0.8, 0.4], [0.13, 0.11, A4, A4, A4, 0.7, 0.3], [0.26, 0.34, C5, F5, D5, 1.0, 0.8]],
	&"nexo_hello_3": [[0.0, 0.18, F5, F5, D5, 0.9, 0.6], [0.21, 0.32, D5, A5, F5, 1.0, 0.8]],
	&"nexo_ask_1": [[0.0, 0.36, C5, F5, C6, 1.0, 0.7]],
	&"nexo_ask_2": [[0.0, 0.1, C5, C5, C5, 0.7, 0.2], [0.13, 0.32, C5, D5, G5, 1.0, 0.55]],
	&"nexo_ask_3": [[0.0, 0.2, A4, C5, D5, 0.8, 0.4], [0.2, 0.28, D5, F5, A5, 1.0, 0.8]],
	&"nexo_near_1": [[0.0, 0.1, F5, A5, A5, 1.0, 0.55], [0.12, 0.1, F5, A5, A5, 1.0, 0.55], [0.24, 0.2, A5, C6, A5, 1.0, 0.55]],
	&"nexo_near_2": [[0.0, 0.1, A5, A5, F5, 1.0, 0.55], [0.12, 0.1, A5, A5, F5, 1.0, 0.55], [0.24, 0.1, A5, A5, F5, 1.0, 0.55],
			[0.36, 0.16, A5, C6, A5, 1.0, 0.55]],
	&"nexo_near_3": [[0.0, 0.1, D5, F5, F5, 1.0, 0.55], [0.12, 0.24, F5, C6, A5, 1.0, 0.55]],
	&"nexo_far_1": [[0.0, 0.16, D5, F5, F5, 1.0, 0.8], [0.19, 0.26, D5, F5, D5, 0.9, 0.8]],
	&"nexo_far_2": [[0.0, 0.16, F5, F5, D5, 1.0, 0.8], [0.19, 0.28, C5, F5, F5, 1.0, 0.8]],
	&"nexo_proud_1": [[0.0, 0.11, D5, D5, D5, 0.8, 0.4], [0.13, 0.11, F5, F5, F5, 0.9, 0.5], [0.26, 0.38, F5, A5, G5, 1.0, 0.9]],
	&"nexo_proud_2": [[0.0, 0.16, C5, F5, F5, 0.9, 0.6], [0.19, 0.42, F5, A5, F5, 1.0, 0.9]],
	&"nexo_proud_3": [[0.0, 0.1, F5, F5, F5, 0.9, 0.5], [0.12, 0.1, D5, D5, D5, 0.8, 0.4], [0.24, 0.1, F5, F5, F5, 0.9, 0.5],
			[0.36, 0.3, G5, A5, A5, 1.0, 0.9]],
	&"nexo_happy_1": [[0.0, 0.09, D5, F5, F5, 0.9, 0.7], [0.1, 0.09, F5, A5, A5, 1.0, 0.8], [0.2, 0.09, D5, F5, F5, 0.9, 0.7],
			[0.3, 0.24, F5, A5, F5, 1.0, 0.9]],
	&"nexo_happy_2": [[0.0, 0.1, A5, A5, F5, 1.0, 0.8], [0.12, 0.1, G5, G5, D5, 0.9, 0.7], [0.24, 0.1, A5, A5, F5, 0.8, 0.8],
			[0.36, 0.12, F5, G5, D5, 0.6, 0.6]],
	&"nexo_happy_3": [[0.0, 0.3, C5, A5, F5, 1.0, 0.9], [0.31, 0.2, D5, A5, F5, 0.8, 0.8]],
	&"nexo_scared_1": [[0.0, 0.34, A5, G5, D5, 1.0, 0.4]],
	&"nexo_scared_2": [[0.0, 0.1, G5, A5, F5, 1.0, 0.5], [0.11, 0.3, F5, F5, A4, 0.8, 0.3]],
	&"nexo_scared_3": [[0.0, 0.09, F5, A5, A5, 1.0, 0.5], [0.1, 0.28, A5, F5, D5, 0.9, 0.3]],
	&"nexo_sleepy_1": [[0.0, 0.82, A4, D5, 293.7, 1.0, 0.55]],
	&"nexo_sleepy_2": [[0.0, 0.26, C5, C5, A4, 0.7, 0.2], [0.27, 0.55, A4, C5, 293.7, 1.0, 0.6]],
	&"nexo_sad_1": [[0.0, 0.34, F5, F5, D5, 1.0, 0.4], [0.36, 0.5, D5, C5, 349.2, 0.9, 0.3]],
	&"nexo_sad_2": [[0.0, 0.84, D5, F5, 349.2, 1.0, 0.4]],
}
## The ones that tremble, and how much of their air is heard.
const TREMBLES: String = "nexo_scared"
const AIRY: Dictionary[String, float] = {"nexo_sleepy": 0.5, "nexo_sad": 0.2}
## How much lower a note comes in, and for how long: it is what makes of it a voice.
const SCOOP: Vector2 = Vector2(0.14, 0.03)
const RISE: float = 0.014
## Of the beats of its fins, so many in the loop.
const BEATS: float = 22.0


static func fill(kind: StringName, samples: PackedFloat32Array) -> void:
	if kind == &"nexo_fins":
		_fins(samples)
		return
	var family: String = String(kind).left(-2)
	for note: Array in CALLS[kind]:
		_sing(samples, note, family == TREMBLES)
	if AIRY.has(family):
		var air: PackedFloat32Array = SynthStory._band(samples.size(), 701, 350.0, 1100.0)
		for i: int in samples.size():
			samples[i] += air[i] * sin(PI * i / samples.size()) * AIRY[family]


static func _sing(samples: PackedFloat32Array, note: Array, trembles: bool) -> void:
	var first: int = roundi(note[0] * RATE)
	var length: float = note[1]
	var phase: float = 0.0
	for i: int in mini(roundi(length * RATE), samples.size() - first):
		var t: float = i / RATE
		var part: float = t / length
		# Through its three pitches without a corner, and a bit alive once it has settled.
		var pitch: float = lerpf(lerpf(note[2], note[3], smoothstep(0.0, 0.5, part)), note[4], smoothstep(0.5, 1.0, part))
		pitch *= (1.0 - SCOOP.x * exp(-t / SCOOP.y)) * (1.0 + 0.012 * minf(t * 5.0, 1.0) * sin(TAU * 6.3 * t))
		phase += TAU * pitch / RATE
		var mouth: float = note[6] * sin(PI * pow(part, 0.8))
		var wave: float = sin(phase) + 0.42 * mouth * sin(phase * 2.0) + 0.07 * mouth * sin(phase * 3.0) + 0.16 * sin(phase * 0.5)
		# Another one by its side, hardly out of tune: it is rounder.
		wave += 0.28 * sin(phase * 1.006 + 0.7)
		var loudness: float = smoothstep(0.0, RISE, t) * (1.0 - 0.3 * part) * (1.0 - smoothstep(0.55, 1.0, part))
		if trembles:
			loudness *= 0.72 + 0.28 * cos(TAU * 19.0 * t)
		samples[first + i] += wave * loudness * note[5]


## Small wings in the air, and the little engine that moves them.
static func _fins(samples: PackedFloat32Array) -> void:
	var air: PackedFloat32Array = SynthStory._band(samples.size(), 709, 220.0, 900.0, true)
	for i: int in samples.size():
		var turn: float = TAU * i / samples.size()
		var beat: float = pow(0.5 + 0.5 * sin(turn * BEATS + 0.8 * sin(turn)), 2.0)
		samples[i] = air[i] * (0.25 + beat) + (sin(turn * 440.0) + 0.5 * sin(turn * 880.0)) * (0.05 + 0.06 * beat)
