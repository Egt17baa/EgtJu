class_name Hunter
extends Enemy
## Fast and low: it runs around the player, marks a line on the floor, warns, and charges
## along it. Moving aside is enough, as the line does not move once it is marked. If it
## misses and meets something solid, it is stunned there and takes twice the damage. Its body is
## made with Blender: see tools/blender/things/hunter.py.

## It reached the player in its charge.
signal rammed(position: Vector3, damage: float)

enum State { FALLING, LANDING, STALKING, AIMING, CHARGING, STUNNED }

const MESH: Mesh = preload("res://assets/vortice/characters/hunter.res")
const SHADOW: Mesh = preload("res://assets/vortice/characters/hunter_shadow.res")
## Low as it is, it has to be told from afar.
const SIZE: float = 1.45
const HEALTH: float = 45.0
## Height of its center, and the radius that moves it.
const CENTER: float = 0.65
const RADIUS: float = 0.6
const HIT_RADIUS: float = 1.15
const SPEED: float = 7.0
const ACCELERATION: float = 24.0
const TURN_SPEED: float = 7.0
const FALL_SPEED: float = 19.0
const LANDING_SECONDS: float = 0.4
const WARNING_SECONDS: float = 1.1
const CHARGE_SPEED: float = 19.0
## How far beyond where the player was it goes, and the least and most of a charge.
const OVERSHOOT: float = 6.0
const CHARGE_LEAST: float = 10.0
const CHARGE_MOST: float = 26.0
## From its middle to that of the player, over the floor: closer than this, it has run
## into them. The line on the floor is as wide.
const REACH_PLAYER: float = 1.25
const DAMAGE: float = 16.0
const STUN_SECONDS: float = 3.0
const STUN_FACTOR: float = 2.0
## Between two of its charges, in MEDIUM.
const HUNT_SECONDS: float = 4.0
## It does not charge from closer than this, which nobody could leave, nor from further.
const NEAREST: float = 7.0
const FURTHEST: float = 20.0
const WANDER_SECONDS: float = 1.6
const STAGGER_DAMAGE: float = 18.0
## It does not come down on the player.
const LANDING_SPACE: float = 3.0
const PLAYER_SPACE: float = 4.0
const LINE_HEIGHT: float = 0.08

static var _line_mesh: Mesh
static var _edge_mesh: Mesh

var state: State = State.FALLING

var _state_time: float = 0.0
var _cool: float = 0.0
var _way: PackedVector3Array = []
var _next: int = 0
var _heading: Vector3 = Vector3.FORWARD
var _length: float = 0.0
## How long the line is: as far as it can get, and what it reaches from there.
var _line_length: float = 0.0
var _start: Vector3
var _run: float = 0.0
var _has_rammed: bool = false
var _model: MeshInstance3D
var _shadow: MeshInstance3D
var _line: Node3D
var _fill: MeshInstance3D
var _time: float = 0.0
var _step_time: float = 0.0


func _init() -> void:
	max_health = HEALTH
	health = HEALTH
	takes_aim = true


func _ready() -> void:
	collision_layer = 0
	collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = RADIUS
	_add_shape(self, sphere, Transform3D(Basis.IDENTITY, Vector3.UP * (RADIUS - CENTER)))
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = HIT_RADIUS
	_add_shape(_add_hit_body(false), ball, Transform3D(Basis.IDENTITY, Vector3.UP * 0.1))
	_model = _add_model(self, MESH, SHADOW)
	_model.scale = Vector3.ONE * SIZE
	_shadow = Look.contact_shadow(Vector2(2.6, 2.6))
	_shadow.position.y = Look.CONTACT_HEIGHT - CENTER
	_shadow.hide()
	add_child(_shadow)
	_cool = HUNT_SECONDS * 0.35
	_turn_towards(player.global_position, INF, 1.0)


func wreck_parts() -> Array[StringName]:
	return [&"hunter_body", &"hunter_shield_l", &"hunter_shield_r", &"hunter_leg_l", &"hunter_leg_r", &"hunter_tank"]


