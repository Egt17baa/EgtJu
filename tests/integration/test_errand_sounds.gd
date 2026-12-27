extends TestCase
## Each thing that happens in the steps that are walked has a sound of its own, and so do the arms
## of the miniboss. In the plain places of the tests, inside the whole game.

const TICK: float = 1.0 / 60.0

var _settings_data: SettingsData
var _settings_path: String
var _path: String = "user://test_errand_sounds_%d.cfg" % OS.get_process_id()
var _main: Node
var _campaign: CampaignDirector
var _session: GameSession
var _player: Player
var _audio: AudioDirector
var _bot: GoalPlayer
var _sounds: Array[StringName] = []


func test_what_happens_in_a_place_has_its_own_sound() -> void:
	await _setup()
	var wanted: Dictionary[StringName, StringName] = {&"uncover": &"blanket", &"lock_opens": &"air_out",
			&"lock_air": &"air_in", &"out_falls": &"floor_breaks"}
	for act: StringName in wanted:
		_audio.stop_all()
		_session.acted.emit(act)
		check(_is_flat_playing(wanted[act]), "%s: %s" % [act, wanted[act]])
	await _teardown()


func test_the_line_strains_the_further_the_more_and_then_it_is_torn() -> void:
	await _setup()
	_jump(&"hangar_line")
	var tether: Tether = _campaign.errands[&"tether"]
	await _ticks(20)
	check(not _loop(&"_strain").playing, "nothing before the line")
	var line: Vector3 = tether.get("_line")
	var way: Vector3 = tether.get("_way")
	var depth: float = tether.get("_depth")
	var last: float = AudioMix.SILENCE_DB
	var pitch: float = 0.0
	for part: float in [0.2, 0.8] as Array[float]:
		for i: int in 60:
			_player.teleport(line + way * depth * part)
			await _ticks(1)
		var strain: AudioStreamPlayer = _loop(&"_strain")
		check(strain.playing and strain.stream == SoundBank.sound(&"strain"), "it strains at %.1f" % part)
		check(strain.volume_db > last + 1.0 and strain.pitch_scale > pitch, "more at %.1f: %.1f dB" % [part, strain.volume_db])
		check(strain.volume_db <= ErrandSounds.STRAIN_DB + 0.2, "but not over the voices")
		last = strain.volume_db
		pitch = strain.pitch_scale
	check(&"creak" in _sounds and &"engine_torn" not in _sounds, "it creaks: %s" % [_sounds])
	for i: int in 60 * 20:
		if &"engine_torn" in _sounds:
			break
		_player.teleport(line + way * depth * 1.05)
		await _ticks(1)
	check_eq(_sounds.count(&"engine_torn"), 1, "torn off, once")
	check(_is_flat_playing(&"engine_torn"), "and heard")
	for old: StringName in [&"explosion", &"clang", &"door", &"heavy_step", &"cage_close"] as Array[StringName]:
		check(old not in _sounds, "nothing stands in: %s" % old)
	_campaign.errands[&"tether"].stop()
	await _ticks(180)
	check(not _loop(&"_strain").playing, "and it ends with the step")
	await _teardown()


func test_what_is_towed_scrapes_the_floor_as_fast_as_it_goes() -> void:
	await _setup()
	_jump(&"tow_container")
	var tow: Tow = _campaign.errands[&"tow"]
	await _ticks(10)
	check(not _loop(&"_drag").playing, "still")
	var fastest: float = 0.0
	var loudest: float = AudioMix.SILENCE_DB
	var pitches: Vector2 = Vector2(INF, 0.0)
	var i: int = 0
	# What comes next is towed too.
	while _campaign.model.current()["id"] == &"tow_container" and i < 60 * 90:
		_bot.play(TICK, true)
		await _ticks(1)
		i += 1
		fastest = maxf(fastest, tow.scraping())
		var drag: AudioStreamPlayer3D = _loop(&"_drag")
		if tow.scraping() > 0.1:
			check(drag.playing and drag.stream == SoundBank.sound(&"drag"), "it scrapes")
			if drag.global_position.distance_to(tow.load_place()) > 1.0:
				check(false, "where it is, not at %s" % drag.global_position)
			loudest = maxf(loudest, drag.volume_db)
			pitches = Vector2(minf(pitches.x, drag.pitch_scale), maxf(pitches.y, drag.pitch_scale))
	_bot.let_go()
	check(fastest > 0.8 and pitches.y > pitches.x + 0.15, "the faster, the higher: %.2f, %s" % [fastest, pitches])
	check(loudest > ErrandSounds.DRAG_DB - 3.0 and loudest <= ErrandSounds.DRAG_DB + 0.2, "%.1f dB" % loudest)
	check_eq(_sounds.count(&"set_down"), 1, "and it is let down")
	check(&"heavy_step" not in _sounds and &"cage_close" not in _sounds, "nothing stands in")
	tow.stop()
	await _ticks(180)
	check(not _loop(&"_drag").playing, "and then, nothing")
	await _teardown()


