extends TestCase
## Nexo in the story: there since a step says so, out of the way of what is told, and with its own moments.

const PATH: String = "user://test_companion_story_%d%s.cfg"

var _main: Node
var _campaign: CampaignDirector
var _session: GameSession
var _player: Player
var _friend: Companion
var _hud: Hud
var _settings: SettingsData
var _told: Array[String] = []
var _stage: CompanionStage
var _ending: StringName = &"close"


func test_it_comes_with_the_first_fight_if_no_step_says_it() -> void:
	await _setup()
	_forget_nexo()
	var first: int = _campaign.model.story.steps.find_custom(func(step: Dictionary) -> bool: return step["type"] == &"combat")
	for i: int in first:
		await _go_to(_campaign.model.story.steps[i]["id"])
		check(not _friend.is_here(), "not yet in %s" % _campaign.model.current()["id"])
	await _go_to(_campaign.model.story.steps[first]["id"])
	check(_friend.is_here() and _friend.may_fetch, "with the fight")
	check(_friend.global_position.distance_to(_player.vortex_center()) < 5.0, "next to them")
	check_eq(_friend.memory.runs, 1)
	_main.call("go_to_menu")
	check(not _friend.is_here(), "gone with the story")
	await _teardown()


## Each type of step, in its own place.
func test_it_is_out_of_the_way_of_what_is_told() -> void:
	await _setup()
	var seen: Array[StringName] = []
	for step: Dictionary in _campaign.model.story.steps:
		var type: StringName = step["type"]
		if type in seen or step["chapter"] == 1 or step.has("ending"):
			continue
		# After the credits only what comes next is saved.
		if step.has("nexo") or type == &"credits":
			continue
		seen.append(type)
		await _go_to(step["id"])
		var manner: StringName = _friend.rules.manner(type)
		check_eq(_friend.manner, manner, step["id"])
		check_eq(_friend.is_here(), manner != CompanionRules.AWAY, step["id"])
		check_eq(_friend.may_fetch, type == &"combat", "%s: it brings nothing that somebody could need" % step["id"])
	check(seen.size() >= 9, "%s" % [seen])
	await _teardown()


func test_a_step_can_say_it() -> void:
	await _setup()
	_forget_nexo()
	var steps: Array[Dictionary] = _campaign.model.story.steps
	var second: int = steps.find_custom(func(step: Dictionary) -> bool: return step["chapter"] == 2 and step["type"] == &"marks")
	var combat: int = steps.find_custom(func(step: Dictionary) -> bool: return step["type"] == &"combat")
	steps[second]["nexo"] = &"still"
	await _go_to(steps[combat]["id"])
	check(not _friend.is_here(), "nobody has said yet that it comes")
	await _go_to(steps[second]["id"])
	check_eq([_friend.is_here(), _friend.manner], [true, &"still"], "it comes")
	_friend.set("_goal_of_now", Vector3.INF)
	_hear()
	await _ticks(300)
	check_eq(_told, [] as Array[String], "and does nothing else")
	await _go_to(steps[second + 1]["id"])
	check_eq(_friend.manner, _friend.rules.manner(steps[second + 1]["type"]), "from there on, as its type")
	await _teardown()


## Somebody who has never seen it: it was under a crate, it hides, and it comes closer.
func test_a_stranger_finds_it_in_the_dock() -> void:
	await _setup()
	await _go_to(&"hello")
	check(not _friend.is_here(), "not yet")
	await _go_to(&"training")
	check(_friend.is_here() and _friend.part != null, "under the crate")
	var crate: Debris = _stage.get("_crate")
	var caught: Vector3 = _friend.global_position
	check(caught.distance_to(crate.global_position) < 1.2 and caught.y < 0.6, "%s, %s" % [caught, crate.global_position])
	check(crate.global_position.distance_to(_player.global_position) < 5.0, "in front of them")
	await _ticks(120)
	check(_friend.global_position.distance_to(caught) < 0.1, "it cannot get out")
	crate.capture(Vector3.ZERO)
	await _ticks(240)
	check(_friend.global_position.distance_to(Dock.BEHIND_BED) < 0.8, "it hides: %s" % _friend.global_position)
	await _go_to(&"meet")
	check(_campaign.cutscene.is_showing(&"dock_meet"), _shot())
	check(_friend.global_position.distance_to(_player.global_position) > 2.0, "still far")
	await _ticks(230)
	check(_friend.global_position.distance_to(_player.vortex_center()) < 1.8, "it has come")
	check_eq((_friend.get("_text") as Label3D).text, "companion.name")
	await _until(func() -> bool: return _step() == &"contact", 700)
	check(not _friend.is_here(), "while they talk")
	await _teardown()


