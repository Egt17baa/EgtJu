extends TestCase
## The story in its new places: what the director brings to each step, where a game that comes back
## goes on, and what a fight, a shot and an ending have of their own there.

const TICK: float = 1.0 / 60.0

var _settings_data: SettingsData
var _settings_path: String
var _path: String = "user://test_long_story_%d.cfg" % OS.get_process_id()
var _main: Node
var _campaign: CampaignDirector
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _hud: Hud
var _answers: Dictionary[StringName, StringName] = {}


func _setup() -> void:
	TestLevel.enter()
	_answers = {&"farewell": &"stay", &"seat": &"together", &"suspicion": &"tell", &"truce": &"listen", &"name": &"same"}
	_settings_data = Settings.data
	_settings_path = Settings.path
	Settings.path = "user://test_long_story_settings_%d.cfg" % OS.get_process_id()
	Settings.data = SettingsData.new()
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	await _start()


func _start() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", _path)
	_campaign = _main.get("campaign")
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_hud = _main.get_node("UI/Hud")
	_session.record_path = "user://test_long_story_record_%d.cfg" % OS.get_process_id()
	tree.root.add_child(_main)
	await _until(func() -> bool: return _main.get("is_loaded"), 60)


func _teardown() -> void:
	tree.paused = false
	Engine.time_scale = 1.0
	if _campaign.is_active():
		# The weight of a place is of the whole physics, which the next test shares.
		_campaign.leave()
	await tree.process_frame
	_main.free()
	# What was being loaded for the next step would stay in the memory. As in test_campaign.gd.
	for level: String in ["reactor", "dock", "cargo_deck", "outside"] as Array[String]:
		for path: String in Level._paths(level):
			if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				Level._take(path)
	TestLevel.leave()
	Settings.data = _settings_data
	Settings.apply()
	Settings.set_process(false)
	for path: String in [Settings.path, _path, "user://test_long_story_record_%d.cfg" % OS.get_process_id()] as Array[String]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	Settings.path = _settings_path


## As if the game had been closed there: from the menu, with "Continuar".
func _continue_at(id: StringName, ending: StringName = &"close") -> void:
	var model: CampaignModel = CampaignModel.new()
	var taken: UpgradeModel = UpgradeModel.new()
	while model.current()["id"] != id:
		var step: Dictionary = model.current()
		if step["type"] == &"choice":
			model.choose(ending)
		elif step["type"] in CampaignModel.QUESTION_TYPES:
			model.answer(_answers[step["id"]])
		else:
			model.advance()
	# The same checkpoint is not saved twice: from another one, with these answers.
	_campaign.data.record(CampaignModel.new(), taken)
	_campaign.data.record(model, taken)
	_main.call("go_to_menu")
	(_main.get("menu") as MainMenu).continue_pressed.emit()
	for i: int in 200:
		if not _campaign.title.is_blocking():
			break
		_campaign.title.skip()
		await tree.process_frame
	await _ticks(2)
	check_eq(_step(), id, "it goes on there")


func _step() -> StringName:
	return _campaign.model.current().get("id", &"")


func _place() -> TestLevel:
	return _session.arena as TestLevel


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame


func _until(is_over: Callable, most: int) -> void:
	for i: int in most:
		if is_over.call():
			return
		await tree.physics_frame


func _place_of(place: Variant) -> Vector3:
	return Vector3(place[0], 0.0, place[1]) if place is Array else (_session.arena as Level).point(place)


