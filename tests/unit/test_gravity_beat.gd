extends TestCase


func test_it_goes_on_and_off() -> void:
	var beat: GravityBeat = GravityBeat.new(4.0, 3.0, 1.0)
	check(beat.is_on(0.1) and beat.is_on(3.9), "on")
	check(not beat.is_on(4.1) and not beat.is_on(6.9), "off")
	check(beat.is_on(7.1), "and on again")
	check_eq(beat.strength(2.0), 1.0)
	check_eq(beat.strength(6.0), 0.0)
	check(beat.strength(4.1) > 0.0 and beat.strength(4.1) < 1.0, "not all at once")


## Nobody is caught by it, nor dropped, without having been told.
func test_it_tells_before_both() -> void:
	var beat: GravityBeat = GravityBeat.new(4.0, 3.0, 1.0)
	check_eq(beat.warning(2.9), 0.0)
	check_near(beat.warning(3.5), 0.5, 0.001, "before it stops")
	check_eq(beat.warning(5.5), 0.0)
	check_near(beat.warning(6.75), 0.75, 0.001, "before it starts")


func test_one_that_never_stops() -> void:
	var beat: GravityBeat = GravityBeat.new()
	for time: float in [0.0, 1.0, 50.3] as Array[float]:
		check(beat.is_on(time) and beat.strength(time) == 1.0 and beat.warning(time) == 0.0, "at %.1f s" % time)


func test_each_one_at_its_time() -> void:
	check(not GravityBeat.new(4.0, 3.0, 1.0, 4.5).is_on(0.0), "it begins off")
	check(GravityBeat.new(4.0, 3.0, 1.0, 4.5).is_on(2.6), "and then goes on")


## Whoever it takes gets to its height and stays there, whatever they weighed.
func test_what_it_holds_stays() -> void:
	for from: float in [0.0, 9.0] as Array[float]:
		var height: float = from
		var speed: float = -8.0
		var most: float = 0.0
		for tick: int in 600:
			speed = GravityField.held_speed(speed, height, 4.5, 1.0, tick / 60.0, 1.0 / 60.0)
			height = maxf(height + speed / 60.0, 0.0)
			most = maxf(most, absf(speed)) if tick > 60 else 0.0
			if tick > 240:
				check(absf(height - 4.5) < 0.4, "at %.2f" % height)
		check(most <= GravityField.RISE, "softly: %.1f" % most)
	var y: float = 0.3
	var way: float = 0.0
	for tick: int in 600:
		way += GravityField.hang(way, y, 3.0) / 60.0
		y += way / 60.0
	check_near(y, 3.0, 0.02, "what is loose, too")


func test_from_above() -> void:
	check_eq(GravityField.blow(Vector3(0.0, -0.4, -1.0).normalized()), GravityField.HEAVY_BLOW)
	check_eq(GravityField.blow(Vector3.FORWARD), 1.0)
	for id: int in 30:
		var at: float = GravityField.own_height(id * 7919, 1.0, 5.0)
		check(at >= 1.0 and at <= 5.0, "within them: %.1f" % at)
