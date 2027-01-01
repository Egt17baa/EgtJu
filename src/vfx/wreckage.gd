class_name Wreckage
extends Node3D
## The large pieces that robots leave: they fly off, bounce, and stay where they stop. Only
## the ones that move are bodies. Once still, each one is an item among those of its kind,
## which are drawn all at once and cost nothing more. The numbers are fixed: when there are
## too many, the oldest sink into the floor.

## A piece has met something, with that much weight, from 0 to 1.
signal touched(at: Vector3, weight: float)

## Of each machine, in its own metal, with its own textures.
const PIECES: Array[MeshLibrary] = [
	preload("res://assets/vortice/characters/sentinel_pieces.res"),
	preload("res://assets/vortice/characters/drone_pieces.res"),
	preload("res://assets/vortice/characters/hunter_pieces.res"),
	preload("res://assets/vortice/characters/sniper_pieces.res"),
	preload("res://assets/vortice/characters/escort_pieces.res"),
	preload("res://assets/vortice/characters/miniboss_pieces.res"),
	preload("res://assets/vortice/characters/guardian_pieces.res"),
]
const BODIES: int = 64
const BODIES_LOW: int = 14
## Still, of each kind.
const RESTING: int = 26
const RESTING_LOW: int = 5
## How long a piece can take to stop.
const SECONDS: float = 7.0
## Slower than this for so long, it has stopped.
const STILL: float = 0.12
const STILL_SECONDS: float = 0.25
## Slower than this, it can be left where it is if its body is needed.
const SLOW: float = 1.0
## Lying on what is not seen, it falls through it, and has this long to stop again.
const LET_GO_SECONDS: float = 3.0
## From a piece to what holds it, further than its own size.
const HELD: float = 0.25
const SPEED: float = 6.5
const SPIN: float = 9.0
const FALL: float = 2.0
## Of the box of a piece, that its collider takes.
const FILL: float = 0.75
## How near the hit a part has to be to get all of its push.
const HIT_REACH: float = 1.7
## It bursts from here: this high over the feet of what stands, and for what flies, whose origin is in its middle, this much under
## the middle of its pieces, so that they go up.
const HEART: float = 0.7
const HEART_UNDER: float = 0.1
## Of its speed when it breaks up, what each part keeps; all of it if it is not here.
const WEIGHTS: Dictionary[StringName, float] = {
	&"drone_body": 0.5, &"miniboss_body": 0.4, &"miniboss_arm_l": 0.75, &"miniboss_arm_r": 0.75,
}
const HEAT: float = 0.25
const HEAT_RATE: float = 1.8
## A change of speed smaller than this is not a blow, and one of this much is the heaviest.
const TOUCH: Vector2 = Vector2(1.6, 9.0)
const TOUCHES: int = 3
const SINK_SECONDS: float = 2.0
const SINK_DEPTH: float = 1.0
## Below this, it has fallen out of the place.
const LOWEST: float = -20.0
const MASK: int = Level.LAYER_WORLD | Level.LAYER_BARRIER | MovingLoad.LAYER
## What lies still wakes up when something large is about to reach it: how near, besides its own size, and every how many ticks it is looked at.
const WAKE_ROOM: float = 0.3
const WAKE_TICKS: int = 3

## Set by the director.
static var few_pieces: bool = false

static var _shapes: Dictionary[StringName, Shape] = {}


## What each kind is like, at hand: asking the library for it takes longer than throwing it.
class Shape:
	var mesh: Mesh
	var origin: Vector3
	## Of its whole machine: where it bursts from.
	var heart: Vector3
	var size: Vector3
	var material: ShaderMaterial


class Piece:
	var body: RigidBody3D
	var box: BoxShape3D
	var visual: MeshInstance3D
	var kind: StringName
	var age: float = INF
	var still: float = 0.0
	var speed: Vector3
	var touches: int = 0
	var seed: float = 0.0
	## Only what is seen holds it.
	var is_let_go: bool = false


## The ones of a kind that lie still.
class Pile:
	var node: MultiMeshInstance3D
	var places: Array[Transform3D] = []
	## Seconds that each one has been sinking; negative if it is not.
	var sunk: PackedFloat32Array = []
	var next: int = 0
	var used: int = 0
	var is_sinking: bool = false


var _pieces: Array[Piece] = []
var _next: int = 0
## The last tick in which every body was taken by something new.
var _full_tick: int = -1
var _piles: Dictionary[StringName, Pile] = {}
var _query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	_query.collision_mask = Level.LAYER_WORLD
	if _shapes.is_empty():
		_prepare()
	for i: int in BODIES:
		_pieces.append(_add_piece())
	for kind: StringName in _shapes:
		_piles[kind] = _add_pile(kind)


