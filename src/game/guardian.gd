class_name Guardian
extends Enemy
## The boss: a colossus that holds its post in front of the cage. Its heart, behind plates
## that open like a flower, is the only thing that hurts it for real.
##
## Phase 1: closed. Long bursts, more than anyone can dodge: they ask for a shield. After
## each one its cannons, too hot, have to vent: they are what can be hurt then.
## Phase 2: open. The floor turns red under the player again and again: keep moving.
## Phase 3: closed again. After its greatest attack it has to open to cool down, and that
## is the moment to launch all at once.
##
## Everywhere else its armor takes nearly all of a hit. Standing next to it is no way
## around any of this: it stomps, but never twice in a row, and goes on with the rest.
##
## It never leaves the surroundings of its post, so it cannot get lost. The session keeps
## it before the fight and after its fall, for the story: see stage().

## From 1 to 3. For the voices, the music and the effects.
signal phase_changed(phase: int)
## The heart can be reached, or not any more.
signal opened(is_open: bool)
## Enough hits in a row on the heart have stopped it.
signal staggered(position: Vector3)
## A part of it has come off: which piece, where it was, and how many.
signal torn(piece: StringName, from: Transform3D, count: int)

enum State { STAGED, RISING, RESTING, CHARGING, ATTACKING, CHANGING, VENTING, COOLING, STAGGERED, FALLEN }
enum Attack { VOLLEY, STRIKES, STORM, STOMP }
## What the pose is made of. The angles are in radians.
enum Joint { HIPS_Y, HIPS_PITCH, HIPS_ROLL, CHEST_PITCH, CHEST_ROLL, CHEST_YAW, HEAD_PITCH, HEAD_YAW,
		ARM_L_PITCH, ARM_L_SPREAD, ARM_L_LIFT, ARM_R_PITCH, ARM_R_SPREAD, ARM_R_LIFT, STEP, OPEN, DROOP }

## What each thing that it does strikes with, for guardian.gdshader: its hands, its cannons or its heart.
enum Weapon { HANDS, CANNONS, HEART }

const MESH: Mesh = preload("res://assets/vortice/characters/guardian.res")
const SHADOW: Mesh = preload("res://assets/vortice/characters/guardian_shadow.res")
# Its skeleton, which tools/blender/things/guardian.py follows too. It looks at +Z, with the floor
# at y = 0. Each bone: name, parent and pivot.
const BONES: Array[Array] = [
	["hips", -1, Vector3(0, 2.3, -0.6)],
	["chest", 0, Vector3(0, 3.1, -0.4)],
	["head", 1, Vector3(0, 5.75, 0.4)],
	["arm_l", 1, Vector3(3.0, 4.2, 0.2)],
	["arm_r", 1, Vector3(-3.0, 4.2, 0.2)],
	["leg_l", 0, Vector3(1.75, 2.0, -2.0)],
	["leg_r", 0, Vector3(-1.75, 2.0, -2.0)],
	["cannon_l", 1, Vector3(2.05, 5.6, -0.4)],
	["cannon_r", 1, Vector3(-2.05, 5.6, -0.4)],
	["plate_l", 1, Vector3(2.6, 5.6, 0.1)],
	["plate_r", 1, Vector3(-2.6, 5.6, 0.1)],
	["pack_l", 1, Vector3(1.1, 5.1, -1.6)],
	["pack_r", 1, Vector3(-1.1, 5.1, -1.6)],
]
const CORE: Vector3 = Vector3(0, 4.05, 2.15)
const PETALS: int = 7
## The two on top are the longest: they frame its head.
const PETAL_SCALES: Array[float] = [1.4, 1.2, 1.0, 0.9, 1.0, 1.2, 1.4]
const PETAL_RADIUS: float = 1.0
## Turn of a plate from open to closed.
const PETAL_FOLD: float = PI / 2.0 + 0.42

## What turns, opens or closes on its own, only to be seen: name, parent and pivot. In the skeleton they come after the
## petals.
const LIMBS: Array[Array] = [
	["ring", 1, CORE],
	["hatch_l", 7, Vector3(2.05, 6.25, -0.86)],
	["hatch_r", 8, Vector3(-2.05, 6.25, -0.86)],
	["grip_l", 3, Vector3(3.15, 0.72, 1.12)],
	["grip_r", 4, Vector3(-3.15, 0.72, 1.12)],
]
## How fast the ring of its heart turns, in radians per second, at rest and while it warns. How far the covers of its
## cannons open, and in how long; and how far its fingers close when it raises its arms.
const RING_SPEEDS: Vector2 = Vector2(0.35, 3.2)
const RING_RATE: float = 4.0
const HATCH_ANGLE: float = -1.15
const HATCH_SECONDS: float = 0.3
const GRIP_ANGLE: float = 0.85

const HEALTH: float = 1650.0
## Of its health, in which the second and the third phase start.
const PHASES: Array[float] = [0.8, 0.3]
## Height of its center.
const CENTER: float = 3.4
const CLEARANCE: float = 2.7
## How far from its post it goes, and how fast.
const POST_RADIUS: float = 6.5
const SPEED: float = 2.4
const LIKED_DISTANCE: float = 12.0
const TURN_SPEED: float = 1.1

