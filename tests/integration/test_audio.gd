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
	_jump(&"second_log")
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
	for mood: StringName in [&"fight_4", &"hush"] as Array[StringName]:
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
	_audio.enemies.call("_on_charging_started", drone, 0.7)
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
	# The engine starts a voice in the next tick, and until then says that it plays unpaused.
	var late: AudioStreamPlayer3D = _audio.play(&"thud", Vector3.ZERO, 0.0, 1.0, true)
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_audio.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(tree.paused and low.stream_paused, "stopped")
	await _frames(20)
	for voice: AudioStreamPlayer3D in _audio.get("_voices") as Array[AudioStreamPlayer3D]:
		check(not voice.playing or voice.stream_paused or voice.get_playback_position() == 0.0, "the effects too")
	check_eq(late.get_playback_position(), 0.0, "what was about to start waits")
	_audio.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(low.stream_paused, "coming back does not end the pause")
	_session.set_paused(false)
	check(low.playing and not low.stream_paused, "and on it goes")
	await _ticks(4)
	check(late.playing and not late.stream_paused, "and it starts then")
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
	Settings.data.music_volume = 0.0
	Settings.changed.emit()
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(AudioMix.MUSIC)), "no music")
	Settings.data = SettingsData.new()
	Settings.changed.emit()
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(AudioMix.VOICE)), "back")
	_teardown()


func test_steps_follow_the_speed() -> void:
	await _setup()
	await _ready_sounds()
	Arena.enter(_session)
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
			var at: float = (_audio.get("_last_played") as Dictionary).get(RobotSounds.FLOORS[&"Dock"][0], -1.0)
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


## A player that is held says that it does not play, and must not start again.
func test_losing_the_focus_does_not_rewind_the_music() -> void:
	await _setup()
	await _ready_sounds()
	await _frames(10)
	for place: String in ["menu", "credits"] as Array[String]:
		if place == "credits":
			_jump(&"credits")
			await _frames(5)
		var player: AudioStreamPlayer = _player_of(&"menu")
		player.seek(40.0)
		await _wait(0.1)
		_audio.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		await _frames(60)
		check(player.stream_paused, "%s: held" % place)
		_audio.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		await _frames(20)
		check(player.playing and player.get_playback_position() >= 39.9,
				"%s: where it was, not %.1f" % [place, player.get_playback_position()])
	_main.call("start_endless")
	await _frames(70)
	var low: AudioStreamPlayer = _player_of(&"low")
	low.seek(20.0)
	await _wait(0.1)
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_audio.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _frames(20)
	_audio.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await _frames(20)
	check(low.stream_paused, "still in the pause")
	_session.set_paused(false)
	await _frames(20)
	check(low.playing and low.get_playback_position() >= 19.9, "and a pause in a fight too")
	_audio.story.set_process(false)
	_audio.music.change(&"menu")
	await _frames(120)
	check_eq(_audio.music.playing(), [&"menu"] as Array[StringName], "which goes on changing")
	_teardown()


func test_music_waits_for_the_beat() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("start_endless")
	_session.set_physics_process(false)
	await _frames(80)
	var low: AudioStreamPlayer = _player_of(&"low")
	var beat: float = (Score.LAYERS[&"low"]["bar"] as float) / 4.0
	low.seek(beat * 4.0)
	await _wait(0.1)
	_session.director.wave = 9
	_session.health.current = 50.0
	(_audio.story.get("_tension") as Tension).advance(Tension.LEAST_SECONDS, Tension.Moment.new())
	await _frames(1)
	check_eq(_audio.music.mood, &"fight_1", "not yet")
	var wait: float = _audio.music.get("_wait")
	check(wait > 0.0 and wait < beat, "but before a beat: %.2f" % wait)
	await _frames(60)
	check_eq(_audio.music.mood, &"fight_3", "later waves, and less health, have more music")
	_teardown()


