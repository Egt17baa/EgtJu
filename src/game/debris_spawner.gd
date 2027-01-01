class_name DebrisSpawner
extends Node3D
## Keeps the place stocked with debris. All the pieces are its children.
## Place it after the arena and the player in the tree.

const REFILL_SECONDS: float = 1.5
const PLAYER_CLEARANCE: float = 6.0
## Free space around each piece, besides its own radius.
const PIECE_GAP: float = 0.8
const EDGE_GAP: float = 1.0
const OBSTACLE_GAP: float = 0.4
const DROP_HEIGHT: float = 9.0
const PLACE_ATTEMPTS: int = 12
## A piece may go through a wall. After this long where nobody can take it, it comes back.
const LOST_SECONDS: float = 2.0
## All of them are looked at in this time, a few in each tick: where a piece is takes a while to tell.
const LOST_CHECK_SECONDS: float = 0.5
## Each time that they are looked at, how many come back at most: making them all at once is noticed.
const MOST_BACK: int = 3
## Most pieces alive at the same time, in any state. The same with any graphics quality:
## they are ammunition, and how hard the game is cannot depend on that.
const MAX_COUNT: int = 40
## In the order of Debris.Kind. Scrap only comes from destroyed drones.
const WEIGHTS: PackedFloat32Array = [45.0, 30.0, 18.0, 7.0]

@export var arena: Place
@export var player: Player
var max_count: int = MAX_COUNT
## How often each kind comes: WEIGHTS, unless somebody wants another mixture.
var weights: PackedFloat32Array = WEIGHTS

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _refill_time: float = 0.0
var _check_time: float = 0.0
## The next one to look at, how many have come back since the first one, and the kinds that found no place.
var _next: int = 0
var _back: int = 0
var _without_room: Array[Debris.Kind] = []
## How many are still to come. One in each tick.
var _missing: int = 0


func _ready() -> void:
	_rng.seed = randi()
	# Internal: all the other children are pieces.
	add_child(DebrisView.new(), false, Node.INTERNAL_MODE_BACK)
	_refill(0.0)


func _physics_process(delta: float) -> void:
	_check_time += delta
	if _check_time >= LOST_CHECK_SECONDS:
		_check_time -= LOST_CHECK_SECONDS
		_next = 0
		_back = 0
		_without_room.clear()
	_look_at_some(ceili(get_child_count() * delta / LOST_CHECK_SECONDS))
	_refill_time += delta
	if _refill_time >= REFILL_SECONDS:
		_refill_time = 0.0
		var count: int = _count()
		# Scrap comes even if there is nothing loose to take away.
		for i: int in count - max_count:
			_remove_farthest_loose()
		_missing = max_count - count
	if _missing > 0:
		_missing -= 1
		if _count() < max_count:
			_drop_any(DROP_HEIGHT)


## A small piece that jumps out of something destroyed. When the place is full it
## takes the place of the loose piece farthest from the player.
func spawn_scrap(at: Vector3) -> void:
	if _count() >= max_count:
		_remove_farthest_loose()
	var spread: Vector3 = Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
	var piece: Debris = Debris.create(Debris.Kind.SCRAP)
	_place(piece, at + spread * 0.4)
	piece.linear_velocity = spread * 4.0 + Vector3.UP * _rng.randf_range(3.0, 6.0)
	piece.angular_velocity = Vector3(_rng.randf_range(-9, 9), _rng.randf_range(-9, 9), _rng.randf_range(-9, 9))


## A piece that is already on the floor there, at (x, z) of at. When the place is full it
## takes the place of the loose piece farthest from the player. height: it falls from there, or
## from under the ceiling.
func drop_at(kind: Debris.Kind, at: Vector3, variant: int = -1, height: float = 0.0) -> Debris:
	if _count() >= max_count:
		_remove_farthest_loose()
	var piece: Debris = Debris.create(kind, variant)
	at = Vector3(at.x, arena.floor_height(at) + piece.size.y / 2.0 + 0.02, at.z)
	_place(piece, at if height <= 0.0 else Place.below_ceiling(arena, at, height))
	return piece


## All new, for a new place. The vortex must have let go of its pieces.
func restock() -> void:
	_missing = 0
	for piece: Node in get_children():
		# Out at once: a piece takes up its place for as long as it is in the tree.
		remove_child(piece)
		piece.queue_free()
	_refill(0.0)


func _look_at_some(count: int) -> void:
	for i: int in count:
		if _next >= get_child_count():
			return
		_bring_back(get_child(_next) as Debris)
		_next += 1


## If it is lost, another one like it falls on a free place. If there is none now, it is tried again. Looking for a
## place costs as well: a kind that finds none waits until the next time.
func _bring_back(piece: Debris) -> void:
	if piece.is_queued_for_deletion():
		return
	if piece.state != Debris.State.LOOSE or arena.is_inside(piece.global_position):
		piece.lost_time = 0.0
		return
	piece.lost_time += LOST_CHECK_SECONDS
	if piece.lost_time < LOST_SECONDS or _back >= MOST_BACK or piece.kind in _without_room:
		return
	if _drop(piece.kind, DROP_HEIGHT):
		piece.queue_free()
		_back += 1
	else:
		_without_room.append(piece.kind)


func _refill(height: float) -> void:
	for i: int in max_count - _count():
		_drop_any(height)


func _drop_any(height: float) -> void:
	_drop(_rng.rand_weighted(weights) as Debris.Kind, height)


## Returns false if it found no place.
func _drop(kind: Debris.Kind, height: float) -> bool:
	var at: Vector3 = _free_place(Debris.footprint_radius(kind))
	if at == Vector3.INF:
		return false
	var piece: Debris = Debris.create(kind)
	at.y += piece.size.y / 2.0 + 0.02
	_place(piece, at if height <= 0.0 else Place.below_ceiling(arena, at, height))
	return true


func _place(piece: Debris, at: Vector3) -> void:
	piece.position = at
	piece.rotation.y = _rng.randf_range(-PI, PI)
	add_child(piece)


## Vector3.INF if there was no luck: the next refill will try again.
func _free_place(radius: float) -> Vector3:
	for attempt: int in PLACE_ATTEMPTS:
		var at: Vector3 = arena.random_point(_rng, radius + EDGE_GAP, radius + OBSTACLE_GAP)
		if _is_free(at, radius):
			return at
	return Vector3.INF


func _is_free(at: Vector3, radius: float) -> bool:
	if _flat_distance(at, player.global_position) < PLAYER_CLEARANCE + radius:
		return false
	for piece: Debris in Debris.active:
		var apart: float = radius + Debris.footprint_radius(piece.kind) + PIECE_GAP
		if _flat_distance(at, piece.global_position) < apart:
			return false
	return true


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Pieces that are about to be freed no longer count.
func _count() -> int:
	var count: int = 0
	for piece: Node in get_children():
		if not piece.is_queued_for_deletion():
			count += 1
	return count


func _remove_farthest_loose() -> void:
	var farthest: Debris = null
	var longest: float = -1.0
	for child: Node in get_children():
		var piece: Debris = child as Debris
		if piece.state != Debris.State.LOOSE or piece.is_queued_for_deletion():
			continue
		var distance: float = piece.global_position.distance_squared_to(player.global_position)
		if distance > longest:
			farthest = piece
			longest = distance
	if farthest != null:
		# Not free(): it may be the piece whose impact brought us here.
		farthest.queue_free()