func test_the_bees_hum_where_they_are() -> void:
	await _setup()
	_jump(&"bees")
	var bees: Bees = _campaign.errands[&"swarm"]
	await _ticks(90)
	var swarm: AudioStreamPlayer3D = _loop(&"_swarm")
	var bed: AudioStreamPlayer3D = _loop(&"_bed")
	check(swarm.playing and swarm.stream == SoundBank.sound(&"bees"), "the ones that fly")
	check(swarm.global_position.distance_to(bees.swarm().center()) < 0.5, "go with them")
	check(bed.playing and bed.global_position.is_equal_approx(bees.nearest_bed()), "and the ones that wait in the nearest bed")
	check(bed.volume_db < swarm.volume_db, "softer")
	check_eq(swarm.max_db, ErrandSounds.SWARM_DB, "soft, however close")
	var few: float = swarm.volume_db
	for number: int in range(1, 7):
		_player.teleport((_session.arena as Level).point(StringName("flowers_%d" % number)))
		await _ticks(40)
	check(swarm.volume_db > few + 0.5, "more of them, more to hear: %.1f and %.1f" % [few, swarm.volume_db])
	await _ticks(120)
	check(not bed.playing, "nobody waits")
	_player.teleport((_session.arena as Level).point(&"hive"))
	await _ticks(60 * 6)
	check(not swarm.playing, "once they are in, it is quiet")
	await _teardown()


func test_a_leap_lets_go_and_takes_back() -> void:
	await _setup()
	_jump(&"leap_out")
	var leap: Leap = _campaign.errands[&"leap"]
	var jumps: Array = _campaign.model.current()["jumps"]
	for i: int in 60 * 120:
		if not leap.is_active():
			break
		_bot.play(TICK, true)
		await _ticks(1)
	_bot.let_go()
	check(not leap.is_active(), "done")
	check_eq(_sounds.count(&"let_go"), jumps.size(), "each time that the floor lets go")
	check_eq(_sounds.count(&"landing"), jumps.size(), "and that they come down")
	var held: int = jumps.filter(func(jump: Dictionary) -> bool: return jump.has("held")).size()
	check_eq(_sounds.count(&"weight"), held, "their weight comes back at once")
	check(&"cage_close" not in _sounds and &"launch" not in _sounds, "nothing stands in")
	await _teardown()


func test_the_water_is_taken_and_poured_and_drips() -> void:
	await _setup()
	_jump(&"plaza_water")
	var heard: Array[StringName] = []
	var drops: Array[int] = []
	_campaign.stroll.stepped_on.connect(func(_step: StringName, _index: int) -> void:
		drops.append(_sounds.count(&"drip"))
		for kind: StringName in [&"water_take", &"water_pour"] as Array[StringName]:
			if _is_flat_playing(kind) and kind not in heard:
				heard.append(kind))
	for i: int in 60 * 120:
		if not _campaign.stroll.is_active():
			break
		_bot.play(TICK, true)
		await _ticks(1)
	_bot.let_go()
	check_eq(heard, [&"water_take", &"water_pour"] as Array[StringName], "one after the other")
	check_eq(drops.slice(0, 2), [0, 0] as Array[int], "it does not drip before")
	check(drops.back() > 5, "and then it does: %s" % [drops])
	await _teardown()


func test_the_miniboss_is_heard_to_raise_its_rams_and_to_turn_its_barrels() -> void:
	await _setup()
	_main.call("start_endless")
	_session.set_physics_process(false)
	var boss: Miniboss = _session.spawn_enemy(&"miniboss", _player.global_position + Vector3(0, 2.4, -14)) as Miniboss
	boss.set_physics_process(false)
	for about: Array in [[Miniboss.Attack.SLAM, &"ram_rise", &"barrels"], [Miniboss.Attack.SWEEP, &"barrels", &"ram_rise"]] as Array[Array]:
		_quiet()
		boss.set("_is_charging", false)
		boss.begin(about[0])
		check_eq(_heard(about[1]), 1, "%s" % about[1])
		check_eq(_heard(about[2]) + _heard(&"robot_charge"), 0, "and nothing else")
	boss.fired.emit(boss.global_position, Vector3.UP)
	check_eq(_heard(&"barrels"), 0, "the first shot cuts it")
	_quiet()
	boss.begin(Miniboss.Attack.SLAM)
	boss.state = Walker.State.SHOOTING
	boss.stepped.emit(boss.global_position, 1.0)
	check_eq(_heard(&"ram"), 1, "down")
	check_eq(_heard(&"heavy_step"), 0)
	_quiet()
	boss.state = Walker.State.WALKING
	boss.stepped.emit(boss.global_position, 0.12)
	check_eq(_heard(&"ram"), 0, "a step is a step")
	boss.opened.emit(boss.global_position)
	check_eq(_heard(&"vent"), 1, "its covers open")
	await _teardown()


