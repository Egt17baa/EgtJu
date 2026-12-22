class_name DebrisSpawner
extends Node3D
## Keeps the roof stocked with debris. All the pieces are its children.
## Place it after the arena and the player in the tree.

const REFILL_SECONDS: float = 1.5
const PLAYER_CLEARANCE: float = 6.0
const PIECE_CLEARANCE: float = 2.2
const EDGE_MARGIN: float = 2.0
const DROP_HEIGHT: float = 9.0
const PLACE_ATTEMPTS: int = 12
## Below the roof: a piece that went over the barrier.
const LOST_HEIGHT: float = -4.0
## In the order of Debris.Kind. Scrap only comes from destroyed drones.
const WEIGHTS: PackedFloat32Array = [45.0, 30.0, 18.0, 7.0]

@export var arena: Arena
@export var player: Player
## Most pieces alive at the same time, in any state.
var max_count: int = 40 if OS.has_feature("mobile") else 80

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _refill_time: float = 0.0


func _ready() -> void:
	_rng.randomize()
	_refill(0.0)


func _physics_process(delta: float) -> void:
	_refill_time += delta
	if _refill_time < REFILL_SECONDS:
		return
	_refill_time = 0.0
	for piece: Node in get_children():
		if (piece as Debris).position.y < LOST_HEIGHT:
			piece.queue_free()
	_refill(DROP_HEIGHT)


## A small piece that jumps out of something destroyed. When the roof is full it
## takes the place of the loose piece farthest from the player.
func spawn_scrap(at: Vector3) -> void:
	if get_child_count() >= max_count:
		_remove_farthest_loose()
	var spread: Vector3 = Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
	var piece: Debris = _spawn(Debris.Kind.SCRAP, at + spread * 0.4)
	piece.linear_velocity = spread * 4.0 + Vector3.UP * _rng.randf_range(3.0, 6.0)
	piece.angular_velocity = Vector3(_rng.randf_range(-9, 9), _rng.randf_range(-9, 9), _rng.randf_range(-9, 9))


func _refill(height: float) -> void:
	for i: int in max_count - get_child_count():
		var at: Vector3 = _free_place()
		if at != Vector3.INF:
			var kind: Debris.Kind = _rng.rand_weighted(WEIGHTS) as Debris.Kind
			_spawn(kind, at + Vector3.UP * (height + Debris.SIZES[kind].y / 2.0 + 0.02))


func _spawn(kind: Debris.Kind, at: Vector3) -> Debris:
	var piece: Debris = Debris.create(kind)
	piece.position = at
	piece.rotation.y = _rng.randf_range(-PI, PI)
	add_child(piece)
	return piece


## Vector3.INF if there was no luck: the next refill will try again.
func _free_place() -> Vector3:
	for attempt: int in PLACE_ATTEMPTS:
		var at: Vector3 = arena.random_point(_rng, EDGE_MARGIN)
		if _is_free(at):
			return at
	return Vector3.INF


func _is_free(at: Vector3) -> bool:
	if _flat_distance(at, player.global_position) < PLAYER_CLEARANCE:
		return false
	for piece: Debris in Debris.active:
		if _flat_distance(at, piece.global_position) < PIECE_CLEARANCE:
			return false
	return true


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _remove_farthest_loose() -> void:
	var farthest: Debris = null
	var longest: float = -1.0
	for child: Node in get_children():
		var piece: Debris = child as Debris
		var distance: float = piece.global_position.distance_squared_to(player.global_position)
		if piece.state == Debris.State.LOOSE and distance > longest:
			farthest = piece
			longest = distance
	if farthest != null:
		farthest.free()
