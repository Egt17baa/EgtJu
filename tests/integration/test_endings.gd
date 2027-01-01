extends TestCase
## The two endings that are walked, inside the story: how they are reached, how they become a
## scene and how they are left, with each way of playing.

const TICK: float = 1.0 / 60.0
## Both hands with the keys and the mouse, one finger and the keys of one hand.
enum Mode { BOTH, FINGER, KEYS }
const STRETCHES: Dictionary[StringName, StringName] = {&"close": &"close_shift", &"release": &"release_run"}

var _path: String = "user://test_endings_%d.cfg" % OS.get_process_id()
var _settings_path: String
var _settings_data: SettingsData
var _main: Node
var _campaign: CampaignDirector
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _hud: Hud
var _bot: GoalPlayer
var _mode: Mode = Mode.BOTH


## One test for each way to play, as all of them together take too long for a busy computer.
func test_from_the_choice_to_the_credits() -> void:
	await _check_both_endings(Mode.BOTH)


func test_from_the_choice_to_the_credits_with_a_finger() -> void:
	await _check_both_endings(Mode.FINGER)


func test_from_the_choice_to_the_credits_with_the_keys() -> void:
	await _check_both_endings(Mode.KEYS)


func _check_both_endings(mode: Mode) -> void:
	for ending: StringName in STRETCHES:
		await _setup(mode)
		var name: String = "%s, %s" % [ending, Mode.find_key(mode)]
		_jump_to_choice()
		_campaign.call("_on_option_chosen", ending)
		if ending == &"release":
			# They open it with their own hands, lock by lock.
			check_eq(_step(), &"open_locks", name)
			_check_in_control(name)
			await _follow(func() -> bool: return _step() != &"open_locks", 60.0)
			check_eq(_step(), &"cage_opened", name)
			await _frames(60)
			await _skip()
		check_eq(_step(), STRETCHES[ending], name)
		_check_in_control(name)
		var launches: Array[int] = [0]
		_vortex.launched.connect(func(_piece: Debris) -> void: launches[0] += 1)
		await _follow(func() -> bool: return _step() != STRETCHES[ending], 90.0)
		await _check_the_cut(ending, name)
		check_eq(launches[0], 0, "%s: nothing is launched" % name)
		check_eq(_vortex.model.load_mass(), 0.0, "%s: nor carried" % name)
		await _frames(60)
		check_eq(_step(), StringName("ending_" + ending), "%s: the last gesture does not skip the scene" % name)
		await _skip()
		if ending == &"close":
			# One more walk, without the glove.
			check_eq(_step(), &"close_walk", name)
			check(_campaign.has_control() and not _player.has_glove, "%s: they walk without it" % name)
			await _follow(func() -> bool: return _step() != &"close_walk", 60.0)
			check_eq(_step(), &"close_ship", name)
			await _frames(60)
			check_eq(_step(), &"close_ship", "%s: nor this one" % name)
			await _skip()
		check_eq(_step(), &"credits", name)
		check_eq(_player.has_glove, ending == &"release", "%s: the glove" % name)
		_check_clean(name)
		await _teardown()


## While they walk, so that the cut does not wait for it. The other ending goes on in the same
## place.
func test_the_place_of_the_next_scene_is_loaded_meanwhile() -> void:
	await _setup(Mode.BOTH)
	for ending: StringName in STRETCHES:
		_jump_to_stretch(ending)
		check_eq(_is_loading("outside"), ending == &"release", ending)
		check(not _is_loading("reactor") and not _is_loading("dock"), "%s: nothing else" % ending)
	await _follow(func() -> bool: return _step() != STRETCHES[&"release"], 90.0)
	await _frames(4)
	check(_session.is_at(&"outside") and not _is_loading("outside"), "and it is used")
	await _teardown()


