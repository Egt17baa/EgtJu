class_name Vessels
extends Node3D
## Something that flies slowly outside a window: the ship or the escape capsule. It looks
## at its -Z and starts again from the same place each time it is shown.

const MODELS: PackedScene = preload("res://assets/godot_tps_demo/vessels.glb")
const GLOW: Shader = preload("res://src/levels/halo.gdshader")
const ENGINE_COLOR: Color = Color(0.35, 0.75, 1.0)

## Metres per second.
var speed: float = 0.0

var _from: Transform3D


static func create_ship(at: Transform3D, metres_per_second: float) -> Vessels:
	return _create(&"ship", at, metres_per_second, Vector3(0.0, 0.0, 8.6), 5.0)


static func create_capsule(at: Transform3D, metres_per_second: float) -> Vessels:
	return _create(&"capsule", at, metres_per_second, Vector3(0.0, 0.0, 3.2), 3.6)


static func _create(model: StringName, at: Transform3D, metres_per_second: float, engine: Vector3,
		glow_size: float) -> Vessels:
	var vessel: Vessels = Vessels.new()
	vessel.name = String(model).capitalize()
	vessel.transform = at
	vessel.speed = metres_per_second
	var library: Node = MODELS.instantiate()
	vessel.add_child(library.get_node(String(model)).duplicate())
	library.free()
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = GLOW
	material.set_shader_parameter(&"color", ENGINE_COLOR)
	material.set_shader_parameter(&"strength", 1.6)
	material.set_shader_parameter(&"core_radius", 0.5)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * glow_size
	quad.material = material
	var glow: MeshInstance3D = MeshInstance3D.new()
	glow.mesh = quad
	glow.position = engine
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vessel.add_child(glow)
	return vessel


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_from = transform
	visibility_changed.connect(func() -> void: transform = _from)


func _process(delta: float) -> void:
	if visible:
		translate_object_local(Vector3.FORWARD * speed * delta)
