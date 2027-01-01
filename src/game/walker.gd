class_name Walker
extends Enemy
## The robot that walks: it lands, goes around the obstacles to somewhere with a view,
## stops, turns red and shoots a burst, or lobs a shot that bursts on the floor: what
## turns around the player stops the first, and only moving saves from the second. A hard
## hit while it aims stops it. Its body is made with Blender: see
## tools/blender/things/sentinel.py. The skeleton and
## its animations are those of the red robot of the Godot TPS demo; the code is not.

## A shield came off: which one, and where the robot was.
signal shield_lost(part: StringName, from: Transform3D)
## Something was launched at it while it is calm. By itself that does nothing.
signal provoked(at: Vector3)
## While it is calm: it has gone down on its side.
signal toppled(at: Vector3)

enum State { FALLING, LANDING, WALKING, AIMING, SHOOTING, STAGGERED, CALM }

const ROBOT: PackedScene = preload("res://assets/godot_tps_demo/red_robot.glb")
const MESH: Mesh = preload("res://assets/vortice/characters/sentinel.res")
const SHADOW: Mesh = preload("res://assets/vortice/characters/sentinel_shadow.res")
const HEALTH: float = 75.0
## Height of its center.
const CENTER: float = 1.15
const RADIUS: float = 1.0
## What it needs around it to pass, with its arms.
const CLEARANCE: float = 1.45
const SPEED: float = 3.0
## Metres per second of its walk as it was animated.
const ANIMATED_SPEED: float = 0.8
const ACCELERATION: float = 12.0
const TURN_SPEED: float = 2.6
const TURRET_SPEED: float = 3.5
const FALL_SPEED: float = 19.0
const LANDING_SECONDS: float = 0.55
const WARNING_SECONDS: float = 0.95
## The end of the warning, when it no longer follows the player: moving then dodges it.
const LOCK_SECONDS: float = 0.22
## Of its cannon, while it shoots.
const SHOOTING_CHARGE: float = 0.7
const BURST: int = 4
const BURST_INTERVAL: float = 0.17
## How fast the burst follows the player, in radians per second.
const BURST_TURN: float = 0.35
const REST_SECONDS: float = 0.7
## Where it likes to shoot from.
const MIN_DISTANCE: float = 8.0
const MAX_DISTANCE: float = 16.0
const TOO_FAR: float = 21.0
const SEPARATION: float = 5.0
const WALK_SECONDS: float = 2.4
const PERSONAL_SPACE: float = 2.7
## It does not come down on the player: it lands at least this far from them.
const LANDING_SPACE: float = 3.2
const LANDING_DODGE: float = 10.0
const STAGGER_DAMAGE: float = 18.0
const STAGGER_SECONDS: float = 0.7
## A shield falls off below each of these parts of its health.
const SHIELD_LOSSES: Array[float] = [0.67, 0.34]
const SHIELD_BONES: Array[StringName] = [&"L-Shield", &"R-Shield"]
## A hit on its back, where the fuel is, counts for this much.
const BACK_FACTOR: float = 1.6
## Of its health, what it keeps until its first shot if it is alone in its combat.
const FIRST_SHOT_HEALTH: float = 0.3
## Which part of the way ahead of the player each shot of the burst guesses.
const LEADS: Array[float] = [0.0, 0.5, 1.0, 0.7]
## The lobbed shot: the red circle on the floor, and the time to leave it.
const LOB_RADIUS: float = 2.3
const LOB_SECONDS: float = 1.1
const LOB_DAMAGE: float = 10.0
const LOB_PITCH: float = 1.1
## With a warning shorter than this it lobs two: the other goes this many seconds ahead
## of a player who runs.
const DOUBLE_LOB_WARNING: float = 1.4
const LOB_LEAD: float = 0.55
## Its end hurts the ones around it.
const BLAST_RADIUS: float = 5.0
const BLAST_DAMAGE: float = 22.0
const TURRET: Vector3 = Vector3(0, 1.79, 0.17)
const MUZZLE: Vector3 = Vector3(0, 0.17, -1.62)
## While it is calm: its cannon points at the floor and there is a light on its chest, in
## the space of the model.
const CALM_PITCH: float = -0.9
const CALM_LIGHT: Vector3 = Vector3(0.0, 1.35, 1.75)
const CALM_LIGHT_RADIUS: float = 0.3
const CALM_SPEED: float = 1.8
## How broken it looks after one blow and after another.
const CALM_WOUNDS: Array[float] = [0.4, 0.7]
## On its side: how the model lies on the floor, and how long it takes to get there.
const FALLEN_ANGLE: float = 1.75
const FALLEN_HEIGHT: float = 1.0
const TOPPLE_SECONDS: float = 0.9
## Its cannon nods twice, as a greeting, and never as high as to aim.
const NOD_SECONDS: float = 1.6
const NOD: float = 0.4
## How far a shot throws the cannon back, in metres, and how much the body leans with it.
const RECOIL: float = 0.5
const RECOIL_LEAN: float = 0.13
const RECOIL_SECONDS: float = 0.22
## How far a hit throws its body, as an angle for each point of damage, and up to where. It
## comes back as a spring.
const JOLT: Vector2 = Vector2(0.011, 0.34)
const JOLT_STIFFNESS: float = 260.0
const JOLT_DAMPING: float = 15.0
## Its last shield hangs by one side, and swings.
const LOOSE: float = 0.55

