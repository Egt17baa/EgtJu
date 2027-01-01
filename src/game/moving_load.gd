class_name MovingLoad
extends AnimatableBody3D
## The body of something large that is on its way: loose scrap, launched pieces and wreckage meet it as they would a
## wall, and what orbits a vortex goes round it. The player and the camera do not: a body that closes on a character
## pushes them through the floor, so whoever moves it keeps them apart. Whoever makes it calls go() in each tick.

const LAYER: int = 128
## Deeper than this in it, for so many ticks in a row, a piece has nowhere to go: it is taken out by hand.
const TRAPPED: float = 0.05
const TRAPPED_TICKS: int = 3
const GAP: float = 0.04
## What it shoves never goes faster than this, in m/s.
const MOST_SPEED: float = 9.0

static var active: Array[MovingLoad] = []

## Of the box that covers it, in its own space.
var half: Vector3 = Vector3.ONE
var middle: Vector3 = Vector3.ZERO
## It is up where nothing lies, and stays there: what is on the floor does not have to look at it.
var is_out_of_reach: bool = false
## How long each piece has been too deep in it, by its id.
var _deep: Dictionary[int, int] = {}


## box: of what is seen, in the space of the load.
func _init(box: AABB = AABB(Vector3.ONE * -0.5, Vector3.ONE)) -> void:
	name = "MovingLoad"
	collision_layer = LAYER
	collision_mask = 0
	sync_to_physics = false
	half = box.size / 2.0
	middle = box.get_center()
	var collider: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = box.size
	collider.shape = shape
	collider.position = middle
	add_child(collider)


func _enter_tree() -> void:
	active.append(self)


func _exit_tree() -> void:
	active.erase(self)


## To where it is now. What was still beside it wakes up, and what is trapped is taken out.
func go(to: Transform3D) -> void:
	global_transform = to.orthonormalized()
	var reach: float = half.length() + 1.5
	for piece: Debris in Debris.active:
		if piece.state != Debris.State.LOOSE or piece.global_position.distance_to(global_position + middle) > reach:
			continue
		piece.sleeping = false
		if piece.linear_velocity.length() > MOST_SPEED and depth(piece) > 0.0:
			piece.linear_velocity = piece.linear_velocity.limit_length(MOST_SPEED)
		_watch(piece)


## As far that way as what is solid lets it, sliding along it. What is left of the way does not add up. The limits that
## are not seen, over what players must not climb, are not for it.
func fly(way: Vector3) -> void:
	const TIMES: int = 3
	collision_mask = Level.LAYER_WORLD | LAYER
	for i: int in TIMES:
		var hit: KinematicCollision3D = move_and_collide(way, false, 0.02)
		if hit == null:
			break
		way = hit.get_remainder().slide(hit.get_normal())
	collision_mask = 0
	go(global_transform)


## A point outside it, the nearest one to that: for something with that radius.
func keep_out(at: Vector3, radius: float) -> Vector3:
	var local: Vector3 = global_transform.affine_inverse() * at - middle
	var room: Vector3 = half + Vector3.ONE * radius - local.abs()
	if minf(room.x, minf(room.y, room.z)) <= 0.0:
		return at
	var axis: int = room.min_axis_index()
	if axis == Vector3.AXIS_Y and local.y < 0.0:
		# Not under the floor.
		axis = Vector3.AXIS_X if room.x < room.z else Vector3.AXIS_Z
	local[axis] = (1.0 if local[axis] >= 0.0 else -1.0) * (half[axis] + radius)
	return global_transform * (local + middle)


func _watch(piece: Debris) -> void:
	var id: int = piece.get_instance_id()
	if depth(piece) <= TRAPPED:
		_deep.erase(id)
		return
	_deep[id] = _deep.get(id, 0) + 1
	if _deep[id] >= TRAPPED_TICKS:
		_deep.erase(id)
		_take_out(piece)


## How far into it that piece is.
func depth(piece: Debris) -> float:
	return BoxOverlap.depth(global_transform.translated_local(middle), half, piece.global_transform.orthonormalized(), piece.size / 2.0)


## By the nearest of its sides where there is room, or over it.
func _take_out(piece: Debris) -> void:
	var local: Vector3 = global_transform.affine_inverse() * piece.global_position - middle
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = piece.shape()
	query.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER | LAYER
	var best: Vector3 = Vector3.INF
	var nearest: float = INF
	var radius: float = piece.size.length() / 2.0 + GAP
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.UP] as Array[Vector3]:
		var out: Vector3 = local
		var axis: int = way.abs().max_axis_index()
		out[axis] = way[axis] * (half[axis] + radius)
		var at: Vector3 = global_transform * (out + middle)
		var far: float = at.distance_to(piece.global_position) * (2.0 if way == Vector3.UP else 1.0)
		if far >= nearest:
			continue
		query.transform = Transform3D(piece.global_basis, at)
		if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			best = at
			nearest = far
	if best.is_finite():
		piece.global_position = best
		piece.linear_velocity = Vector3.ZERO
		piece.angular_velocity = Vector3.ZERO
