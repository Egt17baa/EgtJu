extends TestCase
## The sentinel that asks for a minute, in its real place and with the real controls.

const FINGER: Vector2 = Vector2(300, 300)

var _path: String = "user://test_truce_%d.cfg" % OS.get_process_id()
var _main: Node
var _campaign: CampaignDirector
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _hud: Hud
var _truce: Truce
var _launched: int = 0


func test_it_is_understood_before_reading_anything() -> void:
	await _setup()
	var sentinel: Walker = _truce.sentinel
	check(sentinel.is_calm and not sentinel.is_hostile and not sentinel.can_fire, "it does not want to fight")
	check_near(sentinel.global_position.x, 1.0, 0.1)
	check_near(sentinel.global_position.z, -12.6, 0.1)
	check(sentinel.calm_light.power == 1.0, "with its light on")
	check_near(_player.global_position.distance_to(Vector3(0.6, _player.global_position.y, -5.0)), 0.0, 0.1)
	var way: Vector3 = _player.global_position.direction_to(sentinel.global_position)
	check(_player.aim_direction().angle_to(way) < 0.35, "right ahead")
	check(_campaign.has_control() and _hud.objective.visible and _session.is_harmless, "in control, and safe")
	check_eq(_campaign.model.checkpoint(), {"step": &"upgrade_2"})
	await _ticks(120)
	check_near(sentinel.global_position.z, -12.6, 0.1, "it does not move")
	check_near(sentinel.global_position.x, 1.0, 0.1)
	_teardown()


func test_whoever_does_nothing_has_listened() -> void:
	await _setup()
	var ratio: float = 0.0
	var ratios: Array[float] = [0.0]
	var closest: float = 0.0
	var ticks: int = 0
	while _truce.is_active() and ticks < 60 * 60:
		await _ticks(1)
		ticks += 1
		if not _truce.is_active():
			break
		ratio = _hud.objective.get("_ratio")
		check(ratio >= ratios.back() - 0.0001, "the bar never goes back")
		ratios.append(ratio)
		closest = _truce.sentinel.global_position.z
	check(ratios.max() > 0.97, "it gets to the end: %.2f" % ratios.max())
	check(ratios[ratios.size() / 2] > 0.25 and ratios[ratios.size() / 2] < 0.75, "little by little")
	check(closest < -13.5, "it goes to the door: %.1f" % closest)
	check(ticks > 60 * 15 and ticks < 60 * 35, "%.1f s" % (ticks / 60.0))
	_check_over(&"listen")
	_teardown()


func test_the_first_blow_may_be_a_mistake() -> void:
	await _setup()
	var said: Array[String] = _listen()
	await _until(func() -> bool: return said.size() == 3, 1200)
	await _ticks(30)
	var before: float = _hud.objective.get("_ratio")
	var health: float = _truce.sentinel.health
	_hit()
	check_eq(said.back(), "PUEDE REPETIRLO. NO ME DEFENDERÉ.", "right away")
	check_eq(_truce.sentinel.health, health, "no harm")
	check_eq(_truce.sentinel.get("_shields_lost"), 1, "but it leaves a mark")
	await _until(func() -> bool: return said.size() == 5, 1200)
	check_eq(said[4], said[2], "it goes on from what was cut")
	check((_hud.objective.get("_ratio") as float) >= before, "and the bar has not gone back")
	await _until(func() -> bool: return not _truce.is_active(), 3000)
	_check_over(&"listen")
	_teardown()


