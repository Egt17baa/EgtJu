extends TestCase
## Which waves are special or have a miniboss, and what comes in each one.

const STEP: float = 1.0 / 60.0


func test_every_fifth_wave_is_that_of_a_miniboss() -> void:
	check_eq(range(1, 21).filter(WaveDirector.is_boss_wave), [5, 10, 15, 20])
	check_eq(range(1, 16).filter(WaveDirector.ends_a_place), [2, 5, 7, 10, 12, 15], "two or three waves in each place")
	check_eq(range(1, 11).filter(WaveDirector.gives_upgrade), [2, 4, 5, 6, 8, 10], "it always gives one")


func test_one_of_three_waves_without_miniboss_is_special_from_the_third() -> void:
	var special: Array[int] = []
	for wave: int in range(1, 31):
		if WaveDirector.event_of(7, wave) != &"":
			special.append(wave)
	check_eq(special, [3, 7, 11, 14, 18, 22, 26, 29] as Array[int])


func test_no_special_is_the_same_twice_running_and_all_come() -> void:
	var seen: Dictionary = {}
	var firsts: Dictionary = {}
	for run_seed: int in 40:
		var last: StringName = &""
		for wave: int in range(1, 80):
			var event: StringName = WaveDirector.event_of(run_seed, wave)
			if event == &"":
				continue
			check(event != last, "seed %d, wave %d: %s twice" % [run_seed, wave, event])
			check(event in WaveDirector.EVENTS, "%s" % event)
			last = event
			seen[event] = true
		firsts[WaveDirector.event_of(run_seed, 3)] = true
		check_eq(WaveDirector.event_of(run_seed, 14), WaveDirector.event_of(run_seed, 14), "the same when asked again")
	check_eq(seen.size(), 4)
	check(firsts.size() >= 3, "two runs are not equal")


## What comes out in a wave, without anybody dying until it is all there.
func _come(director: WaveDirector, wave: int) -> Array[StringName]:
	director.wave = wave
	director.begin_wave()
	var kinds: Array[StringName] = []
	for i: int in 4000:
		if director.tick(STEP, 0, 0, {}) > 0:
			kinds.append(director.next_kind)
		if director.wave != wave:
			break
		if director.is_last_enemy(1):
			break
	return kinds


func _eventful(run_seed: int) -> WaveDirector:
	var director: WaveDirector = WaveDirector.new()
	director.has_events = true
	director.run_seed = run_seed
	return director


func test_a_miniboss_wave_has_it_and_from_the_tenth_a_companion() -> void:
	var expected: Dictionary = {5: [&"miniboss"], 10: [&"miniboss", &"escort"], 15: [&"miniboss", &"hunter"],
			20: [&"miniboss", &"sniper"], 25: [&"miniboss", &"escort"]}
	for wave: int in expected:
		check_eq(_come(_eventful(3), wave), expected[wave] as Array, "wave %d" % wave)


func test_a_swarm_is_many_weak_drones_and_nothing_else() -> void:
	var run_seed: int = 0
	while WaveDirector.event_of(run_seed, 7) != &"swarm":
		run_seed += 1
	var kinds: Array[StringName] = _come(_eventful(run_seed), 7)
	check(kinds.size() > WaveDirector.enemies_in_wave(7), "many: %d" % kinds.size())
	check(kinds.all(func(kind: StringName) -> bool: return kind == &"gnat"), "%s" % [kinds])
	var director: WaveDirector = _eventful(run_seed)
	director.wave = 7
	director.begin_wave()
	check_eq(director.event, &"swarm")
	var alive: int = 0
	for i: int in 4000:
		alive += director.tick(STEP, alive)
	check_eq(alive, WaveDirector.MAX_ALIVE, "no more at once")
	director = _eventful(run_seed)
	director.wave = 7
	director.begin_wave()
	alive = 0
	for i: int in ceili((WaveDirector.MAX_ALIVE - 1) * WaveDirector.SWARM_INTERVAL * 60.0) + 2:
		alive += director.tick(STEP, alive)
	check_eq(alive, WaveDirector.MAX_ALIVE, "one after another, fast")


func test_after_the_tenth_the_waves_keep_changing() -> void:
	for wave: int in [12, 13, 16, 17, 19, 21]:
		var one: Array[StringName] = _come(_eventful(11), wave)
		check_eq(_come(_eventful(11), wave), one, "the same run, the same wave %d" % wave)
		check_eq(one.size(), WaveDirector.enemies_in_wave(wave))
		check_eq(one[0], &"walker", "a walker first")
		for kind: StringName in [&"hunter", &"escort", &"sniper"]:
			check(one.count(kind) <= 3, "%d of %s in wave %d" % [one.count(kind), kind, wave])
	var plans: Dictionary = {}
	for run_seed: int in 8:
		plans[_come(_eventful(run_seed), 12)] = true
	check(plans.size() >= 6, "runs differ: %d" % plans.size())
	var waves: Dictionary = {}
	for wave: int in [12, 13, 16, 17, 19, 21]:
		waves[_come(_eventful(2), wave)] = true
	check(waves.size() >= 5, "waves differ: %d" % waves.size())


## Two of each special kind at most, and what is as large as a walker only if it fits.
func test_a_changing_wave_keeps_the_limits() -> void:
	for wave: int in [12, 13, 16, 17, 19]:
		var full: WaveDirector = _eventful(5)
		full.wave = wave
		full.begin_wave()
		var tight: WaveDirector = _eventful(5)
		tight.wave = wave
		tight.begin_wave()
		for i: int in 3000:
			if full.is_last_enemy(1):
				break
			if full.tick(STEP, 1, 0, {&"escort": 2, &"hunter": 2, &"sniper": 2}) > 0:
				check(full.next_kind in [&"walker", &"drone"], "wave %d: %s" % [wave, full.next_kind])
			if tight.tick(STEP, WaveDirector.MAX_ALIVE - 1, 0, {}) > 0:
				check(tight.next_kind not in [&"walker", &"escort"], "wave %d: %s" % [wave, tight.next_kind])


func test_without_events_it_is_as_before() -> void:
	var director: WaveDirector = WaveDirector.new()
	check_eq(_come(director, 5).count(&"miniboss"), 0)
	check_eq(director.event, &"")
