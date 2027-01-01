extends TestCase
## Where the enemies of the endless mode come from, and how fair that is.

const RECORD_PATH: String = "user://test_arrivals_%d.cfg"

var _main: Node
var _session: GameSession
var _player: Player
var _settings: SettingsData


func test_they_come_from_everywhere() -> void:
	for level: StringName in [&"reactor", &"cargo_deck", &"hangar", &"yard"] as Array[StringName]:
		await _setup(level)
		var shares: Array[int] = [0, 0, 0]
		var heights: Array[float] = []
		var last: Vector3 = Vector3.INF
		for i: int in 120:
			var enemy: Enemy = _session.spawn_enemy([&"drone", &"walker", &"hunter", &"gnat"][i % 4])
			var at: Vector3 = enemy.position
			var angle: float = rad_to_deg(Arrivals.angle_from(_player, at))
			shares[0 if angle <= 52.0 else 1 if angle <= 120.0 else 2] += 1
			heights.append(at.y)
			var to: float = Vector2(at.x - _player.position.x, at.z - _player.position.z).length()
			check(to >= Arrivals.CLOSEST - 0.1 and to <= Arrivals.FURTHEST + 0.1, "%s: %.1f m away" % [level, to])
			check(not last.is_finite() or Vector2(at.x - last.x, at.z - last.z).length() > 4.0, "%s: not from the same place" % level)
			last = at
			if i % 5 == 4:
				_session.clear_enemies()
		check(shares.min() >= 6, "%s: in front, sides and behind: %s" % [level, shares])
		heights.sort()
		check(heights[100] - heights[16] > 2.0, "%s: from different heights: %.1f to %.1f" % [level, heights[16], heights[100]])
		_teardown()


func test_who_comes_from_behind_waits_and_is_announced() -> void:
	await _setup(&"reactor")
	var told: Array = []
	_session.arrived.connect(func(enemy: Enemy, over: Vector3, is_unseen: bool) -> void: told.append([enemy, over, is_unseen]))
	var seen_behind: bool = false
	for i: int in 16:
		var enemy: Enemy = _session.spawn_enemy(&"drone")
		var angle: float = Arrivals.angle_from(_player, enemy.position)
		check_eq(told.size(), i + 1)
		check(told[i][0] == enemy and told[i][2] == (angle > Arrivals.SEEN_ANGLE), "told as it is")
		check_near(enemy.grace, Arrivals.grace_of(angle), 0.01)
		seen_behind = seen_behind or enemy.grace > 3.0
		_session.clear_enemies()
	check(seen_behind, "one from right behind waits for longer than three seconds")
	check_near(Arrivals.grace_of(0.2), 0.0, 0.001, "one in view, nothing")
	_teardown()


func test_nobody_attacks_before_its_time_and_being_seen_shortens_it() -> void:
	await _setup(&"reactor")
	var drone: Drone = _session.spawn_enemy(&"drone", _player.position + Vector3(0, 3, 9))
	drone.grace = 3.0
	drone.set("_shot_in", 0.0)
	var ticks: int = 0
	while not drone.is_charging() and ticks < 900:
		await _ticks(1)
		ticks += 1
		if drone.is_charging():
			check(ticks >= 175, "it attacked after %d ticks" % ticks)
	check(ticks < 900, "it does attack, later")
	drone.grace = 3.0
	for i: int in 40:
		_player.look_yaw = Assist.angles_to(_player.global_position, drone.global_position).x
		await _ticks(1)
	check(drone.grace <= Arrivals.SEEN_GRACE, "seen: %.2f" % drone.grace)
	_teardown()


