class_name Miniboss
extends Walker
## The large armoured robot of the endless mode, every fifth wave. Three plates take most of
## what hits it until they are torn off, and under them is its weak point. Nothing stops it.
## It slams the floor, which rings under the player, and it sweeps the place with shots,
## which scrap in orbit stops. Each time it comes back it does one thing more.
## Once it has no plates left it covers its weak point with its arms, and does one attack
## right after the other. Then it has to let them down for a while: that is the moment.

## Its last plate has come off.
signal cornered
## It lets its arms down, after attacking.
signal opened(at: Vector3)

enum Attack { SLAM, SWEEP }

const ROBOT_MESH: Mesh = preload("res://assets/godot_tps_demo/enemies/walker.res")
const ROBOT_SHADOW: Mesh = preload("res://assets/godot_tps_demo/enemies/walker_shadow.res")
const SIZE: float = 1.9
## What it needs around it to pass.
const BOSS_CLEARANCE: float = 2.4
const BOSS_HEALTH: float = 460.0
## More for each time that it comes back.
const TIER_HEALTH: float = 0.12
const PLATE_HEALTH: float = 55.0
## Of a hit on a plate, what gets to the metal behind.
const PLATE_SHARE: float = 0.3
const WEAK_FACTOR: float = 1.6
## Of a hit on its arms, what gets through.
const GUARD_SHARE: float = 0.12
## How long its arms stay down after its attacks, at least that in any level, and how long
## they take to move.
const OPEN_SECONDS: float = 2.8
const LEAST_OPEN: float = 2.0
const GUARD_SECONDS: float = 0.25
## How much its weak point grows meanwhile, beating.
const OPEN_CORE: Vector2 = Vector2(1.2, 0.12)
## Between the last circle, once it has burst, and the first shot of the sweep that comes
## next, and how long it waits for its turn to aim before it gives that up.
const LINK_GAP: float = 0.3
const LINK_PATIENCE: float = 2.0
const COLOR: Color = Color(0.3, 0.45, 1.0)
## Pale against the rest, to be told apart from afar.
const PLATE_COLOR: Color = Color(0.92, 0.9, 0.82)
const CORE_COLOR: Color = Color(1.0, 0.72, 0.18)
const BOSS_SPEED: float = 2.2
## Between two attacks, in MEDIUM.
const ATTACK_SECONDS: float = 2.4
## Without plates, until it attacks again, and how much less from the fifth time on.
const CORNERED_SECONDS: float = 1.4
const BARE_HASTE: float = 0.6
## How long it is red before it slams, the circle that it leaves and how long that warns.
const SLAM_RED: float = 0.7
const SLAM_RADIUS: float = 3.2
const SLAM_SECONDS: float = 1.6
const SLAM_DAMAGE: float = 16.0
## Between two circles of a chain.
const CHAIN_GAP: float = 0.7
## How many circles, the first time and each one after it.
const CHAINS: Array[int] = [1, 2, 2, 3]
const SWEEP_RED: float = 1.1
const SWEEP_SHOTS: int = 7
## From this time on it has two more.
const DENSE_TIER: int = 6
## It comes back from this time on.
const RETURN_TIER: int = 3
const SWEEP_INTERVAL: float = 0.16
## Half of the arc that it sweeps, in radians.
const SWEEP_HALF: float = 0.5
## Where the plates are and how they lie, and where the weak point is, for a walker.
const PLATES: Array[Transform3D] = [
	Transform3D(Basis(Vector3(0.72, 0, 0), Vector3(0, 0.62, 0), Vector3(0, 0, 0.72)), Vector3(-0.4, 0.28, -1.14)),
	Transform3D(Basis(Vector3(-0.72, 0, 0), Vector3(0, 0.62, 0), Vector3(0, 0, -0.72)), Vector3(0.4, 0.28, -1.14)),
	Transform3D(Basis(Vector3(0, 0.72, 0), Vector3(-0.62, 0, 0), Vector3(0, 0, 0.72)), Vector3(0.0, -0.3, -1.22)),
]
const CORE_AT: Vector3 = Vector3(0.0, 0.05, -0.86)
const CORE_RADIUS: float = 0.26

static var _plate_mesh: Mesh

## Which time it comes, from 1.
var tier: int = 1
var next_attack: Attack = Attack.SLAM
var _attack: Attack = Attack.SLAM
var _plates: Array[MeshInstance3D] = []
var _plate_health: float = 0.0
var _core: MeshInstance3D
var _attack_time: float = 0.0
## Rings of the slam or shots of the sweep that are still to come.
var _done: int = 0
## Where the sweep is centered, and the side that it starts from.
var _sweep_way: Vector3 = Vector3.FORWARD
var _sweep_side: float = 1.0
## When the sweep that follows the slam can shoot, in the time of its state; INF if none does.
var _link_at: float = INF


