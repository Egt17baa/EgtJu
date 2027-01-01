class_name SynthStation
extends RefCounted
## What the station itself sounds like: the machines of each place, the floor under the robot, its
## joints, and the generators that scrap wakes up. The machines are heard for hours, so nothing in
## them whistles nor repeats a figure that one could learn. Loops fit a whole number of times.

const RATE: float = Synth.RATE
const KINDS: Array[StringName] = [&"mach_hum", &"mach_fan", &"mach_pipe", &"mach_field", &"mach_rail", &"mach_knock",
		&"mach_relay", &"mach_cable", &"servo_turn", &"servo_stop", &"step_tile", &"step_plate", &"step_grate", &"step_stone",
		&"step_dust", &"gen_feed", &"gen_loop", &"gen_start", &"gen_stop", &"gen_arc", &"gen_pulse", &"gen_repair",
		&"gen_drop"]


static func fill(kind: StringName, samples: PackedFloat32Array) -> void:
	match kind:
		&"mach_hum":
			_hum(samples)
		&"mach_fan":
			_fan(samples)
		&"mach_pipe":
			_pipe(samples)
		&"mach_field":
			_field(samples)
		&"mach_rail":
			_rail(samples)
		&"mach_knock":
			_knock(samples)
		&"mach_relay":
			_relay(samples)
		&"mach_cable":
			_cable(samples)
		&"servo_turn":
			_servo_turn(samples)
		&"servo_stop":
			_servo_stop(samples)
		&"step_tile":
			_step(samples, 401, Vector2(700.0, 3200.0), 0.5, [Vector3(410, 60, 0.35), Vector3(930, 90, 0.2)])
		&"step_plate":
			_step(samples, 409, Vector2(300.0, 2400.0), 0.45, [Vector3(233, 24, 0.5), Vector3(377, 30, 0.4), Vector3(911, 44, 0.2)])
		&"step_grate":
			_step(samples, 419, Vector2(900.0, 4600.0), 0.4, [Vector3(520, 26, 0.35), Vector3(1240, 34, 0.35), Vector3(2130, 46, 0.25)])
			_add_rattle(samples)
		&"step_stone":
			_step(samples, 421, Vector2(240.0, 1500.0), 0.8, [Vector3(180, 70, 0.4)])
		&"step_dust":
			_step_dust(samples)
		&"gen_feed":
			_feed(samples)
		&"gen_loop":
			_generator(samples)
		&"gen_start":
			_start(samples)
		&"gen_stop":
			_stop(samples)
		&"gen_arc":
			_arc(samples)
		&"gen_pulse":
			_pulse(samples)
		&"gen_repair":
			_repair(samples)
		&"gen_drop":
			_drop(samples)


# ---- Machines

## A transformer: the hum of its plates and, over it, a thread of electricity.
static func _hum(samples: PackedFloat32Array) -> void:
	var length: float = samples.size() / RATE
	var thread: PackedFloat32Array = SynthStory._band(samples.size(), 431, 2600.0, 5200.0, true)
	for i: int in samples.size():
		var t: float = TAU * i / samples.size()
		var value: float = 0.0
		for note: Vector2 in [Vector2(100.0, 0.7), Vector2(200.0, 1.0), Vector2(300.0, 0.35), Vector2(400.0, 0.42), Vector2(600.0, 0.16)] as Array[Vector2]:
			value += sin(t * roundf(note.x * length) + note.x) * note.y * (0.86 + 0.14 * sin(t * (1.0 + int(note.x / 200.0))))
		samples[i] = value + thread[i] * 0.3 * (0.6 + 0.4 * sin(t * 2.0 + 1.0)) * pow(0.5 + 0.5 * sin(t * roundf(100.0 * length)), 2.0)


## Air that large slow blades push through a grille.
static func _fan(samples: PackedFloat32Array) -> void:
	var air: PackedFloat32Array = SynthStory._band(samples.size(), 433, 140.0, 1100.0, true)
	var low: PackedFloat32Array = SynthStory._band(samples.size(), 439, 55.0, 190.0, true)
	var blades: float = roundf(6.0 * samples.size() / RATE)
	var motor: float = roundf(147.0 * samples.size() / RATE)
	for i: int in samples.size():
		var t: float = TAU * i / samples.size()
		var gust: float = 0.72 + 0.28 * sin(t * blades + 0.6 * sin(t))
		samples[i] = (air[i] + low[i] * 0.9) * gust + 0.10 * sin(t * motor) + 0.05 * sin(t * motor * 2.0)


