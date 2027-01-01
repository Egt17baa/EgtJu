extends TestCase
## Playing with one hand, in the real game: only real keys and fingers go in.

const TICK: float = 1.0 / 60.0
const CENTER: Vector2 = Vector2(400, 400)

var _path: String = "user://test_one_hand_%d.cfg" % OS.get_process_id()
var _settings_path: String
var _settings_data: SettingsData

## Some tests need another one.
var _window: Vector2i = (Engine.get_main_loop() as SceneTree).root.size
var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _campaign: CampaignDirector
var _hud: Hud


# ---- The camera

func test_the_view_goes_to_the_enemy_smoothly() -> void:
	await _setup(SettingsData.Hands.LEFT, true)
	var enemy: Enemy = _dummy(Vector3(3, 3, 14))
	var last_rate: float = 0.0
	var fastest: float = 0.0
	var roughest: float = 0.0
	var ticks: int = 0
	for i: int in 240:
		var before: float = _player.look_yaw
		await _ticks(1)
		var rate: float = angle_difference(before, _player.look_yaw) / TICK
		fastest = maxf(fastest, absf(rate))
		roughest = maxf(roughest, absf(rate - last_rate))
		last_rate = rate
		if _angle_to(enemy) > deg_to_rad(5.0):
			ticks = i
	check(fastest <= Assist.MOST_TURN + 0.01, "never faster than its limit: %.2f" % fastest)
	check(roughest <= Assist.TURN_ACCELERATION * TICK * 2.0 + 0.01, "without jerks: %.3f" % roughest)
	check(ticks < 130, "behind them, it gets there in two seconds: %d ticks" % ticks)
	check(_angle_to(enemy) < deg_to_rad(3.0), "and stays")
	var still: float = _player.look_yaw
	await _ticks(60)
	check_near(_player.look_yaw, still, 0.001, "without trembling")
	_teardown()


## Two that take turns to shoot, one on each side.
func test_the_view_does_not_swing_between_two_enemies() -> void:
	await _setup(SettingsData.Hands.LEFT, true)
	var one: Enemy = _dummy(Vector3(-12, 3, 0))
	var two: Enemy = _dummy(Vector3(12, 3, 0.5))
	var changes: int = 0
	var target: Enemy = null
	for i: int in 60 * 20:
		var is_first: bool = (i / 45) % 2 == 0
		one.set("_is_charging", is_first)
		two.set("_is_charging", not is_first)
		await _ticks(1)
		var now: Enemy = _assist().get("_target")
		if target != null and now != target:
			changes += 1
		target = now
	check(changes <= 5, "in 20 s it changes %d times" % changes)
	_teardown()


func test_the_view_prefers_what_is_about_to_hit() -> void:
	await _setup(SettingsData.Hands.LEFT, true)
	var far: Enemy = _dummy(Vector3(0, 3, -26))
	await _ticks(100)
	check(_angle_to(far) < deg_to_rad(3.0), "the only one")
	var near: Enemy = _dummy(Vector3(6, 3, 9))
	near.set("_is_charging", true)
	await _ticks(120)
	check(_angle_to(near) < deg_to_rad(5.0), "the one about to shoot, behind")
	near.hit(1000.0, Vector3.ZERO)
	await _ticks(120)
	check(_angle_to(far) < deg_to_rad(5.0), "back to the other, once it is gone")
	_teardown()


## What anyone would feel as sane: the thumb still, to any side, walks in a straight line
## while the camera comes round behind.
func test_a_still_thumb_walks_in_a_straight_line() -> void:
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2(1, -1).normalized()] as Array[Vector2]:
		await _setup(SettingsData.Hands.LEFT, true)
		_player.teleport(Vector3.ZERO)
		_player.look_yaw = 0.0
		_finger(0, CENTER, true)
		# With the tremor of a hand.
		var from: Vector3 = Vector3.ZERO
		# Half a turn takes longer than the others.
		for i: int in (170 if way == Vector2.DOWN else 150):
			_drag(0, CENTER, CENTER + way * 95.0 + Vector2(sin(i * 1.3), cos(i * 1.7)) * 6.0)
			await _ticks(1)
			if i == 20:
				from = _player.global_position
		var walked: Vector3 = _player.global_position - from
		var wanted: Vector3 = Vector3(way.x, 0, way.y)
		check(walked.length() > 15.0, "%s: it gets far: %.1f m" % [way, walked.length()])
		check(walked.normalized().angle_to(wanted) < deg_to_rad(8.0), "%s: straight, %.1f degrees off" % [
				way, rad_to_deg(walked.normalized().angle_to(wanted))])
		var ahead: Vector3 = _player.aim_direction() * Vector3(1, 0, 1)
		check(ahead.angle_to(wanted) < deg_to_rad(12.0), "%s: the camera is behind, %.1f degrees off" % [
				way, rad_to_deg(ahead.angle_to(wanted))])
		# The thumb now goes to where the screen says ahead: nothing jumps.
		var last: Vector3 = _player.velocity
		var sharpest: float = 0.0
		for i: int in 30:
			_drag(0, CENTER, CENTER + way.slerp(Vector2.UP, i / 29.0) * 95.0 if way != Vector2.DOWN else CENTER + way.rotated(PI * i / 29.0) * 95.0)
			await _ticks(1)
			sharpest = maxf(sharpest, last.angle_to(_player.velocity))
			last = _player.velocity
		check(sharpest < deg_to_rad(12.0), "%s: no jump, %.1f degrees" % [way, rad_to_deg(sharpest)])
		check((_player.velocity * Vector3(1, 0, 1)).angle_to(_player.aim_direction() * Vector3(1, 0, 1)) < deg_to_rad(15.0),
				"%s: up is ahead" % way)
		_finger(0, CENTER, false)
		_teardown()


func test_a_short_step_does_not_turn_the_view() -> void:
	await _setup(SettingsData.Hands.LEFT, true)
	_finger(0, CENTER, true)
	_drag(0, CENTER, CENTER + Vector2(95, 0))
	await _ticks(14)
	_finger(0, CENTER, false)
	await _ticks(60)
	check_near(_player.look_yaw, 0.0, 0.01)
	_teardown()


## So close, no way of turning shows them, and it would go round for ever.
func test_the_view_rests_under_what_is_overhead() -> void:
	for at: Vector3 in [Vector3(0, 3, 0), Vector3(0.5, 3, 0.5), Vector3(0, 3, -1), Vector3(1, 5, 1), Vector3(-1.3, 3, 1.3)] as Array[Vector3]:
		await _setup(SettingsData.Hands.LEFT, true)
		_dummy(at)
		check(_sum(await _turns(300)) < deg_to_rad(5.0), "%s, still" % at)
		_session.clear_enemies()
		_session.point_of_interest = at
		check(_sum(await _turns(120)) < deg_to_rad(5.0), "%s, a point of interest" % at)
		_teardown()


