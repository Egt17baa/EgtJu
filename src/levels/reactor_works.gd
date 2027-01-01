class_name ReactorWorks
extends Node3D
## The machine of the reactor, at work: four clamps that close on the core, a ring of magnets that turns around it, the light
## that goes along the pipes of the dome to the walls, the pumps of its pit, the coolant that goes up by the tanks and, on the rail
## of the parapet, the tender that looks after the pumps. In a fight all of it works harder; a blow shakes the coolant and startles
## the tender, and if the player is badly hurt the coolant beats with them, the clamps shake and the pipes lose light.
## Nobody can reach any of it, so nothing of it has a body. In low, it is as still as the walls and the tender is not there.
## tools/assetlib/reactor.py places the parts, that come with the model of the room.

const COOLANT_SHADER: Shader = preload("res://src/levels/coolant.gdshader")
const PIPE_SHADER: Shader = preload("res://src/levels/light_pipe.gdshader")
## Where each clamp is, in degrees from the south around the core, and over its middle.
const CLAMPS: Array[Vector2] = [Vector2(90.0, -38.0), Vector2(-90.0, -38.0), Vector2(105.0, 38.0), Vector2(-105.0, 38.0)]
## How close and how far a claw gets, in metres from where it was made. Any closer, and it would touch the core.
const CLAW_REACH: Vector2 = Vector2(-0.15, 1.6)
## Where it breathes and how much, calm and in a fight; and how many times in a second. They are as large as a van: slowly.
const CLAW_REST: Vector2 = Vector2(0.65, 0.4)
const CLAW_HARD: Vector2 = Vector2(0.02, 0.16)
const CLAW_PACE: Vector2 = Vector2(0.11, 0.3)
## How much further they go when a fight is over, and for how many seconds; and with nothing to hold.
const CLAW_RELIEF: float = 0.5
const CLAW_RELIEF_SECONDS: float = 9.0
const CLAW_FREE: float = 2.4
## How fast they get there, in parts of what is left each second.
const CLAW_RATE: float = 2.2
## How much they shake when the player is badly hurt, in metres, how many times in a second, and for how long.
const SHAKE: float = 0.14
const SHAKE_PACE: float = 2.6
const SHAKE_SECONDS: float = 1.6
## What the pipes lose of their light with it.
const PIPE_LOSS: float = 0.5
## The pipes: to where they go, in degrees from the south on both sides; how thick they are, and from where to where they go down the
## walls, beside a rib. And how fast the light goes along them, in metres by second.
const PIPES: Array[float] = [32.0, 72.0, 112.0, 152.0]
const PIPE_RADIUS: float = 0.34
const PIPE_SIDES: int = 8
const PIPE_WALL: Vector3 = Vector3(29.9, 15.6, 5.4)
const PIPE_PACE: Vector2 = Vector2(3.0, 9.0)
## Of the dome: see _dome_line() in tools/blender/things/works.py. The pipes go under its ribs.
const DOME: Vector4 = Vector4(4.5, 26.0, 15.2, 8.6)
const PIPE_UNDER: float = 1.4
## Of the axis of the ring, and how fast it turns, in radians by second: calm, and in a fight. It is large, and must never
## seem to take the room with it.
const TILT: Vector3 = Vector3(0.10, 0.0, 0.16)
const RING_PACE: Vector2 = Vector2(0.07, 0.24)
## Times that a pump goes up and down in a second, and how high it gets.
const PUMP_PACE: Vector2 = Vector2(0.16, 0.34)
const PUMP_RISE: float = 1.5
## Of what goes from calm to a fight, each second.
const EASE: float = 0.35
## The tanks, in degrees from the south, on both sides; how far they are, and how high their glass is.
const TANKS: Array[float] = [40.0, 100.0, 160.0]
const TANK_FAR: float = 30.9
const TANK_RADIUS: float = 1.9
const TANK_Y: Vector2 = Vector2(4.25, 12.05)
## How much a blow moves the coolant, in metres, and what is left of it after a second.
const SLOSH: float = 0.55
const SLOSH_LEFT: float = 0.42
## From this part of their health missing on, the coolant beats: whole at the second one. And for how long, in seconds.
const NEED: Vector2 = Vector2(0.55, 0.8)
const BEAT_SECONDS: float = 7.0
## The air of the pit, when a fight is over: how many times more, and for how long.
const RELIEF: float = 1.7
const RELIEF_SECONDS: float = 5.0