func _far(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# ---- Where a game goes on

## Not in what they have just left there, nor pushed out of it.
func test_whoever_comes_back_is_beside_what_they_towed() -> void:
	await _setup()
	for id: StringName in [&"tow_engine_1", &"hangar_1", &"tow_engine_2", &"hangar_2"] as Array[StringName]:
		await _continue_at(id)
		check_eq(_inside(), [] as Array[String], "%s: in nothing" % id)
		var towed: Node3D = (_session.arena as Level).tow_load(_campaign.model.before().filter(func(past: Dictionary) -> bool: return past["type"] in [&"tow", &"hover", &"ride"])[0]["load"])
		check(_far(_player.global_position, towed.global_position) > 4.0, "%s: beside it, at %.1f m" % [id, _far(_player.global_position, towed.global_position)])
		var from: Vector3 = _player.global_position
		_session.is_harmless = true
		await _ticks(30)
		check(_far(_player.global_position, from) < 0.1, "%s: nor pushed: %.2f" % [id, _far(_player.global_position, from)])
	await _teardown()


func test_each_step_goes_on_where_the_one_before_ended() -> void:
	await _setup()
	var stands: Dictionary[StringName, StringName] = {&"tow_container": &"gate_02", &"tow_engine_1": &"container_to",
		&"tow_engine_2": &"engine_half", &"hangar_2": &"engine_to", &"hangar_back": &"line_home", &"plaza_house": &"nela_door",
		&"leap_back_1": &"field_start", &"roof_2": &"land_1", &"leap_back_2": &"land_1", &"roof_3": &"land_2", &"leap_home": &"land_2"}
	for id: StringName in stands:
		await _continue_at(id)
		var at: Vector3 = _place().point(stands[id])
		# Beside what they left there, and not in it.
		var was_towing: bool = stands[id] in [&"container_to", &"engine_half", &"engine_to"]
		check(_far(_player.global_position, at) < (6.5 if was_towing else 3.5), "%s: at %s, and not at %s" % [id, _player.global_position, at])
		check(_place().is_story, "%s: the place knows that it is a story" % id)
		check(_campaign.has_control(), "%s: they have the control" % id)
	await _teardown()


func test_the_place_is_as_the_steps_before_left_it() -> void:
	await _setup()
	await _continue_at(&"tow_engine_2")
	check_eq(_place().restored.has(&"container_placed") and _place().restored.has(&"engine_half"), true, "what was towed stays there")
	check(not _place().restored.has(&"engine_on"), "and what comes later has not happened")
	await _continue_at(&"plaza_house")
	check(_place().restored.has(&"uncover"), "uncovered")
	check(not _campaign.is_muffled(), "so ECO is heard well")
	await _continue_at(&"plaza_uncover")
	check(_campaign.is_muffled(), "and not before")
	check_eq((_main.get_node("World/Audio") as AudioDirector).speech.muffled,
			[&"eco"] as Array[StringName])
	_session.begin_act(&"uncover")
	check(not _campaign.is_muffled(), "until somebody does it")
	await _teardown()


func test_retrying_puts_everything_back() -> void:
	await _setup()
	await _continue_at(&"tow_engine_1")
	var engine: Node3D = _place().tow_load(&"engine")
	var from: Vector3 = engine.global_position
	_player.teleport(from + Vector3(0, 0, 2.9))
	await _ticks(5)
	_player.teleport(_place().point(&"empty_pad"))
	await _ticks(120)
	check(_far(engine.global_position, from) > 0.5, "it was on its way")
	_main.call("retry")
	await _ticks(3)
	check_eq(_step(), &"tow_engine_1")
	check(_far(engine.global_position, from) < 0.1, "from where it was")
	check(_vortex.can_take, "with the glove free")
	_main.call("go_to_menu")
	await _ticks(3)
	check(_campaign.errand() == null, "nothing is left of it in the menu")
	check(_place() == null or not _place().is_story, "nor in the place")
	check_eq(_player.speed_limit, INF)
	await _teardown()


## In the rock they weigh less and walk slowly, and nowhere else.
func test_each_place_has_its_weight() -> void:
	await _setup()
	await _continue_at(&"roof_chairs")
	check_eq(_player.ground_limit, 8.0)
	check_near(_player.get_gravity().y, -9.8 * 0.35, 0.1, "little weight")
	check(Enemy.fall < 0.6, "also for the enemies")
	_main.call("go_to_menu")
	_session.go_to(&"cargo_deck")
	await _continue_at(&"cargo_1")
	check_eq(_player.ground_limit, INF)
	check_near(_player.get_gravity().y, -9.8, 0.1)
	check_eq(Enemy.fall, 1.0)
	await _teardown()


# ---- The line

func test_the_line_is_there_in_the_rest_of_the_steps() -> void:
	await _setup()
	for id: StringName in [&"hangar_search", &"hangar_1", &"hangar_back"] as Array[StringName]:
		await _continue_at(id)
		_player.teleport(_place().point(&"line") + Vector3(0, 0, -4))
		await _ticks(3)
		check(_player.tide.z > 1.0, "%s: it pushes back: %s" % [id, _player.tide])
	await _continue_at(&"hangar_line")
	_player.teleport(_place().point(&"line") + Vector3(0, 0, -4))
	await _ticks(3)
	check_eq(_player.tide, Vector3.ZERO, "but in its own step, which pulls more")
	await _teardown()


func test_nobody_fights_beyond_the_line() -> void:
	await _setup()
	await _continue_at(&"hangar_2")
	var line: float = _place().point(&"line").z
	var seen: Dictionary[int, bool] = {}
	for i: int in 60 * 40:
		await tree.physics_frame
		_session.health.current = 100.0
		for enemy: Enemy in _session.enemies.duplicate() as Array[Enemy]:
			if enemy is Walker:
				check(enemy.global_position.z > line - 1.0, "at %s" % enemy.global_position)
			if not seen.has(enemy.get_instance_id()):
				seen[enemy.get_instance_id()] = true
			elif i % 240 == 0:
				enemy.hit(1000.0, Vector3.ZERO)
		if _step() != &"hangar_2":
			break
	check(seen.size() >= 5, "they came: %d" % seen.size())
	await _teardown()


# ---- A fight in a part of the place

func test_the_first_ones_are_already_standing_there() -> void:
	await _setup()
	await _continue_at(&"roof_1")
	await _ticks(6)
	var posts: Array = _campaign.model.current()["from"]
	check_eq(posts.size(), 3)
	check_eq(_session.enemies.size(), 3, "those and no others")
	for i: int in mini(posts.size(), _session.enemies.size()):
		var enemy: Enemy = _session.enemies[i]
		check(_far(enemy.global_position, _place().point(posts[i])) < 1.5, "%s at %s" % [posts[i], enemy.global_position])
		check(enemy.global_position.y < Walker.CENTER + 0.4, "on its feet: %.1f" % enemy.global_position.y)
	check(_place().acts.has(&"guards_fight"), "and the ones that were only to be seen are gone")
	check(not _place().acts.has(&"out_falls"), "not yet")
	for i: int in 60 * 30:
		await tree.physics_frame
		_session.health.current = 100.0
		if _place().acts.has(&"out_falls") or _step() != &"roof_1":
			break
		if i % 60 == 0:
			for enemy: Enemy in _session.enemies.duplicate() as Array[Enemy]:
				enemy.hit(1000.0, Vector3.ZERO)
	check(_place().acts.has(&"out_falls"), "with the second wave")
	await _teardown()


func test_nobody_leaves_the_part_where_they_fight() -> void:
	await _setup()
	for id: StringName in [&"roof_1", &"roof_2", &"roof_3"] as Array[StringName]:
		await _continue_at(id)
		await _ticks(6)
		var area: StringName = _campaign.model.current()["area"]
		var outline: PackedVector2Array = _place().area(area)
		check(Geometry2D.is_point_in_polygon(Vector2(_player.global_position.x, _player.global_position.z), outline), "%s: they are in it" % id)
		check(_place().get("_gathered") != null, "%s: closed" % area)
		_player.set_physics_process(true)
		_main.set_physics_process(false)
		_player.intent = PlayerIntent.new()
		_player.intent.move = Vector2.UP
		for turn: int in 8:
			_player.look_yaw = turn * TAU / 8.0
			for i: int in 150:
				await tree.physics_frame
				_session.health.current = 100.0
			check(Geometry2D.is_point_in_polygon(Vector2(_player.global_position.x, _player.global_position.z), outline), "%s: nor out of it, at %s" % [id, _player.global_position])
			for enemy: Enemy in _session.enemies:
				if enemy is Walker:
					check(Geometry2D.is_point_in_polygon(Vector2(enemy.global_position.x, enemy.global_position.z), outline), "%s: a walker at %s" % [id, enemy.global_position])
		_main.set_physics_process(true)
		check(not Debris.active.is_empty(), "with something to launch")
		for i: int in 60 * 60:
			await tree.physics_frame
			_session.health.current = 100.0
			if _step() != id:
				break
			if i % 30 == 0:
				for enemy: Enemy in _session.enemies.duplicate() as Array[Enemy]:
					enemy.hit(1000.0, Vector3.ZERO)
		check(_step() != id, "%s: it ends" % id)
		check(_place().get("_gathered") == null, "%s: and then it is open" % area)
		check(not _session.is_supplied, "nor does the place give more")
	await _teardown()


## All of it can be walked, up to its edge, and what falls falls there.
func test_a_part_of_a_place_is_whole() -> void:
	await _setup()
	for id: StringName in [&"roof_1", &"roof_2", &"roof_3"] as Array[StringName]:
		await _continue_at(id)
		await _ticks(4)
		var outline: PackedVector2Array = _place().area(_campaign.model.current()["area"])
		var middle: Vector2 = Vector2.ZERO
		for corner: Vector2 in outline:
			middle += corner / outline.size()
		for i: int in outline.size():
			var edge: Vector2 = (outline[i] + outline[(i + 1) % outline.size()]) / 2.0
			var inner: Vector2 = edge.move_toward(middle, 1.5)
			var outer: Vector2 = edge.move_toward(middle, -3.0)
			var line: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(inner.x, 1.0, inner.y), Vector3(outer.x, 1.0, outer.y), Level.LAYER_BARRIER)
			line.hit_from_inside = true
			var hit: Dictionary = _place().get_world_3d().direct_space_state.intersect_ray(line)
			check(not hit.is_empty(), "%s: closed at %s" % [id, edge])
			if not hit.is_empty():
				check_near((hit["position"] as Vector3).distance_to(Vector3(inner.x, 1.0, inner.y)), 1.5, 0.3, "%s: the wall is at its edge, %s" % [id, edge])
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 3
		for i: int in 200:
			var at: Vector3 = _place().random_point(rng, 1.0)
			check(Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), outline), "%s: %s is in it" % [id, at])
	await _teardown()


