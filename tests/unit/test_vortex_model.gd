extends TestCase

const STEP: float = 1.0 / 60.0


func _model(masses: Array[float]) -> VortexModel:
	var model: VortexModel = VortexModel.new()
	for i: int in masses.size():
		model.try_absorb(i + 1, masses[i])
	return model


## Ticks the model and returns the 1-based ticks in which it burst.
func _burst_ticks(model: VortexModel, ticks: int) -> Array[int]:
	var bursts: Array[int] = []
	for i: int in ticks:
		if model.tick(STEP):
			bursts.append(i + 1)
	return bursts


func test_absorbs_valid_items_in_order() -> void:
	var model: VortexModel = VortexModel.new()
	check(model.try_absorb(7, 20.0), "first item accepted")
	check(model.try_absorb(3, 30.0), "second item accepted")
	check_eq(model.item_ids(), [7, 3] as Array[int])
	check_near(model.load_mass(), 50.0)
	check_near(model.load_ratio(), 0.5)


func test_rejects_repeated_id() -> void:
	var model: VortexModel = _model([5.0])
	check(not model.try_absorb(1, 9.0), "repeated id rejected")
	check_near(model.load_mass(), 5.0)


func test_rejects_invalid_mass() -> void:
	var model: VortexModel = VortexModel.new()
	for mass: float in [0.0, -1.0, NAN, INF, -INF] as Array[float]:
		check(not model.try_absorb(1, mass), "mass %s rejected" % mass)
	check_eq(model.item_ids().size(), 0)


func test_rejects_item_25() -> void:
	var model: VortexModel = VortexModel.new()
	for id: int in 24:
		check(model.try_absorb(id, 1.0), "item %d accepted" % id)
	check(not model.try_absorb(24, 1.0), "item 25 rejected")
	check_eq(model.item_ids().size(), 24)


func test_load_ratio_has_no_upper_limit() -> void:
	check_near(_model([100.0, 150.0]).load_ratio(), 2.5)


func test_speed_multiplier() -> void:
	check_near(_model([]).speed_multiplier(), 1.0)
	check_near(_model([50.0]).speed_multiplier(), 0.9)
	check_near(_model([100.0]).speed_multiplier(), 0.8)
	check_near(_model([100.0, 80.0]).speed_multiplier(), 0.8)


func test_launch_takes_heaviest_with_damage_from_previous_load() -> void:
	var model: VortexModel = _model([20.0, 30.0])
	var shot: Dictionary = model.launch()
	check_eq(shot.get("id"), 2)
	check_near(shot.get("mass", 0.0), 30.0)
	check_near(shot.get("damage", 0.0), 90.0)
	check_eq(model.item_ids(), [1] as Array[int])


func test_launch_damage_bonus_is_capped() -> void:
	check_near(_model([100.0, 100.0]).launch().get("damage", 0.0), 400.0)


func test_launch_tie_takes_oldest() -> void:
	check_eq(_model([5.0, 9.0, 9.0]).launch().get("id"), 2)


func test_launch_empty_returns_nothing_and_does_not_start_interval() -> void:
	var model: VortexModel = VortexModel.new()
	check_eq(model.launch(), {})
	model.try_absorb(1, 5.0)
	check_eq(model.launch().get("id"), 1)


func test_launch_interval() -> void:
	var model: VortexModel = _model([5.0, 5.0, 5.0])
	model.launch()
	check_eq(model.launch(), {}, "same tick")
	model.tick(0.11)
	check_eq(model.launch(), {}, "after 0.11 s")
	model.tick(0.01)
	check_eq(model.launch().get("id"), 2, "after 0.12 s")


func test_shield_removes_lightest() -> void:
	var model: VortexModel = _model([5.0, 2.0, 9.0])
	check_eq(model.shield_hit(), 2)
	check_eq(model.item_ids(), [1, 3] as Array[int])


func test_shield_empty() -> void:
	check_eq(VortexModel.new().shield_hit(), -1)


func test_remove() -> void:
	var model: VortexModel = _model([5.0, 2.0])
	model.remove(1)
	model.remove(99)
	check_eq(model.item_ids(), [2] as Array[int])
	check_near(model.load_mass(), 2.0)


func test_release_all() -> void:
	var model: VortexModel = _model([80.0, 40.0])
	model.tick(1.0)
	check_eq(model.release_all(), [1, 2] as Array[int])
	check_eq(model.item_ids().size(), 0)
	check_near(model.load_mass(), 0.0)
	check_near(model.overload_progress(), 0.0)


func test_exact_capacity_does_not_overload() -> void:
	var model: VortexModel = _model([60.0, 40.0])
	check_eq(_burst_ticks(model, 300), [] as Array[int])
	check_near(model.overload_progress(), 0.0)


func test_overload_bursts_once_after_two_seconds() -> void:
	var model: VortexModel = _model([60.0, 41.0])
	check_eq(_burst_ticks(model, 60), [] as Array[int])
	check_near(model.overload_progress(), 0.5)
	check_eq(_burst_ticks(model, 400), [60] as Array[int])
	check_near(model.overload_progress(), 1.0)
	check_eq(model.item_ids().size(), 2, "bursting does not empty the model")


func test_dropping_load_restarts_overload() -> void:
	var model: VortexModel = _model([60.0, 41.0])
	model.tick(1.9)
	# Below capacity and back above it without a tick in between.
	model.remove(2)
	model.try_absorb(3, 41.0)
	check_near(model.overload_progress(), 0.0)
	check(not model.tick(1.9), "the counter restarted")
	check(model.tick(0.1), "bursts after two new seconds")


func test_dropping_load_but_still_over_capacity_keeps_counting() -> void:
	var model: VortexModel = _model([100.0, 20.0, 5.0])
	model.tick(1.5)
	model.shield_hit()
	check(model.tick(0.5), "bursts at two seconds in total")


