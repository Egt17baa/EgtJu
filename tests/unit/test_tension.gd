extends TestCase
## Which music the endless mode asks for, moment by moment.

const TICK: float = 0.1

var _tension: Tension = Tension.new()
var _now: Tension.Moment = Tension.Moment.new()


func test_it_rises_with_the_enemies_and_with_the_health_that_is_missing() -> void:
	check_eq(_asked(1, 0, 1.0), &"fight_1")
	check_eq(_asked(1, 3, 1.0), &"fight_1", "the first wave is easy")
	check_eq(_asked(3, 6, 1.0), &"fight_2")
	check_eq(_asked(1, 3, 0.1), &"fight_3", "but not for who is about to fall")
	check_eq(_asked(8, 8, 1.0), &"fight_4")
	check_eq(_asked(8, 8, 0.2), &"fight_4", "there is no more")
	check_eq(_asked(12, 1, 1.0), &"boss_1", "the late waves have the other theme")
	check_eq(_asked(14, 8, 0.5), &"boss_3")


func test_each_special_wave_has_its_color() -> void:
	for about: Array in [[&"blackout", &"dark_1", &"dark_2"], [&"low_gravity", &"float_1", &"float_2"],
			[&"swarm", &"swarm_1", &"swarm_2"]] as Array[Array]:
		check_eq(_asked(3, 1, 1.0, about[0]), about[1], about[0])
		check_eq(_asked(8, 8, 0.5, about[0]), about[2], "%s, harder" % about[0])
	check_eq(_asked(3, 1, 1.0, &"rain"), &"fight_1", "what falls has its own sounds")
	_tension.reset()
	_now = Tension.Moment.new()
	_now.wave = 5
	_now.alive = 1
	_now.is_boss = true
	check_eq(_tension.advance(TICK, _now), &"colossus_1")
	_now.health = 0.2
	_pass(Tension.LEAST_SECONDS + TICK)
	check_eq(_tension.mood, &"colossus_2")


func test_every_mood_exists_waits_for_the_beat_and_makes_a_sound() -> void:
	for mood: StringName in Tension.moods():
		check(Score.MOODS.has(mood), "%s exists" % mood)
		check(mood == Tension.STILL or Score.MOODS[mood].get("waits", false), "%s waits for the beat" % mood)
		check_eq((Score.MOODS[mood]["mix"] as Dictionary).is_empty(), mood == Tension.STILL, mood)


## However much things change, the music does not flutter: it only rises at once.
func test_there_are_six_seconds_before_it_goes_down_or_aside() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 7
	var before: StringName = _tension.advance(0.0, _now)
	var since: float = INF
	var changes: int = 0
	var rises: int = 0
	_now.wave = 7
	for i: int in 6000:
		if i % 5 == 0:
			_now.alive = random.randi_range(0, 8)
			_now.health = random.randf()
			_now.event = [&"", &"swarm", &"blackout"][random.randi() % 3]
			_now.is_break = random.randf() < 0.2
		var mood: StringName = _tension.advance(TICK, _now)
		since += TICK
		if mood != before:
			changes += 1
			if Tension.rank(mood) > Tension.rank(before):
				rises += 1
			else:
				check(since >= Tension.LEAST_SECONDS - 0.001, "%.1f s from %s to %s" % [since, before, mood])
			since = 0.0
			before = mood
	check(changes > 40 and rises > 10, "but it does change: %d, and %d of them up" % [changes, rises])


## A wave that begins, a danger and a boss do not wait: whoever plays is already in it.
func test_a_rise_comes_at_once() -> void:
	_now.wave = 3
	_now.is_break = true
	_now.break_left = 1.0
	check_eq(_tension.advance(TICK, _now), &"calm")
	_now = Tension.Moment.new()
	_now.wave = 4
	_now.alive = 1
	check_eq(_tension.advance(TICK, _now), &"fight_1", "a wave begins")
	_now.alive = 6
	check_eq(_tension.advance(TICK, _now), &"fight_2", "they are many")
	_now.health = 0.1
	check_eq(_tension.advance(TICK, _now), &"fight_4", "and it goes badly")
	_now.health = 1.0
	_now.alive = 1
	check_eq(_tension.advance(TICK, _now), &"fight_4", "relief waits")
	_pass(Tension.LEAST_SECONDS + TICK)
	check_eq(_tension.mood, &"fight_2", "its time")
	_now.is_boss = true
	check_eq(_tension.advance(TICK, _now), &"colossus_1", "a boss")


