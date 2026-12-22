class_name Projectile
extends Node3D
## An enemy shot. It flies straight until it meets the scenery, the player or the
## player's orbit. It only tells: the session decides what happens. When it ends it only
## hides, to fly again: see launch().

## It entered an orbit with pieces, or touched the player.
signal reached_player(projectile: Projectile)
## It hit the scenery, or its time ran out.
signal expired(position: Vector3)

const SPEED: float = 14.0
const SECONDS: float = 4.0
## Distance to the center of the vortex at which the orbit stops it: the inner ring.
const SHIELD_RADIUS: float = 1.9
## Nothing else in the game is red-orange, so that danger is never mistaken.
const COLOR: Color = Color(1.0, 0.2, 0.02)

const SHOT_PRIORITY: int = 10

static var _mesh: Mesh

var origin: Vector3 = Vector3.ZERO
var direction: Vector3 = Vector3.FORWARD
var vortex: Vortex

var _time_left: float = 0.0
var _visual: MeshInstance3D = MeshInstance3D.new()
var _query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()


static func create(from: Vector3, towards: Vector3, target_vortex: Vortex) -> Projectile:
	var projectile: Projectile = Projectile.new()
	projectile.vortex = target_vortex
	projectile.launch(from, towards)
	return projectile


func _ready() -> void:
	_query.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER | Player.LAYER_PLAYER
	# A player who runs may have stepped over this shot since the last tick.
	_query.hit_from_inside = true
	if _mesh == null:
		_mesh = _build_mesh()
	_visual.mesh = _mesh
	_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_visual)
	set_physics_process(is_flying())


func _physics_process(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0:
		_expire()
		return
	_query.from = position
	_query.to = position + direction * SPEED * delta
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_query)
	position = hit["position"] if not hit.is_empty() else _query.to
	if not hit.is_empty() and not hit["collider"] is Player:
		_expire()
		return
	var is_shielded: bool = vortex.model.load_mass() > 0.0 \
			and position.distance_to(vortex.global_position) <= SHIELD_RADIUS
	if is_shielded or not hit.is_empty():
		stop()
		reached_player.emit(self)


func launch(from: Vector3, towards: Vector3) -> void:
	origin = from
	direction = towards.normalized()
	position = from
	_time_left = SECONDS
	# Any axis but the direction itself is good as up.
	var up: Vector3 = Vector3.UP if absf(direction.y) < 0.9 else Vector3.RIGHT
	_visual.basis = Basis.looking_at(direction, up)
	show()
	set_physics_process(true)
	if is_inside_tree():
		reset_physics_interpolation()


## Out of the game until the next launch().
func stop() -> void:
	_time_left = 0.0
	hide()
	set_physics_process(false)


func is_flying() -> bool:
	return visible and _time_left > 0.0


func _expire() -> void:
	stop()
	expired.emit(position)


## A white-hot point in red, with a pointed tail, long enough to read where it goes.
static func _build_mesh() -> Mesh:
	var core: StandardMaterial3D = _glow(Color(1.0, 0.72, 0.62), 2.2)
	# A light any stronger would turn orange, as the heart of the reactor behind it.
	var shell: StandardMaterial3D = _glow(COLOR, 0.8)
	shell.albedo_color.a = 0.92
	# Dark and larger, seen from inside: it cuts the shot out of whatever is bright.
	var rim: StandardMaterial3D = _glow(Color(0.1, 0.0, 0.0), 1.0)
	rim.albedo_color.a = 0.85
	rim.cull_mode = BaseMaterial3D.CULL_FRONT
	# Drawn after every effect: nothing that glows, bends or covers the view may
	# hide a shot. Only solid things do.
	var layers: Array[StandardMaterial3D] = [rim, shell, core]
	for i: int in layers.size():
		layers[i].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		layers[i].render_priority = SHOT_PRIORITY + i
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 0.14
	ball.height = 0.28
	ball.radial_segments = 14
	ball.rings = 7
	var tail: CylinderMesh = CylinderMesh.new()
	tail.top_radius = 0.0
	tail.bottom_radius = 0.25
	tail.height = 1.5
	tail.radial_segments = 14
	tail.rings = 0
	var halo: SphereMesh = SphereMesh.new()
	halo.radius = 0.25
	halo.height = 0.5
	halo.radial_segments = 14
	halo.rings = 7
	halo.is_hemisphere = true
	var mesh: ArrayMesh = ArrayMesh.new()
	var tool: SurfaceTool = SurfaceTool.new()
	tool.append_from(ball, 0, Transform3D.IDENTITY)
	tool.set_material(core)
	tool.commit(mesh)
	tool = SurfaceTool.new()
	# It flies towards -Z.
	tool.append_from(tail, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, 0.75)))
	tool.append_from(halo, 0, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO))
	tool.set_material(shell)
	tool.commit(mesh)
	var outside: SphereMesh = SphereMesh.new()
	outside.radius = 0.33
	outside.height = 0.66
	outside.radial_segments = 14
	outside.rings = 7
	tool = SurfaceTool.new()
	tool.append_from(outside, 0, Transform3D.IDENTITY)
	tool.set_material(rim)
	tool.commit(mesh)
	return mesh


static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color.BLACK
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.disable_fog = true
	return material
