extends TestCase
## What the companion wants with what it sees and what it remembers, without any game.

const Wish: Dictionary = CompanionMind.Wish

var _mind: CompanionMind = CompanionMind.new(CompanionRules.load_default(), CompanionMemory.new())
var _view: CompanionMind.View = CompanionMind.View.new()


func test_with_nothing_to_do_it_follows() -> void:
	check_eq(_mind.decide(_view), Wish.FOLLOW)


func test_each_thing_has_its_moment() -> void:
	_view.quiet = 1.0
	_view.has_sight = true
	check_eq(_mind.decide(_view), Wish.INVESTIGATE, "in the calm")
	_view.has_sight = false
	check_eq(_mind.decide(_view), Wish.FOLLOW)
	_view.quiet = 30.0
	check_eq(_mind.decide(_view), Wish.REST, "a long one")
	_view.can_fetch = true
	check_eq(_mind.decide(_view), Wish.FETCH)
	_view.can_fetch = false
	_view.can_show = true
	check_eq(_mind.decide(_view), Wish.SHOW)
	_view.threat = 0.5
	check_eq(_mind.decide(_view), Wish.WARN, "before anything else")
	_view.threat = 0.0
	_view.is_blast_near = true
	check_eq(_mind.decide(_view), Wish.HIDE)
	_view.threat = 1.0
	check_eq(_mind.decide(_view), Wish.WARN, "a great danger for the player, before its own fear")
	_view.is_still = true
	check_eq(_mind.decide(_view), Wish.FOLLOW, "when it is not the moment it only goes along")


func test_it_does_not_change_its_mind_for_little() -> void:
	_view.can_fetch = true
	check_eq(_mind.decide(_view), Wish.FETCH)
	_view.can_show = true
	check_eq(_mind.decide(_view), Wish.FETCH, "only a little better")
	_view.can_fetch = false
	check_eq(_mind.decide(_view), Wish.SHOW, "that is over")
	_view.can_fetch = true
	check_eq(_mind.decide(_view), Wish.SHOW, "and it stays there as well")
	_view.threat = 0.4
	check_eq(_mind.decide(_view), Wish.WARN, "clearly better")


func test_the_most_dangerous_first() -> void:
	var charging: float = _mind.danger(&"drone", 0.0, true)
	check(charging > _mind.danger(&"drone", 0.0, false), "one that aims, before one that could")
	check(_mind.danger(&"drone", 0.1, false) > _mind.danger(&"drone", 0.6, false), "the sooner")
	check(_mind.danger(&"hunter", 0.3, false) > _mind.danger(&"drone", 0.3, false), "the harder")
	check_eq(_mind.danger(&"hunter", INF, false), 0.0)
	check_eq(_mind.danger(&"drone", 1.5, false), 0.0, "there is time")
	check(_mind.danger(&"nobody_knows", 0.0, true) > 0.0, "one that it does not know")
	for kind: StringName in [&"hunter", &"gnat"] as Array[StringName]:
		check(_mind.danger(kind, 0.0, true) <= 1.0, kind)


func test_it_warns_sooner_of_what_knocked_the_player_down() -> void:
	var before: float = _mind.danger(&"walker", 0.5, false)
	check_eq(_mind.danger(&"walker", 1.4, false), 0.0)
	for i: int in 3:
		_mind.memory.note(&"down", &"walker")
	check(_mind.danger(&"walker", 1.4, false) > 0.0, "with more time")
	check(_mind.danger(&"walker", 0.5, false) > before, "and before others")
	check_eq(_mind.danger(&"sniper", 1.4, false), 0.0, "the others as always")


