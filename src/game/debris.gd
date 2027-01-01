class_name Debris
extends RigidBody3D
## A piece of junk: lies around, orbits in a vortex or flies as a projectile.
## Create it with Debris.create(). The vortex moves it while it orbits, and DebrisView
## draws them all.

## Once per launch, on hitting something solid. The state is already LOOSE.
signal impacted(debris: Debris, target: Node3D, position: Vector3)

enum State { LOOSE, ORBITING, LAUNCHED }
enum Kind { CRATE, BARREL, CARGO, CAR, SCRAP }

const LAYER_DEBRIS: int = 8
## Whatever a launched piece must hit, such as the drones, goes on this layer.
const LAYER_TARGET: int = 16
const LAUNCH_SPEED: float = 38.0
const LAUNCH_SECONDS: float = 3.0
const LAUNCH_ROLL: float = 9.0

## By kind.
const MASSES: Array[float] = [3.0, 6.0, 12.0, 20.0, 4.0]
## No piece of the kind is larger than this.
const SIZES: Array[Vector3] = [Vector3(1.0, 0.66, 1.12), Vector3(0.62, 1.5, 0.62),
		Vector3(0.84, 0.56, 1.5), Vector3(1.04, 0.84, 2.26), Vector3(0.5, 0.34, 1.1)]
## Pieces shrink while they orbit, so that they do not cover the view.
const ORBIT_SCALES: Array[float] = [0.62, 0.62, 0.55, 0.48, 0.7]
## Of what they leave behind when they fly.
const COLORS: Array[Color] = [Color(0.05, 0.75, 1.0), Color(0.3, 1.0, 0.25),
		Color(0.5, 0.22, 1.0), Color(0.85, 0.2, 1.0), Color(0.75, 0.9, 1.0)]

## What each piece can be: its name in one of the libraries, and its body in metres, that its model fills. See
## tools/blender/things/scrap.py.
const VARIANTS: Array[Dictionary] = [
	{"kind": Kind.CRATE, "model": "toolbox", "size": Vector3(0.976, 0.548, 0.506), "round": false},
	{"kind": Kind.CRATE, "model": "instrument", "size": Vector3(0.934, 0.619, 0.452), "round": false},
	{"kind": Kind.CRATE, "model": "tote", "size": Vector3(0.524, 0.622, 0.939), "round": false},
	{"kind": Kind.BARREL, "model": "drum_white", "size": Vector3(0.568, 0.888, 0.568), "round": true},
	{"kind": Kind.BARREL, "model": "drum_blue", "size": Vector3(0.537, 0.968, 0.537), "round": true},
	{"kind": Kind.BARREL, "model": "drum_steel", "size": Vector3(0.566, 0.826, 0.566), "round": true},
	{"kind": Kind.BARREL, "model": "gas_bottle", "size": Vector3(0.502, 0.796, 0.502), "round": true},
	{"kind": Kind.CARGO, "model": "duct", "size": Vector3(0.822, 0.556, 1.493), "round": false},
	{"kind": Kind.CARGO, "model": "switchgear", "size": Vector3(0.833, 0.549, 1.4), "round": false},
	{"kind": Kind.CARGO, "model": "motor", "size": Vector3(0.649, 0.557, 0.967), "round": false},
	{"kind": Kind.CAR, "model": "cabinet", "size": Vector3(0.978, 0.812, 2.106), "round": false},
	{"kind": Kind.CAR, "model": "pipework", "size": Vector3(0.928, 0.392, 2.22), "round": false},
	{"kind": Kind.SCRAP, "model": "robot_plate", "size": Vector3(0.471, 0.327, 0.826), "round": false},
	{"kind": Kind.SCRAP, "model": "piston", "size": Vector3(0.253, 0.252, 1.048), "round": false},
]
const MODELS: Array[MeshLibrary] = [preload("res://assets/vortice/props/scrap_small.res"), preload("res://assets/vortice/props/scrap_large.res")]

## Not the player, who would crush pieces through a wall. The vortex shoves them.
const LOOSE_MASK: int = Level.LAYER_WORLD | Level.LAYER_BARRIER | LAYER_DEBRIS | MovingLoad.LAYER
## Launched pieces push the loose ones aside without being stopped by them.
const LAUNCHED_MASK: int = Level.LAYER_WORLD | Level.LAYER_BARRIER | LAYER_TARGET | MovingLoad.LAYER
## Contacts flatter than this against the scenery are grazes, not impacts. Any
## touch counts on a target.
const GRAZE: float = 0.12

## Every piece in the tree.
static var active: Array[Debris] = []
## Apart from the luck of the game, that what is only seen must not change.
static var _looks: RandomNumberGenerator = RandomNumberGenerator.new()
## By variant.
static var _meshes: Array[Mesh] = []
static var _far_meshes: Array[Mesh] = []
static var _shapes: Array[Shape3D] = []
static var _sizes: Array[Vector3] = []
static var _placements: Array[Transform3D] = []

var kind: Kind = Kind.CRATE
## Index in VARIANTS.
var variant: int = 0
## Of its body, in metres.
var size: Vector3 = Vector3.ONE
var state: State = State.LOOSE
## How much it loads the vortex.
var mass_value: float = 0.0
## Only while it is LAUNCHED, and in the signal of its impact.
var damage: float = 0.0
## A zone of gravity has already made its blow heavier, in this flight.
var is_pressed: bool = false
## For the vortex, which integrates the orbit by itself.
var orbit_velocity: Vector3 = Vector3.ZERO
var orbit_spin: Vector3 = Vector3.ZERO

## Only what is seen, for DebrisView.
var visual_scale: float = 1.0
## From 0 to 1: its color among those of its kind, if it still has its lid, and its dents. 0 is as it was made.
var look: float = 0.0
## If it is drawn with its simpler mesh.
var is_far: bool = false
## Seconds that it has been where nobody can take it, for DebrisSpawner.
var lost_time: float = 0.0
## Tick in which a vortex last pulled at it.
var pulled_tick: int = -1000
## From 0 to 1, how much the vortex makes it shine.
var glow: float = 0.0

var _time_left: float = 0.0
var _heading: Vector3 = Vector3.ZERO
var _hit: Object
var _hit_position: Vector3 = Vector3.ZERO


## Without a variant, it takes one of the least seen.
static func create(new_kind: Kind, new_variant: int = -1) -> Debris:
	if _meshes.is_empty():
		_load_variants()
	var piece: Debris = Debris.new()
	piece.kind = new_kind
	piece.variant = new_variant if new_variant >= 0 else _rarest_variant(new_kind)
	piece.size = _sizes[piece.variant]
	piece.look = _looks.randf()
	piece.mass_value = MASSES[new_kind]
	piece.mass = piece.mass_value
	piece.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	piece.max_contacts_reported = 4
	piece.collision_layer = LAYER_DEBRIS
	piece.collision_mask = LOOSE_MASK
	piece.angular_damp = 0.6
	piece.continuous_cd = true
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = _shapes[piece.variant]
	piece.add_child(collider)
	return piece


## is_far: with few triangles, for a piece that is far from the camera.
static func variant_mesh(index: int, is_far: bool = false) -> Mesh:
	if _meshes.is_empty():
		_load_variants()
	return _far_meshes[index] if is_far else _meshes[index]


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


## Radius of the circle on the floor that covers it, whichever way it is turned.
static func footprint_radius(of_kind: Kind) -> float:
	return Vector2(SIZES[of_kind].x, SIZES[of_kind].z).length() / 2.0


func shape() -> Shape3D:
	return _shapes[variant]


## Where its model is, from its body.
func placement() -> Transform3D:
	return _placements[variant]


## Hands the piece over to a vortex: no physics and no collisions.
func capture(spin: Vector3) -> void:
	state = State.ORBITING
	orbit_velocity = linear_velocity
	orbit_spin = spin
	collision_layer = 0
	collision_mask = 0
	freeze = true


## One tick in orbit. Bodies in orbit do not move by themselves.
func move_in_orbit(to: Transform3D, scale_weight: float) -> void:
	global_transform = to
	visual_scale = lerpf(visual_scale, ORBIT_SCALES[kind], scale_weight)


## Shoots it from a transform, in a straight line.
func launch(from: Transform3D, direction: Vector3, launch_damage: float) -> void:
	_leave_orbit(from)
	state = State.LAUNCHED
	damage = launch_damage
	is_pressed = false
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
	visual_scale = 1.0


func _become_loose() -> void:
	state = State.LOOSE
	collision_mask = LOOSE_MASK
	continuous_cd = true
	contact_monitor = false
	gravity_scale = 1.0
	_hit = null
	set_physics_process(false)


static func _build_shape(for_variant: Dictionary, box_size: Vector3) -> Shape3D:
	if for_variant["round"]:
		var cylinder: CylinderShape3D = CylinderShape3D.new()
		cylinder.radius = box_size.x / 2.0
		cylinder.height = box_size.y
		return cylinder
	var box: BoxShape3D = BoxShape3D.new()
	box.size = box_size
	return box


## Takes the models from their files, once.
static func _load_variants() -> void:
	var found: Dictionary[StringName, Mesh] = {}
	for models: MeshLibrary in MODELS:
		for item: int in models.get_item_list():
			found[StringName(models.get_item_name(item))] = models.get_item_mesh(item)
	for variant: Dictionary in VARIANTS:
		var title: String = variant["model"]
		var mesh: Mesh = found[StringName(title)]
		_meshes.append(mesh)
		_far_meshes.append(found[StringName("%s_far" % title)])
		# Its middle goes to the middle of the body.
		_placements.append(Transform3D(Basis.IDENTITY, -mesh.get_aabb().get_center()))
		_sizes.append(variant["size"] as Vector3)
		_shapes.append(_build_shape(variant, variant["size"] as Vector3))


## The one with fewest copies around, so that there is always some of each.
static func _rarest_variant(of_kind: Kind) -> int:
	var counts: Dictionary[int, int] = {}
	for index: int in VARIANTS.size():
		if VARIANTS[index]["kind"] == of_kind:
			counts[index] = 0
	for piece: Debris in active:
		if counts.has(piece.variant):
			counts[piece.variant] += 1
	var least: int = counts.values().min()
	return counts.keys().filter(func(index: int) -> bool: return counts[index] == least).pick_random()
