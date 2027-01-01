class_name NexoModel
extends CompanionBody
## The body of Nexo: a white pebble with a single eye of light, two fins and a tail that ends in a lamp. Its mood is in the
## shape of its eye, in how it holds its fins and its tail, that are seen from behind too, and in how it moves.
## What hardly changes is its color: violet, pink, green and red are of those who shoot. See tools/blender/things/nexo.py.

## What a mood sets, that goes from one to the next little by little. Of its eye: its size, how much of it the lid leaves, how
## open it is, how much it smiles and how it leans. In radians, how it holds its fins, how far back, and its tail; how much
## they beat, and how fast, and how much all of it wags against its tail. In metres, how much it bobs, and how fast. How it leans forward and to a side, how much it trembles
## and how bright its lights are.
enum {EYE, LID, OPEN, SMILE, SLANT, FIN, FOLD, TAIL, BEAT, BEAT_RATE, WAG, WAG_RATE, SWAY, BOB, BOB_RATE, LEAN, ROLL, SHIVER, ENERGY, COUNT}

const MESH: Mesh = preload("res://assets/vortice/characters/nexo.res")
const BASE: ShaderMaterial = preload("res://assets/vortice/characters/nexo.tres")
const CYAN: Color = Color(0.1, 0.78, 1.0)
const CALM: Dictionary = {"color": CYAN, EYE: 0.62, LID: 1.0, OPEN: 1.0, SMILE: 0.0, SLANT: 0.0, FIN: 0.0, FOLD: 0.15, TAIL: 0.0,
		BEAT: 0.10, BEAT_RATE: 2.4, WAG: 0.25, WAG_RATE: 1.7, SWAY: 0.0, BOB: 0.030, BOB_RATE: 1.9, LEAN: 0.0, ROLL: 0.0, SHIVER: 0.0, ENERGY: 1.0}
