class_name PlayerModel
extends Node3D
## What is seen of the character: the robot, how it moves and what its glove shines.
## It only follows: Player tells it on every tick what happens, and nothing waits for it.
## The legs go where the robot goes, at the pace of the floor, and the waist, the arm
## and the head turn to where the player looks.

## Its skeleton and its animations, and what it keeps of the model that came with them.
const SCENE: PackedScene = preload("res://assets/godot_tps_demo/player.glb")
const CORE: Mesh = preload("res://assets/godot_tps_demo/characters/vega_core.res")
const SKIN: Skin = preload("res://assets/godot_tps_demo/characters/vega_skin.res")
## All that covers it. See tools/build_characters.py.
const ARMOUR: Mesh = preload("res://assets/vortice/characters/vega.res")
const SHADOW: Mesh = preload("res://assets/vortice/characters/vega_shadow.res")
const SCALE: float = 0.8
const SKELETON: String = "Robot_Skeleton/Skeleton3D"
const HURT_COLOR: Color = Color(1.0, 0.1, 0.06)
## A blow turns it red for this long, the first part of it whole.
const BURN_SECONDS: float = 0.5
const BURN_HOLD: float = 0.16
const HURT_SHINE: float = 0.8
## How far a blow moves the robot, in metres.
const HURT_PUSH: float = 0.4
## It takes a few frames to bend all the way, also from one side to the other.
const FLINCH_RATE: float = 14.0
## Half the triangles at the distance of the camera of the game, where nobody can tell.
const LOD_BIAS: float = 0.5

## The light of the glove only reaches the robot: each object takes eight lights at most
## on Mobile, and the debris needs them for the blasts.
const LAYER_GLOVE: int = 1 << 3

const CALM_COLOR: Color = Color(0.12, 0.72, 1.0)
const LOADED_COLOR: Color = Color(0.5, 0.22, 1.0)
const FULL_COLOR: Color = Color(1.0, 0.35, 0.95)
const WARNING_COLOR: Color = Color(1.0, 0.92, 1.0)
## Of the warning, per second, at the start and right before the burst.
const WARNING_PACE: Vector2 = Vector2(1.5, 2.7)

## Metres that the robot moves in each turn of the cycle, as they were animated.
const WALK_STRIDE: float = 1.4
const RUN_STRIDE: float = 2.13
const WALK_SPEED: float = 1.2
const RUN_SPEED: float = 3.4
## At full speed the steps are this much longer, or the legs would have to be a blur.
const LONGEST_STEP: float = 1.6
const SPRINT_SPEED: float = 9.0
## Below this speed it stands.
const STILL_SPEED: float = 0.35

const TURN_RATE: float = 15.0
const AIM_RATE: float = 18.0
const BLEND_RATE: float = 12.0
## The arm stays up for this long after a launch.
const LAUNCH_AIM_SECONDS: float = 0.6
## When aiming, from this angle on the legs run backwards instead. Two values, so that
## it does not hesitate.
const BACKWARDS_ANGLE: Vector2 = Vector2(1.95, 1.15)
## Without aiming any more, it still runs backwards for this long: between shots.
const BACKWARDS_SECONDS: float = 3.0
## No part of it turns faster than this, in rad/s: the whole body, the waist and the neck.
const FASTEST_TURN: float = 9.0
const WAIST_RATE: float = 8.0
const NECK_RATE: float = 9.0
const KICK_RATE: float = 15.0
## How far the waist and the neck reach.
const WAIST_REACH: float = 1.9
const NECK_REACH: float = 1.1
## Standing, the waist turns this far before the feet follow.
const STANDING_TWIST: float = 0.7
const FEET_TURN_SPEED: float = 7.0

