class_name Drone
extends CharacterBody3D
## An enemy: comes down from the sky, circles the player at a distance and shoots.
## Before each shot its eye flares up in the color of the shots.

signal died(drone: Drone, position: Vector3)
## It took a hit that did not destroy it.
signal damaged(drone: Drone, position: Vector3)
## A shot will follow in WARNING_SECONDS, times its warning, unless it dies first.
signal charging_started(drone: Drone)
signal fired(origin: Vector3, direction: Vector3)

const HEALTH: float = 40.0
const SPEED: float = 6.0
const ACCELERATION: float = 16.0
const HOVER_HEIGHT: float = 3.0
const MIN_DISTANCE: float = 10.0
const MAX_DISTANCE: float = 16.0
const FIRE_INTERVAL: float = 2.0
const WARNING_SECONDS: float = 0.4
## Room that drones leave between each other.
const SEPARATION: float = 4.0
const KNOCKBACK: float = 5.0
const FLASH_SECONDS: float = 0.1
## A bit larger than what is seen: hitting should feel generous.
const HIT_RADIUS: float = 1.1
const VISUAL_SCALE: float = 1.45
const MUZZLE: Vector3 = Vector3(0, -0.15, -0.85)
const RIM_COLOR: Color = Color(0.95, 0.95, 1.0)

static var _body_mesh: Mesh
static var _eye_mesh: Mesh
static var _calm_material: StandardMaterial3D
static var _alert_material: StandardMaterial3D
static var _flash_material: StandardMaterial3D

var player: Player
## Every live drone, this one included.
var flock: Array[Drone] = []
var can_fire: bool = true
var health: float = HEALTH
var max_health: float = HEALTH
## Multiplies the time that it warns before each shot.
var warning: float = 1.0

var _is_charging: bool = false
var _reload: float = 0.0
## 1 or -1: which way it circles.
var _side: float = 1.0
var _flash_time: float = 0.0
var _body: MeshInstance3D
var _eye: MeshInstance3D


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = Debris.LAYER_TARGET
	collision_mask = Arena.LAYER_WORLD | Arena.LAYER_BARRIER
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = HIT_RADIUS
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = sphere
	add_child(collider)
	_side = 1.0 if randf() < 0.5 else -1.0
	if _body_mesh == null:
		_build_meshes()
	_body = MeshInstance3D.new()
	_body.mesh = _body_mesh
	_body.scale = Vector3.ONE * VISUAL_SCALE
	add_child(_body)
	_eye = MeshInstance3D.new()
	_eye.mesh = _eye_mesh
	_eye.material_override = _calm_material
	_eye.position = MUZZLE
	add_child(_eye)
	_face_player()


func _physics_process(delta: float) -> void:
	# Freed nodes still get the rest of the tick.
	if is_queued_for_deletion():
		return
	_move(delta)
	_face_player()
	_update_gun(delta)
	if _flash_time > 0.0:
		_flash_time -= delta
		if _flash_time <= 0.0:
			_body.material_overlay = null


func is_charging() -> bool:
	return _is_charging


func hit(damage: float, from: Vector3) -> void:
	if is_queued_for_deletion():
		return
	health -= damage
	velocity += from.direction_to(global_position) * KNOCKBACK
	if health > 0.0:
		_flash_time = FLASH_SECONDS
		_body.material_overlay = _flash_material
		damaged.emit(self, global_position)
		return
	queue_free()
	died.emit(self, global_position)


func _move(delta: float) -> void:
	var offset: Vector3 = player.global_position - global_position
	var flat: Vector3 = Vector3(offset.x, 0.0, offset.z)
	var middle: float = (MIN_DISTANCE + MAX_DISTANCE) / 2.0
	var towards: Vector3 = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	# From -1, too close, to 1, too far. In the middle it just circles.
	var pull: float = clampf((flat.length() - middle) / (MAX_DISTANCE - middle), -1.0, 1.0)
	var wanted: Vector3 = towards * pull + towards.cross(Vector3.UP) * _side * (1.0 - absf(pull))
	for other: Drone in flock:
		var gap: Vector3 = global_position - other.global_position
		gap.y = 0.0
		if other != self and gap.length() < SEPARATION:
			wanted += gap.normalized() * (1.0 - gap.length() / SEPARATION) * 1.5
	wanted = wanted.limit_length()
	wanted.y = clampf((HOVER_HEIGHT - global_position.y) * 1.5, -1.0, 1.0)
	velocity = velocity.move_toward(wanted.limit_length() * SPEED, ACCELERATION * delta)
	move_and_slide()
	# Blocked: turns around, unless it is already leaving.
	if is_on_wall() and get_wall_normal().dot(towards.cross(Vector3.UP) * _side) < -0.3:
		_side = -_side


