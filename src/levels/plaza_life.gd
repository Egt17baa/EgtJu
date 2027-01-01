class_name PlazaLife
extends Node3D
## What moves in the plaza, whoever comes: four robots that water its plants, a balloon that goes around under the vault and makes its rain, the
## clothes that dry and the water of the fountain. Nothing of it is alive: the bees are the first living beings of the game, and the sentinels
## lower their weapons before any. In a fight the robots hide in their own pots, and look like one more; the balloon holds its rain, and the
## fountain runs low. Once it is over all of it is back, and the fountain is glad. Nobody can touch any of it, so nothing has a body. Low goes
## without it.
## tools/blender/plaza_life.py makes what is seen.

const SCENE: PackedScene = preload("res://assets/vortice/places/plaza_life.glb")
const SHADER: Shader = preload("res://src/levels/plaza_life.gdshader")
const WATER_SHADER: Shader = preload("res://src/levels/running_water.gdshader")
const DRIZZLE_SHADER: Shader = preload("res://src/levels/drizzle.gdshader")
const NOISE: Texture2D = preload("res://assets/godot_tps_demo/textures/core_inner_noise.png")

const CALM_SECONDS: float = 3.0
## By robot: the side, and from where to where it goes, in z: before the houses, out of where one walks. Nothing grows over their lanes, nor is
## there anything in them: tools/assetlib/plaza.py has the same numbers.
const GARDENERS: Array[Vector3] = [Vector3(-1, -26.8, -23.4), Vector3(1, 9.3, 15.4), Vector3(-1, -3.9, 1.0), Vector3(1, -15.9, -10.2)]
## The first ones, which medium shows: one on each side.
const FEW_GARDENERS: int = 2
const LANE: float = 24.92
const GARDENER_SCALE: float = 1.15
const GARDENER_PACE: float = 0.9
## Metres from a plant to the next one, and seconds that it takes to water each.
const PLANTS_APART: float = 2.3
const WATERING_SECONDS: float = 3.6
## How far the can tips.
const TIP: float = 0.55

## The way of the balloon: half of its length to each side, its height, and seconds for all of it.
const BALLOON_WAY: Vector2 = Vector2(9.5, 17.0)
const BALLOON_HIGH: float = 12.0
const BALLOON_SECONDS: float = 130.0
const STREAKS: int = 70
## The lines of clothes: where the middle of each one is, and its turn in degrees: over the wall of the goal, and on two roofs.
const LINES: Array[Vector4] = [Vector4(-26.15, 5.9, -16.33, 90.0), Vector4(-26.15, 5.9, -12.5, 90.0), Vector4(-26.15, 5.9, -8.67, 90.0),
	Vector4(-27.4, 8.28, -27.8, 90.0), Vector4(15.0, 8.28, 32.3, 180.0)]
const LINE_STRETCH: float = 1.13
## How much the fountain runs in a fight, and for a while after it.
const LOW_FLOW: float = 0.45
const GLAD_FLOW: float = 1.3


class Gardener:
	var side: float = 1.0
	var reach: Vector2 = Vector2.ZERO
	var z: float = 0.0
	var way: float = 1.0
	var yaw: float = 0.0
	var speed: float = 0.0
	## Until the next plant, in metres, and of the one in hand, in seconds.
	var left: float = PLANTS_APART
	var watering: float = 0.0
	## From 0, at work, to 1, in its pot; and where it looks.
	var hidden: float = 0.0
	var tip: float = 0.0
	var look: float = 0.0


## There is a fight.
var is_alarmed: bool = false
var gardeners: Array[Gardener] = []
## Where the balloon is.
var balloon: Vector3 = Vector3.ZERO
## How much the fountain runs: 1, as always.
var flow: float = 1.0

var _calm: float = CALM_SECONDS
var _time: float = 0.0
var _gladness: float = 0.0
var _gust: float = 0.0
## Of the balloon, which slows down little by little.
var _way_time: float = 0.0
var _way_speed: float = 1.0
var _rain: float = 1.0
var _material: ShaderMaterial = ShaderMaterial.new()
var _water: ShaderMaterial = ShaderMaterial.new()
var _drizzle: ShaderMaterial = ShaderMaterial.new()
var _gardener_items: MultiMesh
## How many of the robots are seen: the others wait where they are.
var _shown: int = GARDENERS.size()
var _balloon_node: Node3D = Node3D.new()