func test_a_friend_comes_straight_to_them() -> void:
	await _setup()
	_friend.memory.bond = 0.4
	_friend.memory.runs = 3
	await _go_to(&"training")
	await _ticks(30)
	check(not (_friend.get("_text") as Label3D).visible, "it does not greet anybody from under a crate")
	(_stage.get("_crate") as Debris).capture(Vector3.ZERO)
	await _ticks(150)
	check(_friend.global_position.distance_to(_player.vortex_center()) < 3.0, "%s" % _friend.global_position)
	await _go_to(&"meet")
	await _ticks(230)
	check_eq((_friend.get("_text") as Label3D).text, "companion.hello")
	await _teardown()


## Whatever it has said just before, in another game.
func test_its_name_is_always_told_in_the_dock() -> void:
	await _setup()
	_main.call("start_endless")
	await _until(func() -> bool: return _friend.is_here(), 400)
	_friend.set("_say_in", 0.0)
	_friend.call("_say", "companion.here")
	await _go_to(&"training")
	await _go_to(&"meet")
	check(_friend.get("_say_in") > 10.0, "it has just talked")
	await _ticks(230)
	var text: Label3D = _friend.get("_text")
	check_eq([text.text, text.visible], ["companion.name", true])
	await _teardown()


## Who was already in the middle of the story when it came to the game.
func test_who_goes_on_learns_its_name_once() -> void:
	await _setup()
	await _go_to(&"hangar_lane")
	check(_friend.is_here() and _friend.manner == CompanionRules.STILL, "it is there")
	check_eq(await _names_in(200), 0, "it is not the moment")
	await _go_to(_first(&"tow", 2))
	_hud.barks.clear()
	_hud.barks.say(&"eco", "hud.wave")
	check_eq(await _names_in(40), 0, "somebody is talking")
	_hud.barks.clear()
	_friend.set("_say_in", 1.0)
	check_eq(await _names_in(30), 0, "it has just said something else")
	check_eq(await _names_in(60), 1, "now")
	# Nobody has had the time to read it.
	_hud.barks.say(&"eco", "hud.wave")
	await _ticks(3)
	_hud.barks.clear()
	_friend.set("_say_in", 0.0)
	check_eq(await _names_in(200), 1, "until it has been read")
	_friend.set("_say_in", 0.0)
	check_eq(await _names_in(200), 0, "and never again")
	_friend.memory.save_file()
	_friend.memory.load_file()
	_main.call("start_endless")
	await _until(func() -> bool: return _friend.is_here(), 400)
	check_eq(await _names_in(200), 0, "nor in another game")
	await _teardown()


func test_who_begins_with_the_endless_mode_learns_its_name_once() -> void:
	await _setup()
	for i: int in 2:
		_main.call("start_endless")
		_friend.set("_say_in", 0.0)
		check_eq(await _names_in(400), 1 - i, "run %d" % (i + 1))
		check_eq(_friend.memory.runs, i + 1)
	await _teardown()


func test_who_has_met_it_in_the_dock_knows_its_name() -> void:
	await _setup()
	await _go_to(&"meet")
	check_eq(await _names_in(330), 1, "there")
	await _go_to(_first(&"tow", 2))
	_hud.barks.clear()
	_friend.set("_say_in", 0.0)
	check_eq(await _names_in(200), 0, "and it is told once")
	await _teardown()


## Whoever learns without that crate finds it all the same.
func test_the_crate_is_not_needed() -> void:
	await _setup()
	await _go_to(&"training")
	(_stage.get("_crate") as Debris).queue_free()
	await _ticks(200)
	check(_friend.global_position.distance_to(Dock.BEHIND_BED) < 0.8, "%s" % _friend.global_position)
	await _teardown()


