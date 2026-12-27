class_name SynthStory
extends RefCounted
## What is heard in the steps of the story that are walked, and the arms of the miniboss. The
## loops leave the band of the voices, from 300 Hz to 3 kHz, almost empty: somebody always
## talks over them. What they have is a body below it, and above it some air, which is what a
## phone can play.

const RATE: float = Synth.RATE

enum Filter { LOW, HIGH, BAND }


static func fill(kind: StringName, samples: PackedFloat32Array) -> void:
	match kind:
		&"strain":
			_strain(samples)
		&"drag":
			_drag(samples)
		&"bees":
			_bees(samples)
		&"fountain":
			_fountain(samples)
		&"creak":
			_creak(samples)
		&"engine_torn":
			_engine_torn(samples)
		&"set_down":
			_set_down(samples)
		&"blanket":
			_blanket(samples)
		&"air_out":
			_air_out(samples)
		&"air_in":
			_air_in(samples)
		&"floor_breaks":
			_floor_breaks(samples)
		&"let_go":
			_let_go(samples)
		&"weight":
			_weight(samples)
		&"landing":
			_landing(samples)
		&"water_take":
			_water_take(samples)
		&"water_pour":
			_water_pour(samples)
		&"drip":
			_add_bubble(samples, 0.0, 640.0, 1.0, 22.0)
			_add_bubble(samples, 0.07, 980.0, 0.35, 34.0)
		&"ram_rise":
			_ram_rise(samples)
		&"ram":
			_ram(samples)
		&"barrels":
			_barrels(samples)
		&"vent":
			_vent(samples)


# ---- Loops

## Something huge that does not want to let go: a very low chord that beats slowly, and the
## air that goes by. ErrandSounds makes it rise as the line is pulled.
static func _strain(samples: PackedFloat32Array) -> void:
	# Turns in the whole loop, and how loud: two of each, that swell and fade by themselves.
	const NOTES: Array[Vector2] = [Vector2(220, 0.8), Vector2(222, 0.6), Vector2(330, 0.55), Vector2(331, 0.45),
			Vector2(588, 0.5), Vector2(590, 0.4), Vector2(880, 0.34), Vector2(883, 0.3)]
	var air: PackedFloat32Array = _band(samples.size(), 131, 4200.0, 7000.0, true)
	var low: PackedFloat32Array = _band(samples.size(), 137, 60.0, 210.0, true)
	for i: int in samples.size():
		var t: float = TAU * i / samples.size()
		var chord: float = 0.0
		for note: Vector2 in NOTES:
			# It gives a little, and holds again.
			chord += sin(t * note.x + 1.6 * sin(t * 3.0 + note.x)) * note.y
		samples[i] = chord * (0.8 + 0.2 * sin(t * 2.0)) + low[i] * 0.9 + air[i] * 0.16 * (0.65 + 0.35 * sin(t * 3.0))


## Tons over a metal floor: a rumble that catches and slips, and the grit under it.
static func _drag(samples: PackedFloat32Array) -> void:
	var rng: RandomNumberGenerator = _random(139)
	var low: PackedFloat32Array = _band(samples.size(), 149, 55.0, 230.0, true)
	var grit: PackedFloat32Array = _band(samples.size(), 151, 4300.0, 7500.0, true)
	# How hard it rubs, between knots that go round.
	var knots: PackedFloat32Array = []
	for i: int in 40:
		knots.append(rng.randf_range(0.45, 1.0))
	for i: int in samples.size():
		var place: float = float(i) / samples.size() * knots.size()
		var knot: int = int(place)
		var rub: float = lerpf(knots[knot], knots[(knot + 1) % knots.size()], smoothstep(0.0, 1.0, place - knot))
		var t: float = TAU * i / samples.size()
		var hull: float = sin(t * 264.0) * 0.5 + sin(t * 411.0) * 0.35 + sin(t * 699.0) * 0.22
		samples[i] = low[i] * 1.7 * rub + hull * 0.55 * rub * rub + grit[i] * 0.34 * rub * rub