## How fast all of it goes in the comfort mode, in which a blow does not shake the coolant, nor does it beat.
const CALM_PACE: float = 0.5

## The rail, around the core: how far, how high, and what the tender stops at, in degrees from the south.
const RAIL_FAR: float = 17.56
const RAIL_Y: float = 0.9
const NECK: float = 1.18
const STOPS: Array[float] = [-62.0, -38.0, -14.0, 14.0, 38.0, 62.0]
## Along the rail, in metres by second.
const TENDER_PACE: Vector2 = Vector2(1.3, 2.8)
const WORK_SECONDS: Vector2 = Vector2(2.5, 5.0)
const STARTLED_SECONDS: float = 1.8
const HEAD_RATE: float = 7.0

## There is a fight.
var is_alarmed: bool = false
## How much of its life the reactor has lost, from 0 to 1: without it, all stops.
var asleep: float = 0.0
var coolant: ShaderMaterial = ShaderMaterial.new()
var pipes: ShaderMaterial = ShaderMaterial.new()
var claws: Array[Node3D] = []
## The core is out of its cage.
var is_open: bool = false
## How hard all works, from 0, calm, to 1.
var effort: float = 0.0
## Of the air of the pit: how many times as much as usual.
var relief: float = 1.0
var slosh: float = 0.0

var _core: Vector3
var _ring: Node3D
var _pumps: Array[Node3D] = []
var _pipes: MeshInstance3D
## How far each claw is, and where they are in their breath, in radians.
var _reaches: PackedFloat32Array = PackedFloat32Array([CLAW_REST.x, CLAW_REST.x, CLAW_REST.x, CLAW_REST.x])
var _breath: float = 0.0
var _relief_left: float = 0.0
var _shake_left: float = 0.0
var _shake_time: float = 0.0
var _pipe_run: float = 0.0
var _pipe_light: float = 1.0
var _tender: Node3D
var _head: Node3D
var _ring_turn: float = 0.0
var _ring_base: Basis = Basis.from_euler(TILT)
var _pump_turn: float = 0.0
var _run: float = 0.0
var _slosh_time: float = 0.0
var _need: float = 0.0
var _beat_left: float = 0.0
var _beat_time: float = 0.0
## Where the tender is, in radians; where it goes, among its stops, and which way through them.
var _at: float = deg_to_rad(STOPS[1])
var _stop: int = 2
var _step: int = 1
var _speed: float = 0.0
var _work_left: float = 1.0
var _startled: float = 0.0
var _blow: Vector3 = Vector3.ZERO
var _look: float = 0.0
var _time: float = 0.0


## model: that of the room.
func _init(model: Node3D, core: Vector3) -> void:
	name = "Works"
	_core = core
	_ring = model.get_node(^"ring") as Node3D
	for title: NodePath in [^"pumps_a", ^"pumps_b"] as Array[NodePath]:
		_pumps.append(model.get_node(title) as Node3D)
	for i: int in CLAMPS.size():
		claws.append(model.get_node("claw_%d" % i) as Node3D)
	_tender = model.get_node(^"tender") as Node3D
	_head = model.get_node(^"tender_head") as Node3D
	_add_coolant()
	_add_pipes()
	_pose()


## From the core to a claw.
static func way_of(claw: int) -> Vector3:
	var around: float = deg_to_rad(CLAMPS[claw].x)
	var over: float = deg_to_rad(CLAMPS[claw].y)
	return Vector3(sin(around) * cos(over), sin(over), cos(around) * cos(over))


