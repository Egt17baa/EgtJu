extends TestCase
## The two endings that are walked, in their real rooms and with real keys and fingers.

const TICK: float = 1.0 / 60.0

var _settings_path: String
var _settings_data: SettingsData
var _path: String = "user://test_marks_%d.cfg" % OS.get_process_id()

var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _hud: Hud
var _marks: Marks
var _bot: GoalPlayer
var _ends: int = 0
## Of the ones that depend on an answer, which ones are shown.
var _answers: Array[StringName] = [&"farewell/stay", &"suspicion/hide", &"truce/listen"]
var _seconds: float = 0.0
var _said: Array[String] = []


# ---- To the end, with each hand

func test_close_with_one_finger() -> void:
	await _play_whole(&"close_shift", SettingsData.Hands.LEFT, true, 30.0, 60.0)


func test_close_with_the_keys_of_the_right_hand() -> void:
	await _play_whole(&"close_shift", SettingsData.Hands.RIGHT, false, 30.0, 60.0)


func test_release_with_one_finger() -> void:
	await _play_whole(&"release_run", SettingsData.Hands.RIGHT, true, 30.0, 60.0)


func test_release_with_the_keys_of_the_left_hand() -> void:
	await _play_whole(&"release_run", SettingsData.Hands.LEFT, false, 30.0, 60.0)


func test_the_words_for_the_other_answers_have_their_time_too() -> void:
	_answers = [&"farewell/go", &"suspicion/tell", &"truce/fire"]
	await _play_whole(&"release_run", SettingsData.Hands.LEFT, true, 30.0, 60.0)
	await _play_whole(&"close_shift", SettingsData.Hands.LEFT, true, 30.0, 60.0)


func _play_whole(id: StringName, hands: int, is_touch: bool, least: float, most: float) -> void:
	await _setup(id, hands, is_touch)
	_hud.barks.line_shown.connect(_check_its_circle)
	var before: float = _session.health.current
	await _follow(func() -> bool: return _ends > 0, most)
	check_eq(_ends, 1, "it ends once")
	check(_seconds >= least and _seconds <= most, "%s takes %.1f s" % [id, _seconds])
	print("      %s, %s, %s: %.1f s, %d lines, health %d" % [id, SettingsData.Hands.find_key(hands),
			"finger" if is_touch else "keys", _seconds, _said.size(), roundi(_session.health.current)])
	check(_session.health.current >= minf(before, Marks.LEAST_HEALTH), "nobody dies")
	check(not _session.is_over, "nor is it lost")
	var lines: int = 0
	for mark: Dictionary in _step(id)["marks"] as Array:
		lines += _shown(mark["barks"]).size()
	check_eq(_said.size(), lines, "everything is said, once")
	_check_clean()
	_teardown()


## Nobody is told about a circle that is already behind them.
func _check_its_circle(_speaker: StringName, text: String) -> void:
	var own: Array = (_marks.get("_marks") as Array)[_index()]["barks"]
	check(own.any(func(bark: Dictionary) -> bool: return bark["text"] == text), "circle %d: %s" % [_index(), text])


# ---- The circles

func test_it_starts_at_its_place_and_looks_at_the_first_circle() -> void:
	await _setup(&"close_shift")
	check(_player.global_position.distance_to(Vector3(0, 0, 22)) < 0.5, "at the start")
	check(_player.look_yaw > 0.3, "towards the first one, on the left: %.2f" % _player.look_yaw)
	check_eq(_hud.goal, Vector3(-13.5, 1.4, 1.5))
	check_eq(_session.point_of_interest, _hud.goal, "and so does the camera of one hand")
	check(_session.is_harmless, "nothing hurts")
	_teardown()


func test_leaving_a_circle_only_pauses_it() -> void:
	await _setup(&"release_run")
	_go_in()
	await _ticks(120)
	var filled: float = _filled()
	check(filled > 0.3 and filled < 0.5, "a third of the way in two seconds: %.2f" % filled)
	check_eq(_hud.goal, Vector3.INF, "no arrow inside")
	_player.teleport(Vector3(1, 0, -21))
	await _ticks(300)
	check_near(_filled(), filled, 0.02, "it waits")
	check(_hud.goal.is_finite(), "and the arrow is back")
	_go_in()
	await _ticks(240)
	check_eq(_index(), 1, "the rest is enough")
	_teardown()


