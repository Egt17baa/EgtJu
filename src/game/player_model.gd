class_name PlayerModel
extends Node3D
## What is seen of the character: the robot, how it moves and what its glove shines.
## It only follows: Player tells it on every tick what happens, and nothing waits for it.
## The legs go where the robot goes, at the pace of the floor, and the waist, the arm
## and the head turn to where the player looks.

const SCENE: PackedScene = preload("res://assets/godot_tps_demo/player.glb")
const SCALE: float = 0.8
const SKELETON: String = "Robot_Skeleton/Skeleton3D"
const HURT_COLOR: Color = Color(1.0, 0.1, 0.06)
## A blow turns it red for this long, the first part of it whole.
const BURN_SECONDS: float = 0.5
const BURN_HOLD: float = 0.16
const HURT_SHINE: float = 0.8
## How far a blow moves the robot, in metres.
const HURT_PUSH: float = 0.28
## Half the triangles at the distance of the camera of the game, where nobody can tell.
const LOD_BIAS: float = 0.5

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
const BACKWARDS_ANGLE: Vector2 = Vector2(1.75, 1.4)
## Standing, the waist turns this far before the feet follow.
const STANDING_TWIST: float = 0.7
const FEET_TURN_SPEED: float = 7.0

var has_glove: bool = true:
	set(value):
		has_glove = value
		_cuff.visible = value
		_light.visible = value

## From 0 to 1, of what the glove can hold, and of the time left to burst.
var load_ratio: float = 0.0
var overload: float = 0.0

var _robot: Node3D
var _tree: AnimationTree = AnimationTree.new()
var _pose: Pose = Pose.new()
var _cuff: MeshInstance3D = MeshInstance3D.new()
var _cuff_material: StandardMaterial3D = StandardMaterial3D.new()
var _light: OmniLight3D = OmniLight3D.new()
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
var _aim_time: float = 0.0

## What is shown now, always on its way to the values above.
var _aim: float = 0.0
var _charge: float = 0.0
var _move: float = 0.0
var _run: float = 0.0
var _cycle: float = 0.0
var _shown_load: float = 0.0
var _pulse: float = 0.0
var _hurt: float = 0.0
## Seconds since it started to burn.
var _burn_time: float = BURN_SECONDS
var _dying: float = 0.0


func _init() -> void:
	var robot: Node3D = SCENE.instantiate()
	_robot = robot
	robot.name = "Robot"
	robot.scale = Vector3.ONE * SCALE
	# The model looks at +Z.
	robot.rotation.y = PI
	add_child(robot)
	_own_the_lamps(robot)
	_build_tree(robot)
	var skeleton: Skeleton3D = robot.get_node(SKELETON)
	skeleton.add_child(_pose)
	_add_glove(skeleton)


## Once per tick. velocity: the real one. is_absorbing: with the glove working.
func follow(velocity: Vector3, look_yaw: float, look_pitch: float, is_absorbing: bool, delta: float) -> void:
	_look_yaw = look_yaw
	_look_pitch = look_pitch
	_is_absorbing = is_absorbing and has_glove
	_aim_time = maxf(_aim_time - delta, 0.0)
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


## Looks where the player does, at once.
func snap(look_yaw: float) -> void:
	_look_yaw = look_yaw
	rotation = Vector3(0.0, look_yaw, 0.0)
	_is_stepping = false


func show_launch() -> void:
	if has_glove:
		_aim_time = LAUNCH_AIM_SECONDS
		_pose.recoil = 1.0


