extends TestCase

const SHOTS_OF_THE_CORE: Array[StringName] = [
		&"glove_in_cage", &"reactor_heart", &"reactor_dims", &"reactor_free", &"cage_opens"]

## Someone else may be running the tests at the same time.
var _record_path: String = "user://test_campaign_record_%d.cfg" % OS.get_process_id()
var _save_path: String = "user://test_campaign_%d.cfg" % OS.get_process_id()

## Some tests need another one.
var _window: Vector2i = (Engine.get_main_loop() as SceneTree).root.size
var _main: Node
var _campaign: CampaignDirector
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _hud: Hud
var _touch_controls: TouchControls
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## What _jump() and the like answer on their way, and the ending that they take.
var _answer: int = 0
var _ending: StringName = &"close"
var _is_violent: bool = false


## From the first scene to the choice: the bot trains and gathers, everything that can be
## skipped is skipped, tapped or watched at random, and the enemies fall by themselves.
func test_the_whole_story_up_to_the_choice() -> void:
	await _setup()
	_rng.seed = 7
	_use_bot()
	var asked: Array[Array] = []
	var real: Callable = _campaign.combat.spawn
	_campaign.combat.spawn = func(kind: StringName, at: Vector3, warning: float) -> Node3D:
		asked.append([_step(), kind, warning])
		return real.call(kind, at, warning)
	_is_violent = true
	_menu().new_pressed.emit()
	var seen: Array[StringName] = []
	await _play_until(func() -> bool: return _step_type() == &"choice", seen)
	_is_violent = false
	check_eq(_campaign.model.answers.size(), _campaign.model.questions().size(), "every question")
	check_eq(_campaign.model.answers.get(&"truce"), &"fire", "someone violent")
	var expected: Array[StringName] = []
	for step: Dictionary in _campaign.model.story.steps:
		expected.append(step["id"])
		if step["type"] == &"choice":
			break
	check_eq(seen, expected, "every step, in order")
	for step: Dictionary in _campaign.model.story.steps:
		if step["type"] != &"combat":
			continue
		var wanted: Dictionary[StringName, int] = {}
		for wave: Dictionary in step["waves"] as Array:
			for kinds: String in wave:
				wanted[StringName(kinds.trim_suffix("s"))] = wanted.get(StringName(kinds.trim_suffix("s")), 0) + int(wave[kinds])
		if step.has("boss"):
			wanted[step["boss"]] = 1
		for kind: StringName in wanted:
			check_eq(asked.count([step["id"], kind, step["warning"]]), wanted[kind], "%s: %s" % [step["id"], kind])
	check_eq(_taken(), _campaign.model.upgrades_before(), "every upgrade")
	_teardown()


## What is asked over a shot finds the floor as any other scene does: the sentinel of the
## question is the one that has just been torn to pieces.
func test_no_wreck_is_left_when_something_is_asked() -> void:
	await _setup()
	var vfx: VfxDirector = _main.get_node("World/Vfx")
	for fight: Array in [[&"dock_first", 0], [&"cargo_2", 1]]:
		await _continue_at(fight[0], fight[1])
		var most: int = 0
		var ticks: int = 0
		while _step() == fight[0] and ticks < 6000:
			ticks += 1
			for enemy: Enemy in _session.enemies.duplicate() as Array[Enemy]:
				enemy.hit(1000.0, Vector3.ZERO)
			most = maxi(most, vfx.wreckage.count())
			_session.health.current = maxf(_session.health.current, 60.0)
			await tree.physics_frame
		check_eq(_step_type(), &"ask", "after %s" % fight[0])
		check(most > 0, "there was something: %d" % most)
		check_eq(vfx.wreckage.count() + vfx.falling.falling(), 0, "%s: gone before it is seen" % _step())
	_teardown()