const MUZZLE: Vector3 = Vector3(0, 0.2, 2.15)
const HEART_RADIUS: float = 1.95
## What each kind of hit counts for. The armor, by phase.
const ARMOR: Array[float] = [0.12, 0.12, 0.04]
const VENT: float = 1.0
const HEART: float = 1.0
const COOLING_HEART: float = 1.8
## Each hit on the heart soon after another counts for this much more.
const SALVO_BONUS: float = 0.08
const SALVO_MOST: int = 8
const SALVO_SECONDS: float = 1.3
const STAGGER_DAMAGE: float = 120.0
const STAGGER_SECONDS: float = 2.2
## Until it can be stopped again.
const STAGGER_REST: float = 11.0
const CHANGE_SECONDS: float = 2.6
const COOLING_SECONDS: float = 5.5
const VENTING_SECONDS: float = 3.6
## Of the cannons that vent: where, from their pivot, and how close a hit has to be.
const VENT_PLACE: Vector3 = Vector3(0, 0.25, 1.3)
const VENT_RADIUS: float = 2.0
const VENT_COLOR: Color = Color(0.35, 0.9, 1.0)
const RISE_SECONDS: float = 2.7
const FALL_SECONDS: float = 1.5
## Of its eyes once it has fallen, and how long they take to go out.
const LAST_LIGHT: float = 0.4
const LAST_SECONDS: float = 3.0
const RISE_DEPTH: float = 11.0
## How far behind its place in the story it comes up, and how far it stays: leaning on
## the edge of the pit, as large as the camera can take.
const RISE_BACK: float = 7.5
const RISE_STAY: float = 4.6
const RISE_SUNK: float = 0.9

## How far a shot throws a cannon back, in metres, how fast it returns, and how much it
## turns the chest and bends it.
const RECOIL: float = 0.8
const RECOIL_RATE: float = 6.0
const RECOIL_TURN: float = 0.9
const RECOIL_BEND: float = 0.6
## Any larger, the waves of the storm would not show the gaps between their shots.
const SHOT_WEIGHT: float = 1.3

const VOLLEY_WARNING: float = 1.0
const VOLLEY_INTERVAL: float = 0.15
## Which part of the way ahead of the player each shot of a burst guesses, in turn: who
## runs around it meets the ones of a turn, who runs in a line, the others, and who
## stops, the one that does not guess.
const VOLLEY_LEADS: Array[float] = [1.0, 0.9, 0.0, 1.0, 0.6]
const VOLLEY_TURNS: Array[bool] = [true, false, false, true, true]
const STRIKES_WARNING: float = 0.7
const STRIKE_INTERVAL: float = 0.6
## Time to get out of a red circle.
const STRIKE_SECONDS: float = 1.1
const STRIKE_RADIUS: float = 2.4
const STRIKE_DAMAGE: float = 8.0
const STORM_WARNING: float = 1.5
const STORM_WAVES: int = 4
const STORM_INTERVAL: float = 0.6
const STORM_SHOTS: int = 13
const STORM_ARC: float = 2.5
const STOMP_WARNING: float = 1.1
const STOMP_RADIUS: float = 8.0
const STOMP_DAMAGE: float = 15.0
## Longer than this next to it, and it stomps.
const STOMP_PATIENCE: float = 0.7
## What it does in each phase, over and over, and how long it rests in between.
const ROUTINES: Array[Array] = [
	[Attack.VOLLEY, Attack.VOLLEY, Attack.STRIKES],
	[Attack.STRIKES, Attack.VOLLEY, Attack.STRIKES],
	[Attack.STRIKES, Attack.VOLLEY, Attack.STORM],
]
const RESTS: Array[float] = [2.0, 1.7, 1.2]
const VOLLEY_SHOTS: Array[int] = [8, 5, 8]
const STRIKES: Array[int] = [2, 5, 3]

## What it has lost at the start of each phase, and once it has fallen: the bone that held it, that gives its name to the
## piece that falls.
const LOSSES: Array[Array] = [[], [&"plate_l"], [&"plate_r", &"pack_l"], [&"pack_r"]]
const MARK_SCALE: float = 2.2

## Stiffness of each joint, and how much it swings back.
const STIFFNESS: float = 9.0
const DAMPING: float = 0.75

var phase: int = 1
var state: State = State.STAGED
var is_open: bool = false
## Where it stands guard, on the floor.
var post: Vector3 = Vector3.ZERO
## Where the camera of the story looks for it, on the floor, and from where. The place
## has no room to fight there.
var scene_post: Vector3 = Vector3.ZERO
var scene_eye: Vector3 = Vector3.ZERO

var _state_time: float = 0.0
var _attack: Attack = Attack.VOLLEY
var _turn: int = 0
var _done: int = 0
var _aim: Vector3 = Vector3.ZERO
var _goal: Vector3 = Vector3.ZERO
var _way: PackedVector3Array = []
var _next: int = 0
var _near_time: float = 0.0
## The last thing that it did.
var _has_stomped: bool = false
var _salvo: int = 0
var _salvo_time: float = 0.0
var _salvo_damage: float = 0.0
var _stagger_rest: float = 0.0
var _gait: float = 0.0
var _pace: float = 0.0
var _time: float = 0.0
var _power: float = 1.0
var _core_power: float = 0.0
var _warned_of: float = 0.0
var _vent_heat: float = 0.0
## The light of its eyes: 1, or less as it goes out.
var _life: float = 1.0
var _is_ending: bool = false
var _has_risen: bool = false
var _pose: PackedFloat32Array = []
var _pose_speed: PackedFloat32Array = []
var _pose_goal: PackedFloat32Array = []
var _skeleton: Skeleton3D
var _hit_body: AnimatableBody3D
var _heart: Marker3D = Marker3D.new()
var _shadow: MeshInstance3D
var _vents: Array[MeshInstance3D] = []
## Only what is seen: how far the ring has turned and how fast it does, and how open the covers of its cannons are.
var _ring_angle: float = 0.0
var _ring_speed: float = RING_SPEEDS.x
var _hatch: float = 0.0
## Of each cannon.
var _recoil: Array[float] = [0.0, 0.0]


func _init() -> void:
	max_health = HEALTH
	health = HEALTH
	shot_weight = SHOT_WEIGHT
	for joints: PackedFloat32Array in [_pose, _pose_speed, _pose_goal]:
		joints.resize(Joint.size())


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 0
	collision_mask = 0
	_build_rig()
	_add_body()
	_apply_pose()


static func bone_index(title: StringName) -> int:
	for i: int in BONES.size():
		if BONES[i][0] == title:
			return i
	return BONES.size() + String(title).trim_prefix("petal_").to_int()


