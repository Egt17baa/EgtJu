class_name HangarWorks
extends Node3D
## The machines of the hangar at work: a crane as wide as the hall with an engine that hangs from it, two arms that mend the
## ship of the second pad, the fans of the walls and, outside, a tug that goes by with its train. In a fight the crane stops, the arms
## fold, the great door comes down a bit and the amber lamps warn; a blow makes swing what hangs, and when it is over the
## next tug leaves. Nobody can reach any of it, so nothing of it has a body. In low all of it is as still as the walls. In the
## comfort mode it goes at half the pace, and nothing swings, sparkles nor flickers.
## tools/assetlib/hangar.py places the parts, that come with the model of the room; the measures here follow it.

## The nodes of the model that it takes.
const PARTS: Array[StringName] = [&"crane", &"crane_trolley", &"crane_load", &"shutter", &"tug", &"fan", &"arm_base", &"arm_upper", &"arm_fore"]
## Of the rails of the crane, and where it is in the model: its z, and the x of its trolley.
const RAIL_TOP: float = 14.28
const CRANE_MODEL: Vector3 = Vector3(-4.0, RAIL_TOP, 7.0)
const CRANE_Z: Vector2 = Vector2(2.5, 13.0)
const TROLLEY_X: Vector2 = Vector2(-15.0, 13.0)
## Of a whole way of each, there and back, in seconds.
const CRANE_SECONDS: float = 58.0
const TROLLEY_SECONDS: float = 41.0
## Where the cables hold the load, under the top of the rails, and how it swings: how long it seems, in metres, how much is left
## of it after a second, and how much a blow moves it, in radians by second, and at most.
const CABLE: float = 0.5
const SWING_LONG: float = 3.4
const SWING_LEFT: float = 0.72
const BLOW_SWING: float = 0.16
const SWING_MOST: float = 0.16
const BLOW_FAR: float = 34.0
## How far the great door comes down, and in how many seconds.
const DOOR_DOWN: float = 2.4
const DOOR_SECONDS: float = 6.0
## The stretches of wall that have fans: the first one is where the model has it.
const FANS: Array[Vector3] = [Vector3(-29.35, 9.22, -3.55), Vector3(-29.35, 9.22, -7.45), Vector3(-29.35, 9.22, 25.55), Vector3(-29.35, 9.22, 29.45),
	Vector3(29.35, 9.22, -7.45), Vector3(29.35, 9.22, -3.55)]
## In turns by second: calm, and in a fight.
const FAN_PACE: Vector2 = Vector2(0.18, 0.34)
## The ship of the second pad, and in its space, where the arms hang; then, from there to the elbow and from the elbow to the tool.
const SHIP: Vector3 = Vector3(14.0, 0.0, -7.5)
const SHIP_TURN: float = 159.0
const SHIP_TOP: float = 8.1
const ARMS: Array[Vector3] = [Vector3(-1.7, 14.5, -3.4), Vector3(1.7, 14.5, 3.0)]
const UPPER: float = 4.2
const FORE: float = 3.6
## Where its tool waits in a fight, from its shoulder: how far aside and how far down.
const FOLDED: Vector2 = Vector2(2.6, 2.2)
const MOVE_SECONDS: float = 2.6
const WORK_SECONDS: float = 4.5
## What is left of them when it stops welding, and when it starts.
const WELD_PART: Vector2 = Vector2(0.18, 0.86)
## How much it goes up between two spots.
const HOP: float = 1.3
## How a blow shakes an arm: how far, in metres.
const SHAKE: float = 0.22
## And how long it takes to shake that much, in seconds: none of it jumps.
const SHAKE_SECONDS: float = 0.2
## Who goes by: from where to where, and in how long; and until the next one.
const TUG_MODEL: Vector3 = Vector3(-20.0, 4.0, -70.0)
const TUG_TURN: float = -60.0
const TUG_WAY: Array[Vector3] = [Vector3(-96.0, 3.0, -112.0), Vector3(92.0, 15.0, -104.0)]
const TUG_SECONDS: float = 52.0
const TUG_WAIT: float = 24.0
## The lamps that warn: at the shoulders of the great door, and at the ends of the crane.
const DOOR_LAMPS: Vector3 = Vector3(19.1, 18.7, -31.6)
const CRANE_LAMPS: Vector3 = Vector3(23.1, 2.15, 1.0)
const LAMP_COLOR: Color = Color(1.0, 0.5, 0.12)
const LAMP_SIZE: float = 2.6
## Times that they light up in a second.
const LAMP_PACE: float = 0.8
const WELD_COLOR: Color = Color(0.75, 0.9, 1.0)
const WELD_SIZE: float = 1.7

