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


## The frame of a blow began at the usual speed and ends at almost none: whoever needs real
## seconds must not take it for many frames.
func test_a_blow_does_not_stretch_the_real_seconds() -> void:
	for ticks: int in [1, 2] as Array[int]:
		await _setup()
		Engine.physics_ticks_per_second = 60 * ticks
		var where: String = "%d ticks in a frame" % ticks
		var touch: TouchInput = TouchInput.new()
		touch.is_one_handed = true
		touch.assist = _main.get("_assist")
		_main.get_node("World").add_child(touch)
		_main.set("_input_source", touch)
		_main.set("_is_playing", true)
		_main.set_physics_process(true)
		await _frames(2)
		var finger: TouchInput.Finger = TouchInput.Finger.new(Vector2(300, 300))
		(touch.get("_fingers") as Dictionary)[0] = finger
		var stick: DesktopInput = DesktopInput.new()
		_main.add_child(stick)
		stick.set_process(false)
		var haptics: Haptics = _vfx.haptics
		haptics.is_handheld = true
		haptics.device = func(_milliseconds: int, _amplitude: float) -> void: pass
		Settings.data.vibration = true
		await tree.process_frame
		for i: int in ticks:
			# The blow comes in the last one, after whoever reads the fingers.
			await tree.physics_frame
		var before: float = finger.seconds
		_hurt()
		check_near(Engine.time_scale, VfxDirector.HIT_SLOW_SCALE)
		check_near(RealTime.of(1.0 / 60.0), 1.0 / 60.0, 0.0001, where)
		var rest: float = haptics.get("_left")
		check(rest > 0.0, "it vibrates")
		# The first one is still that of the blow.
		await _frames(2)
		check(_vfx.shake.get("_trauma") as float > 0.5, "the shake is whole, %s" % where)
		check(_vfx.shake.get("_kick_time") as float < 0.04, "and so is the kick")
		check(rest - (haptics.get("_left") as float) < 0.04, "one vibration does not follow another too soon")
		await _frames(4)
		check(finger.seconds - before < 0.1, "nor has the finger been there so long: %.3f, %s" % [finger.seconds - before, where])
		Engine.physics_ticks_per_second = 60
		_teardown()


## What is pressed comes before its frame begins, which already has the new scale.
class Presser:
	extends Node
	var scale: float = 1.0
	var is_pressed: bool = false
	var seconds: PackedFloat32Array = []

	func _input(event: InputEvent) -> void:
		if event is InputEventKey and (event as InputEventKey).pressed:
			is_pressed = true
			RealTime.set_scale(scale)

	func _process(delta: float) -> void:
		seconds.append(RealTime.of(delta))


func test_a_pause_does_not_stretch_the_real_seconds() -> void:
	var presser: Presser = Presser.new()
	tree.root.add_child(presser)
	for change: Vector2 in [Vector2(0.12, 1.0), Vector2(1.0, 0.12)] as Array[Vector2]:
		RealTime.set_scale(change.x)
		await _frames(3)
		presser.scale = change.y
		presser.is_pressed = false
		presser.seconds.clear()
		var event: InputEventKey = InputEventKey.new()
		event.keycode = KEY_P
		event.pressed = true
		Input.parse_input_event(event)
		await _frames(4)
		check(presser.is_pressed, "it has been pressed")
		for one: float in presser.seconds:
			check_near(one, 1.0 / 60.0, 0.0005, "from %.2f to %.2f" % [change.x, change.y])
		event.pressed = false
		Input.parse_input_event(event)
	RealTime.set_scale(1.0)
	presser.free()


## Its stick is held to turn while the blow comes.
func test_a_blow_does_not_turn_the_view_of_a_stick() -> void:
	await _setup()
	_main.set("_is_playing", true)
	_main.set_physics_process(true)
	Input.action_press(&"look_right", 1.0)
	await _frames(4)
	var most: float = 0.0
	var usual: float = 0.0
	for i: int in 14:
		var before: float = _player.look_yaw
		if i == 4:
			usual = most
			await tree.physics_frame
			_hurt()
		await tree.process_frame
		most = maxf(most, absf(angle_difference(before, _player.look_yaw)))
	Input.action_release(&"look_right")
	check(usual > 0.0, "it turns")
	check(most < usual * 1.6, "as always: %.2f and %.2f degrees" % [rad_to_deg(usual), rad_to_deg(most)])
	_teardown()