## Some fifty of them, each one on a note of its own. What buzzes in them is far above the voices.
static func _bees(samples: PackedFloat32Array) -> void:
	const BEES: int = 11
	var rng: RandomNumberGenerator = _random(157)
	var air: PackedFloat32Array = _band(samples.size(), 163, 3900.0, 6500.0, true)
	var wings: PackedFloat32Array = []
	wings.resize(samples.size())
	for bee: int in BEES:
		var turns: float = roundf(rng.randf_range(168.0, 222.0) * samples.size() / RATE)
		var phase: float = rng.randf() * TAU
		var sway: float = rng.randi_range(1, 4)
		var depth: float = rng.randf_range(1.0, 3.0)
		var comes: float = rng.randi_range(1, 3)
		for i: int in samples.size():
			var t: float = TAU * i / samples.size()
			var turn: float = t * turns + phase + depth * sin(t * sway + phase)
			var near: float = 0.6 + 0.4 * sin(t * comes + phase * 3.0)
			samples[i] += (sin(turn) + 0.1 * sin(turn * 2.0)) * near
			wings[i] += pow(0.5 + 0.5 * sin(turn), 3.0) * near
	for i: int in samples.size():
		samples[i] = samples[i] + air[i] * wings[i] * 0.42


## Water that falls from a small basin into a large one: a thin rush, and drops that never stop.
static func _fountain(samples: PackedFloat32Array) -> void:
	var rush: PackedFloat32Array = _band(samples.size(), 307, 3200.0, 6400.0, true)
	var rng: RandomNumberGenerator = _random(311)
	# What rings past the end goes on at the beginning.
	var rings: PackedFloat32Array = []
	rings.resize(samples.size() * 2)
	for i: int in roundi(samples.size() / RATE * 34.0):
		_add_bubble(rings, rng.randf() * samples.size() / RATE, rng.randf_range(420.0, 1500.0), rng.randf_range(0.08, 0.4),
				rng.randf_range(26.0, 60.0))
	for i: int in samples.size():
		samples[i] = rush[i] * 0.32 + rings[i] + rings[i + samples.size()]


# ---- What is torn, what falls and what weighs

## A beam that bends: it slips in jumps, slow, faster and slow again, and all of it rings.
static func _creak(samples: PackedFloat32Array) -> void:
	_add_slips(samples, 167, 0.0, 1.05, Vector2(34.0, 92.0), 0.0)
	_ring(samples, [Vector3(148, 14, 1.0), Vector3(237, 18, 0.9), Vector3(389, 22, 0.6), Vector3(640, 20, 0.28)])
	for i: int in samples.size():
		var t: float = i / RATE
		samples[i] *= minf(t * 9.0, 1.0) * (1.0 - smoothstep(0.75, 1.3, t))


## The jerk: it is torn off at once, with a blow that is felt, the metal that opens behind it
## and what is left swinging.
static func _engine_torn(samples: PackedFloat32Array) -> void:
	_add_slips(samples, 173, 0.05, 1.3, Vector2(120.0, 30.0), 1.0)
	_ring(samples, [Vector3(176, 12, 1.0), Vector3(291, 16, 0.9), Vector3(467, 20, 0.6), Vector3(742, 20, 0.3)])
	_level(samples, 1.0)
	var rumble: PackedFloat32Array = _band(samples.size(), 179, 45.0, 260.0)
	var crack: PackedFloat32Array = _band(samples.size(), 181, 300.0, 2400.0)
	var low: float = 0.0
	for i: int in samples.size():
		var t: float = i / RATE
		low += (37.0 + 210.0 * exp(-t * 15.0)) / RATE
		var body: float = sin(TAU * low) + 0.55 * sin(TAU * low * 2.0) * exp(-t * 2.5)
		var after: float = maxf(t - 0.34, 0.0)
		# It touches once more, further away.
		var again: float = sin(TAU * (52.0 * after + 5.0 * (1.0 - exp(-after * 22.0)))) * exp(-after * 8.0) if t > 0.34 else 0.0
		samples[i] = tanh((tanh(body * 3.0) * 1.05 * exp(-t * 3.6) + crack[i] * 1.5 * exp(-t * 26.0)
				+ again * 0.6 + rumble[i] * 1.5 * exp(-t * 2.0) + samples[i] * 0.75 * exp(-t * 1.7)) * 1.25) * minf(t * 700.0, 1.0)