## What each arm works at, on the back of the ship. Not a constant: in one, Godot 4.8 leaves the lists inside as plain arrays,
## and _spots[i][j] reads whatever is in the memory there.
static var _spots: Array[PackedVector3Array] = [[Vector3(-2.4, 8.13, -4.2), Vector3(-2.9, 7.75, -2.2), Vector3(-2.3, 8.13, -0.6), Vector3(-2.9, 7.6, -3.3)],
	[Vector3(2.4, 8.13, 1.6), Vector3(2.9, 7.75, 3.4), Vector3(2.3, 8.13, 5.0), Vector3(2.9, 7.6, 0.4)]]

## There is a fight.
var is_alarmed: bool = false
## Where the trolley of the crane is, and how what hangs from it is turned: to +x and to +z.
var trolley: Vector3 = CRANE_MODEL
var swing: Vector2 = Vector2.ZERO
## How high the great door is from where it rests.
var door: float = 0.0


class Arm:
	var shoulder: Vector3 = Vector3.ZERO
	var spot: int = 0
	var from: Vector3 = Vector3.ZERO
	var tool: Vector3 = Vector3.ZERO
	## Of its way to the next spot, from 0 to 1, and how long it stays there.
	var way: float = 1.0
	var work: float = 0.0
	## From 0, at work, to 1, folded.
	var fold: float = 0.0


## Not in low.
var _is_moving: bool = true
var _parts: Dictionary[StringName, MeshInstance3D] = {}
var _arms: Array[Arm] = []
var _arm_items: Array[MultiMesh] = []
var _fans: MultiMesh
var _glows: MultiMesh
var _sparks: GPUParticles3D
## In the order of ARMS: who welds.
var _welder: int = 0
var _alarm: float = 0.0
var _time: float = 0.0
## Of the crane, that starts and stops little by little.
var _work_time: float = 9.0
var _work_speed: float = 1.0
var _pace: Vector2 = Vector2.ZERO
var _swing_speed: Vector2 = Vector2.ZERO
var _fan_turn: float = 0.0
var _shake: float = 0.0
## What it goes to.
var _shake_wanted: float = 0.0
var _door_part: float = 0.0
## How long ago the tug entered. Who arrives sees it already there.
var _tug_time: float = 14.0
var _has_warned: bool = false


## model: that of the room.
func _init(model: Node3D) -> void:
	name = "Works"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for title: StringName in PARTS:
		_parts[title] = model.get_node(NodePath(title)) as MeshInstance3D
		_parts[title].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fans = _copies(&"fan", FANS.size())
	for title: StringName in [&"arm_base", &"arm_upper", &"arm_fore"] as Array[StringName]:
		_arm_items.append(_copies(title, ARMS.size()))
	for i: int in ARMS.size():
		var arm: Arm = Arm.new()
		arm.shoulder = _ship() * ARMS[i]
		arm.tool = _ship() * _spots[i][0]
		arm.from = arm.tool
		arm.work = WORK_SECONDS * (1.0 - 0.5 * i)
		_arms.append(arm)
	_add_glows()
	_add_sparks()
	# As it starts, all is where it has to be.
	_pass_time(0.0)


func apply_quality(quality: SettingsData.Quality) -> void:
	var is_moving: bool = quality != SettingsData.Quality.LOW
	_is_moving = is_moving
	set_process(is_moving)
	(get_node(^"Glows") as Node3D).visible = is_moving
	_sparks.visible = is_moving
	_sparks.emitting = _sparks.emitting and is_moving
	_place_tug()


func feel(what: Level.Feeling, at: Vector3, strength: float) -> void:
	if not at.is_finite() or not is_finite(strength):
		# The swing would keep it for ever.
		_warn("a feeling %d at %s, %s strong" % [what, at, strength])
		return
	match what:
		Level.Feeling.BLOW when not Settings.data.comfort:
			var away: Vector3 = trolley - at
			var near: float = clampf(1.0 - Vector2(away.x, away.z).length() / BLOW_FAR, 0.0, 1.0) * strength
			_swing_speed += Vector2(away.x, away.z).normalized() * near * BLOW_SWING
			_shake_wanted = maxf(_shake_wanted, clampf(1.0 - (SHIP - at).length() / BLOW_FAR, 0.0, 1.0) * strength)
		Level.Feeling.CALM:
			if _tug_time >= TUG_SECONDS:
				_tug_time = 0.0


