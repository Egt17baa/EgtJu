class_name PlazaLife
extends Node3D
## What lives in the plaza, whoever comes: four robots that water its plants, its doves, a balloon that goes around under the vault and makes its
## rain, the clothes that dry and the water of the fountain. In a fight the robots hide in their own pots, and look like one more; the doves
## fly up and do not come down until it is over; the balloon holds its rain, and the fountain runs low. Once it is over all of it is back, and
## the fountain is glad. Nobody can touch any of it, so nothing has a body. Low goes without it.
## tools/blender/plaza_life.py makes what is seen.

const SCENE: PackedScene = preload("res://assets/vortice/places/plaza_life.glb")
const SHADER: Shader = preload("res://src/levels/plaza_life.gdshader")
const WATER_SHADER: Shader = preload("res://src/levels/running_water.gdshader")
const DRIZZLE_SHADER: Shader = preload("res://src/levels/drizzle.gdshader")
const NOISE: Texture2D = preload("res://assets/godot_tps_demo/textures/core_inner_noise.png")

const CALM_SECONDS: float = 3.0
## By robot: the side, and from where to where it goes, in z: before the houses, out of where one walks.
const GARDENERS: Array[Vector3] = [Vector3(-1, -26.0, -19.6), Vector3(1, 6.4, 17.6), Vector3(-1, -5.0, 5.4), Vector3(1, -17.0, -6.6)]
## The first ones, which medium shows: a robot on each side and some doves.
const FEW_GARDENERS: int = 2
const FEW_DOVES: int = 5
const LANE: float = 25.1
const GARDENER_SCALE: float = 1.15
const GARDENER_PACE: float = 0.9
## Metres from a plant to the next one, and seconds that it takes to water each.
const PLANTS_APART: float = 2.3
const WATERING_SECONDS: float = 3.6
## How far the can tips.
const TIP: float = 0.55

const DOVES: int = 12
const DOVE_SCALE: float = 1.15
const DOVE_SPEED: float = 7.0
const DOVE_PUSH: float = 9.0
## How near one gets before they fly off, and how near a blow is.
const SHY: float = 3.2
const BLOW_FAR: float = 16.0
## Where they fly: around the middle, how far from it and how high.
const FLIGHT_FAR: Vector2 = Vector2(9.0, 17.0)
const FLIGHT_HIGH: Vector2 = Vector2(9.8, 12.6)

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


class Dove:
	var at: Vector3 = Vector3.ZERO
	var velocity: Vector3 = Vector3.ZERO
	var home: Vector3 = Vector3.ZERO
	var own: float = 0.0
	var yaw: float = 0.0
	var beat: float = 0.0
	## From 0, folded, to 1.
	var open: float = 0.0
	var is_flying: bool = false
	## Seconds until it goes, or until it may come back.
	var wait: float = -1.0


## There is a fight.
var is_alarmed: bool = false
var gardeners: Array[Gardener] = []
var doves: Array[Dove] = []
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
var _dove_items: MultiMesh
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
	_dove_items = _add("Doves", _mesh(made, "dove"), DOVES, _material, room, self)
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
	var homes: PackedVector3Array = _perches()
	for i: int in DOVES:
		var one: Dove = Dove.new()
		one.own = fposmod(i * 0.618034, 1.0)
		one.home = homes[i]
		one.at = one.home
		one.yaw = one.own * TAU
		doves.append(one)
	_process(0.0)


## On the edge of the fountain, on the stones, on the lines of lamps and on the roofs.
static func _perches() -> PackedVector3Array:
	var places: PackedVector3Array = []
	for angle: float in [0.5, 1.1, 3.9] as Array[float]:
		places.append(Vector3(Plaza.FOUNTAIN.x + sin(angle) * 1.6, 0.48, Plaza.FOUNTAIN.z + cos(angle) * 1.6))
	places.append_array([Vector3(-5.2, 0.0, -12.4), Vector3(-4.6, 0.0, -12.9), Vector3(-5.6, 0.0, -13.2), Vector3(10.3, 0.0, 9.2), Vector3(10.9, 0.0, 8.6)] as Array[Vector3])
	places.append_array([Vector3(-20.0, 8.25, 0.35), Vector3(-19.4, 8.2, 0.35), Vector3(-26.2, 4.62, -14.4), Vector3(4.0, 7.48, -31.1)] as Array[Vector3])
	return places


func _process(delta: float) -> void:
	var pace: float = HangarCrew.CALM_PACE if Settings.data.comfort else 1.0
	_time += delta * pace
	_calm = 0.0 if is_alarmed else _calm + delta
	_gladness = move_toward(_gladness, 0.0, delta / 6.0)
	_gust = move_toward(_gust, 0.0, delta * 0.8)
	_material.set_shader_parameter(&"wind", lerpf(1.0, 2.6, _gust))
	flow = move_toward(flow, (LOW_FLOW if is_scared() else 1.0) + (GLAD_FLOW - 1.0) * minf(_gladness * 3.0, 1.0), delta * 0.5)
	_water.set_shader_parameter(&"flow", flow)
	for i: int in gardeners.size():
		_tend(gardeners[i], delta * pace)
		_pose_gardener(i)
	var near: Vector3 = _who_comes()
	for i: int in doves.size():
		_fly(doves[i], near, delta)
		_pose_dove(i)
	_float(delta * pace)