## A load that is let down: it touches, and settles on its other end.
static func _set_down(samples: PackedFloat32Array) -> void:
	var air: PackedFloat32Array = _band(samples.size(), 191, 90.0, 900.0)
	for i: int in samples.size():
		var t: float = i / RATE
		for touch: Vector3 in [Vector3(0.0, 1.0, 1.0), Vector3(0.15, 0.55, 1.16)] as Array[Vector3]:
			var own: float = t - touch.x
			if own <= 0.0:
				continue
			var turn: float = TAU * touch.z * (49.0 * own + 6.5 * (1.0 - exp(-own * 24.0)))
			samples[i] += (tanh(sin(turn) * 2.4 + sin(turn * 2.0)) * exp(-own * 8.5) + 0.34 * sin(TAU * 143.0 * touch.z * own) * exp(-own * 7.0)
					+ 0.26 * sin(TAU * 227.0 * touch.z * own) * exp(-own * 9.0) + 0.14 * sin(TAU * 386.0 * touch.z * own) * exp(-own * 13.0)
					+ air[i] * 0.8 * exp(-own * 19.0)) * touch.y * minf(own * 500.0, 1.0)


## The rock under their feet, through their boots: three cracks and all that goes down after them.
static func _floor_breaks(samples: PackedFloat32Array) -> void:
	var rumble: PackedFloat32Array = _band(samples.size(), 193, 40.0, 320.0)
	var stones: PackedFloat32Array = _band(samples.size(), 197, 160.0, 850.0)
	var rng: RandomNumberGenerator = _random(199)
	var stone: float = 0.0
	var fall: float = 0.0
	for i: int in samples.size():
		var t: float = i / RATE
		if rng.randf() < 24.0 * exp(-t * 1.1) / RATE:
			stone = maxf(stone, rng.randf_range(0.4, 1.0))
		stone *= 0.9985
		# Even a stone takes a moment.
		fall += (stone - fall) * 0.012
		var value: float = rumble[i] * 1.5 * minf(t * 6.0, 1.0) * exp(-t * 1.5) + stones[i] * fall * 1.9 * exp(-t * 0.8)
		for crack: Vector3 in [Vector3(0.0, 0.75, 1.3), Vector3(0.17, 0.6, 1.5), Vector3(0.42, 1.15, 0.9)] as Array[Vector3]:
			var own: float = t - crack.x
			if own > 0.0:
				var turn: float = TAU * crack.z * (38.0 * own + 8.0 * (1.0 - exp(-own * 20.0)))
				value += (tanh(sin(turn) * 2.6 + sin(turn * 2.0) * 0.9) * exp(-own * 4.6) + stones[i] * 1.6 * exp(-own * 28.0)) \
						* crack.y * minf(own * 500.0, 1.0)
		samples[i] = tanh(value * 0.95)


## Nothing holds them: what was always there, and nobody heard, goes up and away.
static func _let_go(samples: PackedFloat32Array) -> void:
	var air: PackedFloat32Array = _band(samples.size(), 211, 130.0, 700.0)
	var phase: float = 0.0
	for i: int in samples.size():
		var t: float = float(i) / samples.size()
		phase += lerpf(52.0, 215.0, t * t * (3.0 - 2.0 * t)) / RATE
		var swell: float = smoothstep(0.0, 0.16, t) * pow(1.0 - t, 1.5)
		samples[i] = (tanh(sin(TAU * phase) * 1.5) + 0.4 * sin(TAU * phase * 2.0) + 0.3 * sin(TAU * phase * 1.5) + air[i] * 0.7) * swell