func test_both_endings_to_the_very_end() -> void:
	await _setup()
	_rng.seed = 7
	var seen: Array[StringName] = []
	var expected: Array[StringName] = []
	for ending: StringName in [&"close", &"release"] as Array[StringName]:
		_answer = 1 - _answer
		await _continue_at(&"final_choice", 3)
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
		await _until(func() -> bool: return not _session.enemies.is_empty(), 120)
		check(not _session.enemies.is_empty(), "%s: enemies" % id)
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
		check_eq(_session.enemies.size(), 0)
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
		# From the credits, to what comes after them.
		var expected: StringName = model.checkpoint()["step"] if step["type"] != &"credits" \
				else StringName(model.story.steps[index + 1]["id"])
		var is_end: bool = index > _index_of(&"credits")
		await _ticks(3)
		_campaign.data = _saved()
		_main.call("go_to_menu")
		_check_at_rest()
		var button: NeonButton = _menu().get("_continue")
		check(button.visible, "%s: something to continue" % step["id"])
		_menu().continue_pressed.emit()
		await _pass_title()
		check_eq(_step(), expected, "after closing at %s" % step["id"])
		_check_alive()
		_walk_to(step["id"])
		if step["type"] == &"choice":
			_campaign.call("_on_option_chosen", &"close")
		elif step["type"] in CampaignModel.QUESTION_TYPES:
			_campaign.call("_on_answered", model.questions()[step["id"]][0])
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
	for id: StringName in [&"wake", &"hello", &"leave_dock", &"farewell_after", &"deck_arrival", &"suspicion_after",
			&"third_log", &"admission", &"confession", &"core_arrival",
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
	await _ticks(30)
	await _tap(2, (box.get("_skip") as Control).get_global_rect().get_center())
	check_eq(_step(), &"training", "SALTAR leaves it all")
	await _frames(2)
	_jump(&"wake")
	await _ticks(32)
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


## They leave it in the cage in one ending, and it never comes back until a new story. Until
## they have done it with their own hand, it is there.
func test_the_glove_stays_in_the_cage() -> void:
	await _setup()
	for ending: StringName in [&"close", &"release"] as Array[StringName]:
		_jump(&"final_choice")
		check(_player.has_glove, "until the choice")
		_campaign.call("_on_option_chosen", ending)
		var last: StringName = &"close_shift" if ending == &"close" else &"cage_opened"
		var shots: int = 0
		while _main.get("mode") != 0:
			if _step() == &"ending_close" and _campaign.cutscene.get("_index") == 0 or _step() == last:
				check(_player.has_glove, "%s: still on" % _step())
			else:
				check_eq(_player.has_glove, ending == &"release", "%s: %s" % [ending, _step()])
			if _step_type() == &"credits":
				_campaign.credits.go_back()
			elif _step_type() == &"marks":
				_finish_marks()
			else:
				_campaign.cutscene.call("_go_on")
				shots += 1
			await tree.process_frame
		check(shots > 10, "all the shots")
		check(_player.has_glove, "back in the menu")
	_jump(&"ending_close")
	check(_player.has_glove, "in the first shot")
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
	for id: StringName in [&"wake", &"hello", &"training", &"dock_first", &"farewell", &"farewell_after",
			&"upgrade_1", &"suspicion", &"truce", &"final_choice", &"close_shift"] as Array[StringName]:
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
	# Along the room, which is not as long as it is needed in other ways.
	_player.look_yaw = PI / 2.0
	_player.teleport(Vector3(6.0, 0.0, 0.0))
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


## The dock is not as big as the way of a shot.
func test_the_shots_of_the_training_come_from_inside_the_dock() -> void:
	await _setup()
	_session.go_to(&"dock")
	_jump(&"training")
	_main.set_physics_process(false)
	await _ticks(2)
	var dock: Level = _session.arena as Level
	var fired: PackedVector3Array = []
	_session.shot_fired.connect(func(shot: Projectile) -> void: fired.append(shot.global_position))
	for at: Vector3 in [Vector3(0, 0, 4.85), Vector3(-6, 0, 0), Vector3(6, 0, -4), Vector3.ZERO] as Array[Vector3]:
		for turn: int in 6:
			_player.teleport(at)
			_player.look_yaw = TAU * turn / 6.0
			await _ticks(1)
			_campaign.tutorial.call("_fire")
	check_eq(fired.size(), 24, "all of them")
	for from: Vector3 in fired:
		check(dock.edge_distance(Vector2(from.x, from.z)) > 0.0, "from inside: %s" % from)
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
	await _until(func() -> bool: return not _session.enemies.is_empty(), 120)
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
	(_menu().get("_difficulty") as DifficultyMenu).buttons[Difficulty.Level.MEDIUM].pressed.emit()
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
	await _until(func() -> bool: return not _session.enemies.is_empty(), 200)
	var boss: Guardian = _session.enemies[0]
	var name_label: Label = _hud.get("_boss_name")
	check_eq(name_label.text, _campaign.model.story.speaker_name(&"guardian"))
	var said: Array[StringName] = _campaign.combat.get("_said")
	check_eq(said, [&"start"] as Array[StringName])
	boss.hit(9999.0, Vector3.ZERO)
	await _ticks(2)
	check(&"phase_2" in said and not &"phase_3" in said, "second")
	await _until(func() -> bool: return boss.state != Guardian.State.CHANGING, 400)
	boss.hit(9999.0, Vector3.ZERO)
	await _ticks(2)
	check(&"phase_3" in said, "third")
	await _win()
	check_eq(_step(), &"guardian_falls")
	check(boss.has_fallen(), "it is still there, on the floor")
	_teardown()


func test_the_guardian_is_there_for_the_scenes_around_its_fight() -> void:
	await _setup()
	_jump(&"core_arrival")
	check(_session.guardian == null, "not seen yet")
	await _until_shot(&"guardian_rises")
	var guardian: Guardian = _session.guardian
	check_eq(guardian.state, Guardian.State.RISING)
	_campaign.box.skip()
	await _ticks(2)
	check_eq(_step(), &"round")
	check(_session.guardian == guardian and guardian.state == Guardian.State.STAGED, "skipping leaves it at its post")
	_finish_marks()
	await _ticks(2)
	check_eq(_step(), &"guardian_talk")
	check(_session.guardian == guardian and guardian.state == Guardian.State.STAGED, "and there it stays")
	_jump(&"guardian")
	await _until(func() -> bool: return not _session.enemies.is_empty(), 200)
	guardian = _session.guardian
	await _win()
	check_eq(_step(), &"guardian_falls")
	await _ticks(2)
	check(_session.guardian == guardian and guardian.has_fallen(), "it speaks from the floor")
	check(guardian.get("_life") > 0.0, "with some light left")
	_teardown()
	# A game that goes on from after its fall.
	await _setup()
	_jump(&"last_talk")
	check(_session.guardian != null and _session.guardian.has_fallen(), "still there")
	_teardown()


## Both endings as they are played, shot by shot: nothing in the way of what they show,
## each one in its place and with what depends on the ending.
func test_nothing_is_in_the_way_in_the_endings() -> void:
	await _setup()
	for ending: StringName in [&"close", &"release"] as Array[StringName]:
		_jump(&"final_choice")
		check(_session.guardian != null, "it is still there when they choose")
		_campaign.call("_on_option_chosen", ending)
		var seen: int = 0
		while _main.get("mode") != 0:
			if _step_type() == &"credits":
				_campaign.credits.go_back()
				continue
			if _step_type() == &"marks":
				_finish_marks()
				continue
			var cutscene: Cutscene = _campaign.cutscene
			var id: StringName = cutscene.shot_id(cutscene.get("_index"))
			var title: String = "%s, %s: %s" % [ending, _step(), id]
			seen += 1
			check(_session.guardian == null, "%s: the guardian is not there" % title)
			check(_session.is_at(Place.level_of_shot(id, ending, &"reactor")), "%s: in its place" % title)
			await tree.physics_frame
			await tree.physics_frame
			var targets: PackedVector3Array = []
			if id in SHOTS_OF_THE_CORE:
				targets.append((_session.arena as Reactor).core.global_position + Vector3.BACK * Reactor.CORE_RADIUS)
			var glove: Node3D = _session.arena.get_node_or_null("Glove")
			if id == &"glove_in_cage" and glove != null and glove.visible:
				targets = [glove.global_position]
			for target: Vector3 in targets:
				var from: Vector3 = cutscene.camera.global_position
				var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from.lerp(target, 0.9))
				var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(ray)
				check(hit.is_empty() or (hit["collider"] as CollisionObject3D).collision_layer == Level.LAYER_BARRIER,
						"%s: %s is in the way" % [title, hit.get("collider")])
			cutscene.call("_go_on")
		check(seen > 15, "all the shots")
	_teardown()