func _face_player() -> void:
	var offset: Vector3 = player.vortex_center() - global_position
	if Vector2(offset.x, offset.z).length() > 0.1:
		basis = Basis.looking_at(offset)


func _update_gun(delta: float) -> void:
	var warning_seconds: float = minf(WARNING_SECONDS * warning, FIRE_INTERVAL)
	if not can_fire:
		_set_charging(false)
		return
	_reload += delta
	if _reload >= FIRE_INTERVAL - 0.001:
		_reload = 0.0
		_set_charging(false)
		_shoot()
	elif _reload >= FIRE_INTERVAL - warning_seconds - 0.001 and not _is_charging:
		_set_charging(true)
		charging_started.emit(self)
	if _is_charging:
		var progress: float = 1.0 - (FIRE_INTERVAL - _reload) / warning_seconds
		_eye.scale = Vector3.ONE * lerpf(1.5, 2.6, progress)


func _set_charging(charging: bool) -> void:
	if charging == _is_charging:
		return
	_is_charging = charging
	_eye.material_override = _alert_material if charging else _calm_material
	_eye.scale = Vector3.ONE


## Leads the player by a random part, so that neither standing still nor running
## in a straight line dodges everything.
func _shoot() -> void:
	var from: Vector3 = to_global(MUZZLE)
	var target: Vector3 = player.vortex_center()
	var seconds: float = from.distance_to(target) / Projectile.SPEED
	target += Vector3(player.velocity.x, 0.0, player.velocity.z) * seconds * randf()
	fired.emit(from, from.direction_to(target))


static func _build_meshes() -> void:
	_calm_material = _glow(Projectile.COLOR, 0.8)
	_alert_material = _glow(Color(1.0, 0.16, 0.02), 2.2)
	# Like the shots: no effect may hide the warning.
	_alert_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_alert_material.render_priority = Projectile.SHOT_PRIORITY
	_flash_material = StandardMaterial3D.new()
	_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_material.albedo_color = Color.WHITE

	var eye: SphereMesh = SphereMesh.new()
	eye.radius = 0.2
	eye.height = 0.4
	eye.radial_segments = 16
	eye.rings = 8
	_eye_mesh = eye

	var metal: StandardMaterial3D = StandardMaterial3D.new()
	metal.albedo_color = Color(0.3, 0.31, 0.4)
	metal.metallic = 0.5
	metal.roughness = 0.35
	var metal_tool: SurfaceTool = SurfaceTool.new()
	var rim_tool: SurfaceTool = SurfaceTool.new()
	var hull: SphereMesh = SphereMesh.new()
	hull.radius = 0.52
	hull.height = 0.62
	hull.radial_segments = 20
	hull.rings = 8
	metal_tool.append_from(hull, 0, Transform3D.IDENTITY)
	_add_ring(rim_tool, 0.5, 0.58, Vector3.ZERO)
	for corner: int in 4:
		var out: Vector3 = Vector3(0.62, 0.1, 0.62).rotated(Vector3.UP, corner * PI / 2.0)
		var arm: BoxMesh = BoxMesh.new()
		arm.size = Vector3(0.09, 0.07, 0.6)
		metal_tool.append_from(arm, 0,
				Transform3D(Basis.looking_at(Vector3(out.x, 0, out.z)), out * 0.7))
		_add_ring(rim_tool, 0.25, 0.33, out)
		var hub: CylinderMesh = CylinderMesh.new()
		hub.top_radius = 0.08
		hub.bottom_radius = 0.1
		hub.height = 0.14
		hub.radial_segments = 10
		metal_tool.append_from(hub, 0, Transform3D(Basis.IDENTITY, out))
	var mesh: ArrayMesh = ArrayMesh.new()
	metal_tool.set_material(metal)
	metal_tool.commit(mesh)
	rim_tool.set_material(_glow(RIM_COLOR, 1.1))
	rim_tool.commit(mesh)
	_body_mesh = mesh


static func _add_ring(tool: SurfaceTool, inner: float, outer: float, at: Vector3) -> void:
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = inner
	ring.outer_radius = outer
	ring.rings = 20
	ring.ring_segments = 6
	tool.append_from(ring, 0, Transform3D(Basis.IDENTITY, at))


static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color.BLACK
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material