var state: State = State.FALLING
## How large it is, from the usual one. Set it before it enters the tree.
var size: float = 1.0
## The first one that the player ever meets: nothing stops it until it has shown how it
## warns and shoots.
var is_lesson: bool = false
## Set it before it enters the tree, or use GameSession.create_calm(). It is already on the
## floor, at its place, and it only turns towards the player.
var is_calm: bool = false:
	set(value):
		is_calm = value
		is_hostile = not value
		if value:
			can_fire = false
## Calm, and nothing touches it: neither the player nor what they launch.
var is_untouchable: bool = false
## Only if it is calm.
var calm_light: CalmLight
## Of its eyes, from 0 to 1, in the same way.
var power: float = 1.0:
	set(value):
		power = clampf(value, 0.0, 1.0)
		_skin.set_instance_shader_parameter(&"power", power)

var _state_time: float = 0.0
var _nod_time: float = 0.0
var _lean: float = 0.0
## Forwards and to its side, and how fast it changes. Only what is seen.
var _jolt: Vector2 = Vector2.ZERO
var _jolt_speed: Vector2 = Vector2.ZERO
var _way: PackedVector3Array = []
## How fast it walks while it is calm, in m/s.
var calm_speed: float = CALM_SPEED
var _next: int = 0
var _walk_time: float = 0.0
var _shots: int = 0
## It shoots from where it lands, if it can. From then on it moves before each burst.
var _has_shot: bool = false
## The next attack goes over the orbit. It takes turns with the bursts.
var _is_lob: bool = false
var _aim: Vector3 = Vector3.ZERO
var _shields_lost: int = 0
## Shots of each burst.
var _burst: int = BURST
var _rig: Node3D
var _skeleton: Skeleton3D
var _animator: AnimationPlayer
var _turret: TurretAim = TurretAim.new()
var _animation: StringName = &""
var _step_time: float = 0.0
var _shadow: MeshInstance3D
var _hit_body: AnimatableBody3D
## Since it began to fall on its side; INF if it does not.
var _topple_time: float = INF


func _init() -> void:
	max_health = HEALTH
	health = HEALTH
	takes_aim = true


func _ready() -> void:
	collision_layer = 0
	collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
	var body: SphereShape3D = SphereShape3D.new()
	body.radius = RADIUS * size
	_add_shape(self, body, Transform3D(Basis.IDENTITY, Vector3.UP * (RADIUS * size - _height())))
	_hit_body = _add_hit_body(false)
	var torso: BoxShape3D = BoxShape3D.new()
	torso.size = Vector3(3.3, 2.2, 1.9) * size
	_add_shape(_hit_body, torso, Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.1 * size)))
	_build_rig()
	_turn_towards(player.global_position, INF, 1.0)
	_play(&"Idle-cycle")
	if is_calm:
		_calm_down()
		return
	# Not while the player still learns the other one.
	_is_lob = warning < GENTLE_WARNING and randf() < 0.5