func test_the_view_does_not_whip_round_when_they_leave_the_guardian() -> void:
	for phase: int in [1, 2, 3] as Array[int]:
		await _setup(SettingsData.Hands.LEFT, true)
		var guardian: Guardian = _session.spawn_enemy(&"guardian") as Guardian
		guardian.can_fire = false
		await _ticks(200)
		guardian.phase = phase
		guardian.is_open = phase == 2
		guardian.set_physics_process(false)
		# Against it, pushing, as someone who gets cornered.
		_finger(0, CENTER, true)
		var turns: Array[float] = []
		for i: int in 60 * 8:
			var way: Vector3 = guardian.global_position - _player.global_position
			_drag(0, CENTER, CENTER + Vector2(way.x, way.z).rotated(_player.look_yaw).normalized() * 95.0)
			var turn: float = (await _turns(1))[0]
			if _is_beside(guardian.aim_node(), Assist.CLOSE):
				turns.append(turn)
		if phase == 1:
			check(turns.size() > 60, "it gets there: %d ticks" % turns.size())
		check(turns.is_empty() or turns.slice(20).max() * 60.0 < 0.2, "%d: at rest beside it" % phase)
		# And away, to one side.
		_drag(0, CENTER, CENTER + Vector2(95, 0))
		var last: float = 0.0
		for i: int in 120:
			var turn: float = (await _turns(1))[0]
			if _is_beside(guardian.aim_node(), 3.0):
				check(turn * 60.0 < Assist.MOST_TURN * 0.6, "%d: slowly at first: %.2f" % [phase, turn * 60.0])
			check(absf(turn - last) * 60.0 < Assist.TURN_ACCELERATION * TICK * 2.0 + 0.01, "%d: no jerk" % phase)
			last = turn
		_teardown()


## Straight on under one that hovers, which is then right behind.
func test_the_view_does_not_whip_round_when_they_pass_under_one() -> void:
	await _setup(SettingsData.Hands.LEFT, true)
	var enemy: Enemy = _dummy(Vector3(0.2, 4, -9))
	_finger(0, CENTER, true)
	_drag(0, CENTER, CENTER + Vector2(0, -95))
	var is_past: bool = false
	var ticks: int = 0
	for i: int in 200:
		var turn: float = (await _turns(1))[0]
		is_past = is_past or _player.global_position.z < enemy.global_position.z
		if is_past and _is_beside(enemy, 3.0):
			ticks += 1
			check(turn * 60.0 < Assist.MOST_TURN * 0.6, "slowly at first: %.2f" % (turn * 60.0))
	check(ticks > 5, "they pass under it: %d ticks" % ticks)
	_finger(0, CENTER, false)
	await _ticks(180)
	check(_is_beside(enemy, Assist.CLOSE) or _angle_to(enemy) < deg_to_rad(5.0), "and it is found again")
	_teardown()


func test_the_view_keeps_up_with_one_that_goes_round() -> void:
	await _setup(SettingsData.Hands.LEFT, true)
	var enemy: Enemy = _dummy(Vector3(0, 3, -12))
	var worst: float = 0.0
	for i: int in 240:
		enemy.position = Vector3(0, 3, -12).rotated(Vector3.UP, i * TICK * 1.2)
		await _ticks(1)
		if i > 120:
			worst = maxf(worst, _angle_to(enemy))
	check(worst < deg_to_rad(5.0), "it is always in sight: %.1f degrees" % rad_to_deg(worst))
	_teardown()


func test_the_view_prefers_who_can_see_them() -> void:
	await _setup(SettingsData.Hands.LEFT, true)
	_dummy(Vector3(-3, 3, -5)).sees_player = false
	var far: Enemy = _dummy(Vector3(5, 3, -20))
	await _ticks(120)
	check(_angle_to(far) < deg_to_rad(3.0), "and not the near one, behind something")
	_teardown()


func test_a_pause_stops_the_view() -> void:
	await _setup(SettingsData.Hands.LEFT, true)
	_dummy(Vector3(3, 3, 14))
	check((await _turns(20)).max() * 60.0 > 1.5, "turning")
	_session.set_paused(true)
	_session.set_paused(false)
	check((await _turns(2)).max() * 60.0 < 0.6, "from rest again")
	_teardown()


## The way of walking that the turn left behind fades in a fight: up is ahead again.
func test_in_a_fight_the_thumb_goes_back_to_what_is_seen() -> void:
	await _setup(SettingsData.Hands.LEFT, true)
	_finger(0, CENTER, true)
	_drag(0, CENTER, CENTER + Vector2(95, 0))
	await _ticks(90)
	check(absf(_player.intent.move.angle()) > 1.0, "another way by now")
	var ahead: Vector3 = _player.global_position + _player.aim_direction() * Vector3(1, 0, 1) * 25.0
	_dummy(ahead + Vector3.UP * 3.0)
	await _ticks(150)
	check(absf(_player.intent.move.angle()) < 0.1, "to their right: %.2f" % _player.intent.move.angle())
	_teardown()


## For the stretches of the story without enemies.
func test_the_view_can_look_at_a_point_of_interest() -> void:
	await _setup(SettingsData.Hands.LEFT, true)
	var place: Vector3 = Vector3(-15, 0, 10)
	_session.point_of_interest = place
	_finger(0, CENTER, true)
	_drag(0, CENTER, CENTER + Vector2(95, 0))
	await _ticks(20)
	_finger(0, CENTER, false)
	await _ticks(150)
	check(_player.aim_direction().angle_to(CameraRig.aim_origin(_player).direction_to(place)) < deg_to_rad(4.0), "there")
	var enemy: Enemy = _dummy(Vector3(12, 3, 0))
	await _ticks(150)
	check(_angle_to(enemy) < deg_to_rad(4.0), "an enemy comes first")
	_session.restart()
	check(not _session.point_of_interest.is_finite(), "over with a restart")
	_teardown()


# ---- The glove

func test_the_glove_never_overloads_by_itself() -> void:
	for upgrades: Array in [[], [&"capacity", &"wide_magnet", &"wide_magnet", &"fast_legs"], [&"capacity", &"capacity", &"tough_shield"]]:
		await _setup(SettingsData.Hands.RIGHT, true)
		var model: UpgradeModel = UpgradeModel.new()
		for id: StringName in upgrades:
			model.take(id)
		_session.equip(model)
		var bursts: Array[int] = [0]
		_vortex.overloaded.connect(func(_at: Vector3) -> void: bursts[0] += 1)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 5
		var heaviest: float = 0.0
		var most: float = 0.0
		for i: int in 900:
			if i % 12 == 0:
				var piece: Debris = Debris.create(rng.randi_range(0, 4) as Debris.Kind)
				piece.position = _player.global_position + Vector3(rng.randf_range(-7, 7), rng.randf_range(1, 5), rng.randf_range(-7, 7))
				_main.get_node("World/DebrisSpawner").add_child(piece)
			if i % 200 == 199:
				_vortex.try_shield()
			await _ticks(1)
			heaviest = maxf(heaviest, _vortex.model.load_ratio())
			most = maxf(most, _vortex.model.overload_progress())
		check(heaviest > 0.5, "%s: it fills up: %.2f" % [upgrades, heaviest])
		check(heaviest <= 1.0 and most == 0.0 and bursts[0] == 0, "%s: never too much: %.2f" % [upgrades, heaviest])
		_teardown()


