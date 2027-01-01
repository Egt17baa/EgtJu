extends TestCase
## The recordings against the story, and how they are heard: at the pace of their text, one at a time, and only
## while their line is on the screen.

## Nobody says them: a silence, and what the credits tell in writing.
const UNSAID: Array[String] = ["...", "Modo infinito desbloqueado."]
const LONG: String = "Buenos días, VEGA-7. Soy ECO. Digamos que soy la asistente de la estación."
const SHORT: String = "Con lo bien que íbamos."

var _box: BarkBox
var _speech: Speech


func test_every_line_has_its_recording_in_both_languages() -> void:
	var lines: Dictionary[String, StringName] = _lines()
	check(lines.size() > 340, "%d lines" % lines.size())
	for language: String in Texts.LANGUAGES:
		_speak(language)
		var used: Dictionary[String, bool] = {}
		for text: String in lines:
			var speaker: StringName = lines[text]
			var seconds: float = VoiceBank.seconds(speaker, text)
			check_eq(seconds > 0.0, text not in UNSAID, "%s, %s: %s" % [language, speaker, text])
			used[VoiceBank.id_of(speaker, Texts.of(text))] = true
		var files: PackedStringArray = []
		for file: String in ResourceLoader.list_directory("res://assets/voices/%s" % language):
			if file.ends_with(".ogg"):
				files.append(file.get_basename())
		var lengths: Dictionary = Texts.read(VoiceBank.LENGTHS)[language]
		check_eq(files.size(), lengths.size(), "as many files as lengths: run tools/list_voices.py")
		for id: String in files:
			# "voice" and the ones that are said twice have one each too.
			check(used.has(id) or id.begins_with("voice_"), "%s/%s: nobody says it" % [language, id])
			var stream: AudioStream = ResourceLoader.load(VoiceBank.FOLDER % [language, id], "", ResourceLoader.CACHE_MODE_IGNORE)
			check_near(stream.get_length(), lengths.get(id, 0.0), 0.02, "%s/%s: run tools/list_voices.py" % [language, id])
	_speak("es")


func test_the_text_goes_with_its_voice() -> void:
	var text: String = "Hola. ¿Y tú, quién eres?"
	var pace: PackedFloat32Array = VoiceBank.pace(text, 3.0)
	check_eq(pace.size(), text.length())
	check_near(pace[-1], 3.0, 0.0001, "the last letter comes with the last word")
	for i: int in range(1, pace.size()):
		check(pace[i] > pace[i - 1], "one after another")
	check(pace[5] - pace[4] > 3.0 * (pace[1] - pace[0]), "it waits after a stop")


func test_a_line_stays_until_its_voice_is_over() -> void:
	for language: String in Texts.LANGUAGES:
		_speak(language)
		var count: int = 0
		for text: String in _lines():
			var speaker: StringName = _lines_cache[text]
			var seconds: float = VoiceBank.seconds(speaker, text)
			check(BarkBox.seconds_for(speaker, text) >= seconds + (VoiceBank.REST if seconds > 0.0 else 0.0), text)
			count += int(BarkBox.seconds_for(speaker, text) == seconds + VoiceBank.REST)
		check(count > 5, "for some of them it is longer than to read it: %d" % count)
	_speak("es")


func test_the_guardian_is_slower() -> void:
	var length: float = (Texts.read(VoiceBank.LENGTHS)["es"] as Dictionary)[VoiceBank.id_of(&"guardian", "NO... PASA... NADIE.")]
	check_near(VoiceBank.seconds(&"guardian", "NO... PASA... NADIE."), length / VoiceBank.SPEEDS[&"guardian"], 0.001)


func test_it_says_what_is_on_the_screen() -> void:
	await _setup()
	_box.say(&"eco", LONG)
	check(_speech.is_voiced, "it has its voice")
	check(_player().playing, "from the first letter")
	check_near(_player().stream.get_length(), VoiceBank.seconds(&"eco", LONG), 0.02, "its own")
	check_eq(_player().bus, AudioMix.RADIO, "through the loudspeakers")
	await _frames(20)
	check(_babblers().all(func(one: AudioStreamPlayer) -> bool: return not one.playing), "and no syllables")
	check(_box.is_typing() and _label().visible_characters > 3, "the text is coming")
	_teardown()


## At once: a few hundredths, so that it does not click.
func test_the_voice_goes_with_its_line() -> void:
	await _setup()
	_box.say(&"eco", LONG)
	await _frames(5)
	_box.clear()
	await _frames(5)
	check(not _player().playing and not _speech.is_voiced and not _speech.is_heard(), "silence")
	_teardown()


func test_two_voices_are_never_heard_together() -> void:
	await _setup()
	_box.say(&"eco", LONG)
	await _frames(5)
	var before: AudioStream = _player().stream
	_box.interrupt(&"eco", SHORT)
	check_eq(_player().stream, before, "the one before is still going away")
	await _frames(5)
	check(_player().playing and _player().stream != before, "and then comes the other")
	check_eq(_speech.find_children("*", "AudioStreamPlayer", true, false).filter(
			func(one: AudioStreamPlayer) -> bool: return one.playing).size(), 1)
	_teardown()