func test_each_circle_can_be_left_halfway() -> void:
	for id: StringName in [&"close_shift", &"release_run"] as Array[StringName]:
		await _setup(id)
		var ticks: int = 0
		while _ends == 0 and ticks < 60 * 120:
			var goal: Vector3 = _point(_step(id)["marks"][_index()]["place"])
			var is_out: bool = (ticks / 50) % 2 == 0
			_player.teleport(goal + (Vector3(_step(id)["marks"][_index()]["radius"] + 0.5, 0, 0) if is_out else Vector3.ZERO))
			await _press_if_told()
			await _ticks(10)
			ticks += 10
		check_eq(_ends, 1, "%s ends in %.1f s" % [id, ticks * TICK])
		_teardown()


## Nothing happens to whoever stands still, and they can still finish.
func test_standing_still() -> void:
	for id: StringName in [&"close_shift", &"release_run"] as Array[StringName]:
		await _setup(id, SettingsData.Hands.LEFT)
		var from: Vector3 = _player.global_position
		await _ticks(60 * 60)
		check(_player.global_position.distance_to(from) < 0.1, "%s: nothing drags them" % id)
		check(not _session.is_over and _session.health.current >= Marks.LEAST_HEALTH, "nor hurts them for real")
		check(_marks.is_active() and _index() == 0 and _hud.goal.is_finite(), "%s: it still waits" % id)
		await _follow(func() -> bool: return _ends > 0, 60.0)
		check_eq(_ends, 1, "%s: and it can be finished" % id)
		_teardown()


## Someone who only pushes against the walls, all around.
func test_walking_into_the_walls() -> void:
	for id: StringName in [&"close_shift", &"release_run"] as Array[StringName]:
		await _setup(id, SettingsData.Hands.LEFT)
		_marks.set("_index", 2)
		_marks.call("_start_mark")
		for i: int in 8:
			_walk(Vector2.from_angle(i * TAU / 8))
			await _ticks(150)
			check(_session.arena.is_inside(_player.global_position + Vector3.UP), "%s: inside, at %s" % [id, _player.global_position])
		_walk(Vector2.ZERO)
		await _follow(func() -> bool: return _ends > 0, 60.0)
		check_eq(_ends, 1, "%s: it can still be finished" % id)
		_teardown()


func test_nothing_to_absorb_nor_to_launch() -> void:
	await _setup(&"close_shift")
	var launched: Array[Debris] = []
	_vortex.launched.connect(func(piece: Debris) -> void: launched.append(piece))
	check_eq(_vortex.model.load_mass(), 0.0, "what they carried has fallen")
	_main.set_physics_process(false)
	_player.intent = PlayerIntent.new()
	_player.intent.absorb = true
	_player.intent.launch = true
	await _ticks(60)
	check_eq(_vortex.model.load_mass(), 0.0)
	check(launched.is_empty(), "nothing flies")
	_teardown()


# ---- To close it

func test_the_next_circle_waits_for_what_it_leaves_behind() -> void:
	await _setup(&"close_shift")
	_go_in()
	await _until(func() -> bool: return _phase() == Marks.Phase.LISTENING, 600)
	check(_hud.barks.is_busy(), "ECO says what it has lost")
	check(not (_marks.get("_goal") as GoalMark).visible, "with no other circle")
	await _until(func() -> bool: return _index() == 1, 400)
	check(_said.back().begins_with("Cuando sospechaste"), "the next words come with the next circle: %s" % _said.back())
	_teardown()


func test_a_circle_ends_with_the_last_word() -> void:
	await _setup(&"close_shift")
	_go_in()
	var last: float = 0.0
	var stopped: int = 0
	while _index() == 0 and _phase() == Marks.Phase.GOING:
		await _ticks(1)
		if _filled() <= last and _filled() < 1.0:
			stopped += 1
		last = _filled()
	check(stopped <= 2, "it never looks stuck: %d ticks" % stopped)
	check_eq(_said.size(), 2, "its words, and then the ones of the end")
	_teardown()