## By name, or by its two numbers where the place has no names. The ones that only watched are the
## ones that fight, in the same spots.
func test_a_row_waits_where_it_was_seen() -> void:
	await _setup()
	for id: StringName in [&"plaza_row", &"door_guard"] as Array[StringName]:
		await _continue_at(id)
		await _ticks(6)
		var posts: Array = _campaign.model.current()["from"]
		check_eq(_session.enemies.size(), posts.size(), "%s: those and no others" % id)
		for i: int in mini(posts.size(), _session.enemies.size()):
			var at: Vector3 = _session.enemies[i].global_position
			check(id != &"plaza_row" or _far(_player.global_position, at) < 18.5, "%s: %.0f m away" % [id, _far(_player.global_position, at)])
			check(_far(at, Vector3(posts[i][0], 0.0, posts[i][1])) < 1.5, "%s: %s at %s" % [id, posts[i], at])
			check(at.y < Walker.CENTER + 0.4, "%s: on its feet" % id)
		var walked: Array = _campaign.model.before()[0].get("marks", [{}])
		if _campaign.model.current().has("stand"):
			check(_far(_player.global_position, _place_of(_campaign.model.current()["stand"])) < 1.0, "%s: where it says" % id)
		elif walked.back().has("place"):
			check(_far(_player.global_position, _place_of(walked.back()["place"])) < 1.0, "%s: whoever loses comes back in front of them, at %s" % [id, _player.global_position])
		# They keep to it while they see who comes, and whoever stays away is found.
		_session.is_harmless = true
		await _ticks(180)
		check(_session.enemies.any(func(one: Enemy) -> bool: return _far(one.global_position, Vector3(posts[0][0], 0.0, posts[0][1])) < 14.0), "%s: there they are" % id)
	await _continue_at(&"door_walk")
	var watched: Array = (_campaign.model.current()["watchers"] as Array).map(func(one: Dictionary) -> Array: return one["place"])
	check_eq(_campaign.model.next()["from"], watched, "the same row")
	await _teardown()