## In the order of its skeleton.
static func bone_names() -> Array[StringName]:
	var names: Array[StringName] = []
	for bone: Array in BONES:
		names.append(StringName(bone[0] as String))
	for petal: int in PETALS:
		names.append(StringName("petal_%d" % petal))
	for limb: Array in LIMBS:
		names.append(StringName(limb[0] as String))
	return names


## Where all of it would be, for a piece that was there when it came off: see torn.
static func whole(piece: StringName, from: Transform3D) -> Transform3D:
	return from.translated_local(-_held_at(StringName(piece.trim_prefix("guardian_"))))


## Of a part that it can lose, on its model.
static func _held_at(title: StringName) -> Vector3:
	return _pivot(bone_index(title)) + Vector3(0.5 if title.ends_with("_l") else -0.5, 0.0, 0.0)


## From the heart. Its Y goes along the open plate, and its Z ahead.
static func petal_root(i: int) -> Transform3D:
	# There is one less than would fit: the head is in its place.
	var turned: Basis = Basis(Vector3.BACK, TAU * (i + 1) / (PETALS + 1))
	return Transform3D(turned, turned * Vector3.UP * PETAL_RADIUS)


func aim_node() -> Node3D:
	if state != State.VENTING:
		return _heart
	# The one that the player looks at.
	var eye: Vector3 = player.vortex_center()
	var look: Vector3 = player.aim_direction()
	var is_first: bool = look.angle_to(_vents[0].global_position - eye) < look.angle_to(_vents[1].global_position - eye)
	return _vents[0 if is_first else 1]


## If it is worth launching at it now: something that hurts it is in sight.
func is_exposed() -> bool:
	return is_open or state == State.VENTING


## For the story, out of the fight: &"rising" comes out of the pit; &"standing" waits at
## its post; &"down" has fallen in front of the camera, and speaks; &"ending" goes out.
func stage(pose: StringName) -> void:
	# Only to be seen: whoever walks around it passes by.
	_hit_body.collision_layer &= ~LAYER_BULK
	_stop_charging()
	_stand_at(post if pose == &"standing" else scene_post)
	match pose:
		&"rising":
			_be_whole()
			_has_risen = false
			_enter(State.RISING)
		&"standing":
			_be_whole()
			_enter(State.STAGED)
			_life = 1.0
			_set_goals()
			_settle()
		&"down", &"ending":
			_enter(State.FALLEN)
			_be_torn()
			_turn_towards(scene_eye, INF, 1.0)
			_state_time = FALL_SECONDS
			_is_ending = pose == &"ending"
			_set_goals()
			_settle()
	_act(0.0)


## From here on it is an enemy like the others.
func fight() -> void:
	_hit_body.collision_layer |= LAYER_BULK
	if state == State.RISING:
		_stand_at(post)
	_life = 1.0
	_turn = 0
	_has_stomped = false
	_enter(State.RESTING)


func has_fallen() -> bool:
	return state == State.FALLEN


func _act(delta: float) -> void:
	_state_time += delta
	_time += delta
	_salvo_time -= delta
	_stagger_rest -= delta
	_pace = 0.0
	match state:
		State.RISING:
			_rise()
		State.RESTING:
			_rest(delta)
		State.CHARGING:
			_charge(delta)
		State.ATTACKING:
			_keep_attacking(delta)
		State.CHANGING:
			if _state_time >= CHANGE_SECONDS:
				_enter(State.RESTING)
		State.VENTING:
			if _state_time >= VENTING_SECONDS:
				_enter(State.RESTING)
				_choose_way()
		State.COOLING:
			if _state_time >= COOLING_SECONDS:
				_set_open(false)
				_enter(State.RESTING)
		State.STAGGERED:
			if _state_time >= STAGGER_SECONDS:
				if phase == 3:
					_set_open(false)
				_enter(State.RESTING)
		State.FALLEN:
			_fall(delta)
	_set_goals()
	_move_joints(delta)
	_move_limbs(delta)
	_apply_pose()
	_shine()


## It is always where it should be: there is nothing to look out for but the view.
func _look_out(delta: float) -> void:
	_sight_time -= delta
	if _sight_time <= 0.0 and ground != null:
		_sight_time = SIGHT_SECONDS
		sees_player = ground.sees(global_position, player.vortex_center())


func _appear(at: Vector3) -> void:
	_stand_at(at)


func _mark_scale() -> float:
	return MARK_SCALE


func _weigh(damage: float, _from: Vector3, at: Vector3) -> float:
	if state in [State.STAGED, State.RISING, State.CHANGING, State.FALLEN]:
		return 0.0
	var taken: float = damage * ARMOR[phase - 1]
	var worth: float = _worth(at)
	_is_deflected = worth == 0.0
	if worth > 0.0:
		if _salvo_time <= 0.0:
			_salvo = 0
			_salvo_damage = 0.0
		taken = damage * worth * (1.0 + SALVO_BONUS * mini(_salvo, SALVO_MOST))
		_salvo += 1
		_salvo_time = SALVO_SECONDS
		_salvo_damage += taken
		weak_hit.emit(self, at)
	# No hit is so large as to skip a phase.
	var floor_health: float = max_health * PHASES[phase - 1] if phase <= PHASES.size() else 0.0
	return minf(taken, health - floor_health)


## What a hit there counts for; 0 on its armor.
func _worth(at: Vector3) -> float:
	if is_open and at.distance_to(_heart.global_position) <= HEART_RADIUS:
		return HEART if phase < 3 else COOLING_HEART
	if state == State.VENTING:
		for vent: Node3D in _vents:
			if at.distance_to(vent.global_position) <= VENT_RADIUS:
				return VENT
	return 0.0


