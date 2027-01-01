class_name YardLife
extends Node3D
## What lives in the gravity yard, whoever comes: fish of light that swim in the air around its Heart, water and petals that
## fall upwards, the robots that look after the garden from their walk, and what drifts outside. The tide takes them all up.
## Nobody can reach any of it, so nothing has a body. Low goes on with the water alone.
## tools/blender/yard_life.py makes the fish and the rocks.

const SCENE: PackedScene = preload("res://assets/vortice/places/yard_life.glb")
const ROBOT_SCENE: PackedScene = preload("res://assets/vortice/places/hangar_crew.glb")
const ROBOT_SHADER: Shader = preload("res://src/levels/crew.gdshader")
const FISH_SHADER: Shader = preload("res://src/levels/fish.gdshader")
const RING_SHADER: Shader = preload("res://src/levels/tide_ring.gdshader")
const RISING_SHADER: Shader = preload("res://src/levels/rising.gdshader")

const FISH: int = 11
const FISH_SCALE: float = 1.15
const FOUNTAINS: Array[Vector3] = [Vector3(13.6, 0.7, -13.6), Vector3(-13.6, 0.7, -13.6)]
const DROPS: int = 34
const PETALS: int = 56
## The lines of light that go up from the floor in the tide, and how far from the middle.
const LINES: int = 110
const LINES_FAR: Vector2 = Vector2(5.0, 19.5)
## The ring that says that it comes: from where to where, over the floor.
const RING_FAR: Vector2 = Vector2(20.5, 4.6)
const RING_Y: float = 0.04
const RING_SIDES: int = 72
## The trees that lose theirs: where, over which floor.
const TREES: Array[Vector3] = [Vector3(9.0, 7.2, 10.8), Vector3(-9.0, 7.2, 10.8), Vector3(10.3, 8.2, -13.1), Vector3(-10.3, 8.2, -13.1),
	Vector3(21.0, 6.4, 0.0), Vector3(-21.0, 6.4, 0.0)]
## The walk of the robots: how far from the middle, its height, and its corners, from the west to the east by the south.
const WALK_FAR: float = 21.75
const WALK_Y: float = 6.62
const ROBOTS: int = 5
const ROBOT_SCALE: float = 1.05
const PACE: float = 1.9
const STOP_SECONDS: float = 2.2
## In the tide they lose the floor too.
const ROBOT_RISE: float = 1.1
const ROCKS: int = 12


class Robot:
	## Metres along the walk, and which way it goes.
	var along: float = 0.0
	var way: float = 1.0
	var pace: float = PACE
	var yaw: float = 0.0
	var stop: float = 0.0
	var has_box: bool = true


## There is a fight.
var is_alarmed: bool = false

var _strength: float = 0.0
var _warning: float = 0.0
## Of what goes up, faster in the tide.
var _clock: float = 0.0
var _time: float = 0.0
var _fear: float = 0.0
var _high: float = 0.0
var _robots: Array[Robot] = []
var _corners: PackedVector2Array = []
var _length: float = 0.0
var _fish: MultiMesh
var _bodies: MultiMesh
var _rocks: MultiMesh
var _rising: ShaderMaterial = ShaderMaterial.new()
var _ring: MeshInstance3D = MeshInstance3D.new()
var _ring_material: ShaderMaterial = ShaderMaterial.new()
var _robot_material: ShaderMaterial = ShaderMaterial.new()
var _extras: Array[MultiMeshInstance3D] = []


func _ready() -> void:
	name = "Creatures"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 4
	_add_rising(random)
	_add_ring()
	var made: Node = SCENE.instantiate()
	var fish_material: ShaderMaterial = ShaderMaterial.new()
	fish_material.shader = FISH_SHADER
	_fish = _add("Fish", (made.get_node(^"fish") as MeshInstance3D).mesh, FISH, fish_material, AABB(Vector3(-11, 4, -11), Vector3(22, 10, 22)))
	_robot_material.shader = ROBOT_SHADER
	_rocks = _add("Rocks", (made.get_node(^"rock") as MeshInstance3D).mesh, ROCKS, _robot_material, AABB(Vector3(-90, -20, -90), Vector3(180, 110, 180)))
	made.free()
	made = ROBOT_SCENE.instantiate()
	_bodies = _add("Gardeners", (made.get_node(^"robot") as MeshInstance3D).mesh, ROBOTS, _robot_material,
			AABB(Vector3(-23, WALK_Y - 1.0, -10), Vector3(46, 6, 33)))
	made.free()
	for i: int in 6:
		_corners.append(_corner(i))
	for i: int in _corners.size() - 1:
		_length += _corners[i].distance_to(_corners[i + 1])
	for i: int in ROBOTS:
		var one: Robot = Robot.new()
		one.along = _length * (i + 0.5) / ROBOTS
		one.way = 1.0 if i % 2 == 0 else -1.0
		one.pace = PACE * random.randf_range(0.8, 1.2)
		_robots.append(one)
	for i: int in ROCKS:
		_put_rock(i, random)
	_process(0.0)