## Close enough to see them, and with room to get ready.
func test_whoever_waits_is_in_view() -> void:
	var count: int = 0
	for step: Dictionary in DialogueScript.load_default().steps:
		if step["type"] != &"combat" or not step.has("stand"):
			continue
		count += 1
		var stand: Vector3 = _place_of(step["stand"])
		for post: Array in step["from"] as Array:
			var away: float = _far(stand, _place_of(post))
			check(away >= 14.0 and away <= 18.0, "%s: %.1f m from %s" % [step["id"], away, post])
	check(count > 0, "some")


# ---- What is skipped

## Whatever a scene changes is changed, also if it is skipped in its first shot: as a retry finds it.
func test_a_skipped_scene_leaves_what_it_changes() -> void:
	await _setup()
	var count: int = 0
	for turn: int in 2:
		if turn == 1:
			_answers = {&"farewell": &"go", &"seat": &"alone", &"suspicion": &"hide", &"truce": &"fire", &"name": &"other"}
		var ending: StringName = &"close" if turn == 0 else &"release"
		var story: DialogueScript = _campaign.model.story
		for step: Dictionary in story.steps:
			if step["type"] != &"cutscene" or step.get("ending", ending) != ending:
				continue
			await _reach(step["id"], ending)
			# As if all before it had been played. What its first shot does is already done.
			var acts: Array[StringName] = _campaign.model.acts_before()
			var first: Dictionary = _campaign.model.shown(step["shots"])[0]
			if first.get("act", &"point") != &"point":
				check(first["act"] in _campaign.get("_acts"), "%s: %s" % [step["id"], first["act"]])
				acts.append(first["act"])
			_campaign.set("_acts", acts)
			var chapter: int = _campaign.model.chapter
			_campaign.box.skip()
			await _pass_title()
			if _campaign.model.is_finished or _campaign.model.chapter != chapter:
				continue
			var left: Array[StringName] = []
			left.assign((_campaign.get("_acts") as Array).filter(func(id: StringName) -> bool: return id not in [&"speaker_on_seat", &"bees_aboard"]))
			var wanted: Array[StringName] = []
			wanted.assign(_campaign.model.acts_before().filter(func(id: StringName) -> bool: return id not in [&"speaker_on_seat", &"bees_aboard"]))
			# The step that comes now may have begun with its own.
			check_eq(left.slice(0, wanted.size()), wanted, "%s, %s" % [step["id"], ending])
			count += 1
	check(count > 15, "%d scenes" % count)
	await _teardown()