func test_the_core_goes_out_and_comes_back_weaker() -> void:
	await _setup(&"close_shift")
	var reactor: Reactor = _session.arena as Reactor
	check_eq(reactor.dim, 0.0)
	_go_in()
	await _until(func() -> bool: return _phase() == Marks.Phase.LISTENING, 600)
	await _ticks(12)
	check_eq(reactor.dim, 1.0, "out")
	await _ticks(60)
	check_near(reactor.dim, 0.1, 0.001, "weaker")
	_marks.stop()
	check_near(reactor.dim, 0.1, 0.001, "the scene that follows starts from there")
	reactor.begin_shot(&"glove_in_cage", &"close")
	check_eq(reactor.get("_sleep"), 0.0, "and nobody sleeps yet")
	_session.restart()
	check_eq(reactor.dim, 0.0, "a new game")
	_teardown()


func test_the_pull_slows_but_never_stops() -> void:
	await _setup(&"close_shift")
	await _go_to_mark(2, Vector3(0, 0, 8))
	check_eq(_player.pull, Vector3.ZERO, "not at once")
	await _ticks(70)
	check_near(_player.pull.length(), 4.0, 0.01)
	check(_player.global_position.distance_to(Vector3(0, 0, 8)) < 0.1, "it does not take who stands still")
	_player.look_yaw = PI
	_walk(Vector2.DOWN)
	await _ticks(30)
	check_near(_player.velocity.z, 5.0, 0.05, "away from the core")
	var from: float = _player.global_position.z
	await _ticks(60)
	check(_player.global_position.z > from + 4.5, "they get there")
	_walk(Vector2.ZERO)
	_player.teleport(Vector3(0, 0, 22))
	await _ticks(3)
	check_eq(_player.pull, Vector3.ZERO, "over in the circle")
	_player.teleport(Vector3(0, 0, 10))
	await _ticks(60)
	check_eq(_player.pull, Vector3.ZERO, "and it does not come back")
	_teardown()


func test_a_slow_walk_is_pulled_less_than_it_walks() -> void:
	await _setup(&"close_shift")
	_player.set_physics_process(true)
	_main.set_physics_process(false)
	_player.look_yaw = PI
	_player.pull = Vector3(0, 0, -4)
	_player.teleport(Vector3(0, 0, 8))
	_player.intent = PlayerIntent.new()
	_player.intent.move = Vector2(0, 0.3)
	await _ticks(60)
	check_near(_player.velocity.z, 9.0 * 0.3 / 2.0, 0.02)
	_player.pull = Vector3.ZERO
	await _ticks(20)
	check_near(_player.velocity.z, 9.0 * 0.3, 0.02, "as always, without it")
	_teardown()


func test_what_lies_around_is_dragged_before_the_player() -> void:
	await _setup(&"close_shift")
	await _go_to_mark(2, Vector3(0, 0, 8))
	for piece: Debris in Debris.active.duplicate() as Array[Debris]:
		piece.free()
	var dragged: Array[Vector3] = []
	_session.scraped.connect(func(at: Vector3, _way: Vector3) -> void: dragged.append(at))
	var piece: Debris = Debris.create(Debris.Kind.CRATE)
	piece.position = Vector3(2, 0.5, 14)
	_main.get_node("World/DebrisSpawner").add_child(piece)
	await _ticks(50)
	check(dragged.size() >= 1, "pieces slide")
	await _ticks(60)
	check(piece.global_position.z < 11.0, "towards the core: %.1f" % piece.global_position.z)
	_teardown()


func test_the_glove_waits_for_the_words_and_for_the_gesture() -> void:
	for auto_launch: bool in [true, false] as Array[bool]:
		await _setup(&"close_shift", SettingsData.Hands.LEFT, true, auto_launch)
		await _go_to_mark(3, Vector3(0, 0, 3.9))
		await _ticks(10)
		var hint: Label = _hud.objective.get("_hint")
		check_eq(hint.text, "Da un toque corto en cualquier parte", "it is told from the start")
		var dimmed: Color = hint.get_theme_color(&"font_color")
		_tap()
		await _ticks(60)
		_tap()
		await _ticks(5)
		check(_phase() == Marks.Phase.GOING, "too soon")
		await _until(func() -> bool: return not _hud.barks.is_busy(), 900)
		await _ticks(5)
		check(hint.get_theme_color(&"font_color").a > dimmed.a * 1.5, "now it counts")
		await _ticks(60 * 20)
		check(_phase() == Marks.Phase.GOING and _ends == 0, "nothing does it for them (%s)" % auto_launch)
		_player.teleport(Vector3(0, 0, 12))
		await _ticks(5)
		check(hint.text.begins_with("Entra en el círculo"), "outside, it says to come back")
		_tap()
		await _ticks(5)
		check(_phase() == Marks.Phase.GOING, "nor from outside")
		_player.teleport(Vector3(0, 0, 3.9))
		await _ticks(5)
		_tap()
		await _ticks(40)
		check_eq(_ends, 1, "the tap does")
		_check_clean()
		_teardown()


