extends TestCase

## Someone else may be running the tests at the same time.
var _record_path: String = "user://test_campaign_record_%d.cfg" % OS.get_process_id()
var _save_path: String = "user://test_campaign_%d.cfg" % OS.get_process_id()

var _main: Node
var _campaign: CampaignDirector
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _hud: Hud
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## From the first scene to both endings: the bot trains and gathers, everything that can
## be skipped is skipped, tapped or watched at random, and the enemies fall by themselves.
func test_the_whole_story_with_both_endings() -> void:
	await _setup()
	_rng.seed = 7
	_use_bot()
	_menu().new_pressed.emit()
	var seen: Array[StringName] = []
	await _play_until(func() -> bool: return _step_type() == &"choice", seen)
	var expected: Array[StringName] = []
	for step: Dictionary in _campaign.model.story.steps:
		expected.append(step["id"])
		if step["type"] == &"choice":
			break
	check_eq(seen, expected, "every step, in order")
	check_eq(_taken(), _campaign.model.upgrades_before(), "every upgrade")
	for ending: StringName in [&"close", &"release"] as Array[StringName]:
		if _main.get("mode") == 0:
			# The second time, from a save at the choice.
			_campaign.data.set("_checkpoint", {"step": &"final_choice"})
			_menu().continue_pressed.emit()
			await _play_until(func() -> bool: return _step_type() == &"choice", seen)
		seen.clear()
		_choose(ending)
		await _play_until(func() -> bool: return _main.get("mode") == 0, seen)
		expected.clear()
		for step: Dictionary in _campaign.model.story.steps.slice(_index_of(&"final_choice") + 1):
			if step.get("ending", ending) == ending:
				expected.append(step["id"])
		check_eq(seen, expected, "to the very end")
		check(_menu().visible, "back in the menu")
		check(_campaign.data.is_endless_unlocked and not _campaign.data.has_progress(), "finished")
		check_eq(_saved().is_endless_unlocked, true, "and saved")
		_check_at_rest()
	_teardown()


func test_dying_repeats_each_combat() -> void:
	await _setup()
	var upgrades: int = 0
	for step: Dictionary in _campaign.model.story.steps:
		if step["type"] == &"upgrade":
			upgrades += 1
		if step["type"] != &"combat":
			continue
		var id: StringName = step["id"]
		await _continue_at(id, upgrades)
		check_eq(_step(), id)
		check(_hud.visible and _is_playing(), "%s: control" % id)
		await _until(func() -> bool: return not _session.drones.is_empty(), 120)
		check(not _session.drones.is_empty(), "%s: enemies" % id)
		Engine.time_scale = 0.4
		_session.call("_hurt", 200.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
		check(_session.is_over and not _hud.visible and not _is_playing(), "%s: over" % id)
		var over: GameOver = _main.get_node("UI/GameOver")
		check(over.visible, "%s: its screen" % id)
		await _ticks(10)
		over.retry_pressed.emit()
		check_eq(_step(), id, "the same combat")
		check(not over.visible and _hud.visible and _is_playing(), "%s: again" % id)
		check_eq(_session.health.current, 100.0)
		check_eq(_taken(), upgrades, "with the same upgrades")
		check_eq(_session.drones.size(), 0)
		_check_in_game()
	_teardown()


## Each step is left halfway, as if the app was closed, and the file is read again.
func test_closing_at_each_step_goes_back_to_its_checkpoint() -> void:
	await _setup()
	_menu().new_pressed.emit()
	for index: int in _campaign.model.story.steps.size():
		var model: CampaignModel = _campaign.model
		var step: Dictionary = model.story.steps[index]
		if step.get("ending", &"close") != &"close":
			continue
		check_eq(_step(), step["id"])
		var expected: StringName = model.checkpoint()["step"]
		var is_end: bool = index >= _index_of(&"credits")
		await _ticks(3)
		_campaign.data = _saved()
		_main.call("go_to_menu")
		_check_at_rest()
		var button: NeonButton = _menu().get("_continue")
		check_eq(button.visible, not is_end, "%s: something to continue" % step["id"])
		if is_end:
			# Finished: what is left is only seen on the way.
			check(_campaign.data.is_endless_unlocked, "finished")
			_jump(step["id"])
			_campaign.call("_next")
			continue
		_menu().continue_pressed.emit()
		await _pass_title()
		check_eq(_step(), expected, "after closing at %s" % step["id"])
		_check_alive()
		_walk_to(step["id"])
		if step["type"] == &"choice":
			_campaign.call("_on_option_chosen", &"close")
		else:
			_campaign.call("_next")
			await _pass_title()
	_teardown()


## The real thing: another process would do the same.
func test_the_menu_after_closing_the_app() -> void:
	await _setup()
	check(not (_menu().get("_continue") as Control).visible, "nothing to continue")
	check((_menu().get("_endless") as NeonButton).is_locked(), "locked")
	await _continue_at(&"cargo_2", 1)
	_main.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_main.free()
	await _start_app()
	check(_menu().visible, "the menu first")
	check((_menu().get("_continue") as Control).visible, "with Continuar")
	_main.call("continue_campaign")
	await _pass_title()
	check_eq(_step(), &"cargo_2")
	check_eq(_taken(), 1)
	_teardown()


func test_scenes_and_talks_can_be_skipped_at_any_frame() -> void:
	await _setup()
	for id: StringName in [&"wake", &"hello", &"leave_dock", &"deck_arrival", &"confession", &"core_arrival",
			&"guardian_falls"] as Array[StringName]:
		for frames: int in [0, 1, 2, 7, 40, 300]:
			_jump(id)
			for i: int in frames:
				if _step() == id:
					await tree.process_frame
			if _step() != id:
				continue
			_campaign.box.skip()
			check(_step() != id, "%s after %d frames" % [id, frames])
			await _pass_title()
			check(not _campaign.cutscene.get("_is_playing") or _step_type() == &"cutscene", "stopped")
			_check_alive()
	# To the player, right away.
	_jump(&"contact")
	await _ticks(5)
	_campaign.box.skip()
	check(_is_playing() and _hud.visible, "control at once")
	_check_in_game()
	_teardown()


func test_a_tap_completes_the_line_and_another_goes_on() -> void:
	await _setup()
	_jump(&"hello")
	var box: DialogueBox = _campaign.box
	var text: Label = box.get("_text")
	await _frames(3)
	check(text.visible_characters >= 0 and text.visible_characters < text.text.length(), "letter by letter")
	var first: String = text.text
	# Any finger, wherever it is.
	await _tap(1, Vector2(600, 300))
	check(box.is_complete(), "complete")
	check_eq(text.text, first)
	await _tap(1, Vector2(600, 300))
	check(text.text != first, "the next one")
	_press(&"ui_accept")
	check(box.is_complete(), "also with a key")
	await _tap(2, (box.get("_skip") as Control).get_global_rect().get_center())
	check_eq(_step(), &"training", "SALTAR leaves it all")
	await _frames(2)
	_jump(&"wake")
	await _frames(2)
	_press(&"skip")
	check_eq(_step(), &"hello", "also with a key, in a scene")
	_teardown()


func test_the_view_from_behind_and_the_one_of_the_face() -> void:
	await _setup()
	_jump(&"wake")
	for id: StringName in [&"vega_back", &"vega_face"] as Array[StringName]:
		var view: Transform3D = _campaign.cutscene.call("_framing", id)
		var ahead: Vector3 = Basis(Vector3.UP, _player.look_yaw) * Vector3.FORWARD
		var is_behind: bool = ahead.dot(view.origin - _player.global_position) < 0.0
		check_eq(is_behind, id == &"vega_back", id)
	_teardown()


## They leave it in the cage in one ending, and it never comes back until a new story.
func test_the_glove_stays_in_the_cage() -> void:
	await _setup()
	for ending: StringName in [&"close", &"release"] as Array[StringName]:
		_jump(&"final_choice")
		check(_player.has_glove, "until the choice")
		_campaign.call("_on_option_chosen", ending)
		check(_player.has_glove, "still there in the first shot")
		var shots: Array[StringName] = []
		while _main.get("mode") != 0:
			if _step_type() == &"credits":
				check_eq(_player.has_glove, ending == &"release", "%s: credits" % ending)
				_campaign.credits.go_back()
				continue
			var cutscene: Cutscene = _campaign.cutscene
			var id: StringName = (cutscene.get("_shots") as Array)[cutscene.get("_index")]["id"]
			if not shots.is_empty():
				check_eq(_player.has_glove, ending == &"release", "%s: %s" % [ending, id])
			shots.append(id)
			_campaign.box.tap()
			if not shots.is_empty() and _campaign.box.is_complete() and _step_type() == &"cutscene":
				_campaign.box.tap()
			await tree.process_frame
		check(shots.size() > 10, "all the shots")
		check(_player.has_glove, "back in the menu")
	_jump(&"final_choice")
	_campaign.call("_on_option_chosen", &"close")
	_campaign.box.skip()
	check(not _player.has_glove, "also when it is skipped")
	_main.call("go_to_menu")
	_main.call("start_endless")
	check(_player.has_glove, "nor is it missing in the endless mode")
	_teardown()


func test_a_scene_goes_by_itself() -> void:
	await _setup()
	_jump(&"leave_dock")
	var ticks: Array[int] = [0]
	var camera: Camera3D = _campaign.cutscene.camera
	var places: Array[Vector3] = []
	while _step() == &"leave_dock" and ticks[0] < 1000:
		await _frames(1)
		ticks[0] += 1
		if _step() == &"leave_dock":
			check(camera.current, "its camera")
			places.append(camera.global_position)
	var seconds: float = 0.0
	for shot: Dictionary in _campaign.model.story.steps[_index_of(&"leave_dock")]["shots"] as Array:
		seconds += shot["seconds"]
	check_near(ticks[0] / 60.0, seconds, 0.3, "as long as its shots")
	check(places[0].distance_to(places[60]) > 0.05, "the camera moves")
	_teardown()


func test_pausing_in_every_kind_of_step() -> void:
	await _setup()
	for id: StringName in [&"wake", &"hello", &"training", &"dock_first", &"upgrade_1", &"final_choice"] as Array[StringName]:
		_jump(id)
		await _ticks(4)
		var had_control: bool = _is_playing()
		_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		check(tree.paused and (_main.get_node("UI/PauseMenu") as Control).visible, "%s: paused" % id)
		check(not _campaign.ui.is_visible_in_tree() and not _hud.visible, "%s: only the menu" % id)
		await _frames(5)
		check_eq(_step(), id, "it waits")
		_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		check(not tree.paused and _campaign.ui.visible, "%s: back" % id)
		check_eq(_is_playing(), had_control)
		check_eq(_hud.visible, had_control)
		_check_alive()
		_main.call("_go_back")
		check(tree.paused, "%s: Esc pauses too" % id)
		(_main.get_node("UI/PauseMenu") as PauseMenu).menu_pressed.emit()
		_check_at_rest()
	_jump(&"credits")
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not tree.paused, "nothing to pause in the credits")
	_main.call("_go_back")
	while _step_type() == &"cutscene" and _main.get("mode") != 0:
		_campaign.box.skip()
	check_eq(_main.get("mode"), 0, "back leaves them")
	_check_at_rest()
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_main.call("_go_back")
	check(not tree.paused and _menu().visible, "nor in the menu")
	_teardown()