## Nothing waits for it and nothing is missed.
func test_without_nexo_the_story_is_whole() -> void:
	await _setup()
	Settings.data.companion = false
	await _go_to(&"training")
	check(_stage.get("_crate") == null and not _friend.is_here(), "no crate for nobody")
	await _go_to(&"meet")
	check_eq(_step(), &"contact", "its scene is not there")
	for step: Dictionary in _campaign.model.story.steps:
		if not step.has("nexo") or step["id"] == &"meet" or step.get("ending", &"close") != &"close":
			continue
		await _go_to(step["id"])
		check_eq(_step(), step["id"])
		await _ticks(20)
		check(not _friend.is_here(), step["id"])
	await _teardown()


## ECO speaks of it only if it is there, each thing where it belongs; without it, everything else is the same.
func test_eco_speaks_of_it_only_if_it_is_there() -> void:
	await _setup()
	var said: Array[String] = []
	_campaign.hud.barks.line_shown.connect(func(_who: StringName, text: String) -> void: said.append(text))
	for is_on: bool in [true, false] as Array[bool]:
		Settings.data.companion = is_on
		for about: Array in [[&"close", &"close_shift", 3, "¿Se queda conmigo, el pequeño?"], [&"release", &"release_run", 3, "Llévate al pequeño."]] as Array[Array]:
			_ending = about[0]
			await _go_to(about[1])
			said.clear()
			var marks: Marks = _campaign.marks
			_campaign.hud.barks.clear()
			marks.set("_index", about[2])
			marks.call("_start_mark")
			marks.call("_say", &"stay")
			await _until(func() -> bool: return not _campaign.hud.barks.is_busy(), 2400)
			check_eq(said.filter(func(text: String) -> bool: return text.begins_with(about[3])).size(), int(is_on), "%s, %s: %s" % [about[1], is_on, said])
			check_eq(said.size(), 3 if is_on else 2, "and the rest is said")
	for about: Array in _lines_for_it():
		check(about[1] in ["", "close" if about[0] == "close_shift" else "release"], "%s: in its ending" % about[0])
	check_eq(_lines_for_it().map(func(about: Array) -> String: return about[0]), ["meet", "close_shift", "release_run"])
	await _teardown()


## Turned off in the pause, in the middle of a step that had something for it.
func test_what_is_left_for_it_is_not_told_once_it_is_off() -> void:
	await _setup()
	var said: Array[String] = []
	var hear: Callable = func(_who: StringName, text: String) -> void: said.append(text)
	_campaign.box.line_shown.connect(hear)
	_hud.barks.line_shown.connect(hear)
	await _go_to(&"meet")
	await _ticks(30)
	_turn_off_in_the_pause()
	check_eq(_step(), &"meet", "nothing happens under the menu")
	_session.set_paused(false)
	await _ticks(5)
	check_eq([_step(), said.filter(_is_about_it)], [&"contact", []], "the first shot was for it too")
	Settings.data.companion = true
	var shots: Array = _campaign.model.story.steps.filter(func(step: Dictionary) -> bool: return step["id"] == &"meet")[0]["shots"]
	shots.append({"id": &"dock_meet", "seconds": 1.0})
	await _go_to(&"meet")
	await _until(func() -> bool: return _campaign.cutscene.get("_index") == 1, 600)
	check_eq(said.filter(_is_about_it).size(), 1, "she speaks of it")
	_turn_off_in_the_pause()
	_session.set_paused(false)
	await _ticks(5)
	check_eq([_step(), _campaign.cutscene.get("_index"), _campaign.box.has_text()], [&"meet", 2, false], "what is for everybody is left")
	await _until(func() -> bool: return _step() == &"contact", 120)
	for lines: int in [1, 3] as Array[int]:
		Settings.data.companion = true
		await _go_to(&"close_shift")
		_hud.barks.clear()
		said.clear()
		_campaign.marks.set("_index", 3)
		_campaign.marks.call("_start_mark")
		_campaign.marks.call("_say", &"stay")
		await _until(func() -> bool: return said.size() == lines, 2400)
		check_eq(said.filter(_is_about_it).size(), int(lines == 3))
		_turn_off_in_the_pause()
		_session.set_paused(false)
		await _ticks(5)
		check(lines == 1 or not _is_about_it(_hud.barks.get("_line")) or not _hud.barks.is_busy(), "she leaves it there")
		await _until(func() -> bool: return not _hud.barks.is_busy(), 2400)
		check_eq(said.filter(_is_about_it).size(), int(lines == 3), "%s" % [said])
		check_eq(said.size(), lines if lines == 3 else 2, "and the rest is said")
	shots.pop_back()
	await _teardown()