## Something thick that goes through a pipe, and now and then a bubble in it.
static func _pipe(samples: PackedFloat32Array) -> void:
	var flow: PackedFloat32Array = SynthStory._band(samples.size(), 443, 260.0, 900.0, true)
	var body: PackedFloat32Array = SynthStory._band(samples.size(), 449, 80.0, 240.0, true)
	var rng: RandomNumberGenerator = SynthStory._random(457)
	var rings: PackedFloat32Array = []
	rings.resize(samples.size() * 2)
	for i: int in 13:
		SynthStory._add_bubble(rings, rng.randf() * samples.size() / RATE, rng.randf_range(170.0, 420.0),
				rng.randf_range(0.1, 0.34), rng.randf_range(14.0, 26.0))
	for i: int in samples.size():
		var t: float = TAU * i / samples.size()
		var swirl: float = 0.65 + 0.22 * sin(t * 2.0) + 0.13 * sin(t * 5.0 + 1.0)
		samples[i] = flow[i] * 0.8 * swirl + body[i] * (1.3 - swirl * 0.5) + rings[i] + rings[i + samples.size()]


## The field that keeps the air in: a veil that trembles.
static func _field(samples: PackedFloat32Array) -> void:
	var veil: PackedFloat32Array = SynthStory._band(samples.size(), 461, 1500.0, 4200.0, true)
	# Turns in the whole loop, and how loud: two of each, that swell and fade by themselves.
	const NOTES: Array[Vector2] = [Vector2(464, 0.6), Vector2(465, 0.5), Vector2(696, 0.42), Vector2(698, 0.36), Vector2(1240, 0.2), Vector2(1243, 0.18)]
	for i: int in samples.size():
		var t: float = TAU * i / samples.size()
		var chord: float = 0.0
		for note: Vector2 in NOTES:
			chord += sin(t * note.x + 0.8 * sin(t * 2.0 + note.x)) * note.y
		samples[i] = chord * 0.6 + veil[i] * 0.42 * (0.6 + 0.4 * sin(t * 3.0))


## Small iron wheels that give a metre on their rail, and stop.
static func _rail(samples: PackedFloat32Array) -> void:
	SynthStory._add_slips(samples, 463, 0.05, 1.25, Vector2(9.0, 26.0), 0.4)
	SynthStory._ring(samples, [Vector3(196, 16, 1.0), Vector3(311, 20, 0.7), Vector3(587, 26, 0.45), Vector3(1130, 30, 0.14)])
	var roll: PackedFloat32Array = SynthStory._band(samples.size(), 467, 90.0, 420.0)
	for i: int in samples.size():
		var t: float = i / RATE
		samples[i] = samples[i] * 0.8 + roll[i] * 1.1 * smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(1.0, 1.35, t))


## A pipe that cools down: two knocks, and one more that comes late.
static func _knock(samples: PackedFloat32Array) -> void:
	for knock: Vector2 in [Vector2(0.01, 1.0), Vector2(0.17, 0.55), Vector2(0.52, 0.3)] as Array[Vector2]:
		samples[roundi(knock.x * RATE)] += knock.y
	SynthStory._ring(samples, [Vector3(268, 26, 1.0), Vector3(431, 30, 0.6), Vector3(702, 30, 0.35), Vector3(1290, 26, 0.1)])


## A contact that closes, and what it feeds, for an instant.
static func _relay(samples: PackedFloat32Array) -> void:
	var rng: RandomNumberGenerator = SynthStory._random(479)
	for i: int in samples.size():
		var t: float = i / RATE
		var clack: float = 0.0
		for at: Vector2 in [Vector2(0.004, 1.0), Vector2(0.022, 0.5)] as Array[Vector2]:
			var own: float = t - at.x
			if own > 0.0:
				clack += (sin(TAU * 640.0 * own) + 0.6 * sin(TAU * 1490.0 * own) + rng.randf_range(-0.5, 0.5)) * exp(-own * 170.0) * at.y
		var fed: float = (sin(TAU * 100.0 * t) + 0.8 * sin(TAU * 200.0 * t) + 0.5 * sin(TAU * 400.0 * t)) * smoothstep(0.02, 0.05, t) * exp(-t * 13.0)
		samples[i] = clack + fed * 0.35