## Of the light of the glove as the overload comes.
const DANGER_COLOR: Color = Color(1.0, 0.35, 0.12)
## Of the petals of the glove, over how open they are: near the overload, and when it launches.
const PETAL_SHAKE: float = 0.08
const PETAL_KICK: float = 0.4
## With less of its health than the second its lines turn red, whole at the first.
const LOW_HEALTH: Vector2 = Vector2(0.25, 0.42)
## The lines beat slowly then: times per second, and how much of their light.
const LOW_BEAT: Vector2 = Vector2(0.8, 0.35)
const HEALTH_RATE: float = 5.0
## Of its eyes: how open they are when it aims and when it is hurt, and the seconds between
## two blinks and of each one.
const EYES_AIMING: float = 0.68
const EYES_HURT: float = 0.3
const BLINK_EVERY: Vector2 = Vector2(2.4, 6.0)
const BLINK_SECONDS: float = 0.16

# Of the animation tree.
const STAND: StringName = &"parameters/stand/blend_amount"
const ARM: StringName = &"parameters/arm/blend_amount"
const ARMED: StringName = &"parameters/armed/blend_amount"
const FALL: StringName = &"parameters/fall/blend_amount"
const WALK_AT: StringName = &"parameters/walk_at/seek_request"
const RUN_AT: StringName = &"parameters/run_at/seek_request"
const MOVE: StringName = &"parameters/move/blend_amount"
const GROUND: StringName = &"parameters/ground/blend_amount"
const HURT_REQUEST: StringName = &"parameters/hurt/request"
const HURT_ACTIVE: StringName = &"parameters/hurt/active"

var has_glove: bool = true:
	set(value):
		has_glove = value
		_glove.visible = value
		_pose.bareness = 0.0 if value else 1.0

## From 0 to 1, of what the glove can hold, and of the time left to burst.
var load_ratio: float = 0.0
var overload: float = 0.0
## What its lines tell, from 0 to 1.
var health: float = 1.0

var _robot: Node3D
var _tree: AnimationTree = AnimationTree.new()
var _pose: Pose = Pose.new()
var _glove: Gauntlet = Gauntlet.new()
var _light: OmniLight3D = OmniLight3D.new()
## Of its armour: its own, as its lines change.
var _armour: ShaderMaterial
var _lamps: Array[StandardMaterial3D] = []
var _lamp_energies: Array[float] = []
var _lamp_colors: Array[Color] = []
var _lamp_albedos: Array[Color] = []

var _look_yaw: float = 0.0
var _look_pitch: float = 0.0
var _speed: float = 0.0
## 1 or -1: which way the cycle of the legs goes.
var _way: float = 1.0
var _is_absorbing: bool = false
var _is_stepping: bool = false
var _turn_speed: float = 0.0
## Since it aimed for the last time.
var _calm_time: float = INF
## From where the legs point to where the player looks. It can pass half a turn, so that
## it does not jump to the other side.
var _twist: float = 0.0
var _aim_time: float = 0.0

## What is shown now, always on its way to the values above.
var _aim: float = 0.0
var _charge: float = 0.0
var _move: float = 0.0
var _run: float = 0.0
var _cycle: float = 0.0
## Of a launch. The body goes after it, as it cannot jump in a frame.
var _kick: float = 0.0
var _shown_load: float = 0.0
var _pulse: float = 0.0
var _hurt: float = 0.0
## Which way the last blow pushes, in the space of the skeleton.
var _push: Vector3 = Vector3.ZERO
## Seconds since it started to burn.
var _burn_time: float = BURN_SECONDS
var _dying: float = 0.0
var _shown_health: float = 1.0
var _beat: float = 0.0
var _eyes: float = 1.0
var _blink_time: float = BLINK_EVERY.x
## Of its own: what is only seen must not change what the game draws lots for.
var _whim: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	var robot: Node3D = SCENE.instantiate()
	_robot = robot
	robot.name = "Robot"
	robot.scale = Vector3.ONE * SCALE
	# The model looks at +Z.
	robot.rotation.y = PI
	add_child(robot)
	var skeleton: Skeleton3D = robot.get_node(SKELETON)
	_dress(skeleton)
	_build_tree(robot)
	skeleton.add_child(_pose)
	_add_glove(skeleton)