func apply_quality(quality: SettingsData.Quality) -> void:
	var is_moving: bool = quality != SettingsData.Quality.LOW
	set_process(is_moving)
	_pipes.visible = is_moving
	show_tender(is_moving)


## The core gets out of its cage, or is back in it: with no time to see it happen.
func release(is_it: bool) -> void:
	if is_it == is_open:
		return
	is_open = is_it
	for i: int in claws.size():
		_reaches[i] = CLAW_FREE if is_open else CLAW_REST.x
	_pose()


## Nobody looks after a reactor that sleeps, and the shots of the story are of others.
func show_tender(is_there: bool) -> void:
	_tender.visible = is_there and is_processing()
	_head.visible = _tender.visible


func feel(what: Level.Feeling, at: Vector3, strength: float) -> void:
	match what:
		Level.Feeling.BLOW:
			if not Settings.data.comfort:
				slosh = minf(slosh + SLOSH * strength, SLOSH)
			if strength >= 0.3:
				_startled = STARTLED_SECONDS
				_blow = at
		Level.Feeling.HURT when not (Settings.data.comfort or Settings.data.reduce_flashes):
			_need = smoothstep(NEED.x, NEED.y, strength)
			_beat_left = BEAT_SECONDS
			if _need > 0.0:
				_shake_left = SHAKE_SECONDS
		Level.Feeling.WAVE:
			relief = 1.0
			_relief_left = 0.0
		Level.Feeling.CALM:
			relief = RELIEF
			_relief_left = CLAW_RELIEF_SECONDS


func _process(delta: float) -> void:
	if Settings.data.comfort:
		delta *= CALM_PACE
	_time += delta
	var life: float = 1.0 - asleep
	effort = move_toward(effort, 1.0 if is_alarmed else 0.0, delta * EASE)
	var eased: float = smoothstep(0.0, 1.0, effort)
	_ring_turn = fposmod(_ring_turn + lerpf(RING_PACE.x, RING_PACE.y, eased) * life * delta, TAU)
	_pump_turn = fposmod(_pump_turn + lerpf(PUMP_PACE.x, PUMP_PACE.y, eased) * TAU * life * delta, TAU)
	_run = fposmod(_run + lerpf(0.5, 1.5, eased) * life * delta, 1000.0)
	_move_claws(delta * life, eased)
	_pipe_run = fposmod(_pipe_run + lerpf(PIPE_PACE.x, PIPE_PACE.y, eased) * life * delta, 1000.0)
	_pipe_light = move_toward(_pipe_light, 1.0 - PIPE_LOSS * _need * minf(_shake_left, 1.0), delta * 1.5)
	pipes.set_shader_parameter(&"run", _pipe_run)
	pipes.set_shader_parameter(&"effort", eased)
	pipes.set_shader_parameter(&"lamps", _pipe_light * life)
	slosh *= pow(SLOSH_LEFT, delta)
	_slosh_time = fposmod(_slosh_time + delta * 4.2, TAU)
	relief = move_toward(relief, 1.0, (RELIEF - 1.0) / RELIEF_SECONDS * delta)
	_beat_left = maxf(_beat_left - delta, 0.0)
	_beat_time = fposmod(_beat_time + delta, 1.0)
	coolant.set_shader_parameter(&"run", _run)
	coolant.set_shader_parameter(&"effort", eased * life)
	coolant.set_shader_parameter(&"slosh", Vector2(slosh, _slosh_time))
	coolant.set_shader_parameter(&"beat", _need * minf(_beat_left, 1.0) * sin(_beat_time * PI) ** 2.0)
	if _tender.visible:
		_tend(delta, eased)
	_pose()


