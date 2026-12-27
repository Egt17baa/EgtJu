extends Node3D
## Development aid: draws things alone, before a plain background, and measures them. See tools/check_look.sh.

## Pure green and nothing like it in what is drawn, to know what is seen through.
const BACKGROUND: Color = Color(0.0, 1.0, 0.0)
const AWAY: float = 4.2
const ORBIT_AWAY: float = 1.7
## From here a robot is drawn with what makes it be seen from afar.
const FAR_AWAY: float = 16.0
## One of so many pixels is measured. Not an even number: what thins out does it in squares of four.
const STEP: int = 3
## Until the light is still.
const SETTLE_FRAMES: int = 30
const RED: Color = Color(0.8, 0.06, 0.03)

var _camera: Camera3D = Camera3D.new()
var _shots: String = ""
var _failed: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots = arg.trim_prefix("--shots=")
	Settings.path = "user://check_look_%d.cfg" % OS.get_process_id()
	Settings.data = SettingsData.new()
	Settings.data.quality = SettingsData.Quality.HIGH
	Settings.apply()
	_light_up()
	await _check_quality()
	# The one of the texture, that the special ones share, and the one that walks.
	await _check_robot("robot", load("res://assets/godot_tps_demo/enemies/walker.res") as Mesh, _is_red)
	await _check_robot("sentinel", Walker.MESH, _is_amber)
	await _check_robot("escort", Escort.ESCORT_MESH, _is_green)
	# These look to -Z, and draw less: how large each one is made, and how much of the picture it has to be.
	await _check_robot("drone", Drone.MESH, _is_crimson, -1.3, 0.05)
	await _check_robot("hunter", Hunter.MESH, _is_violet, -1.7, 0.05)
	await _check_robot("sniper", Sniper.MESH, _is_pink, -1.1, 0.02)
	await _check_large("demoledor", Miniboss.BOSS_MESH, 1.15, {&"shoots": [0.0, 1.0]})
	await _check_large("guardian", Guardian.MESH, 2.9, {&"weapon": [0.0, 1.0, 2.0]})
	await _check_debris()
	Settings.set_process(false)
	print("LOOK: OK" if _failed == 0 else "LOOK: %d FAILED" % _failed)
	AppExit.quit(get_tree(), 0 if _failed == 0 else 1)


func _light_up() -> void:
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = BACKGROUND
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.7
	world.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.5, 0.0)
	add_child(sun)
	_camera.fov = 50.0
	add_child(_camera)
	_camera.make_current()


## The real value that the shaders get, which only they can read: as the brightness of a square.
func _check_quality() -> void:
	var square: MeshInstance3D = MeshInstance3D.new()
	square.mesh = QuadMesh.new()
	var probe: ShaderMaterial = ShaderMaterial.new()
	probe.shader = Shader.new()
	probe.shader.code = "shader_type spatial; render_mode unshaded; global uniform float wear_near;" \
			+ "void fragment() { ALBEDO = vec3(wear_near / 20.0); }"
	square.material_override = probe
	add_child(square)
	_camera.look_at_from_position(Vector3(0.0, 0.0, 0.5), Vector3.ZERO)
	for quality: SettingsData.Quality in [SettingsData.Quality.LOW, SettingsData.Quality.MEDIUM, SettingsData.Quality.HIGH] as Array[SettingsData.Quality]:
		Settings.data.quality = quality
		Settings.apply()
		var image: Image = await _draw("wear_%d" % quality)
		@warning_ignore("integer_division")
		var depth: float = image.get_pixel(image.get_width() / 2, image.get_height() / 2).srgb_to_linear().r * 20.0
		_check(absf(depth - Settings.WEAR_DEPTHS[quality]) < 0.6, "quality %d: what moves is worn up to %.1f m" % [quality, depth])
	square.free()