## It can be taken from any of its moments, as if the game had been closed there.
func test_each_of_its_moments_begins_on_its_own() -> void:
	await _setup()
	for ending: StringName in [&"close", &"release"] as Array[StringName]:
		_ending = ending
		for step: Dictionary in _campaign.model.story.steps:
			if step.get("nexo", CompanionRules.AWAY) == CompanionRules.AWAY or step.get("ending", ending) != ending \
					or (ending == &"release" and not step.has("ending")):
				continue
			await _go_to(step["id"])
			check_eq(_step(), step["id"])
			await _ticks(10)
			if step.has("shots") or step.has("shot"):
				check_eq(_friend.is_here(), _is_in_shot(), "%s/%s" % [step["id"], _shot()])
			else:
				check(_friend.is_here(), step["id"])
			if _friend.is_here():
				check(_friend.global_position.is_finite() and _friend.global_position.y > 0.1, "%s: %s" % [step["id"], _friend.global_position])
	await _teardown()


func test_it_stays_by_the_last_light() -> void:
	await _setup()
	await _go_to(&"farewell")
	await _ticks(20)
	var at: Vector3 = _friend.global_position
	check(_friend.is_here() and at.distance_to((_session.arena as Level).point(&"last_light")) < 1.2, "%s" % at)
	_campaign.choice_menu.chosen.emit(&"stay")
	check_eq(_step(), &"farewell_after")
	check(_friend.is_here(), "the picture is the same")
	await _ticks(5)
	check(_friend.global_position.distance_to(at) < 0.3 and _friend.mood == &"curious", "it goes on")
	await _ticks(int((Dock.LIGHT_CHANGES.back() + 0.3) * 60.0))
	if _step() == &"farewell_after":
		check_eq(_friend.mood, &"sleepy", "its light goes down too")
	await _go_to(&"dock_guard", {&"farewell": &"go"})
	check(_friend.part != null and _friend.manner == CompanionRules.PRESENT, "it comes from there")
	await _ticks(420)
	check(_friend.part == null and _friend.global_position.distance_to(_player.vortex_center()) < 4.0, "and it is with them")
	await _teardown()


func test_it_stops_them_at_the_line_and_goes_after_them() -> void:
	await _setup()
	await _go_to(&"hangar_line")
	var line: Vector3 = (_session.arena as Level).point(&"line")
	await _ticks(120)
	check(_friend.global_position.distance_to(line) < 3.4 and _friend.mood == &"alert", "%s" % _friend.global_position)
	_player.teleport(line + Vector3.FORWARD * 3.0)
	await _ticks(60)
	check(_friend.mood == &"scared" and _friend.global_position.z > line.z - 1.6, "it doubts")
	await _ticks(180)
	check(_friend.global_position.distance_to(_player.vortex_center()) < 2.5, "it has crossed")
	check(_friend.mind.closeness() < 0.5, "%s" % _friend.mind.closeness())
	await _go_to(&"hangar_back")
	check(_friend.part == null and _friend.mind.closeness() >= 0.5, "now it trusts them")
	_main.call("go_to_menu")
	check_eq(_friend.mind.trust, 0.0, "only there")
	await _teardown()


func test_it_sleeps_in_the_house_and_wakes_up() -> void:
	await _setup()
	await _go_to(&"house_41")
	await _until(func() -> bool: return _campaign.cutscene.get("_index") == CompanionStage.SILENT_SHOT, 2400)
	await _ticks(2)
	check(_friend.is_here() and not _friend.part.is_hidden, "seen at last")
	await _ticks(160)
	check(_friend.mood == &"sleepy" and _friend.global_position.distance_to(CompanionStage.PILLOW) < 0.3, "%s" % _friend.global_position)
	await _go_to(&"plaza_out")
	check(_friend.global_position.distance_to(CompanionStage.PILLOW) < 0.3, "still there")
	await _ticks(500)
	check(_friend.part == null and _friend.global_position.distance_to(_player.vortex_center()) < 4.0, "with them")
	await _teardown()