## A button that was down since before.
func test_a_button_held_down_does_not_let_go_of_the_glove() -> void:
	await _setup(&"close_shift", SettingsData.Hands.LEFT, false)
	await _go_to_mark(3, Vector3(0, 0, 3.9))
	_key(KEY_SPACE, true)
	await _until(func() -> bool: return _filled() >= 1.0, 900)
	await _ticks(60)
	check_eq(_phase(), Marks.Phase.GOING)
	_key(KEY_SPACE, false)
	await _ticks(3)
	_key(KEY_SPACE, true)
	await _ticks(3)
	check_eq(_phase(), Marks.Phase.ENDING)
	_key(KEY_SPACE, false)
	_teardown()


func test_the_gesture_follows_the_controls() -> void:
	await _setup(&"close_shift", SettingsData.Hands.LEFT, false)
	await _go_to_mark(3, Vector3(0, 0, 3.9))
	await _ticks(5)
	var hint: Label = _hud.objective.get("_hint")
	check_eq(hint.text, "Pulsa espacio")
	Settings.data.hands = SettingsData.Hands.RIGHT
	Settings.apply()
	await _ticks(3)
	check_eq(hint.text, "Pulsa Intro", "changed in the pause")
	Settings.data.hands = SettingsData.Hands.BOTH
	Settings.apply()
	await _ticks(3)
	check_eq(hint.text, "Haz clic izquierdo o RT")
	_teardown()


# ---- To open it

func test_a_strike_delays_and_never_kills() -> void:
	await _setup(&"release_run")
	_session.health.current = 23.0
	_go_in()
	await _ticks(60)
	var filled: float = _filled()
	_session.struck.emit(_player.global_position + Vector3(1, 0, 0), 2.4)
	check_near(_session.health.current, 20.0, 0.001, "never below 20")
	await _ticks(60)
	check_near(_filled(), filled, 0.02, "it waits a second and a half")
	check((_marks.get("_goal") as GoalMark).is_held, "and it is seen")
	await _ticks(60)
	check(_filled() > filled + 0.05, "and goes on")
	_session.health.current = 12.0
	_session.struck.emit(_player.global_position, 2.4)
	check_eq(_session.health.current, 12.0, "someone who came with less keeps it")
	_teardown()


func test_the_floor_bursts_anywhere_around() -> void:
	await _setup(&"release_run")
	_player.teleport(Vector3(2, 0, 0))
	var places: Array[Vector3] = []
	var seen: Dictionary[int, bool] = {}
	for i: int in 60 * 40:
		await _ticks(1)
		for zone: StrikeZone in _session.get("_zones") as Array[StrikeZone]:
			var id: int = zone.get_instance_id()
			if zone.is_active() and not seen.get(id, false):
				places.append(zone.position)
			seen[id] = zone.is_active()
	check(places.size() >= 22 and places.size() <= 26, "one each 1.6 s: %d" % places.size())
	var direct: int = 0
	for place: Vector3 in places:
		var away: float = Vector2(place.x - 2.0, place.z).length()
		check(away <= Marks.STRIKE_REACH + 0.1, "close: %.1f" % away)
		direct += 1 if away <= Marks.STRIKE_RADIUS else 0
	check(direct <= 7, "but not at them: %d of %d" % [direct, places.size()])
	_teardown()


