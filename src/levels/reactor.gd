class_name Reactor
extends Level
## The reactor room: a round hall with the captive fragment to the north, over its pit.
## tools/assetlib/reactor.py places and lights what is seen; the measures here follow it.

const MODEL: PackedScene = preload("res://assets/godot_tps_demo/reactor/reactor.glb")
const SURROUNDINGS: Texture2D = preload("res://assets/godot_tps_demo/reactor/surroundings.hdr")
const FLOOR_LIGHT: Texture2D = preload("res://assets/godot_tps_demo/reactor/floor_light.png")
const FLOOR_FLOW: Texture2D = preload("res://assets/godot_tps_demo/reactor/floor_flow.png")
const CORE_SHADER: Shader = preload("res://src/levels/core.gdshader")
const HALO_SHADER: Shader = preload("res://src/levels/halo.gdshader")
const DUST_SHADER: Shader = preload("res://src/levels/dust.gdshader")
const CORE_NOISE_A: Texture2D = preload("res://assets/godot_tps_demo/textures/core_inner_noise.png")
const CORE_NOISE_B: Texture2D = preload("res://assets/godot_tps_demo/textures/core_inner_noise2.png")

const CORE_POSITION: Vector3 = Vector3(0.0, 12.54, -19.0)
const CORE_RADIUS: float = 4.2
const AMBER: Color = Color(1.0, 0.55, 0.22)
const CYAN: Color = Color(0.3, 0.85, 1.0)

## How far one can walk from the center of the room, and how close to the core.
const ROOM_RADIUS: float = 28.5
const PIT_RADIUS: float = 18.4
const HEIGHT: float = 20.0
const LIMIT_SIDES: int = 24
## Side of the halo, in radiuses of the core.
const HALO_SIZE: float = 9.0
const DUST_COUNT: int = 160
## The same as in its shader.
const DUST_HEIGHT: float = 14.0

var core: MeshInstance3D

var _model: Node3D


func _ready() -> void:
	bounds = AABB(Vector3(-ROOM_RADIUS, -1.0, -ROOM_RADIUS), Vector3(ROOM_RADIUS * 2.0, HEIGHT, ROOM_RADIUS * 2.0))
	_add_look()
	_add_core()
	_add_dust()
	_add_colliders()
	_add_markers()
	_add_shots()
	apply_quality(Look.MEDIUM)


func is_inside(point: Vector3) -> bool:
	var ground: Vector2 = Vector2(point.x, point.z)
	return ground.length() < ROOM_RADIUS and ground.distance_to(Vector2(0.0, CORE_POSITION.z)) > PIT_RADIUS \
			and super(point)


func _add_look() -> void:
	look = Look.new(SURROUNDINGS)
	add_child(look)
	_model = MODEL.instantiate()
	add_child(_model)
	look.dress(_model, {
		&"surroundings": SURROUNDINGS,
		&"surroundings_eye": Vector3(0.0, 3.0, 6.0),
		&"room_size": Vector2(33.0, 28.0),
		&"floor_light": FLOOR_LIGHT,
		&"floor_flow": FLOOR_FLOW,
		&"floor_half": 36.0,
	})
	look.environment.volumetric_fog_density = 0.0018
	look.environment.volumetric_fog_albedo = Color(1.0, 0.85, 0.7)
	look.environment.volumetric_fog_length = 60.0
	# From the core, a little higher than it really is, so that shadows are not endless.
	look.key.look_at_from_position(Vector3(0.0, 19.0, -19.0), Vector3(0.0, 0.0, 6.0))
	look.key.light_color = AMBER.lerp(Color.WHITE, 0.9)
	look.key.light_energy = 1.35
	look.add_lamp(CORE_POSITION + Vector3(0.0, 0.0, 3.0), AMBER.lerp(Color.WHITE, 0.25), 3.0, 48.0)
	for side: float in [-1.0, 1.0] as Array[float]:
		look.add_lamp(Vector3(side * 21.0, 9.0, -9.0), CYAN, 3.0, 30.0)
	# Behind the player when looking at the core, to tell the characters from the dark.
	look.add_lamp(Vector3(0.0, 14.0, 26.0), Color(0.9, 0.95, 1.0), 8.0, 50.0)