func test_can_burst_again_after_release() -> void:
	var model: VortexModel = _model([101.0])
	check(model.tick(2.0), "first burst")
	model.release_all()
	model.try_absorb(1, 101.0)
	check(not model.tick(1.0), "not yet")
	check(model.tick(1.0), "second burst")


func test_orbit_offsets_stay_in_shell() -> void:
	for count: int in [1, 2, 7, 24] as Array[int]:
		for time: float in [0.0, 1.3, 77.7, 3600.0] as Array[float]:
			for index: int in count:
				var offset: Vector3 = VortexModel.orbit_offset(index, count, time)
				var distance: float = offset.length()
				check(offset.is_finite() and distance >= 1.8 and distance <= 3.2,
						"offset %s of %d/%d at %s" % [offset, index, count, time])


func test_orbit_offsets_are_separated() -> void:
	for time: float in [0.0, 12.3] as Array[float]:
		var closest: float = INF
		for a: int in 24:
			for b: int in range(a + 1, 24):
				closest = minf(closest, VortexModel.orbit_offset(a, 24, time)
						.distance_to(VortexModel.orbit_offset(b, 24, time)))
		check(closest >= 0.3, "closest pair at %s s is %s apart" % [time, closest])


func test_orbit_moves() -> void:
	check(VortexModel.orbit_offset(0, 3, 0.0).distance_to(
			VortexModel.orbit_offset(0, 3, 0.5)) > 0.1, "the orbit turns with time")


func test_more_capacity_allows_more_load_without_hitting_less() -> void:
	var model: VortexModel = VortexModel.new()
	model.capacity = 150.0
	model.try_absorb(1, 60.0)
	model.try_absorb(2, 60.0)
	check_near(model.load_ratio(), 0.8)
	check_near(model.speed_multiplier(), 1.0 - VortexModel.FULL_LOAD_SLOWDOWN * 0.8)
	check(not model.tick(10.0), "120 is not an overload")
	check_near(model.launch()["damage"], 60.0 * VortexModel.DAMAGE_PER_MASS * 2.0)
	model.try_absorb(3, 91.0)
	check(model.tick(VortexModel.OVERLOAD_SECONDS), "151 is")


func test_capacity_gained_while_overloaded_ends_the_overload() -> void:
	var model: VortexModel = VortexModel.new()
	model.try_absorb(1, 120.0)
	model.tick(1.0)
	model.capacity = 125.0
	model.tick(0.1)
	check_eq(model.overload_progress(), 0.0)


func test_a_late_overload_waits_longer() -> void:
	var model: VortexModel = VortexModel.new()
	model.overload_seconds = 4.0
	model.try_absorb(1, 101.0)
	check(not model.tick(3.0), "not yet")
	check_near(model.overload_progress(), 0.75)
	check(model.tick(1.0), "now")


func test_a_tough_piece_stops_several_hits() -> void:
	var model: VortexModel = VortexModel.new()
	model.shield_hits = 2
	model.try_absorb(1, 5.0)
	model.try_absorb(2, 9.0)
	check_eq(model.shield_hit(), 1)
	check(model.has_item(1), "it holds")
	check_eq(model.shield_hit(), 1)
	check(not model.has_item(1), "it breaks")
	check_eq(model.shield_hit(), 2)
	# A piece that comes back is as good as new.
	model.remove(2)
	model.try_absorb(2, 9.0)
	model.shield_hit()
	check(model.has_item(2), "no old damage")
	model.release_all()
	model.try_absorb(2, 9.0)
	model.shield_hit()
	check(model.has_item(2), "no old damage after letting go")


func test_a_volley_launches_as_many_pieces_as_the_upgrade_says() -> void:
	var model: VortexModel = _model([5.0, 20.0, 10.0])
	check_eq(model.launch_volley().size(), 1, "one by default")
	model.launch_count = 2
	check_eq(model.launch_volley(), [], "not before the interval")
	model.tick(VortexModel.LAUNCH_INTERVAL)
	var volley: Array[Dictionary] = model.launch_volley()
	check_eq(volley.size(), 2)
	check_eq(volley[0]["id"], 3, "the heaviest first")
	check_eq(volley[1]["id"], 1)
	check_near(volley[0]["damage"], 10.0 * VortexModel.DAMAGE_PER_MASS * 1.15)
	check_near(volley[1]["damage"], 5.0 * VortexModel.DAMAGE_PER_MASS * 1.05)
	model.try_absorb(9, 5.0)
	check_eq(model.launch_volley(), [], "one interval for both")
	model.tick(VortexModel.LAUNCH_INTERVAL)
	check_eq(model.launch_volley().size(), 1, "no more than there are")
	model.tick(VortexModel.LAUNCH_INTERVAL)
	check_eq(model.launch_volley(), [], "none left")
	model.try_absorb(10, 5.0)
	model.try_absorb(11, 5.0)
	check_eq(model.launch()["id"], 10, "a single launch is still one piece")
	check_eq(model.item_ids(), [11] as Array[int])


func test_gives_the_heaviest_item_away() -> void:
	var model: VortexModel = VortexModel.new()
	check_eq([model.heaviest_mass(), model.give_heaviest()], [0.0, -1], "empty")
	model.try_absorb(1, 5.0)
	model.try_absorb(2, 12.0)
	model.try_absorb(3, 3.0)
	check_eq(model.heaviest_mass(), 12.0)
	check_eq(model.give_heaviest(), 2)
	check_eq(model.load_mass(), 8.0, "it weighs no more")
	check_eq(model.item_ids(), [1, 3] as Array[int])
	model.launch_count = 1
	check(not model.launch_volley().is_empty(), "and it is no launch: the next one does not wait")