func _ready() -> void:
	name = "PlazaLife"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_material.shader = SHADER
	_water.shader = WATER_SHADER
	_water.set_shader_parameter(&"noise", NOISE)
	_drizzle.shader = DRIZZLE_SHADER
	_drizzle.set_shader_parameter(&"high", BALLOON_HIGH - 2.3)
	var made: Node = SCENE.instantiate()
	var room: AABB = AABB(Vector3(-28.0, -0.5, -33.0), Vector3(56.0, 15.5, 66.0))
	_gardener_items = _add("Gardeners", _mesh(made, "gardener"), GARDENERS.size(), _material, room, self)
	var lines: MultiMesh = _add("Clothes", _mesh(made, "clothes"), LINES.size(), _material, room, self)
	for i: int in LINES.size():
		var line: Vector4 = LINES[i]
		var stretch: float = LINE_STRETCH if i < 3 else 1.0
		lines.set_instance_transform(i, Transform3D(Basis(Vector3.UP, deg_to_rad(line.w)).scaled_local(Vector3(stretch, 1.0, 1.0)), Vector3(line.x, line.y, line.z)))
	var fountain: MultiMesh = _add("Water", _mesh(made, "water"), 1, _water, AABB(Vector3(-13.0, 0.0, -3.0), Vector3(15.0, 3.5, 16.0)), self)
	fountain.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(Plaza.FOUNTAIN.x, 0.0, Plaza.FOUNTAIN.z)))
	_add_balloon(_mesh(made, "balloon"))
	made.free()
	for about: Vector3 in GARDENERS:
		var one: Gardener = Gardener.new()
		one.side = about.x
		one.reach = Vector2(about.y, about.z)
		one.z = lerpf(about.y, about.z, 0.35)
		gardeners.append(one)
	_process(0.0)


func _process(delta: float) -> void:
	var pace: float = HangarCrew.CALM_PACE if Settings.data.comfort else 1.0
	_time += delta * pace
	_calm = 0.0 if is_alarmed else _calm + delta
	_gladness = move_toward(_gladness, 0.0, delta / 6.0)
	_gust = move_toward(_gust, 0.0, delta * 0.8)
	_material.set_shader_parameter(&"wind", lerpf(1.0, 2.6, _gust))
	flow = move_toward(flow, (LOW_FLOW if is_scared() else 1.0) + (GLAD_FLOW - 1.0) * minf(_gladness * 3.0, 1.0), delta * 0.5)
	_water.set_shader_parameter(&"flow", flow)
	for i: int in _shown:
		_tend(gardeners[i], delta * pace)
		_pose_gardener(i)
	_float(delta * pace)


func set_quality(quality: SettingsData.Quality) -> void:
	visible = quality != SettingsData.Quality.LOW
	set_process(visible)
	_shown = GARDENERS.size() if quality == SettingsData.Quality.HIGH else FEW_GARDENERS
	_gardener_items.visible_instance_count = _shown


func is_scared() -> bool:
	return _calm < CALM_SECONDS


## See Level.feel().
func feel(what: Level.Feeling, strength: float) -> void:
	match what:
		Level.Feeling.WAVE:
			_calm = 0.0
		Level.Feeling.CALM:
			_gladness = 1.0
		Level.Feeling.BLOW:
			if not Settings.data.comfort:
				_gust = maxf(_gust, strength)


