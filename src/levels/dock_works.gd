class_name DockWorks
extends Node3D
## The workshop of the dock, at work: the arm that hangs from the rail of the ceiling and mends the rover, who is being mended on the
## table, that looks at the player, and the displays that follow how the player is. While the robot sleeps, so does all the rest,
## and it wakes up with them. In a fight the arm goes up, out of the way, and keeps watch along its rail; a blow makes it sway.
## Nobody can touch any of it, so nothing of it has a body. In low all is still, and the arm is not there.
## tools/assetlib/dock.py places the parts, that come with the model of the room.

const PULSE_SHADER: Shader = preload("res://src/levels/pulse.gdshader")
## Where the joint of its shoulder is, as it was modelled: straight down. And how long its bones and its hand are.
const SHOULDER: Vector3 = Vector3(-7.3, 5.69, 3.5)
const UPPER: float = 2.0
const FORE: float = 1.9
const HAND: float = 0.55
## How far along its rail, which way it looks (in radians, from +z to +x), how far from its shoulder and how high the point of its hand
## is. Over the rover: on its hood, its roof and what it carries.
const TASKS: Array[Vector4] = [Vector4(-1.6, 0.25, 1.3, 1.72), Vector4(-1.0, -0.15, 1.0, 1.66), Vector4(-3.2, 2.9, 0.9, 2.3),
		Vector4(-0.9, 0.2, 1.1, 1.64), Vector4(-2.6, 3.3, 1.1, 2.3)]
const LIMP: Vector4 = Vector4(-0.6, 0.0, 0.5, 2.55)
const WATCHING: Vector4 = Vector4(-3.1, 0.0, 1.5, 4.2)
## It goes from a task to another over the roof of the rover.
const TRAVEL: float = 3.4
## Up there its elbow would not fit under the ceiling: from the first height of its hand to the second, it goes to one side.
const FOLDED: Vector2 = Vector2(2.6, 3.8)
const TASK_SECONDS: Vector2 = Vector2(2.5, 4.5)
## How fast each of those changes, by second: calm, and with a fight.
const PACE: Vector4 = Vector4(0.9, 0.7, 0.7, 0.8)
const HURRY: float = 1.8
## Along its rail, while it keeps watch: how far, and for how many seconds there and back.
const WATCH_FAR: float = 1.7
const WATCH_SECONDS: float = 26.0
## How much a blow moves it, in radians, and what is left of it after a second.
const SWAY: float = 0.16
const SWAY_LEFT: float = 0.35
const SWAY_RATE: float = 5.5
## How fast all of it goes in the comfort mode, in which nothing sways.
const CALM_PACE: float = 0.5
## All of it takes this long to wake up.
const WAKE_SECONDS: float = 3.5

## The neck of who is on the table, and which way they face.
const NECK: Vector3 = Vector3(5.8, 1.685, -4.6)
const FACING: float = deg_to_rad(-40.0)
## How far they can turn their head, to the sides and up, and how fast.
const HEAD_MOST: Vector2 = Vector2(1.25, 0.35)
const HEAD_RATE: float = 4.0
const BOWED: float = 0.55
const STARTLED_SECONDS: float = 1.6
const NOD_SECONDS: float = 1.5

## The displays: the middle of each one, which way it looks, and its size.
const SCREENS: Array[Vector4] = [Vector4(-7.45, 2.575, -6.89, 0.0), Vector4(7.45, 2.575, -6.89, 0.0), Vector4(-11.12, 2.425, 0.0, 90.0)]
const SCREEN_SIZES: Array[Vector2] = [Vector2(1.86, 1.01), Vector2(1.86, 1.01), Vector2(1.72, 0.97)]
## Beats in a second: at rest, in a fight, and what being almost out of health adds.
const PULSE: Vector3 = Vector3(0.95, 1.5, 0.9)
const STRAIN_SECONDS: float = 9.0

var is_alarmed: bool = false
## They sleep, until the robot wakes up.
var is_asleep: bool = false
## From 0, asleep, to 1.
var awake: float = 1.0
var pulse: ShaderMaterial = ShaderMaterial.new()
var sway: float = 0.0
## How badly the player has been hurt just now.
var strain: float = 0.0

var _carriage: Node3D
var _upper: Node3D
var _fore: Node3D
var _hand: Node3D
var _head: Node3D
var _pose: Vector4 = WATCHING
var _task: int = 0
var _task_left: float = TASK_SECONDS.x
var _sway_time: float = 0.0
var _watch_time: float = 0.0
var _startled: float = 0.0
var _blow: Vector3 = Vector3.ZERO
var _nod: float = 0.0
## Which way their head looks: to the sides, and down.
var _look: Vector2 = Vector2.ZERO
var _beats: float = 0.0
var _time: float = 0.0