## Falling in the middle of the silence before a boss, that silence ends.
func test_a_game_over_does_not_stay_in_silence() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("start_endless")
	_session.set_physics_process(false)
	var director: WaveDirector = _session.director
	director.wave = 4
	director.cleared = 4
	director.set("_break_time", WaveDirector.BREAK_SECONDS - 1.4)
	_session.is_crossing = true
	await _frames(100)
	check(_audio.music.mood != Tension.STILL, "not on the way to another place, where the break stands still")
	_session.is_crossing = false
	await _frames(60)
	check_eq(_audio.music.mood, Tension.STILL)
	_session.is_over = true
	await _frames(60)
	check_eq(_audio.music.mood, Tension.CALM)
	check(not _audio.music.playing().is_empty(), "there is music")
	check(not _audio.is_hushed(), "and the place is heard")
	_teardown()


## The pulse of an overloaded vortex takes nothing from the warnings of the enemies.
func test_the_warnings_step_aside_for_no_pulse() -> void:
	await _setup()
	for alarm: Object in _audio.enemies.get("_alarms") as Array:
		check_eq((alarm.get("player") as AudioStreamPlayer3D).bus, AudioMix.WARNINGS)
	var index: int = AudioServer.get_bus_index(AudioMix.WARNINGS)
	check_near(AudioServer.get_bus_volume_db(index), AudioServer.get_bus_volume_db(AudioServer.get_bus_index(AudioMix.EFFECTS)), 0.001, "as loud as before")
	for i: int in AudioServer.get_bus_effect_count(index):
		var one: AudioEffectCompressor = AudioServer.get_bus_effect(index, i) as AudioEffectCompressor
		check(one != null and one.sidechain != AudioMix.PULSE, "effect %d" % i)
	_teardown()


## Behind the menu there is only its music and the air of the place.
func test_the_machines_wait_behind_the_menu() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("go_to_menu")
	await _frames(200)
	for player: AudioStreamPlayer3D in _audio.machines.loops():
		check(not player.playing, "%s" % player.stream)
	_teardown()


## As the waves go: what Tension asks for is what sounds.
func test_the_endless_mode_has_the_music_of_what_happens() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("start_endless")
	_session.set_physics_process(false)
	var enemy: Enemy = _session.spawn_enemy(&"walker", _player.global_position + Vector3(0, 1.2, -9))
	enemy.set_physics_process(false)
	var director: WaveDirector = _session.director
	director.wave = 4
	await _frames(70)
	check_eq(_audio.music.mood, &"fight_1")
	_session.clear_enemies()
	director.cleared = 4
	director.set("_break_time", WaveDirector.BREAK_SECONDS - 1.4)
	await _frames(40)
	check_eq(_audio.music.mood, Tension.STILL, "the one that comes is a boss")
	check(_audio.music.playing().is_empty(), "nothing")
	director.wave = 5
	enemy = _session.spawn_enemy(&"walker", _player.global_position + Vector3(0, 1.2, -9))
	enemy.set_physics_process(false)
	await _frames(20)
	check_eq(_audio.music.mood, &"colossus_1")
	check(&"march" in _audio.music.playing(), "it walks")
	(_audio.story.get("_tension") as Tension).advance(Tension.LEAST_SECONDS, _audio.story.get("_now"))
	_session.cross_to(&"dock")
	_session.is_crossing = true
	_session.clear_enemies()
	await _frames(60)
	check_eq(_audio.music.mood, &"colossus_1", "on the way to another place, it goes on")
	_session.is_crossing = false
	_session.set_paused(true)
	_session.set_paused(false)
	_main.call("go_to_menu")
	await _frames(2)
	check_eq(_audio.music.mood, &"menu", "and out of there, nobody asks for it")
	_teardown()


func test_the_music_closes_and_opens() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("start_endless")
	await _frames(140)
	var filter: AudioEffectLowPassFilter = AudioServer.get_bus_effect(AudioServer.get_bus_index(AudioMix.MUSIC), 0)
	check_near(filter.cutoff_hz, Score.MOODS[&"fight_1"]["cutoff"], 200.0)
	_audio.music.is_fallen = true
	await _frames(120)
	check_near(filter.cutoff_hz, MusicDirector.FALLEN_HZ, 20.0, "under water")
	var reverb: AudioEffectReverb = AudioServer.get_bus_effect(AudioServer.get_bus_index(AudioMix.EFFECTS), 0)
	check_near(reverb.wet, (_audio.get("_air") as Vector3).z, 0.001, "and the place has its echo")
	check(reverb.wet > 0.0, "some")
	_teardown()


