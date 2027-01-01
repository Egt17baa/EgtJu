class_name Player
extends CharacterBody3D
## The character. It only obeys its intent, whoever writes it.

## After moving the player at once, for whoever follows it.
signal teleported

const BASE_SPEED: float = 9.0
const ACCELERATION: float = 90.0
const LAYER_PLAYER: int = 4
const VORTEX_HEIGHT: float = 1.4
const MIN_PITCH: float = deg_to_rad(-50.0)
const MAX_PITCH: float = deg_to_rad(25.0)
const START_PITCH: float = deg_to_rad(-9.0)
## Of the character when the vortex takes it, in metres.
const LIFT: float = 0.45
## How far a blow throws the player, and how long it takes. It is felt, and changes nothing:
## it is less than what they walk in that time.
const SHOVE_METRES: float = 0.45
const SHOVE_SECONDS: float = 0.14
## How soon the view follows them up and down, in seconds, also in the comfort mode; and the most that it stays behind.
const EYE_SECONDS: float = 0.06
const CALM_EYE_SECONDS: float = 0.1
const EYE_MOST: float = 2.0
const CONTACT_SIZE: Vector2 = Vector2(1.2, 1.2)

var intent: PlayerIntent = PlayerIntent.new()
var speed_multiplier: float = 1.0
## Without any load. An upgrade raises it.
var base_speed: float = BASE_SPEED
## What drags them along the floor, in m/s. It never takes more than half of the speed they
## walk with: any way that they go, they get there, and standing still they stay.
var pull: Vector3 = Vector3.ZERO
## What takes them along the floor, in m/s, walking or not: against this one they can lose.
var drag: Vector3 = Vector3.ZERO
## The same, of the place itself, whatever is going on in it.
var tide: Vector3 = Vector3.ZERO
## The fastest that they walk, in m/s, with any upgrade: in a step of the story, and in a place.
var speed_limit: float = INF
var ground_limit: float = INF
## Off the floor: whoever set it moves them on every tick, and tells it with velocity. They only look around.
var is_carried: bool = false:
	set(value):
		is_carried = value
		if not value:
			velocity = Vector3.ZERO
			_walk = Vector3.ZERO
## What a zone of gravity does to them. It lasts for one tick: whoever goes on doing it, says it in each one.
## lift: the vertical speed that holds them up; NAN: nothing does. weight: times what they usually fall. burden: times
## what they usually walk. grip: how soon they get to the speed that they want, from the usual one.
var lift: float = NAN
var weight: float = 1.0
var burden: float = 1.0
var grip: float = 1.0
## The same, of something large that comes down on them: how fast it pushes them out, over the floor.
var swept: Vector3 = Vector3.ZERO
var _is_contact_seen: bool = true
## Where the player looks, in radians. Yaw 0 is -Z, and grows to the left.
var look_yaw: float = 0.0
var look_pitch: float = START_PITCH
## Only what is seen. In one of the endings they leave it behind.
var has_glove: bool = true:
	set(value):
		has_glove = value
		_body.has_glove = value

## The height that the view goes by, and the aim with it: that of their feet, but it neither starts nor stops at once.
var eye_y: float = 0.0
var _eye_speed: float = 0.0

## Only what they walk, without the pull.
var _walk: Vector3 = Vector3.ZERO
## Nothing pulled at them in the last tick.
var _is_free: bool = true
var _shove: Vector3 = Vector3.ZERO
var _shove_time: float = 0.0
var _body: PlayerModel = PlayerModel.new()
var _contact: MeshInstance3D = Look.contact_shadow(CONTACT_SIZE)


func _init() -> void:
	add_child(_body)
	add_child(_contact)


func _ready() -> void:
	collision_layer = LAYER_PLAYER
	collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = 0.9
	add_child(collider)


func _physics_process(delta: float) -> void:
	_move(delta)
	_follow_height(delta)


## A spring that does not bounce.
func _follow_height(delta: float) -> void:
	var gap: float = global_position.y - eye_y
	if absf(gap) > EYE_MOST:
		eye_y = global_position.y - signf(gap) * EYE_MOST
		gap = signf(gap) * EYE_MOST
	var rate: float = 1.0 / (CALM_EYE_SECONDS if Settings.data.comfort else EYE_SECONDS)
	# Solved, and not added up: it does not depend on the ticks.
	var fade: float = exp(-rate * delta)
	var push: float = (_eye_speed - rate * gap) * delta
	eye_y = global_position.y + (push - gap) * fade
	_eye_speed = (_eye_speed - rate * push) * fade