## By mood, what is not as when it is calm.
const MOODS: Dictionary[StringName, Dictionary] = {
	&"calm": CALM,
	&"curious": {"color": Color(0.35, 0.9, 1.0), EYE: 0.78, SLANT: 0.2, FIN: 0.30, FOLD: 0.0, TAIL: 0.45, WAG: 0.4, WAG_RATE: 2.6, LEAN: 0.22,
			ROLL: 0.36, ENERGY: 1.15},
	&"alert": {"color": Color(1.0, 0.78, 0.12), EYE: 0.50, FIN: 0.75, FOLD: 0.0, TAIL: 1.1, BEAT: 0.16, BEAT_RATE: 13.0, WAG: 0.0, BOB: 0.012,
			BOB_RATE: 6.0, LEAN: 0.28, ENERGY: 1.35},
	&"eager": {"color": Color(0.3, 0.95, 0.95), EYE: 0.70, LID: 0.86, FIN: 0.18, FOLD: 0.75, TAIL: 0.75, BEAT: 0.24, BEAT_RATE: 9.0, WAG: 0.7,
			WAG_RATE: 11.0, SWAY: 0.42, BOB: 0.022, BOB_RATE: 4.0, LEAN: 0.34, ENERGY: 1.2},
	&"proud": {"color": Color(0.42, 0.9, 1.0), EYE: 0.74, LID: 0.60, FIN: 0.52, FOLD: -0.2, TAIL: 0.9, BEAT: 0.04, WAG: 0.15, BOB: 0.020,
			LEAN: -0.30, ENERGY: 1.1},
	&"scared": {"color": Color(0.36, 0.66, 1.0), EYE: 0.36, FIN: -0.85, FOLD: 0.9, TAIL: -0.9, BEAT: 0.02, WAG: 0.0, BOB: 0.006, BOB_RATE: 4.0,
			LEAN: -0.2, SHIVER: 0.007, ENERGY: 0.85},
	&"sleepy": {"color": Color(0.1, 0.62, 0.9), EYE: 0.60, LID: 0.60, OPEN: 0.24, FIN: -0.62, FOLD: 0.35, TAIL: -0.55, BEAT: 0.03, BEAT_RATE: 1.0, WAG: 0.05,
			BOB: 0.036, BOB_RATE: 0.9, LEAN: 0.30, ROLL: -0.14, ENERGY: 0.45},
	&"happy": {"color": Color(0.25, 0.9, 1.0), EYE: 0.76, SMILE: 0.95, FIN: 0.60, FOLD: 0.1, TAIL: 0.65, BEAT: 0.42, BEAT_RATE: 11.0, WAG: 0.9, WAG_RATE: 9.0,
			BOB: 0.055, BOB_RATE: 5.5, LEAN: -0.12, ENERGY: 1.35},
}
## Of its lights, in what it points with and what it carries with: over 1 they glow.
const BEAM_ENERGY: float = 1.6
## Larger than it was modelled: for a phone it is small even so. All that is its own grows with it: what it points and carries
## with, and the room that it takes, in Companion.
const SIZE: float = 1.38
## With its fins and its tail anywhere, as it was modelled.
const BOUNDS: AABB = AABB(Vector3(-0.4, -0.35, -0.4), Vector3(0.8, 0.7, 0.8))
## How stiffly it turns to what it looks at, and the most that it does, in radians per second and per second again: quick, but
## it is always seen to turn.
const TURN_RATE: float = 14.0
const FASTEST_TURN: float = 7.5
const SHARPEST_TURN: float = 130.0
const MOOD_RATE: float = 9.0
const GAZE_RATE: float = 16.0
const MOST_PITCH: float = 1.1
## Nearer than this there is no telling which way something is.
const NEAREST: float = 0.05
const BLINK_SECONDS: float = 0.16
const BLINK_EVERY: Vector2 = Vector2(1.8, 5.0)
## Happy, it loops the loop once, in the plane that is seen from behind, and that large.
const LOOP_SECONDS: float = 0.8
const LOOP_RADIUS: float = 0.19
## Proud, it hops: twice, and then once every so often.
const HOP_SECONDS: float = 0.36
const HOP_HEIGHT: float = 0.21
const HOPS: int = 2
const HOP_EVERY: float = 1.5
## In the comfort mode: how much of its gestures is left, and how fast they go; and it does not loop, it only rises and comes down.
const CALM_PART: float = 0.45
const CALM_PACE: float = 0.6
## Three arrows that go out of it.
const ARROWS: int = 3
const ARROW: Vector3 = Vector3(0.065, 0.014, 0.048) * SIZE
const ARROW_STEP: float = 0.074 * SIZE
const ARROW_FROM: float = 0.21 * SIZE
const CORD_LENGTH: float = 0.33 * SIZE
const CORD_FROM: float = 0.104 * SIZE

## What it points with, to its -Z, and what holds what it carries.
var pointer: Node3D = Node3D.new()
var cord: MeshInstance3D = MeshInstance3D.new()

var _wanted: PackedFloat32Array = []
var _now: PackedFloat32Array = []
var _mood: StringName = &""
var _wanted_color: Color = CYAN
var _color: Color = CYAN
var _look: Vector3 = Vector3.INF
var _point: Vector3 = Vector3.INF
var _gaze: Vector2 = Vector2.ZERO
var _heading: Vector2 = Vector2.ZERO
var _turning: Vector2 = Vector2.ZERO
var _bob: float = 0.0
var _beat: float = 0.0
var _wag: float = 0.0
var _time: float = 0.0
var _blink_in: float = BLINK_EVERY.x
## What is left of its loop, from 1, and how long it has been in its mood.
var _joy: float = 0.0
var _mood_time: float = 0.0
## Of its gestures, how fast and how large: see CALM_PART.
var _pace: float = 1.0
var _part: float = 1.0
var _chance: RandomNumberGenerator = RandomNumberGenerator.new()
var _head: Node3D = Node3D.new()
var _skin: ShaderMaterial = BASE.duplicate()
var _beam: StandardMaterial3D = StandardMaterial3D.new()


