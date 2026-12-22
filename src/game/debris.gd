class_name Debris
extends RigidBody3D
## A piece of junk: lies around, orbits in a vortex or flies as a projectile.
## Create it with Debris.create(). The vortex moves it while it orbits.

## Once per launch, on hitting something solid. The state is already LOOSE.
signal impacted(debris: Debris, target: Node3D, position: Vector3)

enum State { LOOSE, ORBITING, LAUNCHED }
enum Kind { CRATE, BARREL, AC_UNIT, CAR, SCRAP }

const LAYER_DEBRIS: int = 8
## Whatever a launched piece must hit, such as the drones, goes on this layer.
const LAYER_TARGET: int = 16
const LAUNCH_SPEED: float = 38.0
const LAUNCH_SECONDS: float = 3.0
const LAUNCH_ROLL: float = 9.0

## By kind.
const MASSES: Array[float] = [3.0, 6.0, 12.0, 20.0, 4.0]
const SIZES: Array[Vector3] = [Vector3(0.75, 0.75, 0.75), Vector3(0.72, 1.0, 0.72),
		Vector3(1.15, 0.85, 0.85), Vector3(1.1, 0.95, 2.2), Vector3(0.6, 0.35, 0.7)]
## Pieces shrink while they orbit, so that they do not cover the view.
const ORBIT_SCALES: Array[float] = [0.75, 0.75, 0.7, 0.58, 0.85]
const COLORS: Array[Color] = [Color(0.05, 0.75, 1.0), Color(0.3, 1.0, 0.25),
		Color(0.5, 0.22, 1.0), Color(1.0, 0.1, 0.65), Color(0.75, 0.9, 1.0)]
const METAL: Color = Color(0.13, 0.14, 0.22, 0.0)
const PALE_METAL: Color = Color(0.25, 0.27, 0.39, 0.0)

## Not the player, who would crush pieces through a wall. The vortex shoves them.
const LOOSE_MASK: int = Arena.LAYER_WORLD | Arena.LAYER_BARRIER | LAYER_DEBRIS
## Launched pieces push the loose ones aside without being stopped by them.
const LAUNCHED_MASK: int = Arena.LAYER_WORLD | Arena.LAYER_BARRIER | LAYER_TARGET
## Contacts flatter than this against the scenery are grazes, not impacts. Any
## touch counts on a target.
const GRAZE: float = 0.12

## Every piece in the tree.
static var active: Array[Debris] = []
## Shared by all the pieces of a kind.
static var _meshes: Dictionary[Kind, Mesh] = {}
static var _shapes: Dictionary[Kind, Shape3D] = {}
static var _material: ShaderMaterial

var kind: Kind = Kind.CRATE
var state: State = State.LOOSE
## How much it loads the vortex.
var mass_value: float = 0.0
## Only while it is LAUNCHED, and in the signal of its impact.
var damage: float = 0.0
## For the vortex, which integrates the orbit by itself.
var orbit_velocity: Vector3 = Vector3.ZERO
var orbit_spin: Vector3 = Vector3.ZERO

var _visual: MeshInstance3D
var _time_left: float = 0.0
var _heading: Vector3 = Vector3.ZERO
var _hit: Object
var _hit_position: Vector3 = Vector3.ZERO


static func create(new_kind: Kind) -> Debris:
	if not _meshes.has(new_kind):
		_meshes[new_kind] = _build_mesh(new_kind)
		_shapes[new_kind] = _build_shape(new_kind)
	var piece: Debris = Debris.new()
	piece.kind = new_kind
	piece.mass_value = MASSES[new_kind]
	piece.mass = piece.mass_value
	piece.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	piece.max_contacts_reported = 4
	piece.collision_layer = LAYER_DEBRIS
	piece.collision_mask = LOOSE_MASK
	piece.angular_damp = 0.6
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = _shapes[new_kind]
	piece.add_child(collider)
	piece._visual = MeshInstance3D.new()
	piece._visual.mesh = _meshes[new_kind]
	piece.add_child(piece._visual)
	return piece


func _enter_tree() -> void:
	active.append(self)


func _ready() -> void:
	# Not in create(): the engine turns it on when the node becomes ready.
	set_physics_process(false)


func _exit_tree() -> void:
	active.erase(self)


## Runs only while launched. Contacts arrive just before, in _integrate_forces().
func _physics_process(delta: float) -> void:
	_time_left -= delta
	if _hit == null and _time_left > 0.0:
		return
	var target: Node3D = _hit as Node3D if is_instance_valid(_hit) else null
	_become_loose()
	if target != null:
		impacted.emit(self, target, _hit_position)
	damage = 0.0


