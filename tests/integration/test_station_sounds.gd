extends TestCase
## The place itself: its machines, its walls, its floor and its silences, and the robot that walks it.

const PLACES: Array[StringName] = [&"dock", &"cargo_deck", &"reactor", &"hangar", &"yard", &"plaza", &"beach"]

var _record_path: String = "user://test_station_sounds_%d.cfg" % OS.get_process_id()
var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _audio: AudioDirector
var _camera: Camera3D


func test_the_machines_are_where_they_can_be_seen() -> void:
	await _setup()
	for place: StringName in PLACES:
		_session.cross_to(place)
		var sources: Array = _audio.machines.get("_sources")
		check(sources.size() >= 2, "%s has some" % place)
		for source: MachineSounds.Source in sources:
			_camera.global_position = source.player.global_position + Vector3(0, 0, 3)
			source.wait = 0.0
			await _frames(4)
			check(source.player.playing, "%s of %s is heard from here" % [source.id, place])
			_camera.global_position = source.player.global_position + Vector3(0, MachineSounds.HEARD + 1.0, 0)
			await _frames(3)
			check(not source.player.playing, "and not from there")
	_teardown()


## Its own body is no wall for what a machine sounds like: from in front of it, it is heard clear.
func test_no_machine_is_behind_its_own_body() -> void:
	await _setup()
	for place: StringName in PLACES:
		_session.cross_to(place)
		await _frames(3)
		for source: MachineSounds.Source in _audio.machines.get("_sources") as Array:
			var at: Vector3 = source.player.global_position
			var clear: int = 0
			for i: int in 16:
				_camera.global_position = Vector3(at.x, 1.7, at.z) + Vector3.BACK.rotated(Vector3.UP, i * TAU / 8.0) * (5.0 if i < 8 else 11.0)
				_audio.set("_has_air", true)
				_audio.call("_dull", source.player)
				clear += 1 if source.player.attenuation_filter_db > -0.1 else 0
			check(clear >= 3, "%s of %s: clear from %d of 16 points" % [source.id, place, clear])
	_teardown()


func test_the_station_tells_how_much_they_work() -> void:
	await _setup()
	_audio.set_system(&"reactor", 0.0)
	_session.cross_to(&"reactor")
	var turbine: MachineSounds.Source = _source(&"turbine")
	_camera.global_position = turbine.player.global_position + Vector3(0, 0, 3)
	await _frames(5)
	check(not turbine.player.playing, "it was told before anyone came")
	_audio.set_system(&"reactor", 1.0)
	await _frames(45)
	check(turbine.level > 0.4 and turbine.level < 0.6, "half way: %.2f" % turbine.level)
	check(turbine.player.playing, "it starts")
	await _frames(90)
	var usual: Vector2 = Vector2(turbine.player.volume_db, turbine.player.pitch_scale)
	check_eq(turbine.level, 1.0)
	_audio.set_system(&"reactor/turbine", 2.0)
	await _frames(95)
	check_near(turbine.player.volume_db, usual.x + MachineSounds.POWERED_DB, 0.2, "stronger")
	check_near(turbine.player.pitch_scale, usual.y * MachineSounds.PITCH.z, 0.01, "and higher")
	check_eq(_source(&"cooling").level, 1.0, "only that one")
	_audio.set_system(&"reactor", 0.0)
	await _frames(95)
	check(not turbine.player.playing, "stopped, along with all of them")
	_session.restart()
	check_eq(turbine.wanted, 1.0, "another run starts as usual")
	_teardown()


