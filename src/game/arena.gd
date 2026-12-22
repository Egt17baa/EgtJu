class_name Arena
extends Node3D
## The rooftop: floor, obstacles, energy barriers, lights and the city around it.
## Everything is built here from code. The floor is at y = 0, centered on the origin.
## Repeated boxes go into two MultiMeshes, so the whole roof takes few draw calls.

const HALF_SIZE: float = 30.0
const LAYER_WORLD: int = 1
## The barriers have their own layer, because the camera may cross them.
const LAYER_BARRIER: int = 2
## Free space that random_point() leaves around the obstacles, unless told otherwise.
const OBSTACLE_CLEARANCE: float = 1.0
const BARRIER_HEIGHT: float = 2.4
## The invisible wall goes much higher than what is seen.
const WALL_HEIGHT: float = 30.0

## Orange and red are left for the enemy shots.
const CYAN: Color = Color(0.05, 0.75, 1.0)
const MAGENTA: Color = Color(1.0, 0.1, 0.65)
const VIOLET: Color = Color(0.45, 0.2, 1.0)
const DARK_METAL: Color = Color(0.1, 0.1, 0.17)
const PALE_METAL: Color = Color(0.18, 0.19, 0.29)
const HAZE: Color = Color(0.2, 0.05, 0.36)

const CITY_SEED: int = 2026
const CITY_CELLS: int = 8
const CITY_SPACING: float = 36.0
const CITY_BASE: float = -140.0

var environment: Environment

## Top view of each obstacle, with x and z.
var _footprints: Array[Rect2] = []
var _dark_boxes: Array[Transform3D] = []
var _dark_colors: PackedColorArray = []
var _neon_boxes: Array[Transform3D] = []
var _neon_colors: PackedColorArray = []
## The posts of the barriers, apart: they can be between the camera and the player.
var _post_boxes: Array[Transform3D] = []
var _post_colors: PackedColorArray = []
var _post_lights: Array[Transform3D] = []
var _post_light_colors: PackedColorArray = []


func _ready() -> void:
	# Nothing here moves.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_add_environment()
	_add_floor()
	_add_barriers()
	_add_obstacles()
	_add_floodlights()
	_add_city()
	_add_boxes(_dark_boxes, _dark_colors, _metal_material())
	_add_boxes(_neon_boxes, _neon_colors, _neon_material())
	_add_boxes(_post_boxes, _post_colors, _see_through_when_near(_metal_material()))
	_add_boxes(_post_lights, _post_light_colors, _see_through_when_near(_neon_material()))


## A point on the floor, at least clearance metres away from the obstacles and margin
## metres from the edge.
func random_point(rng: RandomNumberGenerator, margin: float,
		clearance: float = OBSTACLE_CLEARANCE) -> Vector3:
	var limit: float = maxf(HALF_SIZE - margin, 0.0)
	var point: Vector2 = Vector2.ZERO
	for attempt: int in 32:
		point = Vector2(rng.randf_range(-limit, limit), rng.randf_range(-limit, limit))
		if _is_free(point, clearance):
			return Vector3(point.x, 0.0, point.y)
	# The center of the roof is always free.
	return Vector3.ZERO


func _is_free(point: Vector2, clearance: float) -> bool:
	for footprint: Rect2 in _footprints:
		if footprint.grow(clearance).has_point(point):
			return false
	return true


func _add_environment() -> void:
	var sky_material: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.012, 0.012, 0.05)
	sky_material.sky_horizon_color = Color(0.36, 0.09, 0.5)
	sky_material.sky_curve = 0.16
	sky_material.ground_bottom_color = Color(0.05, 0.02, 0.12)
	sky_material.ground_horizon_color = Color(0.36, 0.09, 0.5)
	sky_material.sun_angle_max = 0.0
	sky_material.sky_cover = _star_texture()
	var sky: Sky = Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128

	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.5, 0.48, 0.8)
	environment.ambient_light_energy = 1.15
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_white = 4.0
	environment.fog_enabled = true
	environment.fog_light_color = HAZE
	environment.fog_density = 0.0035
	environment.fog_sky_affect = 0.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.7
	environment.glow_bloom = 0.03
	environment.glow_hdr_threshold = 1.0
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.rotation = Vector3(deg_to_rad(-58.0), deg_to_rad(35.0), 0.0)
	moon.light_color = Color(0.6, 0.7, 1.0)
	moon.light_energy = 0.9
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.directional_shadow_max_distance = 45.0
	add_child(moon)