func _react(_damage: float, _from: Vector3) -> void:
	_pose_speed[Joint.CHEST_PITCH] -= 0.05 if _is_deflected else 0.35
	_pose_speed[Joint.HEAD_PITCH] -= 0.1 if _is_deflected else 0.6
	if phase <= PHASES.size() and health <= max_health * PHASES[phase - 1] + 0.01:
		phase += 1
		_change_phase()
	elif _salvo_damage >= STAGGER_DAMAGE and _stagger_rest <= 0.0 and phase == 2 and health > 0.0:
		_stagger_rest = STAGGER_REST
		_salvo_damage = 0.0
		_stop_charging()
		_enter(State.STAGGERED)
		staggered.emit(_heart.global_position)


func _change_phase() -> void:
	_stop_charging()
	_turn = 0
	_salvo_time = 0.0
	_enter(State.CHANGING)
	_set_open(phase == 2)
	_lose(phase - 1)
	phase_changed.emit(phase)
	stepped.emit(_floor(), 1.0)


## It stays there, for what comes in the story.
func _die() -> void:
	_stop_charging()
	for collider: Node in _hit_body.get_children():
		(collider as CollisionShape3D).set_deferred(&"disabled", true)
	_enter(State.FALLEN)
	_lose(LOSSES.size() - 1)
	died.emit(self, _heart.global_position)


## Tells what comes off, and where it was.
func _lose(stage_index: int) -> void:
	for title: StringName in LOSSES[stage_index]:
		if _hide_part(bone_index(title)):
			var held: Transform3D = _skeleton.global_transform * _skeleton.get_bone_global_pose(1)
			torn.emit(StringName("guardian_" + title),
					Transform3D(held.basis.orthonormalized(), held * (_held_at(title) - _pivot(1))), 1)


## There is no other way to hide a part of the mesh. False if it was gone.
func _hide_part(bone: int) -> bool:
	if _skeleton.get_bone_pose_scale(bone).x < 0.5:
		return false
	_skeleton.set_bone_pose_scale(bone, Vector3.ONE * 0.001)
	return true


## As it is once its fight is over, whoever comes here without it.
func _be_torn() -> void:
	for titles: Array in LOSSES:
		for title: StringName in titles:
			_hide_part(bone_index(title))
	_skin.set_instance_shader_parameter(&"wound", 1.0)


func _be_whole() -> void:
	for titles: Array in LOSSES:
		for title: StringName in titles:
			_skeleton.set_bone_pose_scale(bone_index(title), Vector3.ONE)
	_be_mended()


func _enter(next: State) -> void:
	state = next
	_state_time = 0.0
	_done = 0


func _set_open(open: bool) -> void:
	if open != is_open:
		is_open = open
		opened.emit(open)


# ---- What it does

func _rise() -> void:
	var progress: float = clampf(_state_time / RISE_SECONDS, 0.0, 1.0)
	# Up first, and then it leans forward.
	var up: float = sin(minf(progress / 0.8, 1.0) * PI / 2.0)
	var back: float = lerpf(RISE_BACK, RISE_STAY, smoothstep(0.45, 1.0, progress))
	global_position = scene_post + global_basis.z * back + Vector3.UP * (CENTER - RISE_SUNK - RISE_DEPTH * (1.0 - up))
	_shadow.hide()
	if progress >= 1.0 and not _has_risen:
		_has_risen = true
		_pose_speed[Joint.HIPS_Y] = -5.0
		stepped.emit(scene_post, 1.0)


## Between attacks it turns to the player and takes a few steps.
func _rest(delta: float) -> void:
	_turn_towards(player.global_position, TURN_SPEED, delta)
	if not can_fire:
		return
	var is_near: bool = _flat_distance(player.global_position) < STOMP_RADIUS - 1.0
	_near_time = _near_time + delta if is_near and not _has_stomped else 0.0
	if _state_time > 0.5 and _near_time > STOMP_PATIENCE:
		_begin(Attack.STOMP)
		return
	_walk(delta)
	if _state_time >= RESTS[phase - 1] * difficulty.rest:
		var routine: Array = ROUTINES[phase - 1]
		_begin(routine[_turn % routine.size()])
		_turn += 1


func _begin(attack: Attack) -> void:
	# A burst against a wall is no attack: what comes from the floor reaches everywhere.
	_attack = Attack.STRIKES if attack == Attack.VOLLEY and not sees_player else attack
	_near_time = 0.0
	_skin.set_instance_shader_parameter(&"weapon", float(_weapon()))
	_has_stomped = _attack == Attack.STOMP
	_way.clear()
	_enter(State.CHARGING)
	_start_charging(_warning_seconds())
	if _attack == Attack.STOMP:
		strike_aimed.emit(_floor(), STOMP_RADIUS, _warning_seconds(), STOMP_DAMAGE)


func _weapon() -> Weapon:
	match _attack:
		Attack.VOLLEY:
			return Weapon.CANNONS
		Attack.STORM:
			return Weapon.HEART
	return Weapon.HANDS


func _warning_seconds() -> float:
	match _attack:
		Attack.VOLLEY:
			return _warned(VOLLEY_WARNING)
		Attack.STORM:
			return _warned(STORM_WARNING)
		Attack.STOMP:
			return _warned(STOMP_WARNING, Difficulty.LEAST_RETREAT)
	return _warned(STRIKES_WARNING)


func _charge(delta: float) -> void:
	if not can_fire:
		_stop_charging()
		_enter(State.RESTING)
		return
	_turn_towards(player.global_position, TURN_SPEED * 1.4, delta)
	_aim = player.vortex_center()
	var seconds: float = _warning_seconds()
	if _attack == Attack.VOLLEY or _attack == Attack.STORM:
		for cannon: int in 2:
			_show_charge(_muzzle(cannon), _aim if _attack == Attack.VOLLEY else Vector3.INF,
					minf(_state_time / seconds, 1.0), 1.5 if _attack == Attack.VOLLEY else 2.2, cannon)
	if _state_time >= seconds:
		_enter(State.ATTACKING)
		if _attack == Attack.STOMP or _attack == Attack.STRIKES:
			# Its fists come down.
			stepped.emit(_floor() - global_basis.z * 2.5, 1.0)
			_pose_speed[Joint.HIPS_Y] -= 3.0