func _init() -> void:
	add_child(_head)
	var body: MeshInstance3D = _dress(MeshInstance3D.new(), MESH, _skin)
	# It was modelled looking to +Z.
	body.rotation.y = PI
	body.scale = Vector3.ONE * SIZE
	body.custom_aabb = BOUNDS
	body.lod_bias = PlayerModel.LOD_BIAS
	_head.add_child(body)
	_beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pointer.add_child(_dress(MeshInstance3D.new(), _arrows(), _beam))
	pointer.hide()
	add_child(pointer)
	var line: CylinderMesh = CylinderMesh.new()
	line.top_radius = 0.019 * SIZE
	line.bottom_radius = 0.007 * SIZE
	line.height = CORD_LENGTH
	line.radial_segments = 8
	line.rings = 0
	_dress(cord, line, _beam).position = Vector3.DOWN * (CORD_FROM + CORD_LENGTH / 2.0)
	cord.hide()
	add_child(cord)
	_wanted.resize(COUNT)
	show_mood(&"calm")
	_now = _wanted.duplicate()
	_color = _wanted_color
	_show()


func show_mood(mood: StringName) -> void:
	var known: StringName = mood if MOODS.has(mood) else &"calm"
	if known == _mood:
		return
	_mood = known
	_mood_time = 0.0
	var pose: Dictionary = MOODS[known]
	for i: int in COUNT:
		_wanted[i] = pose.get(i, CALM[i])
	_wanted_color = pose["color"]
	if known == &"happy":
		_joy = 1.0


func look_at_point(at: Vector3) -> void:
	_look = at


func point_at(at: Vector3) -> void:
	_point = at


func carry(piece: Debris) -> void:
	cord.visible = piece != null


## How it is now, of what a mood sets.
func now(what: int) -> float:
	return _now[what]


## Which way its face looks.
func facing() -> Vector3:
	return -_head.global_basis.z


## With the ticks, as the companion moves: the engine draws what there is in between.
func _physics_process(delta: float) -> void:
	var part: float = 1.0 - exp(-MOOD_RATE * delta)
	for i: int in COUNT:
		_now[i] = lerpf(_now[i], _wanted[i], part)
	_color = _color.lerp(_wanted_color, part)
	var is_calm: bool = Settings.data.comfort
	_pace = CALM_PACE if is_calm else 1.0
	_part = CALM_PART if is_calm else 1.0
	_time += delta
	_mood_time += delta * _pace
	_bob = fmod(_bob + delta * _now[BOB_RATE], TAU)
	_beat = fmod(_beat + delta * _now[BEAT_RATE], TAU)
	_wag = fmod(_wag + delta * _now[WAG_RATE] * _pace, TAU)
	_joy = maxf(_joy - delta * _pace / LOOP_SECONDS, 0.0)
	_blink_in -= delta
	if _blink_in < -BLINK_SECONDS:
		_blink_in = _chance.randf_range(BLINK_EVERY.x, BLINK_EVERY.y)
	_turn(delta)
	_aim()
	_show()