## Each goal answers to its own thing, and to nothing else.
func test_the_training_knows_what_the_player_does() -> void:
	await _setup()
	_jump(&"training")
	var tutorial: Tutorial = _campaign.tutorial
	_main.set_physics_process(false)
	check_eq(tutorial.goal(), &"move")
	_player.intent.look = Vector2(0.05, 0)
	await _ticks(60)
	check_eq(tutorial.goal(), &"move", "looking is not walking")
	_player.intent.look = Vector2.ZERO
	_player.intent.move = Vector2(0, 1)
	await _until(func() -> bool: return tutorial.goal() == &"", 300)
	check_eq(tutorial.goal(), &"", "walking is")
	_player.intent.move = Vector2.ZERO
	await _until(func() -> bool: return tutorial.goal() == &"look", 400)
	_player.intent.look = Vector2(0.05, 0)
	await _until(func() -> bool: return tutorial.goal() == &"", 300)
	_player.intent.look = Vector2.ZERO
	check_eq(tutorial.goal(), &"", "looking around")
	await _until(func() -> bool: return tutorial.goal() == &"absorb", 400)
	while tutorial.goal() == &"absorb":
		_give(Debris.Kind.CRATE)
	await _until(func() -> bool: return tutorial.goal() == &"shield", 400)
	check_eq(tutorial.goal(), &"shield")
	_vortex.release_all()
	_session.fire(_player.vortex_center() + Vector3(0, 0, -6), Vector3.BACK)
	await _ticks(60)
	check_eq(_session.health.current, 100.0, "nothing hurts here")
	check_eq(tutorial.goal(), &"shield", "a shot that arrives does not count")
	_give(Debris.Kind.CRATE)
	_player.intent.move = Vector2(0.7, 0)
	await _until(func() -> bool: return tutorial.goal() == &"", 900)
	check_eq(tutorial.goal(), &"", "it stops one, even running")
	_player.intent.move = Vector2.ZERO
	await _until(func() -> bool: return tutorial.goal() == &"launch", 400)
	while tutorial.goal() == &"launch":
		_give(Debris.Kind.CRATE)
		_vortex.model.set("_launch_cooldown", 0.0)
		_vortex.call("_launch")
	await _until(func() -> bool: return _step() != &"training", 400)
	check_eq(_step(), &"contact")
	_teardown()