func test_it_shows_what_they_heed_and_not_what_they_do_alone() -> void:
	check(not _mind.is_worth_showing(&"reactor", 0.4), "with little to give")
	check(_mind.is_worth_showing(&"reactor", 0.6), "with plenty")
	for i: int in 3:
		_mind.memory.note(&"heeded", &"reactor")
	check(_mind.is_worth_showing(&"reactor", 0.4), "they went there with it: sooner")
	check(not _mind.is_worth_showing(&"hangar", 0.4), "only there")
	for i: int in 3:
		_mind.memory.note(&"alone", &"hangar")
	check(not _mind.is_worth_showing(&"hangar", 1.0), "they know that one")
	for i: int in 3:
		_mind.memory.note(&"alone", &"reactor")
	check(_mind.is_worth_showing(&"reactor", 0.6), "as often with it as without")


func test_it_knows_the_places() -> void:
	check_eq(_mind.sights_in(&"reactor"), 4)
	_mind.memory.note(&"visited", &"reactor")
	check_eq(_mind.sights_in(&"reactor"), 4, "the first time")
	_mind.memory.note(&"visited", &"reactor")
	check_eq(_mind.sights_in(&"reactor"), 3, "less to see each time")
	for i: int in 30:
		_mind.memory.note(&"visited", &"reactor")
	check_eq(_mind.sights_in(&"reactor"), 1, "but always something")


func test_the_bond_brings_it_closer_and_makes_it_bolder() -> void:
	var spot: Vector3 = _mind.follow_spot()
	var fetches: float = _mind.fetch_reach()
	var fears: float = _mind.blast_reach()
	var glances: float = _mind.glance_seconds()
	check(not _mind.cheers(), "a stranger")
	_mind.memory.grow(1.0)
	check(_mind.follow_spot().length() < spot.length() - 0.5, "closer")
	check(_mind.fetch_reach() > fetches and _mind.blast_reach() < fears, "it dares")
	check(_mind.glance_seconds() < glances and _mind.cheers(), "and is glad")
	check_eq(_mind.level(), 5)


## In the space of the player: to the right, up and back. The camera turns around the crosshair, so
## it is how far to the side it is what counts.
func test_never_in_the_way_of_the_aim() -> void:
	for bond: int in 2:
		check(_mind.follow_spot().x < -1.0, "by the left shoulder: the glove is on the right arm")
		for turn: int in 36:
			var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 36.0)
			for spot: Vector3 in [_mind.warn_spot(way), _mind.show_spot(way), _mind.hide_spot(way), _mind.follow_spot(), _mind.rest_spot(),
					_mind.drop_spot()] as Array[Vector3]:
				var eye: Vector3 = Vector3(CameraRig.SHOULDER, 0.0, CameraRig.DISTANCE)
				var angle: float = rad_to_deg(Vector2(0.0, 1.0).angle_to(Vector2(spot.x - eye.x, eye.z - spot.z)))
				check(absf(angle) >= 14.0, "%s at %.0f degrees" % [spot, angle])
				check(spot.length() < 5.0 and spot.y >= 1.0 and spot.y <= 2.6, "%s next to them" % spot)
		_mind.memory.grow(1.0)


func test_it_warns_from_that_side() -> void:
	check(_mind.warn_spot(Vector3(1.0, 0.0, 0.3)).x > CameraRig.SHOULDER, "from the right")
	check(_mind.warn_spot(Vector3(-1.0, 0.0, 0.3)).x < 0.0, "from the left")
	var blast: Vector3 = Vector3(-0.5, 0.0, -1.0).normalized()
	check(_mind.hide_spot(blast).z > 0.0, "with the player in between")


func test_it_does_not_cover_where_they_have_to_go() -> void:
	var eye: Vector3 = Vector3(CameraRig.SHOULDER, 0.0, CameraRig.DISTANCE)
	for bond: int in 2:
		var spot: Vector3 = _mind.follow_spot()
		for turn: int in 72:
			var goal: Vector3 = Vector3(0.0, 1.5, -12.0).rotated(Vector3.UP, TAU * turn / 72.0)
			var free: Vector3 = _mind.clear_of_goal(spot, goal)
			check(free.x <= spot.x, "outwards")
			if goal.z < free.z:
				var over: Vector3 = eye.lerp(goal, (eye.z - free.z) / (eye.z - goal.z))
				check(absf(over.x - free.x) > 0.65, "%s for %s" % [free, goal])
		check_eq(_mind.clear_of_goal(spot, Vector3.INF), spot)
		_mind.memory.grow(1.0)