func test_a_tap_launches_and_the_glove_gives_way() -> void:
	await _setup(SettingsData.Hands.RIGHT, true)
	_give(Debris.Kind.BARREL)
	await _ticks(5)
	# Something to absorb, but too far to come at once.
	var loose: Debris = Debris.create(Debris.Kind.CRATE)
	loose.position = Vector3(0, 0.6, 7)
	loose.freeze = true
	_main.get_node("World/DebrisSpawner").add_child(loose)
	await _ticks(30)
	check(_player.intent.absorb, "absorbing")
	var launched: Array[int] = [0]
	_vortex.launched.connect(func(_piece: Debris) -> void: launched[0] += 1)
	_finger(0, CENTER, true)
	await _ticks(4)
	_finger(0, CENTER, false)
	for i: int in 15:
		await _ticks(1)
		check(not _player.intent.absorb, "not while launching")
	check(launched[0] >= 1, "launched")
	await _ticks(30)
	check(_player.intent.absorb, "and it goes on")
	_teardown()


## The finger that taps cannot be dragging: in a fight, that would leave them standing still.
func test_in_a_fight_they_go_on_walking_while_they_tap() -> void:
	await _setup(SettingsData.Hands.RIGHT, true)
	var way: Vector2 = Vector2(-95, 0)
	_finger(0, CENTER, true)
	_drag(0, CENTER, CENTER + way)
	await _ticks(20)
	_finger(0, CENTER + way, false)
	await _ticks(1)
	check_eq(_player.intent.move, Vector2.ZERO, "without enemies it stops at once")
	var enemy: Enemy = _dummy(Vector3(0, 3, -14))
	enemy.health = 10000.0
	_finger(0, CENTER, true)
	_drag(0, CENTER, CENTER + way)
	await _ticks(20)
	_finger(0, CENTER + way, false)
	# Four slow taps.
	for i: int in 4:
		await _ticks(20)
		_finger(0, CENTER, true)
		await _ticks(20)
		check(_player.intent.move.length() > 0.9, "walking, tap %d" % i)
		_finger(0, CENTER, false)
	await _ticks(36)
	check_eq(_player.intent.move, Vector2.ZERO, "and soon after the last one, it stops")
	# A new drag is in charge from the start.
	_finger(0, CENTER, true)
	_drag(0, CENTER, CENTER + way)
	await _ticks(20)
	_finger(0, CENTER + way, false)
	await _ticks(5)
	_finger(0, CENTER, true)
	_drag(0, CENTER, CENTER - way)
	await _ticks(1)
	check(_player.intent.move.x > 0.9, "the other way")
	_finger(0, CENTER - way, false)
	await _ticks(2)
	check(_player.intent.move != Vector2.ZERO, "it goes on")
	_session.set_paused(true)
	_session.set_paused(false)
	await _ticks(1)
	check_eq(_player.intent.move, Vector2.ZERO, "but not after a pause")
	# Resting the finger is how to stop.
	_finger(0, CENTER, true)
	_drag(0, CENTER, CENTER + way)
	await _ticks(20)
	_finger(0, CENTER + way, false)
	await _ticks(5)
	_finger(0, CENTER, true)
	await _ticks(50)
	check_eq(_player.intent.move, Vector2.ZERO, "a finger that rests stops them")
	_teardown()


func test_what_the_system_cancels_does_not_go_on() -> void:
	await _setup(SettingsData.Hands.LEFT, true)
	_dummy(Vector3(0, 3, -14))
	_finger(0, CENTER, true)
	_drag(0, CENTER, CENTER + Vector2(95, 0))
	await _ticks(10)
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.position = tree.root.get_final_transform() * CENTER
	event.canceled = true
	_send(event)
	await _ticks(1)
	check_eq(_player.intent.move, Vector2.ZERO, "still")
	_teardown()


## One that rests and slides a little, for real.
func test_a_palm_that_slides_does_not_spoil_a_fight() -> void:
	for slide: float in [14.0, 25.0, 38.0] as Array[float]:
		await _setup(SettingsData.Hands.LEFT, true)
		_dummy(Vector3(0, 3, -14)).health = 1000000.0
		var palm: Vector2 = Vector2(1000, 600)
		_finger(1, palm, true)
		for i: int in 90:
			_drag(1, palm, palm + Vector2(0, slide * i / 89.0))
			await _ticks(1)
		_finger(0, CENTER, true)
		_drag(0, CENTER, CENTER + Vector2(50, 0))
		await _ticks(2)
		check_near(_player.intent.move.x, 50.0 / 95.0, 0.02, "%s: the thumb is in charge" % slide)
		_drag(0, CENTER, CENTER + Vector2(95, 0))
		await _ticks(5)
		_finger(0, CENTER, false)
		for i: int in 20:
			_drag(1, palm, palm + Vector2(0, slide + i % 3))
			await _ticks(1)
		check(_player.intent.move.length() > 0.9, "%s: they go on" % slide)
		await _ticks(40)
		check_eq(_player.intent.move, Vector2.ZERO, "%s: and stop" % slide)
		_teardown()


# ---- Launching by itself

func test_it_launches_by_itself_at_what_is_in_sight() -> void:
	for hands: int in SettingsData.Hands.values() as Array[int]:
		await _setup(hands, true, true)
		var ticks: Array[int] = []
		_vortex.launched.connect(func(_piece: Debris) -> void: ticks.append(Engine.get_physics_frames()))
		for i: int in 6:
			_give(Debris.Kind.BARREL)
		await _ticks(30)
		check_eq(ticks.size(), 0, "at nothing")
		var start: int = Engine.get_physics_frames()
		var enemy: Enemy = _dummy(Vector3(0, 3, -14))
		enemy.health = 10000.0
		await _ticks(100)
		check(ticks.size() >= 4, "%d: at the enemy: %d" % [hands, ticks.size()])
		if ticks.size() < 2:
			_teardown()
			continue
		check(ticks[0] - start >= 15, "as soon as a person: %d" % (ticks[0] - start))
		for i: int in range(1, ticks.size()):
			check(ticks[i] - ticks[i - 1] >= 12, "at the pace of a person: %d" % (ticks[i] - ticks[i - 1]))
		_teardown()


## It is what stops a shot. Launching it is up to the player.
func test_it_keeps_the_last_piece() -> void:
	for volley: int in [1, 2] as Array[int]:
		for pieces: int in [1, 2, 3, 6] as Array[int]:
			await _setup(SettingsData.Hands.LEFT, true, true)
			_vortex.model.launch_count = volley
			_dummy(Vector3(0, 3, -14)).health = 1000000.0
			for i: int in pieces:
				_give(Debris.Kind.CARGO if pieces > 3 else Debris.Kind.CRATE)
			await _ticks(400)
			var left: int = _vortex.model.item_ids().size()
			var least: int = pieces
			while least > volley:
				least -= volley
			check_eq(left, least, "%d pieces, %d at a time" % [pieces, volley])
			_finger(0, CENTER, true)
			_finger(0, CENTER, false)
			await _ticks(2)
			check_eq(_vortex.model.item_ids().size(), 0, "the player does launch it")
			_teardown()


