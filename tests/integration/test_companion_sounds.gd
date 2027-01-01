extends StationCase
## What Nexo says, in the whole game: each thing with its own sound, from where it is, and not too often.

var _friend: Companion
var _sounds: CompanionSounds
var _voice: AudioStreamPlayer3D


func test_each_thing_has_its_call() -> void:
	await _start()
	check(_is_saying(&"hello"), "it greets: %s" % _said())
	var behind: Vector3 = _player.global_position + Vector3(0.0, 1.0, 5.0)
	for about: Array in [[&"ask", func() -> void: _friend.mood_changed.emit(&"curious")],
			[&"happy", func() -> void: _friend.mood_changed.emit(&"happy")],
			[&"scared", func() -> void: _friend.mood_changed.emit(&"scared")],
			[&"sleepy", func() -> void: _friend.mood_changed.emit(&"sleepy")],
			[&"near", func() -> void: _friend.warned.emit(behind, &"drone")],
			[&"far", func() -> void: _friend.warned.emit(behind + Vector3(0.0, 0.0, 20.0), &"drone")],
			[&"here", func() -> void: _friend.showed.emit(&"door")],
			[&"proud", func() -> void: _friend.fetched.emit()],
			[&"happy", func() -> void: _friend.bond_grew.emit(2)]] as Array[Array]:
		_forget()
		(about[1] as Callable).call()
		check(_is_saying(about[0]), "%s: %s" % [about[0], _said()])
		check(_voice.global_position.distance_to(_friend.global_position) < 0.3, "from where it is")
		check_eq(_voice.bus, AudioMix.EFFECTS, "which the voices of the story lower")
	_forget()
	_friend.mood_changed.emit(&"calm")
	check(not _voice.playing, "calm, it says nothing")
	await _stop()


func test_it_says_little() -> void:
	await _start()
	_forget()
	check(_sounds.say(&"far"), "one")
	for what: StringName in CompanionSounds.CALLS:
		check(not _sounds.say(what), "and not %s right after" % what)
	_sounds.set("_clock", _sounds.get("_clock") + CompanionSounds.GAP + 0.1)
	check(_sounds.say(&"scared"), "later")
	_sounds.set("_clock", _sounds.get("_clock") + CompanionSounds.GAP + 0.1)
	check(not _sounds.say(&"scared"), "not the same so soon")
	_forget()
	_calm_enemy()
	for what: StringName in [&"ask", &"happy", &"sleepy"] as Array[StringName]:
		check(not _sounds.say(what), "in a fight it does not chat: %s" % what)
	check(_sounds.say(&"near"), "it warns")
	await _stop()


func test_it_does_not_repeat_itself() -> void:
	await _start()
	for what: StringName in CompanionSounds.CALLS:
		var last: AudioStream = null
		var heard: Dictionary[AudioStream, bool] = {}
		for i: int in 24:
			_forget()
			check(_sounds.say(what), what)
			check(_voice.stream != last, "%s twice" % what)
			last = _voice.stream
			heard[last] = true
		check_eq(heard.size(), (CompanionSounds.CALLS[what]["of"] as Array).size(), "all of %s" % what)
	await _stop()


## They draw from the same numbers, and what Nexo says must not change where a drone flies.
func test_it_does_not_change_the_luck_of_the_enemies() -> void:
	await _start()
	_forget()
	seed(5)
	var next: int = randi()
	seed(5)
	check(_sounds.say(&"scared"), "it says something")
	check_eq(randi(), next, "the next number is the same")
	await _stop()


func test_its_fins_are_heard_while_it_is_there() -> void:
	await _start()
	var fins: AudioStreamPlayer3D = _sounds.get("_fins")
	await _ticks(60)
	check(fins.playing and fins.stream == SoundBank.sound(CompanionSounds.FINS), "they hum")
	check(fins.global_position.distance_to(_friend.global_position) < 0.5, "with it")
	check(fins.max_db <= CompanionSounds.FINS_DB, "hardly, however close")
	Settings.data.companion = false
	Settings.apply()
	await _ticks(60)
	check(not fins.playing, "it is at home")
	await _stop()


func test_it_is_sad_when_they_fall_and_only_if_it_was_there() -> void:
	await _start()
	_forget()
	_session.game_over.emit(0, 0)
	check(not _voice.playing, "the blow first")
	await _ticks(75)
	check(_is_saying(&"sad"), "then, it")
	_sounds.stop_all()
	_forget()
	_session.game_over.emit(0, 0)
	await _ticks(75)
	check(not _voice.playing, "it was not there")
	await _stop()


func _start() -> void:
	await _setup()
	_friend = _main.get("companion")
	_sounds = _main.get_node("World/CompanionSounds")
	_voice = _sounds.get("_voice")
	_friend.set("_sights_left", 0)


func _stop() -> void:
	_friend = null
	_sounds = null
	_voice = null
	await _teardown()


func _forget() -> void:
	_session.clear_enemies()
	_voice.stop()
	_sounds.set("_said_at", -INF)
	(_sounds.get("_last") as Dictionary).clear()


func _is_saying(what: StringName) -> bool:
	return _voice.playing and (CompanionSounds.CALLS[what]["of"] as Array).any(func(kind: StringName) -> bool:
		return SoundBank.sound(kind) == _voice.stream)


func _said() -> String:
	return _voice.stream.resource_path.get_file() if _voice.playing else "nothing"