func test_it_crosses_the_sky_on_its_own() -> void:
	await _setup()
	await _go_to(&"leap_out")
	await _ticks(400)
	check(_friend.is_here() and _friend.global_position.distance_to(CompanionStage.IN_LOCK) < 0.4, "it does not dare")
	await _go_to(&"roof_1")
	check(not _friend.is_here(), "they are alone")
	await _go_to(&"leap_home")
	var meeting: Vector3 = (_session.arena as Level).point(&"land_3")
	check(_friend.is_here() and _friend.global_position.distance_to(meeting) < 2.6, "%s" % _friend.global_position)
	_campaign.errands[&"leap"].set_physics_process(false)
	await _ticks(int(CompanionStage.CROSSING_SECONDS * 60.0) + 40)
	check(_friend.global_position.distance_to(_player.vortex_center()) < 3.5 and _friend.mood == &"happy", "together")
	await _teardown()


func test_it_stays_with_eco_until_the_last_light() -> void:
	await _setup()
	await _go_to(&"close_shift")
	_campaign.marks.mark_started.emit(&"close_shift", CompanionStage.GLOVE_MARK)
	_campaign.marks.set_physics_process(false)
	await _ticks(300)
	check(_friend.global_position.distance_to(CompanionStage.WITH_ECO) < 0.5, "%s" % _friend.global_position)
	await _go_to(&"close_walk")
	await _ticks(60)
	check(_friend.part != null and _friend.part.is_hidden, "they go alone")
	check(not _friend.body.visible, "it is not seen")
	await _ticks(int(CompanionStage.COMES_SECONDS * 60.0) + 240)
	check(not _friend.part.is_hidden and _friend.global_position.distance_to(_player.vortex_center()) < 3.0, "it has come: %s" % _friend.global_position)
	await _go_to(&"close_walk")
	_main.call("start_endless")
	await _until(func() -> bool: return _friend.is_here(), 400)
	check(_friend.part == null and _friend.body.visible, "and in the other mode it is as always")
	await _teardown()


func test_it_says_goodbye_to_the_ones_who_stay() -> void:
	await _setup()
	_ending = &"release"
	await _go_to(&"release_run")
	_campaign.marks.set_physics_process(false)
	_campaign.marks.mark_started.emit(&"release_run", CompanionStage.STAYING_MARK)
	await _ticks(300)
	check(_friend.global_position.distance_to(CompanionStage.STAYING) < 3.0, "%s" % _friend.global_position)
	_campaign.marks.mark_started.emit(&"release_run", CompanionStage.STAYING_MARK + 1)
	await _ticks(700)
	check(_friend.part == null and _friend.global_position.distance_to(_player.vortex_center()) < 4.0, "it does not stay: %s" % _friend.global_position)
	await _teardown()


func test_it_shows_the_goal_to_who_wanders() -> void:
	await _setup()
	await _go_to(_first(&"tow", 2))
	check(_hud.goal.is_finite(), "there is somewhere to go")
	_hear()
	await _ticks(int(_friend.rules.of(&"show")["astray"] * 60.0) - 120)
	check(not _told.has("showed goal"), "not at once")
	await _ticks(240)
	check(_told.has("showed goal"), "%s" % [_told])
	check(_friend.global_position.distance_to(_player.vortex_center()) < 5.0, "from their side")
	await _teardown()