static func _corner(index: int) -> Vector2:
	# In x and z, from the north-western corner of the western wall on, by the south.
	var angle: float = deg_to_rad(-112.5 + 45.0 * index)
	return Vector2(sin(angle), cos(angle)) * WALK_FAR / cos(PI / 8.0)


## Where a rock is: its place never changes, behind the glass of the north.
func _put_rock(index: int, random: RandomNumberGenerator) -> void:
	var angle: float = deg_to_rad(random.randf_range(-85.0, 85.0))
	var far: float = random.randf_range(38.0, 80.0)
	var turned: Basis = Basis.from_euler(Vector3(random.randf() * TAU, random.randf() * TAU, 0.0)).scaled(Vector3.ONE * random.randf_range(0.8, 3.2))
	_rocks.set_instance_transform(index, Transform3D(turned, Vector3(sin(angle) * far, random.randf_range(4.0, 46.0), -cos(angle) * far)))
	_rocks.set_instance_custom_data(index, Color(1.0, 0.0, 0.0))


## How the tide goes: see Level.swell().
func swell(warning: float, strength: float) -> void:
	_warning = warning
	_strength = strength
	var ring: float = maxf(minf(warning * 5.0, 1.0), strength * 0.8)
	_ring.visible = ring > 0.01
	if _ring.visible:
		_ring_material.set_shader_parameter(&"radius", lerpf(RING_FAR.x, RING_FAR.y, warning) if warning > 0.0 else RING_FAR.y)
		_ring_material.set_shader_parameter(&"strength", ring)
	_rising.set_shader_parameter(&"tide", strength)


func set_quality(quality: SettingsData.Quality) -> void:
	for one: MultiMeshInstance3D in _extras:
		one.visible = quality != SettingsData.Quality.LOW


func _process(delta: float) -> void:
	if Settings.data.comfort:
		delta *= HangarCrew.CALM_PACE
	_time += delta
	_high = move_toward(_high, _strength, delta * 0.9)
	_clock += delta * (1.0 + 2.5 * _high)
	_fear = move_toward(_fear, 1.0 if is_alarmed else 0.0, delta * 1.5)
	_rising.set_shader_parameter(&"clock", _clock)
	if _extras.is_empty() or not _extras[0].visible:
		return
	_robot_material.set_shader_parameter(&"alarm", _fear)
	_robot_material.set_shader_parameter(&"beat", 0.5 + 0.5 * sin(_time * 5.0))
	for i: int in FISH:
		_swim(i)
	for i: int in ROBOTS:
		_work(_robots[i], delta)
		_pose(i)


## Around the Heart, each one at its own height; in the tide the whole school goes up, and closer.
func _swim(index: int) -> void:
	var own: float = fposmod(index * 0.618034, 1.0)
	var way: float = 1.0 if index % 3 != 0 else -1.0
	var there: Vector3 = _fish_at(own, way, _time)
	var next: Vector3 = _fish_at(own, way, _time + 0.12)
	var ahead: Vector3 = next - there
	_fish.set_instance_transform(index, Transform3D(Basis.looking_at(ahead, Vector3.UP, true).scaled(Vector3.ONE * FISH_SCALE * lerpf(0.75, 1.25, own)), there))
	_fish.set_instance_custom_data(index, Color(own, 0.6 + 0.4 * _warning, 0.0))


func _fish_at(own: float, way: float, time: float) -> Vector3:
	var turn: float = way * time * lerpf(0.22, 0.34, own) + own * TAU * 3.0
	var far: float = lerpf(4.6, 8.6, fposmod(own * 3.7, 1.0)) + sin(time * 0.41 + own * 9.0) * 0.8
	far = lerpf(far, 4.4, _high * 0.6)
	var high: float = lerpf(6.6, 10.4, own) + sin(time * 0.53 + own * 21.0) * 0.6 + _high * 1.6
	return Vector3(sin(turn) * far, high, cos(turn) * far)


