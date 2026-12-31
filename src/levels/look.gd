class_name Look
extends Node3D
## Light and air of a level: its environment, its few real lights and the materials of
## its fixed parts, which already carry their own light (see tools/import_assets.py).
## The real lights are for what moves; only the key light reaches the floor too, to cast
## the shadows of the ones that walk on it.

const CONTACT_SHADER: Shader = preload("res://src/levels/contact.gdshader")
## Over the floor, so that they do not flicker together.
const CONTACT_HEIGHT: float = 0.015
## Render layers. What moves stays in the first one, the default.
const LAYER_MOVING: int = 1
const LAYER_FLOOR: int = 1 << 1
const LAYER_ROOM: int = 1 << 2
## Of the parts that the low quality leaves out: small things that leave no hole.
const DETAIL_MARK: String = "_detail"
const ROOM_SHADER: Shader = preload("res://src/levels/room.gdshader")
const FLOOR_SHADER: Shader = preload("res://src/levels/room_floor.gdshader")
const ROOM_SHADER_LOW: Shader = preload("res://src/levels/room_low.gdshader")
const FLOOR_SHADER_LOW: Shader = preload("res://src/levels/room_floor_low.gdshader")
const ROOM_SHADER_HIGH: Shader = preload("res://src/levels/room_high.gdshader")
const FLOOR_SHADER_HIGH: Shader = preload("res://src/levels/room_floor_high.gdshader")
const FAR_SHADER: Shader = preload("res://src/levels/room_far.gdshader")
const FAR_SHADER_HIGH: Shader = preload("res://src/levels/room_far_high.gdshader")
## By quality, from low to high.
const ROOM_SHADERS: Array[Shader] = [ROOM_SHADER_LOW, ROOM_SHADER, ROOM_SHADER_HIGH]
const FLOOR_SHADERS: Array[Shader] = [FLOOR_SHADER_LOW, FLOOR_SHADER, FLOOR_SHADER_HIGH]
## Of what has a far_blur.
const FAR_SHADERS: Array[Shader] = [ROOM_SHADER_LOW, FAR_SHADER, FAR_SHADER_HIGH]
## Of the lines of light: the same one in all the qualities.
const NEON_SHADER: Shader = preload("res://src/levels/neon.gdshader")
## Of what is cut out of its texture: the leaves. The same one in all the qualities too.
const LEAVES_SHADER: Shader = preload("res://src/levels/leaves.gdshader")
## By quality, for the levels with two lights, which have a surroundings_day. They are loaded only if there is one.
const DAY_SHADERS: String = "res://src/levels/%s_day%s.gdshader"
const QUALITY_MARKS: Array[String] = ["_low", "", "_high"]
const DAY_SKY_SHADER: String = "res://src/levels/day_sky.gdshader"
## How many times the light of what moves changes from one to the other.
const SKY_STEPS: float = 24.0
const SHAFT_SHADER: Shader = preload("res://src/levels/shaft.gdshader")
const WEAR: Texture2D = preload("res://assets/ambientcg/wear.png")
const WEAR_NORMAL: Texture2D = preload("res://assets/ambientcg/wear_normal.png")

# What all the levels share, so that they look like the same station. It is played on
# phones, often in daylight: the middle of any view has to be around 70-110 of 255, with
# less than 15% of it under 20. tools/luminance.py measures it on screenshots.
const EXPOSURE: float = 1.96
## Forward+ and its fog come out brighter than Mobile with the same light.
const EXPOSURE_FORWARD_PLUS: float = 1.65
const CONTRAST: float = 1.31
const SATURATION: float = 1.22
## Added to the light of the fixed parts, and strength of the panorama on what moves.
## The glowing parts were tuned with another exposure.
const EMISSION: float = 0.6
const FILL_COLOR: Color = Color(0.62, 0.8, 1.0)
const FILL: float = 0.26
const AMBIENT: float = 1.15
## The air of a large hall: what is far is a little bluer, so that it is seen to be far. Little: more of it is a grey
## veil over everything. What warns has none of it.
const FOG_COLOR: Color = Color(0.17, 0.3, 0.48)
const FOG_DENSITY: float = 0.0028
## Of the glow, by quality, and how many times that with all the energy of the station.
const GLOW: Array[float] = [0.68, 0.68, 0.8]
const POWERED_GLOW: float = 1.2
## Lamps that are painted on the fixed parts get no brighter than this: past it a cyan one turns green.
const MOST_LAMPS: float = 1.3
const VOLUMETRIC_DENSITY: float = 0.0008

