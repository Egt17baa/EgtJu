extends TestCase
## The tables of the sound against the script of the story, which are written apart.

var _story: DialogueScript = CampaignModel.new().story


func test_every_step_has_a_mood_and_nothing_else_does() -> void:
	var ids: Array[StringName] = []
	for step: Dictionary in _story.steps:
		ids.append(step["id"])
	for id: StringName in ids:
		check(Score.STEPS.has(id), "%s has music" % id)
	for table: Dictionary in [Score.STEPS, Score.WAVES, Score.CLEARED] as Array[Dictionary]:
		for id: StringName in table:
			check(id in ids, "%s is in the story" % id)


func test_every_shot_of_the_tables_exists() -> void:
	var shots: Array[StringName] = []
	for step: Dictionary in _story.steps:
		for shot: Dictionary in step.get("shots", []) as Array:
			shots.append(StringName("%s/%s" % [step["id"], shot["id"]]))
	for table: Dictionary in [Score.SHOTS, Score.SHOT_SOUNDS, Score.CORE] as Array[Dictionary]:
		for place: StringName in table:
			check(place in shots, "%s is in the story" % place)


func test_every_circle_of_the_tables_exists() -> void:
	var circles: Array[StringName] = []
	for step: Dictionary in _story.steps:
		for i: int in (step.get("marks", []) as Array).size():
			circles.append(StringName("%s/%d" % [step["id"], i]))
	for circle: StringName in Score.MARK_SOUNDS:
		check(circle in circles, "%s is in the story" % circle)


func test_every_wave_of_a_combat_has_a_mood() -> void:
	for step: Dictionary in _story.steps:
		if step["type"] != &"combat":
			continue
		check(Score.CLEARED.has(step["id"]), "%s ends" % step["id"])
		var later: int = (step["waves"] as Array).size() - 1 if not step.has("boss") else 2
		check_eq((Score.WAVES.get(step["id"], []) as Array).size(), later, step["id"])


func test_everything_that_is_named_can_sound() -> void:
	var moods: Array = Score.STEPS.values() + Score.CLEARED.values() + Score.SHOTS.values() + Score.ENDLESS.values()
	for later: Array in Score.WAVES.values():
		moods += later
	for mood: StringName in moods:
		check(Score.MOODS.has(mood), "mood %s" % mood)
	for mood: StringName in Score.MOODS:
		for layer: StringName in Score.MOODS[mood]["mix"]:
			check(Score.LAYERS.has(layer), "layer %s" % layer)
	for layer: StringName in Score.LAYERS:
		_check_sound(Score.LAYERS[layer]["stream"], true)
	for about: Array in Score.SHOT_SOUNDS.values() + Score.ACT_SOUNDS.values() + Score.MARK_SOUNDS.values():
		_check_sound(about[0], false)
	var acts: Array = []
	for place: Dictionary in StoryCheck.NAMES.values():
		acts.append_array(place["acts"])
	for act: StringName in Score.ACT_SOUNDS:
		check(String(act) in acts, "%s happens somewhere" % act)
	for voice: Dictionary in Speech.VOICES.values():
		_check_sound(voice["sound"], false)


func test_everyone_who_speaks_has_a_voice() -> void:
	for step: Dictionary in _story.steps:
		for key: String in ["shots", "lines", "barks"] as Array[String]:
			for line: Dictionary in step.get(key, []) as Array:
				if line.has("speaker"):
					check(not Speech.profile(line["speaker"]).is_empty(), "%s speaks" % line["speaker"])
		for mark: Dictionary in step.get("marks", []) as Array:
			for line: Dictionary in mark["barks"] as Array:
				check(not Speech.profile(line["speaker"]).is_empty(), "%s speaks" % line["speaker"])


## Where the story asks or lets go, the music leaves.
func test_the_questions_have_no_music() -> void:
	for id: StringName in [&"farewell", &"farewell_after", &"suspicion", &"suspicion_after",
			&"seat", &"seat_after", &"name"] as Array[StringName]:
		check_eq(Score.STEPS[id], &"hush", id)
	check_eq(Score.CLEARED[&"cargo_2"], &"hush", "she is heard alone")
	check_eq(Score.STEPS[&"truce"], &"alone")
	check_eq(Score.STEPS[&"release_run"], Score.STEPS[&"ending_release"], "the same escape")


## They are told apart without reading who talks, and all of them are recordings.
func test_the_people_of_the_station_are_told_apart() -> void:
	var voices: Array[StringName] = [&"ibarra", &"berrocal", &"odile", &"lito", &"nela"]
	for voice: StringName in voices:
		check_eq(NeonTheme.speaker_color(voice), NeonTheme.speaker_color(&"log"), "%s: a recording" % voice)
		check_eq(NeonTheme.speaker_font(voice), NeonTheme.speaker_font(&"ibarra"), "%s: not a robot" % voice)
		for other: StringName in voices:
			if other != voice:
				var ratio: float = (Speech.profile(voice)["pitch"] as float) / (Speech.profile(other)["pitch"] as float)
				check(absf(12.0 * log(ratio) / log(2.0)) >= 1.9, "%s and %s: %.1f semitones" % [voice, other, absf(12.0 * log(ratio) / log(2.0))])


## The end of the story depends on it.
func test_the_voice_of_meridiano_is_that_of_eco() -> void:
	check_eq(Speech.profile(&"voice"), Speech.profile(&"eco"))
	var line: String = "Buenos días, VEGA-4. Digamos que soy la asistente de la estación."
	for i: int in line.length():
		check_eq(Speech.melody(&"voice", line, i), Speech.melody(&"eco", line, i))
	check_eq(Score.motif_for(&"voice", line), Score.motif_for(&"eco", "Buenos días, VEGA-7."))
	check_eq(Score.SHOTS[&"epilogue/black_hole_close"], Score.STEPS[&"hello"], "with the same music")
	check(Speech.profile(&"vega_4") != Speech.profile(&"vega"), "but each VEGA is another")


func test_the_greeting_belongs_to_whom_it_belongs() -> void:
	check_eq(Score.motif_for(&"eco", "Cuando pases por la ventana... dame los buenos días."), &"motif")
	check_eq(Score.motif_for(&"vega", "BUENOS DÍAS, ECO."), &"motif_home", "answered")
	check_eq(Score.motif_for(&"ibarra", "Esta mañana me ha dado los buenos días."), &"", "she only tells it")
	check_eq(Score.motif_for(&"eco", "¿Seguimos?"), &"")


func test_a_question_goes_up_and_a_sentence_goes_down() -> void:
	var question: String = "¿No te acuerdas de nada?"
	check(Speech.melody(&"eco", question, question.length() - 2) > Speech.melody(&"eco", question, 2) + 2.0, "up")
	var sentence: String = "Se acaba la pena."
	check(Speech.melody(&"eco", sentence, 15) < Speech.melody(&"eco", sentence, 1), "down")


func test_the_endless_mode_grows() -> void:
	check_eq(Score.endless(1), &"fight_1")
	check_eq(Score.endless(4), &"fight_2")
	check_eq(Score.endless(99), &"boss_3")


func _check_sound(kind: StringName, is_music: bool) -> void:
	check(kind in SoundBank.BAKED or kind in SoundBank.SAMPLES or (is_music and kind in SoundBank.TRACKS),
			"%s exists" % kind)