## model: that of the room.
func _init(model: Node3D) -> void:
	name = "Works"
	_carriage = model.get_node(^"arm_carriage") as Node3D
	_upper = model.get_node(^"arm_upper") as Node3D
	_fore = model.get_node(^"arm_fore") as Node3D
	_hand = model.get_node(^"arm_hand") as Node3D
	_head = model.get_node(^"patient_head") as Node3D
	_add_screens()
	_put_arm()
	_put_head()


func apply_quality(quality: SettingsData.Quality) -> void:
	var is_moving: bool = quality != SettingsData.Quality.LOW
	set_process(is_moving)
	for part: Node3D in [_carriage, _upper, _fore, _hand] as Array[Node3D]:
		part.visible = is_moving
	if not is_moving:
		_settle()


## At once: from here on, they sleep or they begin to wake up.
func sleep(is_on: bool) -> void:
	if is_on and not is_asleep:
		awake = 0.0
		_pose = LIMP
		_look = Vector2(0.0, BOWED)
		_put_arm()
		_put_head()
	is_asleep = is_on
	if not is_processing():
		_settle()


## Where nothing moves by itself: asleep or awake, all at once.
func _settle() -> void:
	awake = 0.0 if is_asleep else 1.0
	_look = Vector2(0.0, BOWED if is_asleep else 0.0)
	_nod = 0.0
	_put_head()
	pulse.set_shader_parameter(&"awake", awake)


func feel(what: Level.Feeling, at: Vector3, strength: float) -> void:
	match what:
		Level.Feeling.BLOW:
			if not Settings.data.comfort:
				sway = minf(sway + SWAY * strength, SWAY)
			if strength >= 0.3:
				_startled = STARTLED_SECONDS
				_blow = at
		Level.Feeling.HURT:
			strain = maxf(strain, strength)
		Level.Feeling.CALM:
			_nod = NOD_SECONDS


func _process(delta: float) -> void:
	if Settings.data.comfort:
		delta *= CALM_PACE
	_time += delta
	awake = 0.0 if is_asleep else move_toward(awake, 1.0, delta / WAKE_SECONDS)
	sway *= pow(SWAY_LEFT, delta)
	_sway_time = fposmod(_sway_time + delta * SWAY_RATE, TAU)
	strain = move_toward(strain, 0.0, delta / STRAIN_SECONDS)
	_startled = maxf(_startled - delta, 0.0)
	_nod = maxf(_nod - delta, 0.0)
	_work(delta)
	_put_arm()
	_watch(delta)
	_put_head()
	var rate: float = (PULSE.y if is_alarmed else PULSE.x) + PULSE.z * strain
	_beats = fposmod(_beats + rate * lerpf(0.35, 1.0, awake) * delta, 1024.0)
	pulse.set_shader_parameter(&"beats", _beats)
	pulse.set_shader_parameter(&"strain", strain)
	pulse.set_shader_parameter(&"awake", awake)


## The arm goes to its next place, not all at once.
func _work(delta: float) -> void:
	var wanted: Vector4 = LIMP
	if is_alarmed and not is_asleep:
		_watch_time = fposmod(_watch_time + delta, WATCH_SECONDS)
		wanted = WATCHING + Vector4(sin(_watch_time / WATCH_SECONDS * TAU) * WATCH_FAR, 0.0, 0.0, 0.0)
	elif not is_asleep:
		wanted = TASKS[_task]
		var is_there: bool = absf(_pose.x - wanted.x) < 0.02 and absf(_pose.y - wanted.y) < 0.02 and absf(_pose.z - wanted.z) < 0.02
		if not is_there:
			if _pose.w < TRAVEL - 0.2:
				wanted = _pose
			wanted.w = TRAVEL
		elif absf(_pose.w - wanted.w) < 0.02:
			_task_left -= delta
			# Its hand goes a little around what it mends.
			wanted.z += sin(_time * 1.7) * 0.015
			if _task_left <= 0.0:
				_task = (_task + 1) % TASKS.size()
				_task_left = TASK_SECONDS.x + (TASK_SECONDS.y - TASK_SECONDS.x) * fposmod(_time * 0.37, 1.0)
	var pace: Vector4 = PACE * (HURRY if is_alarmed else 1.0) * lerpf(0.25, 1.0, awake)
	for i: int in 4:
		# It brakes before it gets there.
		var left: float = wanted[i] - _pose[i]
		_pose[i] += clampf(left * 2.5 * delta, -pace[i] * delta, pace[i] * delta)
		if absf(left) < 0.02:
			_pose[i] = move_toward(_pose[i], wanted[i], delta * 0.05)