## With a negative size it is turned round.
func _check_robot(title: String, mesh: Mesh, is_painted: Callable, size: float = 1.0, least: float = 0.08) -> void:
	var robot: MeshInstance3D = MeshInstance3D.new()
	robot.mesh = mesh
	robot.transform.basis = Basis(Vector3.UP, 0.0 if size > 0.0 else PI).scaled(Vector3.ONE * absf(size))
	add_child(robot)
	var middle: Vector3 = robot.basis * robot.get_aabb().get_center()
	# It looks to its +Z.
	_camera.look_at_from_position(middle + Vector3(1.2, 0.5, AWAY), middle)
	RenderingServer.global_shader_parameter_set(&"veil_depth", 0.0)
	var calm: Image = await _draw(title)
	var solid: float = _part(calm, _is_solid)
	_check(solid > least, "the %s is drawn: %.3f of the picture" % [title, solid])
	var painted: float = _part(calm, is_painted) / solid
	_check(painted > 0.12, "it wears its color: %.2f of it" % painted)

	robot.set_instance_shader_parameter(&"alert", 1.0)
	var alert: Image = await _draw(title + "_alert")
	var hotter: float = (_mean(alert).r - _mean(calm).r) / solid
	_check(hotter > 0.12, "it turns red before it attacks: %.2f more" % hotter)
	if is_painted != _is_red:
		var quiet: float = _part(calm, _is_alarm) / solid
		var loud: float = _part(alert, _is_alarm) / solid
		_check(quiet < 0.03 and loud > 0.4, "it only looks like a warning when it is one: %.3f of it, and then %.2f" % [quiet, loud])
		# One that is of a dark red cannot be told by its color, only by how much it burns.
		if is_painted != _is_crimson:
			var left: float = _part(alert, is_painted) / solid
			_check(left < painted * 0.2, "and then nothing is left of its color: %.2f of it" % left)
	robot.set_instance_shader_parameter(&"alert", 0.0)
	if is_painted == _is_green or size < 0.0:
		# As large in the picture as from near.
		var near: float = _camera.fov
		_camera.look_at_from_position(middle + Vector3(1.2, 0.5, AWAY).normalized() * FAR_AWAY, middle)
		_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(near / 2.0)) * Vector3(1.2, 0.5, AWAY).length() / FAR_AWAY))
		var far: Image = await _draw(title + "_far")
		var part: float = _part(far, is_painted) / _part(far, _is_solid)
		_check(part > painted * 0.7, "from afar it has the same color: %.2f of it" % part)
		var alarm: float = _part(far, _is_alarm) / _part(far, _is_solid)
		_check(alarm < 0.03, "and it does not look like a warning: %.3f of it" % alarm)
		_camera.fov = near
		_camera.look_at_from_position(middle + Vector3(1.2, 0.5, AWAY), middle)

	# Only the first one can be painted in another color.
	if is_painted == _is_red:
		robot.set_instance_shader_parameter(&"accent", Color(0.1, 0.2, 1.0, 0.0001))
		var blue: Image = await _draw("accent")
		_check(_part(blue, _is_blue) / solid > 0.12, "its accent paints it: %.2f of it" % (_part(blue, _is_blue) / solid))
		_check(_part(blue, _is_red) / solid < painted * 0.25, "and nothing is left in red: %.2f of it" % (_part(blue, _is_red) / solid))
		robot.set_instance_shader_parameter(&"accent", Color(0.0, 0.0, 0.0, 0.0))

	Settings.data.quality = SettingsData.Quality.LOW
	Settings.apply()
	# The size of what is drawn changes with the quality, and only the wear is wanted here.
	get_window().scaling_3d_scale = 1.0
	get_window().msaa_3d = Viewport.MSAA_2X
	var plain: Image = await _draw(title + "_no_wear")
	Settings.data.quality = SettingsData.Quality.HIGH
	Settings.apply()
	var worn: float = _difference(calm, plain) / solid
	_check(worn > 0.008, "from near its paint is worn: %.3f" % worn)

	RenderingServer.global_shader_parameter_set(&"veil_depth", AWAY * 3.0)
	var veiled: float = _part(await _draw(title + "_veil"), _is_solid) / solid
	_check(veiled > 0.03 and veiled < 0.3, "in front of the player it is seen through: %.2f of it is left" % veiled)
	RenderingServer.global_shader_parameter_set(&"veil_depth", 0.0)
	robot.free()