func _move(delta: float) -> void:
	look_yaw = wrapf(look_yaw - intent.look.x, -PI, PI)
	look_pitch = clampf(look_pitch + intent.look.y, MIN_PITCH, MAX_PITCH)

	if is_carried:
		_body.follow(velocity, look_yaw, look_pitch, intent.absorb, delta)
		_show_contact()
		_shed_field()
		return
	var wanted: Vector3 = wish() * minf(base_speed * speed_multiplier, minf(speed_limit, ground_limit)) * burden
	# What the pull adds must not add up from one tick to the next.
	var was_free: bool = _is_free
	_is_free = pull == Vector3.ZERO and drag == Vector3.ZERO and tide == Vector3.ZERO and swept == Vector3.ZERO
	var before: Vector3 = Vector3(velocity.x, 0.0, velocity.z) if was_free and _is_free else _walk
	_walk = before.move_toward(wanted, ACCELERATION * grip * delta)
	var ground: Vector3 = _walk + pull.limit_length(_walk.length() / 2.0) + drag + tide + swept
	velocity = Vector3(ground.x, lift if is_finite(lift) else velocity.y + get_gravity().y * weight * delta, ground.z)
	_shed_field()
	move_and_slide()
	_show_contact()
	_give_way(delta)
	_body.follow(velocity, look_yaw, look_pitch, intent.absorb, delta)


## The zone that they are in says it again on the next tick, if they still are.
func _shed_field() -> void:
	lift = NAN
	weight = 1.0
	burden = 1.0
	grip = 1.0
	swept = Vector3.ZERO


## In the air there is nothing under their feet.
func _show_contact() -> void:
	var is_seen: bool = is_on_floor() and not is_carried
	if is_seen != _is_contact_seen:
		_is_contact_seen = is_seen
		_contact.scale = Vector3(CONTACT_SIZE.x, 1.0, CONTACT_SIZE.y) * (1.0 if is_seen else 0.01)


## Moves the player at once, without sweeping across the space in between.
func teleport(to: Vector3) -> void:
	global_position = to
	eye_y = to.y
	_eye_speed = 0.0
	velocity = Vector3.ZERO
	_walk = Vector3.ZERO
	_shove_time = 0.0
	_body.snap(look_yaw)
	reset_physics_interpolation()
	teleported.emit()


## A blow that came from there. Whoever steers does not notice: it neither changes the
## velocity nor what the enemies believe that it is.
func shove(from: Vector3) -> void:
	_shove = ((global_position - from) * Vector3(1, 0, 1)).normalized()
	_shove_time = SHOVE_SECONDS


## Whoever loses the control stays where they are.
func stand_firm() -> void:
	_shove_time = 0.0


## Fast at first. Whatever solid is behind stops it, and so does the edge of the floor.
func _give_way(delta: float) -> void:
	if _shove_time <= 0.0:
		return
	var left: float = _shove_time / SHOVE_SECONDS
	_shove_time = maxf(_shove_time - delta, 0.0)
	var after: float = _shove_time / SHOVE_SECONDS
	var step: Vector3 = _shove * SHOVE_METRES * (left * left - after * after)
	if not _has_floor(global_position + step) or move_and_collide(step) != null:
		_shove_time = 0.0


func _has_floor(at: Vector3) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.5, Level.LAYER_WORLD)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Only what is seen: from 0, whole, to 1, swallowed by something at that point.
func show_swallowed(amount: float, by: Vector3) -> void:
	var left: float = 1.0 - clampf(amount, 0.0, 1.0)
	_body.visible = left > 0.0
	_contact.visible = left > 0.5
	_body.show_dying(1.0 - left)
	# At first it resists, whole and off the floor. It stretches as it goes in.
	var pulled: float = pow(1.0 - left, 3.0)
	_body.position = to_local(by) * pulled + Vector3.UP * LIFT * smoothstep(0.0, 0.4, 1.0 - left) * left
	var thin: float = smoothstep(0.0, 0.6, left)
	_body.scale = Vector3(thin, lerpf(sqrt(left), 1.0, thin), thin).max(Vector3.ONE * 0.01)


## Where its legs point.
func body_yaw() -> float:
	return _body.rotation.y


func vortex_center() -> Vector3:
	return global_position + Vector3.UP * VORTEX_HEIGHT


## Which way they want to walk, over the floor, and how much, from 0 to 1.
func wish() -> Vector3:
	var move: Vector2 = intent.move.limit_length()
	return Basis(Vector3.UP, look_yaw) * Vector3(move.x, 0.0, -move.y)


## Unit vector towards the center of the screen.
func aim_direction() -> Vector3:
	return Basis.from_euler(Vector3(look_pitch, look_yaw, 0.0)) * Vector3.FORWARD


## Only what is seen: how full the vortex is, and how close to bursting.
func show_load(ratio: float, overload: float) -> void:
	_body.load_ratio = ratio
	_body.overload = overload


## Only what is seen, from 0 to 1.
func show_health(ratio: float) -> void:
	_body.health = ratio


## Where the light of the glove is, in world space: everything the vortex does comes from it.
func glove_position() -> Vector3:
	return _body.glove_position()


func glove_color() -> Color:
	return _body.glove_color()


func show_launch() -> void:
	_body.show_launch()


func show_pointing(seconds: float) -> void:
	_body.show_pointing(seconds)


## from: where the blow came from.
func show_hurt(from: Vector3) -> void:
	_body.show_hurt(from)