## With one finger the camera turns on its own, before the first shot.
func test_the_camera_of_one_finger_turns_in_time() -> void:
	await _setup(&"reactor", SettingsData.Hands.RIGHT)
	for side: float in [PI, 2.2, -2.2] as Array[float]:
		_session.clear_enemies()
		_player.look_yaw = 0.0
		await _ticks(30)
		var in_front: Enemy = _session.spawn_enemy(&"drone", _player.position + Vector3(0, 3, -12))
		in_front.can_fire = false
		await _ticks(30)
		var yaw: float = _player.look_yaw
		var at: Vector3 = _player.position + Vector3(0, 3, -12).rotated(Vector3.UP, yaw + side)
		var enemy: Enemy = _session.spawn_enemy(&"drone", at)
		enemy.grace = Arrivals.grace_of(Arrivals.angle_from(_player, at))
		var was_seen: bool = false
		for i: int in 600:
			await _ticks(1)
			was_seen = was_seen or Arrivals.angle_from(_player, enemy.global_position) < deg_to_rad(50.0)
			if enemy.is_charging():
				break
		check(was_seen, "side %.1f: in view before it charges" % side)
	_teardown()


## The story asks for its enemies as always, and nothing there waits.
func test_the_story_does_not_know_about_it() -> void:
	await _setup(&"reactor")
	_session.is_endless = false
	var told: Array[Enemy] = []
	_session.arrived.connect(func(enemy: Enemy, _over: Vector3, _is_unseen: bool) -> void: told.append(enemy))
	for i: int in 12:
		var enemy: Enemy = _session.spawn_enemy(&"drone")
		check(enemy.grace == 0.0 and enemy.return_grace == 0.0, "no waiting")
	check(told.is_empty(), "nor announced")
	_teardown()


## As far as they came from when they only came from the front.
func test_coming_from_everywhere_does_not_bring_them_closer() -> void:
	for level: StringName in [&"reactor", &"cargo_deck", &"hangar", &"yard"] as Array[StringName]:
		await _setup(level)
		var distances: Array[float] = []
		for i: int in 60:
			var at: Vector3 = _session.spawn_enemy(&"drone").position - _player.position
			distances.append(Vector2(at.x, at.z).length())
			_session.clear_enemies()
		distances.sort()
		check(distances[21] >= Arrivals.NEAREST - 0.1, "%s: a third from closer, at most: %.1f" % [level, distances[21]])
		# The cargo deck is so narrow that its sides are close.
		check(distances[30] >= (14.0 if level == &"cargo_deck" else 17.0), "%s: as far as before: %.1f" % [level, distances[30]])
		_teardown()


func test_other_doors_on_each_visit() -> void:
	var all: Array[Vector3] = []
	for i: int in 6:
		all.append(Vector3(i * 5.0, 0, 0))
	var arrivals: Arrivals = Arrivals.new()
	arrivals.open_doors(all, 7, 0)
	var first: Array[Vector3] = arrivals.doors.duplicate()
	arrivals.open_doors(all, 7, 1)
	check_eq(first.size(), 3)
	check(arrivals.doors.all(func(door: Vector3) -> bool: return door not in first), "the other half")
	arrivals.open_doors(all, 7, 2)
	check_eq(arrivals.doors, first, "and back")
	arrivals.open_doors([], 7, 0)
	check(arrivals.doors.is_empty(), "a place without doors")


func _setup(level: StringName, hands: int = SettingsData.Hands.BOTH) -> void:
	_settings = Settings.data
	Settings.data = SettingsData.new()
	Settings.data.hands = hands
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
	_main.call("start_endless")
	if not _session.is_at(level):
		_session.cross_to(level)
	await _ticks(8)
	# No waves: only who each test asks for.
	_session.director.set("_to_spawn", 0)
	_session.director.set("_break_time", -INF)
	_session.is_harmless = true
	_session.clear_enemies()
	# Where the run begins there is a wall behind: from the middle, there is room all around.
	var middle: Vector3 = Vector3.ZERO
	for place: Vector3 in _session.ground().free_places:
		middle += place / _session.ground().free_places.size()
	_player.teleport(_session.ground().nearest(middle))
	_player.look_yaw = 0.0
	(_session.get("_rng") as RandomNumberGenerator).seed = 5
	await _ticks(2)


func _teardown() -> void:
	tree.paused = false
	var paths: Array[String] = [_session.record_path, _main.get("campaign_path")]
	_main.free()
	Engine.time_scale = 1.0
	Settings.data = _settings
	Settings.apply()
	Settings.set_process(false)
	for path: String in paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
	await tree.process_frame