## All their weight comes back at once: it falls on them from above, and presses.
static func _weight(samples: PackedFloat32Array) -> void:
	var air: PackedFloat32Array = _band(samples.size(), 223, 90.0, 600.0)
	var phase: float = 0.0
	for i: int in samples.size():
		var t: float = i / RATE
		phase += (44.0 + 260.0 * exp(-t * 9.0)) / RATE
		var body: float = tanh((sin(TAU * phase) + 0.5 * sin(TAU * phase * 2.0)) * 2.4)
		# It leans on them for a while.
		var press: float = 0.82 + 0.18 * sin(TAU * 11.0 * t) * exp(-t * 2.0)
		samples[i] = (body * press * exp(-t * 3.4) + air[i] * 1.3 * exp(-t * 8.0)) * smoothstep(0.0, 0.03, t)


## Two boots and the dust.
static func _landing(samples: PackedFloat32Array) -> void:
	var dust: PackedFloat32Array = _band(samples.size(), 227, 200.0, 1300.0)
	for i: int in samples.size():
		var t: float = i / RATE
		for boot: Vector2 in [Vector2(0.0, 1.0), Vector2(0.045, 0.7)] as Array[Vector2]:
			var own: float = t - boot.x
			if own > 0.0:
				var turn: float = TAU * (57.0 * own + 5.5 * (1.0 - exp(-own * 30.0)))
				samples[i] += tanh(sin(turn) * 2.2 + sin(turn * 2.0) * 0.9) * exp(-own * 10.0) * boot.y * minf(own * 500.0, 1.0)
		samples[i] += dust[i] * (0.8 * exp(-t * 22.0) + 0.22 * exp(-t * 6.0)) * minf(t * 300.0, 1.0)


# ---- Cloth, air and water

## A heavy cloth that is pulled off: it slides, it flaps twice and what was under it opens.
static func _blanket(samples: PackedFloat32Array) -> void:
	var dull: PackedFloat32Array = _band(samples.size(), 229, 180.0, 900.0)
	var open: PackedFloat32Array = _band(samples.size(), 233, 700.0, 3800.0)
	for i: int in samples.size():
		var t: float = i / RATE
		var slide: float = smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.3, 0.52, t))
		var flaps: float = 0.0
		var thumps: float = 0.0
		for flap: Vector2 in [Vector2(0.34, 1.0), Vector2(0.53, 0.55)] as Array[Vector2]:
			flaps += exp(-pow((t - flap.x) / 0.045, 2.0)) * flap.y
			var own: float = t - flap.x + 0.02
			if own > 0.0:
				thumps += sin(TAU * (78.0 * own + 3.0 * (1.0 - exp(-own * 30.0)))) * exp(-own * 20.0) * flap.y * minf(own * 200.0, 1.0)
		var bright: float = smoothstep(0.1, 0.5, t)
		samples[i] = dull[i] * (slide * 0.6 + flaps * 1.1) + open[i] * bright * (slide * 0.35 + flaps * 0.5) + thumps * 0.8


## The lock is opened: the bolt, and the air that leaves, thinner and thinner, until there is
## nothing left to be heard in.
static func _air_out(samples: PackedFloat32Array) -> void:
	_add_wind(samples, 239, func(t: float) -> float: return 260.0 + 2900.0 * exp(-t * 1.5))
	var low: PackedFloat32Array = _band(samples.size(), 241, 60.0, 240.0)
	for i: int in samples.size():
		var t: float = i / RATE
		var wind: float = smoothstep(0.05, 0.22, t) * exp(-t * 1.25)
		samples[i] = samples[i] * wind * 1.2 + low[i] * wind * 0.5 + _bolt(t, 1.0) * 0.8


