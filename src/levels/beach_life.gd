class_name BeachLife
extends Node3D
## What is alive on the rock of the station, where there is no air and nothing grows: the lamps and the strings of lights that people left along
## its edge, where they came up on Sundays, the dust, and three service pods of the station that cross the void, far away and without haste. In a
## fight the lamps go out, and the pods dim their lights and keep away; a heavy blow shakes the lamps that are near it, and the dust runs. Once it
## is over they light up again, one after another, and the pods come back. Nobody can touch any of it. Low goes without it.
## There is not one chair: all of them are in the ring, and the story counts them. The lamps do not go beyond the field: what is in the clearing
## is not from a Sunday. tools/blender/beach_life.py makes what is seen.

const SCENE: PackedScene = preload("res://assets/vortice/places/beach_life.glb")
const SHADER: Shader = preload("res://src/levels/beach_life.gdshader")
const STREAM_SHADER: Shader = preload("res://src/levels/dust_stream.gdshader")

const CALM_SECONDS: float = 3.0
## Towards where the dust goes, x and z.
const WIND: Vector2 = Vector2(0.86, 0.50)
## How far out of where one walks the lamps are, from the line that nobody crosses; metres from one to the next one of its group, how many there
## are at most in it, and metres between groups.
const LAMPS_OUT: Vector2 = Vector2(0.35, 0.70)
const STRING: float = 4.4
const GROUP: int = 5
const GROUPS_APART: Vector2 = Vector2(2.5, 5.5)
## A bit over who passes by. How long its string is as it was made: see beach_life.py.
const LAMP_SCALE: float = 1.65
const MADE_STRING: float = 3.0
## One of so many of the lamps does not work any more, and leans.
const BROKEN: int = 6
const THREADS: int = 54
const THREAD: Vector2 = Vector2(3.0, 0.20)
## Where they start, from the middle of the field.
const THREADS_FAR: Vector2 = Vector2(27.0, 34.0)
## Of each pod: how far it is from the field, its height, and where it starts, in turns. They are as large as around the station.
const PODS: Array[Vector3] = [Vector3(74.0, 21.0, 0.0), Vector3(88.0, 34.0, 0.36), Vector3(62.0, 12.0, 0.68)]
const MIDDLE: Vector3 = Vector3(0.0, 0.0, -14.0)
## They go around between these two turns, beside the hole and never before it: there is land to the east. In so many seconds, and as many metres
## nearer on the way back.
const ARC: Vector2 = Vector2(-1.45, -0.42)
const ARC_SECONDS: float = 420.0
const ARC_DEEP: float = 7.0
## How much further they are in a fight, and the seconds that they take to go and to come back.
const AWAY: float = 0.35
const AWAY_SECONDS: Vector2 = Vector2(9.0, 16.0)

## There is a fight.
var is_alarmed: bool = false
## How many of the lamps are off, from 0 to 1, how strong the lights of the pods are, and how far they have gone, from 0 to 1.
var dark: float = 0.0
var pulse: float = 1.0
var away: float = 0.0
var shock: float = 0.0
var pods: PackedVector3Array = []
var lamps: PackedVector3Array = []

var _calm: float = CALM_SECONDS
var _gladness: float = 0.0
var _gust: float = 1.0
var _clock: float = 0.0
var _time: float = 0.0
var _material: ShaderMaterial = ShaderMaterial.new()
var _stream: ShaderMaterial = ShaderMaterial.new()
var _pod_items: MultiMesh


## walk: what can be walked of the rock. north: the lamps do not go beyond it.
func _init(walk: PackedVector2Array, north: float) -> void:
	name = "BeachLife"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_material.shader = SHADER
	_stream.shader = STREAM_SHADER
	_stream.set_shader_parameter(&"wind", WIND.normalized())
	_stream.set_shader_parameter(&"reach", THREADS_FAR.x * 2.0)
	var made: Node = SCENE.instantiate()
	_add_lamps(walk, north, _mesh(made, "lamp"))
	_pod_items = _add("Pods", _mesh(made, "pod"), PODS.size(), _material, AABB(Vector3(-130, -30, -140), Vector3(260, 90, 260)))
	made.free()
	_add_threads()
	pods.resize(PODS.size())
	_process(0.0)