func is_welding() -> bool:
	var arm: Arm = _arms[_welder]
	return arm.way >= 1.0 and arm.fold <= 0.0 and not is_alarmed and arm.work > WELD_PART.x * WORK_SECONDS and arm.work < WELD_PART.y * WORK_SECONDS


func welder() -> int:
	return _welder


## What the one that welds is working at.
func spot() -> Vector3:
	return _ship() * _spots[_welder][_arms[_welder].spot]


func tool_of(arm: int) -> Vector3:
	return _arms[arm].tool


func _process(delta: float) -> void:
	_pass_time(delta * (HangarCrew.CALM_PACE if Settings.data.comfort else 1.0))


func _pass_time(delta: float) -> void:
	_time = fposmod(_time + delta, 1000.0)
	_alarm = move_toward(_alarm, 1.0 if is_alarmed else 0.0, delta / 1.5)
	_move_crane(delta)
	_door_part = move_toward(_door_part, 1.0 if is_alarmed else 0.0, delta / DOOR_SECONDS)
	door = -DOOR_DOWN * smoothstep(0.0, 1.0, _door_part)
	_parts[&"shutter"].position.y = door
	_fan_turn = fposmod(_fan_turn + lerpf(FAN_PACE.x, FAN_PACE.y, _alarm) * TAU * delta, TAU)
	for i: int in FANS.size():
		_fans.set_instance_transform(i, _fan(i) * Transform3D(Basis(Vector3.BACK, _fan_turn + i), Vector3.ZERO) * _fan(0).affine_inverse())
	_shake_wanted *= pow(0.25, delta)
	_shake = move_toward(_shake, _shake_wanted, delta / SHAKE_SECONDS)
	for i: int in _arms.size():
		_work(i, delta)
		_bend(i)
	_tug_time += delta
	if _tug_time > TUG_SECONDS + TUG_WAIT:
		_tug_time = 0.0
	_place_tug()
	_light()


func _move_crane(delta: float) -> void:
	_work_speed = move_toward(_work_speed, 0.0 if is_alarmed else 1.0, delta * 0.45)
	_work_time += delta * _work_speed
	var before: Vector3 = trolley
	trolley = Vector3(lerpf(TROLLEY_X.x, TROLLEY_X.y, 0.5 - 0.5 * cos(_work_time / TROLLEY_SECONDS * TAU)), RAIL_TOP,
			lerpf(CRANE_Z.x, CRANE_Z.y, 0.5 - 0.5 * cos(_work_time / CRANE_SECONDS * TAU)))
	if delta > 0.0:
		# What hangs stays behind when the trolley goes faster, and goes on when it stops.
		var pace: Vector2 = Vector2(trolley.x - before.x, trolley.z - before.z) / delta
		var push: Vector2 = (pace - _pace) / delta if _pace != Vector2.ZERO else Vector2.ZERO
		_pace = pace
		_swing_speed -= (swing * 9.8 + push) / SWING_LONG * delta
		_swing_speed *= pow(SWING_LEFT, delta)
		swing = (swing + _swing_speed * delta).limit_length(SWING_MOST)
	_parts[&"crane"].position.z = trolley.z - CRANE_MODEL.z
	_parts[&"crane_trolley"].position = trolley - CRANE_MODEL
	var hook: Vector3 = Vector3.DOWN * CABLE
	var turned: Basis = Basis(Vector3.BACK, swing.x) * Basis(Vector3.LEFT, swing.y)
	_parts[&"crane_load"].transform = Transform3D(turned, trolley + hook) * Transform3D(Basis.IDENTITY, -(CRANE_MODEL + hook))


## From a spot of the ship to the next one, over it, and there it works for a while: one welds and the other one looks.
func _work(index: int, delta: float) -> void:
	var arm: Arm = _arms[index]
	arm.fold = move_toward(arm.fold, 1.0 if is_alarmed else 0.0, delta / MOVE_SECONDS)
	if arm.fold <= 0.0:
		if arm.way < 1.0:
			arm.way = minf(arm.way + delta / MOVE_SECONDS, 1.0)
		elif arm.work > 0.0:
			arm.work -= delta
		else:
			arm.from = _ship() * _spots[index][arm.spot]
			arm.spot = (arm.spot + 1) % _spots[index].size()
			arm.way = 0.0
			arm.work = WORK_SECONDS * (1.0 + 0.3 * index)
			if index == _welder:
				_welder = (_welder + 1) % _arms.size()
	var eased: float = smoothstep(0.0, 1.0, arm.way)
	var at: Vector3 = arm.from.lerp(_ship() * _spots[index][arm.spot], eased) + Vector3.UP * HOP * sin(eased * PI)
	var out: Vector3 = _ship().basis * Vector3(signf(ARMS[index].x), 0.0, 0.0)
	var folded: Vector3 = arm.shoulder + out * FOLDED.x + Vector3.DOWN * FOLDED.y
	arm.tool = at.lerp(folded, smoothstep(0.0, 1.0, arm.fold))
	arm.tool += Vector3(sin(_time * 11.0 + index), sin(_time * 9.0), cos(_time * 10.0 + index)) * SHAKE * _shake


## Turns its three pieces so that its tool is where it has to be.
func _bend(index: int) -> void:
	var arm: Arm = _arms[index]
	var way: Vector3 = arm.tool - arm.shoulder
	var aside: float = Vector2(way.x, way.z).length()
	var far: float = clampf(way.length(), absf(UPPER - FORE) + 0.05, UPPER + FORE - 0.01)
	var lean: float = atan2(aside, -way.y)
	var upper: float = lean + acos(clampf((UPPER * UPPER + far * far - FORE * FORE) / (2.0 * UPPER * far), -1.0, 1.0))
	var fore: float = lean - acos(clampf((FORE * FORE + far * far - UPPER * UPPER) / (2.0 * FORE * far), -1.0, 1.0))
	var turned: Basis = Basis(Vector3.UP, atan2(way.x, way.z))
	var base: Transform3D = Transform3D(turned, arm.shoulder)
	var first: Transform3D = Transform3D(_ship().basis, _ship() * ARMS[0])
	_arm_items[0].set_instance_transform(index, base * first.affine_inverse())
	var bent: Transform3D = base * Transform3D(Basis(Vector3.LEFT, upper), Vector3.ZERO)
	_arm_items[1].set_instance_transform(index, bent * first.affine_inverse())
	var elbow: Transform3D = Transform3D(turned * Basis(Vector3.LEFT, fore), bent * (Vector3.DOWN * UPPER))
	_arm_items[2].set_instance_transform(index, elbow * (first * Transform3D(Basis.IDENTITY, Vector3.DOWN * UPPER)).affine_inverse())


func _place_tug() -> void:
	var tug: MeshInstance3D = _parts[&"tug"]
	tug.visible = _is_moving and _tug_time < TUG_SECONDS
	if tug.visible:
		var way: Vector3 = TUG_WAY[1] - TUG_WAY[0]
		var there: Transform3D = Transform3D(Basis.looking_at(way), TUG_WAY[0] + way * clampf(_tug_time / TUG_SECONDS, 0.0, 1.0))
		tug.transform = there * Transform3D(Basis(Vector3.UP, deg_to_rad(TUG_TURN)), TUG_MODEL).affine_inverse()


## The light of who welds, that moves as it does, and the amber lamps, that go up and down slowly.
func _light() -> void:
	var is_lit: bool = is_welding()
	var is_calm: bool = Settings.data.comfort or Settings.data.reduce_flashes
	var weld: float = (0.8 + (0.0 if is_calm else 0.2 * sin(_time * 9.0))) if is_lit else 0.0
	_glows.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * WELD_SIZE), _arms[_welder].tool + Vector3.UP * 0.12))
	_glows.set_instance_color(0, WELD_COLOR * weld)
	for i: int in 4:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var at: Vector3 = DOOR_LAMPS * Vector3(side, 1.0, 1.0) if i < 2 else Vector3(CRANE_LAMPS.x * side, RAIL_TOP + CRANE_LAMPS.y, trolley.z + CRANE_LAMPS.z)
		_glows.set_instance_transform(i + 1, Transform3D(Basis.from_scale(Vector3.ONE * LAMP_SIZE), at))
		_glows.set_instance_color(i + 1, LAMP_COLOR * (_alarm * (0.55 - 0.45 * cos(_time * LAMP_PACE * TAU))))
	var tool: Vector3 = _arms[_welder].tool
	if tool.is_finite():
		_sparks.position = tool
	else:
		_warn(_tell(_welder))
	var has_sparks: bool = is_lit and not is_calm
	if _sparks.emitting != has_sparks:
		_sparks.emitting = has_sparks