## As many as enemies and circles there can be. Each one where its danger is.
func test_no_warning_is_ever_lost() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("start_endless")
	_session.set_physics_process(false)
	var drones: Array[Node3D] = []
	for i: int in WaveDirector.MAX_ALIVE:
		var drone: Node3D = _session.call("spawn_drone", _player.global_position + Vector3(i * 2 - 8, 3, -12))
		drone.set_physics_process(false)
		drone.set("_is_charging", true)
		drones.append(drone)
		drone.emit_signal(&"charging_started", drone, 0.7)
	for i: int in 5:
		_audio.enemies.call("_on_strike_aimed", Vector3(i * 3, 0, 5), 2.4, 1.1, 8.0)
	await _frames(2)
	check_eq(_audio.enemies.alarms_playing(), WaveDirector.MAX_ALIVE + 5, "all of them")
	for drone: Node3D in drones:
		drone.global_position += Vector3(0, 0, 4)
	await _frames(2)
	for drone: Node3D in drones:
		check_eq(_alarms_at(drone.global_position).size(), 1, "it goes along with its enemy")
	for i: int in 5:
		check_eq(_alarms_at(Vector3(i * 3, 0, 5)).size(), 1, "a circle stays")
	for alarm: AudioStreamPlayer3D in _alarms():
		check_eq(alarm.bus, AudioMix.WARNINGS)
		check(alarm.volume_db >= -14.0 and alarm.stream == SoundBank.sound(&"alert"), "loud")
	_session.call("_hurt", 200.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
	check_eq(_audio.enemies.alarms_playing(), 0, "nobody else to warn")
	_audio.enemies.call("_on_strike_aimed", Vector3.ZERO, 2.4, 1.1, 8.0)
	await _frames(2)
	check_eq(_audio.enemies.alarms_playing(), 0, "nor later")
	_teardown()


func test_armor_and_circles_are_heard() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("start_endless")
	_session.set_physics_process(false)
	var walker: Enemy = _session.spawn_enemy(&"walker", _player.global_position + Vector3(0, 1.2, -9))
	walker.set_physics_process(false)
	walker.strike_aimed.emit(Vector3(4, 0, 0), 2.3, 1.1, 10.0)
	await _frames(1)
	check_eq(_alarms_at(Vector3(4, 0, 0)).size(), 1, "where it will fall")
	_session.clear_enemies()
	_audio.enemies.stop_all()
	var boss: Guardian = _session.spawn_enemy(&"guardian")
	boss.set_physics_process(false)
	(_audio.get("_last_played") as Dictionary).clear()
	boss.hit(10.0, _player.global_position)
	check_eq(_heard(&"clang"), 1, "armor")
	for stop: Callable in [func() -> void: boss.staggered.emit(Vector3.ZERO),
			func() -> void: boss.phase_changed.emit(2)] as Array[Callable]:
		boss.strike_aimed.emit(Vector3(4, 0, 0), 2.3, 1.1, 10.0)
		await _frames(1)
		check_eq(_alarms_at(Vector3(4, 0, 0)).size(), 1)
		stop.call()
		check_eq(_alarms_at(Vector3(4, 0, 0)).size(), 0, "it will not burst any more")
	_teardown()


func test_the_warning_lasts_what_the_enemy_says() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("start_endless")
	_session.set_physics_process(false)
	var drone: Node3D = _session.call("spawn_drone", _player.global_position + Vector3(0, 3, -9))
	_audio.enemies.call("_on_charging_started", drone, 1.7)
	check_eq((_audio.enemies.get("_alarms") as Array)[0].get("seconds"), 1.7)
	_teardown()


func test_each_robot_shoots_with_its_own_sound() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("start_endless")
	_session.set_physics_process(false)
	var sounds: Dictionary[StringName, StringName] = {&"walker": &"robot_shot", &"drone": &"drone_shot"}
	for kind: StringName in sounds:
		_audio.stop_all()
		_session.clear_enemies()
		var enemy: Enemy = _session.spawn_enemy(kind, _player.global_position + Vector3(0, 1.2, -9))
		enemy.set_physics_process(false)
		(_audio.get("_last_played") as Dictionary).clear()
		enemy.fired.emit(enemy.global_position + Vector3(0, 0.8, 1.6), Vector3.UP)
		for other: StringName in sounds.values() as Array[StringName]:
			check_eq(_heard(other), 1 if other == sounds[kind] else 0, "%s: %s" % [kind, other])
	_teardown()


func test_near_drones_hum() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("start_endless")
	_session.set_physics_process(false)
	for i: int in 5:
		(_session.call("spawn_drone", _player.global_position + Vector3(i * 3 - 6, 3, -9)) as Node).set("can_fire", false)
	await _frames(30)
	var humming: int = 0
	for hover: AudioStreamPlayer3D in _audio.enemies.get("_hovers") as Array[AudioStreamPlayer3D]:
		humming += 1 if hover.playing else 0
	check_eq(humming, EnemySounds.HOVERS, "the nearest ones")
	_teardown()


func test_the_overload_has_a_sound_of_its_own() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("start_endless")
	_session.set_physics_process(false)
	var beep: AudioStreamPlayer3D = _audio.charge.get("_pulse")
	await _frames(5)
	check(not beep.playing, "nothing to warn about")
	while _vortex.model.load_ratio() <= 1.0:
		_give()
	for i: int in AudioDirector.VOICES * 2:
		(_audio.get("_last_played") as Dictionary).clear()
		_audio.play(&"burst", Vector3.ZERO)
	await _frames(2)
	check(beep.playing and beep.stream == SoundBank.sound(&"warn_glass"), "over everything else")
	_teardown()


## However many come in, nothing knocks: one swell that goes away.
func test_a_crowd_of_pieces_is_one_swell() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("start_endless")
	_session.set_physics_process(false)
	await _frames(5)
	(_audio.get("_last_played") as Dictionary).clear()
	var swell: AudioStreamPlayer = _audio.charge.get("_swell")
	check(not swell.playing, "nothing yet")
	for i: int in 4:
		_give()
	await _frames(20)
	check((_audio.get("_last_played") as Dictionary).keys().all(func(kind: StringName) -> bool: return kind != &"absorb"), "no pops")
	check(swell.playing and swell.volume_db > ChargeSounds.LEAST_DB + 20.0, "it swells")
	await _frames(240)
	check(not swell.playing, "and it is over")
	_teardown()


func test_the_last_one_is_always_heard() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("start_endless")
	_audio.stop_all()
	_session.enemy_killed.emit(Vector3.ZERO, 100, false)
	_session.enemy_killed.emit(Vector3.ZERO, 100, false)
	check_eq(_heard(&"explosion"), 1, "two at once are one")
	_session.enemy_killed.emit(Vector3.ZERO, 100, true)
	check_eq(_heard(&"explosion"), 2, "but the last one is another thing")
	_teardown()


## Shot by shot against the script, with what belongs to each ending.
func test_both_endings_shot_by_shot() -> void:
	await _setup()
	await _ready_sounds()
	for ending: StringName in [&"close", &"release"] as Array[StringName]:
		for id: StringName in [&"ending_" + ending, &"epilogue", &"cage_opened"] as Array[StringName]:
			if id == &"cage_opened" and ending == &"close":
				continue
			_audio.stop_all()
			_jump(id, ending)
			var step: Dictionary = _campaign.model.current()
			var mood: StringName = Score.STEPS[id]
			var life: float = 1.0
			var before: StringName = &""
			var steps: int = 0
			for shot: Dictionary in step["shots"] as Array:
				if _campaign.model.shown([shot]).is_empty():
					continue
				var place: StringName = StringName("%s/%s" % [id, shot["id"]])
				var name: String = "%s of %s" % [place, ending]
				check_eq((_campaign.cutscene.get("_shots") as Array)[_campaign.cutscene.get("_index")], shot, name)
				mood = Score.SHOTS.get(place, mood)
				life = Score.CORE.get(place, life)
				var wanted: StringName = _audio.music.get("_next")
				check_eq(_audio.music.mood if wanted.is_empty() else wanted, mood, name)
				check_eq(_audio.core_life, life, name)
				if Score.SHOT_SOUNDS.has(place) and place != before:
					check(_is_flat_playing(Score.SHOT_SOUNDS[place][0]), "%s: its sound" % name)
				elif not Score.SHOT_SOUNDS.has(place):
					check_eq(_flats_playing(), 0, "%s: only the music" % name)
				before = place
				for flat: AudioStreamPlayer in _audio.get("_flats") as Array[AudioStreamPlayer]:
					flat.stop()
				steps += 1
				_campaign.cutscene.call("_go_on")
			check(steps > 1, "%s of %s was seen" % [id, ending])
	_teardown()


## Said, and not only in the tables.
func test_what_the_endings_cannot_lose() -> void:
	check_eq(Score.CORE[&"ending_close/reactor_dark"], 0.0, "its heart stops")
	check(Score.CORE[&"cage_opened/reactor_free"] > 1.0, "or beats harder")
	check_eq(Score.SHOTS[&"ending_release/black_hole_close"], &"answered")
	check(Score.SHOT_SOUNDS.has(&"cage_opened/cage_opens") and Score.SHOT_SOUNDS.has(&"ending_close/reactor_dims"), "both are heard")


func test_the_greeting_is_heard_after_the_words() -> void:
	await _setup()
	await _ready_sounds()
	_jump(&"hello")
	for speaker: StringName in [&"eco", &"vega"] as Array[StringName]:
		_audio.stop_all()
		_campaign.box.show_line({"speaker": speaker, "text": "Buenos días."})
		check_eq(_flats_playing(), 0, "first, the words")
		await _frames(45)
		check(_is_flat_playing(&"motif_home" if speaker == &"vega" else &"motif"), "%s: then, the notes" % speaker)
	_campaign.box.show_line({"speaker": &"eco", "text": "Buenos días."})
	_audio.stop_all()
	_campaign.model.advance()
	_campaign.changed.emit()
	await _frames(45)
	check_eq(_flats_playing(), 0, "not if it was skipped")
	# As in a conversation: its first line comes before the news of the step.
	_campaign.model.advance()
	_campaign.box.show_line({"speaker": &"eco", "text": "Buenos días."})
	_campaign.changed.emit()
	await _frames(45)
	check(_is_flat_playing(&"motif"), "the first line has it too")
	_audio.stop_all()
	await _frames(45)
	check_eq(_flats_playing(), 0, "only once")
	_campaign.box.show_line({"speaker": &"eco", "text": "Buenos días."})
	_main.call("go_to_menu")
	await _frames(45)
	check_eq(_flats_playing(), 0, "nor in the menu")
	_jump(&"hello")
	_campaign.box.show_line({"speaker": &"eco", "text": "Buenos días."})
	await _frames(45)
	_session.restart()
	check_eq(_flats_playing(), 0, "nor after starting again")
	_teardown()


## Whatever is left to load, before anyone plays.
func test_no_sound_is_missing_when_the_game_starts() -> void:
	await _setup()
	await _ready_sounds()
	(SoundBank as GDScript).set(&"_bank", {} as Dictionary[StringName, AudioStream])
	SoundBank.start()
	check(not SoundBank.is_complete(), "loading")
	_main.call("_on_uncovered")
	check(SoundBank.is_complete(), "all there")
	_teardown()


func test_each_place_has_its_air() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("start_endless")
	var reverb: AudioEffectReverb = AudioServer.get_bus_effect(AudioServer.get_bus_index(AudioMix.EFFECTS), 0)
	var before: float = 0.0
	for level: StringName in [&"dock", &"cargo_deck", &"reactor"] as Array[StringName]:
		_session.go_to(level)
		var air: Vector3 = _audio.get("_air")
		check(air != AudioDirector.ANY_PLACE, "%s is known" % level)
		check_near(reverb.wet, air.z, 0.001)
		check(reverb.wet > before, "%s: the larger, the more echo" % level)
		before = reverb.wet
		await _frames(90)
		check_near((_audio.get("_ambient") as AudioStreamPlayer).volume_db, air.x, 1.5, level)
	_session.go_to(&"outside")
	check_eq(reverb.wet, 0.0, "nothing to answer out there")
	_teardown()


func test_what_is_said_in_a_fight_has_a_voice() -> void:
	await _setup()
	await _ready_sounds()
	_main.call("start_endless")
	await _frames(5)
	check(not _audio.speech.is_talking, "nobody")
	var before: int = _audio.speech.get("_next")
	(_main.get_node("UI/Hud") as Hud).barks.say(&"eco", "Cuidado con la carga.")
	await _frames(40)
	check(_audio.speech.get("_next") != before and _audio.speech.is_talking, "ECO")
	check_eq(_voice().stream, SoundBank.sound(&"voice_eco"))
	_teardown()


func test_a_shot_without_words_does_not_lower_the_music() -> void:
	await _setup()
	_jump(&"hello")
	_campaign.box.show_line({"id": &"x", "seconds": 5})
	await _frames(70)
	check(not _audio.speech.is_talking, "nobody speaks")
	_teardown()


func test_starting_again_brings_the_core_back() -> void:
	await _setup()
	_audio.core_life = 0.0
	_session.restart()
	check_eq(_audio.core_life, 1.0)
	_teardown()


func test_the_fountain_of_the_plaza_is_heard_only_there() -> void:
	await _setup()
	await _ready_sounds()
	var water: AudioStreamPlayer3D = _audio.get("_water")
	await _frames(5)
	check(not water.playing, "there is none here")
	_session.cross_to(&"plaza")
	await _frames(5)
	check(water.playing and water.stream == SoundBank.sound(&"fountain"), "it runs")
	check(water.global_position.is_equal_approx(Plaza.FOUNTAIN), "at %s" % water.global_position)
	check(water.max_db <= AudioDirector.WATER_DB, "never loud")
	_session.cross_to(&"dock")
	await _frames(5)
	check(not water.playing, "and it stays behind")
	_teardown()


func _alarms() -> Array[AudioStreamPlayer3D]:
	var found: Array[AudioStreamPlayer3D] = []
	for alarm: Object in _audio.enemies.get("_alarms") as Array:
		var player: AudioStreamPlayer3D = alarm.get("player")
		if player.playing:
			found.append(player)
	return found


func _alarms_at(at: Vector3) -> Array[AudioStreamPlayer3D]:
	return _alarms().filter(func(player: AudioStreamPlayer3D) -> bool: return player.global_position.distance_to(at) < 0.5)


func _player_of(layer: StringName) -> AudioStreamPlayer:
	return (_audio.music.get("_players") as Dictionary)[layer]


func _is_flat_playing(kind: StringName) -> bool:
	return (_audio.get("_flats") as Array[AudioStreamPlayer]).any(func(flat: AudioStreamPlayer) -> bool:
		return flat.playing and flat.stream == SoundBank.stream(kind))


func _flats_playing() -> int:
	return (_audio.get("_flats") as Array[AudioStreamPlayer]).filter(func(flat: AudioStreamPlayer) -> bool:
		return flat.playing).size()


## How many voices have that sound.
func _heard(kind: StringName) -> int:
	return (_audio.get("_voices") as Array[AudioStreamPlayer3D]).filter(func(voice: AudioStreamPlayer3D) -> bool:
		return voice.playing and voice.stream == SoundBank.stream(kind)).size()


func _give() -> void:
	var piece: Debris = Debris.create(Debris.Kind.CAR)
	piece.position = _player.vortex_center() + Vector3(0, 0, -2)
	_main.get_node("World/DebrisSpawner").add_child(piece)
	_vortex.call("_capture", piece)


## In real time, which is that of the playback.
func _wait(seconds: float) -> void:
	var start: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		await tree.process_frame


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


## answer: which option of each question before it.
func _jump(id: StringName, ending: StringName = &"close", answer: int = 0) -> void:
	_main.set("mode", 2)
	_session.is_waiting = false
	_session.is_endless = false
	_campaign.title.stop()
	_campaign.model.restore({})
	while _campaign.model.current()["id"] != id:
		match _campaign.model.current()["type"]:
			&"choice":
				_campaign.model.choose(ending)
			&"ask", &"truce":
				var asked: Dictionary[StringName, Array] = _campaign.model.questions()
				_campaign.model.answer(asked[_campaign.model.current()["id"]][answer])
			_:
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