## In groups, each one with a string of lights from lamp to lamp.
func _add_lamps(walk: PackedVector2Array, north: float, mesh: Mesh) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 12
	var ring: Curve2D = Curve2D.new()
	for corner: Vector2 in walk:
		ring.add_point(corner)
	ring.add_point(walk[0])
	var long: float = ring.get_baked_length()
	# For each lamp, the one that its string goes to, if any.
	var ties: PackedInt32Array = []
	var along: float = 0.0
	while along < long - STRING:
		var out: float = random.randf_range(LAMPS_OUT.x, LAMPS_OUT.y)
		var is_tied: bool = false
		for i: int in random.randi_range(2, GROUP):
			var at: Vector2 = _beyond(ring, walk, along, out)
			along += STRING
			if not at.is_finite() or at.y < north:
				is_tied = false
				continue
			if is_tied and _is_out(Vector2(lamps[-1].x, lamps[-1].z), at, walk):
				ties[-1] = lamps.size()
			lamps.append(Vector3(at.x, 0.0, at.y))
			ties.append(-1)
			is_tied = true
		along += random.randf_range(GROUPS_APART.x, GROUPS_APART.y)
	var items: MultiMesh = _add("Lamps", mesh, lamps.size(), _material, AABB(Vector3(-36, -1, -36), Vector3(72, 4, 72)))
	for i: int in lamps.size():
		var to_next: Vector3 = lamps[ties[i]] - lamps[i] if ties[i] >= 0 else Vector3.ZERO
		var is_broken: bool = i % BROKEN == BROKEN - 1
		var turned: Basis = Basis(Vector3.UP, atan2(-to_next.z, to_next.x) if ties[i] >= 0 else random.randf() * TAU)
		# Only if nothing hangs from it.
		if is_broken and ties[i] < 0 and not ties.has(i):
			turned = turned * Basis(Vector3.RIGHT, 0.24)
		items.set_instance_transform(i, Transform3D(turned.scaled(Vector3.ONE * LAMP_SCALE), lamps[i]))
		items.set_instance_custom_data(i, Color(random.randf(), to_next.length() / (MADE_STRING * LAMP_SCALE), 1.0 if is_broken else 0.0))


## A point of the edge, a little out of where one walks, or INF if in that nook there is none.
static func _beyond(ring: Curve2D, walk: PackedVector2Array, along: float, out: float) -> Vector2:
	var long: float = ring.get_baked_length()
	var at: Vector2 = ring.sample_baked(fposmod(along, long))
	var ahead: Vector2 = (ring.sample_baked(fposmod(along + 0.2, long)) - at).normalized()
	var side: Vector2 = Vector2(ahead.y, -ahead.x)
	if Geometry2D.is_point_in_polygon(at + side * 0.3, walk):
		side = -side
	at += side * out
	if Geometry2D.is_point_in_polygon(at, walk) or ring.get_closest_point(at).distance_to(at) < LAMPS_OUT.x - 0.05:
		return Vector2.INF
	return at


## Nobody walks anywhere between the two.
static func _is_out(from: Vector2, to: Vector2, walk: PackedVector2Array) -> bool:
	for k: int in range(1, 8):
		if Geometry2D.is_point_in_polygon(from.lerp(to, k / 8.0), walk):
			return false
	return true