func test_the_sentinels_that_watch() -> void:
	await _setup(&"release_run")
	var watchers: Array[Walker] = _marks.get("_watchers")
	check_eq(watchers.size(), 3, "the forgiven one too")
	check(_session.enemies.is_empty(), "nobody aims at them")
	for watcher: Walker in watchers:
		check(not watcher.is_hostile, "nor launched at")
	await _until(func() -> bool: return _hud.barks.speaker() == &"sentinel", 60)
	await _ticks(60)
	check(watchers[0].calm_light.power > watchers[1].calm_light.power, "the one who speaks shines more")
	var kept: Walker = watchers[0]
	_marks.stop()
	await _ticks(2)
	check(not is_instance_valid(kept), "they leave")
	_teardown()
	_answers = [&"farewell/go", &"suspicion/tell", &"truce/fire"]
	await _setup(&"release_run")
	check_eq((_marks.get("_watchers") as Array).size(), 2, "an empty place")
	_teardown()


func test_eco_shines_outside_the_window() -> void:
	await _setup(&"release_run")
	check(_marks.get("_window") == null, "not yet")
	await _go_to_mark(2, Vector3(9.8, 0, 7))
	await _ticks(90)
	check((_marks.get("_window") as Node) != null, "from the third one on")
	# The sky is painted on the glass, and hides whatever is really behind it.
	var eye: Vector3 = _player.global_position + Vector3.UP * 2.0
	var light: Vector3 = _crossing(_marks.get("_window"), eye)
	var sky: Vector3 = _crossing(_session.arena.find_child("Outside", true, false), eye)
	check(sky.is_finite() and light.is_finite(), "both on the way to it")
	check(eye.distance_to(light) < eye.distance_to(sky), "in front of the sky")
	check((_marks.get("_window_strength") as float) > Marks.WINDOW_STRENGTH, "more while ECO speaks")
	await _until(func() -> bool: return _index() == 3, 900)
	await _ticks(120)
	check(_marks.get("_window") == null, "and it goes")
	_teardown()


## With a wall or a pillar behind, the camera comes closer, until the player is below the
## screen, and with them a strike under their feet. So each circle has room behind it, both
## for who comes from the one before and for the camera of one hand, that turns to its look.
func test_the_player_is_seen_in_each_circle() -> void:
	for id: StringName in [&"close_shift", &"release_run"] as Array[StringName]:
		await _setup(id)
		_marks.stop()
		var from: Vector3 = _point(_step(id)["start"])
		for i: int in (_step(id)["marks"] as Array).size():
			var mark: Dictionary = _step(id)["marks"][i]
			var place: Vector3 = _point(mark["place"])
			for spot: Vector3 in _spots(place, mark["radius"]):
				_player.global_position = spot
				var yaw: float = Assist.angles_to(from, place).x
				check(_is_seen_in_play(yaw, Player.START_PITCH), "%s, circle %d, at %s, as they arrive" % [id, i + 1, spot])
				var look: Vector3 = _point(mark["look"]) + Vector3.UP * Marks.EYE_HEIGHT
				# The shoulder moves as it turns.
				for turn: int in 5:
					_player.look_yaw = Assist.angles_to(CameraRig.aim_origin(_player), look).x
				var pitch: float = Assist.angles_to(CameraRig.aim_origin(_player), look).y
				check(_is_seen_in_play(_player.look_yaw, pitch), "%s, circle %d, at %s, with one hand" % [id, i + 1, spot])
			from = place
		_teardown()


## The middle and eight more, where a person fits.
func _spots(place: Vector3, radius: float) -> Array[Vector3]:
	var spots: Array[Vector3] = [place]
	for i: int in 8:
		spots.append(place + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * radius * 0.6)
	var shape: SphereShape3D = SphereShape3D.new()
	shape.radius = 0.35
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = Level.LAYER_WORLD
	# Part of a circle can be out of where one can walk: there, as far as the player gets.
	for i: int in spots.size():
		for step: int in 20:
			var ground: Vector2 = Vector2(spots[i].x, spots[i].z)
			if (_session.arena as Level).edge_distance(ground) >= shape.radius:
				break
			spots[i] = spots[i].move_toward(place, 0.1)
	return spots.filter(func(spot: Vector3) -> bool:
		query.transform.origin = spot + Vector3.UP * 0.8
		return _player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty())