## In the middle of a series, what comes in goes out, without filling up again first.
func test_it_goes_on_as_soon_as_there_is_enough() -> void:
	await _setup(SettingsData.Hands.LEFT, true, true)
	_vortex.model.launch_count = 2
	_dummy(Vector3(0, 3, -14)).health = 1000000.0
	for kind: Debris.Kind in [Debris.Kind.CRATE, Debris.Kind.CRATE, Debris.Kind.CARGO, Debris.Kind.CARGO] as Array[Debris.Kind]:
		_give(kind)
	await _ticks(60)
	check_eq(_vortex.model.item_ids().size(), 2, "the heavy ones, and it waits")
	_give(Debris.Kind.CRATE)
	await _ticks(30)
	check_eq(_vortex.model.item_ids().size(), 1, "at once")
	_teardown()


## And once it is down to the last one, the series is over: it fills up again first.
func test_it_does_not_launch_one_by_one_what_comes_in() -> void:
	await _setup(SettingsData.Hands.LEFT, true, true)
	_dummy(Vector3(0, 3, -14)).health = 1000000.0
	_give(Debris.Kind.CRATE)
	while _vortex.model.load_mass() < _vortex.model.capacity * Assist.LAUNCH_LOAD:
		_give(Debris.Kind.CARGO)
	await _ticks(110)
	check_eq(_vortex.model.item_ids().size(), 1, "a series")
	_give(Debris.Kind.CRATE)
	await _ticks(60)
	check_eq(_vortex.model.item_ids().size(), 2, "too little to begin another")
	await _ticks(90)
	check_eq(_vortex.model.item_ids().size(), 1, "unless there is no more to be had")
	_teardown()


func test_it_does_not_launch_when_it_makes_no_sense() -> void:
	await _setup(SettingsData.Hands.LEFT, true, true)
	var launched: Array[int] = [0]
	_vortex.launched.connect(func(_piece: Debris) -> void: launched[0] += 1)
	for i: int in 6:
		_give(Debris.Kind.BARREL)
	# Behind a box of the arena.
	_player.teleport(Vector3(-10, 0, 17))
	_dummy(Vector3(-10, 0.6, 4))
	await _ticks(120)
	check_eq(launched[0], 0, "something in between")
	_session.clear_enemies()
	_player.teleport(Vector3.ZERO)
	# Someone who is not an enemy, at least yet.
	var friend: Enemy = _dummy(Vector3(5, 3, -13))
	friend.is_hostile = false
	await _ticks(200)
	check_eq(launched[0], 0, "not at one that is not hostile")
	check(not _assist().is_valid_target(friend), "it is no target")
	check(_angle_to(friend) < deg_to_rad(5.0), "but it is looked at")
	var foe: Enemy = _dummy(Vector3(-14, 3, 6))
	await _ticks(100)
	check(_assist().is_valid_target(foe) and _angle_to(foe) < deg_to_rad(8.0), "a hostile one comes first")
	_session.clear_enemies()
	friend = _dummy(Vector3(0, 3, -13))
	friend.is_hostile = false
	await _ticks(60)
	launched[0] = 0
	_finger(0, CENTER, true)
	_finger(0, CENTER, false)
	await _ticks(2)
	check_eq(launched[0], 1, "unless the player does it")
	_teardown()


func test_the_guardian_only_while_it_can_be_hurt() -> void:
	await _setup(SettingsData.Hands.LEFT, true, true)
	var guardian: Guardian = _session.spawn_enemy(&"guardian") as Guardian
	guardian.can_fire = false
	var launched: Array[int] = [0]
	_vortex.launched.connect(func(_piece: Debris) -> void: launched[0] += 1)
	for i: int in 6:
		_give(Debris.Kind.BARREL)
	await _ticks(150)
	check_eq(launched[0], 0, "not at its armor")
	guardian.call("_enter", Guardian.State.VENTING)
	await _ticks(100)
	check(launched[0] >= 2, "at its cannons: %d" % launched[0])
	check(_player.aim_direction().angle_to(CameraRig.aim_origin(_player).direction_to(guardian.aim_node().global_position))
			< deg_to_rad(5.0), "where the view goes")
	_teardown()


# ---- By keyboard

func test_each_hand_has_its_keys() -> void:
	var sets: Dictionary[int, Array] = {
		SettingsData.Hands.LEFT: [KEY_W, KEY_D, KEY_SPACE, KEY_ESCAPE],
		SettingsData.Hands.RIGHT: [KEY_UP, KEY_RIGHT, KEY_ENTER, KEY_BACKSPACE],
		SettingsData.Hands.KEYS: [KEY_UP, KEY_D, KEY_SPACE, KEY_ESCAPE],
	}
	for hands: int in sets:
		await _setup(hands, false)
		var keys: Array = sets[hands]
		check_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE, "the mouse is free")
		_key(keys[0], true)
		await _ticks(3)
		check(_player.intent.move.is_equal_approx(Vector2(0, 1)), "ahead")
		_key(keys[0], false)
		_key(keys[1], true)
		await _ticks(3)
		check_near(_player.intent.move.length(), 1.0, 0.001, "aside")
		_key(keys[1], false)
		_give(Debris.Kind.CARGO)
		var launched: Array[int] = [0]
		_vortex.launched.connect(func(_piece: Debris) -> void: launched[0] += 1)
		_key(keys[2], true)
		_key(keys[2], false)
		await _ticks(2)
		check_eq(launched[0], 1, "launches")
		var motion: InputEventMouseMotion = InputEventMouseMotion.new()
		motion.screen_relative = Vector2(300, 0)
		var yaw: float = _player.look_yaw
		tree.root.push_input(motion)
		await _ticks(2)
		check_near(_player.look_yaw, yaw, 0.03, "the mouse does nothing")
		_key(keys[3], true)
		_key(keys[3], false)
		check(tree.paused, "the pause is close")
		await _ticks(30)
		# Down and up in the menu, and out.
		_key(KEY_S if hands == SettingsData.Hands.LEFT else KEY_DOWN, true)
		_key(KEY_S if hands == SettingsData.Hands.LEFT else KEY_DOWN, false)
		await _ticks(1)
		var pause: PauseMenu = _main.get_node("UI/PauseMenu")
		check(pause.buttons[1].has_focus(), "the menus too")
		_key(keys[0], true)
		_key(keys[0], false)
		await _ticks(1)
		_key(keys[2], true)
		_key(keys[2], false)
		await _ticks(1)
		check(not tree.paused, "and back")
		check_eq(launched[0], 1, "without launching")
		_teardown()


func test_the_keys_of_the_right_hand_are_only_for_it() -> void:
	await _setup(SettingsData.Hands.BOTH, false)
	for key: Key in [KEY_BACKSPACE, KEY_DELETE] as Array[Key]:
		_key(key, true)
		_key(key, false)
		check(not tree.paused, "nothing, as in 0.2.0")
	_key(KEY_UP, true)
	_key(KEY_SPACE, true)
	_key(KEY_ENTER, true)
	await _ticks(3)
	check(_player.intent.move == Vector2.ZERO and not _player.intent.launch and not _player.intent.absorb, "nor these")
	for key: Key in [KEY_UP, KEY_SPACE, KEY_ENTER] as Array[Key]:
		_key(key, false)
	Settings.data.hands = SettingsData.Hands.RIGHT
	Settings.apply()
	_main.call("start_campaign")
	await _until(func() -> bool: return _campaign.box.visible, 900)
	await _ticks(60)
	var button: NeonButton = _campaign.box.get("_skip")
	check(button.text.contains("[Supr]"), "it says which: %s" % button.text)
	_key(KEY_DELETE, true)
	_key(KEY_DELETE, false)
	check_eq(_campaign.model.current()["id"], &"hello", "skipped")
	_teardown()