## To any step, also where nothing is saved: from the save before it.
func _reach(id: StringName, ending: StringName) -> void:
	var model: CampaignModel = CampaignModel.new()
	var saved: StringName = &""
	while model.current()["id"] != id:
		if model.is_at_checkpoint():
			saved = model.current()["id"]
		var step: Dictionary = model.current()
		if step["type"] == &"choice":
			model.choose(ending)
		elif step["type"] in CampaignModel.QUESTION_TYPES:
			model.answer(_answers[step["id"]])
		else:
			model.advance()
	if model.is_at_checkpoint():
		saved = id
	await _continue_at(saved, ending)
	while _step() != id:
		var step: Dictionary = _campaign.model.current()
		if step["type"] == &"choice":
			_campaign.call("_on_option_chosen", ending)
		elif step["type"] in CampaignModel.QUESTION_TYPES:
			_campaign.call("_on_answered", _answers[step["id"]])
		else:
			_campaign.call("_next")
		await _pass_title()


func _pass_title() -> void:
	for i: int in 200:
		if not _campaign.title.is_blocking():
			break
		_campaign.title.skip()
		await tree.process_frame


# ---- What there is to launch

## All that is left out of a fight in a part of the place comes back, but a few at a time.
func test_things_come_back_little_by_little() -> void:
	await _setup()
	await _continue_at(&"roof_2")
	_session.is_harmless = true
	var spawner: DebrisSpawner = _session.spawner
	var came: Array[int] = [0]
	spawner.child_entered_tree.connect(func(_piece: Node) -> void: came[0] += 1)
	var out: Callable = func() -> int:
		return spawner.get_children().filter(func(piece: Node) -> bool:
			return not piece.is_queued_for_deletion() and not _session.arena.is_inside((piece as Debris).global_position)).size()
	check(out.call() > 8, "most of them are out: %d" % out.call())
	var most: int = 0
	var all: int = 0
	for i: int in 60 * 15:
		came[0] = 0
		# Only these, and not the ones that make up for what is spent.
		spawner.set("_refill_time", 0.0)
		await tree.physics_frame
		most = maxi(most, came[0])
		all += came[0]
	check(most <= DebrisSpawner.MOST_BACK + 1, "%d in one tick, with the one that is brought closer" % most)
	check(all > 8, "and they do come: %d, with %d still out" % [all, out.call()])
	await _teardown()


