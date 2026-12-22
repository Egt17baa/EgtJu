class_name CameraRig
extends Node3D
## Third-person camera: orbits the player at 6 m and comes closer when a solid
## object is in the way. It moves in physics ticks, and the engine interpolates it.
## Place it after the player in the tree, so it follows this tick's position.

const DISTANCE: float = 6.0
## Above the player's head, so that the character does not cover the aim.
const HEIGHT: float = 2.3
const FOV: float = 72.0

@export var target: Player
var camera: Camera3D

var _arm: SpringArm3D


func _ready() -> void:
	_arm = SpringArm3D.new()
	_arm.spring_length = DISTANCE
	_arm.margin = 0.1
	_arm.collision_mask = Arena.LAYER_WORLD
	var probe: SphereShape3D = SphereShape3D.new()
	probe.radius = 0.25
	_arm.shape = probe
	add_child(_arm)
	camera = Camera3D.new()
	camera.fov = FOV
	camera.near = 0.15
	camera.far = 600.0
	camera.position.z = DISTANCE
	_arm.add_child(camera)
	camera.make_current()
	target.teleported.connect(_snap)
	_snap()


func _physics_process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	position = target.position + Vector3.UP * HEIGHT
	rotation.y = target.look_yaw
	_arm.rotation.x = target.look_pitch


func _snap() -> void:
	_follow()
	reset_physics_interpolation()