func _star_texture() -> ImageTexture:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = CITY_SEED
	var image: Image = Image.create(2048, 1024, false, Image.FORMAT_RGB8)
	for i: int in 900:
		var brightness: float = pow(rng.randf(), 3.0) * 0.9 + 0.1
		var color: Color = Color(0.8, 0.85, 1.0) * brightness
		# Only the upper half is sky.
		image.set_pixel(rng.randi_range(0, 2047), rng.randi_range(0, 440), color)
	return ImageTexture.create_from_image(image)


func _add_floor() -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_texture = _floor_texture(false)
	material.metallic = 0.2
	material.roughness = 0.42
	material.emission_enabled = true
	material.emission_texture = _floor_texture(true)
	material.emission = Color.BLACK
	material.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# One tile every 5 m.
	material.uv1_scale = Vector3(HALF_SIZE / 2.5, HALF_SIZE / 2.5, 1.0)
	var mesh: PlaneMesh = PlaneMesh.new()
	mesh.size = Vector2.ONE * HALF_SIZE * 2.0
	mesh.material = material
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	add_child(instance)
	_add_collider(Vector3(0, -1, 0), Vector3(HALF_SIZE * 2.0 + 4.0, 2.0, HALF_SIZE * 2.0 + 4.0), LAYER_WORLD)

	# Landing pad: a ring with a V inside.
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 7.75
	ring.outer_radius = 8.0
	ring.rings = 96
	ring.ring_segments = 6
	ring.material = _solid_neon(CYAN * 0.9)
	var ring_instance: MeshInstance3D = MeshInstance3D.new()
	ring_instance.mesh = ring
	ring_instance.scale.y = 0.1
	add_child(ring_instance)
	for side: float in [-1.0, 1.0] as Array[float]:
		var turned: Basis = Basis(Vector3.UP, side * -0.42)
		_neon(Vector3(side * 1.2, 0.01, 0), Vector3(0.14, 0.02, 5.6), CYAN * 0.7, turned)