func test_the_burst_only_hurts_in_a_combat() -> void:
	await _setup()
	_jump(&"training")
	for in_combat: bool in [false, true] as Array[bool]:
		if in_combat:
			_jump(&"dock_first")
		for i: int in 6:
			_give(Debris.Kind.CAR)
		var bursts: Array[int] = [0]
		var count: Callable = func(_at: Vector3) -> void: bursts[0] += 1
		_vortex.overloaded.connect(count)
		await _until(func() -> bool: return bursts[0] > 0, 150)
		_vortex.overloaded.disconnect(count)
		check_eq(bursts[0], 1, "it bursts anyway")
		check_eq(_vortex.model.load_mass(), 0.0, "and drops it all")
		check_eq(_session.health.current, 70.0 if in_combat else 100.0)
	_teardown()


func test_health_carries_over_with_a_minimum() -> void:
	await _setup()
	_jump(&"cargo_1")
	await _until(func() -> bool: return not _session.drones.is_empty(), 120)
	_session.health.damage(80.0)
	await _win()
	check_eq(_step(), &"upgrade_1")
	check_eq(_session.health.current, 20.0)
	_campaign.call("_on_upgrade_chosen", &"repair")
	check_eq(_session.health.current, 55.0, "repair, on taking it")
	_session.health.damage(30.0)
	_campaign.box.skip()
	check_eq(_step(), &"cargo_2")
	check_eq(_session.health.current, 50.0, "the minimum")
	await _win()
	check_eq(_session.health.current, 85.0, "repair, after winning")
	_main.call("retry")
	check_eq(_session.health.current, 100.0, "whole on resuming")
	_teardown()