## And it comes back: from nothing, more and more, until the seal closes and there is a place again.
static func _air_in(samples: PackedFloat32Array) -> void:
	_add_wind(samples, 251, func(t: float) -> float: return 240.0 + 2300.0 * smoothstep(0.0, 2.1, t))
	var low: PackedFloat32Array = _band(samples.size(), 257, 60.0, 240.0)
	for i: int in samples.size():
		var t: float = i / RATE
		var wind: float = pow(smoothstep(0.0, 1.9, t), 1.4) * (1.0 - smoothstep(2.05, 2.3, t))
		samples[i] = (samples[i] + low[i] * 0.4) * wind + _bolt(t - 2.12, 1.25) * 0.9


## Water in the hollow of a hand: it goes in, it turns and it is lifted.
static func _water_take(samples: PackedFloat32Array) -> void:
	var rng: RandomNumberGenerator = _random(263)
	var splash: PackedFloat32Array = _band(samples.size(), 269, 500.0, 2600.0)
	for i: int in samples.size():
		var t: float = i / RATE
		samples[i] = splash[i] * (0.5 * exp(-pow((t - 0.13) / 0.07, 2.0)) + 0.32 * exp(-pow((t - 0.55) / 0.14, 2.0)))
	for i: int in 26:
		var at: float = rng.randf_range(0.05, 0.85)
		_add_bubble(samples, at, rng.randf_range(330.0, 900.0), rng.randf_range(0.2, 0.6), rng.randf_range(20.0, 40.0))
	for i: int in 4:
		_add_bubble(samples, 0.92 + 0.1 * i, rng.randf_range(600.0, 1000.0), 0.34 - 0.06 * i, 30.0)


## A thin stream on soft earth, that ends drop by drop.
static func _water_pour(samples: PackedFloat32Array) -> void:
	var rng: RandomNumberGenerator = _random(271)
	var earth: PackedFloat32Array = _band(samples.size(), 277, 260.0, 1500.0)
	for i: int in samples.size():
		var t: float = i / RATE
		samples[i] = earth[i] * 0.3 * smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.8, 1.35, t))
	var at: float = 0.04
	while at < 1.6:
		var left: float = 1.0 - smoothstep(0.75, 1.6, at) * 0.6
		_add_bubble(samples, at, rng.randf_range(260.0, 720.0), rng.randf_range(0.2, 0.55) * left, rng.randf_range(24.0, 46.0))
		at += rng.randf_range(0.4, 1.6) * lerpf(0.02, 0.14, smoothstep(0.7, 1.5, at))


# ---- The miniboss

## Its rams go up: a pump that works harder and harder, tooth by tooth.
static func _ram_rise(samples: PackedFloat32Array) -> void:
	var phase: float = 0.0
	var tooth: float = 0.0
	var since: float = 1.0
	var air: PackedFloat32Array = _band(samples.size(), 281, 200.0, 1200.0)
	for i: int in samples.size():
		var t: float = float(i) / samples.size()
		phase += lerpf(62.0, 148.0, t) / RATE
		tooth += lerpf(13.0, 27.0, t) / RATE
		since += 1.0 / RATE
		if tooth >= 1.0:
			tooth -= 1.0
			since = 0.0
		var pump: float = tanh((sin(TAU * phase) + 0.6 * sin(TAU * phase * 2.0) + 0.3 * sin(TAU * phase * 3.0)) * 1.5)
		var click: float = (sin(TAU * 318.0 * since) + 0.5 * sin(TAU * 547.0 * since)) * exp(-since * 75.0) * minf(since * 1500.0, 1.0)
		samples[i] = (pump * 0.75 + click * 0.55 + air[i] * 0.4) * lerpf(0.45, 1.0, t) * minf(t * 25.0, 1.0)