## The voice may end by itself in the hundredths that it has to go away.
func test_no_line_is_lost_at_the_end_of_another() -> void:
	await _setup()
	_box.say(&"eco", LONG)
	await _frames(5)
	var before: AudioStream = _player().stream
	_box.interrupt(&"eco", SHORT)
	_player().stop()
	await _frames(3)
	check(_player().playing and _player().stream != before, "the other is heard")
	_teardown()


func test_whoever_waits_does_it_until_the_voice_is_over() -> void:
	await _setup()
	_box.say(&"eco", LONG)
	_box.say(&"eco", SHORT)
	var frames: int = 0
	while _box.is_showing(LONG) and frames < 1000:
		await tree.process_frame
		frames += 1
	check(frames / 60.0 >= VoiceBank.seconds(&"eco", LONG) + VoiceBank.REST - 0.05, "%d frames" % frames)
	check(_box.is_showing(SHORT), "and then it is its turn")
	_teardown()


func test_a_line_without_a_recording_has_its_syllables() -> void:
	await _setup()
	_box.say(&"eco", "Una línea que nadie ha grabado todavía.")
	check(not _speech.is_voiced, "no voice")
	await _until(func() -> bool: return _babblers().any(func(one: AudioStreamPlayer) -> bool: return one.playing), 120)
	check(_babblers().any(func(one: AudioStreamPlayer) -> bool: return one.playing), "but it is heard")
	_teardown()


## The line on the screen goes on as it was; the next one is in the other language.
func test_changing_the_language_in_the_middle() -> void:
	await _setup()
	_box.say(&"eco", LONG)
	_box.say(&"eco", SHORT)
	await _frames(5)
	var voice: AudioStream = _player().stream
	_speak("en")
	await _frames(5)
	check_eq(_label().text, LONG)
	check(_player().playing and _player().stream == voice, "the same voice")
	await _until(func() -> bool: return _box.is_showing(SHORT), 1000)
	check_eq(_label().text, Texts.of(SHORT))
	check(_label().text != SHORT, "in English")
	await _frames(5)
	check_near(_player().stream.get_length(), VoiceBank.seconds(&"eco", SHORT), 0.02, "and its voice")
	_teardown()
	_speak("es")


func test_without_volume_everything_takes_the_same() -> void:
	await _setup()
	var before: float = BarkBox.seconds_for(&"eco", LONG)
	Settings.data.voice_volume = 0.0
	Settings.apply()
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(AudioMix.VOICE)), "not a sound")
	check_eq(BarkBox.seconds_for(&"eco", LONG), before)
	_box.say(&"eco", LONG)
	await _frames(20)
	check(_box.is_typing(), "and it is written at the same pace")
	_teardown()


## Every way through goes into the one of the voices, whose volume is in the settings.
func test_where_each_one_is_heard() -> void:
	await _setup()
	for speaker: StringName in Speech.BUSES:
		var bus: int = AudioServer.get_bus_index(_speech.bus_of(speaker))
		check(bus != -1 and AudioServer.get_bus_send(bus) == AudioMix.VOICE, speaker)
	check_eq(_speech.bus_of(&"voice"), _speech.bus_of(&"eco"), "nothing tells them apart")
	check_eq(_speech.bus_of(&"vega"), AudioMix.VOICE, "as it is")
	_speech.muffled.assign([&"eco"])
	check_eq(_speech.bus_of(&"eco"), AudioMix.COVERED)
	_teardown()


func test_of_what_came_too_late_only_the_story_is_said() -> void:
	await _setup()
	for line: Array in [[&"eco", LONG], [&"eco", SHORT], [&"log", "Registro 203. Ingeniera Ibarra."], [&"sentinel", "DISCULPE."]] as Array[Array]:
		_box.say(line[0], line[1])
	_box.drop_chatter()
	check(_box.is_showing(LONG), "what has begun goes on")
	check_eq(_box.waiting(), 1, "and the recording waits")
	_teardown()


var _lines_cache: Dictionary[String, StringName] = {}


func _lines() -> Dictionary[String, StringName]:
	if _lines_cache.is_empty():
		_collect(Texts.read(Texts.STORY_PATH % "es"))
	return _lines_cache


func _collect(value: Variant) -> void:
	if value is Dictionary:
		if value.has("speaker") and value.has("text"):
			_lines_cache[value["text"]] = StringName(value["speaker"] as String)
		if value.has("intro"):
			# The training: only ECO talks.
			_lines_cache[value["intro"]] = &"eco"
			_lines_cache[value["done"]] = &"eco"
		for one: Variant in (value as Dictionary).values():
			_collect(one)
	elif value is Array:
		for one: Variant in value as Array:
			_collect(one)


func _speak(language: String) -> void:
	Settings.data.language = language
	Settings.apply()


func _setup() -> void:
	AudioMix.build()
	SoundBank.start()
	SoundBank.finish()
	_box = BarkBox.new()
	_box.story = DialogueScript.load_default()
	_speech = Speech.new()
	tree.root.add_child(_box)
	tree.root.add_child(_speech)
	_speech.listen(_box)
	await tree.process_frame


func _teardown() -> void:
	_box.free()
	_speech.free()
	Settings.data = SettingsData.new()
	Settings.apply()


func _player() -> AudioStreamPlayer:
	return _speech.get("_voice")


func _babblers() -> Array:
	return _speech.get("_players")


func _label() -> Label:
	return _box.get("_text")


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame


func _until(condition: Callable, most: int) -> void:
	for i: int in most:
		if condition.call():
			return
		await tree.process_frame