func test_the_second_blow_is_an_answer() -> void:
	await _setup()
	var said: Array[String] = _listen()
	await _ticks(120)
	_hit()
	for i: int in 10:
		# All the pieces of the same launch.
		_hit()
		await _ticks(9)
	check_eq(_campaign.model.current()["id"], &"truce")
	check_eq(said.count("SOLO QUERÍA... DARLE... LOS BUENOS DÍAS."), 0, "not yet")
	await _ticks(35)
	_hit()
	check_eq(said.back(), "SOLO QUERÍA... DARLE... LOS BUENOS DÍAS.")
	var sentinel: Walker = _truce.sentinel
	var least: float = 1.0
	while _hud.barks.is_busy():
		check(not sentinel.has_fallen(), "standing while it speaks")
		check(sentinel.calm_light.power <= least, "its light only goes down")
		least = sentinel.calm_light.power
		_hit()
		await _ticks(1)
	check(least < 0.05, "out with its last word: %.2f" % least)
	await _until(func() -> bool: return sentinel.has_fallen(), 10)
	await _ticks(80)
	check(_truce.is_active(), "it is seen on the floor")
	check_eq(Engine.time_scale, 1.0, "without any slow motion")
	await _until(func() -> bool: return not _truce.is_active(), 200)
	_check_over(&"fire")
	_teardown()


func test_its_goodbye_cannot_be_spoiled() -> void:
	await _setup()
	var said: Array[String] = _listen()
	await _ticks(100)
	_hit()
	await _until(func() -> bool: return said.has("BUENOS DÍAS, VEGA-7. ERA SOLO ESO. GRACIAS."), 3000)
	var count: int = said.size()
	while _truce.is_active():
		_hit()
		await _ticks(3)
	check(count > 0 and _campaign.model.answers.get(&"truce") == &"listen", "it has listened")
	_teardown()


## With everything in the glove and the game helping.
func test_the_game_never_launches_by_itself() -> void:
	for hands: SettingsData.Hands in [SettingsData.Hands.BOTH, SettingsData.Hands.LEFT] as Array[SettingsData.Hands]:
		await _setup(hands, true)
		_give_pieces()
		await _until(func() -> bool: return not _truce.is_active(), 3000)
		check_eq(_launched, 0)
		_check_over(&"listen")
		_teardown()


## The finger may still be on the last screen, or want the text to go faster.
func test_a_finger_that_taps_all_the_time() -> void:
	await _setup(SettingsData.Hands.RIGHT)
	_give_pieces()
	var ticks: int = 0
	while _truce.is_active() and ticks < 3000:
		_touch(ticks % 20 == 0)
		await _ticks(10)
		ticks += 10
		if ticks <= 80:
			check_eq(_launched, 0, "nothing at first")
	check(_launched > 0, "then they are real launches")
	check(_campaign.model.answers.has(&"truce"), "it ends one way or the other")
	_check_over(_campaign.model.answers[&"truce"])
	_teardown()


func test_a_real_launch_hits_it() -> void:
	await _setup()
	await _ticks(100)
	var said: Array[String] = _listen()
	var blows: Array[int] = [0]
	_truce.sentinel.provoked.connect(func(_at: Vector3) -> void: blows[0] += 1)
	for i: int in 2:
		_give_pieces()
		_vortex.call("_launch")
		await _ticks(150)
	check(blows[0] >= 2, "%d blows" % blows[0])
	check(said.has("SOLO QUERÍA... DARLE... LOS BUENOS DÍAS."), "and they are an answer")
	await _until(func() -> bool: return not _truce.is_active(), 1200)
	_check_over(&"fire")
	_teardown()


## The menu, the app without focus and another go, from the first tick to the last one.
func test_it_can_be_left_at_any_moment() -> void:
	await _setup()
	for blows: int in 3:
		for ticks: int in [0, 1, 30, 95, 400, 700, 1000, 1250, 1500, 1580]:
			_jump()
			var done: int = 0
			for i: int in ticks:
				if not _truce.is_active():
					break
				if i == 100 and blows > 0 or i == 230 and blows > 1:
					_hit()
				await _ticks(1)
				done += 1
			if not _truce.is_active():
				continue
			var name: String = "%d blows, tick %d" % [blows, done]
			_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			check(tree.paused, "%s: paused" % name)
			for i: int in 5:
				await tree.process_frame
			_main.call("_go_back")
			check(not tree.paused and _truce.is_active() and _campaign.has_control(), "%s: it goes on" % name)
			await _ticks(2)
			if not _truce.is_active():
				continue
			_campaign.retry()
			_check_clean(name)
			check_eq(_campaign.model.current()["id"], &"upgrade_2", name)
			check(not _campaign.model.answers.has(&"truce"), "%s: not answered" % name)
			_jump()
			_main.call("go_to_menu")
			_check_clean(name)
			_main.set("mode", 2)
	_teardown()