func _keep_attacking(delta: float) -> void:
	if not can_fire:
		_finish()
		return
	match _attack:
		Attack.VOLLEY:
			_fire_volley(delta)
		Attack.STRIKES:
			_aim_strikes()
		Attack.STORM:
			_fire_storm()
		Attack.STOMP:
			_finish()


## A burst from both cannons in turn, which follows the player.
func _fire_volley(delta: float) -> void:
	_turn_towards(player.global_position, TURN_SPEED, delta)
	_aim = player.vortex_center()
	for cannon: int in 2:
		_show_charge(_muzzle(cannon), Vector3.INF, 0.8, 1.2, cannon)
	if _state_time < _done * VOLLEY_INTERVAL:
		return
	if _done == VOLLEY_SHOTS[phase - 1]:
		if phase == 1:
			_stop_charging()
			_enter(State.VENTING)
			stepped.emit(_floor(), 0.4)
		else:
			_finish()
		return
	var from: Vector3 = _muzzle(_done % 2)
	var guess: int = _done % VOLLEY_LEADS.size()
	var target: Vector3 = _around(from, _aim, VOLLEY_LEADS[guess]) if VOLLEY_TURNS[guess] \
			else _ahead(from, _aim, VOLLEY_LEADS[guess])
	_recoil[_done % 2] = RECOIL
	_pose_speed[Joint.CHEST_YAW] += RECOIL_TURN * (1.0 if _done % 2 == 0 else -1.0)
	_pose_speed[Joint.CHEST_PITCH] -= RECOIL_BEND
	_done += 1
	fired.emit(from, from.direction_to(target))


## As _ahead(), for a player who goes around it, as anyone does who runs sideways while
## they look at it.
func _around(from: Vector3, at: Vector3, part: float) -> Vector3:
	var out: Vector3 = Vector3(at.x - global_position.x, 0.0, at.z - global_position.z)
	var speed: float = player.velocity.dot(out.normalized().cross(Vector3.DOWN))
	var turning: float = speed / maxf(out.length(), 1.0)
	var met: Vector3 = at
	for step: int in 3:
		met = at - out + out.rotated(Vector3.UP, turning * part * from.distance_to(met) / Projectile.SPEED)
	return met


## One red circle after another under the player, or just ahead of them.
func _aim_strikes() -> void:
	if _state_time < _done * STRIKE_INTERVAL:
		return
	if _done == STRIKES[phase - 1]:
		_finish()
		return
	var seconds: float = _warned(STRIKE_SECONDS, Difficulty.LEAST_ESCAPE)
	var lead: Vector3 = Vector3(player.velocity.x, 0.0, player.velocity.z) * (0.35 if _done % 2 == 1 else 0.0)
	_done += 1
	strike_aimed.emit(player.global_position + lead, STRIKE_RADIUS, seconds, STRIKE_DAMAGE)


## Fans of shots with room to pass between them. Then it has to cool down.
func _fire_storm() -> void:
	if _state_time < _done * STORM_INTERVAL:
		return
	if _done == STORM_WAVES:
		_stop_charging()
		_set_open(true)
		_enter(State.COOLING)
		return
	var from: Vector3 = _heart.global_position - global_basis.z * 0.6
	var ahead: Vector3 = from.direction_to(player.vortex_center())
	for i: int in STORM_SHOTS:
		# The gaps of a wave are where the shots of the last one were.
		var angle: float = STORM_ARC * ((i + 0.5 * (_done % 2)) / STORM_SHOTS - 0.5)
		fired.emit(from, ahead.rotated(Vector3.UP, angle))
	_done += 1
	_pose_speed[Joint.CHEST_PITCH] -= RECOIL_BEND * 3.0
	stepped.emit(_floor(), 0.4)


func _finish() -> void:
	_stop_charging()
	_enter(State.RESTING)
	_choose_way()


## To another place around its post, better if it is close to the player: it should be
## felt to come.
func _choose_way() -> void:
	_way.clear()
	_next = 0
	if ground == null or ground.is_empty():
		return
	var best: Vector3 = Vector3.INF
	var least: float = INF
	for attempt: int in 4:
		var place: Vector3 = ground.sample(rng, post, 0.0, POST_RADIUS)
		var cost: float = absf(place.distance_to(player.global_position) - LIKED_DISTANCE)
		if cost < least:
			least = cost
			best = place
	if best.is_finite():
		_way = ground.path(global_position, best)


func _walk(delta: float) -> void:
	if _next >= _way.size():
		return
	var offset: Vector3 = _way[_next] - _floor()
	offset.y = 0.0
	if offset.length() < SPEED * delta * 2.0:
		_next += 1
		return
	_pace = 1.0
	global_position += offset.normalized() * SPEED * delta
	var before: float = _gait
	_gait += delta * 4.6
	if floorf(before / PI) != floorf(_gait / PI):
		stepped.emit(_floor(), 0.45)


func _fall(delta: float) -> void:
	if _state_time >= FALL_SECONDS and _state_time - delta < FALL_SECONDS and delta > 0.0:
		stepped.emit(_floor(), 1.0)
	if _is_ending:
		_life = move_toward(_life, 0.0, LAST_LIGHT * delta / LAST_SECONDS)
	else:
		# It still has something to say.
		_life = LAST_LIGHT


# ---- How it looks