func test_upgrades_change_the_game_and_the_endless_mode_does_not_have_them() -> void:
	await _setup()
	_jump(&"cargo_1")
	for id: StringName in UpgradeModel.IDS:
		for level: int in UpgradeModel.max_level(id):
			_campaign.upgrades.take(id)
	_session.equip(_campaign.upgrades)
	check_eq(_vortex.model.capacity, 150.0)
	check_eq(_vortex.pull_radius, 15.0)
	check_eq(_player.base_speed, 11.0)
	# A shot takes half of a piece.
	var piece: Debris = _give(Debris.Kind.CRATE)
	check(_vortex.try_shield(), "stopped")
	check_eq(piece.state, Debris.State.ORBITING, "the piece holds")
	check(_vortex.try_shield(), "again")
	check(piece.is_queued_for_deletion(), "spent")
	var launched: Array[Debris] = []
	_vortex.launched.connect(func(one: Debris) -> void: launched.append(one))
	for i: int in 3:
		_give(Debris.Kind.CRATE)
	_vortex.call("_launch")
	check_eq(launched.size(), 2, "two at once")
	# The blast reaches the one next to it, once, and not the one far away.
	_session.clear_enemies()
	var hit: Drone = _session.spawn_enemy(&"drone", Vector3(0, 3, -12))
	var near: Drone = _session.spawn_enemy(&"drone", Vector3(3, 3, -12))
	var far: Drone = _session.spawn_enemy(&"drone", Vector3(9, 3, -12))
	launched[0].damage = 30.0
	_session.call("_on_impacted", launched[0], hit, hit.position)
	check_near(hit.health, 10.0)
	check_near(near.health, 26.5)
	check_near(far.health, 40.0)
	_main.call("go_to_menu")
	_main.call("start_endless")
	check_eq(_vortex.model.capacity, VortexModel.CAPACITY)
	check_eq(_vortex.model.launch_count, 1)
	check_eq(_vortex.pull_radius, Vortex.PULL_RADIUS)
	check_eq(_player.base_speed, Player.BASE_SPEED)
	check(not _session.is_harmless and _session.is_endless, "with its own rules")
	_teardown()


func test_a_new_game_starts_from_nothing_and_keeps_the_endless_mode() -> void:
	await _setup()
	_campaign.data.is_endless_unlocked = true
	await _continue_at(&"cargo_2", 1)
	_main.call("go_to_menu")
	_menu().call("_on_new_pressed")
	check((_menu().get("_confirm") as Menu).visible, "it asks first")
	check_eq(_main.get("mode"), 0)
	_main.call("_go_back")
	check(not _menu().has_submenu() and _menu().panel.visible, "and can be left")
	(_menu().get("_confirm") as ConfirmMenu).accepted.emit()
	await _pass_title()
	check_eq(_step(), &"wake")
	check_eq(_taken(), 0)
	check(_saved().is_endless_unlocked, "still unlocked")
	_teardown()


func test_without_upgrades_to_offer_it_goes_on() -> void:
	await _setup()
	_walk_to(&"upgrade_1")
	for id: StringName in UpgradeModel.IDS:
		for level: int in UpgradeModel.max_level(id):
			_campaign.upgrades.take(id)
	_campaign.set("_is_active", true)
	_campaign.call("_enter")
	check_eq(_step(), &"second_log")
	check(_campaign.box.visible, "and it is there")
	_teardown()


func test_the_boss_shows_its_health_and_its_phases() -> void:
	await _setup()
	_jump(&"guardian")
	await _until(func() -> bool: return not _session.drones.is_empty(), 200)
	var boss: Drone = _session.drones[0]
	var name_label: Label = _hud.get("_boss_name")
	check_eq(name_label.text, _campaign.model.story.speaker_name(&"guardian").to_upper())
	var said: Array[StringName] = _campaign.combat.get("_said")
	check_eq(said, [&"start"] as Array[StringName])
	boss.hit(boss.max_health * 0.4, Vector3.ZERO)
	await _ticks(2)
	check(&"phase_2" in said and not &"phase_3" in said, "second")
	boss.hit(boss.max_health * 0.3, Vector3.ZERO)
	await _ticks(2)
	check(&"phase_3" in said, "third")
	await _win()
	check_eq(_step(), &"guardian_falls")
	_teardown()


func test_every_screen_fits_and_can_be_touched() -> void:
	await _setup()
	var safe: Rect2 = Rect2(90, 20, 1100, 670)
	tree.root.size = Vector2i(1280, 720)
	var screens: Array[Control] = [_menu(), _menu().credits, _menu().settings_menu, _menu().get("_confirm")]
	_jump(&"upgrade_1")
	screens.append(_campaign.upgrade_menu)
	for screen: Control in screens:
		screen.show()
		await _check_fits(screen, safe)
	_jump(&"final_choice")
	await _check_fits(_campaign.choice_menu, safe)
	for ending: StringName in [&"close", &"release"] as Array[StringName]:
		_card(&"option", ending).pressed.emit()
		await _check_fits(_campaign.choice_menu, safe)
	_jump(&"hello")
	await _check_fits(_campaign.box, safe)
	_teardown()