## Concrete panels with thin glowing seams. As a texture, the seams get mipmaps
## and do not flicker in the distance.
func _floor_texture(emissive: bool) -> ImageTexture:
	const PIXELS: int = 256
	var image: Image
	if emissive:
		image = Image.create(PIXELS, PIXELS, false, Image.FORMAT_RGB8)
		var seam: Color = Color(0.3, 0.16, 0.72)
		image.fill_rect(Rect2i(0, 0, PIXELS, 3), seam)
		image.fill_rect(Rect2i(0, 0, 3, PIXELS), seam)
	else:
		var noise: FastNoiseLite = FastNoiseLite.new()
		noise.seed = CITY_SEED
		noise.frequency = 0.03
		image = noise.get_seamless_image(PIXELS, PIXELS)
		image.convert(Image.FORMAT_RGB8)
		for y: int in PIXELS:
			for x: int in PIXELS:
				var tone: float = 0.2 + image.get_pixel(x, y).r * 0.07
				if x % 128 < 2 or y % 128 < 2:
					tone *= 0.4
				image.set_pixel(x, y, Color(tone * 0.95, tone * 0.95, tone * 1.2))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _add_barriers() -> void:
	const THICKNESS: float = 2.0
	var length: float = HALF_SIZE * 2.0
	for side: int in 4:
		# Opposite sides share a color, which helps to keep one's bearings.
		var color: Color = CYAN if side % 2 == 0 else MAGENTA
		var turned: Basis = Basis(Vector3.UP, side * PI / 2.0)
		var edge: Vector3 = turned * Vector3(0, 0, -HALF_SIZE)
		var along: Vector3 = turned * Vector3.RIGHT
		var wall: Vector3 = (turned * Vector3(length + THICKNESS * 2.0, WALL_HEIGHT, THICKNESS)).abs()
		_add_collider(edge + edge.normalized() * THICKNESS / 2.0 + Vector3.UP * WALL_HEIGHT / 2.0,
				wall, LAYER_BARRIER)
		_neon(edge + Vector3.UP * 0.06, (turned * Vector3(length, 0.12, 0.12)).abs(), color * 1.6)
		_neon(edge + Vector3.UP * BARRIER_HEIGHT, (turned * Vector3(length, 0.07, 0.07)).abs(), color * 1.6)
		for post: int in 13:
			var foot: Vector3 = edge + along * (post * 5.0 - HALF_SIZE)
			_post_boxes.append(Transform3D(Basis.from_scale(Vector3(0.28, 2.6, 0.28)), foot + Vector3.UP * 1.3))
			_post_colors.append(PALE_METAL)
			_post_lights.append(Transform3D(Basis.from_scale(Vector3(0.08, 1.5, 0.08)),
					foot + Vector3.UP * 1.3 - edge.normalized() * 0.15))
			_post_light_colors.append(color * 1.3)

		var sheet: QuadMesh = QuadMesh.new()
		sheet.size = Vector2(length, BARRIER_HEIGHT)
		sheet.material = _energy_material(color)
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.mesh = sheet
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.transform = Transform3D(turned, edge + Vector3.UP * BARRIER_HEIGHT / 2.0)
		add_child(instance)


## Placed off the main axes, so that there is always room to run and to retreat.
## Whatever reaches CameraRig.HEIGHT must be out of the camera's shoulder reach, or the
## camera and the line of the crosshair would go through it.
func _add_obstacles() -> void:
	# Stairwell, with a sign. Its upper part is set back, out of the shoulder's reach.
	_obstacle(Vector3(-19, 0, -18), Vector3(7, 2.4, 5), DARK_METAL, MAGENTA)
	_block(Vector3(-19, 2.4, -18), Vector3(4.4, 1.2, 2.4), DARK_METAL, MAGENTA)
	_dark(Vector3(-19, 0.95, -15.46), Vector3(1.6, 1.9, 0.1), PALE_METAL)
	_neon(Vector3(-19, 2.1, -15.42), Vector3(2.2, 0.12, 0.06), MAGENTA * 2.0)
	# Air conditioning units, with their fans.
	for at: Vector3 in [Vector3(17, 0, -20), Vector3(21.5, 0, -20), Vector3(-21, 0, 13)] as Array[Vector3]:
		_obstacle(at, Vector3(3.2, 1.9, 2.8), PALE_METAL, CYAN)
		_dark(at + Vector3.UP * 1.97, Vector3(2.2, 0.14, 2.2), DARK_METAL)
		for slat: int in 4:
			_dark(at + Vector3(0, 0.4 + slat * 0.35, 1.42), Vector3(2.6, 0.1, 0.06), DARK_METAL)
	# Ducts: long, low cover.
	_obstacle(Vector3(20, 0, 9), Vector3(1.4, 1.2, 12), PALE_METAL, VIOLET)
	_obstacle(Vector3(-13, 0, 21), Vector3(11, 1.2, 1.4), PALE_METAL, VIOLET)
	_obstacle(Vector3(-20, 0, -7), Vector3(1.4, 1.2, 8), PALE_METAL, VIOLET)
	for joint: float in [-4.0, 0.0, 4.0] as Array[float]:
		_dark(Vector3(20, 0.62, 9 + joint), Vector3(1.6, 1.3, 0.25), DARK_METAL)
		_dark(Vector3(-13 + joint, 0.62, 21), Vector3(0.25, 1.3, 1.6), DARK_METAL)
	# Generators.
	_obstacle(Vector3(16, 0, 19), Vector3(4, 2.4, 4), DARK_METAL, CYAN)
	_obstacle(Vector3(11, 0, -13), Vector3(2, 1.3, 2), DARK_METAL, MAGENTA)
	_obstacle(Vector3(-10, 0, 11), Vector3(2, 1.3, 2), DARK_METAL, MAGENTA)