func _set_goals() -> void:
	_pose_goal.fill(0.0)
	var breath: float = sin(_time * 1.7)
	_pose_goal[Joint.HIPS_Y] = breath * 0.06
	_pose_goal[Joint.CHEST_PITCH] = breath * 0.015
	_pose_goal[Joint.OPEN] = 1.0 if is_open else 0.0
	var local: Vector3 = (player.vortex_center() - global_position) * global_basis
	_pose_goal[Joint.HEAD_YAW] = clampf(atan2(-local.x, -local.z), -0.8, 0.8)
	_pose_goal[Joint.HEAD_PITCH] = 0.18
	match state:
		State.RISING:
			var climb: float = 1.0 - smoothstep(0.55, 0.95, _state_time / RISE_SECONDS)
			_pose_arms(-1.5 * climb, 0.25 * climb)
			_pose_goal[Joint.CHEST_PITCH] = 0.25 * climb
		State.RESTING:
			var swing: float = sin(_gait) * _pace
			_pose_goal[Joint.STEP] = swing
			_pose_goal[Joint.ARM_L_PITCH] = -swing * 0.3
			_pose_goal[Joint.ARM_R_PITCH] = swing * 0.3
			_pose_goal[Joint.ARM_L_LIFT] = maxf(cos(_gait), 0.0) * 0.5 * _pace
			_pose_goal[Joint.ARM_R_LIFT] = maxf(-cos(_gait), 0.0) * 0.5 * _pace
			_pose_goal[Joint.CHEST_ROLL] = cos(_gait) * 0.05 * _pace
			_pose_goal[Joint.HIPS_Y] += absf(swing) * 0.12
		State.CHARGING:
			_pose_charge(minf(_state_time / _warning_seconds(), 1.0))
		State.ATTACKING:
			if _attack == Attack.STORM:
				_pose_arms(-0.5, 0.75)
				_pose_goal[Joint.CHEST_PITCH] = -0.2
			else:
				_pose_goal[Joint.CHEST_PITCH] = 0.12
				_pose_goal[Joint.HIPS_Y] = -0.25
		State.CHANGING:
			# Rears up, and what was closed bursts open, or the other way round.
			var roar: float = 1.0 - smoothstep(0.6, 1.0, _state_time / CHANGE_SECONDS)
			_pose_arms(-0.7 * roar, 0.8 * roar)
			_pose_goal[Joint.CHEST_PITCH] = -0.32 * roar
			_pose_goal[Joint.HEAD_PITCH] = -0.35 * roar
			_pose_goal[Joint.HIPS_Y] = 0.35 * roar
		State.VENTING:
			_pose_goal[Joint.HIPS_Y] = -0.75 + breath * 0.06
			_pose_goal[Joint.CHEST_PITCH] = 0.16 + sin(_time * 6.0) * 0.015
			_pose_goal[Joint.HEAD_PITCH] = 0.4
			_pose_arms(0.1, 0.12)
		State.COOLING:
			_pose_goal[Joint.HIPS_Y] = -0.55 + breath * 0.08
			_pose_goal[Joint.CHEST_PITCH] = -0.1 + sin(_time * 5.0) * 0.02
			_pose_goal[Joint.HEAD_PITCH] = 0.45
			_pose_arms(0.12, 0.2)
		State.STAGGERED:
			_pose_goal[Joint.HIPS_Y] = -0.7
			_pose_goal[Joint.CHEST_PITCH] = -0.22
			_pose_goal[Joint.CHEST_ROLL] = sin(_state_time * 9.0) * 0.08
			_pose_goal[Joint.HEAD_PITCH] = 0.4
			_pose_arms(0.25, 0.45)
		State.FALLEN:
			_pose_goal[Joint.HIPS_Y] = -1.55
			_pose_goal[Joint.HIPS_PITCH] = -0.12
			_pose_goal[Joint.HIPS_ROLL] = 0.1
			_pose_goal[Joint.CHEST_PITCH] = 0.12
			_pose_goal[Joint.CHEST_ROLL] = 0.12
			# It still looks at whom it speaks to, until its light goes out.
			_pose_goal[Joint.HEAD_PITCH] = lerpf(0.6, 0.12, minf(_life / LAST_LIGHT, 1.0))
			_pose_goal[Joint.HEAD_YAW] = 0.1
			_pose_goal[Joint.OPEN] = 1.0
			_pose_goal[Joint.DROOP] = 1.0
			_pose_goal[Joint.ARM_L_PITCH] = 0.35
			_pose_goal[Joint.ARM_L_SPREAD] = 0.6
			_pose_goal[Joint.ARM_R_PITCH] = 0.5
			_pose_goal[Joint.ARM_R_SPREAD] = 0.8


func _pose_charge(progress: float) -> void:
	var raised: float = smoothstep(0.0, 0.75, progress)
	match _attack:
		Attack.VOLLEY:
			_pose_goal[Joint.HIPS_Y] = -0.35 * raised
			_pose_goal[Joint.CHEST_PITCH] = 0.1 * raised
		Attack.STORM:
			_pose_arms(-0.9 * raised, 0.7 * raised)
			_pose_goal[Joint.CHEST_PITCH] = -0.28 * raised + sin(_time * 40.0) * 0.02 * progress
			_pose_goal[Joint.HIPS_Y] = 0.3 * raised
		_:
			_pose_arms(-1.75 * raised, 0.15 * raised)
			_pose_goal[Joint.CHEST_PITCH] = -0.25 * raised
			_pose_goal[Joint.HIPS_Y] = 0.4 * raised


func _pose_arms(pitch: float, spread: float) -> void:
	_pose_goal[Joint.ARM_L_PITCH] = pitch
	_pose_goal[Joint.ARM_R_PITCH] = pitch
	_pose_goal[Joint.ARM_L_SPREAD] = spread
	_pose_goal[Joint.ARM_R_SPREAD] = spread


## Springs: nothing so heavy starts or stops at once.
func _move_joints(delta: float) -> void:
	var step: float = minf(delta, 0.034)
	for i: int in Joint.size():
		var pull: float = (_pose_goal[i] - _pose[i]) * STIFFNESS * STIFFNESS
		_pose_speed[i] += (pull - _pose_speed[i] * 2.0 * DAMPING * STIFFNESS) * step
		_pose[i] += _pose_speed[i] * step
	for cannon: int in 2:
		_recoil[cannon] *= exp(-RECOIL_RATE * delta)