# ---- Without ECO

## From the cut to the end of the fight nobody hears it, and it comes back in the same instant,
## whoever was talking.
func test_eco_is_silent_until_the_fight_is_over() -> void:
	await _setup()
	await _continue_at(&"cargo_mute")
	var said: Array[Array] = []
	var letters: Array[StringName] = []
	_hud.barks.line_shown.connect(func(speaker: StringName, text: String) -> void: said.append([speaker, text]))
	_hud.barks.typed.connect(func(speaker: StringName, _text: String, _index: int) -> void: letters.append(speaker))
	var barks: Array = _campaign.model.current()["barks"]
	var audio: AudioDirector = _main.get_node("World/Audio")
	# It is told that they are going to cut it, and it is cut.
	for i: int in 60 * 20:
		_session.health.current = 100.0
		if not said.is_empty() and said.back()[1] == barks[1]["text"] and not _hud.barks.is_busy():
			break
		await tree.physics_frame
	check_eq(said.back()[1] if not said.is_empty() else "", barks[1]["text"], "cut")
	letters.clear()
	for i: int in 60 * 60:
		_session.health.current = 100.0
		check(not (Score.MOODS[audio.music.mood]["mix"] as Dictionary).has(&"echo"), "nor its instrument: %s" % audio.music.mood)
		if _campaign.combat.get("_wave") == 3 and (_campaign.combat.get("_queue") as Array).is_empty():
			break
		if i % 200 == 199:
			for enemy: Enemy in _session.enemies.duplicate() as Array[Enemy]:
				enemy.hit(1000.0, Vector3.ZERO)
		await tree.physics_frame
	check(&"eco" not in letters, "not a letter of it")
	check(&"sentinel" in letters, "only theirs")
	# The last blow comes while one of them talks.
	_hud.barks.say(&"sentinel", "NO SE OYE NADA. NADA DE NADA.")
	await _ticks(2)
	check_eq(said.back()[0], &"sentinel")
	for enemy: Enemy in _session.enemies.duplicate() as Array[Enemy]:
		enemy.hit(1000.0, Vector3.ZERO)
	await _until(func() -> bool: return _campaign.combat.get("_is_cleared"), 60)
	await _ticks(1)
	check_eq(said.back(), [&"eco", barks[3]["text"]], "at once")
	await _until(func() -> bool: return said.back()[1] == barks[4]["text"], 400)
	check_eq(said.back()[1], barks[4]["text"], "and all of it")
	await _teardown()