## Its blow counts for nothing while it is calm.
func hit(damage: float, from: Vector3, at: Vector3 = Vector3.INF) -> void:
	if not is_calm:
		super(damage, from, at)
		return
	last_push = from.direction_to(global_position) * damage
	provoked.emit(at if at.is_finite() else global_position)


func is_light() -> bool:
	return not is_calm and size <= 1.0


## Its legs look for the floor.
func _be_held(is_up: bool) -> void:
	if is_up:
		_shadow.hide()
		_way.clear()
		_play(&"Walk-cycle", 2.2)
	else:
		_enter(State.FALLING)


## The name of one of its parts among those of Wreckage.
func _piece(part: StringName) -> StringName:
	return StringName("sentinel_" + part)


func wreck_parts() -> Array[StringName]:
	var parts: Array[StringName] = [&"body", &"arm_l", &"arm_r", &"leg_l", &"leg_r", &"cannon", &"tank"]
	if _shields_lost < 1:
		parts.append(&"shield_l")
	if _shields_lost < 2:
		parts.append(&"shield_r")
	parts.assign(parts.map(_piece))
	return parts


func wreck_transform() -> Transform3D:
	return _rig.global_transform


func _act(delta: float) -> void:
	_state_time += delta
	_become_solid()
	if state != State.CALM:
		_recover(delta)
		_flicker(delta)
	match state:
		State.FALLING:
			_fall(delta)
		State.LANDING:
			if _state_time >= LANDING_SECONDS:
				_enter(State.WALKING)
			_stand(delta)
		State.WALKING:
			_walk(delta)
		State.AIMING:
			_take_aim(delta)
		State.SHOOTING:
			_shoot(delta)
		State.STAGGERED:
			if _state_time >= _stagger_seconds():
				_enter(State.WALKING)
			_stand(delta)
		State.CALM:
			_be_calm(delta)
	if state != State.CALM:
		_turn_turret(delta)


## It does not come from above: it was already there, on its feet.
func stand_up() -> void:
	_shadow.show()
	_turn_towards(player.global_position, INF, 1.0)
	_enter(State.LANDING)
	_play(&"Idle-cycle")


## Only while it is calm.
func nod() -> void:
	_nod_time = NOD_SECONDS


func _calm_down() -> void:
	state = State.CALM
	_turret.pitch = CALM_PITCH
	_shadow.show()
	calm_light = CalmLight.new(CALM_LIGHT_RADIUS)
	calm_light.position = CALM_LIGHT
	_rig.add_child(calm_light)
	_become_solid()


func _be_calm(delta: float) -> void:
	if _topple_time < INF:
		_topple(delta)
	elif _next < _way.size():
		_stroll(delta)
	else:
		_nod_time = maxf(_nod_time - delta, 0.0)
		_turret.pitch = CALM_PITCH + NOD * sin(_nod_time / NOD_SECONDS * TAU) ** 2.0
		_turn_towards(player.global_position, TURN_SPEED, delta)
		_stand(delta)
		if _state_time >= STAGGER_SECONDS:
			_play(&"Idle-cycle")


## While it is calm: it takes a blow and loses a shield, but nothing else.
func take_blow(at: Vector3) -> void:
	_flash = 1.0
	_state_time = 0.0
	_be_marked(last_push.length(), global_position - last_push, at)
	_skin.set_instance_shader_parameter(&"wound", CALM_WOUNDS[mini(_shields_lost, 1)])
	_play(&"Damage_take1", 1.1)
	damaged.emit(self, at)
	if _shields_lost < SHIELD_LOSSES.size():
		_lose_shield()


## While it is calm: the blow does not even move it.
func shrug_off(at: Vector3) -> void:
	deflected.emit(self, at)