## Most of the body, and enough of a strike right under it, on a screen of 20:9.
func _is_seen_in_play(yaw: float, pitch: float) -> bool:
	var rig: CameraRig = _main.find_children("*", "CameraRig", true, false)[0]
	_player.look_yaw = yaw
	_player.look_pitch = clampf(pitch, Player.MIN_PITCH, Player.MAX_PITCH)
	rig.call("_snap")
	var body: int = 0
	for height: float in [0.1, 0.45, 0.8, 1.15, 1.5] as Array[float]:
		body += 1 if _is_on_screen(rig.camera, _player.global_position + Vector3.UP * height) else 0
	var strike: int = 0
	for i: int in 16:
		var edge: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0) * Marks.STRIKE_RADIUS + Vector3.UP * 0.1
		strike += 1 if _is_on_screen(rig.camera, _player.global_position + edge) else 0
	return body >= 3 and strike >= 6


func _is_on_screen(camera: Camera3D, point: Vector3) -> bool:
	var at: Vector3 = camera.global_transform.affine_inverse() * point
	var slope: float = -at.z * tan(deg_to_rad(camera.fov / 2.0))
	if at.z > -camera.near or absf(at.y) > slope or absf(at.x) > slope * 20.0 / 9.0:
		return false
	# The camera sees over the lowest cargo, that may still hide what is right behind it.
	return camera.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			camera.global_position, point, Level.LAYER_WORLD | Level.LAYER_CAMERA)).is_empty()


func test_the_place_trembles() -> void:
	await _setup(&"release_run")
	var shake: CameraShake = (_main.get_node("World/Vfx") as VfxDirector).shake
	await _frames(10)
	check(shake.offset().length() > 0.0, "all the time")
	check(shake.offset().length() < deg_to_rad(0.6), "softly")
	_marks.stop()
	await _frames(90)
	check_eq(shake.offset().length(), 0.0, "until it is over")
	_teardown()
	await _setup(&"close_shift")
	await _frames(10)
	check_eq((_main.get_node("World/Vfx") as VfxDirector).shake.offset().length(), 0.0, "not to close it")
	_teardown()


func test_what_it_sounds_like() -> void:
	var heard: Array[StringName] = []
	for id: StringName in [&"close_shift", &"release_run"] as Array[StringName]:
		await _setup(id)
		heard.clear()
		_session.sounded.connect(func(kind: StringName, _db: float, _pitch: float) -> void: heard.append(kind))
		for i: int in (_step(id)["marks"] as Array).size():
			await _go_to_mark(i, _point(_step(id)["marks"][i]["place"]))
			_hud.barks.clear()
			_marks.set("_filled", 1.0)
			await _press_if_told()
			await _ticks(3)
			await _press_if_told()
			await _ticks(2)
		check_eq(heard, ([&"cage_close", &"cage_close", &"absorb", &"cage_close"] if id == &"close_shift"
				else [&"door", &"door", &"door", &"door", &"launch"]) as Array[StringName], id)
		for kind: StringName in heard:
			check(SoundBank.sound(kind) != null, "%s exists" % kind)
		_teardown()


## The arrow of the goal goes with the ones of the enemies.
func test_the_arrow_points_at_what_is_out_of_sight() -> void:
	await _setup(&"release_run")
	var camera: Camera3D = tree.root.get_camera_3d()
	await _frames(2)
	check(_hud.call("_is_seen", camera, _hud.goal), "it starts in sight")
	_player.look_yaw += PI
	await _ticks(3)
	await _frames(2)
	check(not _hud.call("_is_seen", camera, _hud.goal), "behind")
	check((_hud.call("_radar_direction", _hud.goal) as Vector2).y > 0.7, "and the arrow says so")
	_teardown()


# ---- At any moment

## Everything as it was, whatever was going on.
func test_it_can_stop_at_any_tick() -> void:
	for id: StringName in [&"close_shift", &"release_run"] as Array[StringName]:
		await _setup(id)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 7
		for i: int in 24:
			_marks.play(_step(id))
			var index: int = i % (_step(id)["marks"] as Array).size()
			_marks.set("_index", index)
			_marks.call("_start_mark")
			if i % 3 != 0:
				_player.teleport(_point(_step(id)["marks"][index]["place"]))
			if i % 3 == 1:
				# Right before the end of the circle.
				_hud.barks.clear()
				_marks.set("_filled", 0.99)
			_walk(Vector2.UP)
			await _ticks(rng.randi_range(1, 70))
			_walk(Vector2.ZERO)
			if i % 2 == 0:
				_session.set_paused(true)
				await _ticks(3)
				_session.set_paused(false)
			_marks.stop()
			_check_clean()
		check_eq(_ends, 0, "nobody said that it was over")
		_teardown()