## Its medium quality is lighter than the one of a phone, as in Settings.
static var is_pc: bool = not OS.has_feature("mobile")
static var _contact_mesh: QuadMesh
static var _spill_shader: Shader

var environment: Environment = Environment.new()
var key: DirectionalLight3D = DirectionalLight3D.new()
## What only the high quality has.
var life: PlaceLife = PlaceLife.new()

var _lamps: Array[OmniLight3D] = []
var _materials: Array[ShaderMaterial] = []
var _floors: Array[ShaderMaterial] = []
var _neons: Array[ShaderMaterial] = []
var _shafts: Array[ShaderMaterial] = []
var _leaves: Array[ShaderMaterial] = []
var _details: Array[GeometryInstance3D] = []
var _day_sky: ShaderMaterial
var _sky_step: float = 0.0
var _glow: float = GLOW[SettingsData.Quality.MEDIUM]
var _power: float = 0.0


## surroundings: a panorama of the level, which lights what moves and shines on the metals.
func _init(surroundings: Texture2D) -> void:
	name = "Look"
	var panorama: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
	panorama.panorama = surroundings
	var sky: Sky = Sky.new()
	sky.sky_material = panorama
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	environment.sky = sky
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.0455, 0.07, 0.112)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = AMBIENT
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = EXPOSURE_FORWARD_PLUS if _is_forward_plus() else EXPOSURE
	environment.tonemap_agx_contrast = CONTRAST
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	environment.fog_light_color = FOG_COLOR
	environment.fog_density = FOG_DENSITY
	environment.fog_sky_affect = 0.0
	# Only to see the beams of the lamps: the default would fill the room with smoke.
	environment.volumetric_fog_density = VOLUMETRIC_DENSITY
	environment.ssao_radius = 0.7
	environment.ssao_intensity = 2.6
	environment.glow_enabled = true
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	environment.glow_hdr_threshold = 1.0
	environment.glow_bloom = 0.025
	environment.adjustment_enabled = true
	environment.adjustment_saturation = SATURATION
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	key.light_cull_mask = LAYER_MOVING | LAYER_FLOOR
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 38.0
	key.shadow_blur = 1.2
	# The panorama already gives the floor its shine.
	key.light_specular = 0.15
	key.light_volumetric_fog_energy = 0.3
	# The default ones leave the shadow of a foot away from it.
	key.shadow_bias = 0.03
	key.shadow_normal_bias = 0.6
	add_child(key)
	add_child(life)


## The dark spot under something of that size, to add as a child at its feet. It ties to
## the floor what the shadow of the key light, thrown far away, leaves floating, and it
## is the only shadow in low quality. Its owner hides it when it leaves the floor.
static func contact_shadow(size: Vector2) -> MeshInstance3D:
	if _contact_mesh == null:
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = CONTACT_SHADER
		_contact_mesh = QuadMesh.new()
		_contact_mesh.orientation = PlaneMesh.FACE_Y
		_contact_mesh.material = material
	var spot: MeshInstance3D = MeshInstance3D.new()
	spot.name = "ContactShadow"
	spot.mesh = _contact_mesh
	spot.position.y = CONTACT_HEIGHT
	spot.scale = Vector3(size.x, 1.0, size.y)
	spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return spot


## Prepares the fixed parts. values: what their shaders need to know about this level.
func dress(model: Node3D, values: Dictionary[StringName, Variant]) -> void:
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		# The baked light has their shadows.
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.layers = LAYER_ROOM
		if part.name.contains(DETAIL_MARK):
			_details.append(part)
		for surface: int in part.mesh.get_surface_count():
			var material: ShaderMaterial = part.mesh.surface_get_material(surface) as ShaderMaterial
			if material == null:
				push_error("%s has no level material" % part.name)
				continue
			if material.shader == NEON_SHADER:
				_light_lines(part, material, values)
				continue
			if material.shader == LEAVES_SHADER:
				if material not in _leaves:
					_leaves.append(material)
					material.set_shader_parameter(&"fill_light", FILL_COLOR * FILL)
				continue
			# As it was made, or as another quality left it.
			if is_floor(material):
				part.layers = LAYER_FLOOR
				if material not in _floors:
					_floors.append(material)
			if material not in _materials:
				_materials.append(material)
				material.set_shader_parameter(&"fill_light", FILL_COLOR * FILL)
				material.set_shader_parameter(&"lamp_energy", EMISSION)
				material.set_shader_parameter(&"wear_map", WEAR)
				material.set_shader_parameter(&"wear_normal_map", WEAR_NORMAL)
				for value: StringName in values:
					material.set_shader_parameter(value, values[value])


static func is_floor(material: ShaderMaterial) -> bool:
	return material.shader in FLOOR_SHADERS or material.shader.resource_path.contains("room_floor_day")


## For a level with two lights: what lights the things that move goes from one panorama to the other. See set_day().
func set_day_panorama(first: Texture2D, second: Texture2D) -> void:
	_day_sky = ShaderMaterial.new()
	_day_sky.shader = load(DAY_SKY_SHADER)
	_day_sky.set_shader_parameter(&"first", first)
	_day_sky.set_shader_parameter(&"second", second)
	environment.sky.sky_material = _day_sky


## Which of its two lights a level has, from 0 to 1: the fixed parts, the leaves and what lights the things that move.
func set_day(day: float) -> void:
	set_value(&"day", day)
	for leaves: ShaderMaterial in _leaves:
		leaves.set_shader_parameter(&"day", day)
	# Each change filters the whole panorama again.
	var step: float = roundf(day * SKY_STEPS) / SKY_STEPS
	if step != _sky_step:
		_sky_step = step
		_day_sky.set_shader_parameter(&"day", step)


## The light that is added everywhere, for a level that wants another one than the rest: with a sun, too much of it
## leaves no shadows.
func set_fill(color: Color) -> void:
	set_value(&"fill_light", color)
	for leaves: ShaderMaterial in _leaves:
		leaves.set_shader_parameter(&"fill_light", color)


## Adds to the lines of light what they light around them: the same strips, wider and fainter. A detail: the low
## quality has none of it.
func _light_lines(lines: MeshInstance3D, material: ShaderMaterial, values: Dictionary[StringName, Variant]) -> void:
	if _spill_shader == null:
		_spill_shader = Shader.new()
		_spill_shader.code = NEON_SHADER.code.replace("//VARIANT", "#define SPILL") \
				.replace("unshaded", "unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled")
	var light: ShaderMaterial = ShaderMaterial.new()
	light.shader = _spill_shader
	var spill: MeshInstance3D = MeshInstance3D.new()
	spill.name = "Spill"
	spill.mesh = lines.mesh
	spill.material_override = light
	spill.layers = LAYER_ROOM
	spill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lines.add_child(spill)
	_details.append(spill)
	for neon: ShaderMaterial in [material, light] as Array[ShaderMaterial]:
		_neons.append(neon)
		neon.set_shader_parameter(&"lamp_energy", EMISSION)
		for value: StringName in values:
			neon.set_shader_parameter(value, values[value])


