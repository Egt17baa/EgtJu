extends TestCase

var _record_path: String = "user://test_audio_record_%d.cfg" % OS.get_process_id()
var _save_path: String = "user://test_audio_%d.cfg" % OS.get_process_id()
var _main: Node
var _campaign: CampaignDirector
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _audio: AudioDirector


func test_each_moment_has_its_music() -> void:
	await _setup()
	check_eq(_audio.music.mood, &"menu")
	await _frames(10)
	check_eq(_audio.music.playing(), [&"menu"] as Array[StringName])
	_main.call("start_campaign")
	await _frames(2)
	check_eq(_audio.music.mood, &"title")
	for id: StringName in [&"hello", &"training", &"second_log", &"last_talk"] as Array[StringName]:
		_jump(id)
		check_eq(_audio.music.mood, Score.STEPS[id], id)
	_main.call("go_to_menu")
	check_eq(_audio.music.mood, &"menu", "back")
	_main.call("start_endless")
	await _frames(70)
	check_eq(_audio.music.mood, &"fight_1")
	await _frames(60)
	check_eq(_audio.music.playing(), [&"low"] as Array[StringName], "and the last one has gone")
	_teardown()


func test_the_silences_of_the_script() -> void:
	await _setup()
	_jump(&"third_log")
	await _frames(20)
	check(not _audio.music.playing().is_empty(), "some music")
	_campaign.box.show_line({"speaker": &"eco", "text": "..."})
	await _frames(40)
	check_eq(_audio.music.playing().size(), 0, "ECO goes quiet, and so does everything")
	_campaign.box.show_line({"speaker": &"eco", "text": "¿Seguimos?"})
	await _frames(40)
	check_eq(_audio.music.playing().size(), 0, "still")
	for id: StringName in [&"core_arrival", &"final_choice"] as Array[StringName]:
		_jump(&"last_talk")
		await _frames(20)
		_jump(id)
		await _frames(120)
		check_eq(_audio.music.playing().size(), 0, id)
	_teardown()


func test_the_waves_and_the_end_of_a_combat() -> void:
	await _setup()
	await _ready_sounds()
	_jump(&"cargo_3")
	await _frames(70)
	check_eq(_audio.music.mood, &"fight_3")
	for mood: StringName in [&"fight_3", &"fight_4", &"hush"] as Array[StringName]:
		_session.enemy_killed.emit(Vector3.ZERO, 100, false)
		_session.enemy_killed.emit(Vector3.ZERO, 100, true)
		await _frames(70)
		check_eq(_audio.music.mood, mood)
	_jump(&"guardian")
	for phase: int in [2, 3] as Array[int]:
		_audio.enemies.phase_changed.emit(phase)
		await _frames(70)
		check_eq(_audio.music.mood, StringName("boss_%d" % phase))
	await _frames(70)
	check_eq(_audio.music.playing(), [&"theme", &"menu_pulse"] as Array[StringName], "with its pulse")
	_campaign.retry()
	check_eq(_audio.music.mood, Score.STEPS[_campaign.model.current()["id"]], "another go, from the beginning")
	_teardown()


func test_losing_muffles_the_music_until_the_next_go() -> void:
	await _setup()
	_main.call("start_endless")
	_session.call("_hurt", 200.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
	check(_audio.music.is_fallen, "far away")
	_session.restart()
	check(not _audio.music.is_fallen, "back")
	_teardown()


func test_a_red_glow_can_always_be_heard() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("start_endless")
	_session.set_physics_process(false)
	var drone: Node3D = _session.call("spawn_drone", _player.global_position + Vector3(0, 3, -9))
	await _until(func() -> bool: return drone.call("is_charging"), 600)
	check(drone.call("is_charging"), "red")
	await _frames(1)
	check_eq(_audio.enemies.alarms_playing(), 1, "and it sounds")
	var alarm: AudioStreamPlayer3D = _alarm()
	check(alarm.global_position.distance_to(drone.global_position) < 1.0, "where the danger is")
	var pitch: float = alarm.pitch_scale
	for i: int in AudioDirector.VOICES * 2:
		(_audio.get("_last_played") as Dictionary).clear()
		_audio.play(&"burst", Vector3.ZERO)
	await _frames(12)
	check(alarm.playing and alarm.pitch_scale > pitch, "over everything else, and rising")
	drone.emit_signal(&"fired", drone.global_position, Vector3.UP)
	check_eq(_audio.enemies.alarms_playing(), 0, "until it fires")
	_audio.enemies.call("_on_charging_started", drone)
	check_eq(_audio.enemies.alarms_playing(), 1, "again")
	drone.call("hit", 1000.0, Vector3.ZERO)
	await _frames(2)
	check_eq(_audio.enemies.alarms_playing(), 0, "until someone stops it")
	_audio.enemies.call("_on_strike_aimed", Vector3(4, 0, 0), 2.4, 0.5, 8.0)
	await _frames(20)
	check_eq(_audio.enemies.alarms_playing(), 1, "the floor too")
	await _frames(20)
	check_eq(_audio.enemies.alarms_playing(), 0, "until it bursts")
	_teardown()


func test_who_speaks_is_heard() -> void:
	await _setup()
	await _ready_sounds()
	_jump(&"hello")
	var heard: Dictionary[StringName, int] = {}
	for speaker: StringName in [&"eco", &"voice", &"guardian", &"vega"] as Array[StringName]:
		_campaign.box.show_line({"speaker": speaker, "text": "Tú cuidabas esta jaula."})
		var last: int = -1
		for i: int in 60:
			await _frames(1)
			var next: int = _audio.speech.get("_next")
			if next != last:
				last = next
				heard[speaker] = heard.get(speaker, 0) + 1
		check_eq(_voice().stream, SoundBank.sound(Speech.profile(speaker)["sound"]), speaker)
	check(heard[&"eco"] >= 3 and heard[&"eco"] <= 8, "not on every letter: %d" % heard[&"eco"])
	check(_audio.speech.is_talking, "the music goes down")
	await _frames(30)
	check(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(AudioMix.MUSIC)) < AudioMix.LEVELS[AudioMix.MUSIC] - 3.0, "it does")
	_teardown()


func test_a_pause_stops_it_all_and_lets_it_go_on() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("start_endless")
	await _frames(70)
	var low: AudioStreamPlayer = (_audio.music.get("_players") as Dictionary)[&"low"]
	check(low.playing and not low.stream_paused, "it sounds")
	_audio.play(&"burst", Vector3.ZERO)
	await _ticks(2)
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_audio.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(tree.paused and low.stream_paused, "stopped")
	for voice: AudioStreamPlayer3D in _audio.get("_voices") as Array[AudioStreamPlayer3D]:
		check(not voice.playing or voice.stream_paused, "the effects too")
	_audio.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(low.stream_paused, "coming back does not end the pause")
	_session.set_paused(false)
	check(low.playing and not low.stream_paused, "and on it goes")
	_main.call("go_to_menu")
	await _frames(10)
	var menu: AudioStreamPlayer = (_audio.music.get("_players") as Dictionary)[&"menu"]
	_audio.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(menu.stream_paused, "in the menu, that nothing pauses")
	_audio.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(not menu.stream_paused, "back")
	_teardown()


func test_the_volumes_of_the_settings() -> void:
	await _setup()
	Settings.data.music_volume = 0.5
	Settings.data.voice_volume = 0.0
	Settings.changed.emit()
	check_near(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(AudioMix.MUSIC)),
			AudioMix.LEVELS[AudioMix.MUSIC] + linear_to_db(0.5), 0.2)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(AudioMix.VOICE)), "no voices")
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(AudioMix.MUSIC)), "only them")
	Settings.data = SettingsData.new()
	Settings.changed.emit()
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(AudioMix.VOICE)), "back")
	_teardown()


func test_steps_follow_the_speed() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("start_endless")
	_session.set_physics_process(false)
	_main.set_physics_process(false)
	var counts: Array[int] = []
	for move: float in [0.0, 0.3, 1.0] as Array[float]:
		_player.intent.move = Vector2(0, move)
		_player.teleport(Vector3(0, 0.1, 6))
		await _ticks(10)
		var steps: int = 0
		var last: float = -1.0
		for i: int in 60:
			await _ticks(1)
			var at: float = (_audio.get("_last_played") as Dictionary).get(&"step", -1.0)
			if at != last:
				steps += 1 if last >= 0.0 or i > 0 else 0
				last = at
		counts.append(steps)
	check_eq(counts[0], 0, "standing")
	check(counts[1] >= 1 and counts[2] > counts[1] and counts[2] <= 5, "%s" % [counts])
	_teardown()


func test_the_buttons_of_the_menu_click() -> void:
	await _setup()
	await _ready_sounds()
	await _frames(70)
	var click: AudioStreamPlayer = _audio.interface.get("_player")
	click.stop()
	(_main.get("menu") as MainMenu).buttons[3].pressed.emit()
	check(click.playing, "one that was already there")
	click.stop()
	var late: NeonButton = NeonButton.new("x")
	_main.add_child(late)
	late.pressed.emit()
	check(click.playing, "and one that came later")
	_teardown()


func _alarm() -> AudioStreamPlayer3D:
	for alarm: Object in _audio.enemies.get("_alarms") as Array:
		if (alarm.get("player") as AudioStreamPlayer3D).playing:
			return alarm.get("player")
	return null


## The last one that has spoken.
func _voice() -> AudioStreamPlayer:
	var players: Array[AudioStreamPlayer] = _audio.speech.get("_players")
	return players[posmod(_audio.speech.get("_next") - 1, players.size())]


func _ready_sounds() -> void:
	var start: int = Time.get_ticks_msec()
	while not SoundBank.is_complete() and Time.get_ticks_msec() - start < 20000:
		await tree.process_frame
	check(SoundBank.is_complete(), "every sound is ready")


func _jump(id: StringName) -> void:
	_main.set("mode", 2)
	_session.is_waiting = false
	_session.is_endless = false
	_campaign.title.stop()
	_campaign.model.restore({})
	while _campaign.model.current()["id"] != id:
		_campaign.model.advance()
	_campaign.set("_is_active", true)
	_session.restart()
	_campaign.call("_enter")


func _until(condition: Callable, most: int) -> void:
	for i: int in most:
		if condition.call():
			return
		await tree.physics_frame


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
	await tree.process_frame


func _setup() -> void:
	Settings.data = SettingsData.new()
	Settings.changed.emit()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", _save_path)
	_campaign = _main.get("campaign")
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_session.record_path = _record_path
	tree.root.add_child(_main)
	_audio = _main.get_node("World/Audio")
	await _until(func() -> bool: return _main.get("is_loaded"), 60)


func _teardown() -> void:
	tree.paused = false
	Engine.time_scale = 1.0
	_main.free()
	for path: String in [_record_path, _save_path] as Array[String]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
