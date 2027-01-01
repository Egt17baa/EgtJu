class_name Generator
extends Node3D
## The generator of a place, as it is seen and touched: a mouth that takes scrap, with a gauge around it and a tank behind
## that fill up, and the circle where one stands to feed it. It has no rules: whoever has them says how full it is with
## show_state(), listens to fed and hands it with swallow() what it takes. It looks to -z and stands on its own origin.
## See tools/blender/things/generator.py, that models it.

## A launched piece has just hit it, there. The piece is loose again: whoever does not want it to bounce, swallows it.
signal fed(piece: Debris, position: Vector3)

const MESH: Mesh = preload("res://assets/vortice/props/generator.res")
const SHADOW: Mesh = preload("res://assets/vortice/props/generator_shadow.res")
const GLOW_SHADER: Shader = preload("res://src/game/generator_glow.gdshader")
const ZONE_SHADER: Shader = preload("res://src/game/generator_zone.gdshader")

## Of the circle to stand in.
const RADIUS: float = 2.4
## Of what is solid, and how high it is at its edge and in its middle: nothing stays on top.
const BODY_RADIUS: float = 1.05
const BODY_EDGE: float = 2.0
const BODY_HEIGHT: float = 2.75
const BODY_SIDES: int = 12
## Where its mouth is and how far it leans back, as in tools/blender/things/generator.py.
const PIVOT: Vector3 = Vector3(0.0, 1.45, 0.0)
const LEAN: float = deg_to_rad(32.0)
## The way out of the mouth, its middle and the bottom of its throat.
const OUT: Vector3 = Vector3(0.0, 0.52992, -0.84805)
const MOUTH: Vector3 = PIVOT + OUT * 0.45
const BOTTOM: Vector3 = PIVOT - OUT * 0.05
const MOST_RESTORED: int = 3

const SWALLOW_SECONDS: float = 0.3
## How far out of the mouth the pieces go by, how wide they turn around it and how many times.
const SWALLOW_WAY: float = 1.1
const SWALLOW_SWIRL: float = 0.5
const SWALLOW_TURNS: float = 1.3
const SWALLOW_SPIN: float = 22.0
const SWALLOWED_SCALE: float = 0.1

## Changes per second of what is seen: the charge, and whether it runs.
const FILL_RATE: float = 1.2
const START_RATE: float = 1.6
## Of its rotor, in radians per second: running, and with something in its throat.
const RUN_SPEED: float = 3.2
const GULP_SPEED: float = 5.0
## Each piece adds this much light, that goes away little by little: four pieces a second are no blinking.
const GULP: float = 0.45
const GULP_FADE: float = 1.3
const GULP_RATE: float = 7.0
## With fewer flashes.
const SOFT_GULP: float = 0.25
const SOFT_LIVELINESS: float = 0.25

const FEED_COLOR: Color = Color(1.0, 0.7, 0.3)
const RUN_COLOR: Color = Color(0.35, 0.85, 1.0)
const LIGHT_ENERGY: float = 3.0
const LIGHT_RANGE: float = 7.0
## The square that the circle is drawn on, over it.
const ZONE_GROWN: float = 1.06
const SHAFT_HEIGHT: float = 4.2

static var _glow_mesh: ArrayMesh
static var _zone_mesh: PlaneMesh
static var _solid_shape: ConvexPolygonShape3D

## What it has been told, and what is seen of it.
var _charge: float = 0.0
var _seen_charge: float = 0.0
var _is_running: bool = false
var _seen_running: float = 0.0
var _restored: float = 0.0
var _seen_restored: float = 0.0
var _turn: float = 0.0
var _gulp: float = 0.0
var _seen_gulp: float = 0.0
## It has just been presented: what comes first is shown as it is.
var _is_new: bool = true
var _is_calm: bool = false
var _has_light: bool = false