func _add_core() -> void:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = CORE_SHADER
	material.set_shader_parameter(&"noise_a", CORE_NOISE_A)
	material.set_shader_parameter(&"noise_b", CORE_NOISE_B)
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = CORE_RADIUS
	sphere.height = CORE_RADIUS * 2.0
	sphere.radial_segments = 48
	sphere.rings = 24
	sphere.material = material
	core = MeshInstance3D.new()
	core.name = "Core"
	core.mesh = sphere
	core.position = CORE_POSITION
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.layers = Look.LAYER_ROOM
	add_child(core)

	var halo_material: ShaderMaterial = ShaderMaterial.new()
	halo_material.shader = HALO_SHADER
	halo_material.set_shader_parameter(&"core_radius", CORE_RADIUS)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * CORE_RADIUS * HALO_SIZE
	quad.material = halo_material
	var halo: MeshInstance3D = MeshInstance3D.new()
	halo.name = "Halo"
	halo.mesh = quad
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.add_child(halo)


## Sparks that rise slowly all over the room. The graphics card moves them.
func _add_dust() -> void:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = DUST_SHADER
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 0.06
	quad.material = material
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
	_add_solids_of(_model)


func _add_markers() -> void:
	player_start = _add_marker(Vector3(0.0, 0.0, 22.0), CORE_POSITION, "PlayerStart")
	for at: Vector2 in [Vector2(-7, 2), Vector2(7, 1), Vector2(-15, 9), Vector2(16, 8), Vector2(-20, 1),
			Vector2(20, 2), Vector2(0, 8)] as Array[Vector2]:
		enemy_spawns.append(_add_marker(Vector3(at.x, 0.0, at.y), player_start.position, "EnemySpawn"))
	for at: Vector2 in [Vector2(-5, 19), Vector2(5, 18.5), Vector2(-8, 11), Vector2(6, 11), Vector2(-17, 13),
			Vector2(16, 17), Vector2(1, 3), Vector2(-3, 6), Vector2(13, 8), Vector2(-12, 1), Vector2(10, 22),
			Vector2(-9, 22)] as Array[Vector2]:
		debris_spawns.append(_add_marker(Vector3(at.x, 0.0, at.y), Vector3.ZERO, "DebrisSpawn"))


## Those of the core show it alone; those of VEGA-7 expect the player at player_start.
func _add_shots() -> void:
	var start: Vector3 = player_start.position
	var chest: Vector3 = start + Vector3.UP * 1.3
	_add_shot(&"reactor_wide", Vector3(-9.0, 2.2, 25.0), Vector3(0.0, 8.0, -19.0))
	_add_shot(&"reactor_cage", Vector3(6.5, 3.0, 1.0), CORE_POSITION + Vector3.DOWN * 1.5)
	_add_shot(&"guardian_rises", Vector3(-5.5, 0.9, 8.0), Vector3(0.0, 4.5, -6.0))
	_add_shot(&"guardian_down", Vector3(5.0, 4.0, 9.0), Vector3(-0.5, 1.0, 0.0))
	_add_shot(&"reactor_heart", Vector3(0.0, 8.5, 0.5), CORE_POSITION)
	_add_shot(&"glove_in_cage", start + Vector3(1.9, 2.1, 3.0), CORE_POSITION + Vector3.DOWN * 3.0)
	_add_shot(&"vega_face", start + Vector3(0.7, 1.5, -2.1), chest)
	_add_shot(&"reactor_dims", Vector3(12.0, 5.0, 6.0), CORE_POSITION)
	_add_shot(&"reactor_dark", Vector3(0.0, 5.5, 26.0), Vector3(0.0, 8.0, -19.0))
	_add_shot(&"cage_opens", Vector3(-8.0, 2.0, 1.5), CORE_POSITION)
	_add_shot(&"reactor_free", Vector3(0.0, 1.6, 6.0), CORE_POSITION + Vector3.UP)