## The random ticks of the one before hardly ever fall while the core pulls.
func test_it_can_stop_while_the_core_pulls() -> void:
	await _setup(&"close_shift")
	await _go_to_mark(2, Vector3(0, 0, 8))
	await _until(func() -> bool: return _player.pull.length() > 3.0, 180)
	check(_player.pull.length() > 3.0, "it pulls")
	_marks.stop()
	_check_clean()
	_teardown()


func test_it_can_stop_while_the_floor_is_about_to_burst() -> void:
	await _setup(&"release_run")
	# Around the first one there is hardly any floor for a strike.
	await _go_to_mark(1, _point(_step(&"release_run")["marks"][1]["place"]))
	var is_aimed: Callable = func() -> bool:
		return (_session.get("_zones") as Array[StrikeZone]).any(func(zone: StrikeZone) -> bool: return zone.is_active())
	await _until(is_aimed, 180)
	check(is_aimed.call() as bool, "the floor is red")
	var bursts: Array[Vector3] = []
	_session.struck.connect(func(at: Vector3, _radius: float) -> void: bursts.append(at))
	_marks.stop()
	_check_clean()
	await _ticks(120)
	check(bursts.is_empty(), "and it never bursts")
	_teardown()


func test_a_pause_stops_everything() -> void:
	await _setup(&"close_shift")
	await _go_to_mark(2, Vector3(0, 0, 8))
	await _ticks(50)
	_session.set_paused(true)
	var time: float = _marks.get("_time")
	var said: float = _hud.barks.seconds_left()
	await _ticks(120)
	check_eq(_marks.get("_time"), time)
	check_near(_hud.barks.seconds_left(), said, 0.05)
	_session.set_paused(false)
	await _ticks(30)
	check((_marks.get("_time") as float) > time, "it goes on")
	_teardown()


# ---- Helpers

func _check_clean() -> void:
	check(not _marks.is_active(), "stopped")
	check_eq(_player.pull, Vector3.ZERO, "no pull")
	check(_vortex.can_take and _vortex.can_launch, "the glove is open")
	check_eq(_session.point_of_interest, Vector3.INF, "the camera is free")
	check_eq(_session.rumble, 0.0, "nothing trembles")
	check_eq(_hud.goal, Vector3.INF, "no arrow")
	check(not _hud.objective.visible and not _hud.barks.is_busy(), "no texts")
	check(not (_marks.get("_goal") as GoalMark).visible, "no circle")
	check((_marks.get("_watchers") as Array).is_empty() and _marks.get("_window") == null, "nobody around")
	check((_session.get("_zones") as Array[StrikeZone]).all(func(zone: StrikeZone) -> bool: return not zone.is_active()), "the floor is calm")
	check_eq(Engine.time_scale, 1.0)
	if _session.arena is Reactor:
		check((_session.arena as Reactor).dim < 0.31, "no core stays out: %.2f" % (_session.arena as Reactor).dim)


func _setup(id: StringName, hands: int = SettingsData.Hands.BOTH, is_touch: bool = false, auto_launch: bool = false) -> void:
	_ends = 0
	_seconds = 0.0
	_said.clear()
	_settings_path = Settings.path
	_settings_data = Settings.data
	Settings.path = "user://test_marks_settings_%d.cfg" % OS.get_process_id()
	Settings.data = SettingsData.new()
	Settings.data.hands = hands as SettingsData.Hands
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	Settings.data.auto_launch = auto_launch
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("uses_touch", is_touch)
	_main.set("campaign_path", _path)
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_hud = _main.get_node("UI/Hud")
	_session.record_path = "user://test_marks_record_%d.cfg" % OS.get_process_id()
	tree.root.add_child(_main)
	await _until(func() -> bool: return _main.get("is_loaded"), 60)
	# The mode in which the player has the control, but without its waves.
	_main.call("start_endless")
	_session.is_endless = false
	_session.go_to(_step(id)["level"])
	_session.restart()
	await _ticks(4)
	_marks = Marks.new()
	_marks.session = _session
	_marks.player = _player
	_marks.vortex = _vortex
	_marks.hud = _hud
	_marks.story = (_main.get("campaign") as CampaignDirector).model.story
	_marks.shown = _shown
	(_main.get("campaign") as Node).add_child(_marks)
	# The strikes fall in the same places each time: one more on the player would stop a circle.
	(_marks.get("_rng") as RandomNumberGenerator).seed = 1
	_marks.ended.connect(func() -> void: _ends += 1)
	_hud.barks.line_shown.connect(func(_speaker: StringName, text: String) -> void: _said.append(text))
	_bot = GoalPlayer.new()
	_bot.player = _player
	_bot.vortex = _vortex
	_bot.session = _session
	_bot.hud = _hud
	_bot.marks = _marks
	_bot.is_touch = is_touch
	_bot.is_left = hands != SettingsData.Hands.RIGHT
	tree.root.add_child(_bot)
	_marks.play(_step(id))