## A blink of slow motion is only for the eyes.
func test_a_blow_does_not_bend_the_sounds() -> void:
	await _setup()
	_hurt()
	check_eq(AudioDirector.tempo(), 1.0, "a blow")
	_vfx.warp.cancel()
	_vfx.warp.slow(VfxDirector.SLOW_SCALE, VfxDirector.SLOW_SECONDS)
	check(AudioDirector.tempo() < 0.8, "the last one of a wave")
	_teardown()


func test_the_slow_motion_that_takes_more_time_wins() -> void:
	await _setup()
	_hurt()
	_session.multi_killed.emit(2, Vector3.ZERO)
	check_near(Engine.time_scale, VfxDirector.STROKE_SLOW_SCALE, 0.001, "two at once after a blow")
	_session.health = HealthModel.new()
	_hurt()
	check_near(Engine.time_scale, VfxDirector.STROKE_SLOW_SCALE, 0.001, "and a blow after two at once")
	_teardown()


func test_nothing_goes_on_when_the_control_is_lost() -> void:
	await _setup()
	_player.teleport(Vector3.ZERO)
	_main.set("_is_playing", true)
	await _ticks(5)
	_hurt()
	await _ticks(1)
	_main.set("mode", 0)
	_main.call("_refresh")
	var at: Vector3 = _player.global_position
	await _ticks(60)
	check(_player.global_position.distance_to(at) < 0.01, "where they were")
	_teardown()


func test_the_whine_of_the_charge_ends_with_the_shot() -> void:
	await _setup()
	var walker: Walker = _session.spawn_enemy(&"walker", Vector3(0, 0, -12)) as Walker
	var drone: Drone = _session.spawn_enemy(&"drone", Vector3(3, 5, -12)) as Drone
	var other: Walker = _session.spawn_enemy(&"walker", Vector3(4, 0, -12)) as Walker
	for enemy: Enemy in [walker, drone, other] as Array[Enemy]:
		enemy.set_physics_process(false)
	var whines: Callable = func() -> int:
		return _audio._voices.filter(func(one: AudioStreamPlayer3D) -> bool:
				return one.playing and one.stream == SoundBank.sound(&"robot_charge")).size()
	walker.charging_started.emit(walker, 1.0)
	await _ticks(6)
	other.charging_started.emit(other, 1.0)
	check_eq(whines.call(), 2)
	drone.fired.emit(drone.to_global(Drone.MUZZLE), Vector3.BACK)
	check_eq(whines.call(), 2, "a drone beside them has shot")
	walker.fired.emit(Vector3(0, 1.8, -10), Vector3.BACK)
	check_eq(whines.call(), 1, "it would cover the shot, and the other goes on")
	other.fired.emit(Vector3(4, 1.8, -10), Vector3.BACK)
	check_eq(whines.call(), 0)
	_teardown()