var _solid: StaticBody3D = StaticBody3D.new()
var _body: MeshInstance3D = MeshInstance3D.new()
var _glow: MeshInstance3D = MeshInstance3D.new()
var _zone: MeshInstance3D = MeshInstance3D.new()
var _light: OmniLight3D = OmniLight3D.new()
## The pieces that have been launched and it listens to.
var _watched: Array[Debris] = []
var _swallowed: Array[Swallowed] = []


## A piece on its way in.
class Swallowed:
	var piece: Debris
	var from: Vector3
	var turned: Basis
	var size: float
	var time: float = 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# After the vortex: what it launches is listened to in the same tick, or what is launched against it would hit it before.
	process_physics_priority = 100
	_make_solid()
	_make_what_is_seen()
	Settings.changed.connect(_follow_settings)
	_follow_settings()
	stop()


func _exit_tree() -> void:
	_let_go()


## at: a point of the floor. Its mouth looks towards the other one.
func present(at: Vector3, towards: Vector3) -> void:
	_let_go()
	var way: Vector3 = Vector3(towards.x - at.x, 0.0, towards.z - at.z)
	transform = Transform3D(Basis.IDENTITY if way.is_zero_approx() else Basis.looking_at(way), at)
	_is_new = true
	_turn = 0.0
	_gulp = 0.0
	_seen_gulp = 0.0
	show_state(0.0, false, 0)
	_is_new = true
	_solid.collision_layer = Level.LAYER_BARRIER | Debris.LAYER_TARGET
	show()
	set_process(true)
	set_physics_process(true)


## charge: from 0 to 1; while it runs, what is left. restored: how many times it has been powered.
func show_state(charge: float, is_running: bool, restored: int) -> void:
	_charge = clampf(charge, 0.0, 1.0)
	_is_running = is_running
	_restored = clampi(restored, 0, MOST_RESTORED)
	if _is_new:
		_is_new = false
		_seen_charge = _charge
		_seen_running = 1.0 if _is_running else 0.0
		_seen_restored = _restored
		_show()


## If somebody there is in its circle.
func covers(at: Vector3) -> bool:
	return visible and Vector2(at.x - position.x, at.z - position.z).length() <= RADIUS


## The piece flies into its mouth and is gone.
func swallow(piece: Debris) -> void:
	if not visible or _swallowed.any(func(one: Swallowed) -> bool: return one.piece == piece):
		return
	piece.cancel_launch()
	# Nobody else can take it, nor is it in the way.
	piece.capture(Vector3.ZERO)
	var one: Swallowed = Swallowed.new()
	one.piece = piece
	one.from = global_transform.affine_inverse() * piece.global_position
	one.turned = piece.global_basis.orthonormalized()
	one.size = piece.visual_scale
	_swallowed.append(one)


## Neither seen nor in the way until the next present().
func stop() -> void:
	_let_go()
	_solid.collision_layer = 0
	hide()
	set_process(false)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_watch()
	for one: Swallowed in _swallowed.duplicate() as Array[Swallowed]:
		_carry(one, delta)


func _process(delta: float) -> void:
	_seen_charge = move_toward(_seen_charge, _charge, FILL_RATE * delta)
	_seen_running = move_toward(_seen_running, 1.0 if _is_running else 0.0, START_RATE * delta)
	_seen_restored = move_toward(_seen_restored, _restored, START_RATE * delta)
	_gulp = maxf(_gulp - GULP_FADE * delta, 0.0)
	_seen_gulp = lerpf(_seen_gulp, _gulp, 1.0 - exp(-GULP_RATE * delta))
	_turn = fposmod(_turn + (_seen_running * RUN_SPEED + _seen_gulp * GULP_SPEED) * delta, TAU)
	_show()


# ---- What is thrown at it

## Its body tells nobody what touches it: the pieces do.
func _watch() -> void:
	for piece: Debris in Debris.active:
		if piece.state == Debris.State.LAUNCHED and piece not in _watched:
			_watched.append(piece)
			piece.impacted.connect(_on_impacted)
			piece.tree_exiting.connect(_forget.bind(piece), CONNECT_ONE_SHOT)
	for piece: Debris in _watched.duplicate() as Array[Debris]:
		if piece.state != Debris.State.LAUNCHED:
			_forget(piece)