# ---- What a shot points at

func test_a_shot_points_at_each_thing() -> void:
	await _setup()
	await _continue_at(&"upgrade_plaza")
	_campaign.call("_next")
	_campaign.call("_next")
	check_eq(_step(), &"house_41")
	var things: Array[Vector3] = []
	for i: int in 60 * 60:
		if _step() != &"house_41":
			break
		await tree.process_frame
		if _campaign.pointer.visible and (things.is_empty() or things.back() != _campaign.pointer.global_position):
			things.append(_campaign.pointer.global_position)
	check_eq(things, [_place().point(&"bed"), _place().point(&"socket"), _place().point(&"message")] as Array[Vector3])
	await _ticks(2)
	check(not _campaign.pointer.visible, "and nothing afterwards")
	await _teardown()


# ---- The round, and the endings

func test_the_guardian_does_not_stop_who_walks_around_it() -> void:
	await _setup()
	await _continue_at(&"round")
	var guardian: Guardian = _session.guardian
	check(guardian != null, "it is there")
	_player.set_physics_process(true)
	_main.set_physics_process(false)
	_player.teleport(guardian.global_position * Vector3(1, 0, 1) + Vector3(0, 0, 7))
	_player.look_yaw = 0.0
	_player.intent = PlayerIntent.new()
	_player.intent.move = Vector2(0, 1)
	await _ticks(100)
	_player.intent = PlayerIntent.new()
	check(_player.global_position.z < guardian.global_position.z + 1.0, "through it: %s" % _player.global_position)
	_main.set_physics_process(true)
	await _teardown()


## Once it is in the cage nobody wears it, also after closing the game.
func test_the_glove_never_comes_back() -> void:
	await _setup()
	await _continue_at(&"close_shift")
	check(_player.has_glove, "still")
	await _continue_at(&"close_walk")
	check(not _player.has_glove and not _vortex.can_take, "gone")
	var steps: Array[StringName] = []
	for i: int in 60 * 240:
		if not _campaign.is_active():
			break
		check(not _player.has_glove or _campaign.model.is_finished, "in %s" % _step())
		if steps.is_empty() or steps.back() != _step():
			steps.append(_step())
		var walk: Errand = _campaign.errand()
		if walk != null and _hud.goal.is_finite():
			_player.teleport(_hud.goal * Vector3(1, 0, 1))
		elif _campaign.model.current().get("type", &"") == &"credits":
			_campaign.credits.go_back()
		elif i % 90 == 0:
			_campaign.box.skip()
		await tree.physics_frame
	check_eq(steps, [&"close_walk", &"close_ship", &"credits", &"epilogue"] as Array[StringName])
	await _teardown()


func test_who_goes_in_the_capsule() -> void:
	await _setup()
	for alone: bool in [false, true] as Array[bool]:
		_answers[&"seat"] = &"alone" if alone else &"together"
		await _continue_at(&"release_run", &"release")
		var acts: Array[StringName] = []
		_campaign.call("_next")
		await _until(func() -> bool: return _session.is_at(&"outside"), 600)
		acts.assign(_campaign.get("_acts"))
		check_eq(acts.has(&"speaker_on_seat"), not alone, "the other seat")
		check(acts.has(&"bees_aboard"), "and some bees")
		check_eq(_session.arena.find_children("*", "Stowaways", false, false).size(), 1, "only once")
	await _teardown()


# ---- With a gamepad

