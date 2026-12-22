class_name CameraRig
extends Node3D
## Third-person camera: orbits the player at 6 m and comes closer when a solid
## object is in the way. It follows the player in physics ticks, and the engine
## interpolates that; but it turns on every rendered frame, ahead of the ticks, so
## that aiming answers at once. Place it after the player in the tree.

const DISTANCE: float = 6.0
## Above the player's head, so that the character does not cover the aim.
const HEIGHT: float = 2.3
const FOV: float = 72.0

@export var target: Player
var camera: Camera3D

## Turns around the player.
var _pivot: Node3D
var _arm: SpringArm3D


func _ready() -> void:
	# After the input source, wherever it is, to show this very frame's turn.
	process_priority = 100
	_pivot = Node3D.new()
	_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_pivot)
	_arm = SpringArm3D.new()
	_arm.spring_length = DISTANCE
	_arm.margin = 0.1
	_arm.collision_mask = Arena.LAYER_WORLD
	var probe: SphereShape3D = SphereShape3D.new()
	probe.radius = 0.25
	_arm.shape = probe
	_pivot.add_child(_arm)
	camera = Camera3D.new()
	camera.fov = FOV
	camera.near = 0.15
	camera.far = 600.0
	camera.position.z = DISTANCE
	# The arm changes its length in ticks, so that is interpolated too.
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_arm.add_child(camera)
	camera.make_current()
	target.teleported.connect(_snap)
	_snap()


func _process(_delta: float) -> void:
	_turn()


func _physics_process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	position = target.position + Vector3.UP * HEIGHT
	_turn()


## The next tick will apply the pending look in this same way.
func _turn() -> void:
	var pending: Vector2 = target.intent.pending_look
	_pivot.rotation.y = target.look_yaw - pending.x
	_arm.rotation.x = clampf(target.look_pitch + pending.y, Player.MIN_PITCH, Player.MAX_PITCH)


func _snap() -> void:
	_follow()
	reset_physics_interpolation()