func _physics_process(delta: float) -> void:
	for piece: Piece in _pieces:
		if piece.age != INF:
			_follow(piece, delta)
	if not MovingLoad.active.is_empty() and Engine.get_physics_frames() % WAKE_TICKS == 0:
		for load: MovingLoad in MovingLoad.active:
			_give_way(load)


func _process(delta: float) -> void:
	for kind: StringName in _piles:
		if _piles[kind].is_sinking:
			_sink(_piles[kind], delta)


## Breaks a robot into those parts. at: where its model stood; push: where the hit went;
## touch: where it was, as the parts of that side go the furthest.
func break_up(parts: Array[StringName], at: Transform3D, push: Vector3, touch: Vector3 = Vector3.INF, power: float = 1.0) -> void:
	for kind: StringName in parts:
		if few_pieces and (kind.contains("leg_") or kind.ends_with("tank")):
			continue
		throw(kind, at, push, touch, power)


## With fewer allowed, the ones that are too many sink.
func apply_quality() -> void:
	var most: int = RESTING_LOW if few_pieces else RESTING
	for kind: StringName in _piles:
		var pile: Pile = _piles[kind]
		for i: int in range(most, pile.used):
			pile.sunk[i] = maxf(pile.sunk[i], 0.0)
			pile.is_sinking = true


## Gives back the body, which others can follow, or null if every one is taken by what has
## been thrown in this same tick.
func throw(kind: StringName, at: Transform3D, push: Vector3, touch: Vector3 = Vector3.INF, power: float = 1.0) -> Node3D:
	var piece: Piece = _choose()
	if piece == null:
		return null
	if piece.age != INF and piece.speed.length() < SLOW:
		_leave(piece)
	var shape: Shape = _shapes[kind]
	var place: Vector3 = at * shape.origin
	piece.seed = randf()
	_embody(piece, kind, Transform3D(at.basis.orthonormalized(), place), at.basis.get_scale().x)
	piece.visual.set_instance_shader_parameter(&"heat", HEAT)
	var near: float = clampf(1.0 - place.distance_to(touch) / HIT_REACH, 0.0, 1.0) if touch.is_finite() else 0.4
	var out: Vector3 = (place - at * shape.heart).normalized()
	piece.speed = (out * randf_range(0.5, 1.0) + push.limit_length(1.0) * (0.5 + 1.1 * near)
			+ Vector3.UP * randf_range(0.35, 0.9)) * SPEED * power * WEIGHTS.get(kind, 1.0)
	piece.body.linear_velocity = piece.speed
	piece.body.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) \
			* SPIN * WEIGHTS.get(kind, 1.0)
	return piece.body


## Its body becomes that kind, there. grown: how large it is, from the usual one.
func _embody(piece: Piece, kind: StringName, at: Transform3D, grown: float) -> void:
	var shape: Shape = _shapes[kind]
	piece.kind = kind
	piece.age = 0.0
	piece.still = 0.0
	piece.touches = 0
	piece.is_let_go = false
	piece.body.collision_mask = MASK
	piece.box.size = shape.size * grown * FILL
	piece.visual.mesh = shape.mesh
	piece.visual.material_override = shape.material
	piece.visual.scale = Vector3.ONE * grown
	piece.visual.set_instance_shader_parameter(&"seed", piece.seed)
	# In this order: while frozen, a new transform waits for the next step.
	piece.body.freeze = false
	piece.body.process_mode = Node.PROCESS_MODE_INHERIT
	piece.body.global_transform = at
	piece.body.reset_physics_interpolation()
	piece.body.show()


## Leaves one there, as if it had always been.
func lay(kind: StringName, at: Transform3D) -> void:
	_add_to_pile(kind, at, randf())


## Leaves one of each kind there, to have them all drawn once: the first one that falls in the game must not wait for anything.
func lay_all(at: Transform3D) -> void:
	for kind: StringName in _piles:
		lay(kind, at)


func clear() -> void:
	_full_tick = -1
	for piece: Piece in _pieces:
		if piece.age != INF:
			_put_away(piece)
	for kind: StringName in _piles:
		var pile: Pile = _piles[kind]
		pile.next = 0
		pile.used = 0
		pile.is_sinking = false
		_show(pile)


static func has_piece(kind: StringName) -> bool:
	if _shapes.is_empty():
		_prepare()
	return _shapes.has(kind)


static func mesh_of(kind: StringName) -> Mesh:
	return _shapes[kind].mesh


## Where it was in its robot.
static func origin_of(kind: StringName) -> Vector3:
	return _shapes[kind].origin