## From plant to plant, with a while for each.
func _tend(one: Gardener, delta: float) -> void:
	one.hidden = move_toward(one.hidden, 1.0 if is_scared() else 0.0, delta * (5.0 if is_scared() else 0.9))
	# When it comes out of the pot it looks around first.
	one.look = sin(_time * 2.2 + one.z) * (0.9 if one.hidden > 0.02 else 0.18)
	var wants_tip: bool = false
	if one.hidden > 0.0:
		one.speed = 0.0
	elif one.watering > 0.0:
		one.watering -= delta
		one.speed = 0.0
		wants_tip = one.watering > 0.5 and one.watering < WATERING_SECONDS - 0.9
		one.yaw = rotate_toward(one.yaw, PI / 2.0 * one.side, delta * 3.0)
	else:
		one.yaw = rotate_toward(one.yaw, 0.0 if one.way > 0.0 else PI, delta * 3.0)
		one.speed = move_toward(one.speed, GARDENER_PACE, delta * 1.5)
		one.z += one.way * one.speed * delta
		one.left -= one.speed * delta
		if one.z > one.reach.y and one.way > 0.0 or one.z < one.reach.x and one.way < 0.0:
			one.way = -one.way
		if one.left <= 0.0:
			one.left = PLANTS_APART
			one.watering = WATERING_SECONDS
	one.tip = move_toward(one.tip, TIP if wants_tip else 0.0, delta * 1.4)


func _pose_gardener(index: int) -> void:
	var one: Gardener = gardeners[index]
	# It sways as it rolls, and dances when a fight is over.
	var sway: float = sin(_time * 7.0 + index) * (0.035 * one.speed + 0.10 * _gladness * (1.0 - one.hidden))
	var turned: Basis = Basis(Vector3.UP, one.yaw) * Basis(Vector3.BACK, sway)
	_gardener_items.set_instance_transform(index, Transform3D(turned.scaled(Vector3.ONE * GARDENER_SCALE), Vector3(one.side * LANE, 0.0, one.z)))
	_gardener_items.set_instance_custom_data(index, Color(smoothstep(0.0, 1.0, one.hidden), one.tip, one.look))


## Around and around, without haste.
func _float(delta: float) -> void:
	_way_speed = move_toward(_way_speed, 0.35 if is_scared() else 1.0, delta * 0.25)
	_way_time += delta * _way_speed
	_rain = move_toward(_rain, 0.0 if is_scared() else 1.0, delta * 0.6)
	_drizzle.set_shader_parameter(&"amount", _rain)
	var angle: float = _way_time / BALLOON_SECONDS * TAU + 2.2
	balloon = Vector3(sin(angle) * BALLOON_WAY.x, BALLOON_HIGH + 0.18 * sin(_time * 0.5), cos(angle) * BALLOON_WAY.y)
	var ahead: Vector3 = Vector3(cos(angle) * BALLOON_WAY.x, 0.0, -sin(angle) * BALLOON_WAY.y)
	_balloon_node.transform = Transform3D(Basis(Vector3.UP, atan2(ahead.x, ahead.z)) * Basis(Vector3.BACK, 0.03 * sin(_time * 0.37)), balloon)


func _add_balloon(mesh: Mesh) -> void:
	_balloon_node.name = "Balloon"
	add_child(_balloon_node)
	var around: AABB = AABB(Vector3(-4.0, -3.0, -5.0), Vector3(8.0, 6.0, 10.0))
	_add("Body", mesh, 1, _material, around, _balloon_node).set_instance_transform(0, Transform3D.IDENTITY)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.018, 0.55)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 9
	var rain: MultiMesh = _add("Rain", quad, STREAKS, _drizzle, AABB(Vector3(-1.5, -13.0, -2.0), Vector3(3.0, 13.0, 4.0)), _balloon_node)
	for i: int in STREAKS:
		var side: float = 1.0 if i % 2 == 0 else -1.0
		rain.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(side * 0.95 + random.randf_range(-0.28, 0.28), -2.05, random.randf_range(-1.5, 1.5))))
		rain.set_instance_custom_data(i, Color(random.randf(), random.randf_range(0.50, 0.68), 0.0))


static func _mesh(made: Node, title: String) -> Mesh:
	return (made.get_node(NodePath(title)) as MeshInstance3D).mesh


static func _add(title: String, mesh: Mesh, count: int, material: ShaderMaterial, room: AABB, where: Node3D) -> MultiMesh:
	var items: MultiMesh = MultiMesh.new()
	items.transform_format = MultiMesh.TRANSFORM_3D
	items.use_custom_data = true
	items.mesh = mesh
	items.instance_count = count
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = items
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = room
	where.add_child(node)
	return items