func _forget(piece: Debris) -> void:
	_watched.erase(piece)
	piece.impacted.disconnect(_on_impacted)
	var gone: Callable = _forget.bind(piece)
	if piece.tree_exiting.is_connected(gone):
		piece.tree_exiting.disconnect(gone)


func _on_impacted(piece: Debris, target: Node3D, at: Vector3) -> void:
	if target == _solid and visible:
		fed.emit(piece, at)


# ---- What it swallows

## Out in front of the mouth, around it and in, ever smaller.
func _carry(one: Swallowed, delta: float) -> void:
	if not is_instance_valid(one.piece) or one.piece.is_queued_for_deletion():
		_swallowed.erase(one)
		return
	one.time += delta
	var t: float = one.time / SWALLOW_SECONDS
	if t >= 1.0:
		_swallowed.erase(one)
		_gulp = minf(_gulp + GULP * (SOFT_GULP if _is_calm else 1.0), SOFT_GULP if _is_calm else 1.0)
		one.piece.queue_free()
		return
	# From behind it goes higher, over the machine.
	var over: Vector3 = MOUTH + OUT * SWALLOW_WAY + Vector3.UP * maxf(one.from.z, 0.0) * 0.5
	var eased: float = t * (0.6 + 0.4 * t)
	var at: Vector3 = one.from.lerp(over, eased).lerp(over.lerp(BOTTOM, eased), eased)
	var angle: float = t * SWALLOW_TURNS * TAU
	var up: Vector3 = Vector3(0.0, OUT.z, -OUT.y)
	at += (Vector3.RIGHT * cos(angle) + up * sin(angle)) * SWALLOW_SWIRL * sin(PI * t) * (1.0 - t)
	var axis: Vector3 = global_basis * OUT
	one.piece.visual_scale = lerpf(one.size, SWALLOWED_SCALE, t * t)
	one.piece.move_in_orbit(Transform3D(Basis(axis, SWALLOW_SPIN * one.time) * one.turned, global_transform * at), 0.0)


func _let_go() -> void:
	for one: Swallowed in _swallowed:
		if is_instance_valid(one.piece):
			one.piece.queue_free()
	_swallowed.clear()
	for piece: Debris in _watched.duplicate() as Array[Debris]:
		_forget(piece)


# ---- What is seen

func _show() -> void:
	for part: MeshInstance3D in [_body, _glow, _zone] as Array[MeshInstance3D]:
		part.set_instance_shader_parameter(&"charge", _seen_charge)
		part.set_instance_shader_parameter(&"running", _seen_running)
		part.set_instance_shader_parameter(&"gulp", _seen_gulp)
	_body.set_instance_shader_parameter(&"turn", _turn)
	_glow.set_instance_shader_parameter(&"turn", _turn)
	_body.set_instance_shader_parameter(&"restored", _seen_restored)
	var strength: float = maxf(_seen_running, _seen_charge * 0.4) + _seen_gulp * 0.4
	_glow.visible = strength > 0.0
	_light.visible = _has_light and strength > 0.02
	_light.light_energy = LIGHT_ENERGY * strength
	_light.light_color = FEED_COLOR.lerp(RUN_COLOR, _seen_running)


func _follow_settings() -> void:
	_is_calm = Settings.data.reduce_flashes
	_has_light = Settings.data.quality == SettingsData.Quality.HIGH
	for part: MeshInstance3D in [_body, _zone] as Array[MeshInstance3D]:
		part.set_instance_shader_parameter(&"liveliness", SOFT_LIVELINESS if _is_calm else 1.0)
	_show()