## from: where it came from, in world space.
func show_hurt(from: Vector3) -> void:
	_hurt = 1.0
	# It never starts again before it ends, so there are not more than two flashes a second.
	if _burn_time >= BURN_SECONDS:
		_burn_time = 0.0
	var push: Vector3 = (global_position - from) * Vector3(1, 0, 1)
	# In the space of the skeleton, that looks at +Z.
	_pose.push = (push * Basis(Vector3.UP, rotation.y + PI)).normalized()
	_tree.set("parameters/hurt/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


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
	var aims: bool = _is_absorbing or _aim_time > 0.0
	_aim = lerpf(_aim, 1.0 if aims and _dying <= 0.0 else 0.0, 1.0 - exp(-AIM_RATE * delta))
	_charge = lerpf(_charge, 1.0 if _is_absorbing else 0.0, smoothing)
	_animate_legs(smoothing, delta)
	_tree.set("parameters/stand/blend_amount", _aim)
	_tree.set("parameters/arm/blend_amount", _charge)
	_tree.set("parameters/armed/blend_amount", _aim)
	_tree.set("parameters/fall/blend_amount", smoothstep(0.0, 0.3, _dying))

	_pose.aim = _aim
	_pose.twist = angle_difference(rotation.y, _look_yaw)
	_pose.pitch = _look_pitch
	_pose.attention = 1.0 - smoothstep(0.0, 0.2, _dying)
	_pose.spread = _charge
	_pose.tremble = _charge * 0.012 + overload * 0.035
	_pose.recoil = lerpf(_pose.recoil, 0.0, 1.0 - exp(-11.0 * delta))
	_pose.hurt = _hurt
	_show_blow(delta)
	_shine(smoothing, delta)


## It is thrown back and burns for an instant.
func _show_blow(delta: float) -> void:
	var force: float = _hurt * _hurt
	# The push is in the space of the robot, which looks the other way.
	_robot.position = Vector3(-_pose.push.x, 0.0, -_pose.push.z) * HURT_PUSH * force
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
	_tree.set("parameters/walk_at/seek_request", _cycle * 1.25)
	_tree.set("parameters/run_at/seek_request", _cycle * 0.8333)
	_tree.set("parameters/move/blend_amount", _run)
	_tree.set("parameters/ground/blend_amount", _move)


## Where the legs point: where it goes or, aiming, the opposite if that is closer to
## where it aims.
func _heading(velocity: Vector3) -> float:
	var course: float = atan2(-velocity.x, -velocity.z)
	var off_aim: float = absf(angle_difference(_look_yaw, course))
	var aims: bool = _is_absorbing or _aim_time > 0.0
	if not aims:
		_way = 1.0
	elif off_aim > BACKWARDS_ANGLE.x:
		_way = -1.0
	elif off_aim < BACKWARDS_ANGLE.y:
		_way = 1.0
	return course if _way > 0.0 else wrapf(course + PI, -PI, PI)


func _face(yaw: float, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-TURN_RATE * delta))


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
	_cuff_material.emission = color
	_cuff_material.emission_energy_multiplier = energy
	_light.light_color = color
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


## Materials of its own, because its lamps change.
func _own_the_lamps(robot: Node3D) -> void:
	var copies: Dictionary[Material, StandardMaterial3D] = {}
	for node: Node in robot.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		part.lod_bias = LOD_BIAS
		for surface: int in part.mesh.get_surface_count():
			var shared: Material = part.mesh.surface_get_material(surface)
			if not copies.has(shared):
				copies[shared] = shared.duplicate()
				_lamps.append(copies[shared])
				_lamp_energies.append(copies[shared].emission_energy_multiplier)
				_lamp_colors.append(copies[shared].emission)
				_lamp_albedos.append(copies[shared].albedo_color)
			part.set_surface_override_material(surface, copies[shared])


