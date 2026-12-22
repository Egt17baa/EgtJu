extends TestCase


func test_every_sound_is_audible_short_and_does_not_clip() -> void:
	for kind: StringName in Synth.SECONDS:
		var samples: PackedFloat32Array = _samples(Synth.render(kind))
		check(samples.size() > Synth.RATE / 10, "%s has samples" % kind)
		check(samples.size() < Synth.RATE * 3, "%s is short" % kind)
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
		if kind == Synth.LOOP:
			check_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD)
			var step: float = absf(samples[1] - samples[0])
			check(absf(last - samples[0]) < step * 3.0 + 0.01, "the end meets the beginning")
		else:
			check_near(last, 0.0, 0.01, kind)
			check_near(samples[0], 0.0, 0.2, "%s starts without a click" % kind)


func _samples(wav: AudioStreamWAV) -> PackedFloat32Array:
	var samples: PackedFloat32Array = []
	var bytes: PackedByteArray = wav.data
	for i: int in bytes.size() / 2:
		samples.append(bytes.decode_s16(i * 2) / 32768.0)
	return samples