func test_the_other_stick_does_nothing_with_one_hand() -> void:
	for hands: int in [SettingsData.Hands.BOTH, SettingsData.Hands.RIGHT] as Array[int]:
		await _setup(hands, false)
		var stick: InputEventJoypadMotion = InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_RIGHT_X
		stick.axis_value = 1.0
		_send(stick)
		await _ticks(20)
		check_eq(absf(_player.look_yaw) > 0.1, hands == SettingsData.Hands.BOTH, "%d: %.2f" % [hands, _player.look_yaw])
		stick = stick.duplicate()
		stick.axis_value = 0.0
		_send(stick)
		_teardown()


# ---- With both hands nothing changes

func test_with_the_default_settings_the_game_does_nothing_by_itself() -> void:
	for is_touch: bool in [false, true] as Array[bool]:
		await _setup(SettingsData.Hands.BOTH, is_touch)
		_dummy(Vector3(8, 3, 6))
		for i: int in 4:
			_give(Debris.Kind.CARGO)
		var loose: Debris = Debris.create(Debris.Kind.CRATE)
		loose.position = Vector3(4, 1, 0)
		_main.get_node("World/DebrisSpawner").add_child(loose)
		var turned: float = 0.0
		for i: int in 200:
			await _ticks(1)
			turned += _player.intent.look.length()
			check(not _player.intent.absorb and not _player.intent.launch and _player.intent.move == Vector2.ZERO, "still")
		check_eq(turned, 0.0, "the view too")
		if not is_touch:
			check_eq((_input() as DesktopInput).captures_mouse, true, "the mouse aims")
		_teardown()


# ---- Changing it in the middle

## Without a pause in between, which lets go of everything by itself.
func test_a_change_of_controls_lets_go_of_everything() -> void:
	await _setup(SettingsData.Hands.LEFT, true)
	for change: Array in [[&"auto_launch", true], [&"swap_sides", true], [&"button_scale", 1.2], [&"hands", 2]]:
		_finger(0, CENTER, true)
		_drag(0, CENTER, CENTER + Vector2(95, 0))
		await _ticks(3)
		check(_player.intent.move != Vector2.ZERO, "walking")
		Settings.data.set(change[0], change[1])
		Settings.apply()
		await _ticks(1)
		check_eq(_player.intent.move, Vector2.ZERO, "%s" % change[0])
		_finger(0, CENTER, false)
	# But the volume has nothing to do with it.
	_finger(0, CENTER, true)
	_drag(0, CENTER, CENTER + Vector2(95, 0))
	await _ticks(3)
	Settings.data.volume = 0.5
	Settings.apply()
	await _ticks(1)
	check(_player.intent.move != Vector2.ZERO, "still walking")
	_teardown()


func test_it_changes_in_the_pause_at_once() -> void:
	await _setup(SettingsData.Hands.BOTH, true)
	var touch: TouchInput = _input() as TouchInput
	var enemy: Enemy = _dummy(Vector3(3, 3, 12))
	_finger(0, Vector2(200, 500), true)
	_drag(0, Vector2(200, 500), Vector2(200, 380))
	_finger(1, touch.absorb_center, true)
	await _ticks(5)
	check(_player.intent.move.y > 0.9 and _player.intent.absorb, "running and absorbing")
	for hands: int in [SettingsData.Hands.LEFT, SettingsData.Hands.RIGHT, SettingsData.Hands.BOTH] as Array[int]:
		_session.set_paused(true)
		var pause: PauseMenu = _main.get_node("UI/PauseMenu")
		pause.call("_open_settings")
		pause.settings_menu.controls_button.pressed.emit()
		pause.settings_menu.controls_menu.hands_button.pressed.emit()
		check_eq(Settings.data.hands, hands, "the next one")
		_main.call("_go_back")
		_main.call("_go_back")
		_main.call("_go_back")
		check(not tree.paused, "back in the fight")
		check_eq(_hud.pause_button.global_position.x < _hud.size.x / 2.0, hands == SettingsData.Hands.LEFT, "the pause changes sides")
		await _ticks(1)
		# The fingers never left the screen.
		_drag(0, Vector2(200, 380), Vector2(200, 370))
		await _ticks(1)
		check(_player.intent.move == Vector2.ZERO and not _player.intent.launch, "nothing held")
		_finger(0, Vector2(200, 370), false)
		_finger(1, touch.absorb_center, false)
		await _ticks(150)
		if hands != SettingsData.Hands.BOTH:
			check(_angle_to(enemy) < deg_to_rad(5.0), "the view already turns")
		_finger(0, Vector2(200, 500), true)
		_drag(0, Vector2(200, 500), Vector2(200, 380))
		await _ticks(5)
		check(_player.intent.move.length() > 0.9, "and a new finger works")
		_finger(1, touch.absorb_center, true)
	_teardown()


# ---- The screens

func test_it_asks_once_before_the_first_game() -> void:
	# The keys of each hand, and a finger.
	for how: Array in [[SettingsData.Hands.LEFT, KEY_S, KEY_SPACE], [SettingsData.Hands.RIGHT, KEY_DOWN, KEY_ENTER],
			[SettingsData.Hands.KEYS, KEY_DOWN, KEY_SPACE], [SettingsData.Hands.RIGHT]]:
		await _load(SettingsData.new(), how.size() == 1)
		await _ticks(40)
		var menu: MainMenu = _main.get("menu")
		var hands: HandsMenu = menu.get("_hands")
		var notice: NoticeMenu = menu.get("_notice")
		check(menu.visible and not hands.visible and not notice.visible, "first, the menu")
		if how.size() == 1:
			await _tap((menu.get("_new") as Control).get_global_rect().get_center())
		else:
			_key(how[2], true)
			_key(how[2], false)
		check(notice.visible and _main.get("mode") == 0, "what it may do to them")
		_main.call("_go_back")
		check(not notice.visible and menu.visible and not Settings.data.notice_read, "it will be shown again")
		menu.call("_start", menu.new_pressed)
		await _ticks(40)
		if how.size() == 1:
			await _tap(notice.normal_button.get_global_rect().get_center())
		else:
			_key(how[1], true)
			_key(how[1], false)
			await _ticks(1)
			_key(how[2], true)
			_key(how[2], false)
		check(Settings.data.notice_read and not Settings.data.comfort and not notice.visible, "read")
		check(hands.visible and _main.get("mode") == 0, "it asks")
		_main.call("_go_back")
		check(not hands.visible and menu.visible and not Settings.data.hands_asked, "without an answer, back")
		menu.call("_start", menu.new_pressed)
		await _ticks(40)
		if how.size() == 1:
			await _tap(hands.answer_button(how[0]).get_global_rect().get_center())
		else:
			# In the order in which they are seen.
			for i: int in [SettingsData.Hands.BOTH, SettingsData.Hands.KEYS, SettingsData.Hands.LEFT, SettingsData.Hands.RIGHT].find(how[0]):
				_key(how[1], true)
				_key(how[1], false)
				await _ticks(1)
			_key(how[2], true)
			_key(how[2], false)
		check_eq(Settings.data.hands, how[0], "answered")
		check(Settings.data.hands_asked, "for good")
		var difficulty: DifficultyMenu = menu.get("_difficulty")
		check(difficulty.visible and _main.get("mode") == 0, "and how hard it should be")
		await _ticks(40)
		if how.size() == 1:
			await _tap(difficulty.buttons[2].get_global_rect().get_center())
		else:
			_key(how[2], true)
			_key(how[2], false)
		check_eq(_main.get("mode"), 2, "and the story begins")
		check(_input().is_one_handed, "it already counts")
		_main.call("go_to_menu")
		await _ticks(40)
		menu.call("_start", menu.endless_pressed)
		check(not hands.visible and difficulty.visible, "it does not ask again, in any mode")
		_teardown()


