class_name GravityView
extends Node3D
## What is seen of everything that gravity holds: the columns of light and their floors. However many there are, they are
## two draws. Each owner has a Beam, tells it how it is and takes it away.

const SHADER: Shader = preload("res://src/game/gravity_zone.gdshader")
## What each one looks like: GravityField.Kind, and HANGS for what holds cargo in the air, whose floor is amber.
const HANGS: int = 3
const MOST: int = 24
const RAYS: int = 26
## The rings of a floor: its edge, what is left until it changes, and the ones that move.
const RINGS: int = 4
const RING_SIDES: int = 44
## One that is on the way of the camera, or that has it inside, is left in a few rays: what is this near its middle line, and
## not farther than this.
const INSIDE: float = 1.2
const WAY_NEAR: float = 10.0
const WAY_FAR: float = 28.0
const FADE_RATE: float = 4.0
## Of the others that are in line with it, how much each one takes from it: all of them together are seen as one.
const TAKEN: float = 0.8


class Beam:
	var look: int = 0
	var at: Vector3 = Vector3.ZERO
	var radius: float = 1.0
	var floor_radius: float = 1.0
	var height: float = 1.0
	## From 0 to 1; warning: how near its next change is.
	var strength: float = 1.0
	var warning: float = 0.0
	var is_on: bool = true
	## How much it is in the way, and what is left of it because of the others: from 0 to 1.
	var in_way: float = 0.0
	var share: float = 1.0
	## The last that was drawn, and where in the list.
	var shown_at: Vector3 = Vector3.INF
	var shown_state: Color = Color.BLACK
	var shown_place: Color = Color.BLACK
	var shown_index: int = -1


static var _beams: Array[Beam] = []

var _columns: MultiMesh
var _floors: MultiMesh
var _materials: Array[ShaderMaterial] = []
var _time: float = 0.0


static func add(look: int, at: Vector3, radius: float, height: float, floor_radius: float = radius) -> Beam:
	var beam: Beam = Beam.new()
	beam.look = look
	beam.at = at
	beam.radius = radius
	beam.height = height
	beam.floor_radius = floor_radius
	_beams.append(beam)
	return beam


static func remove(beam: Beam) -> void:
	_beams.erase(beam)


static func count() -> int:
	return _beams.size()


func _ready() -> void:
	name = "GravityView"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var for_floor: Shader = Shader.new()
	for_floor.code = SHADER.code.replace("//VARIANT", "#define PAD")
	_columns = _add(_ribbons(), SHADER)
	_floors = _add(_rings(), for_floor)


## Each ray and each edge is a ribbon that the shader puts in its place: see it for what each number says.
static func _ribbons() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in RAYS + 2:
		var about: Vector2 = Vector2(float(i) / RAYS, 0.0) if i < RAYS else Vector2(i - RAYS, 1.0)
		for corner: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)] as Array[Vector2]:
			tool.set_uv(about)
			tool.add_vertex(Vector3(corner.x, corner.y, 0.0))
	return tool.commit()


static func _rings() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in RINGS:
		for i: int in RING_SIDES:
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)] as Array[Vector2]:
				tool.set_uv(Vector2(corner.y, ring))
				tool.add_vertex(Vector3((i + corner.x) / RING_SIDES, 0.0, 0.0))
	return tool.commit()


## What is not of the physics goes at the pace of what is seen.
func _process(delta: float) -> void:
	_time += delta
	_look(delta)
	var shown: int = 0
	for beam: Beam in _beams:
		if shown >= MOST:
			break
		var state: Color = Color(beam.look, beam.strength, beam.warning, 1.0 if beam.is_on else 0.0)
		var index: int = shown
		shown += 1
		var place: Color = Color(snappedf(beam.in_way, 0.02), snappedf(beam.share, 0.02), 0.0, 1.0)
		if beam.shown_index != index or beam.shown_place != place:
			beam.shown_place = place
			_columns.set_instance_color(index, place)
		if beam.shown_index == index and beam.shown_at == beam.at and beam.shown_state == state:
			continue
		beam.shown_index = index
		beam.shown_at = beam.at
		beam.shown_state = state
		# One that does not work has no column.
		var high: float = beam.height if beam.strength > 0.0 or beam.warning > 0.0 else 0.0
		_columns.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3(beam.radius, maxf(high, 0.001), beam.radius)), beam.at))
		var wide: float = beam.floor_radius
		_floors.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3(wide, 1.0, wide)), beam.at + Vector3.UP * StrikeZone.HEIGHT))
		_columns.set_instance_custom_data(index, state)
		_floors.set_instance_custom_data(index, state)
	_columns.visible_instance_count = shown
	_floors.visible_instance_count = shown
	visible = shown > 0
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(&"time", _time)


## Which ones are in the way of what is looked at, and how many are one behind the other.
func _look(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye: Vector2 = _flat(camera.global_position)
	var ahead: Vector2 = _flat(-camera.global_basis.z).normalized()
	for beam: Beam in _beams:
		var to: Vector2 = _flat(beam.at) - eye
		var far: float = to.length()
		var along: float = to.dot(ahead)
		var inside: float = 1.0 - smoothstep(beam.radius, beam.radius + INSIDE, far)
		var across: float = 1.0 - smoothstep(beam.radius * 0.7, beam.radius * 1.2, absf(to.cross(ahead)))
		var on_way: float = across * (1.0 - smoothstep(WAY_NEAR, WAY_FAR, along)) if along > 0.0 else 0.0
		beam.in_way = move_toward(beam.in_way, maxf(inside, on_way), FADE_RATE * delta)
		var others: float = 0.0
		for other: Beam in _beams:
			if other != beam:
				others += _covered(to, beam.radius, _flat(other.at) - eye, other.radius) * other.strength
		beam.share = move_toward(beam.share, 1.0 / (1.0 + TAKEN * others), FADE_RATE * delta)


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


## How much of a column has another one before it or behind it, for the eye: from 0 to 1.
static func _covered(to: Vector2, radius: float, other: Vector2, other_radius: float) -> float:
	var half: float = asin(minf(radius / maxf(to.length(), 0.01), 1.0))
	var other_half: float = asin(minf(other_radius / maxf(other.length(), 0.01), 1.0))
	var apart: float = absf(to.angle_to(other))
	return clampf((half + other_half - apart) / (2.0 * minf(half, other_half)), 0.0, 1.0)


func _add(mesh: ArrayMesh, shader: Shader) -> MultiMesh:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	_materials.append(material)
	mesh.surface_set_material(0, material)
	var items: MultiMesh = MultiMesh.new()
	items.transform_format = MultiMesh.TRANSFORM_3D
	items.use_colors = true
	items.use_custom_data = true
	items.mesh = mesh
	items.instance_count = MOST
	items.visible_instance_count = 0
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = items
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-80.0, -5.0, -80.0), Vector3(160.0, 30.0, 160.0))
	add_child(node)
	return items