## Closed, retried or paused in the middle of each circle.
func test_leaving_and_coming_back() -> void:
	for mode: Mode in [Mode.BOTH, Mode.FINGER, Mode.KEYS] as Array[Mode]:
		await _setup(mode)
		for ending: StringName in STRETCHES:
			var id: StringName = STRETCHES[ending]
			for index: int in (_find(id)["marks"] as Array).size():
				var name: String = "%s, %s, circle %d" % [id, Mode.find_key(mode), index]
				_jump_to_stretch(ending)
				var marks: Marks = _campaign.marks
				marks.set("_index", index)
				_hud.barks.clear()
				marks.call("_start_mark")
				await _play_for(20 + index * 45)
				_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
				check(tree.paused and not _hud.visible, "%s: paused" % name)
				await _frames(5)
				_main.call("_go_back")
				check(not tree.paused and marks.is_active(), "%s: it goes on" % name)
				_check_in_control(name)
				await _play_for(3)
				_main.call("retry")
				_check_from_the_start(id, name + ", again")
				marks.set("_index", index)
				marks.call("_start_mark")
				await _play_for(20)
				_main.call("go_to_menu")
				check_eq(_main.get("mode"), 0, "%s: the menu" % name)
				_check_clean(name)
				_main.call("continue_campaign")
				await _pass_title()
				_check_from_the_start(id, name + ", continued")
		await _teardown()


## The app is closed, and another one starts.
func test_closing_the_app_in_each_one() -> void:
	for ending: StringName in STRETCHES:
		await _setup(Mode.FINGER)
		_jump_to_stretch(ending)
		await _play_for(200)
		_main.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		_leave()
		await _start(Mode.FINGER)
		_main.call("continue_campaign")
		await _pass_title()
		_check_from_the_start(STRETCHES[ending], "%s, another app" % ending)
		await _follow(func() -> bool: return _step() != STRETCHES[ending], 90.0)
		check_eq(_step(), StringName("ending_" + ending), "and it can be finished")
		await _teardown()


