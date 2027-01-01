extends TestCase
## The endless mode goes from place to place, in the whole game.

const RECORD_PATH: String = "user://test_endless_places_%d.cfg"
const MOON: Dictionary = {"id": &"test_moon", "name": "Luna", "gravity": 0.4, "light": 0.8,
		"events": [&"rain", &"swarm"], "kinds": [&"drone", &"walker", &"gnat", &"hunter"], "is_secret": false}
const ORDER: Array[StringName] = [&"reactor", &"cargo_deck", &"hangar", &"yard"]
const SECRET: Array[StringName] = [&"plaza", &"beach"]

var _main: Node
var _session: GameSession
var _player: Player
var _endless: EndlessDirector
var _hud: Hud
var _settings: SettingsData


func test_from_place_to_place_and_round_again() -> void:
	await _setup()
	check_eq(EndlessDirector.PLACES.slice(0, ORDER.size()).map(func(place: Dictionary) -> StringName: return place["id"]), ORDER)
	_session.health.current = 61.0
	_endless.call("_take", &"fast_legs")
	_session.score.register_kill(100)
	var score: int = _session.score.score
	var debris: Array[PackedFloat32Array] = []
	var doors: Array[Array] = []
	var events: Array[Array] = []
	for stop: int in range(1, ORDER.size() + 2):
		await _clear(stop * 5)
		await _answer()
		await _ticks(60)
		check(_endless.crossing == EndlessDirector.Crossing.NONE and _endless.door.visible, "only if they want to")
		await _go_in()
		await _until(func() -> bool: return _endless.crossing == EndlessDirector.Crossing.NONE, 900)
		check(_session.is_at(ORDER[stop % ORDER.size()]), "stop %d: %s" % [stop, _session.arena])
		check_eq(_endless.stop, stop)
		debris.append(_session.spawner.weights)
		doors.append(_session.arrivals.doors.duplicate())
		events.append(_session.director.suited.duplicate())
	check(debris[0] != debris[-1], "other scrap the second time")
	check(doors[0] != doors[-1] and not doors[-1].is_empty(), "other doors")
	check(events[0] != events[-1], "other special waves")
	check_near(_session.health.current, 61.0)
	check_eq(_session.score.score, score)
	check_eq(_player.base_speed, 10.0, "with its upgrades")
	_teardown()