## Once per tick. velocity: the real one. is_absorbing: with the glove working.
func follow(velocity: Vector3, look_yaw: float, look_pitch: float, is_absorbing: bool, delta: float) -> void:
	_look_yaw = look_yaw
	_look_pitch = look_pitch
	_is_absorbing = is_absorbing and has_glove
	_aim_time = maxf(_aim_time - delta, 0.0)
	_calm_time = 0.0 if _is_absorbing or _aim_time > 0.0 else _calm_time + delta
	_speed = Vector2(velocity.x, velocity.z).length()
	var before: float = rotation.y
	if _speed > STILL_SPEED:
		_is_stepping = false
		_face(_heading(velocity), delta)
	else:
		_way = 1.0
		_stand(delta)
	_turn_speed = angle_difference(before, rotation.y) / delta
	var local: Vector3 = velocity * Basis(Vector3.UP, rotation.y) / SPRINT_SPEED
	var smoothing: float = 1.0 - exp(-BLEND_RATE * delta)
	# Leans into the movement, from the waist, as the feet have to stay on the floor, and
	# into the turns.
	_pose.lean = lerpf(_pose.lean, local.z * -0.12, smoothing)
	rotation.x = lerpf(rotation.x, _dying * -0.9, smoothing)
	rotation.z = lerpf(rotation.z, clampf(_turn_speed * _speed * 0.0025, -0.16, 0.16), smoothing)


## Stands looking where the player does, at once, without anything left from before.
func snap(look_yaw: float) -> void:
	_look_yaw = look_yaw
	rotation = Vector3(0.0, look_yaw, 0.0)
	_speed = 0.0
	_way = 1.0
	_is_absorbing = false
	_is_stepping = false
	_turn_speed = 0.0
	_aim_time = 0.0
	_calm_time = INF
	_twist = 0.0
	_aim = 0.0
	_charge = 0.0
	_move = 0.0
	_run = 0.0
	_cycle = 0.0
	_kick = 0.0
	_shown_load = minf(load_ratio, 1.0)
	_shown_health = health
	_pulse = 0.0
	_hurt = 0.0
	_burn_time = BURN_SECONDS
	_robot.position = Vector3.ZERO
	_pose.reset()
	_tree.set(HURT_REQUEST, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)


## Where the light of the glove is, in world space.
func glove_position() -> Vector3:
	return _glove.get_global_transform_interpolated() * Gauntlet.RING_CENTER


func glove_color() -> Color:
	return _glove.glow.emission


func show_launch() -> void:
	if has_glove:
		_aim_time = LAUNCH_AIM_SECONDS
		_kick = 1.0


## Holds the glove up towards where they look, without launching anything.
func show_pointing(seconds: float) -> void:
	if has_glove:
		_aim_time = seconds


## from: where it came from, in world space.
func show_hurt(from: Vector3) -> void:
	_hurt = 1.0
	# It never starts again before it ends, so there are not more than two flashes a second.
	if _burn_time >= BURN_SECONDS:
		_burn_time = 0.0
	var push: Vector3 = (global_position - from) * Vector3(1, 0, 1)
	# In the space of the skeleton, that looks at +Z.
	_push = (push * Basis(Vector3.UP, rotation.y + PI)).normalized()
	# Started again halfway, the animation would jump. The body bends anyway.
	if not _tree.get(HURT_ACTIVE):
		_tree.set(HURT_REQUEST, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## From 0, alive, to 1, gone.
func show_dying(amount: float) -> void:
	_dying = amount
	if amount <= 0.0:
		_hurt = 0.0
		_burn_time = BURN_SECONDS


## How red it is, from 0 to 1, this long after a blow.
static func burn_at(time: float) -> float:
	return 1.0 - smoothstep(BURN_HOLD, BURN_SECONDS, time)


func _process(delta: float) -> void:
	var smoothing: float = 1.0 - exp(-BLEND_RATE * delta)
	_aim = lerpf(_aim, 1.0 if _aims() and _dying <= 0.0 else 0.0, 1.0 - exp(-AIM_RATE * delta))
	_charge = lerpf(_charge, 1.0 if _is_absorbing else 0.0, smoothing)
	_animate_legs(smoothing, delta)
	_tree.set(STAND, _aim)
	_tree.set(ARM, _charge)
	_tree.set(ARMED, _aim)
	_tree.set(FALL, smoothstep(0.0, 0.3, _dying))

	_pose.aim = _aim
	_turn_the_waist(delta)
	_pose.pitch = _look_pitch
	_pose.attention = 1.0 - smoothstep(0.0, 0.2, _dying)
	_pose.spread = _charge
	_pose.tremble = _charge * 0.012 + overload * 0.035
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-11.0 * delta))
	_pose.recoil = move_toward(_pose.recoil, _kick, KICK_RATE * delta)
	_show_blow(delta)
	_shine(smoothing, delta)
	_tell_health(delta)
	_look_alive(delta)