func _add_glove(skeleton: Skeleton3D) -> void:
	_cuff_material.albedo_color = Color.BLACK
	_cuff_material.emission_enabled = true
	var tool: SurfaceTool = SurfaceTool.new()
	for ring: Vector2 in [Vector2(0.02, 0.105), Vector2(0.07, 0.112), Vector2(0.12, 0.105)] as Array[Vector2]:
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = ring.y
		torus.outer_radius = ring.y + 0.022
		torus.rings = 20
		torus.ring_segments = 5
		tool.append_from(torus, 0, Transform3D(Basis.IDENTITY, Vector3.UP * ring.x))
	_cuff.mesh = tool.commit()
	_cuff.material_override = _cuff_material
	_cuff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var arm: BoneAttachment3D = BoneAttachment3D.new()
	arm.bone_name = "forearm.R.003"
	skeleton.add_child(arm)
	arm.add_child(_cuff)
	_light.omni_range = 2.4
	_light.position = Vector3(0, 0.45, 0)
	_light.light_cull_mask = Look.LAYER_MOVING
	_light.light_specular = 0.4
	arm.add_child(_light)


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
	hurt.fadein_time = 0.04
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
	const LEGS: Array[Array] = [["thigh.L", "foot.L", "toe.L"], ["thigh.R", "foot.R", "toe.R"]]
	const SPINE: Array[String] = ["spine1", "spine2", "chest"]
	## The middle of the swing of the legs when running.
	const SWING_CENTER: float = -0.12
	const HEAD_REACH: float = 1.1
	const SPREAD: Vector2 = Vector2(0.55, 0.3)

	var step: float = 1.0
	var aim: float = 0.0
	## From where the legs point to where the player looks.
	var twist: float = 0.0
	var pitch: float = 0.0
	## Forward.
	var lean: float = 0.0
	## How much the head follows the look.
	var attention: float = 1.0
	## While it absorbs, the arm opens to the side, or the body would hide it.
	var spread: float = 0.0
	var recoil: float = 0.0
	var tremble: float = 0.0
	var hurt: float = 0.0
	## Which way the blow pushes.
	var push: Vector3 = Vector3.BACK

	var _skeleton: Skeleton3D
	var _time: float = 0.0


	func _process_modification_with_delta(delta: float) -> void:
		_skeleton = get_skeleton()
		_time += delta
		_stretch_steps()
		_turn("spine1", Basis(Vector3.RIGHT, lean))
		var turned: float = twist * aim
		for bone: String in SPINE:
			_turn(bone, Basis(Vector3.UP, turned / SPINE.size()))
		if hurt > 0.0:
			var axis: Vector3 = Vector3.UP.cross(push)
			if axis.is_normalized():
				_turn("spine1", Basis(axis, 0.95 * hurt * hurt))
		if recoil > 0.01:
			_turn("chest", Basis(Vector3.UP, -0.3 * recoil))
		_aim_arm()
		var side: float = clampf(clampf(twist, -PI * 0.75, PI * 0.75) - turned, -HEAD_REACH, HEAD_REACH) * attention
		_turn("neck.001", Basis(Vector3.UP, side)
				* Basis(Basis(Vector3.UP, turned) * Vector3.RIGHT, -pitch * 0.55 * attention))


	func _aim_arm() -> void:
		if aim < 0.01:
			return
		var shake: Vector3 = Vector3(sin(_time * 61.0), sin(_time * 47.0), 0.0) * tremble
		var wanted: Vector3 = Basis(Vector3.UP, twist - SPREAD.x * spread + shake.x) \
				* Basis(Vector3.RIGHT, -pitch - SPREAD.y * spread - recoil * 0.5 + shake.y) * Vector3.BACK
		var shoulder: Vector3 = _at("upper_arm.R")
		var now: Vector3 = (_at("cannon.R") - shoulder).normalized()
		_turn("upper_arm.R", Basis(Quaternion.IDENTITY.slerp(Quaternion(now, wanted), aim)))


	func _stretch_steps() -> void:
		if step < 1.01:
			return
		var before: float = minf(_at("toe.L").y, _at("toe.R").y)
		for leg: Array in LEGS:
			var line: Vector3 = _at(leg[1] as String) - _at(leg[0] as String)
			var more: float = (atan2(line.z, -line.y) - SWING_CENTER) * (step - 1.0)
			_turn(leg[0] as String, Basis(Vector3.RIGHT, -more))
			_turn(leg[1] as String, Basis(Vector3.RIGHT, more * 0.6))
		# Longer steps reach less far down.
		var hips: int = _skeleton.find_bone("hips")
		var lowered: Transform3D = _skeleton.get_bone_global_pose(hips)
		lowered.origin.y += before - minf(_at("toe.L").y, _at("toe.R").y)
		_skeleton.set_bone_global_pose(hips, lowered)


	func _at(bone: String) -> Vector3:
		return _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin


	## Turns a bone, and what hangs from it, around its own origin.
	func _turn(bone: String, by: Basis) -> void:
		var index: int = _skeleton.find_bone(bone)
		var pose: Transform3D = _skeleton.get_bone_global_pose(index)
		pose.basis = by * pose.basis
		_skeleton.set_bone_global_pose(index, pose)