## While it is calm: it turns its back and goes from one of these points to the next.
func walk_away(way: Array[Vector3]) -> void:
	_way = PackedVector3Array(way)
	_next = 0


## While it is calm: it goes down on its side, and stays there.
func fall_down() -> void:
	_topple_time = 0.0
	_play(&"Idle-cycle", 0.0)


func has_fallen() -> bool:
	return _topple_time < INF


func _stroll(delta: float) -> void:
	var offset: Vector3 = (_way[_next] - global_position) * Vector3(1, 0, 1)
	if offset.length() < 0.6:
		_next += 1
		return
	var error: float = _turn_towards(global_position + offset, TURN_SPEED, delta)
	var speed: float = calm_speed * clampf(1.4 - error, 0.0, 1.0)
	_slide(-global_basis.z * speed, delta)
	_play(&"Walk-cycle", maxf(speed, 0.6) / ANIMATED_SPEED)


func _topple(delta: float) -> void:
	if _topple_time >= TOPPLE_SECONDS:
		return
	_topple_time += delta
	var part: float = minf(_topple_time / TOPPLE_SECONDS, 1.0)
	# Slowly at first, and then all its weight.
	part = part * part * part
	var standing: Transform3D = Transform3D(Basis(Vector3.UP, PI), Vector3.DOWN * CENTER)
	_rig.transform = standing * Transform3D(Basis(Vector3.BACK, FALLEN_ANGLE * part), Vector3.UP * FALLEN_HEIGHT * part)
	if _topple_time >= TOPPLE_SECONDS:
		stepped.emit(global_position + Vector3.DOWN * CENTER, 0.8)
		toppled.emit(global_position + Vector3.DOWN * CENTER)


## It is never lost: nothing moves it from where it is.
func _look_out(delta: float) -> void:
	if not is_calm:
		super(delta)


func _appear(at: Vector3) -> void:
	velocity = Vector3.ZERO
	global_position = Place.below_ceiling(self, at, Drone.APPEAR_HEIGHT)
	reset_physics_interpolation()
	_enter(State.FALLING)


func _enter(next: State) -> void:
	state = next
	_state_time = 0.0
	match next:
		State.FALLING:
			_shadow.hide()
			_play(&"Idle-cycle")
		State.LANDING:
			_shadow.show()
			_play(&"Damage_heavy", 1.4)
		State.WALKING:
			_walk_time = 0.0
			_choose_way()
		State.AIMING:
			_way.clear()
			_play(&"Idle-cycle")
			_aim = player.vortex_center()
			_start_charging(_warned(WARNING_SECONDS))
		State.SHOOTING:
			_shots = 0
			_has_shot = true
		State.STAGGERED:
			_play(&"Damage_take1" if rng.randf() < 0.5 else &"Damage_take2", 1.1)


func _is_falling() -> bool:
	return state == State.FALLING


func _fall(delta: float) -> void:
	var away: Vector3 = global_position - player.global_position
	away.y = 0.0
	var dodge: Vector3 = Vector3.ZERO
	if away.length() < LANDING_SPACE * size:
		dodge = (away.normalized() if away.length() > 0.01 else global_basis.z) * LANDING_DODGE
	velocity = Vector3(dodge.x, maxf(velocity.y - GRAVITY * fall * delta, -FALL_SPEED * fall), dodge.z)
	_advance()
	if is_on_floor():
		stepped.emit(global_position + Vector3.DOWN * _height(), 1.0)
		_enter(State.LANDING)


## The player cannot walk through it, once it has landed and they are out of it: what
## closes on someone pushes them through the floor.
func _become_solid() -> void:
	if is_untouchable:
		_hit_body.collision_layer = 0
	elif state == State.FALLING:
		_hit_body.collision_layer = Debris.LAYER_TARGET
	elif _hit_body.collision_layer & LAYER_BULK == 0:
		var gap: Vector3 = player.global_position - global_position
		if Vector2(gap.x, gap.z).length() > PERSONAL_SPACE * size:
			_hit_body.collision_layer |= LAYER_BULK