func _put_arm() -> void:
	var shoulder: Vector3 = Vector3(SHOULDER.x, SHOULDER.y, _pose.x)
	var swaying: float = sway * sin(_sway_time)
	var ahead: Vector3 = Vector3(sin(_pose.y + swaying * 0.5), 0.0, cos(_pose.y + swaying * 0.5))
	var wrist: Vector3 = shoulder + ahead * _pose.z + Vector3.DOWN * (SHOULDER.y - _pose.w - HAND)
	var way: Vector3 = shoulder.direction_to(wrist)
	var long: float = clampf(shoulder.distance_to(wrist), 0.3, UPPER + FORE - 0.01)
	# Where its elbow is, along that line and away from it: over it or, folded, to one side.
	var along: float = (UPPER * UPPER + long * long - FORE * FORE) / (2.0 * long)
	var side: Vector3 = Vector3.UP.cross(ahead)
	var out: Vector3 = way.cross(side).rotated(way, -smoothstep(FOLDED.x, FOLDED.y, _pose.w) * PI / 2.0)
	var elbow: Vector3 = shoulder + way * along + out * sqrt(maxf(UPPER * UPPER - along * along, 0.0))
	var turned: Vector3 = out.cross(way)
	_put(_carriage, SHOULDER, Basis.IDENTITY, shoulder)
	_put(_upper, SHOULDER, _bone(shoulder.direction_to(elbow), turned), shoulder)
	_put(_fore, SHOULDER + Vector3.DOWN * UPPER, _bone(elbow.direction_to(wrist), turned), elbow)
	_put(_hand, SHOULDER + Vector3.DOWN * (UPPER + FORE), _bone(Vector3.DOWN.rotated(side, swaying), side), wrist)


## What hangs straight down, along way, and bends around side.
static func _bone(way: Vector3, side: Vector3) -> Basis:
	return Basis(side, -way, side.cross(-way))


## part: its model is where the room has it, with its joint at from.
static func _put(part: Node3D, from: Vector3, turned: Basis, to: Vector3) -> void:
	part.transform = Transform3D(turned, to - turned * from)


## Who is on the table looks at who plays, or at what has just sounded; asleep, at nothing.
func _watch(delta: float) -> void:
	var wanted: Vector2 = Vector2(0.0, BOWED)
	if awake > 0.5:
		var seen: Vector3 = _blow if _startled > 0.0 else _eye()
		var way: Vector3 = Basis(Vector3.UP, -FACING) * (seen - NECK)
		wanted = Vector2(clampf(atan2(way.x, way.z), -HEAD_MOST.x, HEAD_MOST.x),
				clampf(-atan2(way.y, Vector2(way.x, way.z).length()), -HEAD_MOST.y, HEAD_MOST.y))
		if _startled > 0.0:
			wanted.y = 0.3
	_look = _look.lerp(wanted, 1.0 - exp(-HEAD_RATE * delta))


func _eye() -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	return camera.global_position if camera != null else Vector3(0.0, 1.6, 2.5)


func _put_head() -> void:
	# Twice, when a fight is over.
	var nod: float = 0.28 * sin(_nod / NOD_SECONDS * TAU) ** 2.0
	_put(_head, NECK, Basis(Vector3.UP, FACING + _look.x) * Basis(Vector3.RIGHT, _look.y + nod) * Basis(Vector3.UP, -FACING), NECK)


func _add_screens() -> void:
	pulse.shader = PULSE_SHADER
	var face: QuadMesh = QuadMesh.new()
	face.material = pulse
	var items: MultiMesh = MultiMesh.new()
	items.transform_format = MultiMesh.TRANSFORM_3D
	items.use_custom_data = true
	items.mesh = face
	items.instance_count = SCREENS.size()
	for i: int in SCREENS.size():
		var size: Vector2 = SCREEN_SIZES[i]
		var turned: Basis = Basis(Vector3.UP, deg_to_rad(SCREENS[i].w)) * Basis.from_scale(Vector3(size.x, size.y, 1.0))
		items.set_instance_transform(i, Transform3D(turned, Vector3(SCREENS[i].x, SCREENS[i].y, SCREENS[i].z)))
		items.set_instance_custom_data(i, Color(size.x, size.y, float(i), 0.0))
	var screens: MultiMeshInstance3D = MultiMeshInstance3D.new()
	screens.name = "Pulse"
	screens.multimesh = items
	screens.layers = Look.LAYER_ROOM
	screens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(screens)