## Each pair that is face to face breathes at once, while the other one does not.
func _move_claws(delta: float, eased: float) -> void:
	_shake_left = maxf(_shake_left - delta, 0.0)
	_shake_time = fposmod(_shake_time + delta * SHAKE_PACE * TAU, TAU)
	if is_open:
		return
	_breath = fposmod(_breath + lerpf(CLAW_PACE.x, CLAW_PACE.y, eased) * TAU * delta, TAU)
	var place: Vector2 = CLAW_REST.lerp(CLAW_HARD, eased)
	_relief_left = maxf(_relief_left - delta, 0.0)
	var more: float = CLAW_RELIEF * smoothstep(0.0, 3.0, _relief_left)
	for i: int in claws.size():
		var turn: float = _breath + (PI if i == 1 or i == 2 else 0.0)
		var wanted: float = clampf(place.x + place.y * sin(turn) + more, CLAW_REACH.x, CLAW_REACH.y)
		_reaches[i] = lerpf(_reaches[i], wanted, 1.0 - exp(-CLAW_RATE * delta))


## Along its rail from a pump to the next one, and at each one it works for a while.
func _tend(delta: float, eased: float) -> void:
	_startled = maxf(_startled - delta, 0.0)
	var target: float = deg_to_rad(STOPS[_stop])
	var left: float = (target - _at) * RAIL_FAR
	var wanted: float = 0.0
	if _startled > 0.0:
		wanted = 0.0
	elif _work_left > 0.0:
		_work_left -= delta * lerpf(1.0, 2.0, eased)
	elif absf(left) < 0.03:
		_at = target
		_work_left = WORK_SECONDS.x + (WORK_SECONDS.y - WORK_SECONDS.x) * fposmod(_time * 0.37, 1.0)
		if _stop + _step < 0 or _stop + _step >= STOPS.size():
			_step = -_step
		_stop += _step
	else:
		# It brakes before it gets there.
		wanted = signf(left) * minf(lerpf(TENDER_PACE.x, TENDER_PACE.y, eased), absf(left) * 2.0 + 0.05)
	_speed = move_toward(_speed, wanted, delta * (9.0 if _startled > 0.0 else 3.0))
	_at += _speed * delta / RAIL_FAR
	var look: float = 0.0
	if _startled > 0.0:
		# What is at its left is at +x of its body, that looks at the core.
		var body: Transform3D = _around(_at)
		var seen: Vector3 = body.affine_inverse() * _blow - Vector3(0.0, 0.0, _core.z + RAIL_FAR)
		look = atan2(-seen.x, -seen.z)
	elif absf(_speed) > 0.1:
		look = signf(_speed) * -1.2
	else:
		look = sin(_time * 0.9) * 0.35
	_look = lerp_angle(_look, look, 1.0 - exp(-HEAD_RATE * delta))


func _pose() -> void:
	_ring.transform = Transform3D(_ring_base * Basis(Vector3.UP, _ring_turn), _core) * Transform3D(Basis.IDENTITY, -_core)
	var shake: float = SHAKE * _need * smoothstep(0.0, SHAKE_SECONDS, _shake_left)
	for i: int in claws.size():
		claws[i].position = way_of(i) * _reaches[i] + Vector3(0.0, 0.0, shake * sin(_shake_time + 1.7 * i))
	for i: int in _pumps.size():
		_pumps[i].position.y = PUMP_RISE * (0.5 - 0.5 * cos(_pump_turn + PI * i))
	var low: float = 1.0 - 0.16 * smoothstep(0.0, 0.25, _startled)
	var squat: Transform3D = Transform3D(Basis.from_scale(Vector3(1.0, low, 1.0)), Vector3(0.0, RAIL_Y * (1.0 - low), 0.0))
	var body: Transform3D = _around(_at) * squat
	_tender.transform = body
	var neck: Vector3 = Vector3(0.0, RAIL_Y + NECK, _core.z + RAIL_FAR)
	_head.transform = body * Transform3D(Basis(Vector3.UP, _look), neck) * Transform3D(Basis.IDENTITY, -neck)


## What takes something at the south of the core along the rail.
func _around(angle: float) -> Transform3D:
	var middle: Vector3 = Vector3(0.0, 0.0, _core.z)
	return Transform3D(Basis(Vector3.UP, angle), middle) * Transform3D(Basis.IDENTITY, -middle)