## What came in, to find out from where. Once.
func _warn(what: String) -> void:
	if not _has_warned:
		_has_warned = true
		push_warning("Hangar, not a number: ", what)


## All that the place of a tool comes from.
func _tell(index: int) -> String:
	var arm: Arm = _arms[index]
	return "arm %d, tool %s, from %s, spot %d of %s, ship %s, way %s, work %s, fold %s, shoulder %s, shake %s of %s, time %s" % [index, arm.tool, arm.from,
			arm.spot, _spots[index], _ship(), arm.way, arm.work, arm.fold, arm.shoulder, _shake, _shake_wanted, _time]


static func _ship() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(SHIP_TURN)), SHIP)


static func _fan(index: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -signf(FANS[index].x) * PI / 2.0), FANS[index])


## The same piece of the model in several places.
func _copies(title: StringName, count: int) -> MultiMesh:
	var items: MultiMesh = MultiMesh.new()
	items.transform_format = MultiMesh.TRANSFORM_3D
	items.mesh = _parts[title].mesh
	items.instance_count = count
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = String(title).to_pascal_case()
	node.multimesh = items
	node.layers = Look.LAYER_ROOM
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-30.0, 6.0, -18.0), Vector3(60.0, 15.0, 50.0)) if title == &"fan" else AABB(SHIP + Vector3(-9.0, 5.0, -9.0), Vector3(18.0, 16.0, 18.0))
	add_child(node)
	_parts[title].visible = false
	return items


func _add_glows() -> void:
	var soft: Gradient = Gradient.new()
	soft.offsets = [0.0, 0.14, 0.4, 1.0]
	soft.colors = [Color.WHITE, Color(0.8, 0.8, 0.8), Color(0.16, 0.16, 0.16), Color.BLACK]
	var spot: GradientTexture2D = GradientTexture2D.new()
	spot.gradient = soft
	spot.width = 64
	spot.height = 64
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	var material: StandardMaterial3D = _bright()
	material.albedo_texture = spot
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	var quad: QuadMesh = QuadMesh.new()
	quad.material = material
	_glows = MultiMesh.new()
	_glows.transform_format = MultiMesh.TRANSFORM_3D
	_glows.use_colors = true
	_glows.mesh = quad
	_glows.instance_count = 5
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = "Glows"
	node.multimesh = _glows
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-25.0, 6.0, -35.0), Vector3(50.0, 15.0, 52.0))
	add_child(node)


## What jumps from where it welds, and falls.
func _add_sparks() -> void:
	var way: ParticleProcessMaterial = ParticleProcessMaterial.new()
	way.direction = Vector3.UP
	way.spread = 70.0
	way.initial_velocity_min = 1.2
	way.initial_velocity_max = 3.4
	way.gravity = Vector3.DOWN * 7.0
	way.scale_min = 0.5
	var cool: Gradient = Gradient.new()
	cool.offsets = [0.0, 0.3, 1.0]
	cool.colors = [Color(1.0, 0.95, 0.8), Color(1.0, 0.7, 0.28), Color(0.0, 0.0, 0.0)]
	var ramp: GradientTexture1D = GradientTexture1D.new()
	ramp.gradient = cool
	way.color_ramp = ramp
	var spark: QuadMesh = QuadMesh.new()
	spark.size = Vector2(0.05, 0.26)
	spark.material = _bright()
	_sparks = GPUParticles3D.new()
	_sparks.name = "Sparks"
	_sparks.amount = 22
	_sparks.lifetime = 0.9
	_sparks.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	_sparks.process_material = way
	_sparks.draw_pass_1 = spark
	_sparks.emitting = false
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sparks.visibility_aabb = AABB(Vector3(-3.0, -4.0, -3.0), Vector3(6.0, 7.0, 6.0))
	add_child(_sparks)


static func _bright() -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.vertex_color_use_as_albedo = true
	material.disable_fog = true
	material.disable_receive_shadows = true
	return material
