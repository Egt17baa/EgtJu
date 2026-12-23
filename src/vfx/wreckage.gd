class_name Wreckage
extends Node3D
## The large pieces that robots leave: they fly off, bounce, and stay where they stop. Only
## the ones that move are bodies. Once still, each one is an item among those of its kind,
## which are drawn all at once and cost nothing more. The numbers are fixed: when there are
## too many, the oldest sink into the floor.

## A piece has met something, with that much weight, from 0 to 1.
signal touched(at: Vector3, weight: float)

const PIECES: MeshLibrary = preload("res://assets/godot_tps_demo/enemies/pieces.res")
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
const SPEED: float = 6.5
const SPIN: float = 9.0
const FALL: float = 2.0
## Of the box of a piece, that its collider takes.
const FILL: float = 0.75
## How near the hit a part has to be to get all of its push.
const HIT_REACH: float = 1.7
## Of its speed when it breaks up, what each part keeps; all of it if it is not here.
const WEIGHTS: Dictionary[StringName, float] = {&"body": 0.5, &"arm_l": 0.85, &"arm_r": 0.85}
const HEAT: float = 0.25
const HEAT_RATE: float = 1.8
## A change of speed smaller than this is not a blow, and one of this much is the heaviest.
const TOUCH: Vector2 = Vector2(1.6, 9.0)
const TOUCHES: int = 3
const SINK_SECONDS: float = 2.0
const SINK_DEPTH: float = 1.0
## Below this, it has fallen out of the place.
const LOWEST: float = -20.0

## Set by the director.
static var few_pieces: bool = false

static var _items: Dictionary[StringName, int] = {}
static var _material: ShaderMaterial