func _check_fits(screen: Control, safe: Rect2) -> void:
	var area: SafeArea = screen.find_children("*", "SafeArea", true, false)[0]
	area.apply(safe)
	await _frames(3)
	var found: int = 0
	for node: Node in area.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if not control.is_visible_in_tree() or control.find_parent("*ScrollContainer*") != null:
			continue
		if control is NeonButton or control is NeonSlider:
			check(control.size.y >= NeonTheme.TOUCH_SIZE and control.size.x >= NeonTheme.TOUCH_SIZE,
					"%s is large enough: %s" % [control, control.size])
		if control is Label or control is NeonButton:
			found += 1
			check(safe.grow(0.5).encloses(control.get_global_rect()),
					"%s: %s at %s" % [screen.get_script().get_global_name(), control, control.get_global_rect()])
	check(found >= 1, "something to see")


## Plays as someone in a hurry, without missing a step.
func _play_until(condition: Callable, seen: Array[StringName]) -> void:
	for i: int in 9000:
		if condition.call() and not _campaign.title.is_blocking():
			if _campaign.is_active() and (seen.is_empty() or seen.back() != _step()):
				seen.append(_step())
			return
		await tree.physics_frame
		if not _campaign.is_active():
			continue
		check_eq(_is_playing(), _campaign.has_control() and not _session.is_over)
		if _campaign.title.is_blocking():
			if _rng.randf() < 0.2:
				_campaign.title.skip()
			continue
		if seen.is_empty() or seen.back() != _step():
			seen.append(_step())
			_check_alive()
		match _step_type():
			&"cutscene", &"dialogue":
				if _rng.randf() < 0.02:
					_campaign.box.skip()
				elif _rng.randf() < 0.3:
					_campaign.box.tap()
			&"combat":
				for drone: Drone in _session.drones.duplicate() as Array[Drone]:
					drone.hit(1000.0, Vector3.ZERO)
				_session.health.current = maxf(_session.health.current, 60.0)
			&"upgrade":
				if _rng.randf() < 0.1:
					_campaign.upgrade_menu.buttons.pick_random().pressed.emit()
			&"credits":
				if _rng.randf() < 0.1:
					_campaign.credits.go_back()
	check(false, "stuck at %s" % _step())


## Something is going on, and it can be seen.
func _check_alive() -> void:
	var step: StringName = _step()
	check_eq(Engine.time_scale, 1.0, "%s: time" % step)
	var is_game: bool = _step_type() in [&"tutorial", &"combat"]
	check_eq(_campaign.has_control(), is_game, "%s: control" % step)
	check_eq(_hud.visible, is_game, "%s: HUD" % step)
	if is_game:
		_check_in_game()
	else:
		check(_campaign.cutscene.camera.current, "%s: camera of the story" % step)
	var screens: Dictionary[StringName, Control] = {&"dialogue": _campaign.box, &"upgrade": _campaign.upgrade_menu,
			&"choice": _campaign.choice_menu, &"credits": _campaign.credits}
	for type: StringName in screens:
		if type != &"dialogue" or _step_type() != &"cutscene":
			check_eq(screens[type].is_visible_in_tree(), type == _step_type(), "%s: %s" % [step, type])


func _check_in_game() -> void:
	check((_main.get_node("World/CameraRig") as CameraRig).camera.current, "the camera of the game")
	check_eq(Engine.time_scale, 1.0)
	check(not _campaign.box.visible and not _campaign.cutscene.is_active(), "nothing in the way")


func _check_at_rest() -> void:
	check(_menu().visible and _menu().panel.visible, "the menu")
	check(not tree.paused and not _hud.visible and not _is_playing(), "nothing else")
	check_eq(Engine.time_scale, 1.0)
	check(_campaign.cutscene.camera.current, "over the live scene")
	check(not _campaign.has_control() and not _campaign.box.visible and not _campaign.title.visible, "no story")
	check_eq(_session.drones.size(), 0)