func set_quality(quality: SettingsData.Quality) -> void:
	visible = quality != SettingsData.Quality.LOW
	set_process(visible)
	var has_all: bool = quality == SettingsData.Quality.HIGH
	_gardener_items.visible_instance_count = GARDENERS.size() if has_all else FEW_GARDENERS
	_dove_items.visible_instance_count = DOVES if has_all else FEW_DOVES


func is_scared() -> bool:
	return _calm < CALM_SECONDS


## See Level.feel().
func feel(what: Level.Feeling, at: Vector3, strength: float) -> void:
	match what:
		Level.Feeling.WAVE:
			_calm = 0.0
		Level.Feeling.CALM:
			_gladness = 1.0
		Level.Feeling.BLOW:
			if not Settings.data.comfort:
				_gust = maxf(_gust, strength)
			for one: Dove in doves:
				if one.at.distance_to(at) < BLOW_FAR:
					_scare(one)


## Where whoever plays is, more or less: before the camera.
func _who_comes() -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return Vector3.INF
	var ahead: Vector3 = -camera.global_basis.z
	return camera.global_position + Vector3(ahead.x, 0.0, ahead.z).normalized() * 3.0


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


func _scare(one: Dove) -> void:
	if not one.is_flying and one.wait < 0.0:
		one.wait = one.own * 0.5


func _fly(one: Dove, near: Vector3, delta: float) -> void:
	if not one.is_flying:
		one.open = move_toward(one.open, 0.0, delta * 4.0)
		if is_scared() or one.home.y < 1.0 and near.is_finite() and Vector2(near.x - one.at.x, near.z - one.at.z).length() < SHY:
			_scare(one)
		if one.wait >= 0.0:
			one.wait -= delta
			if one.wait < 0.0:
				one.is_flying = true
				one.wait = lerpf(5.0, 11.0, one.own)
				one.velocity = Vector3(sin(one.yaw) * 2.0, 4.5, cos(one.yaw) * 2.0)
		return
	one.wait -= 0.0 if is_scared() else delta
	var is_coming: bool = one.wait < 0.0
	var turn: float = (1.0 if one.own > 0.3 else -1.0) * (_time * 0.42 + one.own * TAU)
	var goal: Vector3 = Vector3(sin(turn) * lerpf(FLIGHT_FAR.x, FLIGHT_FAR.y, one.own), lerpf(FLIGHT_HIGH.x, FLIGHT_HIGH.y, fposmod(one.own * 5.0, 1.0)),
			cos(turn) * lerpf(FLIGHT_FAR.x, FLIGHT_FAR.y, one.own) * 1.2)
	if is_coming:
		goal = one.home
		if near.is_finite() and one.home.y < 1.0 and Vector2(near.x - one.home.x, near.z - one.home.z).length() < SHY * 1.5:
			one.wait = 3.0
	var away: Vector3 = goal - one.at
	var wanted: Vector3 = away.limit_length(DOVE_SPEED) if not is_coming else away.normalized() * clampf(away.length() * 1.2, 0.8, DOVE_SPEED)
	one.velocity = one.velocity.move_toward(wanted, DOVE_PUSH * delta * (1.8 if is_coming else 1.0))
	one.at += one.velocity * delta
	var is_gliding: bool = one.velocity.y < 0.4 and sin(_time * 0.9 + one.own * 20.0) > 0.1 and away.length() > 2.0
	one.open = move_toward(one.open, 0.62 if is_gliding else 1.0, delta * 3.0)
	one.beat += delta * (3.0 if is_gliding else lerpf(15.0, 19.0, one.own))
	if Vector2(one.velocity.x, one.velocity.z).length() > 0.3:
		one.yaw = rotate_toward(one.yaw, atan2(one.velocity.x, one.velocity.z), delta * 6.0)
	if is_coming and one.at.distance_to(one.home) < 0.12:
		one.at = one.home
		one.is_flying = false
		one.wait = -1.0


func _pose_dove(index: int) -> void:
	var one: Dove = doves[index]
	var nose: float = 0.0
	var at: Vector3 = one.at
	if one.is_flying:
		nose = -clampf(one.velocity.y * 0.11, -0.5, 0.8)
	else:
		# It pecks, now and then, and looks elsewhere.
		var pecks: float = maxf(sin(_time * 0.8 + one.own * 30.0), 0.0) if one.home.y < 1.0 else 0.0
		nose = pecks * (0.5 + 0.5 * sin(_time * 7.0 + one.own * 9.0)) * 0.8 - 0.25
		at.y += 0.09
	var turned: Basis = Basis(Vector3.UP, one.yaw + (0.0 if one.is_flying else sin(floorf(_time * 0.5 + one.own * 7.0) * 2.4) * 0.5)) * Basis(Vector3.RIGHT, nose)
	_dove_items.set_instance_transform(index, Transform3D(turned.scaled(Vector3.ONE * DOVE_SCALE), at))
	_dove_items.set_instance_custom_data(index, Color(one.beat, one.open, 0.0))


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