## A cable as thick as a leg that holds a whole station: it is felt more than heard.
static func _cable(samples: PackedFloat32Array) -> void:
	SynthStory._add_slips(samples, 487, 0.1, 1.7, Vector2(7.0, 21.0), 0.6)
	SynthStory._ring(samples, [Vector3(71, 14, 1.0), Vector3(118, 18, 0.9), Vector3(214, 22, 0.8), Vector3(343, 24, 0.4)])
	for i: int in samples.size():
		var t: float = i / RATE
		samples[i] *= smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(1.7, 2.3, t))


# ---- The robot

## The hip that turns: a small motor under a cover. Low, soft and with no whistle.
static func _servo_turn(samples: PackedFloat32Array) -> void:
	var gears: PackedFloat32Array = SynthStory._band(samples.size(), 491, 500.0, 1700.0)
	var phase: float = 0.0
	var length: float = samples.size() / RATE
	for i: int in samples.size():
		var t: float = i / RATE
		var part: float = t / length
		phase += (175.0 + 95.0 * sin(PI * minf(part * 1.25, 1.0))) / RATE
		var teeth: float = 0.6 + 0.4 * sin(TAU * phase * 0.25)
		samples[i] = (sin(TAU * phase) + 0.45 * sin(TAU * phase * 2.0) + 0.16 * sin(TAU * phase * 3.0) + gears[i] * 0.7 * teeth) \
				* smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.55, 1.0, part))


## It stops, and what it carries leans on the joint.
static func _servo_stop(samples: PackedFloat32Array) -> void:
	var gears: PackedFloat32Array = SynthStory._band(samples.size(), 499, 300.0, 1200.0)
	var phase: float = 0.0
	for i: int in samples.size():
		var t: float = i / RATE
		phase += (110.0 + 130.0 * exp(-t * 16.0)) / RATE
		var own: float = maxf(t - 0.07, 0.0)
		samples[i] = (sin(TAU * phase) + 0.4 * sin(TAU * phase * 2.0) + gears[i] * 0.6) * smoothstep(0.0, 0.02, t) * exp(-t * 17.0) \
				+ (sin(TAU * 147.0 * own) + 0.5 * sin(TAU * 263.0 * own)) * minf(own * 400.0, 1.0) * exp(-own * 32.0) * 0.6


## A boot of metal: the heel, the sole a moment later, and what the floor answers. grit: between which pitches it
## scrapes, and how much of it is boot. modes: pitch of the floor, how fast it dies and how loud.
static func _step(samples: PackedFloat32Array, key: int, grit: Vector2, body: float, modes: Array[Vector3]) -> void:
	var scrape: PackedFloat32Array = SynthStory._band(samples.size(), key, grit.x, grit.y)
	for i: int in samples.size():
		var t: float = i / RATE
		for touch: Vector2 in [Vector2(0.0, 1.0), Vector2(0.055, 0.6)] as Array[Vector2]:
			var own: float = t - touch.x
			if own <= 0.0:
				continue
			var value: float = sin(TAU * (92.0 * own + 2.2 * (1.0 - exp(-own * 45.0)))) * exp(-own * 30.0) * body * 1.6
			for mode: Vector3 in modes:
				value += sin(TAU * mode.x * own) * exp(-own * mode.y) * mode.z
			samples[i] += (value + scrape[i] * 1.5 * exp(-own * 48.0)) * touch.y * minf(own * 900.0, 1.0)


## The bars that are loose answer after the boot.
static func _add_rattle(samples: PackedFloat32Array) -> void:
	for knock: Vector3 in [Vector3(0.10, 1510.0, 0.13), Vector3(0.135, 1730.0, 0.08), Vector3(0.18, 1610.0, 0.04)] as Array[Vector3]:
		var first: int = roundi(knock.x * RATE)
		for i: int in samples.size() - first:
			var t: float = i / RATE
			samples[first + i] += sin(TAU * knock.y * t) * exp(-t * 60.0) * knock.z * minf(t * 900.0, 1.0)


