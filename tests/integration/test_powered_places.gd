extends TestCase
## What the energy of a generator adds to a place of the endless mode. Without it, a place is as it always was: power adds
## light, and its lack never takes any.

const PLACES: Array[StringName] = [&"reactor", &"cargo_deck", &"hangar", &"yard", &"plaza", &"beach"]
const STEPS: Array[float] = [0.0, 0.25, 0.5, 0.75, 1.0]
## At a glance: the lines of light, by nearly half at least; the painted lamps, less, or a cyan one would turn green; the
## rest, a little, so that nothing burns.
const LEAST_LAMPS: float = 1.4
const LEAST_PAINTED: float = 1.2
const MOST_PAINTED: float = 1.35
const MOST_LIGHT: float = 1.3

var _level: Level


func test_power_only_adds_light() -> void:
	for title: StringName in PLACES:
		await _setup(title)
		var before: Dictionary[String, float] = _lights()
		var last: Dictionary[String, float] = before
		for amount: float in STEPS:
			_level.set_power(amount)
			var now: Dictionary[String, float] = _lights()
			for what: String in now:
				check(now[what] >= last[what] - 0.0001, "%s: %s goes down at %.2f, from %.3f to %.3f" % [title, what, amount, last[what], now[what]])
			last = now
		var painted: float = last["lamps"] / before["lamps"]
		check(painted >= LEAST_PAINTED and painted <= MOST_PAINTED, "%s: its painted lamps are %.2f times what they were" % [title, painted])
		if "tubes" in last:
			check(last["tubes"] >= before["tubes"] * LEAST_LAMPS, "%s: its lines are seen to be powered" % title)
		for what: String in ["light", "key"] as Array[String]:
			check(last[what] > before[what] and last[what] <= before[what] * MOST_LIGHT, "%s: %s, from %.3f to %.3f" % [title, what, before[what], last[what]])
		_level.set_power(0.0)
		check_eq(_lights(), before, "%s: without power it is as always" % title)
		_teardown()


func test_no_power_is_as_always() -> void:
	for title: StringName in PLACES:
		await _setup(title)
		var before: Dictionary[String, float] = _lights()
		_level.set_power(0.0)
		check_eq(_lights(), before, "%s" % title)
		_level.set_power(-3.0)
		check_eq(_lights(), before, "%s: under nothing there is nothing" % title)
		_level.set_power(1.0)
		var full: Dictionary[String, float] = _lights()
		_level.set_power(9.0)
		check_eq(_lights(), full, "%s: nor over all of it" % title)
		_teardown()


## A blackout still takes the light of a place that has power, and gives back what it had.
func test_a_blackout_of_a_powered_place() -> void:
	for title: StringName in [&"reactor", &"cargo_deck", &"plaza"] as Array[StringName]:
		await _setup(title)
		_level.set_power(1.0)
		var full: Dictionary[String, float] = _lights()
		_level.blackout = 1.0
		check(_lights()["lamps"] < full["lamps"], "%s: its lamps go down" % title)
		_level.blackout = 0.0
		check_eq(_lights(), full, "%s: and come back" % title)
		_teardown()


## The quality can change while it is powered.
func test_the_quality_keeps_the_power() -> void:
	await _setup(&"reactor")
	_level.apply_quality(SettingsData.Quality.HIGH)
	var calm: float = _level.look.environment.glow_intensity
	_level.set_power(1.0)
	var full: float = _level.look.environment.glow_intensity
	check(full > calm, "the lamps glow more")
	_level.apply_quality(SettingsData.Quality.LOW)
	_level.apply_quality(SettingsData.Quality.HIGH)
	check_near(_level.look.environment.glow_intensity, full, 0.0001, "it glows the same after going and coming back")
	_teardown()


## What tells how much light there is of each kind.
func _lights() -> Dictionary[String, float]:
	var look: Look = _level.look
	var found: Dictionary[String, float] = {"key": look.key.light_energy, "light": 1.0, "lamps": Look.EMISSION, "lines": 0.0,
			"glow": look.environment.glow_intensity}
	for material: ShaderMaterial in look._materials:
		found["light"] = _number(material, &"light_energy", 1.0)
		found["lamps"] = _number(material, &"lamp_energy", Look.EMISSION)
	for neon: ShaderMaterial in look._neons:
		found["lines"] = _number(neon, &"powered", 0.0)
		found["tubes"] = _number(neon, &"lamp_energy", Look.EMISSION)
	for lamp: OmniLight3D in look._lamps:
		found["lamp %s" % lamp.position] = lamp.light_energy
	return found


static func _number(material: ShaderMaterial, title: StringName, otherwise: float) -> float:
	var value: Variant = material.get_shader_parameter(title)
	return otherwise if value == null else value as float


func _setup(title: StringName) -> void:
	_level = Place.create(title) as Level
	tree.root.add_child(_level)
	await tree.physics_frame


func _teardown() -> void:
	_level.free()
