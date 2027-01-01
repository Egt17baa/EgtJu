extends TestCase

const STEP: float = 1.0 / 60.0


## Ticks with a fixed number of enemies alive and returns the 1-based ticks that spawned.
func _spawn_ticks(director: WaveDirector, ticks: int, alive: int) -> Array[int]:
	var spawns: Array[int] = []
	for i: int in ticks:
		if director.tick(STEP, alive) > 0:
			spawns.append(i + 1)
	return spawns


func test_enemies_in_wave() -> void:
	var expected: Dictionary[int, int] = {1: 3, 2: 5, 3: 7, 9: 19, 10: 20, 500: 20}
	for n: int in expected:
		check_eq(WaveDirector.enemies_in_wave(n), expected[n], "wave %d" % n)


func test_first_wave_spawns_at_interval() -> void:
	var director: WaveDirector = WaveDirector.new()
	check_eq(director.wave, 1)
	# 0.8 s are 48 ticks.
	check_eq(_spawn_ticks(director, 600, 1), [1, 49, 97] as Array[int])
	check_eq(director.wave, 1, "the wave does not end while enemies live")


func test_never_more_than_max_alive() -> void:
	var director: WaveDirector = WaveDirector.new()
	var alive: int = 0
	var most: int = 0
	# Until wave 4 (9 enemies), kill everything as soon as each wave is out.
	for i: int in 6000:
		alive += director.tick(STEP, alive)
		most = maxi(most, alive)
		if director.wave < 4 and director.is_last_enemy(1):
			alive = 0
	check_eq(director.wave, 4)
	check_eq(most, 8)
	check(not director.is_last_enemy(1), "one enemy is still waiting for room")
	check_eq(director.tick(STEP, 7), 1, "spawns as soon as there is room")


func test_next_wave_starts_after_break() -> void:
	var director: WaveDirector = WaveDirector.new()
	_spawn_ticks(director, 300, 1)
	check_eq(_spawn_ticks(director, 179, 0), [] as Array[int])
	check_eq(director.wave, 1, "during the break")
	check_eq(director.tick(STEP, 0), 1, "first enemy 3.0 s after the last death")
	check_eq(director.wave, 2)
	check_eq(_spawn_ticks(director, 600, 1).size(), 4, "rest of the wave")


func test_an_enemy_during_the_break_restarts_it() -> void:
	var director: WaveDirector = WaveDirector.new()
	_spawn_ticks(director, 300, 1)
	_spawn_ticks(director, 100, 0)
	director.tick(STEP, 1)
	check_eq(_spawn_ticks(director, 179, 0), [] as Array[int])
	check_eq(director.tick(STEP, 0), 1, "3.0 s after the last one")


func test_no_break_between_spawns_of_a_wave() -> void:
	var director: WaveDirector = WaveDirector.new()
	check_eq(_spawn_ticks(director, 97, 0), [1, 49, 97] as Array[int],
			"killing each one quickly does not end the wave")
	check_eq(director.wave, 1)


func test_is_last_enemy() -> void:
	var director: WaveDirector = WaveDirector.new()
	director.tick(STEP, 0)
	check(not director.is_last_enemy(1), "two still to spawn")
	_spawn_ticks(director, 120, 1)
	check(director.is_last_enemy(1), "none to spawn and one alive")
	check(not director.is_last_enemy(2), "two alive")
	check(not director.is_last_enemy(0), "none alive")


func test_walkers_join_from_the_third_wave() -> void:
	var director: WaveDirector = WaveDirector.new()
	var drones: int = 0
	var walkers: int = 0
	var most_walkers: int = 0
	var fullest: int = 0
	var seen: Dictionary[int, int] = {}
	for i: int in 60000:
		if director.tick(STEP, drones + walkers, walkers) > 0:
			if director.next_is_walker:
				walkers += 1
				seen[director.wave] = seen.get(director.wave, 0) + 1
			else:
				drones += 1
		most_walkers = maxi(most_walkers, walkers)
		fullest = maxi(fullest, drones + walkers * WaveDirector.WALKER_ROOM)
		# One falls every two seconds, the drones first.
		if i % 120 == 0 and drones > 0:
			drones -= 1
		elif i % 120 == 0 and walkers > 0:
			walkers -= 1
	check(not seen.has(1) and not seen.has(2), "not in the first two: %s" % seen)
	check(seen.get(3, 0) >= 2, "in the third: %s" % seen)
	check(most_walkers <= 4 and most_walkers >= 2, "%d at once" % most_walkers)
	check_eq(fullest, WaveDirector.MAX_ALIVE, "each one takes the room of two")


