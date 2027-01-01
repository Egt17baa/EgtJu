class_name FloatingLoad
extends RefCounted
## Something large that weighs nothing, on its way through the air: it gets going little by little, does not stop at
## once, and goes over what it cannot go round. Its body is solid for the scrap and stops at the walls.

## How soon it gets to its speed over the floor, in m/s for each second, and how fast it goes up and down.
const ACCELERATION: float = 11.0
const CLIMB: float = 4.0
const TURN_RATE: float = 2.2
## It sways this much, in radians, for each m/s of its speed, and goes up and down.
const SWAY: float = 0.018
const BOB: float = 0.16
## What it cannot go through makes it go up, this far at most, over how it goes; so long after it, down again. Held for
## longer than BLOCKED_MOST it goes through, for THROUGH_SECONDS: nothing of the story waits for it.
const OVER: float = 5.0
const OVER_RATE: float = 4.0
const BLOCKED_MOST: float = 3.0
const THROUGH_SECONDS: float = 2.5

## What is seen, whose origin is on its floor and under its middle.
var view: Node3D
var body: MovingLoad
var velocity: Vector3 = Vector3.ZERO
var height: float = 0.0
var box: AABB

var _yaw: float = 0.0
var _time: float = 0.0
var _over: float = 0.0
var _blocked: float = 0.0
var _through: float = 0.0


func _init(what: Node3D, of_box: AABB, place: Node) -> void:
	view = what
	box = of_box
	body = MovingLoad.new(of_box)
	body.transform = what.global_transform.orthonormalized()
	place.add_child(body)
	height = what.global_position.y
	_yaw = what.global_rotation.y


## One tick. wanted: how fast it is asked to go, over the floor. up: the height at which its lowest part should be.
## faces: the yaw that it should have, or NAN.
func move(wanted: Vector3, up: float, faces: float, delta: float) -> void:
	_time += delta
	# With the comfort mode it stays level.
	var is_calm: bool = Settings.data.comfort
	velocity = velocity.move_toward(wanted * Vector3(1, 0, 1), ACCELERATION * delta)
	height = move_toward(height, up + _over + (0.0 if is_calm else BOB * sin(_time * 1.7)), CLIMB * delta)
	if is_finite(faces):
		_yaw += wrapf(faces - _yaw, -PI / 2.0, PI / 2.0) * (1.0 - exp(-TURN_RATE * delta))
	var side: Vector3 = velocity.cross(Vector3.UP) * (0.0 if is_calm else SWAY)
	var turned: Basis = Basis(Vector3.UP, _yaw)
	if side.length() > 0.001:
		turned = Basis(side.normalized(), -side.length()) * turned
	var before: Vector3 = body.global_position
	body.global_basis = turned
	var way: Vector3 = velocity * delta + Vector3.UP * (height - before.y)
	_through = maxf(_through - delta, 0.0)
	if _blocked > BLOCKED_MOST:
		_blocked = 0.0
		_through = THROUGH_SECONDS
	if _through > 0.0:
		body.go(Transform3D(turned, before + way))
	else:
		body.fly(way)
	var gone: Vector3 = (body.global_position - before) * Vector3(1, 0, 1)
	var is_blocked: bool = wanted.length() > 1.0 and gone.length() < velocity.length() * delta * 0.4
	_over = move_toward(_over, OVER if is_blocked else 0.0, OVER_RATE * (1.0 if is_blocked else 0.25) * delta)
	_blocked = _blocked + delta if is_blocked else maxf(_blocked - delta * 2.0, 0.0)
	height = body.global_position.y
	if is_blocked:
		velocity = velocity.limit_length(3.0)
	view.global_transform = body.global_transform


## To an exact place, whatever there is.
func put(at: Transform3D) -> void:
	body.go(at)
	view.global_transform = body.global_transform
	height = at.origin.y


func free_body() -> void:
	if is_instance_valid(body):
		body.queue_free()


## Of what is seen of something, in its own space.
static func box_of(what: Node3D) -> AABB:
	var whole: AABB = AABB()
	var inside: Transform3D = what.global_transform.affine_inverse()
	for part: Node in what.find_children("*", "VisualInstance3D", true, false):
		var seen: VisualInstance3D = part as VisualInstance3D
		if seen is Light3D or seen.name == &"ContactShadow":
			continue
		var its: AABB = inside * seen.global_transform * seen.get_aabb()
		whole = its if whole.size == Vector3.ZERO else whole.merge(its)
	return AABB(whole.position * what.global_basis.get_scale(), whole.size * what.global_basis.get_scale())
