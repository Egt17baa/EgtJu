extends TestCase
## What moves by itself in the places: only the high quality pays for it, and it has a limit.

## Those with machines. Out in the open and in the garden there are other things that move.
const PLACES: Array[StringName] = [&"reactor", &"cargo_deck", &"hangar"]
const MOST_DRAWS: int = 6
const MOST_TRIANGLES: int = 3000
## Nothing that is not solid may look so: a display hangs from a wall, over the head of anybody.
const LEAST_HEIGHT: float = 3.0

var _level: Level


func test_only_the_high_quality_has_it() -> void:
	for title: StringName in PLACES:
		await _setup(title)
		for quality: SettingsData.Quality in [SettingsData.Quality.HIGH, SettingsData.Quality.MEDIUM, SettingsData.Quality.LOW] as Array[SettingsData.Quality]:
			_level.apply_quality(quality)
			check_eq(_level.look.life.is_visible_in_tree(), quality == SettingsData.Quality.HIGH, "%s, quality %d" % [title, quality])
		_teardown()


func test_it_is_cheap() -> void:
	for title: StringName in PLACES:
		await _setup(title)
		var parts: Array[MultiMeshInstance3D] = _parts()
		check(parts.size() >= 2 and parts.size() <= MOST_DRAWS, "%s: %d draws" % [title, parts.size()])
		var triangles: int = 0
		for part: MultiMeshInstance3D in parts:
			@warning_ignore("integer_division")
			triangles += part.multimesh.mesh.get_faces().size() / 3 * part.multimesh.instance_count
			check_eq(part.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s: %s throws no shadow" % [title, part.name])
		check(triangles <= MOST_TRIANGLES, "%s: %d triangles" % [title, triangles])
		_teardown()


func test_displays_hang_from_the_walls() -> void:
	for title: StringName in PLACES:
		await _setup(title)
		check(not _level.look.life.displays.is_empty(), "%s has displays" % title)
		for at: Transform3D in _level.look.life.displays:
			check(at.origin.y - at.basis.y.length() / 2.0 > LEAST_HEIGHT, "%s: the display at %s is over everybody" % [title, at.origin])
			var ground: Vector2 = Vector2(at.origin.x, at.origin.z)
			check(_level._limit_distance(ground) <= 0.0, "%s: the display at %s is out of where one walks" % [title, at.origin])
			var middle: Vector3 = _level.bounds.get_center()
			check((middle - at.origin).dot(at.basis.z) > 0.0, "%s: the display at %s looks at the room" % [title, at.origin])
		_teardown()


## The displays go with the lamps, in a blackout too, and with the energy of the station.
func test_it_goes_with_the_lamps() -> void:
	await _setup(&"reactor")
	var screen: ShaderMaterial = _level.look.life._screens[0]
	_level.blackout = 1.0
	check((screen.get_shader_parameter(&"lamps") as float) < 0.9, "in a blackout")
	_level.blackout = 0.0
	check_near(screen.get_shader_parameter(&"lamps") as float, 1.0, 0.001, "after it")
	_level.set_power(1.0)
	check_near(screen.get_shader_parameter(&"powered") as float, 1.0, 0.001, "with power")
	_teardown()


func _parts() -> Array[MultiMeshInstance3D]:
	var found: Array[MultiMeshInstance3D] = []
	found.assign(_level.look.life.find_children("*", "MultiMeshInstance3D", true, false))
	return found


func _setup(title: StringName) -> void:
	_level = Place.create(title) as Level
	tree.root.add_child(_level)
	await tree.physics_frame


func _teardown() -> void:
	_level.free()


## The rays of the core go out with it.
func test_the_rays_go_out_with_the_core() -> void:
	await _setup(&"reactor")
	var reactor: Reactor = _level as Reactor
	var full: Color = reactor._ray_material.get_shader_parameter(&"color")
	reactor.dim = 1.0
	var weak: Color = reactor._ray_material.get_shader_parameter(&"color")
	check(weak.r < full.r * 0.2, "from %.3f to %.3f" % [full.r, weak.r])
	_teardown()


## A clear layer over a floor costs: only the high quality has the one of the hangar.
func test_the_floor_of_the_hangar_is_waxed_in_high() -> void:
	await _setup(&"hangar")
	var ground: ShaderMaterial = _level.look._floors[0]
	_level.apply_quality(SettingsData.Quality.HIGH)
	check((ground.get_shader_parameter(&"polish") as float) > 0.5, "in high")
	_level.apply_quality(SettingsData.Quality.MEDIUM)
	check_eq(ground.get_shader_parameter(&"polish") as float, 0.0, "not in medium")
	_teardown()


## Each sun has its own beams, and only one of them is there.
func test_the_beams_of_the_garden_go_with_its_sun() -> void:
	await _setup(&"plaza")
	var plaza: Plaza = _level as Plaza
	for morning: bool in [false, true, false] as Array[bool]:
		plaza.set_daylight(1.0 if morning else 0.0)
		var first: Color = plaza._beams[0].get_shader_parameter(&"color")
		var second: Color = plaza._beams[1].get_shader_parameter(&"color")
		check((first.r == 0.0) == morning and (second.r > 0.0) == morning, "morning %s: %s and %s" % [morning, first, second])
	plaza.set_daylight(0.5)
	check_eq((plaza._beams[0].get_shader_parameter(&"color") as Color).r, 0.0, "none between one and the other")
	_teardown()