## The waist goes to the aim and the neck does the rest, or all of it without aiming.
func _turn_the_waist(delta: float) -> void:
	_twist += angle_difference(_twist, angle_difference(rotation.y, _look_yaw))
	# Only from well past half a turn it goes around the other way.
	if absf(_twist) > PI * 1.25:
		_twist -= signf(_twist) * TAU
	_pose.twist = _twist
	var waist: float = clampf(_twist, -WAIST_REACH, WAIST_REACH) if _aims() and _dying <= 0.0 else 0.0
	_pose.waist = move_toward(_pose.waist, waist, WAIST_RATE * delta)
	var neck: float = clampf(_twist - _pose.waist, -NECK_REACH, NECK_REACH)
	_pose.neck = move_toward(_pose.neck, neck, NECK_RATE * delta)


func _aims() -> bool:
	return _is_absorbing or _aim_time > 0.0


## It is thrown back and burns for an instant.
func _show_blow(delta: float) -> void:
	_pose.flinch = _pose.flinch.move_toward(_push * _hurt * _hurt, FLINCH_RATE * delta)
	# It is in the space of the robot, which looks the other way.
	_robot.position = Vector3(-_pose.flinch.x, 0.0, -_pose.flinch.z) * HURT_PUSH
	_hurt = move_toward(_hurt, 0.0, delta * 2.2)


## The cycle advances with the metres that the robot moves, so that the feet hold on to
## the floor at any speed.
func _animate_legs(smoothing: float, delta: float) -> void:
	# Standing, the feet take small steps to turn.
	var turning: float = clampf(absf(_turn_speed) / 4.0, 0.0, 1.0) if _is_stepping else 0.0
	var moving: float = smoothstep(STILL_SPEED, WALK_SPEED, _speed)
	_move = lerpf(_move, maxf(moving, turning * 0.7), smoothing)
	_run = lerpf(_run, smoothstep(WALK_SPEED, RUN_SPEED, _speed), smoothing)
	var step: float = lerpf(1.0, LONGEST_STEP, clampf(inverse_lerp(RUN_SPEED, SPRINT_SPEED, _speed), 0.0, 1.0))
	_pose.step = lerpf(_pose.step, step, smoothing)
	var stride: float = lerpf(WALK_STRIDE, RUN_STRIDE, _run) * _pose.step
	_cycle = fposmod(_cycle + (_speed * _way / stride + turning * 1.5) * delta, 1.0)
	_tree.set(WALK_AT, _cycle * 1.25)
	_tree.set(RUN_AT, _cycle * 0.8333)
	_tree.set(MOVE, _run)
	_tree.set(GROUND, _move)


## Where the legs point: where it goes or, aiming, the opposite if that is closer to
## where it aims.
func _heading(velocity: Vector3) -> float:
	var course: float = atan2(-velocity.x, -velocity.z)
	var off_aim: float = absf(angle_difference(_look_yaw, course))
	if off_aim < BACKWARDS_ANGLE.y or _calm_time > BACKWARDS_SECONDS:
		_way = 1.0
	elif off_aim > BACKWARDS_ANGLE.x and _calm_time <= 0.0:
		_way = -1.0
	return course if _way > 0.0 else wrapf(course + PI, -PI, PI)