## They stand on what flies: it goes as fast as they do, and neither their start nor their stop is a jolt for it.
func test_it_keeps_up_with_the_ride() -> void:
	await _setup()
	await _go_to(&"tow_engine_2")
	_main.set_physics_process(false)
	var ride: Ride = _campaign.errands[&"ride"]
	_player.teleport(ride.load_place() * Vector3(1, 0, 1))
	await _until(func() -> bool: return _player.is_carried, 400)
	var farthest: float = 0.0
	var fastest: float = 0.0
	var sharpest: float = 0.0
	var hidden: int = 0
	var flown: int = 0
	var since: int = 0
	var at: Vector3 = _friend.global_position
	var velocity: Vector3 = Vector3.ZERO
	var theirs: Vector3 = _player.global_position
	for i: int in 1500:
		if ride.is_riding():
			var way: Vector3 = (_hud.goal - _player.global_position) * Vector3(1, 0, 1)
			_player.look_yaw = lerp_angle(_player.look_yaw, atan2(-way.x, -way.z), 0.1)
			_player.intent.move = Vector2(0, 1 if _player.wish().dot(way) >= 0.0 else -1)
		else:
			_player.intent.move = Vector2.ZERO
		await _ticks(1)
		var now: Vector3 = (_friend.global_position - at) * 60.0
		at = _friend.global_position
		flown += int(ride.is_riding())
		# On the way it may brush against something that they go over.
		if i > 1 and (flown < 30 or not ride.is_riding()):
			sharpest = maxf(sharpest, (now - velocity).length())
		velocity = now
		fastest = maxf(fastest, (_player.global_position - theirs).length() * 60.0)
		theirs = _player.global_position
		if ride.is_riding():
			farthest = maxf(farthest, at.distance_to(_player.vortex_center()))
			hidden += int(not _friend.call("_is_in_view", at))
		since = 0 if _player.is_carried else since + 1
		if since > 60:
			break
	check(since > 60 and fastest > 9.0, "they flew, at %.1f m/s" % fastest)
	check(farthest < 3.0, "%.1f m away" % farthest)
	check(hidden < 15, "out of the picture for %d ticks" % hidden)
	check(sharpest < 2.6, "%.2f m/s in a tick" % sharpest)
	check(at.distance_to(_player.vortex_center()) < 3.0, "and it is there")
	await _teardown()


func test_it_does_not_talk_over_the_voices() -> void:
	await _setup()
	await _go_to(_first(&"combat", 2))
	_hud.barks.say(&"eco", "hud.wave")
	_friend.set("_say_in", 0.0)
	_friend.call("_say", "companion.way")
	check(not (_friend.get("_text") as Label3D).visible, "somebody is talking")
	_hud.barks.clear()
	_friend.call("_say", "companion.way")
	check((_friend.get("_text") as Label3D).visible, "now")
	_hud.barks.say(&"eco", "hud.wave")
	await _ticks(3)
	check(not (_friend.get("_text") as Label3D).visible, "and it is quiet as soon as they begin")
	await _teardown()


func test_after_a_lost_fight_it_is_there_again_and_remembers() -> void:
	await _setup()
	await _go_to(_first(&"combat", 2))
	var place: StringName = _friend.place
	_session.hurt_cause = GameSession.HurtCause.OVERLOAD
	_session.is_over = true
	_session.game_over.emit(0, 0)
	check(not _friend.is_here(), "it goes")
	_main.call("retry")
	await _ticks(30)
	check(_friend.is_here() and _friend.place == place, "it is there again")
	check_eq(_friend.memory.count(&"down", &"overload"), 1)
	_main.call("start_endless")
	await _until(func() -> bool: return _friend.is_here(), 400)
	check(_friend.manner == CompanionRules.PRESENT and _friend.may_fetch, "and in the other mode")
	check_eq(_friend.memory.count(&"down", &"overload"), 1, "with the same memory")
	await _teardown()


## To try again is not another day.
func test_a_retry_is_the_same_game() -> void:
	await _setup()
	await _go_to(_first(&"combat", 2))
	var bond: float = _friend.memory.bond
	check_eq(_friend.memory.runs, 1)
	_friend.greeted.connect(func() -> void: _told.append("greeted"))
	for i: int in 3:
		_session.is_over = true
		_session.game_over.emit(0, 0)
		_main.call("retry")
		await _ticks(40)
		check(_friend.is_here(), "it is there")
	check_eq([_friend.memory.runs, _told], [1, [] as Array[String]])
	check(_friend.memory.bond < bond + _friend.rules.of(&"bond")["run"], "%.4f, and it was %.4f" % [_friend.memory.bond, bond])
	check((_friend.get("_text") as Label3D).text != "companion.hello", "it has nobody to greet")
	await _go_to(_first(&"combat", 2))
	check_eq([_friend.memory.runs, _told], [2, ["greeted"] as Array[String]], "but coming back is")
	await _teardown()


## How many times its name comes up in so many ticks.
func _names_in(ticks: int) -> int:
	var text: Label3D = _friend.get("_text")
	var times: int = 0
	var was_seen: bool = false
	for i: int in ticks:
		await _ticks(1)
		var is_seen: bool = text.visible and text.text == "companion.name"
		times += int(is_seen and not was_seen)
		was_seen = is_seen
	return times