## Nothing takes the last of the health: neither what falls nor what was left of a burst.
func test_nobody_dies_there() -> void:
	for ending: StringName in STRETCHES:
		await _setup(Mode.BOTH)
		_jump_to_stretch(ending)
		_session.health.current = 1.0
		_session.call("_hurt", 200.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
		_vortex.overloaded.emit(_player.global_position)
		# In the middle of whatever falls.
		_bot.dodges = false
		await _follow(func() -> bool: return _step() != STRETCHES[ending], 90.0)
		check(not _session.is_over and _session.health.current >= 1.0, "%s: alive" % ending)
		check_eq(_step(), StringName("ending_" + ending))
		await _teardown()


## There is nothing to skip while they walk, and the key of it does not break anything.
func test_skipping_does_nothing_while_they_walk() -> void:
	await _setup(Mode.KEYS)
	for ending: StringName in STRETCHES:
		_jump_to_stretch(ending)
		for i: int in 10:
			_press(&"skip")
			_campaign.box.skip()
			_campaign.box.tap()
			await _play_for(7)
		check_eq(_step(), STRETCHES[ending])
		_check_in_control(ending)
		check((_campaign.box.get("_skip") as Control).is_visible_in_tree() == false, "no button for it")
	await _teardown()


## The epilogue of closing, left for the menu while the sentinel is there or with nobody. The core
## and the room are as always in the game that comes next.
func test_the_sleeping_core_stays_in_its_scene() -> void:
	for answer: StringName in [&"listen", &"fire"] as Array[StringName]:
		await _setup(Mode.BOTH)
		_jump_to_choice()
		_campaign.model.answers[&"truce"] = answer
		_campaign.model.choose(&"close")
		while _step() != &"epilogue":
			_campaign.model.advance()
		_campaign.call("_enter")
		var seen: Array[StringName] = []
		for i: int in 3:
			seen.append(_campaign.cutscene.shot_id(i))
		check_eq(seen, [&"vega_window", &"reactor_dark", &"sentinel_visits" if answer == &"listen" else &"reactor_dark"], answer)
		for i: int in 60 * 20:
			if _campaign.cutscene.get("_index") == 2:
				break
			await tree.process_frame
		var reactor: Reactor = _session.arena as Reactor
		check_eq((reactor.get("_visitor") as Node3D).is_visible_in_tree(), answer == &"listen", "%s: who is there" % answer)
		check_eq(reactor.get("_seen_sleep"), 1.0, "%s: out" % answer)
		_main.call("go_to_menu")
		await _frames(3)
		_main.call("start_endless")
		await _frames(3)
		reactor = _session.arena as Reactor
		check(reactor != null and reactor.get("_seen_sleep") == 0.0, "%s: awake in another game" % answer)
		check(reactor != null and not (reactor.get("_visitor") as Node3D).visible, "%s: and nobody visits" % answer)
		await _teardown()


## The moment in which it becomes a scene: never a frame of the game without its camera, nor of
## the new place without the black.
func _check_the_cut(ending: StringName, name: String) -> void:
	check_eq(_step(), StringName("ending_" + ending), "%s: the scene" % name)
	var cutscene: Cutscene = _campaign.cutscene
	check(cutscene.camera.current and cutscene.get("_is_playing"), "%s: its camera" % name)
	check((cutscene.get("_black") as float) > 0.8, "%s: from black, %.2f" % [name, cutscene.get("_black")])
	check(_session.is_at(Place.level_of_shot(cutscene.shot_id(0), ending, &"reactor")), "%s: its place" % name)
	check(not _hud.visible and not _main.get("_is_playing"), "%s: no control" % name)
	check(_player.has_glove, "%s: with the glove in the first shot" % name)
	_check_clean(name)
	var before: float = 1.0
	for i: int in 50:
		await tree.process_frame
		check((cutscene.get("_black") as float) <= before and cutscene.camera.current, "%s: it only opens" % name)
		before = cutscene.get("_black")
	check_eq(before, 0.0, "%s: open" % name)


func _check_from_the_start(id: StringName, name: String) -> void:
	check_eq(_step(), id, name)
	_check_in_control(name)
	var step: Dictionary = _campaign.model.current()
	check_eq(_campaign.marks.get("_index"), 0, "%s: the first circle" % name)
	check_near(_campaign.marks.get("_filled"), 0.0, 0.05, "%s: empty" % name)
	check(Vector2(_player.global_position.x - step["start"][0], _player.global_position.z - step["start"][1]).length() < 1.0,
			"%s: at its place, %s" % [name, _player.global_position])
	check(_player.has_glove, "%s: the glove" % name)
	check(not _session.is_over and _session.health.current > 0.0, "%s: alive" % name)
	if _session.arena is Reactor:
		check_eq((_session.arena as Reactor).dim, 0.0, "%s: the core is whole" % name)


func _check_in_control(name: String) -> void:
	check(_campaign.has_control() and _main.get("_is_playing") and _hud.visible, "%s: control" % name)
	check((_main.get_node("World/CameraRig") as CameraRig).camera.current, "%s: the camera of the game" % name)
	check(not _campaign.cutscene.is_active() and not _campaign.box.visible, "%s: nothing in the way" % name)
	check_eq(_session.is_at(_campaign.model.current()["level"]), true, "%s: its place" % name)
	check(_session.guardian == null, "%s: no guardian" % name)
	check((_campaign.marks.is_active() or _campaign.errand() != null) and _hud.objective.visible, "%s: somewhere to go" % name)
	check(_session.is_harmless, "%s: harmless" % name)


func _check_clean(name: String) -> void:
	check(not _campaign.marks.is_active(), "%s: stopped" % name)
	check(_player.pull == Vector3.ZERO and _session.rumble == 0.0, "%s: calm" % name)
	check(_vortex.can_take and _vortex.can_launch, "%s: the glove is open" % name)
	check_eq(_session.point_of_interest, Vector3.INF, name)
	check(_hud.goal == Vector3.INF and not _hud.objective.visible and not _hud.barks.is_busy(), "%s: no texts" % name)
	check((_campaign.marks.get("_watchers") as Array).is_empty() and _session.enemies.is_empty(), "%s: nobody" % name)
	check_eq(Engine.time_scale, 1.0, name)


func _jump_to_choice() -> void:
	_main.call("_start", 2)
	_session.is_endless = false
	_campaign.title.stop()
	var model: CampaignModel = _campaign.model
	model.restore({})
	while model.current()["type"] != &"choice":
		if model.current()["type"] in CampaignModel.QUESTION_TYPES:
			model.answer(model.questions()[model.current()["id"]][0])
		else:
			model.advance()
	_campaign.data.record(model, _campaign.upgrades)
	_campaign.set("_is_active", true)
	_session.go_to(&"reactor")
	_session.restart()
	_campaign.call("_enter")


func _jump_to_stretch(ending: StringName) -> void:
	_jump_to_choice()
	_campaign.call("_on_option_chosen", ending)
	if ending == &"release":
		var locks: Errand = _campaign.errand()
		locks.stop()
		locks.ended.emit()
		_campaign.box.skip()
	check_eq(_step(), STRETCHES[ending])


func _is_loading(level: String) -> bool:
	return Level._paths(level).any(func(path: String) -> bool:
		return ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE)


func _step() -> StringName:
	return _campaign.model.current().get("id", &"")


func _find(id: StringName) -> Dictionary:
	for step: Dictionary in _campaign.model.story.steps:
		if step["id"] == id:
			return step
	return {}


func _follow(condition: Callable, most: float) -> void:
	for i: int in roundi(most / TICK):
		if condition.call():
			_let_go()
			return
		await _play_for(1)
	check(false, "stuck in %s at %s" % [_step(), _player.global_position])


## With both hands it is the source of what the player does. With one, it sends the events.
func _play_for(ticks: int) -> void:
	for i: int in ticks:
		if _mode != Mode.BOTH:
			_bot.play(TICK, (_campaign.marks.is_active() or _campaign.errand() != null) and not tree.paused)
		await tree.physics_frame


func _let_go() -> void:
	if _mode != Mode.BOTH:
		_bot.let_go()


## With the button on the screen, or with its key.
func _skip() -> void:
	var button: Control = _campaign.box.get("_skip")
	check(button.is_visible_in_tree(), "there is a button")
	if _mode == Mode.FINGER:
		for pressed: bool in [true, false] as Array[bool]:
			_bot.touch_at(button.get_global_rect().get_center(), pressed)
			await tree.process_frame
	else:
		_press(&"skip")


func _press(action: StringName) -> void:
	for pressed: bool in [true, false] as Array[bool]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _pass_title() -> void:
	for i: int in 200:
		if not _campaign.title.is_blocking():
			return
		_campaign.title.skip()
		await tree.process_frame


func _setup(mode: Mode) -> void:
	_settings_path = Settings.path
	_settings_data = Settings.data
	Settings.path = "user://test_endings_settings_%d.cfg" % OS.get_process_id()
	Settings.data = SettingsData.new()
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	Settings.data.hands = {Mode.BOTH: SettingsData.Hands.BOTH, Mode.FINGER: SettingsData.Hands.LEFT,
			Mode.KEYS: SettingsData.Hands.RIGHT}[mode]
	await _start(mode)


func _start(mode: Mode) -> void:
	_mode = mode
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("uses_touch", mode == Mode.FINGER)
	_main.set("campaign_path", _path)
	_campaign = _main.get("campaign")
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_hud = _main.get_node("UI/Hud")
	_session.record_path = _path + ".record"
	tree.root.add_child(_main)
	for i: int in 60:
		if _main.get("is_loaded"):
			break
		await tree.physics_frame
	_bot = GoalPlayer.new()
	_bot.player = _player
	_bot.vortex = _vortex
	_bot.session = _session
	_bot.hud = _hud
	_bot.marks = _campaign.marks
	_bot.is_touch = mode == Mode.FINGER
	_bot.is_left = mode == Mode.FINGER
	if mode == Mode.BOTH:
		(_main.get("_input_source") as Node).free()
		_main.set("_input_source", _bot)
	_main.get_node("World").add_child(_bot)


func _leave() -> void:
	_let_go()
	tree.paused = false
	_main.free()
	# What was being loaded for the next scene would stay in the memory. As in test_campaign.gd.
	for level: String in ["reactor", "dock", "cargo_deck", "outside"] as Array[String]:
		for path: String in Level._paths(level):
			if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				Level._take(path)


func _teardown() -> void:
	# What has just been asked for is thrown away between two frames.
	await tree.process_frame
	_leave()
	Settings.data = _settings_data
	Settings.apply()
	Settings.set_process(false)
	DesktopInput.map_keys(_settings_data.hands)
	for path: String in [Settings.path, _path, _path + ".record"] as Array[String]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	Settings.path = _settings_path


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame
