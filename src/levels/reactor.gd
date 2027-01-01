class_name Reactor
extends Level
## The reactor room: a round hall with the captive fragment to the north, over its pit.
## tools/assetlib/reactor.py places and lights what is seen; the measures here follow it.

const CORE_SHADER: Shader = preload("res://src/levels/core.gdshader")
const HALO_SHADER: Shader = preload("res://src/levels/halo.gdshader")
const DUST_SHADER: Shader = preload("res://src/levels/dust.gdshader")
const CORE_NOISE_A: Texture2D = preload("res://assets/godot_tps_demo/textures/core_inner_noise.png")
const CORE_NOISE_B: Texture2D = preload("res://assets/godot_tps_demo/textures/core_inner_noise2.png")

const CORE_POSITION: Vector3 = Vector3(0.0, 12.54, -19.0)
const CORE_RADIUS: float = 4.2
## The floor is polished, and shows the core. See room.gdshaderinc.
const POLISH: float = 1.0
const CORE_MIRRORED: Color = Color(1.0, 0.52, 0.14)
## From the middle of the core, where its gold ends in the lines of the floor.
const WARM_LINES: Vector2 = Vector2(20.0, 33.0)
## The lamp over the fight, and what is seen of its light.
const WORK_LAMP: Vector3 = Vector3(0.0, 21.0, 11.0)
const WORK_SHAFT: Color = Color(0.05, 0.085, 0.11)
const WALL_SHAFT: Color = Color(0.03, 0.13, 0.2)
## The bays of the walls that have a lamp, in degrees from the south, on both sides.
const LIT_BAYS: Array[float] = [0.0, 40.0, 100.0, 140.0]
## The displays over the rooms of control, in degrees from the south, on both sides, and how far and how high they are.
const SCREEN_BAYS: Array[float] = [20.0, 140.0]
const SCREEN_FAR: float = 31.15
const SCREEN_HEIGHT: float = 11.9
const SCREEN_SIZE: Vector2 = Vector2(7.5, 3.7)
## The warm air of the pit: around the core, this far from it and from its sides.
const PIT_AIR: float = 14.0
const PIT_PUFFS: int = 9
const PIT_FLOOR: float = -3.5
const PIT_VAPOR: Color = Color(0.36, 0.28, 0.17)
const PIT_VAPOR_COLD: Color = Color(0.13, 0.19, 0.25)
## The light of the core that gets out between the clamps of its cage: where each beam goes, its radiuses and its color. They
## end long before the walls, which they would veil, and they are nearly white: over the blue, an orange one looks red, and
## red is only for what attacks.
const RAYS: Array[Vector3] = [Vector3(-0.62, -0.22, 0.75), Vector3(-0.27, -0.1, 0.96), Vector3(0.2, -0.13, 0.97), Vector3(0.58, -0.2, 0.79),
	Vector3(-0.85, 0.2, 0.5), Vector3(0.83, 0.24, 0.5)]
const RAY_LENGTH: float = 13.0
const RAY_WIDTH: Vector2 = Vector2(0.55, 1.9)
const RAY_LIGHT: Color = Color(0.95, 0.77, 0.45)
const AMBER: Color = Color(1.0, 0.55, 0.22)
const CYAN: Color = Color(0.3, 0.85, 1.0)

## How far one can walk from the center of the room, and how close to the core.
const ROOM_RADIUS: float = 27.7
const PIT_RADIUS: float = 18.4
## The floor ends in a wedge at each side, between the wall and the pit, where scrap would get
## stuck. It is closed where it is twice this wide.
const WEDGE: float = 1.2
## Between the bottles, a crate and the wall only the player fitted, and got lost. In x and z.
const CLOSED_GAP: Rect2 = Rect2(-17.0, 16.1, 3.4, 1.9)
const HEIGHT: float = 20.0
const LIMIT_SIDES: int = 24
## Side of the halo, in radiuses of the core.
const HALO_SIZE: float = 9.0
const DUST_COUNT: int = 160
## The same as in its shader.
const DUST_HEIGHT: float = 14.0

## Where the glove fits, and how high it stays.
const PEDESTAL: Vector3 = Vector3(0.0, 0.0, 0.9)
const GLOVE_HEIGHT: float = 1.55
const GLOVE_ENERGY: float = 1.0
const GLOVE_TURN: Basis = Basis(Vector3(0.9, 0.0, -0.43589), Vector3(0.26153, 0.8, 0.54), Vector3(0.34871, -0.6, 0.72))
## How asleep the reactor is from each shot on.
const SLEEP_IN_SHOTS: Dictionary[StringName, float] = {&"reactor_dims": 0.5, &"reactor_dark": 1.0, &"sentinel_visits": 1.0}
## For all of it, if it is seen going out.
const SLEEP_SECONDS: float = 4.0
## Once it sleeps, the only lights are the cold ones, and there are more of them.
const ASLEEP_LIGHT: float = 1.15
const ASLEEP_KEY: Color = Color(0.8, 0.92, 1.0)
const CORE_LAMP_ENERGY: float = 3.0
## Where the sentinel stands before the cage, turned a little so that its light is seen, and
## who looks at it.
const VISIT: Vector3 = Vector3(-1.5, 0.0, 4.6)
const VISIT_TURN: float = -0.35
const VISIT_CAMERA: Vector3 = Vector3(5.5, 1.8, 7.0)
const VISIT_AIM: Vector3 = Vector3(-1.1, 2.3, -0.5)
## The shots of the story look up, where it is darker, except the ones of a face.
const SHOT_LIGHT: float = 1.6
## While they play: its walls are so clear that with all of it the room is a little too bright.
const PLAY_LIGHT: float = 0.97
const FACE_LIGHT: float = 1.1
const KEY_ENERGY: float = 1.35
const CORE_ENERGY: float = 1.7
const HALO_STRENGTH: float = 0.55

var _wedge: Vector2 = _between(WEDGE)
var _wedge_way: Vector2 = _wedge.direction_to(_between(0.0))
var core: MeshInstance3D
## What moves of its machine.
var works: ReactorWorks
## How much the core has lost while the player closes its cage, from 0 to 1. The shots of the
## story start from there. Unlike _sleep, it does not say that anyone sleeps.
var dim: float = 0.0:
	set(value):
		if value != dim:
			dim = value
			_shine()

var _core_material: ShaderMaterial = ShaderMaterial.new()
var _halo_material: ShaderMaterial = ShaderMaterial.new()
var _dust_material: ShaderMaterial = ShaderMaterial.new()
var _ray_material: ShaderMaterial
var _core_lamp: OmniLight3D
## Of the shot that is on, and what is seen of it, which gets there little by little.
var _sleep: float = 0.0
var _seen_sleep: float = 0.0
var _seen_relief: float = 1.0
var _visitor: Node3D = Node3D.new()
var _shot: StringName = &""


func _ready() -> void:
	bounds = AABB(Vector3(-ROOM_RADIUS, -1.0, -ROOM_RADIUS), Vector3(ROOM_RADIUS * 2.0, HEIGHT, ROOM_RADIUS * 2.0))
	_add_model("reactor", 36.0, Vector3(0.0, 3.0, 6.0), Vector2(33.0, 28.0), {
		&"polish": POLISH,
		&"ball": Vector4(CORE_POSITION.x, CORE_POSITION.y, CORE_POSITION.z, CORE_RADIUS),
		&"source": Vector2(CORE_POSITION.x, CORE_POSITION.z),
		&"warm_reach": WARM_LINES,
	})
	_add_lights()
	_add_core()
	works = ReactorWorks.new(_model, CORE_POSITION)
	add_child(works)
	_add_dust()
	_add_life()
	_add_colliders()
	_add_markers()
	_add_shots()
	apply_quality(SettingsData.Quality.MEDIUM)
	_shine()


func _process(delta: float) -> void:
	if _seen_sleep != _sleep:
		_seen_sleep = move_toward(_seen_sleep, _sleep, RealTime.of(delta) / SLEEP_SECONDS)
		_shine()
	if works.relief != _seen_relief:
		_seen_relief = works.relief
		look.life.set_vapor(PIT_VAPOR * _seen_relief, PIT_VAPOR_COLD * _seen_relief)


func apply_quality(quality: SettingsData.Quality) -> void:
	super(quality)
	works.apply_quality(quality)
	works.show_tender(_shot.is_empty())


func be_alarmed(is_on: bool) -> void:
	works.is_alarmed = is_on


func feel(what: Feeling, at: Vector3, strength: float) -> void:
	works.feel(what, at, strength)


## The room is round, and so is the pit.
func _limit_distance(ground: Vector2) -> float:
	var out: Vector2 = (ground - CLOSED_GAP.get_center()).abs() - CLOSED_GAP.size / 2.0
	var gap: float = out.max(Vector2.ZERO).length() + minf(maxf(out.x, out.y), 0.0)
	return minf(gap, _wall_distance(ground))


func glare() -> Vector3:
	return CORE_POSITION


func _wall_distance(ground: Vector2) -> float:
	return minf(minf(ROOM_RADIUS - ground.length(), ground.distance_to(Vector2(0.0, CORE_POSITION.z)) - PIT_RADIUS),
			(_wedge - Vector2(absf(ground.x), ground.y)).dot(_wedge_way))


## Where the wall and the pit are both that far, on the right.
static func _between(gap: float) -> Vector2:
	var z: float = ((ROOM_RADIUS - gap) ** 2.0 - (PIT_RADIUS + gap) ** 2.0 + CORE_POSITION.z ** 2.0) \
			/ (2.0 * CORE_POSITION.z)
	return Vector2(sqrt((ROOM_RADIUS - gap) ** 2.0 - z ** 2.0), z)


func _add_lights() -> void:
	look.environment.volumetric_fog_density = 0.0012
	look.environment.volumetric_fog_albedo = Color(1.0, 0.85, 0.7)
	look.environment.volumetric_fog_length = 60.0
	# From the core, a little higher than it really is, so that shadows are not endless.
	look.key.look_at_from_position(Vector3(0.0, 19.0, -19.0), Vector3(0.0, 0.0, 6.0))
	_core_lamp = look.add_lamp(CORE_POSITION + Vector3(0.0, 0.0, 3.0), AMBER.lerp(Color.WHITE, 0.25), CORE_LAMP_ENERGY, 48.0)
	var bays: Array[Transform3D] = []
	for side: float in [-1.0, 1.0] as Array[float]:
		for degrees: float in LIT_BAYS:
			if degrees == 0.0 and side > 0.0:
				continue
			var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, deg_to_rad(side * degrees))
			bays.append(Transform3D(Basis.from_scale(Vector3(1.0, 11.0, 1.0)), out * 29.6 + Vector3.UP * 15.2))
		look.add_lamp(Vector3(side * 21.0, 9.0, -9.0), CYAN, 3.0, 30.0)
	look.add_shafts(bays, Vector2(0.6, 1.9), WALL_SHAFT)
	look.add_shafts([Transform3D(Basis.from_scale(Vector3(1.0, WORK_LAMP.y, 1.0)), WORK_LAMP)], Vector2(3.0, 9.0), WORK_SHAFT)
	# Behind the player when looking at the core, to tell the characters from the dark.
	look.add_lamp(Vector3(0.0, 14.0, 26.0), Color(0.9, 0.95, 1.0), 8.0, 50.0)


func _add_core() -> void:
	_core_material.shader = CORE_SHADER
	_core_material.set_shader_parameter(&"noise_a", CORE_NOISE_A)
	_core_material.set_shader_parameter(&"noise_b", CORE_NOISE_B)
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = CORE_RADIUS
	sphere.height = CORE_RADIUS * 2.0
	sphere.radial_segments = 48
	sphere.rings = 24
	sphere.material = _core_material
	core = MeshInstance3D.new()
	core.name = "Core"
	core.mesh = sphere
	core.position = CORE_POSITION
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.layers = Look.LAYER_ROOM
	add_child(core)

	_halo_material.shader = HALO_SHADER
	_halo_material.set_shader_parameter(&"noise", CORE_NOISE_A)
	_halo_material.set_shader_parameter(&"core_radius", CORE_RADIUS)
	_halo_material.set_shader_parameter(&"size", HALO_SIZE)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * CORE_RADIUS * HALO_SIZE
	quad.material = _halo_material
	var halo: MeshInstance3D = MeshInstance3D.new()
	halo.name = "Halo"
	halo.mesh = quad
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.add_child(halo)


## Sparks that rise slowly all over the room. The graphics card moves them.
func _add_dust() -> void:
	_dust_material.shader = DUST_SHADER
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 0.06
	quad.material = _dust_material
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 5
	var specks: MultiMesh = MultiMesh.new()
	specks.transform_format = MultiMesh.TRANSFORM_3D
	specks.mesh = quad
	specks.instance_count = DUST_COUNT
	for i: int in DUST_COUNT:
		var flat: Vector2 = Vector2.from_angle(random.randf() * TAU) * sqrt(random.randf()) * ROOM_RADIUS
		specks.set_instance_transform(i, Transform3D(Basis.IDENTITY,
				Vector3(flat.x, random.randf() * DUST_HEIGHT, flat.y)))
	var dust: MultiMeshInstance3D = MultiMeshInstance3D.new()
	dust.name = "Dust"
	dust.multimesh = specks
	dust.custom_aabb = bounds
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)


func _add_life() -> void:
	var screens: Array[Transform3D] = []
	for side: float in [-1.0, 1.0] as Array[float]:
		for degrees: float in SCREEN_BAYS:
			var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, deg_to_rad(side * degrees))
			screens.append(Transform3D(Basis.looking_at(out), out * SCREEN_FAR + Vector3.UP * SCREEN_HEIGHT))
	look.life.add_screens(screens, SCREEN_SIZE)
	var rays: Array[Transform3D] = []
	for way: Vector3 in RAYS:
		var turned: Basis = Basis(Quaternion(Vector3.DOWN, way.normalized()))
		rays.append(Transform3D(turned.scaled_local(Vector3(1.0, RAY_LENGTH, 1.0)), CORE_POSITION + way.normalized() * CORE_RADIUS))
	_ray_material = look.add_shafts(rays, RAY_WIDTH, RAY_LIGHT, true)
	_ray_material.set_shader_parameter(&"birth", 0.12)
	# Only in front of the core: what is behind it is not seen.
	var gratings: PackedVector3Array = []
	for i: int in PIT_PUFFS:
		var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, lerpf(-1.75, 1.75, i / (PIT_PUFFS - 1.0)))
		gratings.append(Vector3(0.0, PIT_FLOOR, CORE_POSITION.z) + out * PIT_AIR)
	look.life.add_vapor(gratings, 13.0, 6.0, PIT_VAPOR, PIT_VAPOR_COLD)


func _add_colliders() -> void:
	_add_box(_solids, Transform3D(Basis.IDENTITY, Vector3(0.0, -1.0, 0.0)), Vector3(80.0, 2.0, 80.0))
	for i: int in LIMIT_SIDES:
		var turned: Basis = Basis(Vector3.UP, TAU * i / LIMIT_SIDES)
		var out: Vector3 = turned * Vector3.BACK
		# The parapet and, behind it, the wall. The camera does cross these.
		_add_limit(Transform3D(turned, out * (ROOM_RADIUS + 1.0) + Vector3.UP * HEIGHT / 2.0),
				Vector3(TAU * (ROOM_RADIUS + 2.0) / LIMIT_SIDES, HEIGHT, 2.0))
		_add_limit(Transform3D(turned, Vector3(0.0, HEIGHT / 2.0, CORE_POSITION.z) + out * (PIT_RADIUS - 1.0)),
				Vector3(TAU * PIT_RADIUS / LIMIT_SIDES, HEIGHT, 2.0))
	for side: float in [-1.0, 1.0] as Array[float]:
		var way: Vector3 = Vector3(_wedge_way.x * side, 0.0, _wedge_way.y)
		_add_limit(Transform3D(Basis.looking_at(way), Vector3(_wedge.x * side, HEIGHT / 2.0, _wedge.y) + way * 2.0),
				Vector3(6.0, HEIGHT, 4.0))
	var gap: Vector2 = CLOSED_GAP.get_center()
	_add_limit(Transform3D(Basis.IDENTITY, Vector3(gap.x, HEIGHT / 2.0, gap.y)), Vector3(CLOSED_GAP.size.x, HEIGHT, CLOSED_GAP.size.y))
	# A lid: what is thrown up would go over the walls.
	_add_limit(Transform3D(Basis.IDENTITY, Vector3(0.0, HEIGHT + 1.5, 0.0)), Vector3(80.0, 3.0, 80.0))
	_add_solids_of_model()


func _add_markers() -> void:
	start = _add_marker(Vector3(0.0, 0.0, 22.0), CORE_POSITION, "PlayerStart")
	_add_spawns([Vector2(-7, 2), Vector2(4.5, 2.5), Vector2(-14.5, 3.5), Vector2(15.5, 2), Vector2(-14, -1), Vector2(16, -1.5),
			Vector2(0, 8)], [Vector2(-5, 19), Vector2(5, 18.5), Vector2(-8, 11), Vector2(6.5, 12), Vector2(-9.5, 14.5),
			Vector2(12, 19), Vector2(1, 3), Vector2(-3, 6), Vector2(13, 8), Vector2(-12, 1), Vector2(10, 22),
			Vector2(-9, 22)])


func _add_shots() -> void:
	_add_view_of(start.position, "")
	_add_shot(&"reactor_wide", Vector3(-9.0, 2.2, 25.0), Vector3(0.0, 8.0, -19.0))
	_add_shot(&"reactor_glimpse", Vector3(3.0, 2.0, 25.5), Vector3(0.0, 9.5, -19.0))
	_add_shot(&"reactor_cage", Vector3(6.5, 3.0, 1.0), CORE_POSITION + Vector3.DOWN * 1.5)
	_add_shot(&"guardian_rises", Vector3(-5.5, 0.9, 8.0), Vector3(0.0, 4.5, -6.0))
	_add_shot(&"guardian_down", Vector3(5.0, 4.0, 9.0), Vector3(-0.5, 1.0, 0.0))
	_add_shot(&"reactor_heart", Vector3(0.0, 8.5, 0.5), CORE_POSITION)
	_add_shot(&"reactor_dims", Vector3(12.0, 5.0, 6.0), CORE_POSITION)
	_add_shot(&"reactor_dark", Vector3(0.0, 5.5, 26.0), Vector3(0.0, 8.0, -19.0))
	_add_shot(&"cage_opens", Vector3(-8.0, 2.0, 1.5), CORE_POSITION)
	_add_shot(&"reactor_free", Vector3(0.0, 1.6, 6.0), CORE_POSITION + Vector3.UP)
	# To close it, they put the glove in its place, at the edge of the pit.
	_add_view_of(PEDESTAL + Vector3(0.0, 0.0, 3.0), "/close")
	_add_stand([&"glove_in_cage", &"reactor_dims"], PEDESTAL + Vector3(0.0, 0.0, 1.5), CORE_POSITION)
	_add_shot(&"glove_in_cage", PEDESTAL + Vector3(1.5, 2.0, 4.7), PEDESTAL + Vector3(-0.6, 3.9, -5.0))
	_add_extra(_create_glove(), [&"glove_in_cage", &"reactor_dims", &"reactor_dark", &"sentinel_visits"])
	# The one of the truce, if it is alive, comes to say good morning.
	_add_shot(&"sentinel_visits", VISIT_CAMERA, VISIT_AIM)
	_add_calm_sentinel(_visitor, VISIT, VISIT_TURN)
	_add_extra(_visitor, [&"sentinel_visits"])


func _add_view_of(feet: Vector3, ending: String) -> void:
	_add_stand([StringName("vega_face" + ending)], feet, CORE_POSITION)
	_add_shot(StringName("vega_face" + ending), feet + Vector3(0.9, 1.5, -1.7), feet + Vector3.UP * 1.3)


## The one that VEGA-7 wore, on its own and lit, turned so that its ring is seen.
func _create_glove() -> Node3D:
	var glove: Gauntlet = Gauntlet.new()
	glove.name = "Glove"
	glove.glow.emission = PlayerModel.CALM_COLOR
	glove.glow.emission_energy_multiplier = GLOVE_ENERGY
	glove.transform = Transform3D(GLOVE_TURN, PEDESTAL + Vector3.UP * GLOVE_HEIGHT - GLOVE_TURN * Gauntlet.RING_CENTER)
	return glove


func begin_shot(id: StringName, ending: StringName) -> void:
	# Once it goes out, it stays like that for the rest of the story.
	var is_awake: bool = id.is_empty() or (id == &"glove_in_cage" and _sleep == 0.0)
	_sleep = 0.0 if id.is_empty() else maxf(_sleep, SLEEP_IN_SHOTS.get(id, 0.0))
	# It is only seen going out if it was seen awake.
	if id.is_empty() or _shot.is_empty():
		_seen_sleep = _sleep
	super(id, ending)
	for extra: Node3D in _extras:
		# Until then, they are still wearing it.
		extra.visible = extra.visible and not is_awake
	_shot = id
	works.show_tender(id.is_empty())
	var is_free: bool = id == &"reactor_free"
	works.release(is_free)
	core.position = CORE_POSITION + (Vector3.UP * 2.0 if is_free else Vector3.ZERO)
	core.scale = Vector3.ONE * (1.2 if is_free else 1.0)
	_shine()
	if _visitor.visible:
		clear_floor(VISIT, FALLEN_SIZE / 2.0)
		clear_floor(VISIT.lerp(VISIT_CAMERA, 0.6), FALLEN_SIZE / 2.0)
		clear_floor(VISIT, FALLEN_SIZE / 2.0)


## The core and all the lights, as this shot and what the core has lost ask for.
func _shine() -> void:
	# While they play it only gets weaker: it is still orange. Asleep, nothing is.
	var weak: float = dim * (1.0 - _seen_sleep)
	var fire: float = 1.35 if _shot == &"reactor_free" else 1.0 - 0.9 * weak
	# It is so bright that it would seem to go out only at the end.
	fire *= (1.0 - _seen_sleep) ** 2.0
	_core_material.set_shader_parameter(&"energy", CORE_ENERGY * fire)
	_core_material.set_shader_parameter(&"asleep", _seen_sleep)
	_dust_material.set_shader_parameter(&"asleep", _seen_sleep)
	_halo_material.set_shader_parameter(&"strength", HALO_STRENGTH * fire)
	_ray_material.set_shader_parameter(&"color", RAY_LIGHT * fire)
	var mains: float = _mains()
	works.asleep = _seen_sleep
	works.coolant.set_shader_parameter(&"lamps", mains * (1.0 - 0.45 * _seen_sleep))
	works.coolant.set_shader_parameter(&"powered", power)
	_core_lamp.light_energy = CORE_LAMP_ENERGY * (1.0 - _seen_sleep) * mains
	var light: float = PLAY_LIGHT if _shot.is_empty() else FACE_LIGHT if _shot == &"vega_face" else SHOT_LIGHT
	look.dim(light * (1.0 - 0.2 * weak) * lerpf(1.0, ASLEEP_LIGHT, _seen_sleep) * mains * lerpf(1.0, POWERED_LIGHT, power),
			(1.0 - 0.35 * weak) * _lamp_part())
	look.lose_fire(_seen_sleep)
	look.set_value(&"ball_light", CORE_MIRRORED * CORE_ENERGY * fire)
	look.key.light_energy = KEY_ENERGY * (1.0 - 0.6 * weak) * _key_part()
	look.key.light_color = AMBER.lerp(Color.WHITE, 0.9).lerp(ASLEEP_KEY, _seen_sleep)


## With the reactor asleep nobody is there any more: they are behind the camera.
func stand(id: StringName) -> Transform3D:
	return start.transform if id == &"glove_in_cage" and _sleep > 0.0 else super(id)


func shot(id: StringName) -> Transform3D:
	if id == &"glove_in_cage" and _sleep > 0.0:
		var from: Vector3 = PEDESTAL + Vector3(0.5, GLOVE_HEIGHT + 0.35, 1.9)
		return Transform3D(Basis.looking_at(PEDESTAL + Vector3(0.0, GLOVE_HEIGHT + 0.1, 0.0) - from), from)
	return super(id)
