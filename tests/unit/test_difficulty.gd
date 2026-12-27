extends TestCase


func test_medium_changes_nothing() -> void:
	var medium: Difficulty = Difficulty.new()
	check_eq(medium.level, Difficulty.Level.MEDIUM, "the one by default")
	check_eq([medium.damage, medium.warning, medium.rest, medium.health, medium.aiming], [1.0, 1.0, 1.0, 1.0, 2])
	for seconds: float in [0.2, 0.7, 0.95, 1.1, 1.375, 2.375] as Array[float]:
		check(medium.warned(seconds) == seconds and medium.warned(seconds, Difficulty.LEAST_ESCAPE) == seconds, "to the last bit")


func test_each_level_is_harder_than_the_one_before() -> void:
	check_eq(Difficulty.NAMES.map(Texts.of), ["Fácil", "Medio fácil", "Medio", "Medio difícil", "Difícil"] as Array[String])
	for level: int in range(1, Difficulty.NAMES.size()):
		var easier: Difficulty = Difficulty.new(level - 1)
		var harder: Difficulty = Difficulty.new(level)
		check_eq(harder.level, level)
		check(harder.damage > easier.damage and harder.warning < easier.warning and harder.rest < easier.rest
				and harder.health > easier.health and harder.aiming >= easier.aiming, harder.title())


func test_no_warning_is_too_short() -> void:
	for level: int in Difficulty.Level.values() as Array[int]:
		var difficulty: Difficulty = Difficulty.new(level)
		for seconds: float in [0.7, 0.95, 1.1, 1.375] as Array[float]:
			check(difficulty.warned(seconds) >= 0.5, "to react")
			check(difficulty.warned(seconds, 0.9) >= minf(seconds, 0.9), "to get out")
	check_near(Difficulty.new(Difficulty.Level.HARD).warned(0.6), 0.5)
	check_near(Difficulty.new(Difficulty.Level.EASY).warned(1.0), 1.0 * Difficulty.new(Difficulty.Level.EASY).warning)


func test_nonsense_is_within_the_levels() -> void:
	check_eq(Difficulty.new(-3).level, Difficulty.Level.EASY)
	check_eq(Difficulty.new(99).level, Difficulty.Level.HARD)
