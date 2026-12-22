class_name Player
extends CharacterBody3D
## The character. It only obeys its intent, whoever writes it.

## After moving the player at once, for whoever follows it.
signal teleported

const BASE_SPEED: float = 9.0
const ACCELERATION: float = 90.0
const LAYER_PLAYER: int = 4
const VORTEX_HEIGHT: float = 1.4
const MIN_PITCH: float = deg_to_rad(-50.0)
const MAX_PITCH: float = deg_to_rad(25.0)
const START_PITCH: float = deg_to_rad(-9.0)

const BODY_TURN_SPEED: float = 14.0
const HIP_HEIGHT: float = 0.88
const SHOULDER_HEIGHT: float = 1.42
const SUIT_COLOR: Color = Color(0.17, 0.18, 0.28)
const LINE_COLOR: Color = Color(0.15, 0.9, 1.0)
const GLOVE_COLOR: Color = Color(0.75, 0.3, 1.0)

var intent: PlayerIntent = PlayerIntent.new()
var speed_multiplier: float = 1.0
## Without any load. An upgrade raises it.
var base_speed: float = BASE_SPEED
## Where the player looks, in radians. Yaw 0 is -Z, and grows to the left.
var look_yaw: float = 0.0
var look_pitch: float = START_PITCH
## Only what is seen. In one of the endings they leave it behind.
var has_glove: bool = true:
	set(value):
		has_glove = value
		for part: Node3D in _glove_parts:
			part.visible = has_glove
		_bare_hand.visible = not has_glove

var _body: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _suit: StandardMaterial3D
var _glove_parts: Array[Node3D] = []
var _bare_hand: Node3D
var _stride: float = 0.0


func _ready() -> void:
	collision_layer = LAYER_PLAYER
	collision_mask = Arena.LAYER_WORLD | Arena.LAYER_BARRIER
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = 0.9
	add_child(collider)
	_build_body()


func _physics_process(delta: float) -> void:
	look_yaw = wrapf(look_yaw - intent.look.x, -PI, PI)
	look_pitch = clampf(look_pitch + intent.look.y, MIN_PITCH, MAX_PITCH)

	var move: Vector2 = intent.move.limit_length()
	var wanted: Vector3 = Basis(Vector3.UP, look_yaw) * Vector3(move.x, 0.0, -move.y)
	wanted *= base_speed * speed_multiplier
	var ground: Vector3 = Vector3(velocity.x, 0.0, velocity.z).move_toward(wanted, ACCELERATION * delta)
	velocity = Vector3(ground.x, velocity.y + get_gravity().y * delta, ground.z)
	move_and_slide()
	_animate(delta)


## Moves the player at once, without sweeping across the space in between.
func teleport(to: Vector3) -> void:
	global_position = to
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	teleported.emit()


## Only what is seen: from 0, whole, to 1, swallowed by something at that point.
func show_swallowed(amount: float, by: Vector3) -> void:
	var left: float = 1.0 - clampf(amount, 0.0, 1.0)
	_body.visible = left > 0.0
	# At first it resists. It stretches as it goes in.
	var pulled: float = pow(1.0 - left, 3.0)
	_body.position = to_local(by) * pulled
	_body.scale = Vector3(left * left, sqrt(left), left * left).max(Vector3.ONE * 0.01)


func vortex_center() -> Vector3:
	return global_position + Vector3.UP * VORTEX_HEIGHT


## Unit vector towards the center of the screen.
func aim_direction() -> Vector3:
	return Basis.from_euler(Vector3(look_pitch, look_yaw, 0.0)) * Vector3.FORWARD


func _animate(delta: float) -> void:
	var smoothing: float = 1.0 - exp(-BODY_TURN_SPEED * delta)
	_body.rotation.y = lerp_angle(_body.rotation.y, look_yaw, smoothing)
	var local: Vector3 = velocity * Basis(Vector3.UP, look_yaw)
	var run: float = Vector2(local.x, local.z).length() / BASE_SPEED
	# Leans into the movement.
	_body.rotation.x = lerpf(_body.rotation.x, local.z / BASE_SPEED * 0.16, smoothing)
	_body.rotation.z = lerpf(_body.rotation.z, -local.x / BASE_SPEED * 0.14, smoothing)

	_stride = wrapf(_stride + run * BASE_SPEED * 1.5 * delta, 0.0, TAU)
	var swing: float = sin(_stride) * 0.85 * run * (-1.0 if local.z > 0.5 else 1.0)
	_left_leg.rotation.x = swing
	_right_leg.rotation.x = -swing
	_left_arm.rotation.x = -swing * 0.8 + 0.1
	# The glove points forward while it is working.
	var reach: float = 1.45 + look_pitch if intent.absorb or intent.launch else swing * 0.8 + 0.1
	_right_arm.rotation.x = lerpf(_right_arm.rotation.x, reach, smoothing)


