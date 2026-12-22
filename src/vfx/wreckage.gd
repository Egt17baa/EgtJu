class_name Wreckage
extends Node3D
## The pieces that robots leave: they fly off, bounce, and a moment later crumble into
## light. There is a fixed number of them: when more are needed, the oldest ones go.

const PIECES: MeshLibrary = preload("res://assets/godot_tps_demo/enemies/pieces.res")
const COUNT: int = 27
const COUNT_LOW: int = 10
const SECONDS: float = 3.4
const FADE_SECONDS: float = 0.7
const SPEED: float = 6.5
const SPIN: float = 9.0
## Of the box of a piece, that its collider takes.
const FILL: float = 0.75

## Set by the director.
static var few_pieces: bool = false

static var _items: Dictionary[StringName, int] = {}
static var _material: ShaderMaterial

var _pieces: Array[RigidBody3D] = []
var _ages: PackedFloat32Array = []
var _next: int = 0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	if _material == null:
		_prepare()
	for i: int in COUNT:
		var piece: RigidBody3D = RigidBody3D.new()
		piece.collision_layer = 0
		piece.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
		piece.mass = 5.0
		piece.angular_damp = 0.8
		var collider: CollisionShape3D = CollisionShape3D.new()
		collider.shape = BoxShape3D.new()
		piece.add_child(collider)
		var visual: MeshInstance3D = MeshInstance3D.new()
		visual.material_override = _material
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.add_child(visual)
		_pieces.append(piece)
		_ages.append(INF)
		add_child(piece)
		_put_away(i)


func _process(delta: float) -> void:
	for i: int in COUNT:
		if _ages[i] == INF:
			continue
		_ages[i] += delta
		if _ages[i] >= SECONDS:
			_put_away(i)
		elif _ages[i] > SECONDS - FADE_SECONDS:
			_visual(i).set_instance_shader_parameter(&"gone", (_ages[i] - SECONDS + FADE_SECONDS) / FADE_SECONDS)


## Breaks a robot into those parts. at: where its model stood; push: where the hit went.
func break_up(parts: Array[StringName], at: Transform3D, push: Vector3) -> void:
	for name: StringName in parts:
		if few_pieces and name in [&"leg_l", &"leg_r", &"tank"]:
			continue
		throw(name, at, push)


func throw(part: StringName, at: Transform3D, push: Vector3) -> void:
	var item: int = _items[part]
	var most: int = COUNT_LOW if few_pieces else COUNT
	# The quality may have gone down.
	var i: int = _next % most
	_next = (i + 1) % most
	_ages[i] = randf() * -0.6
	var piece: RigidBody3D = _pieces[i]
	var grown: float = at.basis.get_scale().x
	var mesh: Mesh = PIECES.get_item_mesh(item)
	var place: Vector3 = at * PIECES.get_item_mesh_transform(item).origin
	((piece.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = mesh.get_aabb().size * grown * FILL
	var visual: MeshInstance3D = _visual(i)
	visual.mesh = mesh
	visual.scale = Vector3.ONE * grown
	visual.set_instance_shader_parameter(&"gone", 0.0)
	# In this order: while frozen, a new transform waits for the next step.
	piece.freeze = false
	piece.process_mode = Node.PROCESS_MODE_INHERIT
	piece.global_transform = Transform3D(at.basis.orthonormalized(), place)
	piece.reset_physics_interpolation()
	var out: Vector3 = (place - at * Vector3(0, 0.7, 0)).normalized()
	piece.linear_velocity = (out * randf_range(0.6, 1.1) + push.limit_length(1.0) * 0.9
			+ Vector3.UP * randf_range(0.4, 1.0)) * SPEED
	piece.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * SPIN
	piece.show()


func clear() -> void:
	for i: int in COUNT:
		if _ages[i] != INF:
			_put_away(i)


## How many are in sight.
func count() -> int:
	var total: int = 0
	for age: float in _ages:
		if age != INF:
			total += 1
	return total


func _visual(i: int) -> MeshInstance3D:
	return _pieces[i].get_child(1) as MeshInstance3D


## Out of the physics too.
func _put_away(i: int) -> void:
	_ages[i] = INF
	_pieces[i].hide()
	_pieces[i].freeze = true
	_pieces[i].process_mode = Node.PROCESS_MODE_DISABLED


static func _prepare() -> void:
	for id: int in PIECES.get_item_list():
		_items[StringName(PIECES.get_item_name(id))] = id
	# The holes of a piece that crumbles cost more to draw: only these have them.
	var whole: ShaderMaterial = load("res://assets/godot_tps_demo/materials/enemy.tres")
	_material = whole.duplicate()
	var shader: Shader = Shader.new()
	shader.code = whole.shader.code.replace("//VARIANT", "#define DISSOLVE")
	_material.shader = shader