func wreck_transform() -> Transform3D:
	return _model.global_transform


## How long the line on the floor is, from where the charge starts.
func line_length() -> float:
	return _line_length


## Where the line that it has marked goes to.
func charge_end() -> Vector3:
	return _start + _heading * _line_length


## The way out of its line, sideways, from a point that it is going to run over; ZERO
## from anywhere else.
func way_out(point: Vector3) -> Vector3:
	if state != State.AIMING and state != State.CHARGING:
		return Vector3.ZERO
	var to: Vector3 = Vector3(point.x - global_position.x, 0.0, point.z - global_position.z)
	var along: float = to.dot(_heading)
	var aside: Vector3 = to - _heading * along
	# A little wider than it, so as not to brush it.
	if along < 0.0 or along > _line_length - _run or aside.length() > REACH_PLAYER + 0.5:
		return Vector3.ZERO
	return aside.normalized() if aside.length() > 0.05 else _heading.cross(Vector3.UP)


func threatens(point: Vector3) -> bool:
	return way_out(point) != Vector3.ZERO


func _act(delta: float) -> void:
	_time += delta
	_state_time += delta
	_flicker(delta)
	match state:
		State.FALLING:
			_fall(delta)
		State.LANDING:
			_slide(Vector3.ZERO, delta)
			if _state_time >= LANDING_SECONDS:
				_enter(State.STALKING)
		State.STALKING:
			_stalk(delta)
		State.AIMING:
			_take_aim(delta)
		State.CHARGING:
			_charge(delta)
		State.STUNNED:
			_slide(Vector3.ZERO, delta)
			if _state_time >= STUN_SECONDS:
				_enter(State.STALKING)
	_pose()


## It fits, and charges, where one cannot walk: it is not lost there while it is stunned, nor
## taken elsewhere, which would take from the player what they have earned.
func _look_out(delta: float) -> void:
	if (state == State.CHARGING or state == State.STUNNED) and global_position.y > LOWEST:
		return
	super(delta)


## From up on something it would only watch: it has to run.
func _belongs_there() -> bool:
	return super() and not ground.is_high(global_position)


func is_light() -> bool:
	return true


func _be_held(is_up: bool) -> void:
	if is_up:
		_end_charge()
		_shadow.hide()
	else:
		_enter(State.FALLING)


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
		State.LANDING:
			_shadow.show()
		State.STALKING:
			_way.clear()
			_next = 0
			_cool = maxf(_cool, 0.0)
		State.AIMING:
			_mark()
			_start_charging(_warned(WARNING_SECONDS, Difficulty.LEAST_ESCAPE))
		State.CHARGING:
			_run = 0.0
			_has_rammed = false
		State.STUNNED:
			_cool = HUNT_SECONDS * difficulty.rest


func _is_falling() -> bool:
	return state == State.FALLING


func _fall(delta: float) -> void:
	var away: Vector3 = global_position - player.global_position
	away.y = 0.0
	var dodge: Vector3 = Vector3.ZERO
	if away.length() < LANDING_SPACE:
		dodge = (away.normalized() if away.length() > 0.01 else global_basis.z) * 10.0
	velocity = Vector3(dodge.x, maxf(velocity.y - GRAVITY * fall * delta, -FALL_SPEED * fall), dodge.z)
	_advance()
	if is_on_floor():
		stepped.emit(global_position + Vector3.DOWN * CENTER, 0.5)
		_enter(State.LANDING)


func _slide(wanted: Vector3, delta: float) -> void:
	var flat: Vector3 = Vector3(velocity.x, 0, velocity.z).move_toward(wanted, ACCELERATION * delta)
	velocity = Vector3(flat.x, velocity.y - GRAVITY * delta, flat.z)
	_advance()


