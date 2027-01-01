extends TestCase
## The formulas, and the files that tools/bake_audio.gd made from them for the game.

## Of the interpolation, in samples.
const MIXER_DELAY: int = 2
## At each side of the seam of a loop, in samples.
const SEAM: int = 12
const BAKED: String = "res://assets/vortice/audio"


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


## Somebody talks over them, and what is said is between 300 Hz and 3 kHz.
func test_what_goes_on_in_a_walk_leaves_room_for_the_voices() -> void:
	for kind: StringName in [&"strain", &"drag", &"bees"] as Array[StringName]:
		var samples: PackedFloat32Array = _samples(Synth.render(kind))
		var part: float = _energy(SynthStory.filtered(SynthStory.filtered(samples, SynthStory.Filter.HIGH, 300.0, 0.707, 2),
				SynthStory.Filter.LOW, 3000.0, 0.707, 2)) / _energy(samples)
		check(part < 0.16, "%s: %.0f %% of it is there" % [kind, part * 100.0])


## It is heard for hours: short, with nothing sharp, and it goes up to ask and down to rest.
func test_the_voice_of_nexo_is_round() -> void:
	var size: int = 0
	for kind: StringName in Synth.SECONDS:
		if not String(kind).begins_with("nexo_"):
			continue
		var samples: PackedFloat32Array = _samples(Synth.render(kind))
		size += samples.size() * 2
		var part: float = _energy(SynthStory.filtered(samples, SynthStory.Filter.HIGH, 2000.0, 0.707, 2)) / _energy(samples)
		check(part < 0.05, "%s: %.1f %% of it is sharp" % [kind, part * 100.0])
		if kind == &"nexo_fins":
			continue
		check(Synth.SECONDS[kind] <= 0.9, "%s is short" % kind)
		var third: int = roundi(Synth.SECONDS[kind] * Synth.RATE / 3.0)
		var rise: float = _pitch(samples.slice(third * 2)) / _pitch(samples.slice(0, third))
		if kind.begins_with("nexo_ask"):
			check(rise > 1.15, "%s goes up: %.2f" % [kind, rise])
		elif kind.begins_with("nexo_sad") or kind.begins_with("nexo_sleepy"):
			check(rise < 0.9, "%s goes down: %.2f" % [kind, rise])
	check(size > 0 and size < 1000000, "%d bytes" % size)


func test_the_game_has_every_file_that_it_expects() -> void:
	var files: Array[StringName] = []
	for file: String in DirAccess.get_files_at(BAKED):
		if file.ends_with(".wav"):
			files.append(StringName(file.get_basename()))
	for list: Array in [files, SoundBank.BAKED.duplicate(), Synth.SECONDS.keys()] as Array[Array]:
		list.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
		check_eq(list, files, "run tools/bake_audio.gd")
	for kind: StringName in SoundBank.SAMPLES:
		check(ResourceLoader.exists(SoundBank.DEMO % kind), kind)
	for kind: StringName in SoundBank.TRACKS:
		check(ResourceLoader.exists(SoundBank.TRACK % kind), kind)


## As the game plays them, once compressed.
func test_the_files_sound_like_the_formulas() -> void:
	for kind: StringName in Synth.SECONDS:
		var wav: AudioStreamWAV = load(SoundBank.OWN % kind)
		check_eq(wav.format, AudioStreamWAV.FORMAT_QOA, "%s is compressed" % kind)
		check_eq(wav.loop_mode == AudioStreamWAV.LOOP_FORWARD, kind in Synth.LOOPS, "%s goes round" % kind)
		var original: PackedFloat32Array = _samples(Synth.render(kind))
		var turns: int = 2 if kind in Synth.LOOPS else 1
		# The pads start with a bit of their end.
		var played: PackedVector2Array = _play(wav, wav.loop_begin + original.size() * turns).slice(wav.loop_begin)
		var error: float = 0.0
		var energy: float = 0.0
		var seam: float = 0.0
		var inside: float = 0.0
		for i: int in played.size() - MIXER_DELAY:
			var expected: float = original[i % original.size()]
			var value: float = played[i + MIXER_DELAY].x
			error += pow(value - expected, 2.0)
			energy += expected * expected
			if i > 1:
				# How much it bends: a click is a sharp corner.
				var bend: float = absf(value - 2.0 * played[i + MIXER_DELAY - 1].x + played[i + MIXER_DELAY - 2].x)
				# The compression starts from nothing, so the first samples are the worst ones.
				if absi(i - original.size()) < SEAM:
					seam = maxf(seam, bend)
				elif i >= SEAM and i < original.size():
					inside = maxf(inside, bend)
		check(kind not in Synth.LOOPS or seam <= inside, "%s: no click at the seam, %.3f against %.3f" % [kind, seam, inside])
		# What is mostly noise loses more.
		check(error < energy * 0.06, "%s: %.1f dB of difference; run tools/bake_audio.gd" % [kind,
				10.0 * log(error / energy) / log(10.0)])


## From how many times it crosses the middle, where it is loud enough.
func _pitch(samples: PackedFloat32Array) -> float:
	var crossed: int = 0
	var loud: int = 0
	for i: int in range(1, samples.size()):
		if absf(samples[i]) + absf(samples[i - 1]) > 0.02:
			loud += 1
			crossed += int(signf(samples[i]) != signf(samples[i - 1]))
	return Synth.RATE * 0.5 * crossed / maxi(loud, 1)


func _energy(samples: PackedFloat32Array) -> float:
	var energy: float = 0.0
	for sample: float in samples:
		energy += sample * sample
	return energy


func _play(wav: AudioStreamWAV, count: int) -> PackedVector2Array:
	var playback: AudioStreamPlayback = wav.instantiate_playback()
	playback.start()
	return playback.mix_audio(AudioServer.get_mix_rate() / wav.mix_rate, count)


func _samples(wav: AudioStreamWAV) -> PackedFloat32Array:
	var samples: PackedFloat32Array = []
	var bytes: PackedByteArray = wav.data
	for i: int in bytes.size() / 2:
		samples.append(bytes.decode_s16(i * 2) / 32768.0)
	return samples