## From one end of the walk to the other, and there they leave their box or take another one. In a fight they stay where they are.
func _work(one: Robot, delta: float) -> void:
	if _fear > 0.1 or _high > 0.05:
		one.yaw += delta * _high * 1.6 * one.way
		return
	if one.stop > 0.0:
		one.stop -= delta
		if one.stop <= 0.0:
			one.has_box = not one.has_box
		return
	one.along += one.way * one.pace * delta
	if one.along < 1.0 or one.along > _length - 1.0:
		one.along = clampf(one.along, 1.0, _length - 1.0)
		one.way = -one.way
		one.stop = STOP_SECONDS
	var ahead: Vector2 = _heading(one.along) * one.way
	one.yaw = rotate_toward(one.yaw, atan2(ahead.x, ahead.y), delta * 5.0)


func _pose(index: int) -> void:
	var one: Robot = _robots[index]
	var at: Vector2 = _on_the_walk(one.along)
	var low: float = 1.0 - 0.28 * _fear * (1.0 - _high)
	var up: float = _high * ROBOT_RISE * (0.7 + 0.3 * sin(_time * 1.7 + index * 2.0))
	var turned: Basis = Basis(Vector3.UP, one.yaw) * Basis(Vector3.RIGHT, 0.35 * _high * sin(_time * 1.3 + index))
	_bodies.set_instance_transform(index, Transform3D(turned.scaled(Vector3(1.0, low, 1.0) * ROBOT_SCALE), Vector3(at.x, WALK_Y + up, at.y)))
	_bodies.set_instance_custom_data(index, Color(1.0 if one.has_box else 0.0, 0.0, 0.0))


func _on_the_walk(along: float) -> Vector2:
	for i: int in _corners.size() - 1:
		var long: float = _corners[i].distance_to(_corners[i + 1])
		if along <= long or i == _corners.size() - 2:
			return _corners[i].lerp(_corners[i + 1], clampf(along / long, 0.0, 1.0))
		along -= long
	return _corners[0]


func _heading(along: float) -> Vector2:
	return _on_the_walk(minf(along, _length - 0.6)).direction_to(_on_the_walk(minf(along, _length - 0.6) + 0.5))


## The water of the fountains, the petals and the lines of the tide, in one draw. Where each one starts is its place; the rest is in its shader.
func _add_rising(random: RandomNumberGenerator) -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	_rising.shader = RISING_SHADER
	var items: MultiMesh = _add("Rising", quad, FOUNTAINS.size() * DROPS + PETALS + LINES, _rising, AABB(Vector3(-23, 0, -23), Vector3(46, 17, 46)), false)
	for i: int in items.instance_count:
		var is_water: bool = i < FOUNTAINS.size() * DROPS
		var is_line: bool = i >= FOUNTAINS.size() * DROPS + PETALS
		@warning_ignore("integer_division")
		var from: Vector3 = FOUNTAINS[i / DROPS] if is_water else TREES[i % TREES.size()]
		if is_line:
			var there: Vector2 = Vector2.from_angle(random.randf() * TAU) * sqrt(random.randf_range(pow(LINES_FAR.x, 2.0), pow(LINES_FAR.y, 2.0)))
			from = Vector3(there.x, 0.0, there.y)
		elif is_water:
			var side: Vector2 = Vector2.from_angle(random.randf() * TAU) * sqrt(random.randf()) * 0.22
			from += Vector3(side.x, 0.0, side.y)
		else:
			from += Vector3(random.randf_range(-1.6, 1.6), random.randf_range(-0.8, 0.8), random.randf_range(-1.6, 1.6))
		items.set_instance_transform(i, Transform3D(Basis.IDENTITY, from))
		items.set_instance_custom_data(i, Color(random.randf(), random.randf(), 1.0 if is_water else 0.5 if is_line else 0.0, random.randf()))


func _add_ring() -> void:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in RING_SIDES:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)] as Array[Vector2]:
			tool.set_uv(Vector2((i + corner.x) / RING_SIDES, corner.y))
			tool.add_vertex(Vector3.ZERO)
	_ring_material.shader = RING_SHADER
	_ring.name = "TideRing"
	_ring.mesh = tool.commit()
	_ring.material_override = _ring_material
	_ring.position.y = RING_Y
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.custom_aabb = AABB(Vector3(-22.5, -0.1, -22.5), Vector3(45, 0.2, 45))
	_ring.hide()
	add_child(_ring)


func _add(title: String, mesh: Mesh, count: int, material: Material, room: AABB, is_extra: bool = true) -> MultiMesh:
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
	add_child(node)
	if is_extra:
		_extras.append(node)
	return items
