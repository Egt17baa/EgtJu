extends TestCase
## With a motor that only writes down what it is asked: nothing here can vibrate.

var _record_path: String = "user://test_haptics_%d.cfg" % OS.get_process_id()
var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _haptics: Haptics
## Milliseconds and amplitude.
var _pulses: Array[Vector2] = []


func test_only_if_the_player_wants_it_and_there_is_a_motor() -> void:
	await _setup()
	_haptics.play(Haptics.Pulse.HURT)
	check_eq(_pulses.size(), 1, "with everything on")
	Settings.data.vibration = false
	await _expect_nothing("they did not ask for it")
	Settings.data.vibration = true
	_haptics.is_handheld = false
	await _expect_nothing("a desktop")
	_teardown()
	await _setup(false)
	check(not Settings.data.vibration, "off until they say so")
	check_eq(_haptics.is_handheld, OS.has_feature("mobile"))
	check_eq(_haptics.device, Callable(Input, &"vibrate_handheld"))
	_teardown()


func test_what_is_felt() -> void:
	await _setup()
	var hurt: Callable = func() -> void:
		_session.call("_hurt", 10.0, GameSession.HurtCause.SHOT, Vector3(0, 1, -9))
	var shielded: Callable = func() -> void: _vortex.shielded.emit(Vector3.UP)
	var burst: Callable = func() -> void: _vortex.overloaded.emit(_player.vortex_center())
	var struck: Callable = func() -> void: _session.struck.emit(_player.global_position, 2.4)
	for about: Array in [[hurt, Haptics.Pulse.HURT], [shielded, Haptics.Pulse.SHIELD], [burst, Haptics.Pulse.OVERLOAD],
			[struck, Haptics.Pulse.STRIKE]] as Array[Array]:
		await _rested()
		_session.health = HealthModel.new()
		(about[0] as Callable).call()
		check_eq(_pulses, [Haptics.PULSES[about[1]]] as Array[Vector2], Haptics.Pulse.find_key(about[1]))
	for pulse: Haptics.Pulse in Haptics.PULSES:
		var about: Vector2 = Haptics.PULSES[pulse]
		check(about.x >= 20.0 and about.x <= 90.0 and about.y > 0.0 and about.y <= 1.0, "short")
		check(about.y <= Haptics.PULSES[Haptics.Pulse.HURT].y, "a hit is the strongest")
	_teardown()


func test_a_launch_is_felt_only_if_it_finds_somebody() -> void:
	await _setup()
	var piece: Debris = Debris.create(Debris.Kind.CRATE)
	piece.position = Vector3(0, 5, 0)
	_main.get_node("World/DebrisSpawner").add_child(piece)
	_vortex.launched.emit(piece)
	# And again: it is the same piece.
	_vortex.launched.emit(piece)
	await _rested()
	piece.impacted.emit(piece, null, Vector3.ZERO)
	check_eq(_pulses.size(), 0, "a wall")
	var drone: Drone = _session.spawn_drone(Vector3(0, 3, -12))
	drone.set_physics_process(false)
	piece.impacted.emit(piece, drone, Vector3.ZERO)
	check_eq(_pulses, [Haptics.PULSES[Haptics.Pulse.IMPACT]] as Array[Vector2])
	_teardown()


func test_what_bursts_far_away_is_weaker() -> void:
	await _setup()
	var amplitudes: Array[float] = []
	for metres: float in [0.0, 7.0, 12.0, 30.0] as Array[float]:
		await _rested()
		_session.struck.emit(_player.global_position + Vector3(metres, 0, 0), 2.4)
		amplitudes.append(_pulses[0].y if not _pulses.is_empty() else 0.0)
	check(amplitudes[0] > amplitudes[1] and amplitudes[1] > amplitudes[2] and amplitudes[2] > 0.0, str(amplitudes))
	check_eq(amplitudes[3], 0.0, "nothing from there")
	_teardown()


func test_one_at_a_time_and_the_stronger_first() -> void:
	await _setup()
	_haptics.play(Haptics.Pulse.SHIELD)
	_haptics.play(Haptics.Pulse.IMPACT)
	_haptics.play(Haptics.Pulse.SHIELD)
	check_eq(_pulses.size(), 1, "one at a time")
	_haptics.play(Haptics.Pulse.HURT)
	check_eq(_pulses.size(), 2, "a hit cuts in")
	await _frames(8)
	_haptics.play(Haptics.Pulse.HURT)
	check_eq(_pulses.size(), 2, "it rests")
	await _frames(10)
	_haptics.play(Haptics.Pulse.IMPACT)
	check_eq(_pulses.size(), 3)
	# The worst fight: everything on every frame, for five seconds.
	await _rested()
	var total: float = 0.0
	for frame: int in 300:
		for pulse: Haptics.Pulse in Haptics.PULSES:
			_haptics.play(pulse)
		# Each one cuts the one before.
		total += _pulses[-1].x / 1000.0 if not _pulses.is_empty() else 0.0
		_pulses.clear()
		await _frames(1)
	check(total < 5.0 * 0.35, "it vibrates %.1f s of 5" % total)
	_teardown()


func test_never_outside_the_game() -> void:
	await _setup()
	_session.set_paused(true)
	await _expect_nothing("in the pause")
	_session.set_paused(false)
	_haptics.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await _expect_nothing("in the background")
	_haptics.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_haptics.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _expect_nothing("behind another app")
	_haptics.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_player.intent.absorb = true
	await _rested()
	await _frames(60)
	check_eq(_pulses.size(), 0, "nor while it only absorbs")
	_haptics.play(Haptics.Pulse.HURT)
	check_eq(_pulses.size(), 1, "and it is back")
	_main.call("go_to_menu")
	await _expect_nothing("in the menu")
	_teardown()


func _expect_nothing(where: String) -> void:
	await _rested()
	for pulse: Haptics.Pulse in Haptics.PULSES:
		_haptics.play(pulse)
	check_eq(_pulses.size(), 0, where)


## Also in a pause, when its own clock is stopped.
func _rested() -> void:
	await _frames(1)
	_haptics.set("_left", 0.0)
	_pulses.clear()


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame


func _setup(with_a_motor: bool = true) -> void:
	Settings.data = SettingsData.new()
	# A blow would slow down the clock that is measured.
	Settings.data.reduce_flashes = true
	Settings.apply()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_session.record_path = _record_path
	var spawner: DebrisSpawner = _main.get_node("World/DebrisSpawner")
	spawner.max_count = 0
	tree.root.add_child(_main)
	spawner.set_physics_process(false)
	_haptics = (_main.get_node("World/Vfx") as VfxDirector).haptics
	if with_a_motor:
		_haptics.device = func(milliseconds: int, amplitude: float) -> void:
			_pulses.append(Vector2(milliseconds, snappedf(amplitude, 0.001)))
		_haptics.is_handheld = true
		Settings.data.vibration = true
	for i: int in 60:
		if _main.get("is_loaded"):
			break
		await tree.process_frame
	_main.set_physics_process(false)
	_main.call("start_endless")
	_session.set_physics_process(false)
	_player.intent = PlayerIntent.new()
	await _rested()


func _teardown() -> void:
	tree.paused = false
	Engine.time_scale = 1.0
	_main.free()
	Settings.data = SettingsData.new()
	Settings.apply()
	Settings.set_process(false)
	DirAccess.remove_absolute(_record_path)