## However a scene ends, the game goes on where its last shot was, and as before.
func test_a_scene_leaves_the_place_as_it_was() -> void:
	await _setup()
	_jump(&"deck_arrival")
	var last: StringName = _campaign.model.current()["shots"].back()["id"]
	_campaign.box.skip()
	check_eq(_player.global_position, (_session.arena as Level).stand(last).origin, "where the last shot leaves them")
	check(_session.is_at(&"cargo_deck"), "in its place")
	_jump(&"truth")
	_campaign.box.skip()
	var start: Array = _campaign.model.current()["start"]
	check_eq(_player.global_position, Vector3(start[0], 0.0, start[1]), "or where the next step says")
	check(_session.is_at(&"cargo_deck"), "in its place")
	_jump(&"final_choice")
	_campaign.call("_on_option_chosen", &"close")
	_finish_marks()
	var reactor: Reactor = _session.arena as Reactor
	for i: int in 5:
		_campaign.cutscene.call("_go_on")
	check((reactor.get("_sleep") as float) > 0.0, "asleep")
	_campaign.cutscene.stop()
	check_eq(reactor.get("_sleep"), 0.0, "awake after it stops")
	_jump(&"ending_close")
	_campaign.box.skip()
	check(_session.is_at(&"cargo_deck"), "skipped: in the place of its last shot")
	# What has just been asked for, and the rest.
	await _frames(2)
	_teardown()


func test_a_new_place_is_ready_to_play() -> void:
	await _setup()
	var quality: SettingsData.Quality = Settings.data.quality
	Settings.data.quality = SettingsData.Quality.LOW
	var before: Place = _session.arena
	_session.go_to(&"dock")
	check(not (_session.arena as Level).look.key.shadow_enabled, "with the chosen quality")
	check(Debris.active.size() > 5, "with debris")
	for piece: Debris in Debris.active:
		check(_session.arena.is_inside(piece.position), "%s is in the new place" % piece.position)
	await tree.process_frame
	await tree.process_frame
	check(not is_instance_valid(before), "and the old one is gone")
	Settings.data.quality = quality
	_teardown()


## In the middle of the smallest room, with few places that are far enough.
func test_enemies_never_arrive_on_the_player() -> void:
	await _setup()
	_session.go_to(&"dock")
	await tree.physics_frame
	_player.teleport(Vector3.ZERO)
	for i: int in 200:
		var place: Vector3 = _session.call("_spawn_place")
		check(Vector2(place.x, place.z).length() > 5.0, "%s is away from them" % place)
	_teardown()


func test_the_training_starts_where_the_player_is_seen() -> void:
	await _setup()
	_jump(&"wake")
	_campaign.box.skip()
	check(_player.global_position.distance_to(Dock.BED) < 0.1, "at the bed after the scene")
	while _step_type() != &"tutorial":
		_campaign.call("_next")
	check(_player.global_position.distance_to(_session.arena.player_start().origin) < 0.1, "and away from it to play")
	_teardown()


func test_every_screen_fits_and_can_be_touched() -> void:
	await _setup()
	var safe: Rect2 = Rect2(90, 20, 1100, 670)
	tree.root.size = Vector2i(1280, 720)
	var screens: Array[Control] = [_menu(), _menu().credits, _menu().settings_menu, _menu().get("_confirm"),
			_menu().get("_hands"), _menu().get("_difficulty")]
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
	for id: StringName in [&"farewell", &"suspicion"] as Array[StringName]:
		_jump(id)
		await _until(func() -> bool: return _campaign.choice_menu.visible, 200)
		await _check_fits(_campaign.choice_menu, safe)
	_jump(&"hello")
	await _check_fits(_campaign.box, safe)
	_jump(&"training")
	_main.call("_pause")
	await _check_fits(_main.get_node("UI/PauseMenu") as Control, safe)
	_main.call("_go_back")
	_jump(&"cargo_1")
	for i: int in 2:
		_campaign.retry()
		_session.is_harmless = false
		_session.call("_hurt", 200.0, GameSession.HurtCause.OVERLOAD, Vector3.ZERO)
	check(((_main.get_node("UI/GameOver") as GameOver).get("_easier") as Control).visible, "with all its buttons")
	await _check_fits(_main.get_node("UI/GameOver") as Control, safe)
	for is_endless: bool in [false, true] as Array[bool]:
		_session.is_endless = is_endless
		_main.set("mode", 1 if is_endless else 2)
		_session.restart()
		_session.is_harmless = false
		_session.call("_hurt", 200.0, GameSession.HurtCause.OVERLOAD, Vector3.ZERO)
		await _check_fits(_main.get_node("UI/GameOver") as Control, safe)
	_teardown()


## Every line of the story, in the narrowest screen.
func test_every_text_fits() -> void:
	await _setup()
	var safe: Rect2 = Rect2(90, 20, 1100, 670)
	tree.root.size = Vector2i(1280, 720)
	_jump(&"hello")
	var box: DialogueBox = _campaign.box
	(box.find_children("*", "SafeArea", true, false)[0] as SafeArea).apply(safe)
	var panel: Control = box.get("_panel")
	var text: Label = box.get("_text")
	for step: Dictionary in _campaign.model.story.steps:
		for key: String in ["lines", "shots"]:
			if step["type"] in [&"upgrade", &"credits"]:
				continue
			for line: Dictionary in step.get(key, []) as Array:
				if not line.has("text"):
					continue
				box.show_line(line, key == "shots")
				await tree.process_frame
				check(text.get_line_count() <= 2, "two lines: %s" % line["text"])
				check(safe.grow(0.5).encloses(panel.get_global_rect()) \
						and panel.get_combined_minimum_size().y <= panel.size.y + 0.5, "inside: %s" % line["text"])
	_jump(&"cargo_1")
	(_hud.get("_area") as SafeArea).apply(safe)
	for step: Dictionary in _campaign.model.story.steps:
		var barks: Array = step.get("barks", [])
		for mark: Dictionary in step.get("marks", []) as Array:
			barks = barks + mark["barks"]
			await _check_goal_fits(mark.get("text", step.get("text", "")), step["hint"], mark["barks"])
			if mark.has("ends"):
				for key: String in ["touch", "desktop", "one_finger", "keys_left", "keys_right", "keys"]:
					await _check_goal_fits(mark["text"], DialogueScript.hint(mark, key), mark["barks"])
		for key: String in ["", "back_", "home_"]:
			if step["type"] in ([&"tow", &"hover", &"ride", &"tether", &"swarm", &"leap"] as Array[StringName]) and step.has(key + "text"):
				await _check_goal_fits(step[key + "text"], step[key + "hint"], step.get("barks", []) as Array)
		if step["type"] == &"truce":
			await _check_goal_fits(step["text"], step["hint"], step["barks"])
		for bark: Dictionary in barks:
			_hud.barks.interrupt(bark["speaker"], bark["text"])
			await tree.process_frame
			check((_hud.barks.get("_text") as Label).get_line_count() <= 2, "two lines: %s" % bark["text"])
		for goal: Dictionary in step.get("goals", []) as Array:
			for key: String in ["touch", "desktop", "one_finger", "keys_left", "keys_right", "keys"]:
				_hud.objective.present(goal["text"], DialogueScript.hint(goal, key))
				_hud.barks.interrupt(&"eco", goal["intro"])
				await _frames(2)
				check(not _hud.objective.get_global_rect().intersects(_hud.barks.get_global_rect()),
						"apart: %s" % goal["text"])
	_teardown()