## Its eye gets there first, and then all of it.
func _turn(delta: float) -> void:
	var way: Vector3 = _look - global_position
	var wanted_gaze: Vector2 = Vector2.ZERO
	var left: Vector2 = Vector2.ZERO
	if _look.is_finite() and way.length() > NEAREST:
		var pitch: float = clampf(atan2(way.y, Vector2(way.x, way.z).length()), -MOST_PITCH, MOST_PITCH)
		var yaw: float = atan2(-way.x, -way.z)
		left = Vector2(pitch - _heading.x, angle_difference(_heading.y, yaw))
		wanted_gaze = Vector2(sin(clampf(left.y, -PI / 2.0, PI / 2.0)), sin(left.x)).limit_length(1.0)
	_turning += ((left * TURN_RATE - _turning * 2.0) * TURN_RATE).limit_length(SHARPEST_TURN) * delta
	_turning = _turning.limit_length(FASTEST_TURN * _pace)
	_heading = Vector2(_heading.x + _turning.x * delta, wrapf(_heading.y + _turning.y * delta, -PI, PI))
	_gaze = _gaze.lerp(wanted_gaze, 1.0 - exp(-GAZE_RATE * delta))
	var loop: float = smoothstep(0.0, 1.0, _joy) * TAU
	_head.rotation = Vector3(_heading.x - _now[LEAN], _heading.y - sin(_wag) * _now[SWAY] * _part, _now[ROLL] + (loop if _part == 1.0 else 0.0))
	# It trembles too fast to be told from chance, and never twice the same.
	var shiver: Vector2 = Vector2(sin(_time * 71.0), sin(_time * 57.0)) * _now[SHIVER]
	_head.position = Vector3(shiver.x, sin(_bob) * _now[BOB] + shiver.y + (1.0 - cos(loop)) * LOOP_RADIUS * _part + _hop() * _part, 0.0)
	if _part == 1.0:
		_head.position += Basis(Vector3.UP, _heading.y) * Vector3.LEFT * sin(loop) * LOOP_RADIUS


## How high it is, of its hops.
func _hop() -> float:
	if _mood != &"proud":
		return 0.0
	var turn: float = _mood_time / HOP_SECONDS
	if turn >= HOPS:
		turn = fmod(_mood_time - HOPS * HOP_SECONDS, HOP_EVERY) / HOP_SECONDS - (HOP_EVERY / HOP_SECONDS - 1.0)
	return sin(PI * fmod(turn, 1.0)) * HOP_HEIGHT if turn > 0.0 else 0.0


func _aim() -> void:
	var way: Vector3 = _point - global_position
	pointer.visible = _point.is_finite() and way.length() > ARROW_FROM * 2.0
	if pointer.visible:
		var towards: Vector3 = way.normalized()
		var up: Vector3 = Vector3.RIGHT if absf(towards.y) > 0.95 else Vector3.UP
		pointer.transform = Transform3D(Basis.looking_at(towards, up), towards * (ARROW_FROM + 0.03 * sin(_time * 7.0)))


func _show() -> void:
	var beat: float = sin(_beat) * _now[BEAT]
	_skin.set_shader_parameter(&"mood_color", _color)
	_skin.set_shader_parameter(&"energy", _now[ENERGY])
	_skin.set_shader_parameter(&"fins", Vector3(_now[FIN] + beat, _now[FIN] + beat, _now[FOLD]))
	_skin.set_shader_parameter(&"tail", Vector2(sin(_wag) * _now[WAG], _now[TAIL]))
	_skin.set_shader_parameter(&"gaze", _gaze)
	_skin.set_shader_parameter(&"eye", _now[EYE])
	_skin.set_shader_parameter(&"lid", _now[LID])
	_skin.set_shader_parameter(&"smile", _now[SMILE])
	_skin.set_shader_parameter(&"slant", _now[SLANT])
	# Down and up again, in what a blink takes.
	var shut: float = 1.0 - absf(2.0 * clampf(-_blink_in / BLINK_SECONDS, 0.0, 1.0) - 1.0)
	_skin.set_shader_parameter(&"open", _now[OPEN] * (1.0 - shut * (1.0 - _now[SMILE])))
	_beam.albedo_color = _color * BEAM_ENERGY


static func _dress(part: MeshInstance3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


## One after another, to -Z, seen from above and from the sides.
static func _arrows() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in ARROWS:
		for side: float in [-1.0, 1.0] as Array[float]:
			var bar: PrismMesh = PrismMesh.new()
			bar.size = Vector3(ARROW.y, ARROW.x, ARROW.y)
			var turn: Basis = Basis(Vector3.UP, side * 0.75) * Basis(Vector3.BACK, PI / 2.0)
			tool.append_from(bar, 0, Transform3D(turn, Vector3(side * ARROW.x * 0.33, 0.0, -ARROW_STEP * i + ARROW.z / 2.0)))
	return tool.commit()