## Still, but on the floor.
func _stand(delta: float) -> void:
	_slide(Vector3.ZERO, delta)


func _slide(wanted: Vector3, delta: float) -> void:
	var flat: Vector3 = Vector3(velocity.x, 0, velocity.z).move_toward(wanted, ACCELERATION * delta)
	velocity = Vector3(flat.x, velocity.y - GRAVITY * delta, flat.z)
	_advance()


## Somewhere with a view of the player and away from the others.
func _choose_way() -> void:
	_way.clear()
	_next = 0
	if ground == null:
		return
	var best: Vector3 = Vector3.INF
	var least: float = INF
	for attempt: int in 4:
		var place: Vector3 = ground.sample(rng, player.vortex_center(), MIN_DISTANCE, MAX_DISTANCE, CENTER + 0.8, global_position)
		if not place.is_finite():
			continue
		var cost: float = place.distance_to(global_position)
		for other: Enemy in flock:
			if other != self and other.global_position.distance_to(place) < SEPARATION * 1.5:
				cost += 15.0
		if cost < least:
			least = cost
			best = place
	if best.is_finite():
		_way = ground.path(global_position, best)


func _walk(delta: float) -> void:
	_walk_time += delta
	var distance: float = global_position.distance_to(player.global_position)
	var has_view: bool = sees_player and distance < TOO_FAR
	var has_arrived: bool = _next >= _way.size()
	var walk: float = WALK_SECONDS * difficulty.rest
	if _try_attack(has_view, has_arrived):
		return
	if has_arrived or _walk_time > walk * 2.0:
		# There is nothing to do here, or it is taking too long.
		_walk_time = minf(_walk_time, walk)
		_choose_way()
	if _next >= _way.size():
		_turn_towards(player.global_position, TURN_SPEED, delta)
		_play(&"Idle-cycle")
		_stand(delta)
		return
	var goal: Vector3 = _way[_next]
	var offset: Vector3 = Vector3(goal.x - global_position.x, 0, goal.z - global_position.z)
	if offset.length() < 0.6:
		_next += 1
		return
	var towards: Vector3 = offset.normalized()
	# It walks as it turns, but not sideways.
	var speed: float = _walk_speed() * _turn_to_walk(towards, delta)
	var to_player: Vector3 = player.global_position - global_position
	to_player.y = 0.0
	if to_player.length() < PERSONAL_SPACE * size and to_player.dot(towards) > 0.0:
		speed = 0.0
		_choose_way()
	var wanted: Vector3 = _walk_way(towards) * speed + _separation(SEPARATION * 0.7) * 1.5
	_slide(wanted, delta)
	if speed < 0.6:
		var turns_left: bool = angle_difference(rotation.y, atan2(-towards.x, -towards.z)) > 0.0
		_play(&"TurnLeft-cycle" if turns_left else &"TurnRight-cycle", 1.8)
	else:
		_play(&"Walk-cycle", speed / ANIMATED_SPEED)
		_step_time += delta * speed
		if _step_time > 1.0:
			_step_time = 0.0
			stepped.emit(global_position + Vector3.DOWN * _height(), 0.12)


## Starts to aim, if it is the time and its turn.
func _try_attack(has_view: bool, has_arrived: bool) -> bool:
	if not (can_fire and has_view and _walk_time > REST_SECONDS * difficulty.rest
			and (has_arrived or not _has_shot or is_bare() or _walk_time > WALK_SECONDS * difficulty.rest)
			and _may_aim() and _has_turn(_warned(WARNING_SECONDS))):
		return false
	_enter(State.AIMING)
	return true


func _ready_in() -> float:
	return REST_SECONDS * difficulty.rest - _walk_time if state == State.WALKING else INF


func _walk_speed() -> float:
	return SPEED


func _stagger_seconds() -> float:
	return STAGGER_SECONDS


## Turns for a step that way, and says how much of its speed it can give meanwhile.
func _turn_to_walk(towards: Vector3, delta: float) -> float:
	var error: float = _turn_towards(global_position + towards, TURN_SPEED, delta)
	return clampf(1.4 - error, 0.0, 1.0)