## The air under some lamps, that is seen. Each one is where the lamp is, with its -Y towards what it lights and as
## long as that, and the radiuses of its ends. It is a detail too, and it lights nothing: see add_lamp(). is_extra: only
## for the high quality. What it returns is for whoever changes their color.
func add_shafts(places: Array[Transform3D], radiuses: Vector2, color: Color, is_extra: bool = false) -> ShaderMaterial:
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = radiuses.x
	cone.bottom_radius = radiuses.y
	cone.height = 1.0
	cone.radial_segments = 24
	cone.rings = 0
	cone.cap_top = false
	cone.cap_bottom = false
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SHAFT_SHADER
	material.set_shader_parameter(&"color", color)
	cone.material = material
	var cones: MultiMesh = MultiMesh.new()
	cones.transform_format = MultiMesh.TRANSFORM_3D
	cones.mesh = cone
	cones.instance_count = places.size()
	for i: int in places.size():
		cones.set_instance_transform(i, places[i].translated_local(Vector3.DOWN / 2.0))
	var shafts: MultiMeshInstance3D = MultiMeshInstance3D.new()
	shafts.name = "Shafts"
	shafts.multimesh = cones
	shafts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shafts.layers = LAYER_ROOM
	_shafts.append(material)
	if is_extra:
		material.set_shader_parameter(&"birth", 0.45)
		life.add_child(shafts, true)
	else:
		add_child(shafts)
		_details.append(shafts)
	return material


## A light without shadows, only for what moves.
func add_lamp(at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.omni_attenuation = 0.7
	lamp.light_cull_mask = LAYER_MOVING
	add_child(lamp)
	_lamps.append(lamp)
	return lamp


func apply_quality(quality: SettingsData.Quality) -> void:
	var is_high: bool = quality == SettingsData.Quality.HIGH
	key.shadow_enabled = quality != SettingsData.Quality.LOW
	life.visible = is_high
	environment.glow_enabled = quality != SettingsData.Quality.LOW
	_glow = GLOW[quality]
	set_power(_power)
	# The Mobile renderer has none of these.
	var has_all: bool = is_high and _is_forward_plus()
	environment.ssao_enabled = has_all
	environment.volumetric_fog_enabled = has_all
	key.shadow_contact_shadows_allow = has_all
	var is_low: bool = quality == SettingsData.Quality.LOW
	for detail: GeometryInstance3D in _details:
		detail.visible = not is_low
	for material: ShaderMaterial in _materials:
		var is_blurred: bool = material.get_shader_parameter(&"far_blur") != null
		if _day_sky != null:
			material.shader = load(DAY_SHADERS % ["room_floor" if material in _floors else "room", QUALITY_MARKS[quality]])
		else:
			material.shader = (FLOOR_SHADERS if material in _floors else FAR_SHADERS if is_blurred else ROOM_SHADERS)[quality]
		material.set_shader_parameter(&"is_worn", is_high or not is_pc)
	for lamp: OmniLight3D in _lamps:
		lamp.light_volumetric_fog_energy = 0.35 if has_all else 0.0


## Tells the shaders of the fixed parts something that changes while playing.
func set_value(title: StringName, value: Variant) -> void:
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(title, value)


## Turns the fixed parts and their lamps down, from 1, as usual, to 0.
func dim(light: float, lamps: float) -> void:
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(&"light_energy", light)
		material.set_shader_parameter(&"reflection_energy", light)
		material.set_shader_parameter(&"lamp_energy", EMISSION * minf(lamps, MOST_LAMPS))
	for leaves: ShaderMaterial in _leaves:
		leaves.set_shader_parameter(&"light_energy", light)
	for neon: ShaderMaterial in _neons:
		neon.set_shader_parameter(&"lamp_energy", EMISSION * lamps)
	for shaft: ShaderMaterial in _shafts:
		shaft.set_shader_parameter(&"lamps", lamps)
	life.dim(lamps)


## Shows the energy of the station in the lines of light, from 0, as always, to 1: it is seen going by. The light that it
## adds goes in dim().
func set_power(amount: float) -> void:
	_power = amount
	environment.glow_intensity = _glow * lerpf(1.0, POWERED_GLOW, amount)
	for neon: ShaderMaterial in _neons:
		neon.set_shader_parameter(&"powered", amount)
	set_value(&"powered", amount)
	life.set_power(amount)


## Takes away the orange light that a fire left on the fixed parts, from 0, none of it, to 1.
func lose_fire(part: float) -> void:
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(&"fire_lost", part)
	for neon: ShaderMaterial in _neons:
		neon.set_shader_parameter(&"fire_lost", part)
	life.lose_fire(part)


func _is_forward_plus() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"