func test_it_tells_the_wave_that_is_over_as_its_break_begins() -> void:
	var director: WaveDirector = WaveDirector.new()
	_spawn_ticks(director, 300, 1)
	check_eq(director.cleared, 0, "somebody is left")
	director.tick(STEP, 0)
	check_eq([director.cleared, director.wave], [1, 1])
	check_eq(range(1, 7).filter(WaveDirector.gives_upgrade), [2, 4, 5, 6])


func test_the_special_ones_come_one_kind_at_a_time_and_two_at_most() -> void:
	var seen: Dictionary = {}
	for wave: int in range(1, 13):
		var counts: Dictionary = {}
		for place: int in WaveDirector.enemies_in_wave(wave):
			var kind: StringName = WaveDirector.special_at(wave, place)
			if kind != &"":
				counts[kind] = counts.get(kind, 0) + 1
				check(place % WaveDirector.WALKER_EVERY != 0, "never where a walker goes")
		seen[wave] = counts
	check_eq(seen[3], {}, "nothing before the fourth")
	check_eq(seen[4], {&"hunter": 1})
	check_eq(seen[6], {&"hunter": 2, &"escort": 1})
	check_eq(seen[8], {&"hunter": 2, &"escort": 2, &"sniper": 1})
	check_eq(seen[12], {&"hunter": 2, &"escort": 2, &"sniper": 2})


func test_never_more_than_two_of_a_kind_alive() -> void:
	var director: WaveDirector = WaveDirector.new()
	director.wave = 12
	director.set("_to_spawn", WaveDirector.enemies_in_wave(12))
	var kinds: Array[StringName] = []
	for i: int in 3000:
		if director.tick(STEP, 0, 0, {&"hunter": 2, &"escort": 1}) > 0:
			kinds.append(director.next_kind)
	check(&"hunter" not in kinds.slice(0, 20), "two of them are enough")
	check(&"escort" in kinds.slice(0, 20), "one more escort")


func test_a_place_only_has_the_special_waves_that_suit_it() -> void:
	for of_seed: int in 30:
		var director: WaveDirector = WaveDirector.new()
		director.has_events = true
		director.run_seed = of_seed
		director.suited = [&"rain", &"swarm"]
		var seen: Array[StringName] = []
		for n: int in range(1, 41):
			director.wave = n
			director.begin_wave()
			check_eq(director.event == &"", WaveDirector.event_of(of_seed, n) == &"", "wave %d: when they come does not change" % n)
			if director.event != &"":
				check(director.event in director.suited, "wave %d: %s" % [n, director.event])
				check(seen.is_empty() or seen.back() != director.event, "wave %d: not the same one twice in a row" % n)
				seen.append(director.event)
		check(seen.size() > 5, "some came")


func test_a_place_only_lets_in_who_can_be_there() -> void:
	var director: WaveDirector = WaveDirector.new()
	director.has_events = true
	director.allowed = [&"drone", &"gnat"]
	director.wave = 9
	director.begin_wave()
	var came: Dictionary[StringName, int] = {}
	var last_wave: int = 9
	for i: int in 30000:
		var is_last: bool = director.wave > last_wave
		if is_last:
			last_wave = director.wave
		if director.tick(STEP, 0) > 0:
			came[director.next_kind] = came.get(director.next_kind, 0) + 1
	check(last_wave > 12, "it goes on: %d" % last_wave)
	check(came.has(&"miniboss") and came.has(&"drone"), "who comes: %s" % came)
	for kind: StringName in came:
		check(kind in [&"drone", &"gnat", &"miniboss"], "%s cannot be there" % kind)


## Somebody is reading: it gives them that long, and then it goes on as always.
func test_a_break_can_last_longer() -> void:
	var director: WaveDirector = WaveDirector.new()
	_spawn_ticks(director, 300, 1)
	_spawn_ticks(director, 60, 0)
	director.give_time(6.0)
	check_near(director.break_left(), 6.0, 0.001)
	check_eq(_spawn_ticks(director, 359, 0), [] as Array[int])
	check_eq(director.tick(STEP, 0), 1, "and then it comes")
	check_eq(director.wave, 2)
	_spawn_ticks(director, 600, 1)
	check_eq(_spawn_ticks(director, 179, 0), [] as Array[int])
	director.give_time(0.001)
	check_eq(director.tick(STEP, 0), 1, "never shorter nor longer than it was")
