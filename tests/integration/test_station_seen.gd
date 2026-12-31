extends StationCase
## What the living station is seen, heard and felt to do, and that it all goes away with it.

var _seen: StationVfx
var _audio: AudioDirector


# ---- What is seen

func test_an_arc_goes_from_the_machine_to_who_is_hit() -> void:
	await _begin(&"reactor")
	var enemy: Enemy = _calm_enemy(6.0)
	_power()
	check_eq(_seen.waves.playing(), 1, "the wave of light")
	await _ticks(2)
	check(_heard.has("arc"), "%s" % [_heard])
	check_eq(_seen.arcs.playing(), 1)
	var arc: StationArc = _seen.arcs.items[0]
	check(arc.global_position.distance_to(_machine().global_position) < 3.0, "from the machine")
	check(arc.to_global(Vector3.FORWARD).distance_to(enemy.global_position) < 0.3, "to the enemy")
	await _ticks(40)
	check_eq(_seen.arcs.playing(), 0, "short")
	await _teardown()


func test_where_the_supply_lands_is_no_red_circle() -> void:
	await _begin(&"cargo_deck")
	_calm_enemy()
	_power()
	await _ticks(2)
	check_eq(_seen.drops.playing(), _heard.count("delivered"))
	check_eq(_seen.drops.playing(), 3)
	check(StationDrop.COLOR.g > StationDrop.COLOR.r * 3.0, "green")
	check(not _session.get_children().any(func(one: Node) -> bool: return one is StrikeZone and (one as StrikeZone).is_active()), "nothing warns")
	await _ticks(50)
	check_eq(_seen.drops.playing(), 3, "until the pieces are there")
	await _ticks(100)
	check_eq(_seen.drops.playing(), 0, "and not after")
	await _teardown()


func test_the_weight_is_seen_on_every_enemy() -> void:
	await _begin(&"hangar")
	_calm_enemy()
	_calm_enemy(9.0)
	await _ticks(2)
	check(not _seen.weight.visible, "not before")
	_power()
	await _ticks(5)
	check(_seen.weight.visible, "and then it is")
	check_eq(_seen.weight.multimesh.visible_instance_count, _session.enemies.size())
	_station.grid.advance(&"hangar", 100.0)
	await _ticks(60)
	check(not _seen.weight.visible, "it goes away with it")
	await _teardown()


func test_the_repair_is_seen_only_while_it_mends() -> void:
	await _begin(&"plaza")
	_calm_enemy()
	_power()
	await _ticks(30)
	check(not _seen.motes.visible, "there is nothing to mend")
	_session.health.current = 50.0
	await _ticks(30)
	check(_seen.motes.visible, "now there is")
	_session.health.current = HealthModel.MAX
	await _ticks(60)
	check(not _seen.motes.visible, "it is done")
	await _teardown()


func test_the_pulse_is_as_wide_as_it_reaches() -> void:
	await _begin(&"beach")
	_calm_enemy()
	_power()
	await _ticks(1)
	check_eq(_heard.count("pulse"), 1)
	var reach: float = _station.systems.of(&"beach")["reach"]
	check(_seen.waves.items.any(func(wave: Effect) -> bool: return wave.is_playing() and is_equal_approx(wave.get("_radius") as float, reach)), "a ring of %.0f metres" % reach)
	await _teardown()


func test_what_was_seen_goes_with_it() -> void:
	for how: String in ["retry", "go_to_menu", "start_campaign", "crossing"]:
		await _begin(&"hangar")
		_calm_enemy()
		_power()
		await _ticks(20)
		if how == "crossing":
			await _go_in(_endless.door)
			await _until(func() -> bool: return _station.place != &"hangar", 900)
		else:
			_main.call(how)
		await _ticks(3)
		for pool: EffectPool in [_seen.arcs, _seen.waves, _seen.drops, _seen.sparks] as Array[EffectPool]:
			check_eq(pool.playing(), 0, how)
		check(not _seen.weight.visible and not _seen.motes.visible, how)
		await _teardown()


