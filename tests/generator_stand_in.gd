class_name GeneratorStandIn
extends Node3D
## In place of Generator, with its interface and a body, for the tests of what the station does.

signal fed(piece: Debris, position: Vector3)

const RADIUS: float = 2.4

var charge: float = 0.0
var is_running: bool = false
var restored: int = 0
var swallowed: Array[float] = []
var _body: StaticBody3D = StaticBody3D.new()


func _ready() -> void:
	var collider: CollisionShape3D = CollisionShape3D.new()
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = 1.05
	shape.height = 2.4
	collider.shape = shape
	collider.position.y = 1.2
	_body.add_child(collider)
	_body.collision_mask = 0
	add_child(_body)
	stop()


func present(at: Vector3, _towards: Vector3) -> void:
	position = at
	_body.collision_layer = Level.LAYER_BARRIER | Debris.LAYER_TARGET
	show()


func show_state(new_charge: float, runs: bool, new_restored: int) -> void:
	charge = new_charge
	is_running = runs
	restored = new_restored


func covers(at: Vector3) -> bool:
	return visible and Vector2(at.x - position.x, at.z - position.z).length() <= RADIUS


func swallow(piece: Debris) -> void:
	swallowed.append(piece.mass_value)
	piece.queue_free()


func stop() -> void:
	_body.collision_layer = 0
	hide()
