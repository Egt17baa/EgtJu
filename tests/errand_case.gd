class_name ErrandCase
extends TestCase
## What the tests of the steps that are only walked share: one of them, as the story has it, in a
## place of the real ones, played with real keys and fingers.

const TICK: float = 1.0 / 60.0

var _settings_path: String
var _settings_data: SettingsData
var _path: String = "user://test_errand_%d.cfg" % OS.get_process_id()

## In the plain places of the tests, which are measured for it, and not in the real ones.
var _is_plain: bool = false
var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _hud: Hud
var _errand: Errand
var _bot: GoalPlayer
var _step: Dictionary = {}
var _ends: int = 0
var _answers: Array[StringName] = [&"farewell/stay", &"seat/together", &"suspicion/tell", &"truce/listen", &"name/same"]
var _seconds: float = 0.0
var _said: Array[String] = []
var _acts: Array[StringName] = []
var _sounds: Array[StringName] = []
var _hurt: int = 0


## The place that is being played.
func _level() -> Level:
	return _session.arena as Level


## A step of the story: with everything of its place as the ones before it left it.
func _setup(id: StringName, errand: Errand, hands: int = SettingsData.Hands.BOTH, is_touch: bool = false) -> void:
	if _is_plain:
		TestLevel.enter()
	_errand = errand
	_ends = 0
	_seconds = 0.0
	_hurt = 0
	_said.clear()
	_acts.clear()
	_sounds.clear()
	_settings_path = Settings.path
	_settings_data = Settings.data
	Settings.path = "user://test_errand_settings_%d.cfg" % OS.get_process_id()
	Settings.data = SettingsData.new()
	Settings.data.hands = hands as SettingsData.Hands
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("uses_touch", is_touch)
	_main.set("campaign_path", _path)
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_hud = _main.get_node("UI/Hud")
	_session.record_path = "user://test_errand_record_%d.cfg" % OS.get_process_id()
	tree.root.add_child(_main)
	await _until(func() -> bool: return _main.get("is_loaded"), 60)
	# The mode in which the player has the control, but without its waves.
	_main.call("start_endless")
	_session.is_endless = false
	var director: CampaignDirector = _main.get("campaign")
	var model: CampaignModel = CampaignModel.new()
	check(model.restore({"step": id}, &"close"), "%s is where a game can go on" % id)
	model.answers.assign({&"farewell": &"stay", &"seat": &"together", &"suspicion": &"tell", &"truce": &"listen", &"name": &"same"})
	_step = model.current()
	_session.go_to(_step.get("level", director.model.story.chapter_level(model.chapter)))
	_session.restart()
	_session.arena.set_story(true)
	_session.arena.restore_acts(model.acts_before())
	_player.ground_limit = (_session.arena.get_script() as Script).get_script_constant_map().get("WALK_SPEED", INF)
	# Where the step before this one leaves them.
	director.model = model
	_place_player()
	await _ticks(4)
	_errand.session = _session
	_errand.player = _player
	_errand.vortex = _vortex
	_errand.hud = _hud
	_errand.story = director.model.story
	_errand.shown = _shown
	director.add_child(_errand)
	_errand.ended.connect(func() -> void: _ends += 1)
	_hud.barks.line_shown.connect(func(_speaker: StringName, text: String) -> void: _said.append(text))
	_session.acted.connect(func(act: StringName) -> void: _acts.append(act))
	_session.sounded.connect(func(kind: StringName, _db: float, _pitch: float) -> void: _sounds.append(kind))
	_session.player_hurt.connect(func(_amount: float) -> void: _hurt += 1)
	_bot = GoalPlayer.new()
	_bot.player = _player
	_bot.vortex = _vortex
	_bot.session = _session
	_bot.hud = _hud
	_bot.is_touch = is_touch
	_bot.is_left = hands != SettingsData.Hands.RIGHT
	tree.root.add_child(_bot)


func _place_player() -> void:
	var stand: Transform3D = _main.get("campaign").call("_last_stand")
	if stand != Transform3D.IDENTITY:
		_player.look_yaw = stand.basis.get_euler().y
		_player.teleport(stand.origin)


func _teardown() -> void:
	_bot.let_go()
	_bot.free()
	_walk(Vector2.ZERO)
	_errand.stop()
	tree.paused = false
	_main.free()
	TestLevel.leave()
	Settings.data = _settings_data
	Settings.apply()
	Settings.set_process(false)
	DesktopInput.map_keys(_settings_data.hands)
	for path: String in [Settings.path, _path, "user://test_errand_record_%d.cfg" % OS.get_process_id()] as Array[String]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	Settings.path = _settings_path
	Engine.time_scale = 1.0


## To its end with that hand, saying everything that it has to say and hurting nobody.
func _play_whole(id: StringName, errand: Errand, hands: int, is_touch: bool, most: float) -> void:
	await _setup(id, errand, hands, is_touch)
	_errand.play(_step, true)
	await _follow(func() -> bool: return _ends > 0, most)
	check_eq(_ends, 1, "%s ends once, at %s" % [id, _player.global_position])
	print("      %s, %s, %s: %.1f s, %d lines" % [id, SettingsData.Hands.find_key(hands), "finger" if is_touch else "keys",
			_seconds, _said.size()])
	_check_done()
	_check_clean()
	_teardown()