func _init() -> void:
	super()
	size = SIZE
	max_health = BOSS_HEALTH
	health = BOSS_HEALTH
	shot_weight = 1.3


func _mesh() -> Mesh:
	return ROBOT_MESH


func _shadow_mesh() -> Mesh:
	return ROBOT_SHADOW


func _piece(part: StringName) -> StringName:
	return part


## Before it gets its difficulty.
func set_tier(time: int) -> void:
	tier = maxi(time, 1)
	max_health *= 1.0 + TIER_HEALTH * (tier - 1)
	health = max_health


func _ready() -> void:
	super()
	_wear(COLOR)
	_is_lob = false
	_attack_time = ATTACK_SECONDS * 0.5
	_plate_health = PLATE_HEALTH * difficulty.health
	for at: Transform3D in PLATES:
		var plate: MeshInstance3D = MeshInstance3D.new()
		plate.mesh = plate_mesh()
		plate.material_override = Enemy.accented(PLATE_COLOR)
		plate.transform = Transform3D(at.basis * SIZE, at.origin * SIZE)
		add_child(plate)
		plate.set_instance_shader_parameter(&"painted", 1.0)
		_plates.append(plate)
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = CORE_RADIUS * SIZE
	ball.height = CORE_RADIUS * SIZE * 2.0
	ball.radial_segments = 16
	ball.rings = 8
	ball.material = Enemy.light_material(CORE_COLOR, 2.2, 0.95)
	_core = MeshInstance3D.new()
	_core.mesh = ball
	_core.position = CORE_AT * SIZE
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)


static func plate_mesh() -> Mesh:
	if _plate_mesh == null:
		var pieces: MeshLibrary = load("res://assets/godot_tps_demo/enemies/pieces.res")
		_plate_mesh = pieces.get_item_mesh(pieces.find_item_by_name("plate"))
	return _plate_mesh


func plates_left() -> int:
	return _plates.size()


## If its arms cover its weak point.
func is_guarding() -> bool:
	return _plates.is_empty() and state != State.STAGGERED


## Straight into that attack. The one after it is the other.
func begin(attack: Attack) -> void:
	_attack = attack
	next_attack = Attack.SWEEP if attack == Attack.SLAM else Attack.SLAM
	_enter(State.AIMING)


func _weigh(damage: float, _from: Vector3, _at: Vector3) -> float:
	if is_guarding():
		_is_deflected = true
		return damage * GUARD_SHARE
	if _plates.is_empty():
		weak_hit.emit(self, _core.global_position)
		return damage * WEAK_FACTOR
	_plate_health -= INF if is_heavy_blow else damage
	_is_deflected = true
	if _plate_health <= 0.0:
		_tear_off()
	return damage * PLATE_SHARE


func _tear_off() -> void:
	var plate: MeshInstance3D = _plates.pop_back()
	plate.hide()
	shield_lost.emit(&"plate", plate.global_transform)
	plate.queue_free()
	_plate_health = PLATE_HEALTH * difficulty.health
	if _plates.is_empty():
		if state != State.FALLING:
			stepped.emit(global_position + Vector3.DOWN * _height(), 1.0)
		cornered.emit()


## It only shakes a little: nothing stops it.
func _react(damage: float, _from: Vector3) -> void:
	var push: Vector3 = last_push * global_basis
	_jolt = (Vector2(-push.z, push.x) * JOLT.x * 0.3).limit_length(JOLT.y * 0.3)


func _try_attack(_has_view: bool, _has_arrived: bool) -> bool:
	var has_none: bool = _plates.is_empty()
	var wait: float = (CORNERED_SECONDS if has_none else ATTACK_SECONDS) * difficulty.rest
	if has_none:
		# It always begins the same way: what comes after it can be learnt.
		next_attack = Attack.SLAM
		wait *= BARE_HASTE if tier >= 5 else 1.0
	if not can_fire or not sees_player or _attack_time < wait or not _may_aim() \
			or not _has_turn(_warned(_red(next_attack))):
		return false
	begin(next_attack)
	return true


func _walk_speed() -> float:
	return BOSS_SPEED


## It never turns its front away: it walks sideways or backwards if need be.
func _turn_to_walk(_towards: Vector3, delta: float) -> float:
	_turn_towards(player.global_position, TURN_SPEED, delta)
	return 1.0


func _walk_way(towards: Vector3) -> Vector3:
	return towards