func _is_about_it(text: String) -> bool:
	return text.begins_with("Ese cacharro") or text.begins_with("¿Se queda conmigo, el pequeño?")


func _turn_off_in_the_pause() -> void:
	_session.set_paused(true)
	Settings.data.companion = false
	Settings.apply()


## The step and the ending of each one.
func _lines_for_it() -> Array:
	var found: Array = []
	for step: Dictionary in _campaign.model.story.steps:
		var items: Array = (step.get("shots", []) as Array).duplicate()
		for mark: Dictionary in step.get("marks", []) as Array:
			items.append_array(mark["barks"])
		for item: Dictionary in items:
			if item.get("nexo", false) and item.has("text"):
				found.append([String(step["id"]), String(step.get("ending", ""))])
	return found


func _hear() -> void:
	_told.clear()
	_friend.showed.connect(func(what: StringName) -> void: _told.append("showed %s" % what))
	_friend.warned.connect(func(_at: Vector3, _kind: StringName) -> void: _told.append("warned"))
	_friend.fetched.connect(func() -> void: _told.append("fetched"))
	_friend.investigated.connect(func() -> void: _told.append("investigated"))


func _first(type: StringName, chapter: int) -> StringName:
	return _campaign.model.story.steps.filter(func(step: Dictionary) -> bool:
		return step["type"] == type and step["chapter"] == chapter)[0]["id"]


func _forget_nexo() -> void:
	for step: Dictionary in _campaign.model.story.steps:
		step.erase("nexo")


func _step() -> StringName:
	return _campaign.model.current()["id"]


func _shot() -> StringName:
	return _campaign.cutscene.shot_id(_campaign.cutscene.get("_index"))


func _is_in_shot() -> bool:
	return (_stage.call("_scene_of", "%s/%s" % [_step(), _shot()]) as Callable).is_valid()


## As if it had been saved there. answers: the ones that are not the first one.
func _go_to(id: StringName, answers: Dictionary[StringName, StringName] = {}) -> void:
	var model: CampaignModel = CampaignModel.new(_campaign.model.story)
	while model.current()["id"] != id:
		var step: Dictionary = model.current()
		if step["type"] == &"choice":
			model.choose(_ending)
		elif step["type"] in CampaignModel.QUESTION_TYPES:
			model.answer(answers.get(step["id"], model.questions()[step["id"]][0]))
		else:
			model.advance()
	_campaign.data.record(model, UpgradeModel.new())
	_main.call("continue_campaign")
	while _campaign.title.is_blocking():
		_campaign.title.skip()
		await tree.process_frame
	if _step() != id:
		# Not everything is a checkpoint.
		_campaign.model = model
		_campaign.call("_begin", false)
	await _until(_session.is_settled, 300)
	await _ticks(2)


func _setup() -> void:
	_told.clear()
	TestLevel.enter()
	_settings = Settings.data
	Settings.data = SettingsData.new()
	Settings.data.hands_asked = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for one: String in ["campaign", "station", "companion"] as Array[String]:
		_main.set("%s_path" % one, PATH % [OS.get_process_id(), one])
	_campaign = _main.get("campaign")
	_stage = _campaign.companion_stage
	_ending = &"close"
	_friend = _main.get("companion")
	_session = _main.get_node("World/GameSession")
	_session.record_path = PATH % [OS.get_process_id(), "record"]
	_player = _main.get_node("World/Player")
	_hud = _main.get_node("UI/Hud")
	tree.root.add_child(_main)
	await _until(func() -> bool: return _main.get("is_loaded"), 300)


func _teardown() -> void:
	tree.paused = false
	_campaign.leave()
	await tree.process_frame
	_main.free()
	Engine.time_scale = 1.0
	for level: String in ["reactor", "dock", "cargo_deck", "outside"] as Array[String]:
		for path: String in Level._paths(level):
			if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				Level._take(path)
	TestLevel.leave()
	Settings.data = _settings
	Settings.apply()
	Settings.set_process(false)
	for one: String in ["campaign", "station", "companion", "record"] as Array[String]:
		if FileAccess.file_exists(PATH % [OS.get_process_id(), one]):
			DirAccess.remove_absolute(PATH % [OS.get_process_id(), one])


func _until(condition: Callable, most: int) -> void:
	for i: int in most:
		if condition.call():
			return
		await tree.physics_frame
	check(false, "it never happened")


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