## The panel of what to do and what is said meanwhile, at the same time.
func _check_goal_fits(text: String, how: String, barks: Array) -> void:
	_hud.objective.present(text, how)
	for bark: Dictionary in barks:
		_hud.barks.interrupt(bark["speaker"], bark["text"])
		await _frames(2)
		check(not _hud.objective.get_global_rect().intersects(_hud.barks.get_global_rect()),
				"apart: %s, %s" % [text, bark["text"]])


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
	for i: int in 20000:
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
				for enemy: Enemy in _session.enemies.duplicate() as Array[Enemy]:
					enemy.hit(1000.0, Vector3.ZERO)
				_session.health.current = maxf(_session.health.current, 60.0)
			&"upgrade":
				if _rng.randf() < 0.1:
					_campaign.upgrade_menu.buttons.pick_random().pressed.emit()
			&"credits":
				if _rng.randf() < 0.1:
					_campaign.credits.go_back()
			&"ask":
				# The first two are the ones to confirm, which it does not use.
				if _rng.randf() < 0.1 and _campaign.choice_menu.visible:
					_campaign.choice_menu.buttons.slice(2).pick_random().pressed.emit()
			&"truce":
				# Whoever has patience waits, and the other hits it as soon as they can.
				if _is_violent and _rng.randf() < 0.1 and _campaign.truce.sentinel != null:
					_campaign.truce.sentinel.hit(20.0, Vector3.ZERO)
			&"marks", &"tow", &"hover", &"ride", &"tether", &"swarm", &"leap":
				if _rng.randf() < 0.05:
					_finish_marks()
	check(false, "stuck at %s" % _step())


## Something is going on, and it can be seen.
func _check_alive() -> void:
	var step: StringName = _step()
	check_eq(Engine.time_scale, 1.0, "%s: time" % step)
	var is_game: bool = _step_type() in CampaignDirector.CONTROL_TYPES
	check_eq(_campaign.has_control(), is_game, "%s: control" % step)
	check_eq(_hud.visible, is_game, "%s: HUD" % step)
	check_eq(_touch_controls.visible, is_game, "%s: touch buttons" % step)
	if is_game:
		_check_in_game()
	else:
		check(_campaign.cutscene.camera.current, "%s: camera of the story" % step)
	check_eq(_campaign.truce.is_active(), _step_type() == &"truce", "%s: truce" % step)
	var is_errand: bool = _step_type() in ([&"tow", &"hover", &"ride", &"tether", &"swarm", &"leap"] as Array[StringName]) \
			or (_step_type() == &"marks" and not _campaign.model.current().has("strikes"))
	check_eq(_campaign.errand() != null, is_errand, "%s: a walk" % step)
	check_eq(_campaign.marks.is_active(), _step_type() == &"marks" and not is_errand, "%s: marks" % step)
	if _step_type() == &"ask":
		# First the shot, alone.
		check(not _campaign.box.visible, "%s: nobody talks" % step)
		return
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
	check_eq(_session.enemies.size(), 0)


func test_the_choice_takes_its_time() -> void:
	await _setup()
	LastInput.kind = LastInput.Kind.TOUCH
	_jump(&"final_choice")
	var menu: ChoiceMenu = _campaign.choice_menu
	var card: NeonButton = _card(&"option", &"release")
	await _ticks(20)
	check(card.disabled, "nothing works at once")
	await _tap(0, card.get_global_rect().get_center())
	check(not menu.is_confirming(), "locked at first")
	await _ticks(60)
	var focused: Control = tree.root.gui_get_focus_owner()
	check(focused == null or not focused.has_focus(true), "nothing highlighted on a phone")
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
	check_eq(_step(), &"open_locks")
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


## Nothing is lost by closing the app in the credits: the epilogue waits until it has been
## seen or skipped, with the shots of its ending. After it, there is nothing to go on with.
func test_the_epilogue_waits_until_it_has_been_seen() -> void:
	await _setup()
	for ending: StringName in [&"close", &"release"] as Array[StringName]:
		_jump(&"final_choice")
		_campaign.call("_on_option_chosen", ending)
		while _step() != &"credits":
			if _step_type() == &"marks":
				_finish_marks()
			else:
				_campaign.box.skip()
		check_eq((_campaign.credits.get("_button") as Button).text, "common.continue")
		# Closed right here.
		_campaign.data = _saved()
		check(_campaign.data.is_endless_unlocked and _campaign.data.ending == ending, "finished")
		_main.call("go_to_menu")
		check((_menu().get("_continue") as Control).visible, "with something to see")
		_menu().continue_pressed.emit()
		await _pass_title()
		check_eq(_step(), &"epilogue")
		check_eq(_campaign.model.ending, ending)
		check_eq(_player.has_glove, ending == &"release", "their hand")
		var shots: Array = _campaign.cutscene.get("_shots")
		check(shots.size() > 3 and shots.all(func(shot: Dictionary) -> bool:
				return shot.get("ending", ending) == ending), "only its shots")
		_main.call("_go_back")
		check(tree.paused, "it can be paused")
		check(((_main.get_node("UI/PauseMenu") as PauseMenu).get("_retry") as Control).visible, "and repeated")
		_main.call("retry")
		check_eq(_step(), &"epilogue")
		_campaign.box.skip()
		_check_at_rest()
		check(_saved().is_endless_unlocked and not _saved().has_progress(), "nothing left")
	_teardown()


