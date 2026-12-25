extends TestCase


func test_the_numbers_of_every_level() -> void:
	var expected: Dictionary[StringName, Array] = {
		&"capacity": ["Capacidad 100 → 125", "Capacidad 125 → 150"],
		&"wide_magnet": ["Imán 10 m → 12,5 m", "Imán 12,5 m → 15 m"],
		&"double_launch": ["Piezas por lanzamiento 1 → 2"],
		&"blast": ["Onda 3 m, 30 % del daño", "Onda 3 m → 4,5 m, 30 % → 45 % del daño"],
		&"tough_shield": ["Aguanta 1 → 2 disparos"],
		&"repair": ["+35 de vida ahora y tras cada combate", "+35 → +60 de vida ahora y tras cada combate"],
		&"fast_legs": ["Velocidad 9 → 10 m/s", "Velocidad 10 → 11 m/s"],
		&"late_overload": ["Sobrecarga 2 s → 3 s", "Sobrecarga 3 s → 4 s"],
	}
	for id: StringName in UpgradeModel.IDS:
		check_eq(expected[id].size(), UpgradeModel.max_level(id), id)
		for level: int in UpgradeModel.max_level(id):
			check_eq(UpgradeText.numbers(id, level), expected[id][level])


func test_the_endless_mode_has_no_fights_but_waves() -> void:
	for id: StringName in UpgradeModel.IDS:
		check(not UpgradeText.numbers(id, 0, true).contains("combate"), id)
		check(not DialogueScript.load_default().upgrade_text(id, true).contains("combate"), id)
	check_eq(UpgradeText.numbers(&"repair", 0, true), "+35 de vida ahora y tras cada oleada")


func test_numbers_as_in_spanish() -> void:
	var expected: Dictionary[float, String] = {0.0: "0", 3.0: "3", 12.5: "12,5", 30.000001: "30", 0.25: "0,25", 100.0: "100"}
	for value: float in expected:
		check_eq(UpgradeText.number(value), expected[value])