## On a phone and on a wide screen, with each width of the view, looking up and down, and with the camera close to a wall.
func test_it_is_always_seen_and_off_the_crosshair() -> void:
	for size: Vector2 in [Vector2(1600, 720), Vector2(1280, 720)] as Array[Vector2]:
		for degrees: int in [85, 95, 105] as Array[int]:
			var up: float = tan(deg_to_rad(CameraRig.vertical_fov(size, degrees)) / 2.0)
			for pitch: float in [Player.MIN_PITCH, deg_to_rad(-20.0), Player.START_PITCH, 0.0, Player.MAX_PITCH] as Array[float]:
				for distance: float in [CameraRig.farthest(pitch), 3.5, 2.5] as Array[float]:
					_mind.see(distance, pitch, Vector2(up * size.x / size.y, up))
					for turn: int in 12:
						var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 12.0)
						for spot: Vector3 in [_mind.follow_spot(), _mind.rest_spot(), _mind.warn_spot(way), _mind.hide_spot(way), _mind.show_spot(way)] as Array[Vector3]:
							_check_seen(_mind.in_view(spot), pitch, distance, up, size, "%d degrees, %s" % [degrees, size])


## As a real camera would: in units of the canvas.
func _check_seen(spot: Vector3, pitch: float, distance: float, up: float, size: Vector2, about: String) -> void:
	var camera: Transform3D = Transform3D(Basis(Vector3.RIGHT, pitch), Vector3(CameraRig.SHOULDER, CameraRig.HEIGHT, 0.0))
	camera.origin += camera.basis.z * distance
	var seen: Vector3 = camera.affine_inverse() * spot
	var scale: float = size.y / 2.0 / up / -seen.z
	var at: Vector2 = size / 2.0 + Vector2(seen.x, -seen.y) * scale
	var body: Rect2 = Rect2(at, Vector2.ZERO).grow_individual(0.39 * scale, 0.2 * scale, 0.39 * scale, 0.2 * scale)
	about += ", %.1f m, pitch %.0f: %s" % [distance, rad_to_deg(pitch), body]
	check(seen.z < -1.0, "ahead of the camera, %s" % about)
	check(Rect2(Vector2.ZERO, size).encloses(body), "whole, %s" % about)
	check(not body.intersects(Rect2(size / 2.0, Vector2.ZERO).grow(size.y * 0.08)), "off the crosshair, %s" % about)
	check(not body.intersects(Rect2(0.0, 0.0, 340.0, 100.0)), "not behind the health, %s" % about)
	# Its two buttons, and where they are larger than usual.
	check(not body.intersects(Rect2(size.x - 303.0, size.y - 303.0, 303.0, 303.0)), "nor behind the buttons, %s" % about)


func test_it_goes_to_the_other_side_under_the_crosshair() -> void:
	var right: Vector3 = _mind.warn_spot(Vector3.RIGHT)
	var left: Vector3 = _mind.follow_spot()
	for ends: Array in [[left, right], [right, left]] as Array[Array]:
		var way: Vector3 = _mind.clear_of_the_way(ends[1], ends[0])
		check(way.y < 1.3 and way.z >= 0.0, "low and behind: %s" % way)
		check_eq(way.x > CameraRig.SHOULDER, ends[0].x > CameraRig.SHOULDER, "first down, on its side")
		way = _mind.clear_of_the_way(ends[1], Vector3(ends[0].x, way.y + 0.1, way.z))
		check(way.x == ends[1].x and way.y < 1.3 and way.z >= 0.0, "and then across: %s" % way)
	check_eq(_mind.clear_of_the_way(left, left + Vector3(-1.0, 0.0, 2.0)), left, "on its side, straight there")