## The two large machines: at rest nothing of them looks like a warning; with each thing that they strike with, most of
## them does, and their volume is still seen in it. away: how far from it, for what a small one is seen from.
func _check_large(title: String, mesh: Mesh, away: float, strikes: Dictionary[StringName, Array]) -> void:
	var robot: MeshInstance3D = MeshInstance3D.new()
	robot.mesh = mesh
	add_child(robot)
	var middle: Vector3 = robot.get_aabb().get_center()
	_camera.look_at_from_position(middle + Vector3(1.2, 0.5, AWAY) * away, middle)
	RenderingServer.global_shader_parameter_set(&"veil_depth", 0.0)
	var calm: Image = await _draw(title)
	var solid: float = _part(calm, _is_solid)
	_check(solid > 0.08, "the %s is drawn: %.3f of the picture" % [title, solid])
	var quiet: float = _part(calm, _is_alarm) / solid
	_check(quiet < 0.03, "at rest it does not look like a warning: %.3f of it" % quiet)
	var volume: float = _spread(calm)
	robot.set_instance_shader_parameter(&"alert", 1.0)
	robot.set_instance_shader_parameter(&"charge", 1.0)
	for param: StringName in strikes:
		for value: float in strikes[param]:
			robot.set_instance_shader_parameter(param, value)
			var alert: Image = await _draw("%s_alert_%d" % [title, value])
			var loud: float = _part(alert, _is_alarm) / solid
			_check(loud > 0.4, "it warns with %s %d: %.2f of it" % [param, value, loud])
			var left: float = _spread(alert) / volume
			_check(left > 0.4, "and its volume is still seen: %.2f of it" % left)
	robot.set_instance_shader_parameter(&"alert", 0.0)
	RenderingServer.global_shader_parameter_set(&"veil_depth", AWAY * away * 3.0)
	var veiled: float = _part(await _draw(title + "_veil"), _is_solid) / solid
	_check(veiled > 0.03 and veiled < 0.3, "in front of the player it is seen through: %.2f of it is left" % veiled)
	RenderingServer.global_shader_parameter_set(&"veil_depth", 0.0)
	robot.free()


## How much the brightness of what is drawn varies.
func _spread(image: Image) -> float:
	var sum: float = 0.0
	var squares: float = 0.0
	var count: int = 0
	for y: int in range(0, image.get_height(), STEP):
		for x: int in range(0, image.get_width(), STEP):
			var c: Color = image.get_pixel(x, y)
			if _is_solid(c):
				sum += c.v
				squares += c.v * c.v
				count += 1
	return sqrt(maxf(squares / maxi(count, 1) - pow(sum / maxi(count, 1), 2.0), 0.0))


func _check_debris() -> void:
	var piece: MultiMeshInstance3D = MultiMeshInstance3D.new()
	piece.multimesh = MultiMesh.new()
	piece.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	piece.multimesh.use_custom_data = true
	piece.multimesh.instance_count = 1
	piece.multimesh.mesh = BoxMesh.new()
	piece.multimesh.set_instance_transform(0, Transform3D(Basis.from_euler(Vector3(0.4, 0.6, 0.0)), Vector3.ZERO))
	piece.multimesh.set_instance_custom_data(0, Color(0.0, 0.0, 0.0, 0.0))
	add_child(piece)
	_camera.look_at_from_position(Vector3(0.0, 0.0, 2.6), Vector3.ZERO)
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_texture = _plain(RED)
	paint.normal_texture = _plain(Color(0.5, 0.5, 1.0))
	paint.ao_texture = _plain(Color(1.0, 0.6, 0.1))
	piece.material_override = DebrisView._material_like(paint)
	var steel: Image = await _draw("red_debris")
	_check(_part(steel, _is_solid) > 0.1 and _part(steel, _is_red) < 0.005, "what is red in the debris turns to steel: %.3f" % _part(steel, _is_red))

	for index: int in Debris.VARIANTS.size():
		var mesh: Mesh = Debris.variant_mesh(index)
		piece.multimesh.mesh = mesh
		piece.material_override = DebrisView._material_like(mesh.surface_get_material(0))
		var bounds: AABB = mesh.get_aabb()
		var eye: Vector3 = bounds.get_center() + Vector3(0.5, 0.6, 1.0).normalized() * bounds.size.length() * 1.3
		piece.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
		piece.multimesh.set_instance_custom_data(0, Color(0.0, 0.0, 0.0, 0.0))
		_camera.look_at_from_position(eye, bounds.get_center())
		var title: String = Debris.VARIANTS[index]["model"]
		var seen: Image = await _draw(title)
		var warm: float = _part(seen, _is_warning) / maxf(_part(seen, _is_solid), 0.001)
		_check(warm < 0.2, "%s does not look like a warning: %.2f of it" % [title, warm])

	# In orbit, in the middle of the view and closer than the character.
	piece.multimesh.mesh = BoxMesh.new()
	piece.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.5), Vector3.ZERO))
	_camera.look_at_from_position(Vector3(0.0, 0.0, ORBIT_AWAY), Vector3.ZERO)
	var whole: float = _part(await _draw("loose"), _is_solid)
	piece.multimesh.set_instance_custom_data(0, Color(1.0, 0.0, 0.0, 0.0))
	var thin: float = _part(await _draw("orbit"), _is_solid) / whole
	_check(thin < 0.4, "in orbit it does not hide what is aimed at: %.2f of it is left" % thin)
	piece.free()