## Dust with no air over it: only what the leg feels.
static func _step_dust(samples: PackedFloat32Array) -> void:
	var press: PackedFloat32Array = SynthStory._band(samples.size(), 503, 130.0, 620.0)
	for i: int in samples.size():
		var t: float = i / RATE
		samples[i] = press[i] * 2.0 * (exp(-pow((t - 0.05) / 0.035, 2.0)) + 0.5 * exp(-pow((t - 0.14) / 0.05, 2.0))) \
				+ sin(TAU * (64.0 * t + 1.6 * (1.0 - exp(-t * 30.0)))) * exp(-t * 20.0) * minf(t * 200.0, 1.0)


# ---- The generators

## Scrap that goes in: it is swallowed, it is ground, and the machine has a bit more.
static func _feed(samples: PackedFloat32Array) -> void:
	SynthStory._add_slips(samples, 509, 0.06, 0.26, Vector2(90.0, 60.0), 0.7)
	SynthStory._ring(samples, [Vector3(330, 10, 1.0), Vector3(610, 12, 0.6), Vector3(1170, 12, 0.3)])
	var gulp: float = 0.0
	for i: int in samples.size():
		var t: float = i / RATE
		gulp += (90.0 + 210.0 * exp(-t * 17.0)) / RATE
		var own: float = maxf(t - 0.16, 0.0)
		var more: float = sin(TAU * (293.7 * own + 40.0 * own * own)) + 0.35 * sin(TAU * 2.0 * (293.7 * own + 40.0 * own * own))
		samples[i] = samples[i] * 0.45 + tanh(sin(TAU * gulp) * 1.8) * exp(-t * 14.0) * minf(t * 300.0, 1.0) \
				+ more * 0.42 * smoothstep(0.0, 0.05, own) * exp(-own * 11.0)


## It runs: a wheel that turns, warm, with the note of the one who sleeps in the reactor far below.
static func _generator(samples: PackedFloat32Array) -> void:
	var air: PackedFloat32Array = SynthStory._band(samples.size(), 521, 240.0, 1300.0, true)
	var turn: float = roundf(7.5 * samples.size() / RATE)
	# Turns in the whole loop, and how loud.
	const NOTES: Array[Vector2] = [Vector2(294, 0.75), Vector2(295, 0.5), Vector2(588, 0.8), Vector2(590, 0.55), Vector2(880, 0.4), Vector2(882, 0.32),
			Vector2(1176, 0.2), Vector2(1762, 0.1)]
	for i: int in samples.size():
		var t: float = TAU * i / samples.size()
		var chord: float = 0.0
		for note: Vector2 in NOTES:
			chord += sin(t * note.x) * note.y
		var wheel: float = 0.78 + 0.22 * sin(t * turn)
		samples[i] = chord * 0.5 * (0.9 + 0.1 * sin(t * turn + 1.0)) + air[i] * 0.55 * wheel


## The wheel catches, climbs, and there is light.
static func _start(samples: PackedFloat32Array) -> void:
	SynthStory._add_wind(samples, 523, func(t: float) -> float: return 200.0 + 2300.0 * smoothstep(0.1, 1.5, t))
	var phase: float = 0.0
	for i: int in samples.size():
		var t: float = i / RATE
		var climb: float = smoothstep(0.0, 1.45, t)
		phase += lerpf(36.0, 146.8, climb * climb) / RATE
		var wheel: float = sin(TAU * phase) + 0.6 * sin(TAU * phase * 2.0) + 0.35 * sin(TAU * phase * 3.0) + 0.2 * sin(TAU * phase * 4.0)
		samples[i] = (wheel * 0.55 + samples[i] * 0.4) * smoothstep(0.0, 0.25, t) * (1.0 - 0.75 * smoothstep(1.5, 2.4, t)) + _clunk(t, 0.9)
	for note: Vector2 in [Vector2(293.7, 0.5), Vector2(440.0, 0.42), Vector2(587.3, 0.34)] as Array[Vector2]:
		Synth.chime(samples, 1.45, note.x, note.y, 2.6)
	for i: int in samples.size():
		samples[i] += _clunk(i / RATE - 1.45, 1.2)


## It has nothing left: it lets go, falls and turns by itself for a while.
static func _stop(samples: PackedFloat32Array) -> void:
	SynthStory._add_wind(samples, 541, func(t: float) -> float: return 220.0 + 1500.0 * exp(-t * 1.8))
	var phase: float = 0.0
	for i: int in samples.size():
		var t: float = i / RATE
		phase += (30.0 + 117.0 * exp(-t * 1.5)) / RATE
		var wheel: float = sin(TAU * phase) + 0.6 * sin(TAU * phase * 2.0) + 0.4 * sin(TAU * phase * 3.0) + 0.25 * sin(TAU * phase * 5.0)
		samples[i] = (wheel * 0.6 + samples[i] * 0.35) * smoothstep(0.0, 0.03, t) * exp(-t * 1.5) + _clunk(t - 0.02, 0.7)


