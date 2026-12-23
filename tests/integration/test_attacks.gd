extends TestCase
## The weight of the attacks: what is seen, heard and felt of them. What they do to the health,
## and when, does not change with it.

const STEP: float = 1.0 / 60.0

var _record_path: String = "user://test_attacks_%d.cfg" % OS.get_process_id()
var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _vfx: VfxDirector
var _audio: AudioDirector


func test_the_rules_are_the_same() -> void:
	check_eq([Projectile.SPEED, Projectile.SECONDS, Projectile.SHIELD_RADIUS, GameSession.SHOT_DAMAGE],
			[14.0, 4.0, 1.9, 10.0])
	check_eq([Drone.WARNING_SECONDS, Drone.FIRE_INTERVAL, Guardian.VOLLEY_WARNING, Guardian.VOLLEY_INTERVAL,
			Guardian.STRIKE_DAMAGE, Guardian.STOMP_DAMAGE], [0.7, 2.6, 1.0, 0.15, 8.0, 15.0])
	await _setup()
	# However large it is seen, it arrives at the same time and hurts the same.
	for weight: float in [0.85, 1.6] as Array[float]:
		_session.health = HealthModel.new()
		_player.teleport(Vector3.ZERO)
		var shot: Projectile = _session.fire(Vector3(0, 1.4, -10), Vector3.BACK, weight)
		var ticks: int = 0
		while shot.is_flying() and ticks < 120:
			await tree.physics_frame
			ticks += 1
		check_eq(ticks, 43, "at %s" % weight)
		check_eq(_session.health.current, 90.0)
		await _calm()
	# Nor does it touch anything on its way that it did not.
	_session.health = HealthModel.new()
	_player.teleport(Vector3(0.6, 0, 0))
	_session.fire(Vector3(0, 1.4, -10), Vector3.BACK, 1.6)
	await _ticks(60)
	check_eq(_session.health.current, 100.0, "it goes by")
	_teardown()


func test_a_blow_throws_the_player_away_a_little() -> void:
	await _setup()
	_player.teleport(Vector3.ZERO)
	await _ticks(5)
	_shoot(Vector3(0, 1.4, -10))
	await _calm()
	var moved: Vector3 = _player.global_position
	check_near(moved.z, Player.SHOVE_METRES, 0.03, "away from the shot")
	check(moved.z < 0.6 and Player.SHOVE_SECONDS < 0.25, "and little and soon: it is theirs to move")
	check_near(moved.x, 0.0, 0.01)
	check_near(moved.y, 0.0, 0.02, "on the floor")
	check_eq(_player.velocity * Vector3(1, 0, 1), Vector3.ZERO, "the enemies do not see them run")
	# Whoever runs does not lose their way.
	_player.teleport(Vector3.ZERO)
	_player.intent.move = Vector2(1, 0)
	await _ticks(20)
	_shoot(_player.vortex_center() + Vector3(0, 0, -3))
	await _ticks(1)
	check_near(_player.velocity.x, Player.BASE_SPEED, 0.01)
	_teardown()


func test_a_blow_never_throws_the_player_into_anything() -> void:
	await _setup()
	# Against the wall of the test room.
	_player.teleport(Vector3(0, 0, Arena.HALF_SIZE - 0.45))
	for i: int in 3:
		_session.health = HealthModel.new()
		_shoot(_player.vortex_center() + Vector3(0, 0, -3))
		await _calm()
	check(_player.global_position.z <= Arena.HALF_SIZE - 0.39, "at %.2f" % _player.global_position.z)
	# On the last bit of a box: there is no floor behind.
	var box: Vector3 = Vector3(16, 2.4, 19)
	_player.teleport(box + Vector3(0, 0, 1.9))
	await _ticks(10)
	_session.health = HealthModel.new()
	_shoot(_player.vortex_center() + Vector3(0, 0, -3))
	await _calm()
	check(_player.global_position.y > 2.3, "still up there: %s" % _player.global_position)
	_teardown()


func test_nothing_throws_a_player_without_the_control() -> void:
	await _setup()
	_player.teleport(Vector3.ZERO)
	_session.is_harmless = true
	_shoot(Vector3(0, 1.4, -4))
	await _ticks(40)
	check_near(_player.global_position.z, 0.0, 0.001, "nothing hurts there")
	_session.is_harmless = false
	_shoot(Vector3(0, 1.4, -4))
	await _until_hurt()
	_player.teleport(Vector3(1, 0, 1))
	await _calm()
	check(_player.global_position.distance_to(Vector3(1, 0, 1)) < 0.03, "a new scene starts where it says")
	# The burst comes from the player: nowhere to go.
	_session.health = HealthModel.new()
	_vortex.overloaded.emit(_player.vortex_center())
	await _ticks(20)
	check(_player.global_position.distance_to(Vector3(1, 0, 1)) < 0.03, "it does not move them")
	_teardown()


func test_the_view_turns_to_the_blow() -> void:
	await _setup()
	_player.teleport(Vector3.ZERO)
	await _ticks(3)
	for side: float in [-1.0, 1.0] as Array[float]:
		_vfx.shake.stop()
		_vfx.shake.kick(Vector3(side, 0, 0))
		var most: Vector3 = Vector3.ZERO
		for i: int in 30:
			await tree.process_frame
			if absf(_vfx.shake.offset().y) > absf(most.y):
				most = _vfx.shake.offset()
		check_near(most.y, -side * CameraShake.KICK, 0.006, "to its side")
		check(most.x > 0.0, "and up")
		check_eq(_vfx.shake.offset(), Vector3.ZERO, "and comes back")
	# The aim does not move.
	var aim: Vector3 = _player.aim_direction()
	_vfx.shake.kick(Vector3.RIGHT)
	await tree.process_frame
	check_eq(_player.aim_direction(), aim)
	_teardown()


func test_a_blow_stops_time_for_an_instant() -> void:
	await _setup()
	_hurt()
	check_near(Engine.time_scale, VfxDirector.HIT_SLOW_SCALE)
	var frames: int = 0
	while Engine.time_scale < 1.0 and frames < 60:
		await tree.process_frame
		frames += 1
	check(frames <= 14, "%d frames" % frames)
	Settings.data.reduce_flashes = true
	Settings.apply()
	_session.health = HealthModel.new()
	_vfx.shake.stop()
	_hurt()
	check_eq(Engine.time_scale, 1.0, "not with reduced flashes")
	await _frames(3)
	check_eq(_vfx.shake.offset(), Vector3.ZERO, "nor does the view move")
	check_eq(_session.health.current, 90.0, "but it hurts")
	_teardown()


func test_a_stronger_slow_motion_stays() -> void:
	await _setup()
	_vfx.warp.slow(VfxDirector.SLOW_SCALE, VfxDirector.SLOW_SECONDS)
	_hurt()
	check_near(Engine.time_scale, VfxDirector.SLOW_SCALE)
	_session.health = HealthModel.new()
	_session.health.current = 5.0
	_vfx.warp.cancel()
	_hurt()
	check_near(Engine.time_scale, VfxDirector.DEATH_SLOW_SCALE, 0.001, "the end is not cut")
	_teardown()


func test_the_whine_of_the_charge_ends_with_the_shot() -> void:
	await _setup()
	var whine: Callable = func() -> bool:
		return _audio._voices.any(func(one: AudioStreamPlayer3D) -> bool:
				return one.playing and one.stream == SoundBank.sound(&"robot_charge"))
	_audio.play(&"robot_charge", Vector3(0, 1, -10))
	_session.fire(Vector3(0, 1.4, 5), Vector3.BACK)
	check(whine.call() as bool, "another one, far away")
	_session.fire(Vector3(0, 1.4, -9), Vector3.BACK)
	check(not (whine.call() as bool), "it would cover the shot")
	_teardown()


func test_the_shots_leave_a_mark_where_they_hit() -> void:
	await _setup()
	_player.teleport(Vector3(20, 0, 0))
	var nodes: int = tree.get_node_count()
	_session.fire(Vector3(0, 1.4, -26), Vector3.FORWARD)
	check_eq(_vfx.shot_bursts.playing(), 1, "it lights up as it leaves")
	await _ticks(30)
	var marks: Swarm = _vfx.remains.marks
	check_eq(marks.count(), 1)
	var mark: Transform3D = marks.item(0)
	check_near(mark.origin.z, -Arena.HALF_SIZE, 0.05, "on the wall")
	check(mark.basis.z.cross(mark.basis.x).normalized().dot(Vector3.BACK) > 0.99, "flat against it")
	# Up, and out in the air.
	marks.clear()
	_session.fire(Vector3(0, 0.5, 0), (Vector3.UP + Vector3.BACK * 0.02).normalized())
	await _ticks(roundi(Projectile.SECONDS * 60.0) + 5)
	check_eq(marks.count(), 0, "nothing to burn in the air")
	# A wave of the storm is one flash.
	_vfx.shot_bursts.stop()
	for i: int in Guardian.STORM_SHOTS:
		_session.fire(Vector3(0, 3, -20), Vector3.BACK.rotated(Vector3.UP, i * 0.2 - 1.2), 1.6)
	check_eq(_vfx.shot_bursts.playing(), 1)
	check_eq(tree.get_node_count(), nodes, "nothing is made for a shot")
	_teardown()


func test_a_near_miss_is_felt() -> void:
	await _setup()
	_player.teleport(Vector3.ZERO)
	for about: Array in [[1.5, 1], [6.0, 0]] as Array[Array]:
		var passed: Array[Vector3] = []
		var shot: Projectile = _session.fire(Vector3(about[0], 1.4, -10), Vector3.BACK)
		var listen: Callable = func(at: Vector3) -> void: passed.append(at)
		shot.passed.connect(listen)
		await _ticks(80)
		shot.passed.disconnect(listen)
		check_eq(passed.size(), about[1], "%s m away, once" % about[0])
	_teardown()


func test_the_guardian_shoots_the_largest() -> void:
	await _setup()
	var sizes: Array[float] = []
	for kind: StringName in [&"drone", &"walker", &"guardian"] as Array[StringName]:
		var enemy: Enemy = _session.spawn_enemy(kind, Vector3(0, 2, -15))
		enemy.set_physics_process(false)
		enemy.fired.emit(Vector3(0, 6, -10), Vector3.UP)
		var shot: Projectile = _session.projectiles[-1]
		await _ticks(30)
		sizes.append((shot.get("_visual") as Node3D).basis.get_scale().x)
	check(sizes[0] < sizes[1] and sizes[1] < sizes[2], str(sizes))
	_teardown()


## It is the smallest, and it has to be seen across the room.
func test_the_shot_of_a_drone_is_easy_to_see() -> void:
	await _setup()
	var shooter: Enemy = _session.spawn_enemy(&"drone", Vector3(8, 6, 0))
	shooter.can_fire = false
	var drone: Projectile = _session.fire(Vector3(0, 6, 0), Vector3.FORWARD, shooter.shot_weight)
	var walker: Projectile = _session.fire(Vector3(0, 6, 0), Vector3.FORWARD)
	await _ticks(40)
	var boxes: Array[AABB] = []
	for shot: Projectile in [drone, walker] as Array[Projectile]:
		var visual: MeshInstance3D = shot.get("_visual")
		boxes.append(Transform3D(visual.basis, Vector3.ZERO) * visual.mesh.get_aabb())
	check(boxes[0].size.x > boxes[1].size.x, "wider: %.2f" % boxes[0].size.x)
	check(boxes[0].size.z > boxes[1].size.z * 1.4, "with a longer wake: %.2f" % boxes[0].size.z)
	check_near(drone.position.z, walker.position.z, 0.001, "and it flies the same")
	drone.weight = 1.0
	drone.launch(Vector3(0, 6, 0), Vector3.FORWARD)
	check_eq((drone.get("_visual") as MeshInstance3D).mesh, (walker.get("_visual") as MeshInstance3D).mesh,
			"the next one may be of somebody else")
	_teardown()


## The recoil is only seen: the next shot of a burst leaves from where it did.
func test_the_recoil_does_not_move_the_aim() -> void:
	await _setup()
	var walker: Walker = _session.spawn_enemy(&"walker", Vector3(0, 0, -12)) as Walker
	var guardian: Guardian = _session.spawn_enemy(&"guardian") as Guardian
	for enemy: Enemy in [walker, guardian] as Array[Enemy]:
		enemy.set_physics_process(false)
	var before: Vector3 = walker.call("_muzzle")
	walker.call("_kick_back")
	walker.call("_recover", STEP)
	check((walker.get("_rig") as Node3D).rotation.x < 0.0, "it leans back")
	check((walker.call("_muzzle") as Vector3).distance_to(before) < 0.001, "from the same place")
	for i: int in 60:
		walker.call("_recover", STEP)
	check_eq((walker.get("_rig") as Node3D).rotation.x, 0.0, "and stands again")
	before = guardian.call("_muzzle", 0)
	(guardian.get("_recoil") as Array[float])[0] = Guardian.RECOIL
	guardian.call("_apply_pose")
	check((guardian.call("_muzzle", 0) as Vector3).distance_to(before) < 0.001, "nor that of the guardian")
	_teardown()


func test_a_piece_that_comes_in_is_quieter_in_a_crowd() -> void:
	await _setup()
	var volumes: Array[float] = []
	for i: int in 6:
		(_audio.get("_last_played") as Dictionary).clear()
		_audio.call("_on_absorbed", null)
		volumes.append((_audio.get("_voices") as Array[AudioStreamPlayer3D])[-1].volume_db)
	for i: int in 5:
		check(volumes[i + 1] < volumes[i] or is_equal_approx(volumes[i], AudioDirector.PIECE_LEAST_DB + AudioDirector.LEVEL_DB),
				str(volumes))
	check(volumes[5] <= volumes[0] - 10.0, "%s, and then %s" % [volumes[0], volumes[5]])
	await _frames(180)
	_audio.call("_on_absorbed", null)
	check_near((_audio.get("_voices") as Array[AudioStreamPlayer3D])[-1].volume_db, volumes[0], 0.01, "alone again")
	_teardown()


func test_the_glove_hums_softly() -> void:
	await _setup()
	var hum: AudioStreamPlayer = _audio.get("_hum")
	var calm: float = 0.0
	_player.intent.absorb = true
	await _frames(6)
	check(hum.volume_db < AudioDirector.HUM_DB - 6.0, "it does not jump in: %.1f" % hum.volume_db)
	await _frames(180)
	calm = hum.pitch_scale
	while _vortex.model.load_ratio() < 0.9:
		var piece: Debris = Debris.create(Debris.Kind.CAR)
		piece.position = _player.vortex_center() + Vector3(0, 0, -2)
		_main.get_node("World/DebrisSpawner").add_child(piece)
		_vortex.call("_capture", piece)
	await _frames(30)
	check(hum.pitch_scale > calm * 1.02 and hum.pitch_scale < calm * 1.2, "%.2f to %.2f" % [calm, hum.pitch_scale])
	check(hum.volume_db < EnemySounds.ALARM_DB.x - 6.0, "far under a warning")
	_player.intent.absorb = false
	_teardown()


## On a bus of its own, that turns the rest down.
func test_a_blow_is_heard_over_the_rest() -> void:
	await _setup()
	for i: int in AudioDirector.VOICES * 2:
		(_audio.get("_last_played") as Dictionary).clear()
		_audio.play(&"explosion", Vector3.ZERO)
	_hurt()
	_vortex.shielded.emit(Vector3.UP)
	for about: Array in [["_blow", &"hurt"], ["_clang", &"shield"]] as Array[Array]:
		var voice: AudioStreamPlayer3D = _audio.get(about[0])
		check(voice.playing and voice.stream == SoundBank.sound(about[1]), about[0])
		check_eq(voice.bus, AudioMix.BLOWS)
	for bus: StringName in [AudioMix.MUSIC, AudioMix.EFFECTS] as Array[StringName]:
		var index: int = AudioServer.get_bus_index(bus)
		var aside: int = 0
		for i: int in AudioServer.get_bus_effect_count(index):
			var effect: AudioEffectCompressor = AudioServer.get_bus_effect(index, i) as AudioEffectCompressor
			aside += int(effect != null and effect.sidechain == AudioMix.BLOWS)
		check_eq(aside, 1, bus)
	_audio.stop_all()
	check(not (_audio.get("_blow") as AudioStreamPlayer3D).playing, "and it stops with the rest")
	_teardown()



## Something that hits them right now.
func _hurt() -> void:
	_session.call("_hurt", GameSession.SHOT_DAMAGE, GameSession.HurtCause.SHOT, _player.global_position + Vector3(0, 1.4, -9))


func _shoot(from: Vector3) -> void:
	_session.fire(from, from.direction_to(_player.vortex_center()))


func _until_hurt() -> void:
	var before: float = _session.health.current
	for i: int in 120:
		if _session.health.current < before:
			return
		await tree.physics_frame


## Until the shot has come, and all that it causes is over.
func _calm() -> void:
	await _ticks(90)


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
	await tree.process_frame


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame


func _setup() -> void:
	Settings.data = SettingsData.new()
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
	_vfx = _main.get_node("World/Vfx")
	_audio = _main.get_node("World/Audio")
	for i: int in 60:
		if _main.get("is_loaded"):
			break
		await tree.process_frame
	_main.set_physics_process(false)
	_main.call("start_endless")
	_session.set_physics_process(false)
	Arena.enter(_session)
	_player.intent = PlayerIntent.new()
	await _ticks(3)


func _teardown() -> void:
	tree.paused = false
	Engine.time_scale = 1.0
	_main.free()
	Settings.data = SettingsData.new()
	Settings.apply()
	Settings.set_process(false)
	DirAccess.remove_absolute(_record_path)