## A solid box standing on the floor at foot, outlined in neon so it reads at a glance.
func _obstacle(foot: Vector3, size: Vector3, color: Color, trim: Color) -> void:
	_block(foot, size, color, trim)
	_footprints.append(Rect2(foot.x - size.x / 2.0, foot.z - size.z / 2.0, size.x, size.z))


func _block(foot: Vector3, size: Vector3, color: Color, trim: Color) -> void:
	const LINE: float = 0.06
	var center: Vector3 = foot + Vector3.UP * size.y / 2.0
	_dark(center, size, color)
	_add_collider(center, size, LAYER_WORLD)
	for side: float in [-0.5, 0.5] as Array[float]:
		for y: float in [LINE / 2.0, size.y] as Array[float]:
			var energy: float = 1.3 if y > LINE else 0.6
			_neon(foot + Vector3(0, y, side * size.z), Vector3(size.x + LINE, LINE, LINE), trim * energy)
			_neon(foot + Vector3(side * size.x, y, 0), Vector3(LINE, LINE, size.z + LINE), trim * energy)


## On masts that rise beside the building, where neither the player nor the camera
## can reach them.
func _add_floodlights() -> void:
	const MAST: float = 35.5
	const LAMP_HEIGHT: float = 9.0
	for corner: int in 4:
		var color: Color = CYAN if corner % 2 == 0 else MAGENTA
		var foot: Vector3 = Basis(Vector3.UP, corner * PI / 2.0) * Vector3(MAST, 0, MAST)
		_dark(foot + Vector3.UP * (LAMP_HEIGHT / 2.0 - 5.0), Vector3(0.5, LAMP_HEIGHT + 10.0, 0.5), PALE_METAL)
		var facing: Basis = Basis.looking_at(-foot)
		# Holds the mast from below the roof.
		_dark(foot * 0.93 + Vector3.DOWN * 1.5, Vector3(0.4, 0.4, 8.0), PALE_METAL, facing)
		_dark(foot + Vector3.UP * LAMP_HEIGHT, Vector3(2.4, 1.0, 0.5), DARK_METAL, facing)
		_neon(foot + Vector3.UP * LAMP_HEIGHT + facing * Vector3(0, 0, -0.27), Vector3(2.0, 0.65, 0.05),
				color.lerp(Color.WHITE, 0.4) * 2.0, facing)
		var light: SpotLight3D = SpotLight3D.new()
		light.light_color = color.lerp(Color.WHITE, 0.15)
		light.light_energy = 14.0
		# More would leave white glare on the floor, where shots have to be seen.
		light.light_specular = 0.12
		light.spot_range = 58.0
		light.spot_angle = 42.0
		light.spot_attenuation = 0.8
		light.position = foot + Vector3.UP * LAMP_HEIGHT
		light.basis = Basis.looking_at(-light.position)
		add_child(light)
	# An antenna with a beacon, on the mast behind the stairwell.
	var top: Vector3 = Vector3(-MAST, LAMP_HEIGHT, -MAST)
	_dark(top + Vector3.UP * 4.0, Vector3(0.16, 7, 0.16), PALE_METAL)
	for rung: int in 3:
		_dark(top + Vector3.UP * (3.0 + rung * 1.5), Vector3(1.8 - rung * 0.5, 0.08, 0.08), PALE_METAL)
	_neon(top + Vector3.UP * 7.6, Vector3(0.3, 0.3, 0.3), MAGENTA * 2.0)