## And they come down.
static func _ram(samples: PackedFloat32Array) -> void:
	var crack: PackedFloat32Array = _band(samples.size(), 283, 250.0, 1900.0)
	var rumble: PackedFloat32Array = _band(samples.size(), 293, 45.0, 280.0)
	var low: float = 0.0
	for i: int in samples.size():
		var t: float = i / RATE
		low += (36.0 + 190.0 * exp(-t * 21.0)) / RATE
		var plates: float = sin(TAU * 131.0 * t) * exp(-t * 6.0) + 0.7 * sin(TAU * 209.0 * t) * exp(-t * 7.5) \
				+ 0.4 * sin(TAU * 353.0 * t) * exp(-t * 11.0)
		samples[i] = tanh((tanh((sin(TAU * low) + 0.45 * sin(TAU * low * 2.0)) * 3.4) * 1.15 * exp(-t * 4.8) + crack[i] * 1.7 * exp(-t * 34.0)
				+ plates * 0.42 + rumble[i] * 1.2 * exp(-t * 4.0)) * 1.2) * minf(t * 900.0, 1.0)


## Its barrels start to turn: slow knocks that run together into a low whir.
static func _barrels(samples: PackedFloat32Array) -> void:
	var turn: float = 0.0
	var air: PackedFloat32Array = _band(samples.size(), 307, 250.0, 1100.0)
	for i: int in samples.size():
		var t: float = i / RATE
		turn += lerpf(7.0, 33.0, smoothstep(0.0, 1.1, t)) / RATE
		var own: float = turn - floorf(turn)
		var knock: float = exp(-own * 7.0) * minf(own * 40.0, 1.0)
		var motor: float = sin(TAU * turn * 4.0) + 0.55 * sin(TAU * turn * 8.0) + 0.25 * sin(TAU * turn * 12.0)
		samples[i] = (motor * 0.55 + tanh(sin(TAU * 118.0 * t) * 2.0) * knock * 0.8 + air[i] * knock * 0.7) \
				* lerpf(0.5, 1.0, smoothstep(0.0, 0.9, t)) * minf(t * 30.0, 1.0)


## Its covers open one after the other, and what boiled under them comes out.
static func _vent(samples: PackedFloat32Array) -> void:
	_add_wind(samples, 311, func(t: float) -> float: return 420.0 + 1900.0 * exp(-t * 2.4))
	var low: PackedFloat32Array = _band(samples.size(), 313, 70.0, 260.0)
	for i: int in samples.size():
		var t: float = i / RATE
		var steam: float = smoothstep(0.1, 0.2, t) * exp(-t * 2.1)
		samples[i] = samples[i] * steam * 1.2 + low[i] * steam * 0.5
		for cover: Vector2 in [Vector2(0.0, 1.0), Vector2(0.09, 0.8), Vector2(0.17, 0.65)] as Array[Vector2]:
			samples[i] += _bolt(t - cover.x, 1.0 + cover.x * 1.5) * cover.y * 0.6


# ---- Parts

## A large bolt that goes home, that long ago.
static func _bolt(own: float, pitch: float) -> float:
	if own <= 0.0:
		return 0.0
	return (tanh(sin(TAU * pitch * (64.0 * own + 5.0 * (1.0 - exp(-own * 30.0)))) * 2.0) * exp(-own * 13.0)
			+ 0.4 * sin(TAU * 196.0 * pitch * own) * exp(-own * 13.0) + 0.22 * sin(TAU * 334.0 * pitch * own) * exp(-own * 18.0)) \
			* minf(own * 700.0, 1.0)


## A bubble that closes: a pure note that rises.
static func _add_bubble(samples: PackedFloat32Array, at: float, pitch: float, level: float, decay: float) -> void:
	var first: int = roundi(at * RATE)
	var phase: float = 0.0
	for i: int in clampi(roundi(6.0 / decay * RATE), 0, samples.size() - first):
		var t: float = i / RATE
		phase += pitch * (1.0 + 0.55 * (1.0 - exp(-t * decay * 1.2))) / RATE
		samples[first + i] += sin(TAU * phase) * level * exp(-t * decay) * minf(t * 500.0, 1.0)


