extends TestCase


func test_damage_applies() -> void:
	var model: HealthModel = HealthModel.new()
	check_near(model.current, 100.0)
	check(model.damage(30.0), "applied")
	check_near(model.current, 70.0)
	check(not model.is_dead(), "alive")


func test_invalid_damage_is_ignored() -> void:
	var model: HealthModel = HealthModel.new()
	for amount: float in [-5.0, 0.0, NAN] as Array[float]:
		check(not model.damage(amount), "damage %s ignored" % amount)
		check_eq(model.current, 100.0)
	check(model.damage(10.0), "ignored damage gives no invulnerability")


func test_invulnerability_lasts_half_a_second() -> void:
	var model: HealthModel = HealthModel.new()
	model.damage(10.0)
	for i: int in 29:
		model.tick(1.0 / 60.0)
	check(not model.damage(10.0), "29 ticks later")
	check_near(model.current, 90.0)
	model.tick(1.0 / 60.0)
	check(model.damage(10.0), "0.5 s later")
	check_near(model.current, 80.0)


func test_some_damage_ignores_the_invulnerability() -> void:
	var model: HealthModel = HealthModel.new()
	model.damage(10.0)
	check(model.damage(30.0, true), "right after a hit")
	check_eq(model.current, 60.0)
	for i: int in 29:
		model.tick(1.0 / 60.0)
	check(not model.damage(10.0), "and it starts a new window")
	model.tick(1.0 / 60.0)
	check(model.damage(10.0), "of 0.5 s")


func test_health_never_goes_below_zero() -> void:
	var model: HealthModel = HealthModel.new()
	check(model.damage(250.0), "applied")
	check_eq(model.current, 0.0)
	check(model.is_dead(), "dead")
	model.tick(1.0)
	check(not model.damage(10.0), "the dead take no damage")
	check_eq(model.current, 0.0)


func test_heals_up_to_the_maximum() -> void:
	var health: HealthModel = HealthModel.new()
	health.damage(60.0)
	health.heal(35.0)
	check_eq(health.current, 75.0)
	health.heal(35.0)
	check_eq(health.current, HealthModel.MAX)


func test_healing_ignores_nonsense_and_does_not_revive() -> void:
	var health: HealthModel = HealthModel.new()
	health.damage(60.0)
	for bad: float in [NAN, -5.0, 0.0] as Array[float]:
		health.heal(bad)
		check_eq(health.current, 40.0, str(bad))
	health.damage(100.0, true)
	health.heal(50.0)
	health.enter_combat()
	check(health.is_dead(), "still dead")


func test_enters_a_combat_with_a_minimum() -> void:
	var health: HealthModel = HealthModel.new()
	health.damage(80.0)
	health.enter_combat()
	check_eq(health.current, HealthModel.COMBAT_MINIMUM)
	health.heal(20.0)
	health.enter_combat()
	check_eq(health.current, HealthModel.COMBAT_MINIMUM + 20.0, "never takes any away")