func _add_coolant() -> void:
	coolant.shader = COOLANT_SHADER
	coolant.set_shader_parameter(&"high", TANK_Y.y - TANK_Y.x)
	var column: CylinderMesh = CylinderMesh.new()
	column.top_radius = TANK_RADIUS
	column.bottom_radius = TANK_RADIUS
	column.height = TANK_Y.y - TANK_Y.x
	column.radial_segments = 32
	column.rings = 0
	column.cap_top = false
	column.cap_bottom = false
	column.material = coolant
	var items: MultiMesh = MultiMesh.new()
	items.transform_format = MultiMesh.TRANSFORM_3D
	items.mesh = column
	items.instance_count = TANKS.size() * 2
	for i: int in items.instance_count:
		@warning_ignore("integer_division")
		var degrees: float = TANKS[i / 2] * (1.0 if i % 2 == 0 else -1.0)
		var turned: Basis = Basis(Vector3.UP, deg_to_rad(degrees))
		items.set_instance_transform(i, Transform3D(turned, turned * Vector3.BACK * TANK_FAR + Vector3.UP * (TANK_Y.x + TANK_Y.y) / 2.0))
	var tanks: MultiMeshInstance3D = MultiMeshInstance3D.new()
	tanks.name = "Coolant"
	tanks.multimesh = items
	tanks.layers = Look.LAYER_ROOM
	tanks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tanks)


## From the magnet over the core, under the dome and down the walls: all of them are one mesh, and its shader takes the light along
## them. UV.x is how far from the core, in metres.
func _add_pipes() -> void:
	pipes.shader = PIPE_SHADER
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first: int = 0
	for degrees: float in PIPES:
		for side: float in [-1.0, 1.0] as Array[float]:
			first = _add_pipe(surface, _pipe_to(deg_to_rad(degrees * side)), first)
	_pipes = MeshInstance3D.new()
	_pipes.name = "Pipes"
	_pipes.mesh = surface.commit()
	_pipes.material_override = pipes
	_pipes.layers = Look.LAYER_ROOM
	_pipes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pipes)


func _pipe_to(angle: float) -> PackedVector3Array:
	var way: Vector3 = Vector3(sin(angle), 0.0, cos(angle))
	var wall: Vector3 = way * PIPE_WALL.x
	var start: Vector3 = Vector3(_core.x, 0.0, _core.z)
	start += (wall - start).normalized() * 2.6
	var points: PackedVector3Array = []
	for i: int in 15:
		var at: Vector3 = start.lerp(wall, i / 14.0)
		at.y = maxf(_dome_over(Vector2(at.x, at.z).length()) - PIPE_UNDER, PIPE_WALL.y)
		points.append(at)
	points[-1].y = PIPE_WALL.y - 0.6
	points.append(wall + Vector3.UP * PIPE_WALL.z)
	return points


## How high the dome is, this far from the middle of the room.
static func _dome_over(far: float) -> float:
	var part: float = clampf((far - DOME.x) / DOME.y, 0.0, 1.0) ** (1.0 / 0.9)
	return DOME.z + DOME.w * sqrt(1.0 - part * part)


func _add_pipe(surface: SurfaceTool, points: PackedVector3Array, first: int) -> int:
	var far: float = 0.0
	for i: int in points.size():
		var way: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var across: Vector3 = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
		var over: Vector3 = across.cross(way)
		if i > 0:
			far += points[i].distance_to(points[i - 1])
		for k: int in PIPE_SIDES + 1:
			var turn: float = TAU * k / PIPE_SIDES
			var out: Vector3 = across * cos(turn) + over * sin(turn)
			surface.set_normal(out)
			surface.set_uv(Vector2(far, float(k) / PIPE_SIDES))
			surface.add_vertex(points[i] + out * PIPE_RADIUS)
			if i > 0 and k > 0:
				var here: int = first + i * (PIPE_SIDES + 1) + k
				var back: int = here - PIPE_SIDES - 1
				for index: int in [back - 1, back, here - 1, back, here, here - 1] as Array[int]:
					surface.add_index(index)
	return first + points.size() * (PIPE_SIDES + 1)