## What holds and slips: knocks from one second to another, so many in each one at its beginning and at its middle.
## fades: how much softer the last ones are, from 0 to 1.
static func _add_slips(samples: PackedFloat32Array, key: int, from: float, to: float, rate: Vector2, fades: float) -> void:
	var rng: RandomNumberGenerator = _random(key)
	var at: float = from
	while at < to:
		var part: float = (at - from) / (to - from)
		samples[roundi(at * RATE)] += rng.randf_range(0.5, 1.0) * (1.0 - part * part * fades)
		at += rng.randf_range(0.75, 1.25) / lerpf(rate.x, rate.y, sin(PI * part))


## Noise whose brightness changes with the time: of gives how far up it goes, in Hz.
static func _add_wind(samples: PackedFloat32Array, key: int, of: Callable) -> void:
	var rng: RandomNumberGenerator = _random(key)
	var first: float = 0.0
	var second: float = 0.0
	for i: int in samples.size():
		var part: float = 1.0 - exp(-TAU * (of.call(i / RATE) as float) / RATE)
		first += (rng.randf_range(-1.0, 1.0) - first) * part
		second += (first - second) * part
		samples[i] += second * 0.5 / sqrt(part)


## All of it through some modes of the metal: pitch, how long it rings and how loud.
static func _ring(samples: PackedFloat32Array, modes: Array[Vector3]) -> void:
	# A knock with nothing sharp in it.
	var dry: PackedFloat32Array = filtered(samples, Filter.LOW, 1300.0, 0.707, 1)
	samples.fill(0.0)
	for mode: Vector3 in modes:
		var wet: PackedFloat32Array = filtered(dry, Filter.BAND, mode.x, mode.y, 1)
		for i: int in samples.size():
			samples[i] += wet[i] * mode.z
	_level(samples, 1.0)


static func _level(samples: PackedFloat32Array, peak: float) -> void:
	var most: float = 0.0001
	for sample: float in samples:
		most = maxf(most, absf(sample))
	for i: int in samples.size():
		samples[i] *= peak / most


## Noise between two pitches, as loud as any other on average. goes_round: it has no seam, as what
## filters it has already heard the whole turn before.
static func _band(count: int, key: int, from: float, to: float, goes_round: bool = false) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = _random(key)
	var noise: PackedFloat32Array = []
	noise.resize(count)
	for i: int in count:
		noise[i] = rng.randf_range(-1.0, 1.0)
	var turns: int = 2 if goes_round else 1
	for q: float in [0.541, 1.307] as Array[float]:
		noise = filtered(filtered(noise, Filter.HIGH, from, q, turns), Filter.LOW, to, q, turns)
	var energy: float = 0.0
	for sample: float in noise:
		energy += sample * sample
	var gain: float = 0.3 / sqrt(energy / count)
	for i: int in count:
		noise[i] *= gain
	return noise


## The usual one of two poles. turns: how many times it goes over it; only the last one stays.
static func filtered(samples: PackedFloat32Array, kind: Filter, hz: float, q: float, turns: int) -> PackedFloat32Array:
	var angle: float = TAU * hz / RATE
	var alpha: float = sin(angle) / (2.0 * q)
	var side: float = {Filter.LOW: (1.0 - cos(angle)) / 2.0, Filter.HIGH: (1.0 + cos(angle)) / 2.0, Filter.BAND: alpha}[kind]
	var middle: float = {Filter.LOW: 2.0 * side, Filter.HIGH: -2.0 * side, Filter.BAND: 0.0}[kind]
	var last: float = -side if kind == Filter.BAND else side
	var whole: float = 1.0 + alpha
	var before: Vector2 = Vector2.ZERO
	var out: Vector2 = Vector2.ZERO
	var made: PackedFloat32Array = []
	made.resize(samples.size())
	for turn: int in turns:
		for i: int in samples.size():
			var value: float = (side * samples[i] + middle * before.x + last * before.y
					+ 2.0 * cos(angle) * out.x - (1.0 - alpha) * out.y) / whole
			before = Vector2(samples[i], before.x)
			out = Vector2(value, out.x)
			made[i] = value
	return made


static func _random(key: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = key
	return rng