## The new steps from their start to the next one, only with the left stick, in the story itself.
func test_all_that_is_walked_with_a_gamepad() -> void:
	await _setup()
	for id: StringName in [&"hangar_search", &"tow_container", &"hangar_line", &"plaza_uncover", &"bees", &"leap_out", &"leap_home"] as Array[StringName]:
		await _continue_at(id)
		var bot: GoalPlayer = GoalPlayer.new()
		bot.player = _player
		bot.vortex = _vortex
		bot.session = _session
		bot.hud = _hud
		tree.root.add_child(bot)
		for i: int in 60 * 120:
			if _step() != id:
				break
			_push_stick(bot.poll(TICK).move)
			await tree.physics_frame
		_push_stick(Vector2.ZERO)
		bot.free()
		check(_step() != id, "%s: done, at %s" % [id, _player.global_position])
	await _teardown()


func _push_stick(way: Vector2) -> void:
	for axis: Array in [[JOY_AXIS_LEFT_X, way.x], [JOY_AXIS_LEFT_Y, -way.y]] as Array[Array]:
		var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
		event.axis = axis[0]
		event.axis_value = axis[1]
		Input.parse_input_event(event)
	Input.flush_buffered_events()


# ---- Old games

## A game of 0.4 goes on in its step: on the floor, inside nothing, and in control wherever it has to be.
func test_a_game_of_before_goes_on() -> void:
	await _setup()
	# All where it could be saved.
	for id: StringName in [&"wake", &"dock_first", &"farewell", &"deck_arrival", &"cargo_1", &"upgrade_1", &"cargo_2", &"suspicion", &"upgrade_2",
			&"cargo_3", &"upgrade_3", &"core_arrival", &"guardian", &"final_choice", &"close_shift", &"release_run", &"epilogue"] as Array[StringName]:
		var chosen: String = {&"close_shift": "chosen=\"close\"\n", &"release_run": "chosen=\"release\"\n"}.get(id, "")
		var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
		file.store_string("[campaign]\nversion=1\nendless_unlocked=true\nending=\"%s\"\nstep=\"%s\"\n%s" % [
				"release" if id == &"epilogue" else "", id, chosen]
				+ "upgrade_capacity=0\nupgrade_wide_magnet=0\nupgrade_double_launch=0\nupgrade_blast=0\nupgrade_tough_shield=0\n"
				+ "upgrade_repair=0\nupgrade_fast_legs=0\nupgrade_late_overload=0\n")
		file.close()
		_campaign.data.load_file()
		_main.call("go_to_menu")
		check(_campaign.can_retry(), "%s: there is something to go on with" % id)
		_main.call("continue_campaign")
		for i: int in 200:
			if not _campaign.title.is_blocking():
				break
			_campaign.title.skip()
			await tree.process_frame
		check_eq(_step(), id)
		await _ticks(20)
		check_eq(_step(), id, "and it stays there")
		check_eq(_inside(), [] as Array[String], "%s: inside nothing" % id)
		if _campaign.model.current()["type"] in CampaignDirector.CONTROL_TYPES:
			check(_campaign.has_control(), "%s: in control" % id)
			check(_player.is_on_floor(), "%s: on the floor" % id)
			var from: Vector3 = _player.global_position
			_push_stick(Vector2(0.7, 0.7))
			await _ticks(30)
			_push_stick(Vector2.ZERO)
			check(_far(_player.global_position, from) > 0.5, "%s: and they walk: %.2f" % [id, _far(_player.global_position, from)])
		else:
			check(not _campaign.has_control() and (_campaign.cutscene.is_active() or _campaign.box.visible), "%s: and something is going on" % id)
	await _teardown()


## What the body of the player is in.
func _inside() -> Array[String]:
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.7
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = _player.global_position + Vector3.UP * 0.95
	query.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
	var names: Array[String] = []
	for hit: Dictionary in _session.arena.get_world_3d().direct_space_state.intersect_shape(query):
		names.append((hit["collider"] as Node).name)
	return names