## Where it was left running, it goes on as it was: it does not start again.
func test_coming_back_is_no_start() -> void:
	await _begin(&"reactor")
	_calm_enemy()
	_power()
	await _cross()
	await _forget()
	_endless.set("_turned", (_endless.get("_turned") as int) - 2)
	await _cross()
	check(_station.place == &"reactor" and _station.is_on, "back")
	check_eq(_seen.waves.playing(), 0, "no wave")
	check(not _was_played(&"gen_start"), "nor its sound")
	await _ticks(90)
	check((_heart().get("_loop") as AudioStreamPlayer3D).playing, "but it is heard to run")
	check_eq(_machines_level(), 2.0, "with the machines of the place")
	await _teardown()


func test_nothing_is_made_while_it_works() -> void:
	await _begin(&"cargo_deck")
	_calm_enemy()
	var before: int = _seen.find_children("*", "", true, false).size()
	_power()
	for i: int in 4:
		_station.set("_beat", 0.0)
		_station.arc_struck.emit(Vector3.UP, Vector3(3, 1, 0))
		_station.pulsed.emit(Vector3.ZERO, 9.0)
		await _ticks(3)
	check_eq(_seen.find_children("*", "", true, false).size(), before, "all of it was there")
	await _teardown()


func test_with_fewer_flashes_it_is_dimmer_and_still() -> void:
	await _begin(&"reactor")
	Settings.data.reduce_flashes = true
	Settings.apply()
	_seen.clear()
	_station.arc_struck.emit(Vector3.UP, Vector3(0, 1, -9))
	var bolt: MeshInstance3D = _seen.arcs.items[0].get("_bolts")[0]
	var before: float = 0.0
	for i: int in 30:
		await _ticks(1)
		var power: float = bolt.get_instance_shader_parameter(&"power")
		check(power <= StationArc.SOFT_POWER and absf(power - before) < 0.08, "little by little: %.2f after %.2f" % [power, before])
		check_eq(bolt.get_instance_shader_parameter(&"age"), 0.0, "it does not jump")
		before = power
	_station.pulsed.emit(Vector3.ZERO, 9.0)
	var wave: MeshInstance3D = _seen.waves.items[0].get("_curtain")
	check(wave.get_instance_shader_parameter(&"power") <= 0.3, "dim")
	await _teardown()


## Out of sight, with a lot to give: only then the hud says where it is.
func test_where_it_is_is_said_when_there_is_scrap_for_it() -> void:
	await _begin(&"reactor")
	_calm_enemy()
	var to: Vector2 = Assist.angles_to(_player.global_position, _machine().global_position)
	_player.look_yaw = to.x + PI
	await _ticks(20)
	check(not _hud.is_calling(), "with nothing to give")
	_load([Debris.Kind.CAR, Debris.Kind.CAR, Debris.Kind.CARGO, Debris.Kind.CARGO])
	await _ticks(3)
	check(_hud.is_calling(), "behind them")
	_player.look_yaw = to.x
	await _ticks(20)
	check(not _hud.is_calling(), "in sight")
	_player.look_yaw = to.x + PI
	await _ticks(20)
	_power()
	check(not _hud.is_calling(), "it needs nothing more")
	_main.call("start_campaign")
	check(not _hud.is_calling(), "nor in the story")
	await _teardown()


## What is drawn for the first time stutters: all of it is, behind the loading screen, however long that takes.
func test_everything_is_drawn_while_loading() -> void:
	_open()
	var vfx: VfxDirector = _main.get_node("World/Vfx")
	_seen = _main.get_node("World/StationVfx")
	var missing: Array[String] = []
	for folder: String in ["res://src/vfx/", "res://src/game/"]:
		for file: String in DirAccess.get_files_at(folder):
			if file.get_extension() == "gdshader" and (file.begins_with("station_") or file.begins_with("generator")):
				missing.append(folder + file)
	check(missing.size() >= 8, "%s" % [missing])
	for frame: int in 3:
		check(not vfx.is_warm, "still loading")
		# A first start: a frame may take many seconds there.
		for effect: Node in _seen.get_children().filter(func(one: Node) -> bool: return one.is_processing()):
			effect.call("_process", 5.0)
		var left: Array[String] = missing.duplicate()
		for material: Material in _drawn_by(_seen):
			if material is ShaderMaterial:
				left.erase((material as ShaderMaterial).shader.resource_path)
		check(left.is_empty(), "frame %d: without %s" % [frame, left])
		for pool: EffectPool in [_seen.arcs, _seen.waves, _seen.drops, _seen.sparks] as Array[EffectPool]:
			check(pool.playing() > 0, "frame %d: every kind of effect" % frame)
		await tree.process_frame
	while not _main.get("is_loaded"):
		await tree.process_frame
	await _ticks(2)
	check_eq(_drawn_by(_seen).size(), 0, "nothing of it is left")
	await _teardown()