func _build_body() -> void:
	_suit = StandardMaterial3D.new()
	_suit.albedo_color = SUIT_COLOR
	_suit.metallic = 0.35
	_suit.roughness = 0.38
	# A touch of its own light keeps the silhouette visible on the darkest spots.
	_suit.emission_enabled = true
	_suit.emission = Color(0.07, 0.085, 0.15)
	_suit.rim_enabled = true
	_suit.rim = 0.8
	_suit.rim_tint = 0.2
	var line: StandardMaterial3D = _glow_material(LINE_COLOR, 1.3)
	var glove: StandardMaterial3D = _glow_material(GLOVE_COLOR, 2.0)

	_body = Node3D.new()
	add_child(_body)
	_capsule(_body, Vector3(0, 1.02, 0), 0.19, 0.46, _suit)
	_box(_body, Vector3(0, 1.3, 0), Vector3(0.46, 0.34, 0.27), _suit)
	# A power pack on the back: it is what the camera sees most.
	_box(_body, Vector3(0, 1.27, 0.18), Vector3(0.26, 0.36, 0.12), _suit)
	_box(_body, Vector3(0, 1.27, 0.245), Vector3(0.05, 0.3, 0.02), line)
	for side: float in [-1.0, 1.0] as Array[float]:
		_box(_body, Vector3(side * 0.19, 1.3, 0.14), Vector3(0.025, 0.32, 0.02), line)
		_box(_body, Vector3(side * 0.24, 1.47, 0), Vector3(0.15, 0.07, 0.24), _suit)
	_box(_body, Vector3(0, 0.89, 0), Vector3(0.37, 0.05, 0.27), line)
	# Head: a helmet with a visor in front and a line on the back.
	_sphere(_body, Vector3(0, 1.67, 0), 0.155, _suit)
	_box(_body, Vector3(0, 1.68, -0.1), Vector3(0.22, 0.07, 0.12), line)
	_box(_body, Vector3(0, 1.68, 0.145), Vector3(0.03, 0.16, 0.03), line)

	_left_leg = _limb(Vector3(-0.12, HIP_HEIGHT, 0), 0.095, HIP_HEIGHT, line)
	_right_leg = _limb(Vector3(0.12, HIP_HEIGHT, 0), 0.095, HIP_HEIGHT, line)
	for leg: Node3D in [_left_leg, _right_leg] as Array[Node3D]:
		_box(leg, Vector3(0, -HIP_HEIGHT + 0.06, -0.05), Vector3(0.17, 0.12, 0.31), _suit)
		_box(leg, Vector3(0, -HIP_HEIGHT + 0.01, -0.05), Vector3(0.18, 0.03, 0.32), line)
	_left_arm = _limb(Vector3(-0.3, SHOULDER_HEIGHT, 0), 0.07, 0.6, line)
	_right_arm = _limb(Vector3(0.3, SHOULDER_HEIGHT, 0), 0.07, 0.6, glove)
	_sphere(_left_arm, Vector3(0, -0.6, 0), 0.08, _suit)
	# The line of the arm and the hand.
	_glove_parts.append(_right_arm.get_child(-1))
	_sphere(_right_arm, Vector3(0, -0.62, 0), 0.115, glove)
	_glove_parts.append(_right_arm.get_child(-1))
	_sphere(_right_arm, Vector3(0, -0.6, 0), 0.08, _suit)
	_bare_hand = _right_arm.get_child(-1)
	_bare_hand.hide()


## A limb that hangs from its joint and swings around it.
func _limb(joint: Vector3, radius: float, length: float, line: StandardMaterial3D) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.position = joint
	_body.add_child(pivot)
	_capsule(pivot, Vector3(0, -length / 2.0, 0), radius, length, _suit)
	_box(pivot, Vector3(0, -length * 0.6, radius), Vector3(0.025, length * 0.45, 0.02), line)
	return pivot


func _glow_material(color: Color, energy: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color.BLACK
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


func _box(parent: Node3D, at: Vector3, size: Vector3, material: StandardMaterial3D) -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	_add_mesh(parent, at, mesh, material)


func _sphere(parent: Node3D, at: Vector3, radius: float, material: StandardMaterial3D) -> void:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	_add_mesh(parent, at, mesh, material)


func _capsule(parent: Node3D, at: Vector3, radius: float, height: float, material: StandardMaterial3D) -> void:
	var mesh: CapsuleMesh = CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 4
	_add_mesh(parent, at, mesh, material)


func _add_mesh(parent: Node3D, at: Vector3, mesh: PrimitiveMesh, material: StandardMaterial3D) -> void:
	mesh.material = material
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)
