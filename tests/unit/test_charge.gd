extends TestCase
## What the ear has to like for hours: see ChargeSounds.

const KINDS: Array[StringName] = [&"air", &"glass", &"magnet"]


## Warm, with nothing sharp: next to nothing where the ear is most delicate.
func test_the_charge_is_warm() -> void:
	for kind: StringName in KINDS:
		for part: String in ["bed", "swell", "warn"] as Array[String]:
			var name: StringName = StringName("%s_%s" % [part, kind])
			var samples: PackedFloat32Array = _samples(name)
			var warm: float = _energy(samples, 130.0, 650.0)
			check(_energy(samples, 2000.0, 5000.0) < warm - 24.0, "%s: %.1f dB of sharpness" % [name, _energy(samples, 2000.0, 5000.0) - warm])


## A warning that swells, and does not knock.
func test_the_warning_is_soft() -> void:
	for kind: StringName in KINDS:
		var samples: PackedFloat32Array = _samples(StringName("warn_%s" % kind))
		var most: float = 0.0
		for sample: float in samples:
			most = maxf(most, absf(sample))
		var first: int = 0
		while absf(samples[first]) < most * 0.1:
			first += 1
		var high: int = first
		while absf(samples[high]) < most * 0.8:
			high += 1
		check((high - first) / float(Synth.RATE) >= 0.015, "%s: %.0f ms" % [kind, (high - first) * 1000.0 / Synth.RATE])


## Many pieces at once are one swell, and no more than that.
func test_many_pieces_are_one_swell() -> void:
	check_eq(ChargeSounds.swell_of(0.0), 0.0)
	var before: float = 0.0
	for pieces: float in [1.0, 3.0, 8.0, 24.0, 100.0] as Array[float]:
		var level: float = ChargeSounds.swell_of(pieces)
		check(level > before and level <= 1.0, "%.0f pieces: %.2f" % [pieces, level])
		before = level
	check(ChargeSounds.swell_of(1.0) > 0.2, "one is noticed")
	check(ChargeSounds.swell_of(24.0) < 1.35 * ChargeSounds.swell_of(4.0), "and a crowd is not much more than a few")


func test_the_warning_hurries_but_does_not_rattle() -> void:
	check(ChargeSounds.WARNING_SECONDS.x > ChargeSounds.WARNING_SECONDS.y and ChargeSounds.WARNING_SECONDS.y >= 0.3,
			"at most three in a second")


func _samples(kind: StringName) -> PackedFloat32Array:
	var data: PackedByteArray = Synth.render(kind).data
	var samples: PackedFloat32Array = []
	@warning_ignore("integer_division")
	samples.resize(data.size() / 2)
	for i: int in samples.size():
		samples[i] = data.decode_s16(i * 2) / 32768.0
	return samples


func _energy(samples: PackedFloat32Array, from: float, to: float) -> float:
	var some: PackedFloat32Array = samples
	for i: int in 2:
		some = SynthStory.filtered(SynthStory.filtered(some, SynthStory.Filter.HIGH, from, 0.707, 1), SynthStory.Filter.LOW, to, 0.707, 1)
	var sum: float = 0.0
	for sample: float in some:
		sum += sample * sample
	return 10.0 * log(maxf(sum, 1e-9)) / log(10.0)