## In a scene there is nothing turning around them, and nothing bursts.
func test_the_vortex_lets_go_when_the_control_is_lost() -> void:
	await _setup()
	var bursts: Array[StringName] = []
	_vortex.overloaded.connect(func(_at: Vector3) -> void: bursts.append(_step()))
	for id: StringName in [&"contact", &"farewell", &"leave_dock", &"upgrade_1", &"suspicion", &"final_choice",
			&"ending_close", &"credits",
			&"epilogue"] as Array[StringName]:
		_jump(&"dock_first")
		var pieces: Array[Debris] = []
		# Overloaded, and about to burst.
		for i: int in 6:
			pieces.append(_give(Debris.Kind.CAR))
		await _ticks(110)
		check(_vortex.model.load_ratio() > 1.0, "still up")
		_walk_to(id)
		_campaign.call("_enter")
		check_eq(_vortex.model.load_mass(), 0.0, "%s: let go" % id)
		for piece: Debris in pieces:
			check(piece.linear_velocity.length() < 4.0, "%s: gently" % id)
		await _ticks(40)
		check_eq(_vortex.model.load_mass(), 0.0, "%s: and it stays so" % id)
		check(not ((_main.get_node("World/Vfx") as VfxDirector).black_hole.get("_core") as Node3D).visible,
				"%s: no black hole" % id)
	# Also behind the title of a chapter.
	_jump(&"cargo_3")
	_give(Debris.Kind.CRATE)
	_walk_to(&"leave_dock")
	_campaign.call("_show_title")
	check_eq(_vortex.model.load_mass(), 0.0, "title")
	check_eq(bursts, [] as Array[StringName], "no burst in a scene")
	_teardown()


func test_a_double_tap_on_skip_leaves_only_one_step() -> void:
	await _setup()
	for ids: Array in [[&"farewell_after", &"first_log"], [&"guardian_falls", &"last_talk"], [&"suspicion_after", &"third_log"]] as Array[Array]:
		for with_key: bool in [false, true] as Array[bool]:
			_jump(ids[0])
			await _ticks(40)
			var at: Vector2 = (_campaign.box.get("_skip") as Control).get_global_rect().get_center()
			for i: int in 3:
				if with_key:
					_press(&"skip")
				else:
					await _tap(0, at)
				await _frames(4)
				check_eq(_step(), ids[1], "tap %d" % i)
			await _ticks(40)
			_press(&"skip")
			check(_step() != ids[1], "later it works")
	_teardown()


## The click that closes a conversation is not a shot, not even if it is held.
func test_the_click_that_ends_a_talk_does_not_launch() -> void:
	await _setup()
	tree.root.size = Vector2i(1280, 720)
	var launches: Array[int] = [0]
	_vortex.launched.connect(func(_piece: Debris) -> void: launches[0] += 1)
	_jump(&"contact")
	await _frames(2)
	while (_campaign.box.get("_next") as int) < (_campaign.box.get("_lines") as Array).size():
		_campaign.box.tap()
	_campaign.box.tap()
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = tree.root.get_final_transform() * Vector2(600, 300)
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	check_eq(_step(), &"dock_first")
	check(_is_playing(), "in control")
	_give(Debris.Kind.CRATE)
	await _ticks(30)
	check_eq(launches[0], 0)
	check(not _player.intent.launch, "nothing pressed")
	click.pressed = false
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	_teardown()


func test_a_text_is_not_cut_before_it_can_be_read() -> void:
	await _setup()
	_jump(&"wake")
	var text: String = "Un texto demasiado largo para el poco tiempo que tiene este plano."
	_campaign.cutscene.play([{"id": &"a", "seconds": 0.5, "speaker": &"eco", "text": text}, {"id": &"b", "seconds": 5.0}])
	var box: DialogueBox = _campaign.box
	var readable: int = 0
	for i: int in 600:
		await tree.process_frame
		if _campaign.cutscene.get("_index") == 1:
			break
		readable += int(box.is_complete())
	check_eq(_campaign.cutscene.get("_index"), 1, "it goes on in the end")
	check(readable >= 60, "a second at least: %d frames" % readable)
	_teardown()


func test_shots_from_the_same_place_are_one_move() -> void:
	await _setup()
	_jump(&"wake")
	var cutscene: Cutscene = _campaign.cutscene
	cutscene.play([{"id": &"a", "seconds": 0.5}, {"id": &"a", "seconds": 1.5}, {"id": &"b", "seconds": 1.0},
			{"id": &"a", "seconds": 4.0}])
	check_near(cutscene.get("_view_seconds"), 2.0, 0.001, "until the next place")
	await _until(func() -> bool: return cutscene.get("_index") == 1, 120)
	check(cutscene.get("_view_time") >= 0.5, "it goes on")
	var before: Vector3 = cutscene.camera.global_position
	await _frames(1)
	check(cutscene.camera.global_position.distance_to(before) < 0.05, "without a jump")
	cutscene.call("_go_on")
	check_near(cutscene.get("_view_seconds"), 1.0, 0.001, "another place")
	check_near(cutscene.get("_view_time"), 0.0, 0.001, "from the beginning")
	_teardown()


## The touch controls ignore a gamepad, so its text would be a lie on a phone.
func test_the_hints_are_for_the_controls_that_there_are() -> void:
	for is_touch: bool in [false, true] as Array[bool]:
		await _setup()
		_campaign.tutorial.is_touch = is_touch
		_jump(&"training")
		var goal: Dictionary = (_campaign.model.current()["goals"] as Array)[0]
		for kind: LastInput.Kind in LastInput.Kind.values() as Array:
			LastInput.kind = kind
			await _ticks(2)
			check_eq((_hud.objective.get("_hint") as Label).text, goal["touch" if is_touch else "desktop"])
		LastInput.kind = LastInput.Kind.KEYBOARD
		_teardown()