## However many times it is asked for, as many as fit in the ear.
func test_nothing_piles_up() -> void:
	await _setup()
	for kind: StringName in [&"creak", &"engine_torn", &"drip"] as Array[StringName]:
		_audio.stop_all()
		for i: int in 10:
			_audio.play_flat(kind, -10.0)
		var sounding: int = (_audio.get("_flats") as Array[AudioStreamPlayer]).filter(func(flat: AudioStreamPlayer) -> bool:
			return flat.playing and flat.stream == SoundBank.sound(kind)).size()
		check_eq(sounding, AudioDirector.SAME_FLATS, kind)
	_audio.stop_all()
	_audio.play_flat(&"engine_torn")
	for i: int in 20:
		_audio.play_flat(&"creak")
	check(_is_flat_playing(&"engine_torn"), "and what matters is not cut")
	await _teardown()


func test_starting_again_stops_what_went_on() -> void:
	await _setup()
	_jump(&"bees")
	await _ticks(60)
	check(_loop(&"_swarm").playing, "they hum")
	_audio.stop_all()
	for loop: StringName in [&"_strain", &"_drag", &"_swarm", &"_bed"] as Array[StringName]:
		check(not _loop(loop).playing, loop)
	await _teardown()


## Every sound that the steps ask for by its name is in the bank: a wrong one would only be silent.
func test_every_name_in_the_code_exists() -> void:
	var asked: RegEx = RegEx.create_from_string("(?:sounded\\.emit|audio\\.play|play_flat|\\bplay)\\(&\"(\\w+)\"")
	var found: int = 0
	for folder: String in ["res://src/game", "res://src/audio"] as Array[String]:
		for file: String in DirAccess.get_files_at(folder):
			if not file.ends_with(".gd"):
				continue
			for one: RegExMatch in asked.search_all(FileAccess.get_file_as_string(folder.path_join(file))):
				var kind: StringName = one.get_string(1)
				found += 1
				check(kind in SoundBank.BAKED or kind in SoundBank.SAMPLES, "%s asks for %s" % [file, kind])
	check(found > 40, "%d were looked at" % found)


# ---- Helpers

func _loop(title: StringName) -> Node:
	return _audio.errands.get(title).get("player")


func _is_flat_playing(kind: StringName) -> bool:
	return (_audio.get("_flats") as Array[AudioStreamPlayer]).any(func(flat: AudioStreamPlayer) -> bool:
		return flat.playing and flat.stream == SoundBank.sound(kind))


func _heard(kind: StringName) -> int:
	return (_audio.get("_voices") as Array[AudioStreamPlayer3D]).filter(func(voice: AudioStreamPlayer3D) -> bool:
		return voice.playing and voice.stream == SoundBank.sound(kind)).size()


func _quiet() -> void:
	_audio.stop_all()
	(_audio.get("_last_played") as Dictionary).clear()


func _jump(id: StringName) -> void:
	var answers: Dictionary[StringName, StringName] = {&"farewell": &"stay", &"seat": &"together", &"suspicion": &"tell",
			&"truce": &"listen", &"name": &"same"}
	_main.set("mode", 2)
	_session.is_waiting = false
	_session.is_endless = false
	_campaign.title.stop()
	_campaign.model.restore({})
	while _campaign.model.current()["id"] != id:
		var step: Dictionary = _campaign.model.current()
		if step["type"] in CampaignModel.QUESTION_TYPES:
			_campaign.model.answer(answers[step["id"]])
		else:
			_campaign.model.advance()
	_campaign.set("_is_active", true)
	_session.restart()
	_campaign.call("_enter")
	_sounds.clear()


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame


func _setup() -> void:
	TestLevel.enter()
	_settings_data = Settings.data
	_settings_path = Settings.path
	Settings.path = "user://test_errand_sounds_settings_%d.cfg" % OS.get_process_id()
	Settings.data = SettingsData.new()
	Settings.data.hands_asked = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", _path)
	_campaign = _main.get("campaign")
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_session.record_path = "user://test_errand_sounds_record_%d.cfg" % OS.get_process_id()
	tree.root.add_child(_main)
	_audio = _main.get_node("World/Audio")
	for i: int in 60:
		if _main.get("is_loaded"):
			break
		await tree.physics_frame
	var start: int = Time.get_ticks_msec()
	while not SoundBank.is_complete() and Time.get_ticks_msec() - start < 20000:
		await tree.process_frame
	_sounds.clear()
	_session.sounded.connect(func(kind: StringName, _db: float, _pitch: float) -> void: _sounds.append(kind))
	_bot = GoalPlayer.new()
	_bot.player = _player
	_bot.vortex = _main.get_node("World/Vortex")
	_bot.session = _session
	_bot.hud = _main.get_node("UI/Hud")
	_bot.is_touch = false
	_bot.is_left = true
	tree.root.add_child(_bot)


func _teardown() -> void:
	_bot.let_go()
	_bot.free()
	tree.paused = false
	Engine.time_scale = 1.0
	if _campaign.is_active():
		_campaign.leave()
	await tree.process_frame
	_main.free()
	for level: String in ["reactor", "dock", "cargo_deck", "outside"] as Array[String]:
		for path: String in Level._paths(level):
			if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				ResourceLoader.load_threaded_get(path)
	TestLevel.leave()
	Settings.data = _settings_data
	Settings.apply()
	Settings.set_process(false)
	for path: String in [Settings.path, _path, "user://test_errand_sounds_record_%d.cfg" % OS.get_process_id()] as Array[String]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	Settings.path = _settings_path
