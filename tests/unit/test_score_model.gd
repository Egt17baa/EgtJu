extends TestCase


func test_multiplier_by_combo() -> void:
	var model: ScoreModel = ScoreModel.new()
	check_eq(model.multiplier(), 1, "without kills")
	var expected: Array[int] = [1, 1, 2, 2, 3]
	for i: int in expected.size():
		model.register_kill(100)
		check_eq(model.combo, i + 1)
		check_eq(model.multiplier(), expected[i], "kill %d" % (i + 1))


func test_multiplier_is_capped() -> void:
	var model: ScoreModel = ScoreModel.new()
	for i: int in 22:
		model.register_kill(1)
	check_eq(model.multiplier(), 11)
	for i: int in 30:
		model.register_kill(1)
	check_eq(model.multiplier(), 12)


func test_register_kill_returns_gained_points() -> void:
	var model: ScoreModel = ScoreModel.new()
	check_eq(model.register_kill(100), 100)
	check_eq(model.register_kill(100), 100)
	check_eq(model.register_kill(100), 200)
	check_eq(model.score, 400)


func test_combo_expires_after_window() -> void:
	var model: ScoreModel = ScoreModel.new()
	model.register_kill(100)
	for i: int in 180:
		model.tick(1.0 / 60.0)
	check_eq(model.combo, 1, "at 3.0 s")
	model.tick(1.0 / 60.0)
	check_eq(model.combo, 0, "past 3.0 s")
	check_eq(model.multiplier(), 1)
	check_eq(model.score, 100, "score is kept")


func test_kill_renews_window() -> void:
	var model: ScoreModel = ScoreModel.new()
	model.register_kill(100)
	model.tick(2.9)
	model.register_kill(100)
	model.tick(2.9)
	check_eq(model.combo, 2)


func test_break_combo() -> void:
	var model: ScoreModel = ScoreModel.new()
	for i: int in 3:
		model.register_kill(100)
	model.break_combo()
	check_eq(model.combo, 0)
	check_eq(model.multiplier(), 1)
	check_eq(model.score, 400)