## The camera goes through it, as through the enemies, and what is in front of the player is seen through.
func _make_solid() -> void:
	if _solid_shape == null:
		var points: PackedVector3Array = [Vector3.UP * BODY_HEIGHT]
		for i: int in BODY_SIDES:
			var out: Vector3 = Vector3(BODY_RADIUS, 0.0, 0.0).rotated(Vector3.UP, TAU * i / BODY_SIDES)
			points.append(out)
			points.append(out + Vector3.UP * BODY_EDGE)
		_solid_shape = ConvexPolygonShape3D.new()
		_solid_shape.points = points
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = _solid_shape
	var smooth: PhysicsMaterial = PhysicsMaterial.new()
	smooth.friction = 0.0
	_solid.physics_material_override = smooth
	_solid.collision_mask = 0
	_solid.name = "Solid"
	_solid.add_child(collider)
	add_child(_solid)


func _make_what_is_seen() -> void:
	if _glow_mesh == null:
		_glow_mesh = _make_glow()
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = ZONE_SHADER
		material.set_shader_parameter(&"grown", ZONE_GROWN)
		material.render_priority = Projectile.SHOT_PRIORITY - 2
		_zone_mesh = PlaneMesh.new()
		_zone_mesh.size = Vector2.ONE * 2.0 * RADIUS * ZONE_GROWN
		_zone_mesh.material = material
	_body.name = "Body"
	_body.mesh = MESH
	_body.add_child(_shadow_of(SHADOW))
	_glow.name = "Glow"
	_glow.mesh = _glow_mesh
	_zone.name = "Zone"
	_zone.mesh = _zone_mesh
	_zone.position.y = StrikeZone.HEIGHT
	for part: MeshInstance3D in [_body, _glow, _zone] as Array[MeshInstance3D]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
	add_child(Look.contact_shadow(Vector2.ONE * BODY_RADIUS * 2.9))
	_light.name = "Light"
	_light.position = MOUTH + OUT * 0.7
	_light.omni_range = LIGHT_RANGE
	_light.shadow_enabled = false
	add_child(_light)


static func _shadow_of(mesh: Mesh) -> MeshInstance3D:
	var caster: MeshInstance3D = MeshInstance3D.new()
	caster.name = "Shadow"
	caster.mesh = mesh
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return caster


## The whirl in the mouth and the shaft of light over it, in one: see generator_glow.gdshader.
static func _make_glow() -> ArrayMesh:
	const SIDES: int = 32
	var turned: Basis = Basis(Vector3.RIGHT, LEAN)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Of each: how far from the axis, along it, how far in and which of the two it is.
	var rings: Array[Vector4] = [Vector4(0.635, 0.4, 0.0, 0.0), Vector4(0.44, 0.2, 0.4, 0.0), Vector4(0.2, 0.04, 0.8, 0.0),
			Vector4(0.02, 0.0, 1.0, 0.0), Vector4(0.6, 0.46, 0.0, 1.0), Vector4(0.74, 1.8, 0.33, 1.0), Vector4(1.05, 0.46 + SHAFT_HEIGHT, 1.0, 1.0)]
	for ring: Vector4 in rings:
		for side: int in SIDES + 1:
			var around: Vector2 = Vector2.from_angle(TAU * side / SIDES)
			tool.set_color(Color(ring.w, 0.0, 0.0))
			tool.set_uv(Vector2(float(side) / SIDES, ring.z))
			tool.set_normal(turned * Vector3(around.x, around.y, 0.0))
			tool.add_vertex(PIVOT + turned * Vector3(around.x * ring.x, around.y * ring.x, -ring.y))
	for ring: int in rings.size() - 1:
		if rings[ring].w != rings[ring + 1].w:
			continue
		for side: int in SIDES:
			var a: int = ring * (SIDES + 1) + side
			var b: int = a + SIDES + 1
			for index: int in [a, a + 1, b, a + 1, b + 1, b] as Array[int]:
				tool.add_index(index)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = GLOW_SHADER
	tool.set_material(material)
	return tool.commit()