func _add_city() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = CITY_SEED
	var transforms: Array[Transform3D] = []
	var accents: PackedColorArray = []
	var params: PackedColorArray = []
	# The building under the player's feet.
	transforms.append(_tower(Vector2.ZERO, Vector2.ONE * (HALF_SIZE * 2.0 + 0.5), -0.05))
	accents.append(VIOLET)
	params.append(Color(0.5, 0.3, 0.0, 0.0))
	for cell_x: int in range(-CITY_CELLS, CITY_CELLS + 1):
		for cell_z: int in range(-CITY_CELLS, CITY_CELLS + 1):
			var ring: int = maxi(absi(cell_x), absi(cell_z))
			if ring < 2:
				continue
			var at: Vector2 = Vector2(cell_x, cell_z) * CITY_SPACING \
					+ Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6))
			var width: Vector2 = Vector2(rng.randf_range(14, 25), rng.randf_range(14, 25))
			# The first ring stays lower, to leave the sky and the far towers in view.
			var top: float = rng.randf_range(-22, 16) if ring == 2 else rng.randf_range(-15, 25) + ring * 5.0
			if ring > 2 and rng.randf() < 0.14:
				top += rng.randf_range(25, 60)
			transforms.append(_tower(at, width, top))
			accents.append(([CYAN, MAGENTA, VIOLET] as Array[Color])[rng.randi_range(0, 2)])
			var crown: float = rng.randf_range(0.5, 1.0) if rng.randf() < 0.55 else 0.0
			var hologram: float = 1.0 if ring in [2, 3] and top > 2.0 and rng.randf() < 0.5 else 0.0
			params.append(Color(rng.randf(), rng.randf_range(0.12, 0.42), crown, hologram))

	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = preload("res://src/vfx/skyline.gdshader")
	material.set_shader_parameter(&"haze_color", HAZE)
	var instance: MultiMeshInstance3D = _add_boxes(transforms, accents, material, params)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _tower(at: Vector2, width: Vector2, top: float) -> Transform3D:
	var height: float = top - CITY_BASE
	return Transform3D(Basis.from_scale(Vector3(width.x, height, width.y)),
			Vector3(at.x, CITY_BASE + height / 2.0, at.y))


func _dark(center: Vector3, size: Vector3, color: Color, turned: Basis = Basis.IDENTITY) -> void:
	_dark_boxes.append(Transform3D(turned * Basis.from_scale(size), center))
	_dark_colors.append(color)


## Colors above 1 glow.
func _neon(center: Vector3, size: Vector3, color: Color, turned: Basis = Basis.IDENTITY) -> void:
	_neon_boxes.append(Transform3D(turned * Basis.from_scale(size), center))
	_neon_colors.append(color)


func _add_boxes(transforms: Array[Transform3D], colors: PackedColorArray, material: Material,
		custom_data: PackedColorArray = []) -> MultiMeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.material = material
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = not custom_data.is_empty()
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i: int in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
		multimesh.set_instance_color(i, colors[i])
		if multimesh.use_custom_data:
			multimesh.set_instance_custom_data(i, custom_data[i])
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	add_child(instance)
	return instance


func _add_collider(center: Vector3, size: Vector3, layer: int) -> void:
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = box
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = center
	body.add_child(shape)
	add_child(body)


func _metal_material() -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.metallic = 0.3
	material.roughness = 0.45
	return material


func _neon_material() -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	return material


## With the back to the edge, the camera is outside and the posts would hide the player,
## CameraRig.DISTANCE away. Only for a few boxes: it costs more than being solid.
func _see_through_when_near(material: StandardMaterial3D) -> StandardMaterial3D:
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	material.distance_fade_min_distance = 5.5
	material.distance_fade_max_distance = 7.5
	return material


func _solid_neon(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material


## A faint curtain, brighter near the floor.
func _energy_material(color: Color) -> StandardMaterial3D:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(color, 0.02))
	gradient.set_color(1, Color(color, 0.3))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 4
	texture.height = 64
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_texture = texture
	return material