func _add_threads() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 31
	var strip: PlaneMesh = PlaneMesh.new()
	strip.orientation = PlaneMesh.FACE_Z
	strip.size = THREAD
	strip.subdivide_width = 7
	var items: MultiMesh = _add("Threads", strip, THREADS, _stream, AABB(Vector3(-40, -1, -70), Vector3(80, 4, 110)))
	var ahead: Vector2 = WIND.normalized()
	for i: int in THREADS:
		var across: float = random.randf_range(-THREADS_FAR.y, THREADS_FAR.y)
		var from: Vector2 = Vector2(0.0, -16.0) - ahead * THREADS_FAR.x + Vector2(-ahead.y, ahead.x) * across
		items.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(from.x, 0.0, from.y)))
		items.set_instance_custom_data(i, Color(random.randf(), random.randf_range(0.085, 0.14), random.randf_range(0.10, 0.50)))


func _process(delta: float) -> void:
	var pace: float = HangarCrew.CALM_PACE if Settings.data.comfort else 1.0
	_time += delta * pace
	_calm = 0.0 if is_alarmed else _calm + delta
	var is_scared: bool = _calm < CALM_SECONDS
	_gladness = move_toward(_gladness, 0.0, delta / 7.0)
	shock = move_toward(shock, 0.0, delta * 1.3)
	_gust = lerpf(_gust, 1.0 + 1.6 * shock + 0.35 * sin(_time * 0.37) * sin(_time * 0.23), 1.0 - exp(-delta * 2.5))
	_clock += delta * _gust * pace
	dark = move_toward(dark, 1.0 if is_scared else 0.0, delta * (1.4 if is_scared else 0.3))
	pulse = move_toward(pulse, 0.25 if is_scared else 1.0 + 0.9 * _gladness, delta * 0.5)
	away = move_toward(away, 1.0 if is_scared else 0.0, delta * pace / (AWAY_SECONDS.x if is_scared else AWAY_SECONDS.y))
	_material.set_shader_parameter(&"dark", dark)
	_material.set_shader_parameter(&"shock", shock)
	_material.set_shader_parameter(&"pulse", pulse)
	_stream.set_shader_parameter(&"gust", _gust)
	_stream.set_shader_parameter(&"clock", _clock)
	for i: int in PODS.size():
		_drift(i)


## Each one goes where it looks, or is pushed out by its jets.
func _drift(index: int) -> void:
	var far: float = 1.0 + AWAY * smoothstep(0.0, 1.0, away)
	pods[index] = _pod_at(PODS[index], _time, far)
	var ahead: Vector3 = _pod_at(PODS[index], _time + 1.0, far) - pods[index]
	_pod_items.set_instance_transform(index, Transform3D(Basis(Vector3.UP, atan2(ahead.x, ahead.z)).scaled(Vector3.ONE * OutsideLife.POD_SCALE), pods[index]))
	_pod_items.set_instance_custom_data(index, Color(0.0, 0.0, 0.0))


static func _pod_at(one: Vector3, time: float, far: float) -> Vector3:
	var phase: float = (time / ARC_SECONDS + one.z) * TAU
	var turn: float = lerpf(ARC.x, ARC.y, 0.5 - 0.5 * cos(phase))
	var out: float = (one.x + ARC_DEEP * sin(phase)) * far
	return MIDDLE + Vector3(sin(turn) * out, one.y * far + 1.2 * sin(time * 0.11 + one.z * 9.0), -cos(turn) * out)


## See Level.feel(). In the comfort mode a blow shakes nothing.
func feel(what: Level.Feeling, at: Vector3, strength: float) -> void:
	match what:
		Level.Feeling.WAVE:
			_calm = 0.0
		Level.Feeling.CALM:
			_gladness = 1.0
		Level.Feeling.BLOW when not Settings.data.comfort:
			if strength >= shock:
				shock = strength
				_material.set_shader_parameter(&"blow", at)


static func _mesh(made: Node, title: String) -> Mesh:
	return (made.get_node(NodePath(title)) as MeshInstance3D).mesh


func _add(title: String, mesh: Mesh, count: int, material: ShaderMaterial, room: AABB) -> MultiMesh:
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
	return items