func test_a_blackout_stops_the_machines_before_the_lamps() -> void:
	await _setup()
	_session.cross_to(&"reactor")
	_audio.set_system(&"reactor/cooling", 2.0)
	await _frames(100)
	var turbine: MachineSounds.Source = _source(&"turbine")
	var cooling: MachineSounds.Source = _source(&"cooling")
	_camera.global_position = Vector3(0, 2, 8.2)
	await _frames(3)
	check(turbine.player.playing and cooling.player.playing, "both")
	for i: int in 30:
		_session.arena.blackout = 0.4 * i / 30.0
		await _frames(1)
	check(not turbine.player.playing, "gone, with some light left")
	check(cooling.player.playing, "what has its own power goes on")
	_session.arena.blackout = 0.0
	await _frames(100)
	check(turbine.player.playing, "and back")
	_teardown()


func test_before_a_boss_only_the_robot_is_heard() -> void:
	await _setup()
	_session.cross_to(&"reactor")
	var turbine: MachineSounds.Source = _source(&"turbine")
	_camera.global_position = turbine.player.global_position + Vector3(0, 0, 3)
	await _frames(120)
	check(turbine.player.playing and _volume(&"_ambient") > -40.0 and _volume(&"_core") > -40.0, "the place sounds")
	_session.clear_enemies()
	_session.director.wave = 4
	_session.director.cleared = 4
	_session.director.set("_break_time", WaveDirector.BREAK_SECONDS - 1.4)
	await _frames(35)
	check(_audio.music.playing().is_empty(), "no music")
	check(not turbine.player.playing, "no machines")
	check(_volume(&"_ambient") <= -58.0 and _volume(&"_core") <= -58.0, "no air, no heart")
	(_audio.get("_last_played") as Dictionary).clear()
	_audio.robot.call("_step", 1.0, 0.0)
	check(_playing(&"step_plate") == 1, "but its steps")
	_session.director.wave = 5
	_session.director.cleared = 0
	_session.spawn_enemy(&"walker", Vector3(0, 1.2, 5)).set_physics_process(false)
	await _frames(120)
	check(_volume(&"_ambient") > -40.0 and turbine.player.playing, "and it all comes back with what comes")
	_teardown()


func test_a_wall_makes_it_dull() -> void:
	await _setup()
	_session.cross_to(&"dock")
	await _ticks(3)
	var from: Vector3 = Vector3(0, 1.6, 0)
	_camera.global_position = from
	_player.teleport(Vector3(0, 0.1, 4))
	var seen: AudioStreamPlayer3D = _audio.play(&"impact", Vector3(0, 1, -3), 0.0, 1.0, true)
	check_eq(seen.attenuation_filter_db, 0.0, "clear")
	var hidden: AudioStreamPlayer3D = _audio.play(&"impact", Vector3(0, 1, -30), 0.0, 1.0, true)
	check(hidden.attenuation_filter_db < -5.0, "out there: %.1f" % hidden.attenuation_filter_db)
	check(Hearing.is_walled(_audio, from, Vector3(0, 1, -30)) and not Hearing.is_walled(_audio, from, Vector3(0, 0, -3)), "one is, the other is not")
	_teardown()


func test_with_no_air_it_comes_through_the_floor() -> void:
	await _setup()
	_session.cross_to(&"beach")
	_player.teleport(Vector3(0, 0.1, 4))
	_camera.global_position = Vector3(0, 3, 9)
	var far: AudioStreamPlayer3D = _audio.play(&"impact", Vector3(0, 1, -6), 3.0, 1.0, true)
	check(far.attenuation_filter_db < -5.0 and far.max_db <= AudioDirector.LEVEL_DB, "dull, also at its loudest")
	var own: AudioStreamPlayer3D = _audio.play(&"launch", _player.vortex_center(), 0.0, 1.0, true)
	check_eq(own.attenuation_filter_db, 0.0, "what the robot holds comes through its body")
	_audio.enemies.call("_on_strike_aimed", Vector3(0, 0, -6), 2.4, 1.1, 8.0)
	check_eq(_alarm().player.attenuation_filter_db, 0.0, "and nothing touches a warning")
	_teardown()


