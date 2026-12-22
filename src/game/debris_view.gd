class_name DebrisView
extends Node3D
## Draws every piece of debris: one draw call for each model, however many there are of
## it, and a few more for all their shadows. The pieces themselves show nothing.

const SHADER: Shader = preload("res://src/game/debris.gdshader")
## Enemies that the orbit does not hide at once. The same as in the shader.
const MAX_TARGETS: int = 6
## Around the middle of an enemy, in metres.
const TARGET_RADIUS: float = 1.3
## The shadow of a plain box or cylinder, a bit smaller so that the pieces do not darken
## themselves, is as good at that size, and costs almost nothing.
const SHADOW_SCALE: float = 0.86
const CONTACT_MARGIN: float = 1.35
## The dark spot on the floor is gone when the piece is this high.
const CONTACT_REACH: float = 1.6
## In changes per second.
const GLOW_RATE: float = 6.0
## Ticks that the glow lasts since the vortex pulled for the last time.
const PULL_MEMORY: int = 4
const PULLED_GLOW: float = 0.45
const FLYING_GLOW: float = 0.8

static var _materials: Dictionary[Material, ShaderMaterial] = {}

var _models: Array[MultiMesh] = []
var _boxes: MultiMesh
var _cylinders: MultiMesh
var _contacts: MultiMesh


func _ready() -> void:
	# After everything has moved. It follows the pieces between ticks by itself.
	process_priority = 200
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	for index: int in Debris.VARIANTS.size():
		var mesh: Mesh = Debris.variant_mesh(index)
		_models.append(_add_group(mesh, _material_like(mesh.surface_get_material(0)), true))
	var box: BoxMesh = BoxMesh.new()
	_boxes = _add_shadows(box)
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = 0.5
	cylinder.bottom_radius = 0.5
	cylinder.height = 1.0
	cylinder.radial_segments = 10
	cylinder.rings = 0
	_cylinders = _add_shadows(cylinder)
	var spot: MeshInstance3D = Look.contact_shadow(Vector2.ONE)
	_contacts = _add_group(spot.mesh, null, false)
	spot.free()


func _process(delta: float) -> void:
	var counts: PackedInt32Array = []
	counts.resize(_models.size())
	var boxes: int = 0
	var cylinders: int = 0
	var contacts: int = 0
	var tick: int = Engine.get_physics_frames()
	for group: MultiMesh in _models + ([_boxes, _cylinders, _contacts] as Array[MultiMesh]):
		_make_room(group, Debris.active.size())
	for piece: Debris in Debris.active:
		var at: Transform3D = piece.get_global_transform_interpolated()
		at.basis = at.basis.scaled_local(Vector3.ONE * piece.visual_scale)
		piece.glow = move_toward(piece.glow, _wanted_glow(piece, tick), GLOW_RATE * delta)
		var index: int = counts[piece.variant]
		_models[piece.variant].set_instance_transform(index, at * piece.placement())
		_models[piece.variant].set_instance_custom_data(index,
				Color(1.0 if piece.state == Debris.State.ORBITING else 0.0, piece.glow, 0.0, 0.0))
		counts[piece.variant] += 1
		var shadow: Transform3D = at.scaled_local(piece.size * SHADOW_SCALE)
		if Debris.VARIANTS[piece.variant]["round"]:
			_cylinders.set_instance_transform(cylinders, shadow)
			cylinders += 1
		else:
			_boxes.set_instance_transform(boxes, shadow)
			boxes += 1
		if at.origin.y < CONTACT_REACH:
			_contacts.set_instance_transform(contacts, _contact_of(at, piece.size))
			contacts += 1
	for variant: int in _models.size():
		_models[variant].visible_instance_count = counts[variant]
	_boxes.visible_instance_count = boxes
	_cylinders.visible_instance_count = cylinders
	_contacts.visible_instance_count = contacts


## center: of the vortex whose character must stay in view. targets: the enemies, as well.
static func keep_clear(center: Vector3, targets: Array[Node3D]) -> void:
	var spots: PackedVector4Array = []
	for target: Node3D in targets.slice(0, MAX_TARGETS):
		var at: Vector3 = target.global_position
		spots.append(Vector4(at.x, at.y, at.z, TARGET_RADIUS))
	var count: int = spots.size()
	spots.resize(MAX_TARGETS)
	for material: ShaderMaterial in _materials.values():
		material.set_shader_parameter(&"focus", center)
		material.set_shader_parameter(&"targets", spots)
		material.set_shader_parameter(&"target_count", count)


func _wanted_glow(piece: Debris, tick: int) -> float:
	match piece.state:
		Debris.State.ORBITING:
			return 1.0
		Debris.State.LAUNCHED:
			return FLYING_GLOW
	return PULLED_GLOW if tick - piece.pulled_tick < PULL_MEMORY else 0.0


## A spot as long and as wide as the piece from above, that shrinks as it rises.
func _contact_of(at: Transform3D, size: Vector3) -> Transform3D:
	var along: Vector3 = Vector3.ZERO
	for axis: int in 3:
		var side: Vector3 = at.basis[axis] * size[axis]
		side.y = 0.0
		if side.length_squared() > along.length_squared():
			along = side
	var length: float = along.length()
	var way: Vector3 = along / length if length > 0.01 else Vector3.BACK
	var across: Vector3 = Vector3(way.z, 0.0, -way.x)
	var width: float = 0.0
	for axis: int in 3:
		width = maxf(width, absf((at.basis[axis] * size[axis]).dot(across)))
	var nearness: float = clampf(1.0 - (at.origin.y - 0.3) / CONTACT_REACH, 0.0, 1.0) * CONTACT_MARGIN
	return Transform3D(Basis(across * width * nearness, Vector3.UP, way * length * nearness),
			Vector3(at.origin.x, Look.CONTACT_HEIGHT, at.origin.z))


func _add_shadows(mesh: PrimitiveMesh) -> MultiMesh:
	var group: MultiMesh = _add_group(mesh, null, false)
	(get_child(-1) as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return group


func _add_group(mesh: Mesh, material: Material, has_data: bool) -> MultiMesh:
	var group: MultiMesh = MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_custom_data = has_data
	group.mesh = mesh
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.multimesh = group
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# They can be anywhere, and finding out where costs more than drawing them.
	instance.custom_aabb = AABB(Vector3.ONE * -200.0, Vector3.ONE * 400.0)
	add_child(instance)
	return group


## Growing it erases what it had, so it is done before writing.
func _make_room(group: MultiMesh, count: int) -> void:
	if group.instance_count < count:
		group.instance_count = nearest_po2(count)


## The textures of a material of the models, with the shader of the debris.
static func _material_like(source: Material) -> ShaderMaterial:
	if _materials.has(source):
		return _materials[source]
	var plain: StandardMaterial3D = source as StandardMaterial3D
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"albedo_map", plain.albedo_texture)
	material.set_shader_parameter(&"normal_map", plain.normal_texture)
	material.set_shader_parameter(&"orm_map", plain.ao_texture)
	material.set_shader_parameter(&"metallic", plain.metallic)
	_materials[source] = material
	return material