## A latch of the machine.
static func _clunk(t: float, level: float) -> float:
	if t <= 0.0:
		return 0.0
	return (tanh(sin(TAU * (70.0 * t + 2.5 * (1.0 - exp(-t * 40.0)))) * 2.0) * exp(-t * 16.0) + 0.4 * sin(TAU * 349.0 * t) * exp(-t * 26.0)
			+ 0.25 * sin(TAU * 811.0 * t) * exp(-t * 40.0)) * level * minf(t * 900.0, 1.0)


## Lightning on a leash: it cracks, and it buzzes until it lets go.
static func _arc(samples: PackedFloat32Array) -> void:
	var rng: RandomNumberGenerator = SynthStory._random(547)
	var spark: PackedFloat32Array = SynthStory._band(samples.size(), 557, 900.0, 5200.0)
	var hold: float = 0.0
	for i: int in samples.size():
		var t: float = i / RATE
		if i % 90 == 0:
			hold = rng.randf_range(0.15, 1.0)
		var buzz: float = tanh(sin(TAU * 118.0 * t + 1.4 * sin(TAU * 59.0 * t)) * 3.0)
		samples[i] = spark[i] * (2.6 * exp(-t * 42.0) + 0.9 * hold * exp(-t * 7.0)) + buzz * 0.42 * (0.5 + 0.5 * hold) * exp(-t * 7.5) \
				+ sin(TAU * (80.0 * t + 4.0 * (1.0 - exp(-t * 35.0)))) * exp(-t * 15.0) * 0.8
		samples[i] *= minf(t * 1200.0, 1.0)


## Out in the open there is no air to push: a blow in the ground that goes away in a ring.
static func _pulse(samples: PackedFloat32Array) -> void:
	SynthStory._add_wind(samples, 563, func(t: float) -> float: return 150.0 + 1500.0 * exp(-pow((t - 0.16) / 0.16, 2.0)))
	var phase: float = 0.0
	for i: int in samples.size():
		var t: float = i / RATE
		phase += (43.0 + 150.0 * exp(-t * 8.0)) / RATE
		var ring: float = sin(TAU * (220.0 * t - 34.0 * t * t)) + 0.5 * sin(TAU * (331.0 * t - 50.0 * t * t))
		samples[i] = tanh((sin(TAU * phase) + 0.45 * sin(TAU * phase * 2.0)) * 2.2) * exp(-t * 4.2) * minf(t * 120.0, 1.0) \
				+ samples[i] * 0.8 * exp(-t * 4.0) * minf(t * 30.0, 1.0) + ring * 0.24 * exp(-t * 3.6) * smoothstep(0.0, 0.08, t)


## It mends: two soft notes and something that is screwed home.
static func _repair(samples: PackedFloat32Array) -> void:
	Synth.chime(samples, 0.0, 440.0, 0.5, 5.0)
	Synth.chime(samples, 0.16, 659.3, 0.55, 4.4)
	var gears: PackedFloat32Array = SynthStory._band(samples.size(), 569, 700.0, 2400.0)
	for i: int in samples.size():
		var t: float = i / RATE
		samples[i] += gears[i] * 0.3 * pow(maxf(sin(TAU * 13.0 * t), 0.0), 3.0) * exp(-t * 7.0) * minf(t * 60.0, 1.0)


## The claw of the ceiling lets go, what it held comes down through the air, and two notes tell that it is a present.
static func _drop(samples: PackedFloat32Array) -> void:
	SynthStory._add_wind(samples, 571, func(t: float) -> float: return 260.0 + 1500.0 * exp(-pow((t - 0.3) / 0.3, 2.0)))
	for i: int in samples.size():
		var t: float = i / RATE
		samples[i] = samples[i] * 0.7 * smoothstep(0.05, 0.3, t) * (1.0 - smoothstep(0.55, 1.05, t)) + _clunk(t - 0.01, 0.55)
	Synth.chime(samples, 0.12, 587.3, 0.4, 5.0)
	Synth.chime(samples, 0.26, 440.0, 0.45, 4.2)