func test_a_warning_from_behind_is_told_apart() -> void:
	await _setup()
	_session.set_physics_process(false)
	_camera.global_position = Vector3(0, 2, 5)
	_camera.global_rotation = Vector3.ZERO
	_audio.enemies.call("_on_strike_aimed", Vector3(0, 0, -5), 2.4, 5.0, 8.0)
	await _frames(2)
	var alarm: EnemySounds.Alarm = _alarm()
	check(not alarm.is_behind and alarm.player.attenuation_filter_db == 0.0, "ahead")
	var before: float = alarm.player.volume_db
	_camera.global_rotation = Vector3(0, PI, 0)
	await _frames(15)
	check(alarm.is_behind and alarm.player.attenuation_filter_db < 0.0, "behind")
	check(alarm.player.volume_db > before + 2.0, "and louder")
	_audio.enemies.stop_all()
	_audio.enemies.call("_on_strike_aimed", Vector3(0, 0, 15), 2.4, 5.0, 8.0)
	check(not _alarm().is_behind, "from its first moment")
	_teardown()


func test_each_floor_has_its_step() -> void:
	await _setup()
	var heard: Dictionary[StringName, int] = {}
	for place: StringName in PLACES:
		_session.cross_to(place)
		(_audio.get("_last_played") as Dictionary).clear()
		_audio.robot.call("_step", 1.0, 0.0)
		for kind: StringName in _audio.get("_last_played") as Dictionary:
			heard[kind] = heard.get(kind, 0) + 1
	check_eq(heard.get(&"land"), PLACES.size(), "and its weight on all of them")
	check_eq(heard.size(), 6, "%s" % [heard])
	_teardown()


func test_the_load_weighs() -> void:
	check(RobotSounds.weight_db(1.0, 1.0) > RobotSounds.weight_db(1.0, 0.0), "louder")
	await _setup()
	var light: float = _pitch_with(0.0)
	check(_pitch_with(1.0) < light * 0.8, "and lower")
	_teardown()


## Its hip once for each turn, and its brake once for each run.
func test_the_joints_are_heard_when_they_move() -> void:
	await _setup()
	_session.set_physics_process(false)
	_main.set_physics_process(false)
	_player.set_physics_process(false)
	var body: Node3D = _player.get("_body")
	(_audio.get("_last_played") as Dictionary).clear()
	await _frames(20)
	check(not _was_played(&"servo_turn") and not _was_played(&"servo_stop"), "still")
	var turns: int = 0
	var last: float = -1.0
	for i: int in 90:
		body.rotation.y += 0.06
		await _frames(1)
		var at: float = (_audio.get("_last_played") as Dictionary).get(&"servo_turn", -1.0)
		turns += int(at != last)
		last = at
	check_eq(turns, 1, "one turn, however long")
	_player.set_physics_process(true)
	_player.teleport(Vector3(-5, 0.1, 4))
	_player.intent.move = Vector2(1, 0)
	await _ticks(58)
	check(not _was_played(&"servo_stop"), "it runs")
	_player.intent.move = Vector2.ZERO
	await _ticks(40)
	check(_was_played(&"servo_stop"), "and stops")
	_teardown()


## In the worst of moments, for a phone. The warnings stay.
func test_there_are_never_too_many() -> void:
	await _setup()
	_session.set_physics_process(false)
	for i: int in 13:
		_audio.enemies.call("_on_strike_aimed", Vector3(i * 2 - 12, 0, -5), 2.4, 5.0, 8.0)
	for i: int in AudioDirector.VOICES:
		_audio.play(&"explosion", Vector3(i - 9, 0, 0), 0.0, 1.0, true)
	for i: int in 4:
		_audio.play_flat([&"goal", &"cleared"][i % 2])
	check(_audio.sounding() > AudioDirector.MOST_VOICES, "too many: %d" % _audio.sounding())
	await _frames(2)
	check(_audio.sounding() <= AudioDirector.MOST_VOICES, "%d" % _audio.sounding())
	check_eq(_audio.enemies.alarms_playing(), 13, "all of the warnings")
	_teardown()