## Without a menu, in three seconds, and nobody comes until the player is in control. What the disk
## takes to bring the place, in the light and with the player in control, is another matter.
func test_the_way_is_short_and_safe() -> void:
	await _setup()
	await _clear(5)
	await _answer()
	await _go_in()
	await _until(func() -> bool: return _endless.crossing != EndlessDirector.Crossing.NONE, 90)
	check(not tree.paused and _hud.visible, "no menu")
	_session.is_harmless = false
	var health: float = _session.health.current
	var frames: int = 0
	var waited: int = 0
	var dark: int = 0
	var wave: int = _session.director.wave
	while _endless.crossing != EndlessDirector.Crossing.NONE and frames + waited < 900:
		check(_session.enemies.is_empty() and _session.director.wave == wave, "nobody yet")
		_session.call("_hurt", 30.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
		if _endless.is_dark():
			dark += 1
		if _endless.crossing == EndlessDirector.Crossing.DARK:
			check_near(_endless.curtain.color.a, 1.0, 0.001, "the change is not seen")
		var is_loading: bool = _endless.crossing == EndlessDirector.Crossing.OPENING \
				and not Place.is_prepared(_endless.place_at(_endless.stop + 1)["id"])
		await tree.process_frame
		if is_loading:
			waited += 1
		else:
			frames += 1
	check(frames <= 185, "it took %d frames, and %d of the disk" % [frames, waited])
	check(dark > 20 and dark < 100, "%d in the dark" % dark)
	check_eq(_session.health.current, health, "nothing hurts")
	check(not _endless.curtain.visible, "light again")
	var before: int = _session.director.wave
	await _until(func() -> bool: return _session.director.wave > before, 200)
	check(_player.is_physics_processing(), "with the player in control")
	_teardown()


## Another go, the menu, the story and the pause, at any moment of the way.
func test_leaving_in_the_middle_of_the_way() -> void:
	for phase: int in [EndlessDirector.Crossing.OPENING, EndlessDirector.Crossing.CLOSING, EndlessDirector.Crossing.DARK,
			EndlessDirector.Crossing.ARRIVING]:
		for how: String in ["retry", "go_to_menu", "start_campaign"]:
			await _setup()
			await _clear(5)
			await _answer()
			await _go_in()
			await _until(func() -> bool: return _endless.crossing == phase, 600)
			_main.call("_pause")
			check(tree.paused, "%d: it can be paused" % phase)
			_main.call(how)
			check(not _endless.is_dark() or how == "retry", "%d %s: nothing dark is left" % [phase, how])
			check_eq(_endless.stop, 0)
			await _until(func() -> bool: return _endless.crossing == EndlessDirector.Crossing.NONE, 300)
			check(not _session.is_crossing and not _endless.curtain.visible, "%d %s: over" % [phase, how])
			if how != "start_campaign":
				check(_session.is_at(&"reactor"), "%d %s: in the first place" % [phase, how])
			check_eq(_session.spawner.weights, DebrisSpawner.WEIGHTS)
			_teardown()


## In the middle of a fight, and those that were left are there, before the rest of the wave.
func test_the_door_is_there_at_any_moment() -> void:
	await _setup()
	for id: StringName in SECRET:
		(_main.get("campaign") as CampaignDirector).data.visit(id)
	await _until(func() -> bool: return _endless.door.visible, 60)
	check(Vector2(_endless.door.position.x - _player.global_position.x, _endless.door.position.z - _player.global_position.z).length() > 11.0, "nobody goes in by chance")
	check(_hud.goal.is_finite(), "an arrow says where")
	_session.director.wave = 4
	_session.director.begin_wave()
	await _until(func() -> bool: return _session.enemies.size() >= 5, 900)
	_session.director.set("_to_spawn", 2)
	var kinds: Array = _session.enemies.map(func(enemy: Enemy) -> StringName: return enemy.kind)
	_player.teleport(_endless.door.position)
	await _ticks(20)
	check(_endless.crossing == EndlessDirector.Crossing.NONE and _endless.door.progress > 0.2, "it takes a moment")
	_player.teleport(_session.arena.player_start().origin)
	await _ticks(60)
	check_near(_endless.door.progress, 0.0, 0.001, "leaving undoes it")
	await _go_in()
	kinds = _session.enemies.map(func(enemy: Enemy) -> StringName: return enemy.kind)
	var rest: int = _session.director.get("_to_spawn")
	await _until(func() -> bool: return _endless.crossing == EndlessDirector.Crossing.NONE, 900)
	check(_session.is_at(&"cargo_deck") and _session.director.wave == 4, "the same wave, somewhere else")
	check_eq(_session.director.get("_returning").size() + _session.enemies.size(), kinds.size(), "all of them")
	await _until(func() -> bool: return _session.enemies.size() == kinds.size(), 900)
	check_eq(_session.enemies.map(func(enemy: Enemy) -> StringName: return enemy.kind), kinds, "the same ones")
	check_eq(_session.director.get("_to_spawn"), rest, "and then the rest")
	check(_endless.door.visible, "with another door")
	for stop: int in 4:
		_session.is_harmless = true
		var start: Vector3 = _session.arena.player_start().origin
		var far: Array = _session.arena.doors().map(func(way: Vector3) -> int:
			var at: Vector3 = _session.ground().nearest(Vector3(way.x, 0.0, way.z))
			return roundi(Vector2(at.x - start.x, at.z - start.z).length()))
		var middle: Vector3 = Vector3.ZERO
		for place: Vector3 in _session.ground().free_places:
			middle += place / _session.ground().free_places.size()
		check(middle.distance_to(_endless.door.position) > 5.0, "stop %d: not in the middle of the fight" % stop)
		check(far.any(func(metres: int) -> bool: return metres >= 12), "stop %d: %s" % [stop, far])
		await _go_in()
		await _until(func() -> bool: return _endless.crossing == EndlessDirector.Crossing.NONE, 900)
	_main.call("go_to_menu")
	check(not _endless.door.visible and not _hud.goal.is_finite(), "it goes with the run")
	_teardown()


## Neither always in the same place, nor twice running, and never first where the menu is.
func test_each_run_begins_somewhere_else() -> void:
	await _setup()
	for id: StringName in SECRET:
		(_main.get("campaign") as CampaignDirector).data.visit(id)
	EndlessDirector.starts_anywhere = true
	var before: StringName = &"reactor"
	var seen: Dictionary[StringName, bool] = {}
	for i: int in 8:
		_main.call("retry")
		var now: StringName = _endless.place_at(0)["id"]
		check(_session.is_at(now) and now != before, "from %s to %s" % [before, now])
		check(_endless.is_dark(), "the change is hidden")
		await _until(func() -> bool: return _endless.crossing == EndlessDirector.Crossing.NONE, 300)
		check(not _session.is_crossing and _session.director.wave == 1 and _endless.stop == 0, "from the first wave")
		before = now
		seen[now] = true
	EndlessDirector.starts_anywhere = false
	check(seen.size() >= 3, "%s" % seen)
	_teardown()


func test_a_pause_in_the_dark_goes_on_afterwards() -> void:
	await _setup()
	await _clear(5)
	await _answer()
	await _go_in()
	await _until(func() -> bool: return _endless.crossing == EndlessDirector.Crossing.DARK, 600)
	_main.call("_pause")
	await _frames(200)
	_main.call("_go_back")
	await _until(func() -> bool: return _endless.crossing == EndlessDirector.Crossing.NONE, 300)
	check(_session.is_at(&"cargo_deck"), "it got there")
	_teardown()


func test_another_go_from_far_away_begins_at_the_first_place() -> void:
	await _setup()
	await _cross(5)
	_session.is_harmless = false
	_session.call("_hurt", 900.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
	await _ticks(60)
	check(_session.is_over, "dead")
	_main.call("retry")
	check(_session.is_at(&"reactor") and _endless.stop == 0 and _session.director.wave == 1, "from the beginning")
	check_near(_endless.curtain.color.a, 1.0, 0.001, "the change is hidden")
	await _until(func() -> bool: return _endless.crossing == EndlessDirector.Crossing.NONE, 300)
	check_eq(_session.director.suited, WaveDirector.EVENTS, "with every special wave")
	_teardown()


## A piece in the air when the place goes: its wake must not follow what is no longer there.
func test_what_was_burning_stays_behind() -> void:
	await _setup()
	var vfx: VfxDirector = _main.get_node("World/Vfx")
	_session.is_crossing = true
	var piece: Debris = Debris.active[0]
	piece.launch(Transform3D(Basis.IDENTITY, _player.global_position + Vector3.UP * 3.0), Vector3.UP, 1.0)
	(vfx.trails.next() as Trail).play(piece, Color.WHITE, 0.5)
	(vfx.explosions.next() as Explosion).play_sparks(_player.global_position, Vector3.UP, 1.0, Color.WHITE)
	check(vfx.trails.playing() > 0 and vfx.explosions.playing() > 0, "something is going on")
	_session.cross_to(&"cargo_deck")
	check_eq([vfx.trails.playing(), vfx.explosions.playing(), vfx.lights.playing()], [0, 0, 0])
	await _frames(3)
	_teardown()


func test_nothing_of_a_place_stays_in_the_next_one() -> void:
	await _setup(true)
	_endless.places = [EndlessDirector.PLACES[0], MOON]
	var usual: float = _gravity()
	var old: Array[Debris] = Debris.active.duplicate()
	await _cross(5)
	check(_session.is_at(&"test_moon"), "there")
	check_near(_gravity(), usual * 0.4, 0.01)
	check(Enemy.fall < 1.0, "who falls, slower")
	check_near(_session.arena.blackout, 0.2)
	check(old.all(func(piece: Variant) -> bool: return not is_instance_valid(piece) or piece not in Debris.active), "other scrap")
	_session.set_paused(true)
	check_near(_gravity(), usual * 0.4, 0.01, "a pause changes nothing")
	_session.set_paused(false)
	await _cross(10)
	check(_session.is_at(&"reactor"), "to and fro")
	check_near(_gravity(), usual, 0.01)
	check_near(Enemy.fall, 1.0)
	check_near(_session.arena.blackout, 0.0)
	await _cross(15)
	_main.call("start_campaign")
	check_near(_gravity(), usual, 0.01, "nor in the story")
	check_near(Enemy.fall, 1.0)
	_main.call("go_to_menu")
	_main.call("start_endless")
	check(_session.is_at(&"reactor") and _endless.stop == 0, "nor after it")
	_teardown()


## Whatever the place where the run began was like, and whether it was left from there or from another one.
func test_the_menu_has_its_own_weight_and_light() -> void:
	await _setup(true)
	var usual: float = _gravity()
	_endless.places = [MOON, EndlessDirector.PLACES[0]]
	for has_crossed: bool in [false, true] as Array[bool]:
		_main.call("start_endless")
		await _until(func() -> bool: return _endless.crossing == EndlessDirector.Crossing.NONE, 900)
		check_near(_gravity(), usual * 0.4, 0.01, "it begins on the moon")
		if has_crossed:
			await _cross(5)
		_main.call("go_to_menu")
		for moment: String in ["at once", "and later"] as Array[String]:
			check(_session.is_at(&"reactor"), moment)
			check_near(_gravity(), usual, 0.01, moment)
			check_near(Enemy.fall, 1.0, 0.001, moment)
			check_near(_session.arena.blackout, 0.0, 0.001, moment)
			check_eq(_session.spawner.weights, DebrisSpawner.WEIGHTS, moment)
			check_eq(_player.ground_limit, INF, moment)
			check(GravityZone.active.is_empty() and HangingLoad.active.is_empty(), moment)
			await _ticks(120)
	_teardown()


## Without walls nor ceiling, and with a floor that goes up and down.
func test_the_rules_do_not_take_a_station_for_granted() -> void:
	await _setup(true)
	_endless.places = [EndlessDirector.PLACES[0], MOON]
	await _cross(5)
	_session.is_harmless = true
	var ground: WalkGrid = _session.ground()
	check(ground.free_places.size() > 1500, "the hills can be walked: %d" % ground.free_places.size())
	var is_uneven: bool = false
	for i: int in range(0, ground.free_places.size(), 40):
		var at: Vector3 = ground.free_places[i]
		check_near(at.y, _session.arena.floor_height(at), 0.25, "on the ground")
		is_uneven = is_uneven or absf(at.y) > 1.0
	check(is_uneven, "it goes up and down")
	var kinds: Array[StringName] = [&"walker", &"drone", &"hunter", &"gnat", &"miniboss", &"sniper", &"escort"]
	for kind: StringName in kinds:
		var enemy: Enemy = _session.spawn_enemy(kind)
		await _ticks(480)
		check(is_instance_valid(enemy), "%s is there" % kind)
		if is_instance_valid(enemy):
			var over: float = enemy.global_position.y - _session.arena.floor_height(enemy.global_position)
			check(over > 0.1 and over < 16.0, "%s: %.1f over the ground" % [kind, over])
			check(_session.arena.is_inside(enemy.global_position), "%s: inside" % kind)
		_session.clear_enemies()
	var zone: StrikeZone = _session.aim_strike(Vector3(9, 0, 0), 2.0, 1.0, 5.0)
	check_near(zone.position.y, _session.arena.floor_height(Vector3(9, 0, 0)) + StrikeZone.HEIGHT, 0.01, "the mark lies on it")
	_endless.events.drop(Vector3(9, 0, 0))
	await _ticks(200)
	check(Debris.active.all(func(piece: Debris) -> bool: return _session.arena.is_inside(piece.global_position)), "no scrap below")
	for i: int in 40:
		_session.director.wave = 11 + i % 4
		_session.director.begin_wave()
		check(_session.director.event in [&"", &"rain", &"swarm"], "what suits it: %s" % _session.director.event)
	_teardown()


## The two that the story hides, once they have been there in it. Also with a story that is over, which does not open them.
func test_what_the_story_shows_is_open_afterwards() -> void:
	await _setup()
	var data: CampaignData = (_main.get("campaign") as CampaignDirector).data
	data.is_endless_unlocked = true
	data.ending = &"close"
	check_eq(_endless.open_places().size(), ORDER.size(), "not for having ended an older one")
	for id: StringName in SECRET:
		data.visit(id)
	check_eq(_endless.open_places().map(func(place: Dictionary) -> StringName: return place["id"]), ORDER + SECRET)
	var usual: float = _gravity()
	for stop: int in range(1, (ORDER + SECRET).size() + 1):
		await _cross(stop * 5)
		var id: StringName = (ORDER + SECRET)[stop % (ORDER + SECRET).size()]
		check(_session.is_at(id), "stop %d: %s" % [stop, _session.arena])
		check_near(_gravity(), usual * (Beach.GRAVITY if id == &"beach" else 1.0), 0.01, "%s: its weight" % id)
		check_eq(Enemy.fall < 1.0, id == &"beach", "%s: who falls" % id)
		check_eq(_player.ground_limit, INF, "%s: as fast as their upgrades let them" % id)
		check(not _session.arrivals.doors.is_empty(), "%s: they come from somewhere" % id)
	_teardown()


## The plaza has two hours, and none of them is the one of always. A blackout takes part of either, and gives it back.
func test_the_plaza_is_found_at_one_hour_or_the_other() -> void:
	await _setup()
	_endless.places = [EndlessDirector.PLACES[0], EndlessDirector.PLACES[ORDER.size()]]
	(_main.get("campaign") as CampaignDirector).data.visit(&"plaza")
	await _cross(5)
	var plaza: Plaza = _session.arena as Plaza
	var hours: Dictionary[float, int] = {}
	for i: int in 40:
		_endless.call("_settle")
		hours[plaza.daylight] = hours.get(plaza.daylight, 0) + 1
	check_eq(hours.keys().size(), 2, "%s" % hours)
	check(hours.get(0.0, 0) > 4 and hours.get(1.0, 0) > 4, "the sunset and the morning: %s" % hours)
	for hour: float in [0.0, 1.0] as Array[float]:
		plaza.set_daylight(hour)
		var lamps: Array[OmniLight3D] = plaza.get("_lamps")
		var whole: Vector2 = Vector2(plaza.look.key.light_energy, lamps[0].light_energy)
		plaza.blackout = 1.0
		var dark: Vector2 = Vector2(plaza.look.key.light_energy, lamps[0].light_energy)
		check(dark.x < whole.x * 0.8 and dark.y < whole.y * 0.8, "at %.0f it goes down: %s of %s" % [hour, dark, whole])
		plaza.set_daylight(hour)
		check_eq(Vector2(plaza.look.key.light_energy, lamps[0].light_energy), dark, "and the hour does not light it again")
		plaza.blackout = 0.0
		check_eq(Vector2(plaza.look.key.light_energy, lamps[0].light_energy), whole, "and up")
	_teardown()


## What an endless wave can have, in each place where it can be.
func test_everything_works_in_each_place() -> void:
	for level: StringName in ORDER + SECRET:
		await _setup()
		if level != &"reactor":
			_session.cross_to(level)
		await _until(func() -> bool: return _session.is_place_ready(), 60)
		_session.is_harmless = true
		_session.director.set("_break_time", -INF)
		var its: Dictionary = EndlessDirector.PLACES[(ORDER + SECRET).find(level)]
		_endless.events.settle(its["gravity"], its["light"])
		for event: StringName in its["events"]:
			_session.director.event = event
			_session.wave_started.emit(_session.director.wave)
			await _ticks(150)
			if event == &"blackout":
				check(_session.arena.blackout > 0.9, "%s: its lamps go down: %.2f" % [level, _session.arena.blackout])
			elif event == &"low_gravity":
				check(Enemy.fall < 1.0, "%s: light" % level)
			elif event == &"rain":
				_endless.events.drop(_player.global_position)
			_endless.events.finish()
			await _ticks(100)
			check_near(_session.arena.blackout, 0.0, 0.01, "%s: and up again" % level)
		for kind: StringName in [&"miniboss", &"sniper", &"escort", &"hunter", &"gnat"] as Array[StringName]:
			var enemy: Enemy = _session.spawn_enemy(kind)
			await _ticks(420)
			check(is_instance_valid(enemy) and _session.arena.is_inside(enemy.global_position), "%s: %s inside" % [level, kind])
			if is_instance_valid(enemy):
				check(_session.ground().is_near(enemy.global_position, 4), "%s: %s where it can be reached" % [level, kind])
			_session.clear_enemies()
		check(Debris.active.size() > 10, "%s: enough scrap: %d" % [level, Debris.active.size()])
		_teardown()


func test_a_place_that_would_spoil_the_story_waits_for_it() -> void:
	await _setup(true)
	var secret: Dictionary = MOON.duplicate()
	secret["is_secret"] = true
	_endless.places = [EndlessDirector.PLACES[0], secret, EndlessDirector.PLACES[1]]
	check_eq(_endless.open_places().size(), 2)
	await _cross(5)
	check(_session.is_at(&"cargo_deck"), "it is skipped")
	(_main.get("campaign") as CampaignDirector).data.visit(&"test_moon")
	check_eq(_endless.open_places().size(), 3, "they have been there")
	_endless.places = [EndlessDirector.PLACES[0]]
	_main.call("retry")
	await _clear(5)
	await _answer()
	check(not _endless.door.visible, "no door")
	await _ticks(200)
	check(_session.is_at(&"reactor") and _endless.crossing == EndlessDirector.Crossing.NONE, "with only one, nothing changes")
	_teardown()


func _gravity() -> float:
	return PhysicsServer3D.area_get_param(_player.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY)


func _cross(wave: int) -> void:
	await _clear(wave)
	await _answer()
	await _go_in()
	await _until(func() -> bool: return _endless.crossing != EndlessDirector.Crossing.NONE, 90)
	await _until(func() -> bool: return _endless.crossing == EndlessDirector.Crossing.NONE, 900)


## Through the door.
func _go_in() -> void:
	await _until(func() -> bool: return _endless.door.visible and _endless.crossing == EndlessDirector.Crossing.NONE, 300)
	_player.teleport(_endless.door.position)
	await _until(func() -> bool: return _endless.crossing != EndlessDirector.Crossing.NONE, 120)


## The upgrade after a wave, if it asks.
func _answer() -> void:
	await _until(func() -> bool: return _endless.menu.visible or _endless.crossing != EndlessDirector.Crossing.NONE, 120)
	if _endless.menu.visible:
		_choose()


## Any that changes neither the health nor the legs, which are looked at later.
func _choose() -> void:
	for card: NeonButton in _endless.menu.buttons:
		if card.get_meta(&"upgrade") not in [&"repair", &"fast_legs"]:
			card.pressed.emit()
			return


func _clear(wave: int) -> void:
	_session.director.wave = wave
	(_session.director.get("_returning") as Array).clear()
	_session.director.set("_to_spawn", 0)
	_session.director.set("_break_time", 0.0)
	_session.clear_enemies()
	await _ticks(2)


func _setup(with_the_moon: bool = false) -> void:
	if with_the_moon:
		Place.guests[&"test_moon"] = TestMoon
	_settings = Settings.data
	Settings.data = SettingsData.new()
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", RECORD_PATH.replace("%d", "%d_story") % OS.get_process_id())
	_session = _main.get_node("World/GameSession")
	_session.record_path = RECORD_PATH % OS.get_process_id()
	tree.root.add_child(_main)
	while not _main.get("is_loaded"):
		await tree.process_frame
	_player = _main.get_node("World/Player")
	_hud = _main.get_node("UI/Hud")
	_endless = _main.get("endless")
	_main.call("start_endless")
	_session.is_harmless = true
	await _ticks(3)


func _teardown() -> void:
	tree.paused = false
	var paths: Array[String] = [_session.record_path, _main.get("campaign_path")]
	_main.free()
	Place.guests.clear()
	Engine.time_scale = 1.0
	Settings.data = _settings
	Settings.apply()
	Settings.set_process(false)
	for path: String in paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _until(condition: Callable, most: int) -> void:
	for i: int in most:
		if condition.call():
			return
		await tree.physics_frame
	check(false, "it never happened")


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
	await tree.process_frame


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame
