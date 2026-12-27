class_name ThingPointer
extends MeshInstance3D
## A ring of light around the thing that a shot of the story talks about, while it lasts. The camera
## does not move, so the eye goes to the ring.

const RADIUS: float = 0.42
const WIDTH: float = 0.035
const COLOR: Color = Color(0.45, 0.9, 1.0)
const RISE_SECONDS: float = 0.45
## How much it breathes, and how long a breath is.
const BREATH: float = 0.05
const BREATH_SECONDS: float = 2.4

var session: GameSession
var cutscene: Cutscene

var _time: float = 0.0


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = make_ring()
	hide()
	cutscene.shot_started.connect(_on_shot_started)


## Also to be drawn once before it is needed.
static func make_ring() -> TorusMesh:
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = RADIUS - WIDTH
	ring.outer_radius = RADIUS
	ring.rings = 48
	ring.ring_segments = 8
	var light: StandardMaterial3D = StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = COLOR
	light.emission_enabled = true
	light.emission = COLOR
	light.emission_energy_multiplier = 1.6
	light.no_depth_test = true
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.render_priority = 10
	ring.material = light
	return ring


func _process(delta: float) -> void:
	if not visible:
		return
	_time += RealTime.of(delta)
	if not cutscene.is_active():
		hide()
		return
	var breath: float = 0.0 if Settings.data.reduce_flashes else BREATH * sin(_time * TAU / BREATH_SECONDS)
	var size: float = lerpf(1.7, 1.0, ease(minf(_time / RISE_SECONDS, 1.0), 0.3)) + breath
	var to_camera: Vector3 = global_position.direction_to(cutscene.camera.global_position)
	# A torus lies on the floor.
	var side: Vector3 = Vector3.UP.cross(to_camera).normalized()
	global_basis = Basis(side, to_camera, side.cross(to_camera)).scaled(Vector3.ONE * size)
	transparency = 1.0 - minf(_time / RISE_SECONDS, 1.0)


func _on_shot_started(index: int) -> void:
	hide()
	var thing: StringName = cutscene.thing_of(index)
	if thing.is_empty():
		return
	var level: Level = session.arena as Level
	var at: Vector3 = level.point(thing) if level != null else Vector3.INF
	if not at.is_finite():
		push_warning("Nobody knows where %s is" % thing)
		return
	global_position = at
	_time = 0.0
	show()