## Of all its texts and its acts, once each.
func _check_done() -> void:
	var texts: Array[String] = []
	var acts: Array[StringName] = []
	for part: Dictionary in [_step] + (_step.get("marks", []) as Array):
		for bark: Dictionary in _shown(part.get("barks", [])):
			texts.append(bark["text"])
		for act: Dictionary in _shown(part.get("acts", [])):
			acts.append(act["act"])
	for text: String in texts:
		check_eq(_said.count(text), 1, "said once: %s" % text)
	for act: StringName in acts:
		check_eq(_acts.count(act), 1, "it happens once: %s" % act)
	check_eq(_said.size(), texts.size(), "and nothing else")
	check_eq(_hurt, 0, "nothing hurts")


## Everything as it was, whatever was going on.
func _check_clean() -> void:
	check(not _errand.is_active(), "stopped")
	check_eq(_player.pull, Vector3.ZERO, "no pull")
	check_eq(_player.drag, Vector3.ZERO, "nothing drags")
	check_eq(_player.speed_limit, INF, "their own speed")
	check(not _player.is_carried, "on their feet")
	check(_player.global_position.y < 0.5, "on the floor: %.1f" % _player.global_position.y)
	check(_is_in_place(_player.global_position), "in the place: %s" % _player.global_position)
	check(_vortex.can_take and _vortex.can_launch, "the glove is open")
	check_eq(_session.point_of_interest, Vector3.INF, "the camera is free")
	check_eq(_session.rumble, 0.0, "nothing trembles")
	check_eq(_hud.goal, Vector3.INF, "no arrow")
	check(not _hud.objective.visible and not _hud.barks.is_busy(), "no texts")
	check(not (_errand.get("_goal") as GoalMark).visible, "no circle")
	check_eq(Engine.time_scale, 1.0)


## Over a floor, whichever it is: some places have several, and is_inside() only knows the one of the start.
func _is_in_place(at: Vector3) -> bool:
	var level: Level = _session.arena as Level
	var is_over_floor: bool = level.call("_limit_distance", Vector2(at.x, at.z)) > 0.0 if level != null else _session.arena.is_inside(at + Vector3.UP)
	return at.y > -0.5 and (is_over_floor or _player.is_carried)


func _follow(is_over: Callable, most: float) -> void:
	var ticks: int = 0
	while not is_over.call() and ticks < roundi(most / TICK):
		_bot.play(TICK, true)
		await _ticks(1)
		ticks += 1
		_seconds += TICK
	_bot.let_go()


func _shown(items: Array) -> Array:
	return items.filter(func(item: Dictionary) -> bool: return not item.has("if") or item["if"] in _answers)


## With the controls of both hands.
func _walk(way: Vector2) -> void:
	var keys: Dictionary[Key, bool] = {KEY_D: way.x > 0.3, KEY_A: way.x < -0.3, KEY_S: way.y > 0.3, KEY_W: way.y < -0.3}
	for key: Key in keys:
		HandPlayer._key(key, keys[key])


## Towards a point, whatever they look at.
func _walk_to(at: Vector3) -> void:
	_player.look_yaw = Assist.angles_to(_player.global_position, at).x
	_walk(Vector2.UP)


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame


func _until(is_over: Callable, most: int) -> void:
	for i: int in most:
		if is_over.call():
			return
		await tree.physics_frame


# ---- What somebody could do instead of what they are told

## Whoever does nothing at all.
func _stand(seconds: float) -> void:
	_walk(Vector2.ZERO)
	await _ticks(roundi(seconds / TICK))


## Pushes against whatever there is, turning now and then, and never lets go.
func _wander(seconds: float, turns: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = turns
	var left: int = roundi(seconds / TICK)
	while left > 0 and _ends == 0:
		_player.look_yaw = rng.randf_range(-PI, PI)
		# With its own dice: what is found once can be found again.
		var ways: Array[Vector2] = [Vector2.UP, Vector2(1, -1), Vector2.LEFT, Vector2.DOWN]
		_walk(ways[rng.randi_range(0, 3)] if turns % 2 == 0 else Vector2.UP)
		var ticks: int = mini(rng.randi_range(5, 150), left)
		await _ticks(ticks)
		left -= ticks
		check(_player.global_position.is_finite() and _is_in_place(_player.global_position), "inside, at %s" % _player.global_position)
	_walk(Vector2.ZERO)


## A step that is left at any moment leaves nothing behind, and can start again.
func _stop_anywhere(times: int, most_ticks: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in times:
		_session.restart()
		_session.arena.set_story(true)
		_place_player()
		await _ticks(2)
		_errand.play(_step, true)
		var left: int = rng.randi_range(1, most_ticks)
		while left > 0 and _ends == 0:
			_bot.play(TICK, true)
			await _ticks(1)
			left -= 1
		_bot.let_go()
		if i % 2 == 0:
			_session.set_paused(true)
			await _ticks(3)
			_session.set_paused(false)
		_errand.stop()
		_check_clean()
	check_eq(_ends, 0, "nobody said that it was over")


## Nothing goes on while the game is paused.
func _check_pause() -> void:
	_session.set_paused(true)
	var time: float = _errand.get("_time")
	var at: Vector3 = _player.global_position
	var said: float = _hud.barks.seconds_left()
	await _ticks(120)
	check_eq(_errand.get("_time"), time, "the time stops")
	check_eq(_player.global_position, at, "and so do they")
	check_near(_hud.barks.seconds_left(), said, 0.05)
	_session.set_paused(false)
	await _ticks(10)
	check((_errand.get("_time") as float) > time, "it goes on")