## The place answers with its own character, and so do the voices that are in it.
func test_the_room_changes_with_the_place() -> void:
	await _setup()
	var effects: AudioEffectReverb = AudioServer.get_bus_effect(AudioServer.get_bus_index(AudioMix.EFFECTS), 0)
	for place: StringName in PLACES:
		_session.cross_to(place)
		var room: Rooms.Room = Rooms.of(EnemySounds.kind_of(_session.arena))
		check_near(effects.room_size, room.size, 0.001, place)
		check_near(effects.predelay_msec, room.first_ms, 0.001, place)
		for bus: StringName in [AudioMix.RADIO, AudioMix.NEAR, AudioMix.COVERED, AudioMix.METAL, AudioMix.GIANT] as Array[StringName]:
			var last: AudioEffectReverb = _last_effect(bus) as AudioEffectReverb
			check(last != null and is_equal_approx(last.room_size, effects.room_size), "%s is in it" % bus)
			check(last.wet <= effects.wet * 0.5, "a little")
	for bus: StringName in [AudioMix.TAPE, AudioMix.CABLE] as Array[StringName]:
		check(_last_effect(bus) is not AudioEffectReverb, "%s is somewhere else" % bus)
	check_eq(AudioServer.get_bus_effect_count(AudioServer.get_bus_index(AudioMix.VOICE)), 0, "nor what is said in the head")
	_teardown()


func _last_effect(bus: StringName) -> AudioEffect:
	var index: int = AudioServer.get_bus_index(bus)
	return AudioServer.get_bus_effect(index, AudioServer.get_bus_effect_count(index) - 1)


func _pitch_with(load_ratio: float) -> float:
	_audio.stop_all()
	(_audio.get("_last_played") as Dictionary).clear()
	seed(3)
	_audio.robot.call("_step", 1.0, load_ratio)
	for voice: AudioStreamPlayer3D in _audio.get("_voices") as Array[AudioStreamPlayer3D]:
		if voice.playing and voice.stream == SoundBank.sound(&"land"):
			return voice.pitch_scale
	return 0.0


func _was_played(kind: StringName) -> bool:
	return (_audio.get("_last_played") as Dictionary).has(kind)


func _playing(kind: StringName) -> int:
	return (_audio.get("_voices") as Array[AudioStreamPlayer3D]).filter(func(voice: AudioStreamPlayer3D) -> bool:
		return voice.playing and voice.stream == SoundBank.sound(kind)).size()


func _volume(member: StringName) -> float:
	return (_audio.get(member) as Node).get(&"volume_db")


func _source(id: StringName) -> MachineSounds.Source:
	for source: MachineSounds.Source in _audio.machines.get("_sources") as Array:
		if source.id == id:
			return source
	return null


## The one that sounds.
func _alarm() -> EnemySounds.Alarm:
	for alarm: EnemySounds.Alarm in _audio.enemies.get("_alarms") as Array:
		if alarm.player.playing:
			return alarm
	return null


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
	await tree.process_frame


## The endless mode, seen from a camera of the test.
func _setup() -> void:
	Settings.data = SettingsData.new()
	Settings.changed.emit()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", _record_path + ".save")
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_session.record_path = _record_path
	tree.root.add_child(_main)
	_audio = _main.get_node("World/Audio")
	while not (_main.get("is_loaded") as bool) or not SoundBank.is_complete():
		await tree.process_frame
	_main.call("start_endless")
	_session.set_physics_process(false)
	await _frames(3)
	_camera = Camera3D.new()
	_main.add_child(_camera)
	_camera.make_current()


func _teardown() -> void:
	tree.paused = false
	Engine.time_scale = 1.0
	_main.free()
	for path: String in [_record_path, _record_path + ".save"] as Array[String]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