func _act(delta: float) -> void:
	super(delta)
	if state == State.WALKING:
		_attack_time += delta
	elif state == State.STAGGERED:
		_turn_towards(player.global_position, TURN_SPEED, delta)
	_turret.guard = move_toward(_turret.guard, 1.0 if is_guarding() else 0.0, delta / GUARD_SECONDS)
	var is_open: bool = _plates.is_empty() and state == State.STAGGERED
	_core.scale = Vector3.ONE * (OPEN_CORE.x + OPEN_CORE.y * sin(_state_time * TAU * 1.5) if is_open else 1.0)


func _stagger_seconds() -> float:
	return _warned(OPEN_SECONDS, LEAST_OPEN)


func _red(attack: Attack) -> float:
	return SLAM_RED if attack == Attack.SLAM else SWEEP_RED


func _enter(next: State) -> void:
	_link_at = INF
	if next != State.AIMING:
		super(next)
		return
	state = next
	_state_time = 0.0
	_done = 0
	_attack_time = 0.0
	_way.clear()
	_play(&"Idle-cycle")
	_aim = player.vortex_center()
	_start_charging(_warned(_red(_attack)))


func _take_aim(delta: float) -> void:
	_stand(delta)
	_turn_towards(player.global_position, TURN_SPEED, delta)
	var seconds: float = _warned(_red(_attack))
	if not can_fire:
		_enter(State.WALKING)
		return
	if seconds - _state_time > LOCK_SECONDS:
		_aim = player.vortex_center()
	if _state_time < seconds:
		# The line shows from where the sweep will start.
		var target: Vector3 = Vector3.INF
		if _attack == Attack.SWEEP:
			target = _swept(_muzzle(), _aim - _muzzle(), -SWEEP_HALF * _sweep_side)
		_show_charge(_muzzle(), target, _state_time / seconds, 1.6)
		return
	_sweep_way = _aim - _muzzle()
	state = State.SHOOTING
	_state_time = 0.0


func _shoot(delta: float) -> void:
	_stand(delta)
	if not can_fire:
		_stop_charging()
		_enter(State.WALKING)
	elif _link_at < INF:
		_link()
	elif _attack == Attack.SLAM:
		_slam()
	else:
		_sweep()


func _finish() -> void:
	_stop_charging()
	if _attack == Attack.SWEEP:
		_sweep_side = -_sweep_side
	if not _plates.is_empty():
		_enter(State.WALKING)
	elif _attack == Attack.SLAM:
		_link_at = _state_time + _warned(SLAM_SECONDS, Difficulty.LEAST_RETREAT) + LINK_GAP
	else:
		_open()


## The sweep that follows the slam. It waits for the last circle to burst: nobody has to
## leave one and stop shots at the same time.
func _link() -> void:
	_turn_towards(player.global_position, TURN_SPEED, get_physics_process_delta_time())
	var seconds: float = _warned(_red(Attack.SWEEP))
	if _state_time >= _link_at - seconds and _may_aim() and _has_turn(seconds):
		begin(Attack.SWEEP)
	elif _state_time > _link_at + LINK_PATIENCE:
		_open()


## Tired out: its arms go down.
func _open() -> void:
	_enter(State.STAGGERED)
	opened.emit(_core.global_position)


## Each circle is under where the player is when it is drawn.
func _slam() -> void:
	if _state_time < _done * CHAIN_GAP:
		return
	_done += 1
	_lean = RECOIL_LEAN * 2.0
	stepped.emit(global_position + Vector3.DOWN * _height(), 1.0)
	strike_aimed.emit(player.global_position, SLAM_RADIUS,
			_warned(SLAM_SECONDS, Difficulty.LEAST_RETREAT), SLAM_DAMAGE)
	if _done >= CHAINS[mini(tier, CHAINS.size()) - 1]:
		_finish()


## Shot after shot, from one side to the other, and later back.
func _sweep() -> void:
	var count: int = SWEEP_SHOTS + (2 if tier >= DENSE_TIER else 0)
	var total: int = count * (2 if tier >= RETURN_TIER else 1)
	if _state_time < _done * SWEEP_INTERVAL:
		return
	var i: int = _done if _done < count else total - 1 - _done
	var angle: float = lerpf(-SWEEP_HALF, SWEEP_HALF, float(i) / (count - 1)) * _sweep_side
	var muzzle: Vector3 = _muzzle()
	_aim = _swept(muzzle, _sweep_way, angle)
	_kick_back()
	fired.emit(muzzle, muzzle.direction_to(_aim))
	_show_charge(muzzle, Vector3.INF, 0.7, 1.6)
	_done += 1
	if _done >= total:
		_finish()


func _swept(from: Vector3, way: Vector3, angle: float) -> Vector3:
	return from + way.rotated(Vector3.UP, angle)
