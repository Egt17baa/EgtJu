class_name Projectile
extends Node3D
## An enemy shot. It flies straight until it meets the scenery, the player or the
## player's orbit. It only tells: the session decides what happens. When it ends it only
## hides, to fly again: see launch().

## It entered an orbit with pieces, or touched the player.
signal reached_player(projectile: Projectile)
## It hit the scenery, or its time ran out.
signal expired(position: Vector3)
## It went by the player, close, without touching anything.
signal passed(position: Vector3)

const SPEED: float = 14.0
const SECONDS: float = 4.0
## Distance to the center of the vortex at which the orbit stops it: the inner ring.
const SHIELD_RADIUS: float = 1.9
## Nothing else in the game is red-orange, so that danger is never mistaken.
const COLOR: Color = Color(1.0, 0.2, 0.02)

const SHOT_PRIORITY: int = 10
## Closer than this to the center of the player, it is felt to go by.
const NEAR_MISS: float = 2.6
## Of its wake, in metres. It comes out of the cannon with it.
const WAKE: float = 3.0
## How much longer the wake of the shots under a weight of 1 is, and how much wider their
## light: they are small and come from far, over a room as bright as they are.
const SMALL_WAKE: float = 1.8
const SMALL_GLOW: float = 1.45

static var _mesh: Mesh
static var _small_mesh: Mesh

var origin: Vector3 = Vector3.ZERO
var direction: Vector3 = Vector3.FORWARD
var vortex: Vortex
## How large it is seen: 1 is that of a walker. It touches the same, and flies as fast.
var weight: float = 1.0
## What it takes, before the level, and how fast it flies: whoever fires it says.
var damage: float = 0.0
var speed: float = SPEED
## Of what stopped it, or zero if it went out in the air.
var normal: Vector3 = Vector3.ZERO

var _time_left: float = 0.0
var _facing: Basis = Basis.IDENTITY
## In the last tick; negative once it has gone by.
var _distance: float = INF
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
		_small_mesh = _build_mesh(SMALL_GLOW, SMALL_WAKE)
	_dress()
	_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_visual)
	set_physics_process(is_flying())


func _physics_process(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0:
		_expire()
		return
	_query.from = position
	_query.to = position + direction * speed * delta
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_query)
	position = hit["position"] if not hit.is_empty() else _query.to
	_grow()
	if not hit.is_empty() and not hit["collider"] is Player:
		normal = hit["normal"]
		_expire()
		return
	var is_shielded: bool = vortex.model.load_mass() > 0.0 \
			and position.distance_to(vortex.global_position) <= SHIELD_RADIUS
	if is_shielded or not hit.is_empty():
		stop()
		reached_player.emit(self)
	elif _distance >= 0.0:
		_watch_the_player()


func launch(from: Vector3, towards: Vector3) -> void:
	origin = from
	direction = towards.normalized()
	position = from
	_time_left = SECONDS
	# Any axis but the direction itself is good as up.
	var up: Vector3 = Vector3.UP if absf(direction.y) < 0.9 else Vector3.RIGHT
	_facing = Basis.looking_at(direction, up)
	normal = Vector3.ZERO
	_distance = INF
	_dress()
	_grow()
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


func _dress() -> void:
	_visual.mesh = _small_mesh if weight < 1.0 else _mesh


## Its wake gets as long as the way that it has flown.
func _grow() -> void:
	var wake: float = WAKE * weight * (SMALL_WAKE if weight < 1.0 else 1.0)
	var length: float = clampf(origin.distance_to(position) / wake, 0.3, 1.0)
	_visual.basis = _facing.scaled_local(Vector3(weight, weight, weight * length))


func _watch_the_player() -> void:
	var distance: float = position.distance_to(vortex.global_position)
	if distance <= _distance:
		_distance = distance
		return
	var is_near: bool = _distance < NEAR_MISS
	_distance = -1.0
	if is_near:
		passed.emit(position)


func _expire() -> void:
	stop()
	expired.emit(position)


## A white-hot point in red, with a long wake in a dark one, that tells where it goes over a
## bright wall as over a dark one. The point is always the same: glow and wake are only of
## the light around it.
static func _build_mesh(glow: float = 1.0, wake: float = 1.0) -> Mesh:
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
		layers[i].vertex_color_use_as_albedo = true
		layers[i].render_priority = SHOT_PRIORITY + i
	var mesh: ArrayMesh = ArrayMesh.new()
	# A longer wake is also hotter.
	_add_drop(mesh, 0.2, WAKE * (wake - 1.0), core)
	_add_drop(mesh, 0.34 * glow, WAKE * wake, shell)
	_add_drop(mesh, 0.45 * glow, WAKE * wake * 1.15, rim)
	return mesh


## A ball that flies towards -Z, and behind it a cone that thins out until it is not there.
static func _add_drop(mesh: ArrayMesh, radius: float, wake: float, material: Material) -> void:
	const SIDES: int = 14
	const RINGS: int = 7
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# From the nose to the tail. Without a wake it is a whole ball.
	var turn: float = PI if wake <= 0.0 else PI / 2.0
	var profile: PackedVector2Array = []
	for ring: int in RINGS + 1:
		var angle: float = turn * ring / RINGS
		profile.append(Vector2(sin(angle), -cos(angle)) * radius)
	if wake > 0.0:
		profile.append(Vector2(radius * 0.55, wake * 0.4))
		profile.append(Vector2(0.0, wake))
	for point: Vector2 in profile:
		var left: float = 1.0 if wake <= 0.0 else clampf(1.0 - maxf(point.y, 0.0) / wake, 0.0, 1.0)
		for side: int in SIDES + 1:
			var around: Vector2 = Vector2.from_angle(TAU * side / SIDES) * point.x
			tool.set_color(Color(1.0, 1.0, 1.0, left))
			tool.set_normal(Vector3(around.x, around.y, 0.0).normalized() if point.x > 0.001 else Vector3.FORWARD)
			tool.add_vertex(Vector3(around.x, around.y, point.y))
	for ring: int in profile.size() - 1:
		for side: int in SIDES:
			var a: int = ring * (SIDES + 1) + side
			var b: int = a + SIDES + 1
			for index: int in [a, a + 1, b, a + 1, b + 1, b] as Array[int]:
				tool.add_index(index)
	tool.set_material(material)
	tool.commit(mesh)


static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color.BLACK
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.disable_fog = true
	return material