func test_the_choice_takes_its_time() -> void:
	await _setup()
	NeonTheme.is_touch = true
	_jump(&"final_choice")
	var menu: ChoiceMenu = _campaign.choice_menu
	var card: NeonButton = _card(&"option", &"release")
	await _ticks(20)
	check(card.disabled, "nothing works at once")
	await _tap(0, card.get_global_rect().get_center())
	check(not menu.is_confirming(), "locked at first")
	await _ticks(60)
	check(not card.has_focus(true), "nothing highlighted on a phone")
	await _tap(0, card.get_global_rect().get_center())
	check(menu.is_confirming() and _step_type() == &"choice", "a tap only asks")
	await _tap(0, (menu.get("_accept") as Control).get_global_rect().get_center())
	check_eq(_step_type(), &"choice", "nor does a second one by accident")
	_main.call("_go_back")
	check(not menu.is_confirming() and not tree.paused, "back to both")
	card.pressed.emit()
	(menu.get("_back") as Button).pressed.emit()
	check(not menu.is_confirming(), "also with its button")
	await _ticks(600)
	check_eq(_step_type(), &"choice", "without any hurry")
	_choose(&"release")
	check_eq(_step(), &"ending_release")
	NeonTheme.is_touch = false
	_teardown()


func test_silences_are_heard_and_can_be_skipped() -> void:
	await _setup()
	_jump(&"hello")
	var box: DialogueBox = _campaign.box
	box.show_line({"speaker": &"eco", "text": "..."})
	await _ticks(40)
	check(not box.is_complete(), "three dots take a while")
	await _ticks(60)
	check(box.is_complete(), "said")
	box.show_line({"speaker": &"eco", "text": "..."})
	box.tap()
	check(box.is_complete(), "or a tap")
	check_eq(NeonTheme.speaker_color(&"voice"), NeonTheme.speaker_color(&"eco"))
	check_eq(NeonTheme.speaker_font(&"voice"), NeonTheme.speaker_font(&"eco"))
	check(NeonTheme.speaker_color(&"vega_4") != NeonTheme.speaker_color(&"vega"), "not the same VEGA")
	_teardown()


## The story may go on after the credits, with shots of only one ending. Nothing is saved
## there any more, and at the end it is the menu again.
func test_an_epilogue_after_the_credits() -> void:
	await _setup()
	for ending: StringName in [&"close", &"release"] as Array[StringName]:
		_jump(&"credits")
		var steps: Array[Dictionary] = _campaign.model.story.steps
		var at: int = _index_of(&"credits") + 1
		while steps.size() > at:
			steps.pop_back()
		var shot: Dictionary = {"id": &"a", "seconds": 1.0}
		steps.append({"id": &"epilogue", "type": &"cutscene", "chapter": steps.back()["chapter"], "shots": [
				shot, shot.merged({"id": &"b", "ending": &"close"}, true), shot.merged({"id": &"c", "ending": &"release"}, true)]})
		_campaign.model.ending = ending
		_campaign.data.record(_campaign.model, _campaign.upgrades)
		_campaign.call("_enter")
		check_eq((_campaign.credits.get("_button") as Button).text, "Continuar")
		_campaign.credits.go_back()
		check_eq(_step(), &"epilogue")
		var shots: Array = _campaign.cutscene.get("_shots")
		check_eq(shots.map(func(one: Dictionary) -> StringName: return one["id"]),
				[&"a", &"b" if ending == &"close" else &"c"])
		_main.call("_go_back")
		check(tree.paused, "it can be paused")
		check(not ((_main.get_node("UI/PauseMenu") as PauseMenu).get("_retry") as Control).visible,
				"with nowhere to go back to")
		_main.call("_go_back")
		check(_saved().is_endless_unlocked and not _saved().has_progress(), "already finished")
		_campaign.box.skip()
		_check_at_rest()
	_teardown()


## Kills whatever comes until the combat ends.
func _win() -> void:
	var id: StringName = _step()
	for i: int in 3000:
		if _step() != id:
			return
		for drone: Drone in _session.drones.duplicate() as Array[Drone]:
			drone.hit(1000.0, Vector3.ZERO)
		await tree.physics_frame


