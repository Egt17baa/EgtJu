class_name LightThread
extends MeshInstance3D
## A thread of light between two points, which hangs a little when it is loose.

const PARTS: int = 12
const WIDTH: float = 0.05
const COLOR: Color = Color(0.45, 0.85, 1.0)

static var _shared: StandardMaterial3D

var _strip: ImmediateMesh = ImmediateMesh.new()


func _init() -> void:
	mesh = _strip
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _shared == null:
		_shared = StandardMaterial3D.new()
		_shared.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_shared.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared.cull_mode = BaseMaterial3D.CULL_DISABLED
		_shared.vertex_color_use_as_albedo = true
	material_override = _shared
	hide()


## tight: from 0, hanging, to 1, as straight as it gets.
func stretch(from: Vector3, to: Vector3, tight: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	show()
	var sag: float = 0.7 * (1.0 - tight)
	_strip.clear_surfaces()
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in PARTS + 1:
		var part: float = float(i) / PARTS
		var at: Vector3 = _along(from, to, part, sag)
		var way: Vector3 = _along(from, to, part + 0.02, sag) - at
		var side: Vector3 = way.cross(at - camera.global_position).normalized() * WIDTH * (0.6 + 0.4 * tight)
		_strip.surface_set_color(Color(COLOR, 0.55 + 0.45 * tight))
		_strip.surface_add_vertex(at + side)
		_strip.surface_add_vertex(at - side)
	_strip.surface_end()


static func _along(from: Vector3, to: Vector3, part: float, sag: float) -> Vector3:
	return from.lerp(to, part) + Vector3.DOWN * sag * 4.0 * part * (1.0 - part)