## Around the player, never still for long, until it is time to charge.
func _stalk(delta: float) -> void:
	_cool -= delta
	var distance: float = Vector2(player.global_position.x - global_position.x,
			player.global_position.z - global_position.z).length()
	if can_fire and _cool <= 0.0 and sees_player and distance >= NEAREST and distance <= FURTHEST \
			and _may_aim() and _has_turn(_warned(WARNING_SECONDS, Difficulty.LEAST_ESCAPE)):
		_enter(State.AIMING)
		return
	if _next >= _way.size() or _state_time > WANDER_SECONDS:
		_state_time = 0.0
		_choose_way()
	if _next >= _way.size():
		_turn_towards(player.global_position, TURN_SPEED, delta)
		_slide(Vector3.ZERO, delta)
		return
	var goal: Vector3 = _way[_next]
	var offset: Vector3 = Vector3(goal.x - global_position.x, 0, goal.z - global_position.z)
	if offset.length() < 0.8:
		_next += 1
		return
	var towards: Vector3 = offset.normalized()
	_turn_towards(global_position + towards, TURN_SPEED, delta)
	_slide(towards * SPEED + _separation(4.0) * 3.0, delta)
	_step_time += delta * SPEED
	if _step_time > 2.0:
		_step_time = 0.0
		stepped.emit(global_position + Vector3.DOWN * CENTER, 0.1)


func _ready_in() -> float:
	return _cool if state == State.STALKING else INF


func _choose_way() -> void:
	_way.clear()
	_next = 0
	if ground == null:
		return
	var place: Vector3 = ground.sample(rng, player.global_position, NEAREST + 2.0, FURTHEST - 4.0,
			CENTER + 0.3)
	if place.is_finite():
		_way = ground.path(global_position, place)


## The line is where the player is now, and it does not follow them.
func _mark() -> void:
	var to: Vector3 = player.global_position - global_position
	var flat: Vector3 = Vector3(to.x, 0.0, to.z)
	_heading = flat.normalized() if flat.length() > 0.01 else -global_basis.z
	_length = clampf(flat.length() + OVERSHOOT, CHARGE_LEAST, CHARGE_MOST)
	_run = 0.0
	rotation.y = atan2(-_heading.x, -_heading.z)
	velocity = Vector3.ZERO
	_start = global_position
	_line_length = minf(_length, _free_way()) + REACH_PLAYER


## How far it can get that way before something solid turns it.
func _free_way() -> float:
	var ball: SphereShape3D = SphereShape3D.new()
	# A little off the floor, which it must not count.
	ball.radius = RADIUS - 0.05
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * (RADIUS - CENTER + 0.1))
	query.motion = _heading * _length
	query.collision_mask = collision_mask
	return get_world_3d().direct_space_state.cast_motion(query)[0] * _length


func _take_aim(delta: float) -> void:
	_slide(Vector3.ZERO, delta)
	if not can_fire:
		_enter(State.STALKING)
		return
	var seconds: float = _warned(WARNING_SECONDS, Difficulty.LEAST_ESCAPE)
	if _state_time >= seconds:
		_enter(State.CHARGING)
	else:
		_show_line(_state_time / seconds)


func _charge(delta: float) -> void:
	if not can_fire:
		_end_charge()
		_enter(State.STALKING)
		return
	var from: Vector3 = global_position
	velocity = _heading * CHARGE_SPEED + Vector3.UP * (velocity.y - GRAVITY * delta)
	_advance()
	_run += Vector2(global_position.x - from.x, global_position.z - from.z).length()
	_show_line(1.0)
	_ram(from)
	for i: int in get_slide_collision_count():
		var normal: Vector3 = get_slide_collision(i).get_normal()
		# Anything that turns it ends the charge: off its line nobody is warned.
		if absf(normal.y) < 0.7 and normal.dot(_heading) < -0.02:
			_end_charge()
			stepped.emit(global_position, 0.9)
			# Only running into it head on stuns.
			if _has_rammed or normal.dot(_heading) > -0.55:
				_enter(State.STALKING)
			else:
				_enter(State.STUNNED)
			return
	if _run >= _line_length - REACH_PLAYER or _state_time > CHARGE_MOST / (CHARGE_SPEED * pace) + 0.5:
		_end_charge()
		velocity *= 0.3
		_enter(State.STALKING)


