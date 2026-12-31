class_name GravityView
extends Node3D
## What is seen of everything that gravity holds: the columns of light and their floors. However many there are, they are
## two draws. Each owner has a Beam, tells it how it is and takes it away.

const SHADER: Shader = preload("res://src/game/gravity_zone.gdshader")
## What each one looks like: GravityField.Kind, and HANGS for what holds cargo in the air, whose floor is amber.
const HANGS: int = 3
const SIDES: int = 28
const MOST: int = 24
## The edge of a floor is a bit larger than its column.
const FLOOR_ROOM: float = 1.15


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
	## The last that was drawn, and where in the list.
	var shown_at: Vector3 = Vector3.INF
	var shown_state: Color = Color.BLACK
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
	var column: CylinderMesh = CylinderMesh.new()
	column.top_radius = 1.0
	column.bottom_radius = 1.0
	column.height = 1.0
	column.radial_segments = SIDES
	column.rings = 0
	column.cap_top = false
	column.cap_bottom = false
	var quad: QuadMesh = QuadMesh.new()
	quad.orientation = PlaneMesh.FACE_Y
	quad.size = Vector2.ONE * 2.0
	var for_floor: Shader = Shader.new()
	for_floor.code = SHADER.code.replace("//VARIANT", "#define PAD").replace("cull_front", "cull_back")
	_columns = _add(column, SHADER)
	_floors = _add(quad, for_floor)


## What is not of the physics goes at the pace of what is seen.
func _process(delta: float) -> void:
	_time += delta
	var shown: int = 0
	for beam: Beam in _beams:
		if shown >= MOST:
			break
		var state: Color = Color(beam.look, beam.strength, beam.warning, 1.0 if beam.is_on else 0.0)
		var index: int = shown
		shown += 1
		if beam.shown_index == index and beam.shown_at == beam.at and beam.shown_state == state:
			continue
		beam.shown_index = index
		beam.shown_at = beam.at
		beam.shown_state = state
		# One that does not work has no column.
		var high: float = beam.height if beam.strength > 0.0 or beam.warning > 0.0 else 0.0
		_columns.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3(beam.radius, maxf(high, 0.001), beam.radius)), beam.at + Vector3.UP * high / 2.0))
		var wide: float = beam.floor_radius * FLOOR_ROOM
		_floors.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3(wide, 1.0, wide)), beam.at + Vector3.UP * StrikeZone.HEIGHT))
		_columns.set_instance_custom_data(index, state)
		_floors.set_instance_custom_data(index, state)
	_columns.visible_instance_count = shown
	_floors.visible_instance_count = shown
	visible = shown > 0
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(&"time", _time)


func _add(mesh: PrimitiveMesh, shader: Shader) -> MultiMesh:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	_materials.append(material)
	mesh.material = material
	var items: MultiMesh = MultiMesh.new()
	items.transform_format = MultiMesh.TRANSFORM_3D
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