# ---- What is heard

func test_feeding_is_heard_to_rise() -> void:
	await _begin(&"reactor")
	_calm_enemy()
	_load([Debris.Kind.CRATE, Debris.Kind.CAR, Debris.Kind.BARREL, Debris.Kind.CARGO])
	_stand_there()
	var pitches: Array[float] = []
	_station.fed_piece.connect(func(_at: Vector3, _charge: float) -> void: pitches.append(_pitch_of(&"gen_feed")))
	await _ticks(70)
	check_eq(pitches.size(), 4)
	for i: int in range(1, pitches.size()):
		check(pitches[i] > pitches[i - 1], "%s" % [pitches])
	await _teardown()


func test_it_starts_runs_and_stops() -> void:
	await _begin(&"reactor")
	_calm_enemy()
	var loop: AudioStreamPlayer3D = _heart().get("_loop")
	check(not loop.playing, "silent until then")
	_power()
	check(_was_played(&"gen_start"), "it starts")
	check_eq(_machines_level(), 2.0, "and the place with it")
	await _ticks(100)
	check(loop.playing, "it runs")
	check(loop.global_position.distance_to(_machine().global_position) < 3.0, "there")
	var pitch: float = loop.pitch_scale
	_station.grid.advance(&"reactor", 43.0)
	await _ticks(3)
	check(loop.pitch_scale < pitch, "it is about to end")
	_station.grid.advance(&"reactor", 10.0)
	check(_was_played(&"gen_stop"), "it stops")
	check_eq(_machines_level(), 1.0)
	await _ticks(60)
	check(not loop.playing, "silent again")
	await _teardown()


func test_each_system_is_heard() -> void:
	for about: Array in [[&"reactor", &"gen_arc"], [&"cargo_deck", &"gen_drop"], [&"plaza", &"gen_repair"], [&"beach", &"gen_pulse"]] as Array[Array]:
		await _begin(about[0])
		_calm_enemy(6.0)
		_session.health.current = 50.0
		_power()
		await _ticks(3)
		check(_was_played(about[1]), "%s" % about[0])
		await _teardown()


func test_another_run_sounds_as_always() -> void:
	await _begin(&"reactor")
	_calm_enemy()
	_power()
	await _ticks(100)
	_main.call("retry")
	await _ticks(2)
	check(not (_heart().get("_loop") as AudioStreamPlayer3D).playing, "at once")
	await _until(func() -> bool: return not _station.place.is_empty(), 300)
	check_eq(_machines_level(), 1.0)
	await _teardown()


# ---- What is felt

func test_a_tick_for_each_piece_and_a_blow_when_it_starts() -> void:
	await _begin(&"reactor")
	var felt: Array[Vector2] = []
	var haptics: Haptics = (_main.get_node("World/Vfx") as VfxDirector).haptics
	haptics.device = func(milliseconds: int, amplitude: float) -> void: felt.append(Vector2(milliseconds, snappedf(amplitude, 0.001)))
	haptics.is_handheld = true
	_calm_enemy()
	_load([Debris.Kind.CRATE, Debris.Kind.CRATE, Debris.Kind.CRATE])
	_station.fed_piece.emit(Vector3.ZERO, 0.5)
	check_eq(felt, [] as Array[Vector2], "they did not ask for it")
	Settings.data.vibration = true
	_stand_there()
	await _ticks(60)
	var tick: Vector2 = Haptics.PULSES[Haptics.Pulse.FEED]
	check_eq(felt, [tick, tick, tick] as Array[Vector2])
	_station.fed_piece.emit(Vector3.ZERO, 1.0)
	_power()
	check_eq(felt[-1], Haptics.PULSES[Haptics.Pulse.START], "over the last tick")
	check(Haptics.PULSES[Haptics.Pulse.START].y > tick.y * 2.0, "firm")
	Settings.data.vibration = false
	await _teardown()