func _walk_way(_towards: Vector3) -> Vector3:
	return -global_basis.z


func _take_aim(delta: float) -> void:
	_stand(delta)
	_turn_towards(player.global_position, TURN_SPEED, delta)
	var seconds: float = _warned(WARNING_SECONDS)
	if not can_fire:
		_enter(State.WALKING)
		return
	if seconds - _state_time > LOCK_SECONDS:
		_aim = player.vortex_center()
	if _state_time >= seconds:
		_enter(State.SHOOTING)
	else:
		_show_charge(_muzzle(), Vector3.INF if _is_lob else _aim, _state_time / seconds)


## What it aims at follows the player, but slowly.
func _shoot(delta: float) -> void:
	_stand(delta)
	if _is_lob and can_fire:
		_lob()
		return
	var muzzle: Vector3 = _muzzle()
	var way: Vector3 = muzzle.direction_to(_aim)
	var wanted: Vector3 = muzzle.direction_to(player.vortex_center())
	way = way.slerp(wanted, minf(BURST_TURN * delta / maxf(way.angle_to(wanted), 0.001), 1.0)) \
			if way.dot(wanted) > -0.9 else way
	_aim = muzzle + way * muzzle.distance_to(player.vortex_center())
	if not can_fire:
		_enter(State.WALKING)
	elif _state_time >= _shots * BURST_INTERVAL:
		if _shots == _burst:
			is_lesson = false
			_is_lob = warning < GENTLE_WARNING
			_stop_charging()
			_enter(State.WALKING)
			return
		_shots += 1
		_kick_back()
		var part: float = LEADS[_shots - 1] * _skill()
		fired.emit(muzzle, muzzle.direction_to(_ahead(muzzle, _aim, part)))
	if _is_charging:
		_show_charge(muzzle, Vector3.INF, SHOOTING_CHARGE)


## Up it goes, and the floor tells where it will come down.
func _lob() -> void:
	_is_lob = false
	_kick_back()
	fired.emit(_muzzle(), (Vector3.UP * 3.0 - global_basis.z).normalized())
	strike_aimed.emit(player.global_position, LOB_RADIUS, _warned(LOB_SECONDS, Difficulty.LEAST_DODGE), LOB_DAMAGE)
	var ahead: Vector3 = Vector3(player.velocity.x, 0.0, player.velocity.z) * LOB_LEAD
	# Two in the same place would only be one.
	if warning < DOUBLE_LOB_WARNING and ahead.length() > LOB_RADIUS:
		strike_aimed.emit(player.global_position + ahead, LOB_RADIUS, _warned(LOB_SECONDS, Difficulty.LEAST_DODGE), LOB_DAMAGE)
	_stop_charging()
	_enter(State.WALKING)


## The shot throws the cannon back, and the whole body leans with it. Only what is seen.
func _kick_back() -> void:
	_turret.recoil = RECOIL
	_lean = RECOIL_LEAN


func _recover(delta: float) -> void:
	_turret.recoil = move_toward(_turret.recoil, 0.0, 2.4 * delta)
	if _lean > 0.0:
		_lean = move_toward(_lean, 0.0, RECOIL_LEAN / RECOIL_SECONDS * delta)
	if _jolt != Vector2.ZERO or _jolt_speed != Vector2.ZERO:
		_jolt_speed -= (_jolt * JOLT_STIFFNESS + _jolt_speed * JOLT_DAMPING) * delta
		_jolt += _jolt_speed * delta
		if _jolt.length() < 0.001 and _jolt_speed.length() < 0.01:
			_jolt = Vector2.ZERO
			_jolt_speed = Vector2.ZERO
	_rig.rotation.x = _jolt.x - _lean
	_rig.rotation.z = _jolt.y
	_turret.loose = LOOSE + 0.12 * sin(_step_time * 7.0) + _jolt.length() if _shields_lost == 1 else 0.0