## Straight to a step, without the ones before.
func _jump(id: StringName) -> void:
	_main.call("_start", 2)
	_session.is_endless = false
	_campaign.title.stop()
	_walk_to(id)
	_campaign.set("_is_active", true)
	_session.restart()
	_campaign.call("_enter")


func _walk_to(id: StringName) -> void:
	_campaign.model.restore({})
	while _step() != id:
		if _step_type() == &"choice":
			_campaign.model.choose(&"close")
		else:
			_campaign.model.advance()


## From the menu, with a save at that checkpoint.
func _continue_at(id: StringName, upgrades: int) -> void:
	var model: CampaignModel = CampaignModel.new()
	var taken: UpgradeModel = UpgradeModel.new()
	while model.current()["id"] != id:
		model.advance()
	for i: int in upgrades:
		taken.take(UpgradeModel.IDS[i])
	_campaign.data.record(model, taken)
	_main.call("go_to_menu")
	_menu().continue_pressed.emit()
	await _pass_title()


func _pass_title() -> void:
	for i: int in 120:
		if not _campaign.title.is_blocking():
			return
		_campaign.title.skip()
		await tree.process_frame


func _menu() -> MainMenu:
	return _main.get("menu")


func _index_of(id: StringName) -> int:
	var steps: Array[Dictionary] = _campaign.model.story.steps
	for i: int in steps.size():
		if steps[i]["id"] == id:
			return i
	check(false, "no step %s" % id)
	return 0


func _step() -> StringName:
	return _campaign.model.current().get("id", &"")


func _step_type() -> StringName:
	return _campaign.model.current().get("type", &"")


func _is_playing() -> bool:
	return _main.get("_is_playing")


func _taken() -> int:
	var total: int = 0
	for level: int in _campaign.upgrades.levels().values():
		total += level
	return total


func _card(kind: StringName, id: StringName) -> NeonButton:
	for button: NeonButton in _campaign.choice_menu.buttons:
		if button.get_meta(kind, &"") == id:
			return button
	return null


## An option and its confirmation.
func _choose(ending: StringName) -> void:
	_card(&"option", ending).pressed.emit()
	check_eq(_step_type(), &"choice", "it asks again")
	(_campaign.choice_menu.get("_accept") as Button).pressed.emit()


func _saved() -> CampaignData:
	var data: CampaignData = CampaignData.new()
	data.path = _save_path
	data.load_file()
	return data


func _use_bot() -> void:
	(_main.get("_input_source") as Node).free()
	var bot: BotInput = BotInput.new()
	bot.player = _player
	bot.vortex = _vortex
	_main.set("_input_source", bot)
	_main.get_node("World").add_child(bot)


func _setup() -> void:
	_remove_files()
	await _start_app()


func _start_app() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", _save_path)
	_campaign = _main.get("campaign")
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_hud = _main.get_node("UI/Hud")
	_session.record_path = _record_path
	tree.root.add_child(_main)
	await _until(func() -> bool: return _main.get("is_loaded"), 60)


func _teardown() -> void:
	tree.paused = false
	_main.free()
	_remove_files()


func _remove_files() -> void:
	for path: String in [_record_path, _save_path] as Array[String]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _give(kind: Debris.Kind) -> Debris:
	var piece: Debris = Debris.create(kind)
	piece.position = _player.vortex_center() + Vector3(0, 0, -2)
	_main.get_node("World/DebrisSpawner").add_child(piece)
	_vortex.call("_capture", piece)
	return piece


func _until(condition: Callable, max_ticks: int) -> void:
	for i: int in max_ticks:
		if condition.call():
			return
		await tree.physics_frame


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
	await tree.process_frame


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame


## A touch as it arrives on a phone, mouse emulation included.
func _tap(index: int, at: Vector2) -> void:
	for pressed: bool in [true, false] as Array[bool]:
		var event: InputEventScreenTouch = InputEventScreenTouch.new()
		event.index = index
		event.position = tree.root.get_final_transform() * at
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await tree.process_frame


func _press(action: StringName) -> void:
	for pressed: bool in [true, false] as Array[bool]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