func _plain(color: Color) -> ImageTexture:
	var image: Image = Image.create_empty(4, 4, true, Image.FORMAT_RGB8)
	image.fill(color)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _draw(title: String) -> Image:
	# The light takes some frames to settle: measured earlier, the same robot looks darker than in the game.
	for i: int in SETTLE_FRAMES:
		await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if not _shots.is_empty():
		image.save_png("%s/look_%s.png" % [_shots, title])
	return image


func _check(is_right: bool, text: String) -> void:
	print("%s %s" % ["ok  " if is_right else "FAIL", text])
	_failed += int(not is_right)


func _part(image: Image, test: Callable) -> float:
	var found: int = 0
	for y: int in range(0, image.get_height(), STEP):
		for x: int in range(0, image.get_width(), STEP):
			found += int(test.call(image.get_pixel(x, y)) as bool)
	return found * float(STEP * STEP) / (image.get_width() * image.get_height())


func _mean(image: Image) -> Color:
	var sum: Color = Color(0.0, 0.0, 0.0)
	for y: int in range(0, image.get_height(), STEP):
		for x: int in range(0, image.get_width(), STEP):
			sum += image.get_pixel(x, y)
	return sum * (float(STEP * STEP) / (image.get_width() * image.get_height()))


func _difference(a: Image, b: Image) -> float:
	var sum: float = 0.0
	for y: int in range(0, a.get_height(), STEP):
		for x: int in range(0, a.get_width(), STEP):
			sum += absf(a.get_pixel(x, y).get_luminance() - b.get_pixel(x, y).get_luminance())
	return sum * float(STEP * STEP) / (a.get_width() * a.get_height())


func _is_solid(c: Color) -> bool:
	return c.g < 0.8 or c.r > 0.35 or c.b > 0.35


## Between yellow and red.
func _is_amber(c: Color) -> bool:
	return c.s > 0.45 and c.v > 0.3 and c.h > 15.0 / 360.0 and c.h < 55.0 / 360.0


## As bright and as red as what warns: the ring on the floor, a shot, a robot that is about to attack.
func _is_alarm(c: Color) -> bool:
	return c.s > 0.65 and c.v > 0.6 and (c.h < 14.0 / 360.0 or c.h > 0.95)


func _is_green(c: Color) -> bool:
	return c.s > 0.35 and c.v > 0.12 and c.h > 130.0 / 360.0 and c.h < 178.0 / 360.0


func _is_violet(c: Color) -> bool:
	return c.s > 0.3 and c.v > 0.15 and c.h > 235.0 / 360.0 and c.h < 295.0 / 360.0


func _is_pink(c: Color) -> bool:
	return c.s > 0.25 and c.v > 0.2 and c.h > 295.0 / 360.0 and c.h < 345.0 / 360.0


## Red, but as dark as nothing that warns is.
func _is_crimson(c: Color) -> bool:
	return c.s > 0.45 and c.v > 0.1 and c.v < 0.6 and (c.h < 14.0 / 360.0 or c.h > 0.94)


func _is_red(c: Color) -> bool:
	return c.r > 0.2 and c.r > maxf(c.g, c.b) * 1.7


func _is_blue(c: Color) -> bool:
	return c.b > 0.2 and c.b > maxf(c.r, c.g) * 1.5


## Red to orange and bright, as the ring on the floor and the glow of an attack.
func _is_warning(c: Color) -> bool:
	return c.s > 0.6 and c.v > 0.35 and (c.h < 35.0 / 360.0 or c.h > 0.95)