func test_it_asks_about_the_vibration_in_the_same_screen() -> void:
	var samples: Array[int] = []
	var real: Callable = ControlsMenu.vibrate
	ControlsMenu.vibrate = func(milliseconds: int) -> void: samples.append(milliseconds)
	await _load(SettingsData.from_dict({"notice_read": true}), true)
	var menu: MainMenu = _main.get("menu")
	menu.call("_start", menu.new_pressed)
	await _ticks(40)
	var hands: HandsMenu = menu.get("_hands")
	var row: Rect2 = hands.vibration_button.get_global_rect()
	check(hands.vibration_button.is_visible_in_tree() and row.end.y <= hands.answer_button(SettingsData.Hands.BOTH).get_global_rect().position.y, "before the hands")
	# From either end of the row.
	await _tap(row.position + Vector2(30, 40))
	check(Settings.data.vibration, "SÍ")
	check_eq(samples, [60] as Array[int], "with a sample")
	await _tap(row.end - Vector2(30, 40))
	check(not Settings.data.vibration, "NO")
	check_eq(samples.size(), 1, "which stays still")
	check(hands.visible and not Settings.data.hands_asked, "still asking")
	await _tap(row.get_center())
	check(not Settings.data.auto_launch, "it does not launch by itself")
	await _tap(hands.launch_button.get_global_rect().get_center())
	check(Settings.data.auto_launch and not Settings.data.hands_asked, "but it can, and it still asks")
	await _tap(hands.answer_button(SettingsData.Hands.LEFT).get_global_rect().get_center())
	check(Settings.data.vibration and Settings.data.auto_launch and Settings.data.hands == SettingsData.Hands.LEFT, "all the answers")
	check(_input().assist.auto_launch, "it already counts")
	var controls: ControlsMenu = menu.settings_menu.controls_menu
	samples.clear()
	controls.vibration_button.pressed.emit()
	check(not Settings.data.vibration and samples.is_empty(), "and it can be changed")
	controls.vibration_button.pressed.emit()
	check(Settings.data.vibration and samples == ([60] as Array[int]), "back")
	_teardown()
	await _load(SettingsData.from_dict({"notice_read": true}), false)
	menu = _main.get("menu")
	menu.call("_start", menu.new_pressed)
	hands = menu.get("_hands")
	check(hands.visible and not hands.vibration_button.visible, "not on a computer")
	check(hands.launch_button.visible and hands.answer_button(SettingsData.Hands.KEYS).visible, "which has its own")
	_teardown()
	ControlsMenu.vibrate = real


## With the arrows and with WASD, from whatever has the focus when it opens.
func test_every_button_is_reached_by_keys() -> void:
	for hands: int in SettingsData.Hands.values() as Array[int]:
		await _setup(hands, false)
		var menu: MainMenu = _main.get("menu")
		var pause: PauseMenu = _main.get_node("UI/PauseMenu")
		var settings: SettingsMenu = menu.settings_menu
		_session.set_physics_process(false)
		_main.call("go_to_menu")
		for is_open: bool in [false, true] as Array[bool]:
			for progress: String in ["", "Capítulo 1"] as Array[String]:
				menu.describe(progress, is_open, 0)
				menu.open()
				await _reach(menu, "infinito %s, continuar '%s'" % [is_open, progress])
		for opener: Array in [[menu.get("_notice"), menu], [menu.get("_hands"), menu], [menu.get("_difficulty"), menu], [menu.get("_confirm"), menu], [menu.credits, menu], [settings, menu],
				[settings.controls_menu, settings], [settings.comfort_menu, settings]]:
			(opener[1] as HubMenu).open_submenu(opener[0])
			for is_touch: bool in [false, true] as Array[bool]:
				ControlsMenu.has_touch = is_touch
				(opener[0] as Menu).open()
				await _reach(opener[0], "touch %s" % is_touch)
			ControlsMenu.has_touch = false
			if opener[0] != settings:
				(opener[0] as Menu).go_back()
		menu.close()
		pause.describe("", true, true)
		pause.open()
		await _reach(pause)
		pause.close()
		var over: Menu = _main.get_node("UI/GameOver")
		over.open()
		await _reach(over)
		(over as GameOver).offer_easier()
		await _reach(over, "with the easier one")
		over.close()
		_campaign.upgrade_menu.present([&"capacity", &"blast", &"repair"] as Array[StringName], UpgradeModel.new(), [])
		await _reach(_campaign.upgrade_menu)
		_campaign.upgrade_menu.close()
		var choice: Dictionary = {}
		for step: Dictionary in _campaign.model.story.steps:
			if step["type"] == &"choice":
				choice = step
		_campaign.choice_menu.present(choice["prompt"], choice["options"])
		await _reach(_campaign.choice_menu)
		_campaign.choice_menu.buttons[2].pressed.emit()
		await _reach(_campaign.choice_menu, "confirming")
		for step: Dictionary in _campaign.model.story.steps:
			if step["type"] == &"ask":
				_campaign.choice_menu.present(step["prompt"], step["options"], false)
				await _reach(_campaign.choice_menu, step["id"])
		_teardown()


## Follows the focus with real keys, from one to the next, until there is nothing new.
func _reach(menu: Menu, note: String = "") -> void:
	await _ticks(30)
	var wanted: Array[Control] = []
	for node: Node in menu.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if control.is_visible_in_tree() and control.focus_mode == Control.FOCUS_ALL and (control is NeonSlider or control is NeonButton):
			wanted.append(control)
	check(not wanted.is_empty(), "%s has buttons" % menu.name)
	for keys: Array in [[KEY_W, KEY_A, KEY_S, KEY_D], [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]]:
		var first: Control = tree.root.gui_get_focus_owner()
		var pending: Array[Control] = [first]
		var seen: Array[Control] = [first]
		while not pending.is_empty():
			var from: Control = pending.pop_back()
			for key: Key in keys:
				from.grab_focus()
				_key(key, true)
				_key(key, false)
				var next: Control = tree.root.gui_get_focus_owner()
				if next not in seen:
					seen.append(next)
					pending.append(next)
		for control: Control in wanted:
			check(control in seen, "%s %s: %s cannot be reached" % [(menu.get_script() as Script).get_global_name(), note,
					(control as NeonButton).text if control is NeonButton else "slider"])
		first.grab_focus()