## The menu happens in the reactor: it gets ready while they decide, and what was already
## being loaded is not lost.
func test_the_way_back_to_the_menu_is_ready_in_the_pause() -> void:
	await _setup()
	_jump(&"dock_first")
	_session.go_to(&"dock")
	check(not _is_loading(&"reactor"), "not before")
	Place.prepare(&"cargo_deck")
	_main.call("_pause")
	await _frames(2)
	check(_is_loading(&"reactor") and _is_loading(&"cargo_deck"), "both")
	_main.call("go_to_menu")
	check(not _is_loading(&"reactor"), "used")
	# The same after losing.
	_jump(&"dock_first")
	_session.go_to(&"dock")
	_session.call("_hurt", 200.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
	check(_is_loading(&"reactor"), "after losing")
	_main.call("go_to_menu")
	check(_session.is_at(&"reactor"), "back")
	# Nothing to load for what is already there.
	_main.call("start_endless")
	_main.call("_pause")
	check(not _is_loading(&"reactor"), "already there")
	_teardown()


func test_the_final_screen_tells_the_truth() -> void:
	await _setup()
	var over: GameOver = _main.get_node("UI/GameOver")
	var texts: Array[String] = []
	for cause: GameSession.HurtCause in [GameSession.HurtCause.SHOT, GameSession.HurtCause.STRIKE,
			GameSession.HurtCause.OVERLOAD] as Array[GameSession.HurtCause]:
		_jump(&"dock_first")
		if cause == GameSession.HurtCause.STRIKE:
			var zone: StrikeZone = StrikeZone.new()
			zone.damage = 200.0
			zone.radius = 3.0
			_main.get_node("World").add_child(zone)
			zone.global_position = _player.global_position
			_session.call("_on_zone_struck", zone)
			zone.free()
		else:
			_session.call("_hurt", 200.0, cause, Vector3.ZERO)
		check(_session.is_over, "over")
		check_eq(_session.hurt_cause, cause)
		texts.append(Texts.of((over.get("_cause") as Label).text))
		check_eq(Texts.of((over.get("_best") as Label).text).get_slice("\n", 0), "Vuelves al principio de este combate.")
	check_eq(texts, ["Te alcanzó un disparo", "Te alcanzó un círculo rojo", "Tu vórtice estalló por sobrecarga"] as Array[String])
	_teardown()


func _is_loading(level: String) -> bool:
	return ResourceLoader.load_threaded_get_status("%s/%s/%s.glb" % [Level.MODELS, level, level]) \
			!= ResourceLoader.THREAD_LOAD_INVALID_RESOURCE


func test_the_mouse_is_only_taken_to_play() -> void:
	await _setup()
	var input: DesktopInput = _main.get("_input_source")
	check(not input.captures_mouse, "the menu")
	for id: StringName in [&"wake", &"hello", &"training", &"dock_first", &"upgrade_1", &"final_choice", &"credits"] as Array[StringName]:
		_jump(id)
		check_eq(input.captures_mouse, _step_type() in [&"tutorial", &"combat"], id)
	_main.call("start_endless")
	var endless: EndlessDirector = _main.get("endless")
	await _until(func() -> bool: return endless.crossing == EndlessDirector.Crossing.NONE, 300)
	check(input.captures_mouse, "endless, once it is seen")
	_session.call("_hurt", 200.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
	check(not input.captures_mouse, "the final screen")
	_teardown()


func test_nothing_works_under_the_loading_screen() -> void:
	_remove_files()
	tree.root.size = Vector2i(1280, 720)
	_instantiate()
	tree.root.add_child(_main)
	await tree.process_frame
	check(not _main.get("is_loaded"), "loading")
	for button: NeonButton in _menu().buttons:
		check(button.disabled, "off: %s" % button)
	await _tap(0, (_menu().get("_new") as Control).get_global_rect().get_center())
	_press(&"ui_accept")
	check_eq(_main.get("mode"), 0, "still in the menu")
	await _until(func() -> bool: return _main.get("is_loaded"), 60)
	check_eq(_main.get("mode"), 0)
	_teardown()


func test_the_training_can_be_skipped_from_the_pause() -> void:
	await _setup()
	_jump(&"training")
	_main.call("_pause")
	var pause: PauseMenu = _main.get_node("UI/PauseMenu")
	check((pause.get("_skip") as Control).visible, "offered")
	pause.skip_pressed.emit()
	check(not tree.paused, "it goes on")
	check_eq(_step(), &"contact")
	_jump(&"dock_first")
	_main.call("_pause")
	check(not (pause.get("_skip") as Control).visible, "only there")
	_teardown()


func test_each_chapter_starts_where_its_place_says() -> void:
	await _setup()
	for id: StringName in [&"leave_dock", &"cargo_3"] as Array[StringName]:
		_jump(id)
		_player.teleport(Vector3(9, 0, 9))
		_player.look_yaw = 2.0
		while not _campaign.title.is_blocking():
			_campaign.call("_next")
		await _pass_title()
		var start: Transform3D = _session.arena.player_start()
		# The first shot can have a place of its own for them.
		if _step_type() == &"cutscene":
			var stand: Transform3D = _session.arena.stand((_campaign.model.current()["shots"] as Array)[0]["id"])
			start = stand if stand != Transform3D.IDENTITY else start
		check(_player.global_position.distance_to(start.origin) < 0.5, "after %s: %s" % [id, _player.global_position])
		check_near(angle_difference(_player.look_yaw, start.basis.get_euler().y), 0.0)
	_teardown()


## Keys while the card fades out are for what is already going on under it.
func test_the_title_does_not_keep_the_keys_of_what_comes_next() -> void:
	await _setup()
	_jump(&"leave_dock")
	while not _campaign.title.is_blocking():
		_campaign.call("_next")
	await _pass_title()
	check(_campaign.title.visible, "fading")
	await _frames(12)
	check(_campaign.title.visible, "still")
	check(not _campaign.box.is_complete(), "a text")
	_press(&"ui_accept")
	check(_campaign.box.is_complete(), "it got the key")
	_teardown()


func test_what_is_said_waits_in_a_pause() -> void:
	await _setup()
	_jump(&"cargo_2")
	await _ticks(5)
	check(_hud.barks.is_busy(), "talking")
	var left: float = _hud.barks.get("_time_left")
	_main.call("_pause")
	await _frames(120)
	check_eq(_hud.barks.get("_time_left"), left, "it waits")
	_main.call("_go_back")
	await _frames(10)
	check((_hud.barks.get("_time_left") as float) < left, "it goes on")
	_teardown()


## On any device, whoever uses keys or a gamepad sees what they press.
func test_the_focus_and_the_keys_show_with_what_is_used() -> void:
	await _setup()
	LastInput.kind = LastInput.Kind.TOUCH
	_main.call("go_to_menu")
	var button: Control = _menu().get("_new")
	check(button.has_focus() and not button.has_focus(true), "hidden with fingers")
	_send_pad(JOY_BUTTON_DPAD_DOWN)
	var owner: Control = tree.root.gui_get_focus_owner()
	check(owner.has_focus(true), "shown with a gamepad")
	await _tap(0, Vector2(1200, 20))
	check(not tree.root.gui_get_focus_owner().has_focus(true), "hidden again")
	_jump(&"hello")
	var skip: Button = _campaign.box.get("_skip")
	await _frames(2)
	check(not skip.text.contains("Tab") and not skip.text.contains("[Y]"), "no key for a finger")
	_send_pad(JOY_BUTTON_DPAD_DOWN)
	await _frames(2)
	check(skip.text.contains("[Y]"), "gamepad")
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_SHIFT
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await _frames(2)
	check(skip.text.contains("[Tab]"), "keyboard")
	check(skip.get_global_rect().end.x <= tree.root.get_visible_rect().end.x, "inside")
	key.pressed = false
	Input.parse_input_event(key)
	_teardown()


func test_the_b_button_goes_back_in_a_confirmation() -> void:
	await _setup()
	await _continue_at(&"cargo_2", 1)
	_main.call("go_to_menu")
	_menu().call("_on_new_pressed")
	_send_pad(JOY_BUTTON_B)
	check(not _menu().has_submenu() and _main.get("mode") == 0, "no new game")
	_jump(&"final_choice")
	_card(&"option", &"close").pressed.emit()
	_send_pad(JOY_BUTTON_B)
	check(not _campaign.choice_menu.is_confirming() and _step_type() == &"choice", "back to both")
	_send_pad(JOY_BUTTON_B)
	check_eq(_step_type(), &"choice", "and there it does nothing")
	_main.call("go_to_menu")
	_menu().call("_open_settings")
	_send_pad(JOY_BUTTON_B)
	check(not _menu().has_submenu(), "out of the settings")
	_menu().open_submenu(_menu().credits)
	_send_pad(JOY_BUTTON_B)
	check(not _menu().has_submenu(), "out of the credits")
	_jump(&"credits")
	_send_pad(JOY_BUTTON_B)
	check_eq(_step(), &"epilogue", "also at the end")
	_teardown()


## First the picture, alone. Then the question, below it, which a tap answers.
func test_a_question_over_a_shot() -> void:
	await _setup()
	LastInput.kind = LastInput.Kind.TOUCH
	for answer: StringName in [&"stay", &"go"] as Array[StringName]:
		_jump(&"farewell")
		var menu: ChoiceMenu = _campaign.choice_menu
		await _ticks(100)
		check(not menu.visible and not _campaign.box.visible, "two seconds alone")
		check(_campaign.cutscene.camera.current and _session.is_harmless, "over the fallen")
		await _tap(0, Vector2(640, 360))
		check_eq(_step(), &"farewell", "a tap does nothing")
		await _until(func() -> bool: return menu.visible, 60)
		var card: NeonButton = _card(&"option", answer)
		await _ticks(10)
		check(card.disabled, "locked at first")
		await _tap(0, card.get_global_rect().get_center())
		check_eq(_step(), &"farewell", "nobody answers by accident")
		await _ticks(300)
		check_eq(_step(), &"farewell", "without any hurry")
		check(card.get_global_rect().position.y > tree.root.get_visible_rect().size.y * 0.6, "below what it is about")
		await _tap(0, card.get_global_rect().get_center())
		check_eq(_step(), &"farewell_after", "once is enough")
		check_eq(_campaign.model.answers[&"farewell"], answer)
		check(not menu.visible, "gone")
	_teardown()


func test_the_last_light() -> void:
	await _setup()
	var cutscene: Cutscene = _campaign.cutscene
	_jump(&"farewell")
	var dock: Dock = _session.arena as Dock
	var light: CalmLight = dock.get("_fallen_light")
	check(light.is_visible_in_tree() and light.power == 1.0, "one light left")
	for piece: Debris in Debris.active:
		check(piece.state != Debris.State.LOOSE or piece.global_position.distance_to(Dock.FALLEN) > Dock.FALLEN_SIZE / 2.0,
				"nothing under it")
	await _ticks(130)
	var at: Vector3 = cutscene.camera.global_position
	_campaign.call("_on_answered", &"stay")
	check_eq(cutscene.get("_black"), 0.0, "without any cut")
	check(cutscene.camera.global_position.distance_to(at) < 0.05, "nor a jump")
	await _ticks(145)
	check_eq(light.power, 1.0, "still on")
	var changes: int = 0
	var before: float = 1.0
	for i: int in 45:
		await _ticks(1)
		changes += int(light.power != before)
		before = light.power
	check_eq(changes, 5, "it blinks twice and goes out")
	check_eq(light.power, 0.0)
	await _until(func() -> bool: return _step() != &"farewell_after", 60)
	_walk_to_from_here(&"leave_dock")
	check((dock.get("_fallen") as Node3D).is_visible_in_tree() and light.power == 0.0, "dark, by the door")
	# Left there: the light stays.
	_jump(&"farewell")
	_campaign.call("_on_answered", &"go")
	check_eq(cutscene.shot_id(0), &"dock_door")
	check(light.is_visible_in_tree() and light.power == 1.0, "on, behind them")
	_walk_to_from_here(&"leave_dock")
	check(light.is_visible_in_tree() and light.power == 1.0, "and it stays on")
	# A game that never got to know it.
	_jump(&"leave_dock")
	check(not light.is_visible_in_tree(), "it is not there")
	_teardown()


## Skipping never leaves the light half on.
func test_skipping_the_last_light_at_any_frame() -> void:
	await _setup()
	for frames: int in [0, 1, 50, 158, 163, 170, 179, 200] as Array[int]:
		_jump(&"farewell")
		_campaign.call("_on_answered", &"stay")
		await _frames(frames)
		check_eq(_step(), &"farewell_after", "after %d" % frames)
		_campaign.box.skip()
		check_eq(_step(), &"first_log")
		_walk_to_from_here(&"leave_dock")
		await _frames(1)
		check_eq((_session.arena.get("_fallen_light") as CalmLight).power, 0.0, "out, after %d frames" % frames)
	_teardown()


func test_pointing_at_the_camera() -> void:
	await _setup()
	_jump(&"suspicion")
	check(_campaign.choice_menu.visible or _campaign.cutscene.is_showing(&"deck_vega"), "over their face")
	await _ticks(60)
	_campaign.call("_on_answered", &"tell")
	await _ticks(60)
	check_near(_player.look_pitch, Player.MAX_PITCH, 0.01, "up, at the speaker")
	check(((_player.get("_body") as PlayerModel).get("_aim_time") as float) > 0.5, "the arm holds")
	await _until(func() -> bool: return _step() != &"suspicion_after", 200)
	check_eq(_step(), &"third_log")
	_jump(&"suspicion")
	_campaign.call("_on_answered", &"hide")
	check_eq(_campaign.cutscene.shot_id(0), &"vega_back")
	_teardown()


## Closed, retried or left while something is asked.
func test_a_question_can_be_left_at_any_frame() -> void:
	await _setup()
	for id: StringName in [&"farewell", &"suspicion"] as Array[StringName]:
		for ticks: int in [0, 1, 60, 121, 130, 200] as Array[int]:
			_jump(id)
			await _ticks(ticks)
			check_eq(_step(), id)
			_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			check(tree.paused, "paused")
			await _frames(3)
			_main.call("_go_back")
			check(not tree.paused, "back")
			_check_alive()
			_main.call("go_to_menu")
			check(not _campaign.choice_menu.visible, "%s, %d: no question" % [id, ticks])
			await _ticks(130)
			check(not _campaign.choice_menu.visible, "%s, %d: nor later" % [id, ticks])
			_check_at_rest()
	_teardown()


## Of each answer, only its own lines, and both of them in every place.
func test_what_was_answered_comes_back() -> void:
	await _setup()
	for answer: int in 2:
		_answer = answer
		for id: StringName in [&"first_log", &"third_log", &"admission", &"confession", &"last_talk"] as Array[StringName]:
			_jump(id)
			var shown: Array = _campaign.box.get("_lines")
			var wanted: Array = _campaign.model.shown(_campaign.model.current()["lines"])
			check_eq(shown, wanted, id)
			check(wanted.size() < (_campaign.model.current()["lines"] as Array).size(), "%s: not all of them" % id)
			check(wanted.any(func(line: Dictionary) -> bool: return line.has("if")), "%s: but its own" % id)
	_answer = 0
	_teardown()


## A game of 0.2.0 has no answers. It goes on from any of its checkpoints, asks what is still
## ahead and says nothing about the rest.
func test_a_saved_game_of_before_goes_on_to_the_end() -> void:
	await _setup()
	_rng.seed = 11
	for from: Array in [[&"cargo_2", &"close"], [&"cargo_3", &"release"], [&"guardian", &"close"]] as Array[Array]:
		var model: CampaignModel = CampaignModel.new()
		check(model.restore({"step": from[0]}), "%s is still there" % from[0])
		_campaign.data.record(model, UpgradeModel.new())
		_main.call("go_to_menu")
		_menu().continue_pressed.emit()
		await _pass_title()
		check_eq(_step(), from[0])
		check(_campaign.model.answers.is_empty(), "nothing was asked")
		var seen: Array[StringName] = []
		await _play_until(func() -> bool: return _step_type() == &"choice", seen)
		check_eq(_campaign.model.answers.size(), {&"cargo_2": 3, &"cargo_3": 1, &"guardian": 0}[from[0]], "only what came after")
		_campaign.call("_on_option_chosen", from[1])
		await _play_until(func() -> bool: return _main.get("mode") == 0, seen)
		_check_at_rest()
		check_eq(_saved().ending, from[1], "to the end")
	_teardown()


## Two texts over the same picture: the camera goes on as if it was one shot.
func test_shots_in_a_row_with_the_same_picture_are_one() -> void:
	await _setup()
	_jump(&"wake")
	var cutscene: Cutscene = _campaign.cutscene
	cutscene.play([{"id": &"a", "seconds": 1.0}, {"id": &"a", "seconds": 1.0}, {"id": &"b", "seconds": 1.0}])
	await _until(func() -> bool: return cutscene.get("_index") == 1, 100)
	check_eq(cutscene.get("_black"), 0.0, "no cut")
	var before: Vector3 = cutscene.camera.global_position
	await _frames(2)
	check(before.distance_to(cutscene.camera.global_position) < 0.05, "no jump")
	await _until(func() -> bool: return cutscene.get("_index") == 2, 100)
	check((cutscene.get("_black") as float) > 0.0, "another picture")
	_teardown()


func _until_shot(id: StringName) -> void:
	await _until(func() -> bool: return _session.guardian != null \
			or not _campaign.cutscene.is_active(), 4000)
	check(_campaign.cutscene.is_active(), "during %s" % id)


## Kills whatever comes until the combat ends.
func _win() -> void:
	var id: StringName = _step()
	for i: int in 3000:
		if _step() != id:
			return
		for enemy: Enemy in _session.enemies.duplicate() as Array[Enemy]:
			enemy.hit(1000.0, Vector3.ZERO)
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
		_pass_step(_campaign.model, _ending)


## Whatever it asks is answered with the option _answer.
func _pass_step(model: CampaignModel, ending: StringName) -> void:
	var step: Dictionary = model.current()
	if step["type"] == &"choice":
		model.choose(ending)
	elif step["type"] in CampaignModel.QUESTION_TYPES:
		model.answer(model.questions()[step["id"]][_answer])
	else:
		model.advance()


## How they are played is in its own tests: here it is as if it was over.
func _finish_marks() -> void:
	var errand: Errand = _campaign.errand()
	if errand != null:
		errand.stop()
		errand.ended.emit()
		return
	_campaign.marks.stop()
	_campaign.marks.ended.emit()


## From the step where the game is, with what has been answered.
func _walk_to_from_here(id: StringName) -> void:
	while _step() != id:
		_pass_step(_campaign.model, _ending)
	_campaign.call("_enter")


## From the menu, with a save at that checkpoint.
func _continue_at(id: StringName, upgrades: int) -> void:
	var model: CampaignModel = CampaignModel.new()
	var taken: UpgradeModel = UpgradeModel.new()
	while model.current()["id"] != id:
		_pass_step(model, _ending)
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


func _send_pad(button: JoyButton) -> void:
	for pressed: bool in [true, false] as Array[bool]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _setup() -> void:
	_remove_files()
	await _start_app()


func _start_app() -> void:
	_instantiate()
	tree.root.add_child(_main)
	await _until(func() -> bool: return _main.get("is_loaded"), 60)
	# As on a phone.
	_touch_controls = TouchControls.new()
	_touch_controls.input = TouchInput.new()
	_main.get_node("UI").add_child(_touch_controls)
	_touch_controls.add_child(_touch_controls.input)
	_main.set("_touch_controls", _touch_controls)


func _instantiate() -> void:
	# What it asks the first time has tests of its own.
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", _save_path)
	_campaign = _main.get("campaign")
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_hud = _main.get_node("UI/Hud")
	_session.record_path = _record_path


func _teardown() -> void:
	tree.paused = false
	if _campaign.is_active():
		_campaign.leave()
	_main.free()
	tree.root.size = _window
	Settings.data.hands_asked = false
	# Whoever waits for something half loaded draws meanwhile, and the next game may not
	# be ready for that.
	for level: String in ["reactor", "dock", "cargo_deck", "outside"] as Array[String]:
		for path: String in Level._paths(level):
			if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				Level._take(path)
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
