extends TestCase
## The sentinel that asks for a minute, in its real place and with the real controls.

const FINGER: Vector2 = Vector2(300, 300)
const WARNING: String = "PUEDE REPETIRLO. NO ME DEFENDERÉ."
const LAST_WORDS: String = "SOLO QUERÍA... DARLE... LOS BUENOS DÍAS."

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
	check_eq(_campaign.model.checkpoint(), {"step": &"truce"}, "nobody fights again to come back here")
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


## It walks away while the picture goes to black, and only then the next scene comes.
func test_the_picture_is_black_when_it_has_left() -> void:
	await _setup()
	await _until(func() -> bool: return _truce.get("_phase") == Truce.Phase.LEAVING, 3000)
	var cutscene: Cutscene = _campaign.cutscene
	var black: float = 0.0
	var dark_at: float = INF
	while _truce.is_active():
		check((cutscene.get("_black") as float) >= black, "it only gets darker")
		black = cutscene.get("_black")
		if black > 0.0 and dark_at == INF:
			dark_at = _truce.get("_phase_time")
		await _ticks(1)
	check_near(dark_at, Truce.LEAVE_SECONDS - Truce.DARK_SECONDS, 0.1, "it is seen leaving first")
	check(black > 0.95 and cutscene.screen.visible, "black at the end: %.2f" % black)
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
	check_eq(said.back(), WARNING, "right away")
	check_eq(_truce.sentinel.health, health, "no harm")
	check_eq(_truce.sentinel.get("_shields_lost"), 1, "but it leaves a mark")
	await _until(func() -> bool: return said.size() == 5, 1200)
	check_eq(said[4], said[2], "it goes on from what was cut")
	check((_hud.objective.get("_ratio") as float) >= before, "and the bar has not gone back")
	await _until(func() -> bool: return not _truce.is_active(), 3000)
	_check_over(&"listen")
	_teardown()


## A blow only counts once it has said that it will not defend itself, and a second later.
func test_the_second_blow_is_an_answer() -> void:
	await _setup()
	var said: Array[String] = _listen()
	await _ticks(120)
	_hit()
	var warning: float = BarkBox.seconds_for(&"sentinel", said.back()) + 1.0
	for i: int in floori((warning - 0.1) * 60.0 / 9.0):
		await _ticks(9)
		_hit()
	check_eq(_campaign.model.current()["id"], &"truce")
	check_eq(said.count(LAST_WORDS), 0, "not yet")
	check_eq(_truce.sentinel.get("_shields_lost"), 1, "nor do they leave a mark")
	await _ticks(20)
	_hit()
	check_eq(said.back(), LAST_WORDS)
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
	check((sentinel.get("_rig") as Node3D).global_basis.y.y < 0.1, "and stays on its side")
	check_eq(sentinel.marks.size(), 2, "with the marks of both blows")
	var vfx: VfxDirector = _main.get_node("World/Vfx")
	check_eq(vfx.wreckage.count(), 2, "it only loses its shields, and is still whole")
	check(vfx.remains.splinters.count() > 0, "but it is made of something")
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


## As fast as anyone passes the dialogues, with the finger or the button that they launch with:
## whoever stops when they are told has listened, and whoever goes on has fired.
func test_tapping_until_the_warning_is_over_is_no_answer() -> void:
	for hands: SettingsData.Hands in SettingsData.Hands.values() as Array[SettingsData.Hands]:
		for answer: StringName in CampaignModel.TRUCE_OPTIONS:
			await _setup(hands)
			var name: String = "%s, %s" % [SettingsData.Hands.find_key(hands), answer]
			var said: Array[String] = _listen()
			var blows: Array[int] = [0]
			_truce.sentinel.provoked.connect(func(_at: Vector3) -> void: blows[0] += 1)
			# The tick in which the warning is over.
			var over: Array[int] = [1 << 60]
			_hud.barks.line_shown.connect(func(_speaker: StringName, text: String) -> void:
				if text == WARNING:
					over[0] = Engine.get_physics_frames() + roundi((BarkBox.seconds_for(&"sentinel", WARNING) + 1.0) * 60.0))
			var ticks: int = 0
			while _truce.is_active() and ticks < 6000:
				if Engine.get_physics_frames() < over[0] - 7 or answer == &"fire":
					_hold_in_front()
					await _tap(hands)
				else:
					await _ticks(40)
				ticks += 40
				if ticks <= 80:
					check_eq(_launched, 0, "%s: nothing at first" % name)
				if Engine.get_physics_frames() < over[0]:
					check(not said.has(LAST_WORDS), "%s: not yet" % name)
				if not said.has(LAST_WORDS):
					check_eq(blows[0], _launched, "%s: each launch is a blow" % name)
			check(blows[0] >= 7, "%s: %d blows" % [name, blows[0]])
			_vortex.can_take = true
			_check_over(answer)
			_teardown()


## What was already in the air when the warning ended belongs to it.
func test_only_what_is_launched_after_the_warning_counts() -> void:
	await _setup()
	await _ticks(100)
	var said: Array[String] = _listen()
	var blows: Array[int] = [0]
	_truce.sentinel.provoked.connect(func(_at: Vector3) -> void: blows[0] += 1)
	_hit()
	await _ticks(roundi((BarkBox.seconds_for(&"sentinel", WARNING) + 1.0) * 60.0) - 6)
	_hold_in_front()
	_vortex.call("_launch")
	await _until(func() -> bool: return blows[0] > 1, 60)
	check((_truce.get("_time") as float) > (_truce.get("_counts_from") as float), "it arrives later")
	check(not said.has(LAST_WORDS), "but it does not count")
	await _ticks(30)
	_hold_in_front()
	_vortex.call("_launch")
	await _until(func() -> bool: return said.has(LAST_WORDS), 60)
	check(said.has(LAST_WORDS), "the next one does")
	_teardown()