func _face(yaw: float, delta: float) -> void:
	var turn: float = angle_difference(rotation.y, yaw) * (1.0 - exp(-TURN_RATE * delta))
	rotation.y = wrapf(rotation.y + clampf(turn, -FASTEST_TURN * delta, FASTEST_TURN * delta), -PI, PI)


func _stand(delta: float) -> void:
	var left: float = angle_difference(rotation.y, _look_yaw)
	if absf(left) > STANDING_TWIST:
		_is_stepping = true
	elif absf(left) < 0.05:
		_is_stepping = false
	if _is_stepping:
		rotation.y = wrapf(rotation.y + clampf(left * 0.2, -FEET_TURN_SPEED * delta, FEET_TURN_SPEED * delta), -PI, PI)


## The glove tells the load, from cyan to violet to pink, and beats before it bursts.
func _shine(smoothing: float, delta: float) -> void:
	_shown_load = lerpf(_shown_load, minf(load_ratio, 1.0), smoothing)
	var color: Color = CALM_COLOR.lerp(LOADED_COLOR, minf(_shown_load * 2.0, 1.0)) \
			.lerp(FULL_COLOR, maxf(_shown_load * 2.0 - 1.0, 0.0))
	var energy: float = 1.4 + _shown_load * 2.0 + _charge * 0.8 + _pose.recoil * 2.0
	if overload > 0.0:
		_pulse += delta * lerpf(WARNING_PACE.x, WARNING_PACE.y, overload)
		# Without flashes, it just stays white.
		var beat: float = 0.7 if Settings.data.reduce_flashes else 0.5 - 0.5 * cos(_pulse * TAU)
		color = color.lerp(WARNING_COLOR, beat)
		energy += beat * 3.5
	else:
		_pulse = 0.0
	_glove.glow.emission = color
	_glove.glow.emission_energy_multiplier = energy
	var shake: float = 0.0 if Settings.data.reduce_flashes else overload * PETAL_SHAKE * sin(_pulse * TAU)
	_glove.show_load(_shown_load, minf(overload, 1.0), shake + _pose.recoil * PETAL_KICK, delta)
	_light.light_color = color.lerp(DANGER_COLOR, minf(overload, 1.0))
	_light.light_energy = (energy - 1.0) * 0.5
	# A hit makes its lamps fail for a moment, and they go out with it.
	var fault: float = maxf(_hurt * 0.8, smoothstep(0.1, 0.5, _dying))
	_burn_time = minf(_burn_time + delta, BURN_SECONDS)
	var burn: float = burn_at(_burn_time)
	# With reduced flashes the surface turns red, but it does not shine.
	var shine: float = 0.0 if Settings.data.reduce_flashes else burn * HURT_SHINE
	for i: int in _lamps.size():
		var power: float = _lamp_energies[i] * (1.0 - fault * 0.92)
		_lamps[i].emission_energy_multiplier = power
		# The whole surface burns, at the same strength whatever its lamps do.
		_lamps[i].emission = _lamp_colors[i] + HURT_COLOR * (shine / power)
		# Over its white, more light would only look pink.
		_lamps[i].albedo_color = _lamp_albedos[i].lerp(HURT_COLOR, burn * 0.9)
	_armour.set_shader_parameter(&"power", 1.0 - fault * 0.92)
	_armour.set_shader_parameter(&"burn", burn)
	_armour.set_shader_parameter(&"shine", shine * 0.4)


## Its lines go out from the feet up, and those that are left turn red when they are few.
func _tell_health(delta: float) -> void:
	_shown_health = lerpf(_shown_health, health, 1.0 - exp(-HEALTH_RATE * delta))
	var need: float = 1.0 - smoothstep(LOW_HEALTH.x, LOW_HEALTH.y, _shown_health)
	_beat = fposmod(_beat + delta * LOW_BEAT.x, 1.0) if need > 0.0 and not Settings.data.reduce_flashes else 0.0
	var dimmed: float = need * LOW_BEAT.y * (0.5 - 0.5 * cos(_beat * TAU))
	_armour.set_shader_parameter(&"health", _shown_health)
	_armour.set_shader_parameter(&"need", need * (1.0 - dimmed))