## How many are in sight.
func count() -> int:
	var total: int = moving()
	for kind: StringName in _piles:
		var pile: Pile = _piles[kind]
		for i: int in pile.used:
			total += int(pile.sunk[i] < SINK_SECONDS)
	return total


func moving() -> int:
	var total: int = 0
	for piece: Piece in _pieces:
		total += int(piece.age != INF)
	return total


## A free one, or the oldest that is almost still, or the oldest of all.
func _choose() -> Piece:
	if _full_tick == Engine.get_physics_frames():
		return null
	var most: int = BODIES_LOW if few_pieces else BODIES
	var oldest: Piece = null
	var is_slow: bool = false
	for i: int in most:
		# The quality may have gone down.
		var at: int = (_next + i) % most
		var piece: Piece = _pieces[at]
		if piece.age == INF:
			_next = (at + 1) % most
			return piece
		var slow: bool = piece.speed.length() < SLOW
		if piece.age > 0.0 and (oldest == null or (slow and not is_slow) or (slow == is_slow and piece.age > oldest.age)):
			oldest = piece
			is_slow = slow
	if oldest == null:
		_full_tick = Engine.get_physics_frames()
	return oldest


func _follow(piece: Piece, delta: float) -> void:
	piece.age += delta
	var heat: float = HEAT * exp(-HEAT_RATE * piece.age)
	piece.visual.set_instance_shader_parameter(&"heat", heat if heat > 0.02 else 0.0)
	var speed: Vector3 = piece.body.linear_velocity
	# What gravity does in a tick is no blow.
	var blow: float = (speed - piece.speed).length()
	if blow > TOUCH.x and piece.age > 0.05 and piece.touches < TOUCHES:
		piece.touches += 1
		touched.emit(piece.body.global_position, clampf((blow - TOUCH.x) / (TOUCH.y - TOUCH.x), 0.0, 1.0))
	piece.speed = speed
	var is_still: bool = speed.length() < STILL and piece.body.angular_velocity.length() < STILL * 2.0
	piece.still = piece.still + delta if is_still else 0.0
	if piece.body.global_position.y < LOWEST:
		_put_away(piece)
	elif piece.still >= STILL_SECONDS or piece.age >= SECONDS:
		_lay_down(piece)


func _lay_down(piece: Piece) -> void:
	if _is_held(piece):
		_leave(piece)
	elif piece.is_let_go:
		# Stuck somewhere in the air.
		_leave(piece, true)
	else:
		piece.is_let_go = true
		piece.age = SECONDS - LET_GO_SECONDS
		piece.still = 0.0
		piece.body.collision_mask = Level.LAYER_WORLD | MovingLoad.LAYER
		piece.body.sleeping = false
		piece.body.linear_velocity += Vector3.DOWN


## If there is something that is seen right under it.
func _is_held(piece: Piece) -> bool:
	_query.from = piece.body.global_position + Vector3.UP * 0.1
	_query.to = piece.body.global_position + Vector3.DOWN * (piece.box.size.length() / 2.0 + HELD)
	return not get_world_3d().direct_space_state.intersect_ray(_query).is_empty()


func _give_way(load: MovingLoad) -> void:
	if load.is_out_of_reach:
		return
	var middle: Vector3 = load.global_transform * load.middle
	for kind: StringName in _piles:
		var pile: Pile = _piles[kind]
		var room: float = WAKE_ROOM + _shapes[kind].size.length() / 2.0
		# Further than its corners, nothing else has to be known.
		var reach: float = (load.half + Vector3.ONE * room).length_squared()
		for i: int in pile.used:
			var at: Vector3 = pile.places[i].origin
			if pile.sunk[i] < 0.0 and middle.distance_squared_to(at) < reach and load.keep_out(at, room) != at:
				_wake(kind, pile, i)


## One of those that lie still becomes a body again, right where it is.
func _wake(kind: StringName, pile: Pile, i: int) -> void:
	var piece: Piece = _choose()
	if piece == null:
		return
	var at: Transform3D = pile.places[i]
	var grain: float = pile.node.multimesh.get_instance_custom_data(i).r
	pile.sunk[i] = SINK_SECONDS
	pile.node.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), at.origin))
	_show(pile)
	# Now that its place is free: it may be the next one to be taken.
	if piece.age != INF:
		_leave(piece)
	piece.seed = grain
	_embody(piece, kind, at.orthonormalized(), at.basis.get_scale().x)
	piece.visual.set_instance_shader_parameter(&"heat", 0.0)
	piece.speed = Vector3.ZERO
	piece.body.linear_velocity = Vector3.ZERO
	piece.body.angular_velocity = Vector3.ZERO