## Between where it was and where it is, so that it cannot jump over anybody.
func _ram(from: Vector3) -> void:
	if _has_rammed:
		return
	var at: Vector3 = player.global_position
	var near: Vector3 = Geometry3D.get_closest_point_to_segment(Vector3(at.x, global_position.y, at.z),
			from, global_position)
	# Only on the line that was drawn.
	var on_line: Vector3 = Vector3(at.x - _start.x, 0.0, at.z - _start.z)
	var along: float = on_line.dot(_heading)
	if along < 0.0 or along > _line_length or (on_line - _heading * along).length() > REACH_PLAYER:
		return
	if Vector2(at.x - near.x, at.z - near.z).length() < REACH_PLAYER and absf(at.y - near.y) < 2.0:
		_has_rammed = true
		rammed.emit(from, DAMAGE)


func _end_charge() -> void:
	_stop_charging()
	_cool = HUNT_SECONDS * difficulty.rest


## The line goes, whatever stops it.
func _stop_charging() -> void:
	super()
	if _line != null:
		_line.hide()


## A red strip on the floor as far as it can run into anybody; inside it, one that grows
## with the warning.
func _show_line(progress: float) -> void:
	if _line == null:
		_build_line()
	_light_weapon(progress)
	var length: float = maxf(_line_length - _run, 0.1)
	var from: Vector3 = Vector3(global_position.x, global_position.y - CENTER + LINE_HEIGHT, global_position.z)
	_line.global_transform = Transform3D(Basis.looking_at(_heading), from)
	_line.show()
	for edge: int in 2:
		var strip: MeshInstance3D = _line.get_child(edge) as MeshInstance3D
		strip.scale = Vector3(0.14, 0.02, length)
		strip.position.x = REACH_PLAYER * (edge * 2.0 - 1.0)
	_fill.scale = Vector3(REACH_PLAYER * 2.0, 0.01, maxf(length * progress, 0.05))


func _build_line() -> void:
	if _line_mesh == null:
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3.ONE
		for alpha: float in [0.9, 0.34] as Array[float]:
			var tool: SurfaceTool = SurfaceTool.new()
			tool.append_from(box, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.5)))
			tool.set_material(light_material(Color(1.0, 0.03, 0.01), 1.2, alpha))
			if _edge_mesh == null:
				_edge_mesh = tool.commit()
			else:
				_line_mesh = tool.commit()
	_line = Node3D.new()
	_line.top_level = true
	_line.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_line)
	for mesh: Mesh in [_edge_mesh, _edge_mesh, _line_mesh] as Array[Mesh]:
		var strip: MeshInstance3D = MeshInstance3D.new()
		strip.mesh = mesh
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_line.add_child(strip)
	_fill = _line.get_child(2) as MeshInstance3D


func _weigh(damage: float, _from: Vector3, _at: Vector3) -> float:
	if state != State.STUNNED:
		return damage
	weak_hit.emit(self, global_position)
	return damage * STUN_FACTOR


func _react(damage: float, from: Vector3) -> void:
	# Nothing stops its charge, nor wakes it up.
	if state == State.CHARGING or state == State.STUNNED:
		return
	if state == State.AIMING:
		# It braces itself: a push would drag along the line that it has marked.
		if damage < STAGGER_DAMAGE:
			return
		_end_charge()
		_enter(State.STALKING)
	velocity += from.direction_to(global_position) * 5.0


## For the loading screen: its line too.
func show_warning(target: Vector3) -> void:
	super(target)
	_line_length = CHARGE_LEAST
	_show_line(0.5)


## It crouches before it charges, and hangs its head while it is stunned.
func _pose() -> void:
	var pitch: float = 0.0
	var roll: float = 0.0
	var lift: float = 0.04 * sin(_time * 17.0) if state == State.STALKING else 0.0
	if state == State.AIMING:
		pitch = -0.22
		lift = -0.08 + 0.02 * sin(_time * 50.0)
	elif state == State.STUNNED:
		pitch = -0.35
		roll = 0.22 * sin(_time * 6.0)
		lift = -0.15
	_model.rotation = Vector3(pitch, 0.0, roll)
	_model.position.y = lift