func test_a_real_launch_hits_it() -> void:
	await _setup()
	await _ticks(100)
	var said: Array[String] = _listen()
	var blows: Array[int] = [0]
	_truce.sentinel.provoked.connect(func(_at: Vector3) -> void: blows[0] += 1)
	for i: int in 2:
		_hold_in_front()
		_vortex.call("_launch")
		await _ticks(300)
	check_eq(blows[0], 2, "blows")
	_vortex.can_take = true
	check(said.has(LAST_WORDS), "and they are an answer")
	await _until(func() -> bool: return not _truce.is_active(), 1200)
	_check_over(&"fire")
	_teardown()


## Where the crosshair and the player do not point the same way: from every side of it, whoever presses has fired.
func test_as_close_as_one_can_get_a_launch_counts() -> void:
	for side: int in 8:
		await _setup()
		await _ticks(100)
		_hit()
		await _ticks(roundi((BarkBox.seconds_for(&"sentinel", WARNING) + 1.0) * 60.0) + 5)
		var said: Array[String] = _listen()
		_stand_beside(TAU * side / 8.0)
		await _ticks(10)
		# The crosshair on it, as anyone has it before pressing.
		for i: int in 8:
			var look: Vector2 = Assist.angles_to(CameraRig.aim_origin(_player), _truce.sentinel.aim_node().global_position)
			_player.look_yaw = look.x
			_player.look_pitch = look.y
		_hold_in_front(_player.look_yaw)
		Input.action_press(&"launch")
		await _ticks(5)
		Input.action_release(&"launch")
		await _ticks(25)
		check_eq(_launched, 1, "side %d: launched" % side)
		check(said.has(LAST_WORDS), "side %d: and it is an answer" % side)
		_vortex.can_take = true
		_teardown()


## The one that plays the story goes round it as it moves.
func test_the_bot_fires_from_there_too() -> void:
	for side: int in 4:
		await _setup()
		var bot: BotInput = BotInput.new()
		bot.player = _player
		bot.vortex = _vortex
		(_main.get("_input_source") as Node).free()
		_main.set("_input_source", bot)
		_main.get_node("World").add_child(bot)
		_vortex.model.capacity = 200.0
		_stand_beside(TAU * side / 4.0)
		for i: int in 16:
			var piece: Debris = Debris.create(Debris.Kind.CRATE)
			piece.position = _player.vortex_center()
			_main.get_node("World/DebrisSpawner").add_child(piece)
			_vortex.call("_capture", piece)
		check(_vortex.model.load_mass() >= BotInput.FULL_LOAD, "a whole load")
		await _ticks(roundi(Truce.CLOSED_SECONDS * 60.0) + 90)
		check(_launched > 0, "side %d: %d launched" % [side, _launched])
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
				if i == 100 and blows > 0 or i == 380 and blows > 1:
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
			var before: Walker = _truce.sentinel
			_campaign.retry()
			_campaign.title.stop()
			# Again from its first word, with another one, as if nothing had happened.
			check_eq(_campaign.model.current()["id"], &"truce", name)
			check(_truce.is_active() and _truce.sentinel != before, "%s: another one" % name)
			check_eq(_session.enemies, [_truce.sentinel] as Array[Enemy], "%s: only that one" % name)
			check(_truce.sentinel.is_calm and not _truce.sentinel.is_hostile, "%s: calm" % name)
			check(not _campaign.cutscene.get("_is_darkening"), "%s: the picture is back" % name)
			check(_vortex.can_take and Engine.time_scale == 1.0, "%s: the rest too" % name)
			check(not _campaign.model.answers.has(&"truce"), "%s: not answered" % name)
			_jump()
			_main.call("go_to_menu")
			_check_clean(name)
			_main.set("mode", 2)
	_teardown()


## Right next to it, and looking at it.
func _stand_beside(turn: float) -> void:
	var at: Vector3 = _truce.sentinel.global_position * Vector3(1, 0, 1)
	var from: Vector3 = at + Vector3(0.0, 0.0, 2.7).rotated(Vector3.UP, turn)
	_player.look_yaw = Assist.angles_to(from, at).x
	_player.look_pitch = 0.0
	_player.teleport(from)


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


## One every 0.67 s.
func _tap(hands: SettingsData.Hands) -> void:
	for pressed: bool in [true, false] as Array[bool]:
		if hands != SettingsData.Hands.BOTH:
			_touch(pressed)
		elif pressed:
			Input.action_press(&"launch")
		else:
			Input.action_release(&"launch")
		await _ticks(5 if pressed else 35)


## A single piece, between the player and the sentinel. The orbits go on turning while the game
## loads, which never takes the same time, and from the sides of them the pillar and the crates
## are in the way. yaw: of who looks.
func _hold_in_front(yaw: float = 0.0) -> void:
	# Nothing else gets in.
	_vortex.can_take = false
	var orbiting: Array[Debris] = _vortex.get("_orbiting")
	if orbiting.is_empty():
		var piece: Debris = Debris.create(Debris.Kind.CRATE)
		_main.get_node("World/DebrisSpawner").add_child(piece)
		_vortex.call("_capture", piece)
	check_eq(orbiting.size(), 1, "only that one")
	var time: float = (-PI / 2.0 - yaw) / VortexModel.RING_SPEEDS[0]
	_vortex.set("_time", time)
	orbiting[0].orbit_velocity = Vector3.ZERO
	orbiting[0].global_position = _vortex.global_position + VortexModel.orbit_offset(0, 1, time)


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
	_campaign.data.record(model, _campaign.upgrades)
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
	Settings.data.notice_read = true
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