## A shot has its own bus and its own level, and the rest steps aside for a blow.
func test_the_shot_of_a_walker_has_its_place_in_the_mix() -> void:
	await _setup()
	var walker: Walker = _session.spawn_enemy(&"walker", Vector3(0, 0, -12)) as Walker
	walker.set_physics_process(false)
	walker.fired.emit(Vector3(0, 1.8, -10.5), Vector3.BACK)
	var voices: Array[AudioStreamPlayer3D] = _audio._voices
	var shot: int = voices.rfind_custom(func(one: AudioStreamPlayer3D) -> bool:
			return one.playing and one.stream == SoundBank.sound(&"cannon"))
	check(shot != -1, "it is heard")
	check_eq(voices[shot].bus, AudioMix.SHOTS)
	check_near(voices[shot].volume_db, AudioDirector.LEVEL_DB + 2.0)
	check_near(voices[shot].max_db, AudioDirector.LEVEL_DB + 2.0, 0.001, "also from near")
	var body: int = voices.rfind_custom(func(one: AudioStreamPlayer3D) -> bool:
			return one.playing and one.stream == SoundBank.sound(&"robot_shot"))
	check_eq(voices[body].bus, AudioMix.EFFECTS)
	check_near(voices[body].max_db, AudioDirector.LEVEL_DB, 0.001, "no more than the usual")
	for bus: StringName in [AudioMix.MUSIC, AudioMix.EFFECTS] as Array[StringName]:
		var index: int = AudioServer.get_bus_index(bus)
		var aside: AudioEffectCompressor = null
		for i: int in AudioServer.get_bus_effect_count(index):
			var one: AudioEffectCompressor = AudioServer.get_bus_effect(index, i) as AudioEffectCompressor
			if one != null and one.sidechain == AudioMix.BLOWS:
				aside = one
		check(aside != null, "%s steps aside" % bus)
		check(aside.threshold >= -30.0 and aside.threshold <= -22.0, "only for a blow: %.0f dB" % aside.threshold)
		check(aside.ratio >= 2.0 and aside.ratio <= 3.0, "and not to silence: %.1f" % aside.ratio)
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


func test_nothing_is_left_for_the_next_place() -> void:
	await _setup()
	_player.teleport(Vector3(20, 0, 0))
	_session.fire(Vector3(0, 1.4, -26), Vector3.FORWARD)
	var walker: Walker = _session.spawn_enemy(&"walker", Vector3(0, 0, -12)) as Walker
	walker.hit(1000.0, Vector3(0, 1.5, 5))
	await _ticks(30)
	check(_vfx.remains.marks.count() > 0 and _vfx.wreckage.count() > 0, "a mess")
	_session.go_to(&"dock")
	check_eq(_vfx.remains.marks.count(), 0, "marks")
	check_eq(_vfx.remains.splinters.count(), 0, "chips")
	check_eq(_vfx.wreckage.count(), 0, "pieces")
	check((_vfx.get("_late") as Array).is_empty(), "nor what was to come")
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


## The chest does move with each shot, and the cannons with it: only a little.
func test_a_whole_volley_goes_where_it_should() -> void:
	await _setup()
	_session.is_harmless = true
	_player.teleport(Vector3(0, 0, 14))
	var guardian: Guardian = _session.spawn_enemy(&"guardian") as Guardian
	await _ticks(5)
	guardian.set("phase", 3)
	guardian.global_position = Vector3(0, guardian.global_position.y, -6)
	var origins: Array[Vector3] = []
	var most: Array[float] = [0.0, 0.0]
	guardian.fired.connect(func(from: Vector3, direction: Vector3) -> void:
		origins.append(from)
		var target: Vector3 = from.direction_to(_player.vortex_center())
		most[1] = maxf(most[1], direction.angle_to(target)))
	guardian.call("_begin", Guardian.Attack.VOLLEY)
	var shots: int = Guardian.VOLLEY_SHOTS[2]
	for i: int in 400:
		if origins.size() == shots:
			break
		await tree.physics_frame
	check_eq(origins.size(), shots)
	for i: int in range(2, origins.size()):
		most[0] = maxf(most[0], origins[i].distance_to(origins[i % 2]))
	check(most[0] < 0.35, "each cannon shoots from where it did: %.2f m" % most[0])
	check(most[1] < 0.01, "at who stands still: %.3f" % most[1])
	_teardown()


func test_the_recoil_of_a_drone_comes_back() -> void:
	await _setup()
	var drone: Drone = _session.spawn_enemy(&"drone", Vector3(0, 4, -12)) as Drone
	drone.set_physics_process(false)
	var model: Node3D = drone.get("_model")
	drone.call("_shoot")
	drone.call("_pose", STEP)
	check(model.position.z > Drone.RECOIL * 0.5, "back: %.2f" % model.position.z)
	for i: int in 45:
		drone.call("_pose", STEP)
	check(model.position.z < 0.02, "and where it was: %.2f" % model.position.z)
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
