extends TestCase
## Rooms, walls and distances.

const PLACES: Array[StringName] = [&"Dock", &"CargoDeck", &"Reactor", &"Hangar", &"Yard", &"Plaza", &"Beach", &"Outside"]


func test_each_place_has_a_character() -> void:
	var seen: Dictionary[String, StringName] = {}
	for place: StringName in PLACES:
		check(Rooms.KINDS.has(place), "%s is known" % place)
		check(AudioDirector.PLACES.has(place), "%s has air, or none" % place)
		var room: Rooms.Room = Rooms.of(place)
		check(room.first_ms >= 20.0 and room.first_ms <= 500.0, "%s: an echo that the engine can make" % place)
		if not Rooms.is_airless(place):
			var how: String = "%s %s %s %s" % [room.size, room.damping, room.first_ms, room.thin]
			check(not seen.has(how), "%s is like %s" % [place, seen.get(how, &"")])
			seen[how] = place
	check(Rooms.of(&"Hangar").size > Rooms.of(&"Dock").size, "the largest")
	check(Rooms.of(&"Hangar").first_ms > Rooms.of(&"CargoDeck").first_ms, "whose walls are the furthest")
	check(Rooms.of(&"Plaza").damping > Rooms.of(&"Dock").damping, "earth and cloth against metal")
	check(Rooms.is_airless(&"Beach") and Rooms.is_airless(&"Outside") and not Rooms.is_airless(&"Dock"), "where there is air")


## The filter of the engine takes away less the louder the voice is there: what is asked for is what comes out.
func test_a_dull_voice_is_as_dull_near_as_far() -> void:
	for gain_db: float in [-30.0, -12.0, -6.0, -3.0] as Array[float]:
		var filter_db: float = Hearing.filter_for(-16.0, gain_db)
		check(filter_db <= 0.0 and filter_db >= Hearing.MOST_FILTER_DB, "what the engine takes")
		check_near(2.0 * (1.0 - db_to_linear(gain_db)) * filter_db, -16.0, 0.01, "at %.0f dB" % gain_db)
	check_eq(Hearing.filter_for(-16.0, 0.0), Hearing.MOST_FILTER_DB, "at its loudest it is as it is")
	check_eq(Hearing.filter_for(0.0, -6.0), 0.0, "clear")


func test_how_far_each_kind_goes() -> void:
	check(Hearing.reach(&"explosion") > Hearing.reach(&"impact") and Hearing.reach(&"clink") < Hearing.reach(&"impact"), "the bigger, the further")
	for kind: StringName in Hearing.REACH:
		check(kind in SoundBank.BAKED or kind in SoundBank.SAMPLES, "%s exists" % kind)


## Nothing of the robot comes near what happens in a fight, whatever it carries and wherever it walks.
func test_the_robot_is_discreet() -> void:
	SoundBank.start()
	SoundBank.finish()
	var blow: float = _loudness(&"impact") + AudioDirector.IMPACT_DB
	for load_ratio: float in [0.0, 0.5, 1.0, 1.4] as Array[float]:
		var weight: float = _loudness(&"land") + RobotSounds.weight_db(1.0, load_ratio)
		check(weight <= blow - 14.0, "the weight, with %.1f: %.1f against %.1f" % [load_ratio, weight, blow])
	for place: StringName in RobotSounds.FLOORS:
		var step: StringName = RobotSounds.FLOORS[place][0]
		var level: float = _loudness(step) + RobotSounds.STEP_DB.y + (RobotSounds.FLOORS[place][2] as float)
		check(level <= blow - 14.0, "%s: %.1f against %.1f" % [step, level, blow])
	check(_loudness(&"servo_turn") + RobotSounds.TURN_DB.y <= blow - 14.0, "the hip")
	check(_loudness(&"servo_stop") + RobotSounds.STOP_DB <= blow - 14.0, "the brake")
	for place: StringName in PLACES:
		check(RobotSounds.FLOORS.has(place), "%s has a floor" % place)


func test_every_machine_can_sound() -> void:
	for place: StringName in PLACES:
		if place == &"Outside":
			# Only cutscenes happen there.
			continue
		var sources: Dictionary = MachineSounds.PLACES[place]
		check(sources.size() >= 2 and sources.size() <= 4, "%s: %d" % [place, sources.size()])
		for id: StringName in sources:
			var about: Dictionary = sources[id]
			check(about["kind"] in SoundBank.BAKED, "%s of %s" % [id, place])
			check((about["db"] as float) <= -9.0, "quiet")
			check(about.has("gap") != (about["kind"] in Synth.LOOPS), "it goes round, or it comes now and then")


## The loudest 50 ms, in dB.
func _loudness(kind: StringName) -> float:
	var stream: AudioStreamWAV = SoundBank.sound(kind)
	var played: AudioStreamPlayback = stream.instantiate_playback()
	played.start()
	var most: float = 0.0
	var count: int = roundi(AudioServer.get_mix_rate() * 0.05)
	for i: int in ceili(stream.get_length() / 0.05):
		var energy: float = 0.0
		for frame: Vector2 in played.mix_audio(1.0, count):
			energy += (frame.x * frame.x + frame.y * frame.y) * 0.5
		most = maxf(most, energy / count)
	return 10.0 * log(maxf(most, 1e-9)) / log(10.0)