func _hit() -> void:
	_truce.sentinel.hit(20.0, _player.global_position)


## Everything that is said from now on, and what is being said.
func _listen() -> Array[String]:
	var said: Array[String] = []
	if _hud.barks.is_busy():
		said.append((_hud.barks.get("_text") as Label).text)
	_hud.barks.line_shown.connect(func(_speaker: StringName, text: String) -> void: said.append(text))
	return said


func _check_over(answer: StringName) -> void:
	check_eq(_campaign.model.answers.get(&"truce"), answer)
	check_eq(_campaign.model.current()["id"], &"admission")
	_check_clean("over")


func _check_clean(name: String) -> void:
	check(not _truce.is_active() and _truce.sentinel == null and _session.enemies.is_empty(), "%s: nobody" % name)
	check(_vortex.can_launch and _vortex.can_take, "%s: the glove" % name)
	check_eq(_session.point_of_interest, Vector3.INF, "%s: nowhere to look" % name)
	check(not _hud.objective.visible and not _hud.barks.visible, "%s: nothing on the screen" % name)
	check(not _campaign.cutscene.get("_is_darkening"), "%s: the picture is back" % name)
	check_eq(Engine.time_scale, 1.0, name)


func _give_pieces() -> void:
	for i: int in 4:
		var piece: Debris = Debris.create(Debris.Kind.CRATE)
		piece.position = _player.vortex_center() + Vector3(0, 0, -2)
		_main.get_node("World/DebrisSpawner").add_child(piece)
		_vortex.call("_capture", piece)


func _touch(pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = 0
	event.position = tree.root.get_final_transform() * FINGER
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _jump() -> void:
	_main.call("_start", 2)
	_session.is_endless = false
	_campaign.title.stop()
	var model: CampaignModel = _campaign.model
	model.restore({})
	while model.current()["type"] != &"truce":
		if model.current()["type"] == &"ask":
			model.answer(model.questions()[model.current()["id"]][0])
		else:
			if model.is_at_checkpoint():
				_campaign.data.record(model, _campaign.upgrades)
			model.advance()
	_campaign.set("_is_active", true)
	_session.go_to(&"cargo_deck")
	_session.restart()
	_campaign.call("_enter")
	_main.call("_refresh")


func _setup(hands: SettingsData.Hands = SettingsData.Hands.BOTH, auto_launch: bool = false) -> void:
	Settings.data = SettingsData.new()
	Settings.data.hands = hands
	Settings.data.auto_launch = auto_launch
	Settings.data.hands_asked = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", _path)
	_main.set("uses_touch", hands != SettingsData.Hands.BOTH)
	_campaign = _main.get("campaign")
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_hud = _main.get_node("UI/Hud")
	_session.record_path = _path + ".record"
	_truce = _campaign.truce
	tree.root.add_child(_main)
	await _until(func() -> bool: return _main.get("is_loaded"), 60)
	_launched = 0
	_vortex.launched.connect(func(_piece: Debris) -> void: _launched += 1)
	_jump()


func _teardown() -> void:
	tree.paused = false
	_main.free()
	Settings.data = SettingsData.new()
	for path: String in [_path, _path + ".record"] as Array[String]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _until(condition: Callable, most: int) -> void:
	for i: int in most:
		if condition.call():
			return
		await tree.physics_frame


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