func _leave(piece: Piece, sinks: bool = false) -> void:
	_add_to_pile(piece.kind, piece.visual.global_transform, piece.seed, sinks)
	_put_away(piece)


## Out of the physics too.
func _put_away(piece: Piece) -> void:
	piece.age = INF
	piece.body.hide()
	piece.body.freeze = true
	piece.body.process_mode = Node.PROCESS_MODE_DISABLED


func _add_to_pile(kind: StringName, at: Transform3D, seed_value: float, sinks: bool = false) -> void:
	var pile: Pile = _piles[kind]
	var most: int = RESTING_LOW if few_pieces else RESTING
	pile.next %= most
	var i: int = pile.next
	pile.places[i] = at
	pile.sunk[i] = 0.0 if sinks else -1.0
	pile.is_sinking = pile.is_sinking or sinks
	pile.node.multimesh.set_instance_transform(i, at)
	pile.node.multimesh.set_instance_custom_data(i, Color(seed_value, 0.0, 0.0, 0.0))
	pile.next = (i + 1) % most
	pile.used = maxi(pile.used, i + 1)
	_show(pile)
	# Room for the next ones.
	for ahead: int in 2:
		var old: int = (pile.next + ahead) % most
		if old < pile.used and old != i and pile.sunk[old] < 0.0:
			pile.sunk[old] = 0.0
			pile.is_sinking = true


func _sink(pile: Pile, delta: float) -> void:
	pile.is_sinking = false
	for i: int in pile.used:
		if pile.sunk[i] < 0.0 or pile.sunk[i] >= SINK_SECONDS:
			continue
		pile.sunk[i] += delta
		pile.is_sinking = true
		var depth: float = SINK_DEPTH * smoothstep(0.0, 1.0, pile.sunk[i] / SINK_SECONDS)
		var at: Transform3D = pile.places[i].translated(Vector3.DOWN * depth)
		if pile.sunk[i] >= SINK_SECONDS:
			at = Transform3D(Basis.from_scale(Vector3.ZERO), at.origin)
		pile.node.multimesh.set_instance_transform(i, at)
	_show(pile)


## As far as the last one that lies there. With none it is not drawn at all: that would cost as much as one that is full.
func _show(pile: Pile) -> void:
	while pile.used > 0 and pile.sunk[pile.used - 1] >= SINK_SECONDS:
		pile.used -= 1
	pile.node.multimesh.visible_instance_count = pile.used
	pile.node.visible = pile.used > 0


func _add_piece() -> Piece:
	var piece: Piece = Piece.new()
	piece.body = RigidBody3D.new()
	piece.body.collision_layer = 0
	piece.body.collision_mask = MASK
	piece.body.mass = 5.0
	piece.body.gravity_scale = FALL
	piece.body.angular_damp = 1.2
	var collider: CollisionShape3D = CollisionShape3D.new()
	piece.box = BoxShape3D.new()
	collider.shape = piece.box
	piece.body.add_child(collider)
	piece.visual = MeshInstance3D.new()
	piece.visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.body.add_child(piece.visual)
	add_child(piece.body)
	_put_away(piece)
	return piece


func _add_pile(kind: StringName) -> Pile:
	var pile: Pile = Pile.new()
	pile.places.resize(RESTING)
	pile.sunk.resize(RESTING)
	pile.node = MultiMeshInstance3D.new()
	pile.node.multimesh = MultiMesh.new()
	pile.node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	pile.node.multimesh.use_custom_data = true
	pile.node.multimesh.mesh = _shapes[kind].mesh
	pile.node.multimesh.instance_count = RESTING
	pile.node.multimesh.visible_instance_count = 0
	pile.node.hide()
	pile.node.material_override = _shapes[kind].material
	pile.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pile.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# It grows as the pieces come.
	pile.node.custom_aabb = AABB(Vector3.ONE * -200.0, Vector3.ONE * 400.0)
	add_child(pile.node)
	return pile


static func _prepare() -> void:
	for library: MeshLibrary in PIECES:
		var items: PackedInt32Array = library.get_item_list()
		var middle: float = 0.0
		for id: int in items:
			middle += library.get_item_mesh_transform(id).origin.y / items.size()
		for id: int in items:
			var shape: Shape = Shape.new()
			shape.mesh = library.get_item_mesh(id)
			shape.origin = library.get_item_mesh_transform(id).origin
			shape.heart = Vector3(0.0, minf(HEART, middle - HEART_UNDER), 0.0)
			shape.size = shape.mesh.get_aabb().size
			shape.material = shape.mesh.surface_get_material(0)
			_shapes[StringName(library.get_item_name(id))] = shape