## The ring of its heart turns faster as it warns, and the covers of its cannons open while they vent.
func _move_limbs(delta: float) -> void:
	_ring_speed = move_toward(_ring_speed, 0.0 if state == State.FALLEN else RING_SPEEDS.y if _is_charging else RING_SPEEDS.x,
			RING_RATE * delta)
	_ring_angle = wrapf(_ring_angle + _ring_speed * delta, 0.0, TAU)
	_hatch = move_toward(_hatch, 1.0 if state == State.VENTING else 0.0, delta / HATCH_SECONDS)


## Goes to the goal at once.
func _settle() -> void:
	for i: int in Joint.size():
		_pose[i] = _pose_goal[i]
		_pose_speed[i] = 0.0


func _apply_pose() -> void:
	var p: PackedFloat32Array = _pose
	_set_bone(0, Basis.from_euler(Vector3(p[Joint.HIPS_PITCH], 0, p[Joint.HIPS_ROLL])), Vector3.UP * p[Joint.HIPS_Y])
	_set_bone(1, Basis.from_euler(Vector3(p[Joint.CHEST_PITCH], p[Joint.CHEST_YAW], p[Joint.CHEST_ROLL])), Vector3.ZERO)
	_set_bone(2, Basis.from_euler(Vector3(p[Joint.HEAD_PITCH], p[Joint.HEAD_YAW], 0)), Vector3.ZERO)
	# The feet stay where they are when the body goes up and down.
	var settle: Vector3 = Vector3.DOWN * p[Joint.HIPS_Y] * 0.85
	_set_bone(3, Basis.from_euler(Vector3(p[Joint.ARM_L_PITCH] - p[Joint.CHEST_PITCH], 0, p[Joint.ARM_L_SPREAD])),
			settle * _grounded(p[Joint.ARM_L_PITCH]) + Vector3.UP * p[Joint.ARM_L_LIFT])
	_set_bone(4, Basis.from_euler(Vector3(p[Joint.ARM_R_PITCH] - p[Joint.CHEST_PITCH], 0, -p[Joint.ARM_R_SPREAD])),
			settle * _grounded(p[Joint.ARM_R_PITCH]) + Vector3.UP * p[Joint.ARM_R_LIFT])
	_set_bone(5, Basis(Vector3.RIGHT, p[Joint.STEP] * 0.25), settle)
	_set_bone(6, Basis(Vector3.RIGHT, -p[Joint.STEP] * 0.25), settle)
	for cannon: int in 2:
		var turned: Basis = _cannon_turn(cannon)
		_set_bone(7 + cannon, turned, turned * Vector3.FORWARD * _recoil[cannon])
	for i: int in PETALS:
		# One after another, from the top.
		var late: float = absf(i - (PETALS - 1) / 2.0) / PETALS
		var fold: float = 1.0 - clampf(p[Joint.OPEN] * (1.0 + late) - late * 0.5, 0.0, 1.12)
		fold += p[Joint.DROOP] * (0.18 + 0.3 * fposmod(i * 0.618, 1.0))
		var bone: int = BONES.size() + i
		var rest: Basis = _skeleton.get_bone_rest(bone).basis
		_skeleton.set_bone_pose_rotation(bone, (rest * Basis(Vector3.RIGHT, PETAL_FOLD * fold)).get_rotation_quaternion())
	var first: int = BONES.size() + PETALS
	_skeleton.set_bone_pose_rotation(first, Quaternion(Vector3.BACK, _ring_angle))
	var lid: Quaternion = Quaternion(Vector3.RIGHT, HATCH_ANGLE * smoothstep(0.0, 1.0, _hatch))
	for side: int in 2:
		_skeleton.set_bone_pose_rotation(first + 1 + side, lid)
		var raised: float = minf(absf(p[Joint.ARM_L_PITCH if side == 0 else Joint.ARM_R_PITCH]), 1.0)
		_skeleton.set_bone_pose_rotation(first + 3 + side, Quaternion(Vector3.RIGHT, GRIP_ANGLE * raised))
	_heart.position = _in_body(_skeleton.get_bone_global_pose(1) * (CORE - _pivot(1)))
	(_hit_body.get_child(0) as Node3D).position = _heart.position
	for cannon: int in 2:
		var hot: Transform3D = _skeleton.get_bone_global_pose(7 + cannon)
		_vents[cannon].position = _in_body(hot * VENT_PLACE)
		(_hit_body.get_child(1 + cannon) as Node3D).position = _vents[cannon].position


## A raised arm does not touch the floor.
func _grounded(pitch: float) -> float:
	return 1.0 - clampf(absf(pitch), 0.0, 1.0)


func _set_bone(bone: int, turned: Basis, offset: Vector3) -> void:
	_skeleton.set_bone_pose_rotation(bone, turned.get_rotation_quaternion())
	_skeleton.set_bone_pose_position(bone, _skeleton.get_bone_rest(bone).origin + offset)


## Towards what it aims at while it fires, and straight ahead the rest of the time.
func _cannon_turn(cannon: int) -> Basis:
	if state == State.VENTING:
		# Up, as the barrel of a gun that smokes.
		return Basis(Vector3.RIGHT, -0.35)
	if not _is_charging or _attack != Attack.VOLLEY:
		return Basis(Vector3.RIGHT, 0.3 if state == State.FALLEN or state == State.COOLING else 0.0)
	var chest: Transform3D = _skeleton.global_transform * _skeleton.get_bone_global_pose(1)
	var way: Vector3 = chest.affine_inverse() * _aim - (_pivot(7 + cannon) - _pivot(1))
	return Basis.from_euler(Vector3(clampf(-atan2(way.y, Vector2(way.x, way.z).length()), -0.4, 0.7),
			clampf(atan2(way.x, way.z), -0.9, 0.9), 0.0))