class Piece:
	var body: RigidBody3D
	var visual: MeshInstance3D
	var kind: StringName
	var age: float = INF
	var still: float = 0.0
	var speed: Vector3
	var touches: int = 0
	var seed: float = 0.0
	var paint: float = 0.0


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
var _piles: Dictionary[StringName, Pile] = {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	if _material == null:
		_prepare()
	for i: int in BODIES:
		_pieces.append(_add_piece())
	for kind: StringName in _items:
		_piles[kind] = _add_pile(kind)


func _physics_process(delta: float) -> void:
	for piece: Piece in _pieces:
		if piece.age != INF:
			_follow(piece, delta)


func _process(delta: float) -> void:
	for kind: StringName in _piles:
		if _piles[kind].is_sinking:
			_sink(_piles[kind], delta)


## Breaks a robot into those parts. at: where its model stood; push: where the hit went;
## touch: where it was, as the parts of that side go the furthest.
func break_up(parts: Array[StringName], at: Transform3D, push: Vector3, touch: Vector3 = Vector3.INF, power: float = 1.0) -> void:
	for kind: StringName in parts:
		if few_pieces and kind in [&"leg_l", &"leg_r", &"tank"]:
			continue
		throw(kind, at, push, touch, power)


## Gives back the body, which others can follow.
func throw(kind: StringName, at: Transform3D, push: Vector3, touch: Vector3 = Vector3.INF, power: float = 1.0,
		paint: float = 0.0) -> Node3D:
	var most: int = BODIES_LOW if few_pieces else BODIES
	# The quality may have gone down.
	_next %= most
	var piece: Piece = _pieces[_next]
	_next = (_next + 1) % most
	if piece.age != INF and piece.speed.length() < 1.0:
		_lay_down(piece)
	var mesh: Mesh = PIECES.get_item_mesh(_items[kind])
	var grown: float = at.basis.get_scale().x
	var place: Vector3 = at * PIECES.get_item_mesh_transform(_items[kind]).origin
	piece.kind = kind
	piece.age = 0.0
	piece.still = 0.0
	piece.touches = 0
	piece.seed = randf()
	piece.paint = paint
	((piece.body.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = mesh.get_aabb().size * grown * FILL
	piece.visual.mesh = mesh
	piece.visual.scale = Vector3.ONE * grown
	piece.visual.set_instance_shader_parameter(&"seed", piece.seed)
	piece.visual.set_instance_shader_parameter(&"painted", paint)
	piece.visual.set_instance_shader_parameter(&"heat", HEAT)
	# In this order: while frozen, a new transform waits for the next step.
	piece.body.freeze = false
	piece.body.process_mode = Node.PROCESS_MODE_INHERIT
	piece.body.global_transform = Transform3D(at.basis.orthonormalized(), place)
	piece.body.reset_physics_interpolation()
	var near: float = clampf(1.0 - place.distance_to(touch) / HIT_REACH, 0.0, 1.0) if touch.is_finite() else 0.4
	var out: Vector3 = (place - at * Vector3(0, 0.7, 0)).normalized()
	piece.speed = (out * randf_range(0.5, 1.0) + push.limit_length(1.0) * (0.5 + 1.1 * near)
			+ Vector3.UP * randf_range(0.35, 0.9)) * SPEED * power * WEIGHTS.get(kind, 1.0)
	piece.body.linear_velocity = piece.speed
	piece.body.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) \
			* SPIN * WEIGHTS.get(kind, 1.0)
	piece.body.show()
	return piece.body


## Leaves one there, as if it had always been.
func lay(kind: StringName, at: Transform3D, paint: float = 0.0) -> void:
	_add_to_pile(kind, at, randf(), paint)


func clear() -> void:
	for piece: Piece in _pieces:
		if piece.age != INF:
			_put_away(piece)
	for kind: StringName in _piles:
		var pile: Pile = _piles[kind]
		pile.next = 0
		pile.used = 0
		pile.is_sinking = false
		pile.node.multimesh.visible_instance_count = 0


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
	_add_to_pile(piece.kind, piece.visual.global_transform, piece.seed, piece.paint)
	_put_away(piece)


## Out of the physics too.
func _put_away(piece: Piece) -> void:
	piece.age = INF
	piece.body.hide()
	piece.body.freeze = true
	piece.body.process_mode = Node.PROCESS_MODE_DISABLED


func _add_to_pile(kind: StringName, at: Transform3D, seed_value: float, paint: float) -> void:
	var pile: Pile = _piles[kind]
	var most: int = RESTING_LOW if few_pieces else RESTING
	pile.next %= most
	var i: int = pile.next
	pile.places[i] = at
	pile.sunk[i] = -1.0
	pile.node.multimesh.set_instance_transform(i, at)
	pile.node.multimesh.set_instance_custom_data(i, Color(seed_value, paint, 0.0, 0.0))
	pile.next = (i + 1) % most
	pile.used = maxi(pile.used, i + 1)
	pile.node.multimesh.visible_instance_count = pile.used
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


func _add_piece() -> Piece:
	var piece: Piece = Piece.new()
	piece.body = RigidBody3D.new()
	piece.body.collision_layer = 0
	piece.body.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
	piece.body.mass = 5.0
	piece.body.gravity_scale = FALL
	piece.body.angular_damp = 1.2
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	piece.body.add_child(collider)
	piece.visual = MeshInstance3D.new()
	piece.visual.material_override = _material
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
	pile.node.multimesh.mesh = PIECES.get_item_mesh(_items[kind])
	pile.node.multimesh.instance_count = RESTING
	pile.node.multimesh.visible_instance_count = 0
	pile.node.material_override = _material
	pile.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pile.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# It grows as the pieces come.
	pile.node.custom_aabb = AABB(Vector3.ONE * -200.0, Vector3.ONE * 400.0)
	add_child(pile.node)
	return pile


static func _prepare() -> void:
	for id: int in PIECES.get_item_list():
		_items[StringName(PIECES.get_item_name(id))] = id
	var whole: ShaderMaterial = load("res://assets/godot_tps_demo/materials/enemy.tres")
	_material = whole.duplicate()
	var shader: Shader = Shader.new()
	shader.code = whole.shader.code.replace("//VARIANT", "#define WRECK")
	_material.shader = shader