func _teardown() -> void:
	_bot.let_go()
	_bot.free()
	_walk(Vector2.ZERO)
	_marks.stop()
	tree.paused = false
	_main.free()
	Settings.data = _settings_data
	Settings.apply()
	Settings.set_process(false)
	DesktopInput.map_keys(_settings_data.hands)
	for path: String in [Settings.path, _path, "user://test_marks_record_%d.cfg" % OS.get_process_id()] as Array[String]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	Settings.path = _settings_path
	Engine.time_scale = 1.0


func _step(id: StringName) -> Dictionary:
	for step: Dictionary in (_main.get("campaign") as CampaignDirector).model.story.steps:
		if step["id"] == id:
			return step
	return {}


func _shown(items: Array) -> Array:
	return items.filter(func(item: Dictionary) -> bool: return not item.has("if") or item["if"] in _answers)


## The bot plays until something happens.
func _follow(condition: Callable, most: float) -> void:
	for i: int in roundi(most / TICK):
		if condition.call():
			return
		_bot.play(TICK, _marks.is_active())
		await _ticks(1)
		_seconds += TICK
	check(false, "it never happened: circle %d, %.2f full, at %s" % [_index(), _filled(), _player.global_position])


func _go_to_mark(index: int, at: Vector3) -> void:
	_hud.barks.clear()
	_marks.set("_index", index)
	_marks.call("_start_mark")
	_player.teleport(at)
	await _ticks(1)


func _go_in() -> void:
	_player.teleport(_point((_marks.get("_marks") as Array)[_index()]["place"]))


func _press_if_told() -> void:
	if _bot.is_told_to_launch():
		_marks.set("_was_launching", false)
		_main.set_physics_process(false)
		_player.intent.launch = true
		await _ticks(2)
		_main.set_physics_process(true)


func _index() -> int:
	return mini(_marks.get("_index"), (_marks.get("_marks") as Array).size() - 1)


func _phase() -> int:
	return _marks.get("_phase")


func _filled() -> float:
	return _marks.get("_filled")


static func _point(at: Array) -> Vector3:
	return Vector3(at[0], 0, at[1])


## With the keys, whatever the hand.
func _walk(way: Vector2) -> void:
	_key(KEY_A, way.x < -0.3)
	_key(KEY_D, way.x > 0.3)
	_key(KEY_W, way.y > 0.3)
	_key(KEY_S, way.y < -0.3)


func _tap() -> void:
	for pressed: bool in [true, false] as Array[bool]:
		var event: InputEventScreenTouch = InputEventScreenTouch.new()
		event.position = tree.root.get_final_transform() * Vector2(400, 400)
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _key(key: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _until(condition: Callable, most: int) -> void:
	for i: int in most:
		if condition.call():
			return
		await _ticks(1)
	check(false, "it never happened")


## Where the way from here to the light outside crosses this mesh.
func _crossing(of: MeshInstance3D, from: Vector3) -> Vector3:
	var faces: PackedVector3Array = of.mesh.get_faces()
	for i: int in range(0, faces.size(), 3):
		var at: Variant = Geometry3D.segment_intersects_triangle(from, Marks.WINDOW_PLACE,
				of.global_transform * faces[i], of.global_transform * faces[i + 1], of.global_transform * faces[i + 2])
		if at != null:
			return at
	return Vector3.INF


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