## Where its mouth is without the recoil: that is only seen.
func _muzzle(cannon: int) -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(7 + cannon) \
			* (MUZZLE + Vector3.BACK * _recoil[cannon])


func _shine() -> void:
	var power: float = _life * (1.0 + 0.25 * sin(_time * 3.0))
	if state == State.FALLEN and _life > 0.0:
		# As a lamp with a bad contact.
		power = _life * (0.55 + 0.45 * signf(sin(_time * 11.0) + sin(_time * 7.3) + 0.6))
	var heart: float = 0.12
	if is_open:
		# Brighter when it is worth the most.
		heart = 1.7 + 0.6 * sin(_time * 9.0) if state == State.COOLING else 1.0 + 0.35 * sin(_time * 5.0)
	if state == State.FALLEN:
		heart = 0.25 * power
	var is_venting: bool = state == State.VENTING
	for vent: MeshInstance3D in _vents:
		vent.visible = is_venting
		if is_venting:
			# It cools down as the chance goes by.
			vent.scale = Vector3.ONE * (lerpf(1.0, 0.55, _state_time / VENTING_SECONDS) + 0.08 * sin(_time * 14.0))
	var charge: float = clampf(_state_time / _warning_seconds(), 0.0, 1.0) if state == State.CHARGING else float(_is_charging)
	if charge != _warned_of:
		_warned_of = charge
		_skin.set_instance_shader_parameter(&"charge", charge)
	# They cool down as the chance goes by.
	var heat: float = lerpf(1.0, 0.45, _state_time / VENTING_SECONDS) if is_venting else 0.0
	if heat != _vent_heat:
		_vent_heat = heat
		_skin.set_instance_shader_parameter(&"vent", heat)
	if absf(power - _power) > 0.01:
		_power = power
		_skin.set_instance_shader_parameter(&"power", power)
	if absf(heart - _core_power) > 0.01:
		_core_power = heart
		_skin.set_instance_shader_parameter(&"core_power", heart)


func _stand_at(at: Vector3) -> void:
	global_position = Vector3(at.x, CENTER, at.z)
	_turn_towards(player.global_position, INF, 1.0)
	_shadow.show()
	reset_physics_interpolation()


func _floor() -> Vector3:
	return global_position + Vector3.DOWN * CENTER


func _flat_distance(at: Vector3) -> float:
	return Vector2(at.x - global_position.x, at.z - global_position.z).length()


static func _pivot(bone: int) -> Vector3:
	return BONES[bone][2]


## From the skeleton, which looks the other way.
func _in_body(at: Vector3) -> Vector3:
	return Vector3(-at.x, at.y - CENTER, -at.z)


func _build_rig() -> void:
	_skeleton = Skeleton3D.new()
	for bone: Array in BONES:
		var i: int = _skeleton.add_bone(bone[0])
		var parent: int = bone[1]
		if parent >= 0:
			_skeleton.set_bone_parent(i, parent)
		_skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY,
				_pivot(i) - (_pivot(parent) if parent >= 0 else Vector3.ZERO)))
	for petal: int in PETALS:
		var i: int = _skeleton.add_bone("petal_%d" % petal)
		_skeleton.set_bone_parent(i, 1)
		_skeleton.set_bone_rest(i, petal_root(petal).translated(CORE - _pivot(1)))
	for limb: Array in LIMBS:
		var i: int = _skeleton.add_bone(limb[0])
		_skeleton.set_bone_parent(i, limb[1])
		_skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, (limb[2] as Vector3) - _pivot(limb[1])))
	_skeleton.reset_bone_poses()
	_skeleton.rotation.y = PI
	_skeleton.position.y = -CENTER
	add_child(_skeleton)
	var model: MeshInstance3D = _add_model(_skeleton, MESH, SHADOW)
	# It moves out of the box of its first pose.
	model.extra_cull_margin = 3.0
	model.lod_bias = Miniboss.LOD_BIASES[Settings.data.quality as SettingsData.Quality]
	for title: StringName in [&"charge", &"vent", &"weapon", &"core_power"] as Array[StringName]:
		model.set_instance_shader_parameter(title, 0.0)
	add_child(_heart)
	for cannon: int in 2:
		var vent: MeshInstance3D = MeshInstance3D.new()
		vent.mesh = _vent_mesh()
		vent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vent.hide()
		_vents.append(vent)
		add_child(vent)
	_shadow = Look.contact_shadow(Vector2(10.5, 9.0))
	_shadow.position.y = Look.CONTACT_HEIGHT - CENTER
	add_child(_shadow)


## What glows on a cannon while it can be hurt, in the color of its heart.
static func _vent_mesh() -> Mesh:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 0.75
	ball.height = 1.5
	ball.radial_segments = 16
	ball.rings = 8
	ball.material = light_material(VENT_COLOR, 1.5, 0.75)
	return ball


func _add_body() -> void:
	_hit_body = _add_hit_body(true)
	# The first one follows the heart, and the next two the cannons.
	var heart: SphereShape3D = SphereShape3D.new()
	heart.radius = 1.35
	_add_shape(_hit_body, heart, Transform3D.IDENTITY)
	var cannon: SphereShape3D = SphereShape3D.new()
	cannon.radius = 1.0
	for i: int in 2:
		_add_shape(_hit_body, cannon, Transform3D.IDENTITY)
	var torso: CylinderShape3D = CylinderShape3D.new()
	torso.radius = 2.1
	torso.height = 6.4
	_add_shape(_hit_body, torso, Transform3D(Basis.IDENTITY, Vector3(0, 3.2 - CENTER, 0.6)))
	var arm: BoxShape3D = BoxShape3D.new()
	arm.size = Vector3(2.4, 4.4, 4.0)
	for side: float in [-1.0, 1.0] as Array[float]:
		_add_shape(_hit_body, arm, Transform3D(Basis.IDENTITY, Vector3(side * 3.1, 2.2 - CENTER, -0.4)))
