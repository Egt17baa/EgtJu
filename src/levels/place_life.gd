class_name PlaceLife
extends Node3D
## What moves by itself in a place, and the air in it: its displays, the warm air of its gratings, its dust and the beams
## of its lamps. Nothing of it is touched nor says anything of the game. It is only for the high quality: the others do
## not pay for any of it. Look keeps it, and tells it how much light there is.

const SCREEN_SHADER: Shader = preload("res://src/levels/screen.gdshader")
const VAPOR_SHADER: Shader = preload("res://src/levels/vapor.gdshader")
const DUST_SHADER: Shader = preload("res://src/levels/dust.gdshader")
const NOISE: Texture2D = preload("res://assets/godot_tps_demo/textures/core_inner_noise.png")
## How far a display comes out of its wall, in metres.
const SCREEN_DEPTH: float = 0.5
## Puffs of each grating.
const PUFFS: int = 4
## Half the side of a grating: they do not come out all at the same point.
const GRATING: float = 0.8
const SPECK: float = 0.05
## The height that the dust goes up, in its shader.
const DUST_HEIGHT: float = 14.0

## Each display as large as it is, with the middle of its box.
var displays: Array[Transform3D] = []
var _screens: Array[ShaderMaterial] = []
var _vapors: Array[ShaderMaterial] = []


func _init() -> void:
	name = "Life"


## Each one: the middle of its face, which looks to its +Z, and its size.
func add_screens(places: Array[Transform3D], size: Vector2) -> void:
	var box: BoxMesh = BoxMesh.new()
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SCREEN_SHADER
	box.material = material
	var items: MultiMesh = _items(box, places.size(), true)
	for i: int in places.size():
		var at: Transform3D = places[i].translated_local(Vector3.FORWARD * SCREEN_DEPTH / 2.0)
		displays.append(at.scaled_local(Vector3(size.x, size.y, SCREEN_DEPTH)))
		items.set_instance_transform(i, displays[-1])
		items.set_instance_custom_data(i, Color(fmod(0.13 + 0.37 * i, 1.0), 0.0, 0.0))
	_add("Screens", items)
	_screens.append(material)


## The gratings that let warm air out, how high it gets, how wide it is there, and its color with a fire near and without it.
func add_vapor(places: PackedVector3Array, high: float, wide: float, color: Color, cold: Color) -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = VAPOR_SHADER
	material.set_shader_parameter(&"noise", NOISE)
	material.set_shader_parameter(&"color", color)
	material.set_shader_parameter(&"cold", cold)
	quad.material = material
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 11
	var items: MultiMesh = _items(quad, places.size() * PUFFS)
	var box: AABB = AABB(places[0], Vector3.ZERO)
	for i: int in items.instance_count:
		@warning_ignore("integer_division")
		var at: Vector3 = places[i / PUFFS] + Vector3(random.randf_range(-GRATING, GRATING), 0.0, random.randf_range(-GRATING, GRATING))
		items.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(wide, high * random.randf_range(0.7, 1.0), wide)), at))
		box = box.expand(at)
	_add("Vapor", items).custom_aabb = box.grow(wide + high)
	_vapors.append(material)


## Specks in the air of that box, that shine when the light reaches them.
func add_dust(room: AABB, count: int, color: Color) -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * SPECK
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = DUST_SHADER
	material.set_shader_parameter(&"color", color)
	quad.material = material
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 5
	var items: MultiMesh = _items(quad, count)
	for i: int in count:
		var part: Vector3 = Vector3(random.randf(), random.randf(), random.randf())
		items.set_instance_transform(i, Transform3D(Basis.IDENTITY, room.position * Vector3(1.0, 0.0, 1.0)
				+ part * Vector3(room.size.x, DUST_HEIGHT, room.size.z)))
	_add("Dust", items).custom_aabb = room


func dim(lamps: float) -> void:
	for screen: ShaderMaterial in _screens:
		screen.set_shader_parameter(&"lamps", lamps)


func set_power(amount: float) -> void:
	for screen: ShaderMaterial in _screens:
		screen.set_shader_parameter(&"powered", amount)


func lose_fire(part: float) -> void:
	for vapor: ShaderMaterial in _vapors:
		vapor.set_shader_parameter(&"fire_lost", part)


## The color of the warm air, with a fire near and without it.
func set_vapor(color: Color, cold: Color) -> void:
	for vapor: ShaderMaterial in _vapors:
		vapor.set_shader_parameter(&"color", color)
		vapor.set_shader_parameter(&"cold", cold)


static func _items(mesh: Mesh, count: int, has_custom: bool = false) -> MultiMesh:
	var items: MultiMesh = MultiMesh.new()
	items.transform_format = MultiMesh.TRANSFORM_3D
	items.use_custom_data = has_custom
	items.mesh = mesh
	items.instance_count = count
	return items


func _add(title: String, items: MultiMesh) -> MultiMeshInstance3D:
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = items
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.layers = Look.LAYER_ROOM
	add_child(node, true)
	return node