## With no time for the calm in between, the color of a wave comes with it, and not later.
func test_a_wave_brings_its_color_at_once() -> void:
	_now.wave = 6
	_now.alive = 5
	check_eq(_tension.advance(TICK, _now), &"fight_2")
	_now.event = &"swarm"
	check_eq(_tension.advance(TICK, _now), &"fight_2", "only the color, in the middle of one: it waits")
	_now.wave = 7
	check_eq(_tension.advance(TICK, _now), &"swarm_2", "it is another wave")


## One enemy who comes and goes at the edge of a step changes nothing.
func test_a_little_does_not_change_it() -> void:
	_now.wave = 3
	_now.alive = 4
	_pass(10.0)
	var before: StringName = _tension.mood
	var changes: int = 0
	for i: int in 60:
		_now.alive = 3 + i % 2
		_pass(Tension.LEAST_SECONDS + TICK)
		changes += int(_tension.mood != before)
		before = _tension.mood
	check(changes <= 1, "%d changes" % changes)


func test_between_waves_it_rests() -> void:
	_now.alive = 3
	_pass(10.0)
	_now.alive = 0
	_now.is_break = true
	_now.break_left = 3.0
	check_eq(_tension.advance(TICK, _now), &"calm")


func test_before_a_boss_there_is_a_silence_and_after_it_another_one() -> void:
	_now.wave = 4
	_now.alive = 2
	_pass(10.0)
	_now.alive = 0
	_now.is_break = true
	_now.is_boss_next = true
	var silent: float = 0.0
	for i: int in 30:
		_now.break_left = WaveDirector.BREAK_SECONDS - i * TICK
		silent += TICK * int(_tension.advance(TICK, _now) == Tension.STILL)
	check_near(silent, 1.5, 0.11, "the last second and a half, of which the music takes a part to leave")
	_now = Tension.Moment.new()
	_now.wave = 5
	_now.is_boss = true
	_now.alive = 1
	check_eq(_tension.advance(TICK, _now), &"colossus_1", "what breaks it is the boss, at once")
	_pass(3.0)
	check_eq(_tension.mood, &"colossus_1")
	_now.alive = 0
	_now.is_break = true
	_now.break_left = 3.0
	check_eq(_tension.advance(TICK, _now), Tension.STILL, "nobody is left")
	_pass(Tension.SILENCE_AFTER + TICK)
	check_eq(_tension.mood, &"calm", "and it goes on")


## Never by surprise: whatever happens, not while somebody can hurt.
func test_there_is_no_silence_in_a_fight() -> void:
	for wave: int in range(1, 25):
		for alive: int in 9:
			_now.wave = wave
			_now.alive = alive
			_now.is_boss = WaveDirector.is_boss_wave(wave)
			_now.is_boss_next = WaveDirector.is_boss_wave(wave + 1)
			_now.break_left = 0.5
			_tension.reset()
			check(_tension.advance(TICK, _now) != Tension.STILL, "wave %d, %d of them" % [wave, alive])


func test_the_director_tells_how_much_is_left_of_a_break() -> void:
	var director: WaveDirector = WaveDirector.new()
	check_eq(director.break_left(), 0.0, "there is none")
	for i: int in 200:
		director.tick(1.0, 0)
		if director.cleared == director.wave:
			break
	check_near(director.break_left(), WaveDirector.BREAK_SECONDS - 1.0)
	director.tick(0.5, 0)
	check_near(director.break_left(), WaveDirector.BREAK_SECONDS - 1.5)


## From nothing, after a while like that.
func _asked(wave: int, alive: int, health: float, event: StringName = &"") -> StringName:
	_tension.reset()
	_now = Tension.Moment.new()
	_now.wave = wave
	_now.alive = alive
	_now.health = health
	_now.event = event
	return _tension.advance(TICK, _now)


func _pass(seconds: float) -> void:
	for i: int in ceili(seconds / TICK):
		_tension.advance(TICK, _now)