# ---- With one hand

func test_what_is_being_fed_is_not_launched_by_itself() -> void:
	for hands: SettingsData.Hands in [SettingsData.Hands.LEFT, SettingsData.Hands.BOTH] as Array[SettingsData.Hands]:
		await _begin(&"reactor")
		var assist: Assist = _main.get("_assist")
		assist.auto_launch = true
		assist.is_one_handed = hands != SettingsData.Hands.BOTH
		var launched: Array[Debris] = []
		_vortex.launched.connect(func(piece: Debris) -> void: launched.append(piece))
		_stand_there()
		var enemy: Enemy = _calm_enemy(5.0)
		enemy.health = 100000.0
		_look_at(enemy)
		await _ticks(30)
		_load([Debris.Kind.CAR, Debris.Kind.CARGO, Debris.Kind.CARGO, Debris.Kind.CARGO, Debris.Kind.BARREL])
		await _ticks(90)
		check_eq(launched.size(), 0, "%d: all of it for the generator" % hands)
		# And what one hand picks up from the floor meanwhile.
		check(_station.grid.charge(&"reactor") >= 62.0 / PowerGrid.FULL - 0.001, "%d: %.2f" % [hands, _station.grid.charge(&"reactor")])
		check(_machine().covers(_player.global_position), "%d: nobody moves them" % hands)
		# Once it takes no more, they defend themselves as always.
		_power()
		_look_at(enemy)
		_load([Debris.Kind.CAR, Debris.Kind.CARGO, Debris.Kind.CARGO, Debris.Kind.CARGO])
		await _ticks(60)
		check(not launched.is_empty(), "%d: full, it launches" % hands)
		await _teardown()


# ---- Helpers

func _drawn_by(who: Node) -> Array[Material]:
	var found: Array[Material] = []
	for node: Node in who.find_children("*", "GeometryInstance3D", true, false):
		var part: GeometryInstance3D = node as GeometryInstance3D
		if not part.is_visible_in_tree():
			continue
		var mesh: Mesh = (part as MeshInstance3D).mesh if part is MeshInstance3D else (part as MultiMeshInstance3D).multimesh.mesh
		if part.material_override != null:
			found.append(part.material_override)
			continue
		for i: int in mesh.get_surface_count():
			found.append(mesh.surface_get_material(i))
	return found


func _begin(place: StringName) -> void:
	await _setup(place)
	_seen = _main.get_node("World/StationVfx")
	_audio = _main.get_node("World/Audio")
	SoundBank.finish()
	await _until(func() -> bool: return _endless.crossing == EndlessDirector.Crossing.NONE, 300)
	_session.clear_enemies()
	_session.director.set("_to_spawn", 0)
	check_eq(_station.place, place)
	await _forget()


## What has been played until now does not count.
func _forget() -> void:
	(_audio.get("_last_played") as Dictionary).clear()
	await _ticks(1)


func _calm_enemy(away: float = 0.0) -> Enemy:
	var at: Vector3 = _session.ground().farthest(_player.global_position)
	if away > 0.0:
		var inwards: Vector3 = Station.middle_of(_session.ground()) - _machine().global_position
		at = _machine().global_position + Vector3(inwards.x, 0.0, inwards.z).normalized() * away
	var enemy: Enemy = _session.spawn_enemy(&"drone", at + Vector3.UP * 3.0)
	enemy.set_physics_process(false)
	return enemy


func _look_at(enemy: Enemy) -> void:
	var angles: Vector2 = Assist.angles_to(CameraRig.aim_origin(_player), enemy.global_position)
	_player.look_yaw = angles.x
	_player.look_pitch = angles.y


func _heart() -> StationSounds:
	return _main.get_node("World/StationSounds")


func _was_played(kind: StringName) -> bool:
	return (_audio.get("_last_played") as Dictionary).has(kind)


func _pitch_of(kind: StringName) -> float:
	var pitch: float = 0.0
	for voice: AudioStreamPlayer3D in _audio.get("_voices") as Array[AudioStreamPlayer3D]:
		if voice.stream == SoundBank.sound(kind):
			pitch = voice.pitch_scale
	return pitch


func _machines_level() -> float:
	return (_audio.machines.get("_sources") as Array[MachineSounds.Source])[0].wanted