func test_the_new_screens_fit() -> void:
	for is_touch: bool in [true, false] as Array[bool]:
		for hands: int in SettingsData.Hands.values() as Array[int]:
			await _setup(hands, is_touch)
			tree.root.size = Vector2i(1280, 720)
			var menu: MainMenu = _main.get("menu")
			menu.show()
			for screen: Menu in [menu.get("_notice"), menu.get("_hands"), menu.get("_difficulty"), menu.settings_menu.controls_menu,
					menu.settings_menu.comfort_menu] as Array[Menu]:
				if screen is OptionsMenu:
					menu.settings_menu.show()
					menu.settings_menu.panel.hide()
				screen.open()
				var safe: Rect2 = Rect2(90, 20, 1100, 670)
				screen.area.apply(safe)
				await _frames(4)
				for node: Node in screen.area.find_children("*", "Control", true, false):
					var control: Control = node as Control
					if not control.is_visible_in_tree() or not (control is Label or control is NeonButton or control is NeonSlider):
						continue
					check(safe.grow(0.5).encloses(control.get_global_rect()), "%s, touch %s, hands %d: %s" % [
							screen.get_script().get_global_name(), is_touch, hands, control.get_global_rect()])
					if not control is Label:
						check(control.size.y >= NeonTheme.TOUCH_SIZE, "large enough")
				if screen is HandsMenu:
					var question: HandsMenu = screen as HandsMenu
					check_eq(question.vibration_button.visible, is_touch, "the vibration")
					check(question.launch_button.visible, "launching by itself")
					check_eq(question.answer_button(SettingsData.Hands.KEYS).visible, not is_touch, "only keys, where there are")
				if not screen is OptionsMenu:
					for button: NeonButton in screen.buttons:
						if not button.visible:
							continue
						var rect: Rect2 = button.get_global_rect()
						check(rect.position.x < safe.position.x + 160.0 and rect.end.x > safe.end.x - 160.0, "within reach of any thumb")
				elif screen is ControlsMenu:
					var controls: ControlsMenu = screen as ControlsMenu
					var is_both: bool = hands == SettingsData.Hands.BOTH
					check_eq(controls.size_slider.is_visible_in_tree(), is_touch and is_both, "the size")
					check_eq(controls.sides_button.is_visible_in_tree(), is_touch and is_both, "the sides")
					check_eq(controls.vibration_button.is_visible_in_tree(), is_touch, "the vibration")
					check_eq(controls.sensitivity_slider.is_visible_in_tree(), is_both, "the sensitivity")
				screen.close()
			_teardown()


func test_the_pause_and_the_skip_go_with_the_hand() -> void:
	for hands: int in SettingsData.Hands.values() as Array[int]:
		await _setup(hands, true)
		var safe: Rect2 = Rect2(90, 20, 1100, 670)
		tree.root.size = Vector2i(1280, 720)
		(_hud.get("_area") as SafeArea).apply(safe)
		_hud.barks.say(&"eco", "Una frase bastante larga, de las que llegan a ocupar dos renglones enteros.")
		_hud.objective.present("Un objetivo", "Una pista de las largas, que ocupa dos renglones")
		await _frames(4)
		var is_left: bool = hands == SettingsData.Hands.LEFT
		var pause: Rect2 = _hud.pause_button.get_global_rect()
		check(safe.encloses(pause), "inside")
		check_eq(pause.position.x < 640.0, is_left, "on the side of the hand")
		for other: Control in [_hud.barks, _hud.objective] as Array[Control]:
			check(not pause.intersects(other.get_global_rect()), "%d: clear of the texts" % hands)
		var x: float = safe.end.x - Hud.MARGIN - Hud.BAR_SIZE.x if is_left else safe.position.x + Hud.MARGIN
		check(not pause.intersects(Rect2(x - 12.0, safe.position.y, Hud.BAR_SIZE.x + 24.0, 130.0)), "%d: clear of the health" % hands)
		check_eq((_hud.get("_health") as Label).horizontal_alignment,
				HORIZONTAL_ALIGNMENT_RIGHT if is_left else HORIZONTAL_ALIGNMENT_LEFT)
		var box: DialogueBox = _campaign.box
		box.show_line({"speaker": &"eco", "text": "Hola"})
		(box.get("_area") as SafeArea).apply(safe)
		await _frames(3)
		var skip: Rect2 = (box.get("_skip") as Control).get_global_rect()
		check(safe.encloses(skip), "SALTAR, inside")
		check_eq(skip.position.x < 640.0, is_left, "SALTAR, on its side")
		_teardown()


## Also with a notch in each side, or in both, in the narrowest screen.
func test_what_is_said_leaves_the_health_in_sight() -> void:
	for hands: int in SettingsData.Hands.values() as Array[int]:
		for is_touch: bool in [true, false] as Array[bool]:
			await _setup(hands, is_touch)
			tree.root.size = Vector2i(1280, 720)
			for safe: Rect2 in [Rect2(0, 0, 1280, 720), Rect2(100, 0, 1180, 720), Rect2(0, 0, 1180, 720),
					Rect2(100, 0, 1080, 720)] as Array[Rect2]:
				(_hud.get("_area") as SafeArea).apply(safe)
				_hud.barks.interrupt(&"eco", "Cuando sospechaste, me lo dijiste. Si ahora pasa algo malo, dímelo también.")
				await _frames(4)
				var name: String = "hands %d, touch %s, %s" % [hands, is_touch, safe]
				var box: Rect2 = _hud.barks.get_global_rect()
				var is_left: bool = hands == SettingsData.Hands.LEFT
				var x: float = safe.end.x - Hud.MARGIN - Hud.BAR_SIZE.x if is_left else safe.position.x + Hud.MARGIN
				check(not box.intersects(Rect2(x - 12.0, safe.position.y, Hud.BAR_SIZE.x + 24.0, 130.0)), "%s: over the health, %s" % [name, box])
				check(not is_touch or not box.intersects(_hud.pause_button.get_global_rect()), "%s: over the pause, %s" % [name, box])
				check(safe.encloses(box), "%s: inside" % name)
				check_eq((_hud.barks.get("_text") as Label).get_line_count(), 2, name)
			(_hud.get("_area") as SafeArea).apply(Rect2(0, 0, 1280, 720))
			await _frames(4)
			check_near(_hud.barks.get_global_rect().get_center().x, 640.0, 1.0, "in the middle if there is room")
			_teardown()


func test_the_objective_leaves_room_for_swapped_buttons() -> void:
	await _setup(SettingsData.Hands.BOTH, true)
	tree.root.size = Vector2i(1280, 720)
	Settings.data.swap_sides = true
	Settings.data.button_scale = 1.5
	Settings.apply()
	_hud.objective.present("Un objetivo", "Una pista de las largas, que ocupa dos renglones")
	await _frames(4)
	var touch: TouchInput = _input() as TouchInput
	touch.set_area(Vector2(1280, 720), Rect2(0, 0, 1280, 720))
	var panel: Rect2 = _hud.objective.get_global_rect()
	check(not panel.has_point(touch.launch_center) and panel.position.x > 640.0, "on the other side: %s" % panel)
	check(not panel.intersects(_hud.pause_button.get_global_rect()), "under the pause")
	_teardown()


# ---- The training

func test_the_training_with_one_finger() -> void:
	await _setup(SettingsData.Hands.LEFT, true)
	await _train(SettingsData.Hands.LEFT, true)
	_teardown()