func _react(damage: float, _from: Vector3) -> void:
	# The model looks the other way.
	var push: Vector3 = last_push * global_basis
	_jolt = Vector2(-push.z, push.x) * JOLT.x
	_jolt = _jolt.limit_length(JOLT.y)
	while _shields_lost < SHIELD_LOSSES.size() and health <= max_health * SHIELD_LOSSES[_shields_lost]:
		_lose_shield()
	if damage >= STAGGER_DAMAGE and state != State.FALLING and not is_lesson:
		_stop_charging()
		var away: Vector3 = last_push
		away.y = 0.0
		velocity += away.normalized() * 5.0
		_enter(State.STAGGERED)
	elif state == State.WALKING:
		velocity *= 0.3


func _weigh(damage: float, from: Vector3, _at: Vector3) -> float:
	var way: Vector3 = global_position - from
	way.y = 0.0
	if way.normalized().dot(-global_basis.z) > 0.5:
		weak_hit.emit(self, to_global(Vector3(0, -0.3, 1.0)))
		damage *= BACK_FACTOR
	if not is_lesson:
		return damage
	var left: float = maxf(health - max_health * FIRST_SHOT_HEALTH, 0.0)
	_is_deflected = left < damage
	return minf(damage, left)


func _lose_shield() -> void:
	var bone: int = _skeleton.find_bone(SHIELD_BONES[_shields_lost])
	# There is no other way to hide a part of the mesh.
	_skeleton.set_bone_pose_scale(bone, Vector3.ONE * 0.001)
	shield_lost.emit(_piece([&"shield_l", &"shield_r"][_shields_lost]), _rig.global_transform)
	_shields_lost += 1


## Of its center, over the floor.
func _height() -> float:
	return CENTER * size


func _muzzle() -> Vector3:
	var turned: Basis = global_basis * Basis(Vector3.UP, _turret.yaw) * Basis(Vector3.RIGHT, _turret.pitch)
	return global_position + global_basis * (TURRET * size + Vector3.DOWN * _height()) + turned * MUZZLE * size


func _turn_turret(delta: float) -> void:
	var target: Vector3 = _aim if _is_charging else player.vortex_center()
	var local: Vector3 = (target - global_position) * global_basis - TURRET * size - Vector3.DOWN * _height()
	var most: float = TURRET_SPEED * delta
	_turret.yaw += clampf(angle_difference(_turret.yaw, atan2(-local.x, -local.z)), -most, most)
	var up: float = atan2(local.y - MUZZLE.y * size, Vector2(local.x, local.z).length())
	up = LOB_PITCH if _is_charging and _is_lob else clampf(up, -0.5, 0.6)
	_turret.pitch = move_toward(_turret.pitch, up, most)


func _play(title: StringName, speed: float = 1.0) -> void:
	if title == &"Walk-cycle":
		speed *= pace
	if title != _animation or _animator.speed_scale != speed:
		_animator.speed_scale = speed
	if title != _animation:
		_animation = title
		_animator.play(title, 0.2)


func _mesh() -> Mesh:
	return MESH


func _shadow_mesh() -> Mesh:
	return SHADOW


func _build_rig() -> void:
	_rig = ROBOT.instantiate()
	# The model looks at +Z and has its origin on the floor.
	_rig.rotation.y = PI
	_rig.position.y = -_height()
	if size != 1.0:
		_rig.scale = Vector3.ONE * size
	add_child(_rig)
	_skeleton = _rig.get_node(^"Armature/Skeleton3D")
	for part: Node in _skeleton.get_children():
		if part is MeshInstance3D:
			# The same, in a single surface.
			part.free()
	_add_model(_skeleton, _mesh(), _shadow_mesh())
	_skeleton.add_child(_turret)
	_animator = _rig.get_node(^"AnimationPlayer")
	# The game moves it, not its animation.
	_animator.root_motion_track = ^"Armature/Skeleton3D:MASTER"
	_shadow = Look.contact_shadow(Vector2(3.6, 3.0) * size)
	_shadow.position.y = Look.CONTACT_HEIGHT - _height()
	_shadow.hide()
	add_child(_shadow)