func _integrate_forces(body_state: PhysicsDirectBodyState3D) -> void:
	if state != State.LAUNCHED or _hit != null:
		return
	for i: int in body_state.get_contact_count():
		var collider: CollisionObject3D = body_state.get_contact_collider_object(i) as CollisionObject3D
		if collider == null or collider.collision_layer & LAUNCHED_MASK == 0:
			continue
		var is_target: bool = collider.collision_layer & LAYER_TARGET != 0
		# The normal points at this piece, so leaving a wall behind is no impact.
		if is_target or body_state.get_contact_local_normal(i).dot(_heading) < -GRAZE:
			_hit = collider
			_hit_position = body_state.get_contact_collider_position(i)
			return


## Pieces in orbit thin out where they would cover the character of this vortex.
static func set_view_focus(center: Vector3) -> void:
	if _material != null:
		_material.set_shader_parameter(&"focus", center)


## Radius of the circle on the floor that covers it, whichever way it is turned.
static func footprint_radius(of_kind: Kind) -> float:
	return Vector2(SIZES[of_kind].x, SIZES[of_kind].z).length() / 2.0


func shape() -> Shape3D:
	return _shapes[kind]


## Hands the piece over to a vortex: no physics and no collisions.
func capture(spin: Vector3) -> void:
	state = State.ORBITING
	orbit_velocity = linear_velocity
	orbit_spin = spin
	collision_layer = 0
	collision_mask = 0
	freeze = true
	_visual.set_instance_shader_parameter(&"in_orbit", 1.0)


## One tick in orbit. Bodies in orbit do not move by themselves.
func move_in_orbit(to: Transform3D, scale_weight: float) -> void:
	global_transform = to
	_visual.scale = _visual.scale.lerp(Vector3.ONE * ORBIT_SCALES[kind], scale_weight)


## Shoots it from a transform, in a straight line.
func launch(from: Transform3D, direction: Vector3, launch_damage: float) -> void:
	_leave_orbit(from)
	state = State.LAUNCHED
	damage = launch_damage
	collision_mask = LAUNCHED_MASK
	continuous_cd = true
	contact_monitor = true
	gravity_scale = 0.0
	linear_velocity = direction * LAUNCH_SPEED
	angular_velocity = direction * LAUNCH_ROLL
	_heading = direction
	_hit = null
	_time_left = LAUNCH_SECONDS
	set_physics_process(true)


## Drops it from an orbit.
func release(from: Transform3D, velocity: Vector3) -> void:
	_leave_orbit(from)
	_become_loose()
	linear_velocity = velocity
	angular_velocity = orbit_spin


## Ends its flight, if it is in one, without hitting anything.
func cancel_launch() -> void:
	if state == State.LAUNCHED:
		_become_loose()
		linear_velocity *= 0.2
		damage = 0.0


func _leave_orbit(from: Transform3D) -> void:
	# In this order: while frozen, a new transform waits for the next step.
	freeze = false
	global_transform = from
	collision_layer = LAYER_DEBRIS
	_visual.scale = Vector3.ONE
	_visual.set_instance_shader_parameter(&"in_orbit", 0.0)


func _become_loose() -> void:
	state = State.LOOSE
	collision_mask = LOOSE_MASK
	continuous_cd = false
	contact_monitor = false
	gravity_scale = 1.0
	_hit = null
	set_physics_process(false)


static func _build_shape(for_kind: Kind) -> Shape3D:
	var size: Vector3 = SIZES[for_kind]
	if for_kind == Kind.BARREL:
		var cylinder: CylinderShape3D = CylinderShape3D.new()
		cylinder.radius = size.x / 2.0
		cylinder.height = size.y
		return cylinder
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	return box


## Everything goes into a single surface, so each piece is one draw call.
static func _build_mesh(for_kind: Kind) -> Mesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var neon: Color = COLORS[for_kind]
	var size: Vector3 = SIZES[for_kind]
	match for_kind:
		Kind.CRATE:
			_add_box(tool, Vector3.ZERO, size * 0.94, METAL)
			_add_edges(tool, Vector3.ZERO, size, 0.05, neon)
			for axis: int in 3:
				var plate: Vector3 = size * 0.5
				plate[axis] = size[axis]
				_add_box(tool, Vector3.ZERO, plate, PALE_METAL)
		Kind.BARREL:
			_add_cylinder(tool, 0.0, size.x * 0.47, size.y * 0.96, METAL)
			for y: float in [-0.48, 0.48] as Array[float]:
				_add_cylinder(tool, y * size.y, size.x * 0.5, size.y * 0.04, PALE_METAL)
			for y: float in [-0.2, 0.2] as Array[float]:
				_add_cylinder(tool, y * size.y, size.x * 0.5, 0.07, neon)
			_add_box(tool, Vector3.ZERO, Vector3(0.2, size.y * 1.0, 0.2), neon)
		Kind.AC_UNIT:
			_add_box(tool, Vector3.ZERO, size * Vector3(0.96, 0.96, 0.92), PALE_METAL)
			_add_edges(tool, Vector3.ZERO, size, 0.045, neon)
			for slat: int in 4:
				var y: float = (slat - 1.5) * size.y * 0.19
				_add_box(tool, Vector3(0, y, 0), Vector3(size.x * 0.78, 0.07, size.z * 0.99), METAL)
			_add_cylinder(tool, size.y * 0.485, size.z * 0.36, 0.03, neon)
			_add_cylinder(tool, size.y * 0.49, size.z * 0.3, 0.035, METAL)
		Kind.CAR:
			_add_car(tool, neon)
		Kind.SCRAP:
			_add_box(tool, Vector3.ZERO, size * Vector3(0.9, 0.5, 1.0), PALE_METAL)
			_add_box(tool, Vector3(0.05, 0.02, -0.08), size * Vector3(0.6, 0.95, 0.35), METAL,
					Basis(Vector3.UP, 0.5))
			_add_box(tool, Vector3(0, 0.01, 0.12), size * Vector3(1.0, 0.56, 0.12), neon)
	var mesh: ArrayMesh = tool.commit()
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://src/game/debris.gdshader")
	mesh.surface_set_material(0, _material)
	return mesh


## A stubby car that looks towards -Z, which is also how it flies.
static func _add_car(tool: SurfaceTool, neon: Color) -> void:
	const RED: Color = Color(1.0, 0.03, 0.12)
	const WHITE: Color = Color(0.8, 0.95, 1.0)
	_add_box(tool, Vector3(0, -0.12, 0), Vector3(1.0, 0.34, 2.16), PALE_METAL)
	_add_box(tool, Vector3(0, 0.2, 0.14), Vector3(0.86, 0.4, 1.1), METAL)
	_add_box(tool, Vector3(0, 0.42, 0.14), Vector3(0.8, 0.06, 0.96), PALE_METAL)
	_add_box(tool, Vector3(0, 0.08, 0.14), Vector3(0.92, 0.04, 1.18), neon)
	for side: float in [-1.0, 1.0] as Array[float]:
		_add_box(tool, Vector3(side * 0.51, -0.22, 0), Vector3(0.04, 0.05, 1.9), neon)
		_add_box(tool, Vector3(side * 0.33, -0.06, -1.07), Vector3(0.24, 0.1, 0.06), WHITE)
		_add_box(tool, Vector3(side * 0.3, -0.06, 1.07), Vector3(0.32, 0.07, 0.06), neon)
		for axle: float in [-0.68, 0.68] as Array[float]:
			_add_cylinder(tool, 0.0, 0.23, 0.2, METAL,
					Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(side * 0.45, -0.25, axle)))
			_add_cylinder(tool, 0.0, 0.11, 0.21, neon,
					Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(side * 0.45, -0.25, axle)))


static func _add_edges(tool: SurfaceTool, center: Vector3, size: Vector3, width: float, color: Color) -> void:
	for axis: int in 3:
		var edge: Vector3 = Vector3.ONE * width
		edge[axis] = size[axis]
		var a: int = (axis + 1) % 3
		var b: int = (axis + 2) % 3
		for corner: int in 4:
			var at: Vector3 = center
			at[a] += (size[a] - width) * (0.5 if corner & 1 else -0.5)
			at[b] += (size[b] - width) * (0.5 if corner & 2 else -0.5)
			_add_box(tool, at, edge, color)


static func _add_box(tool: SurfaceTool, at: Vector3, size: Vector3, color: Color,
		turned: Basis = Basis.IDENTITY) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	_append(tool, box, Transform3D(turned, at), color)


static func _add_cylinder(tool: SurfaceTool, y: float, radius: float, height: float, color: Color,
		placed: Transform3D = Transform3D.IDENTITY) -> void:
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = 14
	cylinder.rings = 0
	_append(tool, cylinder, placed.translated_local(Vector3.UP * y), color)


static func _append(tool: SurfaceTool, mesh: PrimitiveMesh, placed: Transform3D, color: Color) -> void:
	var arrays: Array = mesh.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	tool.set_color(color)
	for index: int in indices:
		tool.set_normal(placed.basis * normals[index])
		tool.add_vertex(placed * vertices[index])