func test_a_full_glove_is_enough_for_the_training() -> void:
	await _setup(SettingsData.Hands.LEFT, true)
	var tutorial: Tutorial = _campaign.tutorial
	tutorial.play([{"id": &"absorb", "amount": 50, "intro": "", "text": "", "touch": "", "desktop": "", "one_hand": "", "done": ""}])
	_give(Debris.Kind.CARGO)
	await _ticks(2)
	check_eq(tutorial.goal(), &"absorb", "not yet")
	while not Assist.is_full(_vortex.model):
		_give(Debris.Kind.CARGO)
	await _ticks(2)
	check_eq(tutorial.goal(), &"", "done")
	tutorial.stop()
	_teardown()


func test_the_training_with_the_keys_of_one_hand() -> void:
	for hands: int in [SettingsData.Hands.LEFT, SettingsData.Hands.RIGHT] as Array[int]:
		await _setup(hands, false)
		await _train(hands, false)
		_teardown()


## Walks around and launches now and then, as someone who does what it says.
func _train(hands: int, is_touch: bool) -> void:
	_main.call("_start", 2)
	_session.is_endless = false
	_session.set_physics_process(true)
	_main.get_node("World/DebrisSpawner").set_physics_process(true)
	_campaign.model.restore({})
	while _campaign.model.current()["id"] != &"training":
		_campaign.model.advance()
	_campaign.set("_is_active", true)
	_session.go_to(&"dock")
	_session.restart()
	_campaign.call("_enter")
	var ways: Array = [KEY_W, KEY_D, KEY_S, KEY_A] if hands == SettingsData.Hands.LEFT else [KEY_UP, KEY_RIGHT, KEY_DOWN, KEY_LEFT]
	var held: int = -1
	var seen: Array[StringName] = []
	for i: int in 60 * 100:
		if not _campaign.tutorial.is_active():
			break
		var goal: StringName = _campaign.tutorial.goal()
		if goal != &"" and goal not in seen:
			seen.append(goal)
			var data: Dictionary = (_campaign.model.current()["goals"] as Array)[seen.size() - 1]
			check_eq((_hud.objective.get("_hint") as Label).text, DialogueScript.hint(data, "one_finger" if is_touch
					else "keys_left" if hands == SettingsData.Hands.LEFT else "keys_right"))
			check(goal != &"absorb" or _vortex.model.load_mass() == 0.0, "nothing is absorbed before its time")
		var wants_launch: bool = goal == &"launch" and _vortex.model.load_mass() > 0.0
		if i % 70 == 0 and not wants_launch:
			var way: int = (i / 70) % 4
			if is_touch:
				_finger(0, CENTER, true)
				_drag(0, CENTER, CENTER + Vector2.UP.rotated(way * PI / 2.0) * 95.0)
			else:
				_key(ways[way], true)
				held = way
		elif i % 70 == 50:
			if is_touch:
				_finger(0, CENTER, false)
			elif held >= 0:
				_key(ways[held], false)
		elif i % 70 == 60 and wants_launch:
			if is_touch:
				_finger(0, CENTER, true)
				_finger(0, CENTER, false)
			else:
				var key: Key = KEY_SPACE if hands == SettingsData.Hands.LEFT else KEY_ENTER
				_key(key, true)
				_key(key, false)
		await _ticks(1)
	check_eq(seen, [&"move", &"look", &"absorb", &"shield", &"launch"] as Array[StringName], "every goal")
	check(not _campaign.tutorial.is_active(), "to the end")
	for key: Key in ways:
		_key(key, false)


## How much the view turned in each of so many ticks.
func _turns(ticks: int) -> Array[float]:
	var turns: Array[float] = []
	for i: int in ticks:
		var before: float = _player.look_yaw
		await _ticks(1)
		turns.append(absf(angle_difference(before, _player.look_yaw)))
	return turns


func _sum(turns: Array[float]) -> float:
	return turns.reduce(func(sum: float, turn: float) -> float: return sum + turn, 0.0)


func _is_beside(node: Node3D, distance: float) -> bool:
	var way: Vector3 = node.global_position - _player.global_position
	return Vector2(way.x, way.z).length() < distance


func _input() -> InputSource:
	return _main.get("_input_source")


func _assist() -> Assist:
	return _input().assist


## One that neither moves nor shoots.
func _dummy(at: Vector3) -> Enemy:
	var enemy: Enemy = _session.spawn_drone(at)
	enemy.set_physics_process(false)
	return enemy


func _angle_to(enemy: Enemy) -> float:
	return _player.aim_direction().angle_to(CameraRig.aim_origin(_player).direction_to(enemy.aim_node().global_position))


func _give(kind: Debris.Kind) -> void:
	var piece: Debris = Debris.create(kind)
	piece.position = _player.vortex_center() + Vector3(0, 0, -2)
	_main.get_node("World/DebrisSpawner").add_child(piece)
	_vortex.call("_capture", piece)


func _load(data: SettingsData, is_touch: bool) -> void:
	_settings_path = Settings.path
	_settings_data = Settings.data
	Settings.path = "user://test_one_hand_settings_%d.cfg" % OS.get_process_id()
	Settings.data = data
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("uses_touch", is_touch)
	_main.set("campaign_path", _path)
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_campaign = _main.get("campaign")
	_hud = _main.get_node("UI/Hud")
	_session.record_path = "user://test_one_hand_record_%d.cfg" % OS.get_process_id()
	tree.root.add_child(_main)
	await _until(func() -> bool: return _main.get("is_loaded"), 60)


## In the endless mode, in an open room, without any enemy nor debris.
func _setup(hands: int, is_touch: bool, auto_launch: bool = false) -> void:
	var data: SettingsData = SettingsData.new()
	data.hands = hands
	data.hands_asked = true
	data.notice_read = true
	data.auto_launch = auto_launch
	await _load(data, is_touch)
	_main.call("start_endless")
	Arena.enter(_session)
	_session.set_physics_process(false)
	var spawner: DebrisSpawner = _main.get_node("World/DebrisSpawner")
	spawner.set_physics_process(false)
	for piece: Debris in Debris.active.duplicate() as Array[Debris]:
		piece.free()
	_session.place_player()
	_player.teleport(Vector3.ZERO)
	_player.look_yaw = 0.0
	await _ticks(3)


func _teardown() -> void:
	# A finger is a button of the mouse too, for the engine.
	for index: int in 3:
		_finger(index, CENTER, false)
	tree.paused = false
	_main.free()
	tree.root.size = _window
	Settings.data = _settings_data
	Settings.apply()
	Settings.set_process(false)
	DesktopInput.map_keys(_settings_data.hands)
	for path: String in [Settings.path, _path, "user://test_one_hand_record_%d.cfg" % OS.get_process_id()] as Array[String]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	Settings.path = _settings_path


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


func _tap(at: Vector2) -> void:
	_finger(0, at, true)
	await tree.process_frame
	_finger(0, at, false)
	await tree.process_frame


func _finger(index: int, at: Vector2, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = tree.root.get_final_transform() * at
	event.pressed = pressed
	_send(event)


func _drag(index: int, from: Vector2, to: Vector2) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = index
	event.position = tree.root.get_final_transform() * to
	event.relative = to - from
	_send(event)


func _key(key: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	_send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
