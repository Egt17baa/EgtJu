extends TestCase


func test_without_upgrades_the_game_plays_as_always() -> void:
	var model: UpgradeModel = UpgradeModel.new()
	check_eq(model.value(&"capacity"), VortexModel.CAPACITY)
	check_eq(model.value(&"overload_seconds"), VortexModel.OVERLOAD_SECONDS)
	# The core cannot depend on these classes, so its copies must match.
	check_eq(model.value(&"pull_radius"), Vortex.PULL_RADIUS)
	check_eq(model.value(&"move_speed"), Player.BASE_SPEED)
	check_eq(model.value(&"launch_count"), 1.0)
	check_eq(model.value(&"shield_hits"), 1.0)
	for stat: StringName in [&"blast_radius", &"blast_ratio", &"repair"] as Array[StringName]:
		check_eq(model.value(stat), 0.0, stat)


func test_each_level_improves_its_stats_up_to_the_cap() -> void:
	for stat: StringName in UpgradeModel.STATS:
		var id: StringName = UpgradeModel.STATS[stat]["upgrade"]
		check(id in UpgradeModel.IDS, "%s belongs to an upgrade" % stat)
		var model: UpgradeModel = UpgradeModel.new()
		var before: float = model.value(stat)
		for i: int in UpgradeModel.max_level(id):
			model.take(id)
			check(model.value(stat) > before, "%s gets better" % stat)
			before = model.value(stat)
		check_eq(before, UpgradeModel.cap(stat))
		for i: int in 5:
			model.take(id)
		check_eq(model.level(id), UpgradeModel.max_level(id))
		check_eq(model.value(stat), UpgradeModel.cap(stat), "%s stays at its cap" % stat)


func test_everything_together_stays_within_the_limits() -> void:
	var model: UpgradeModel = _with_everything()
	check(model.value(&"capacity") <= 150.0, "load")
	check(model.value(&"pull_radius") <= 15.0, "pull")
	check(model.value(&"overload_seconds") <= 4.0, "overload")
	check(model.value(&"move_speed") <= 11.0, "speed")
	check(model.value(&"launch_count") <= 2.0, "launches")
	check(model.value(&"shield_hits") <= 2.0, "shield")
	check(model.value(&"repair") < HealthModel.MAX, "never a full repair")
	# The blast of the hardest hit does not destroy a healthy drone on its own.
	var hardest: float = Debris.MASSES.max() * VortexModel.DAMAGE_PER_MASS * 2.0
	check(hardest * model.value(&"blast_ratio") < Drone.HEALTH, "blast damage")


func test_offers_three_different_upgrades() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var offered: Dictionary[StringName, bool] = {}
	for i: int in 200:
		rng.seed = i
		var offer: Array[StringName] = UpgradeModel.new().offer(rng)
		check_eq(offer.size(), 3)
		check(offer[0] != offer[1] and offer[1] != offer[2] and offer[0] != offer[2], "different: %s" % [offer])
		for id: StringName in offer:
			offered[id] = true
	check_eq(offered.size(), UpgradeModel.IDS.size(), "all of them can come up")


func test_the_same_seed_gives_the_same_offer() -> void:
	var a: RandomNumberGenerator = RandomNumberGenerator.new()
	var b: RandomNumberGenerator = RandomNumberGenerator.new()
	a.seed = 7
	b.seed = 7
	check_eq(UpgradeModel.new().offer(a), UpgradeModel.new().offer(b))


func test_never_offers_what_is_at_its_cap() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	var model: UpgradeModel = UpgradeModel.new()
	var taken: int = 0
	var offer: Array[StringName] = model.offer(rng)
	while not offer.is_empty():
		for id: StringName in offer:
			check(model.level(id) < UpgradeModel.max_level(id), "%s can still be taken" % id)
		model.take(offer[0])
		taken += 1
		offer = model.offer(rng)
	check(taken >= 8, "everything ran out after %d" % taken)
	check_eq(model.levels(), _with_everything().levels())


func test_an_unknown_upgrade_changes_nothing() -> void:
	var model: UpgradeModel = UpgradeModel.new()
	model.take(&"nothing")
	check_eq(model.level(&"nothing"), 0)
	check_eq(model.levels(), UpgradeModel.new().levels())


func test_restores_its_own_levels() -> void:
	var model: UpgradeModel = UpgradeModel.new()
	model.take(&"capacity")
	model.take(&"capacity")
	model.take(&"blast")
	var other: UpgradeModel = UpgradeModel.new()
	check(other.restore(model.levels()), "restored")
	check_eq(other.levels(), model.levels())
	check_eq(other.value(&"capacity"), model.value(&"capacity"))


func test_invalid_levels_leave_it_without_upgrades() -> void:
	var none: Dictionary[StringName, int] = UpgradeModel.new().levels()
	for bad: Variant in [-1, 99, 1.0, NAN, INF, "1", true, null, [], {}] as Array[Variant]:
		var levels: Dictionary = {}
		levels.assign(none)
		levels[&"capacity"] = bad
		var model: UpgradeModel = _with_everything()
		check(not model.restore(levels), "rejects %s" % [bad])
		check_eq(model.levels(), none)
	var unknown: Dictionary = {}
	unknown.assign(none)
	unknown[&"nothing"] = 1
	check(not UpgradeModel.new().restore(unknown), "unknown upgrade")
	check(not UpgradeModel.new().restore({}), "missing upgrades")


func _with_everything() -> UpgradeModel:
	var model: UpgradeModel = UpgradeModel.new()
	for id: StringName in UpgradeModel.IDS:
		for i: int in UpgradeModel.max_level(id):
			model.take(id)
	return model