## It blinks, and it narrows its eyes to aim and when something hurts.
func _look_alive(delta: float) -> void:
	_blink_time -= delta
	if _blink_time <= -BLINK_SECONDS:
		_blink_time = _whim.randf_range(BLINK_EVERY.x, BLINK_EVERY.y)
	var open: float = lerpf(1.0, EYES_AIMING, _aim)
	open = lerpf(open, EYES_HURT, clampf(_hurt * 1.5, 0.0, 1.0))
	if _blink_time < 0.0:
		open *= absf(1.0 + 2.0 * _blink_time / BLINK_SECONDS)
	_eyes = lerpf(_eyes, open, 1.0 - exp(-30.0 * delta))
	_armour.set_shader_parameter(&"eyes", _eyes)


## Takes off what the robot of the demo wore: only its joints and its hands stay.
func _dress(skeleton: Skeleton3D) -> void:
	for part: Node in skeleton.get_children():
		if part is MeshInstance3D:
			part.free()
	# Materials of its own, because its lamps change.
	var core: StandardMaterial3D = CORE.surface_get_material(0).duplicate()
	_lamps.append(core)
	_lamp_energies.append(core.emission_energy_multiplier)
	_lamp_colors.append(core.emission)
	_lamp_albedos.append(core.albedo_color)
	_armour = ARMOUR.surface_get_material(0).duplicate()
	_add_part(skeleton, CORE, core)
	_add_part(skeleton, ARMOUR, _armour)
	_add_part(skeleton, SHADOW, null).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _add_part(skeleton: Skeleton3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.lod_bias = LOD_BIAS
	part.layers |= LAYER_GLOVE
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skeleton.add_child(part)
	part.skin = SKIN
	part.skeleton = ^".."
	return part


func _add_glove(skeleton: Skeleton3D) -> void:
	var arm: BoneAttachment3D = BoneAttachment3D.new()
	arm.bone_name = "forearm.R"
	skeleton.add_child(arm)
	arm.add_child(_glove)
	_light.omni_range = 2.4
	_light.light_cull_mask = LAYER_GLOVE
	_light.light_specular = 0.4
	_glove.add_child(_light)


func _build_tree(robot: Node3D) -> void:
	var player: AnimationPlayer = robot.get_node("AnimationPlayer")
	var graph: AnimationNodeBlendTree = AnimationNodeBlendTree.new()
	for node: Array in [
		[&"idle", "Idle-cycle"], [&"combat", "Idlecombat-cycle"], [&"walk", "walking_nogun-cycle"],
		[&"run", "running_nogun-cycle"], [&"point", "AIM-Center"], [&"charging", "Cannon_Charge-cycle"],
		[&"flinch", "flinch2"], [&"falling", "jump_4_falling-cycle"],
	] as Array[Array]:
		var clip: AnimationNodeAnimation = AnimationNodeAnimation.new()
		clip.animation = node[1]
		graph.add_node(node[0], clip)
	var skeleton: Skeleton3D = robot.get_node(SKELETON)
	var arm: Array[NodePath] = _paths_under(skeleton, "shoulder.R")
	arm.append(NodePath("%s:headcore" % SKELETON))
	_mix(graph, &"stand", &"idle", &"combat")
	for clip: StringName in [&"walk", &"run"] as Array[StringName]:
		var at: StringName = "%s_at" % clip
		graph.add_node(at, AnimationNodeTimeSeek.new())
		graph.connect_node(at, 0, clip)
	_mix(graph, &"move", &"walk_at", &"run_at")
	_mix(graph, &"ground", &"stand", &"move")
	_mix(graph, &"arm", &"point", &"charging")
	_mix(graph, &"armed", &"ground", &"arm", arm)
	var hurt: AnimationNodeOneShot = AnimationNodeOneShot.new()
	hurt.fadein_time = 0.1
	hurt.fadeout_time = 0.2
	# The legs keep on running.
	hurt.filter_enabled = true
	for path: NodePath in _paths_under(skeleton, "spine1"):
		hurt.set_filter_path(path, true)
	graph.add_node(&"hurt", hurt)
	graph.connect_node(&"hurt", 0, &"armed")
	graph.connect_node(&"hurt", 1, &"flinch")
	_mix(graph, &"fall", &"hurt", &"falling")
	graph.connect_node(&"output", 0, &"fall")
	_tree.tree_root = graph
	robot.add_child(_tree)
	_tree.anim_player = NodePath("../AnimationPlayer")
	_tree.root_node = NodePath("..")
	# The cycles move forward by themselves. Here it is the game that moves.
	_tree.root_motion_track = NodePath("%s:root" % SKELETON)
	player.active = false
	_tree.active = true


## Adds a mix of two nodes, only for some bones if there is a filter.
func _mix(graph: AnimationNodeBlendTree, title: StringName, from: StringName, to: StringName,
		filter: Array[NodePath] = []) -> void:
	var blend: AnimationNodeBlend2 = AnimationNodeBlend2.new()
	blend.filter_enabled = not filter.is_empty()
	for path: NodePath in filter:
		blend.set_filter_path(path, true)
	graph.add_node(title, blend)
	graph.connect_node(title, 0, from)
	graph.connect_node(title, 1, to)


func _paths_under(skeleton: Skeleton3D, bone: String) -> Array[NodePath]:
	var paths: Array[NodePath] = []
	var pending: PackedInt32Array = [skeleton.find_bone(bone)]
	while not pending.is_empty():
		var index: int = pending[-1]
		pending.resize(pending.size() - 1)
		paths.append(NodePath("%s:%s" % [SKELETON, skeleton.get_bone_name(index)]))
		pending.append_array(skeleton.get_bone_children(index))
	return paths


## What the animations do not know: longer steps, the waist and the head towards where
## the player looks, the arm exactly on the aim, and the blows. In the space of the
## skeleton, that looks at +Z with its right hand at -X.
class Pose extends SkeletonModifier3D:
	## The middle of the swing of the legs when running.
	const SWING_CENTER: float = -0.12
	## Width of the forearm inside the glove, and without it.
	const ARMOUR: float = 0.85
	const BARE: float = 0.5
	const SPREAD: Vector2 = Vector2(0.55, 0.3)

	var step: float = 1.0
	var aim: float = 0.0
	## From where the legs point to where the player looks.
	var twist: float = 0.0
	## What the waist and the neck do of it.
	var waist: float = 0.0
	var neck: float = 0.0
	var pitch: float = 0.0
	## Forward.
	var lean: float = 0.0
	## How much the head follows the look.
	var attention: float = 1.0
	## While it absorbs, the arm opens to the side, or the body would hide it.
	var spread: float = 0.0
	var recoil: float = 0.0
	var tremble: float = 0.0
	## Which way a blow bends it, and how much, from 0 to 1.
	var flinch: Vector3 = Vector3.ZERO

	## The arm without the glove, from 0 to 1: thin and bare.
	var bareness: float = 0.0

	var _skeleton: Skeleton3D
	## Thigh, foot and toe.
	var _legs: Array[Vector3i] = []
	var _spine: Array[int] = []
	var _hips: int = -1
	var _neck: int = -1
	var _upper_arm: int = -1
	var _forearm: int = -1
	var _hand: int = -1
	var _cannon: int = -1
	var _time: float = 0.0


	func reset() -> void:
		step = 1.0
		waist = 0.0
		neck = 0.0
		lean = 0.0
		recoil = 0.0
		flinch = Vector3.ZERO


	func _process_modification_with_delta(delta: float) -> void:
		if _skeleton == null:
			_find_the_bones()
		_time += delta
		_stretch_steps()
		_turn(_spine[0], Basis(Vector3.RIGHT, lean))
		for bone: int in _spine:
			_turn(bone, Basis(Vector3.UP, waist / _spine.size()))
		var force: float = flinch.length()
		if force > 0.001:
			_turn(_spine[0], Basis(Vector3.UP.cross(flinch / force), 0.95 * force))
		if recoil > 0.01:
			_turn(_spine[2], Basis(Vector3.UP, -0.3 * recoil))
		_aim_arm()
		_thin_the_forearm()
		_turn(_neck, Basis(Vector3.UP, neck * attention)
				* Basis(Basis(Vector3.UP, waist) * Vector3.RIGHT, -pitch * 0.55 * attention))


	func _aim_arm() -> void:
		if aim < 0.01:
			return
		var shake: Vector3 = Vector3(sin(_time * 61.0), sin(_time * 47.0), 0.0) * tremble
		var wanted: Vector3 = Basis(Vector3.UP, twist - SPREAD.x * spread + shake.x) \
				* Basis(Vector3.RIGHT, -pitch - SPREAD.y * spread - recoil * 0.5 + shake.y) * Vector3.BACK
		var shoulder: Vector3 = _at(_upper_arm)
		var now: Vector3 = (_at(_cannon) - shoulder).normalized()
		_turn(_upper_arm, Basis(Quaternion.IDENTITY.slerp(Quaternion(now, wanted), aim)))


	## Its armour belongs to the glove. The hand keeps its size.
	func _thin_the_forearm() -> void:
		var hand: Transform3D = _skeleton.get_bone_global_pose(_hand)
		var arm: Transform3D = _skeleton.get_bone_global_pose(_forearm)
		var width: float = lerpf(ARMOUR, BARE, bareness)
		arm.basis = arm.basis.scaled_local(Vector3(width, 1.0, width))
		_skeleton.set_bone_global_pose(_forearm, arm)
		_skeleton.set_bone_global_pose(_hand, hand)


	func _stretch_steps() -> void:
		if step < 1.01:
			return
		var before: float = minf(_at(_legs[0].z).y, _at(_legs[1].z).y)
		for leg: Vector3i in _legs:
			var line: Vector3 = _at(leg.y) - _at(leg.x)
			var more: float = (atan2(line.z, -line.y) - SWING_CENTER) * (step - 1.0)
			_turn(leg.x, Basis(Vector3.RIGHT, -more))
			_turn(leg.y, Basis(Vector3.RIGHT, more * 0.6))
		# Longer steps reach less far down.
		var lowered: Transform3D = _skeleton.get_bone_global_pose(_hips)
		lowered.origin.y += before - minf(_at(_legs[0].z).y, _at(_legs[1].z).y)
		_skeleton.set_bone_global_pose(_hips, lowered)


	func _find_the_bones() -> void:
		_skeleton = get_skeleton()
		for side: String in ["L", "R"] as Array[String]:
			_legs.append(Vector3i(_skeleton.find_bone("thigh." + side), _skeleton.find_bone("foot." + side),
					_skeleton.find_bone("toe." + side)))
		for bone: String in ["spine1", "spine2", "chest"] as Array[String]:
			_spine.append(_skeleton.find_bone(bone))
		_hips = _skeleton.find_bone("hips")
		_neck = _skeleton.find_bone("neck.001")
		_upper_arm = _skeleton.find_bone("upper_arm.R")
		_forearm = _skeleton.find_bone("forearm.R.003")
		_hand = _skeleton.find_bone("hand.R")
		_cannon = _skeleton.find_bone("cannon.R")


	func _at(bone: int) -> Vector3:
		return _skeleton.get_bone_global_pose(bone).origin


	## Turns a bone, and what hangs from it, around its own origin.
	func _turn(bone: int, by: Basis) -> void:
		var pose: Transform3D = _skeleton.get_bone_global_pose(bone)
		pose.basis = by * pose.basis
		_skeleton.set_bone_global_pose(bone, pose)
