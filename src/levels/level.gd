class_name Level
extends Node3D
## A place of the campaign: what is seen, what is solid and where everybody appears.
## Each level builds itself in _ready(), before its parent, and lets nothing move:
## what moves belongs to the game. The floor is at y = 0.

const LAYER_WORLD: int = 1
## Invisible limits, which the camera may cross.
const LAYER_BARRIER: int = 2
## Room that a creature needs around it, in metres.
const BODY_RADIUS: float = 0.6
const SOLID_MARK: String = "solid_"

## Looking to where the player should look at the start.
var player_start: Marker3D
var enemy_spawns: Array[Marker3D] = []
var debris_spawns: Array[Marker3D] = []
## Everything that can be reached is within this box.
var bounds: AABB
var look: Look

var _shots: Dictionary[StringName, Transform3D] = {}
var _solids: StaticBody3D
var _limits: StaticBody3D
## The solid boxes, to know what is free without asking the physics.
var _boxes: Array[Transform3D] = []
var _box_sizes: PackedVector3Array = []


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_solids = _add_body(LAYER_WORLD, "Solids")
	_limits = _add_body(LAYER_BARRIER, "Limits")


## If something can be at the point: within the limits and not inside an obstacle.
func is_inside(point: Vector3) -> bool:
	if not bounds.has_point(point):
		return false
	for i: int in _boxes.size():
		var local: Vector3 = (_boxes[i].affine_inverse() * point).abs()
		if local.x < _box_sizes[i].x / 2.0 and local.y < _box_sizes[i].y / 2.0 \
				and local.z < _box_sizes[i].z / 2.0:
			return false
	return true


## quality: &"low", &"medium" or &"high".
func apply_quality(quality: StringName) -> void:
	look.apply_quality(quality)


## The view of the camera for a shot of the story. Transform3D.IDENTITY if this level has
## none with that name.
func shot(id: StringName) -> Transform3D:
	return _shots.get(id, Transform3D.IDENTITY)


func _add_shot(id: StringName, from: Vector3, towards: Vector3) -> void:
	_shots[id] = Transform3D(Basis.looking_at(towards - from), from)


func _add_marker(at: Vector3, towards: Vector3, title: String) -> Marker3D:
	var marker: Marker3D = Marker3D.new()
	marker.name = title
	add_child(marker, true)
	marker.position = at
	var flat: Vector3 = Vector3(towards.x - at.x, 0.0, towards.z - at.z)
	if not flat.is_zero_approx():
		marker.basis = Basis.looking_at(flat)
	return marker


## A solid box, given by its center.
func _add_solid(at: Transform3D, size: Vector3) -> void:
	_add_box(_solids, at, size)
	_boxes.append(at)
	_box_sizes.append(size)


## The boxes that the model of the level brings: nodes whose scale is their size.
func _add_solids_of(model: Node3D) -> void:
	for node: Node in model.find_children("%s*" % SOLID_MARK, "Node3D", true, false):
		var place: Transform3D = (node as Node3D).transform
		_add_solid(place.orthonormalized(), place.basis.get_scale())


## An invisible wall.
func _add_limit(at: Transform3D, size: Vector3) -> void:
	_add_box(_limits, at, size)


func _add_box(body: StaticBody3D, at: Transform3D, size: Vector3) -> void:
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = box
	collider.transform = at
	body.add_child(collider)


func _add_body(layer: int, title: String) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = title
	body.collision_layer = layer
	body.collision_mask = 0
	add_child(body)
	return body
