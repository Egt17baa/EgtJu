extends TestCase


func test_every_sound_is_audible_and_does_not_clip() -> void:
	for kind: StringName in Synth.SECONDS:
		var samples: PackedFloat32Array = _samples(Synth.render(kind))
		check_near(samples.size(), Synth.SECONDS[kind] * Synth.RATES.get(kind, Synth.RATE), 1.0, "%s lasts" % kind)
		var peak: float = 0.0
		var energy: float = 0.0
		var sum: float = 0.0
		for sample: float in samples:
			peak = maxf(peak, absf(sample))
			energy += sample * sample
			sum += sample
		check(peak > 0.5 and peak < 0.95, "%s peaks at %.2f" % [kind, peak])
		check(sqrt(energy / samples.size()) > 0.03, "%s can be heard" % kind)
		check(absf(sum / samples.size()) < 0.05, "%s is centered" % kind)


func test_sounds_end_in_silence_and_the_loop_has_no_seam() -> void:
	for kind: StringName in Synth.SECONDS:
		var wav: AudioStreamWAV = Synth.render(kind)
		var samples: PackedFloat32Array = _samples(wav)
		var last: float = samples[samples.size() - 1]
		if kind in Synth.LOOPS:
			check_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD)
			var largest: float = 0.0
			for i: int in range(1, samples.size()):
				largest = maxf(largest, absf(samples[i] - samples[i - 1]))
			check(absf(last - samples[0]) <= largest, "%s: the end meets the beginning" % kind)
		else:
			check_near(last, 0.0, 0.01, kind)
			check_near(samples[0], 0.0, 0.2, "%s starts without a click" % kind)


func _samples(wav: AudioStreamWAV) -> PackedFloat32Array:
	var samples: PackedFloat32Array = []
	var bytes: PackedByteArray = wav.data
	for i: int in bytes.size() / 2:
		samples.append(bytes.decode_s16(i * 2) / 32768.0)
	return samples
