class_name Remains
extends Node3D
## What the machines are made of, once it is out of them: splinters, bolts, cables, oil and
## smoke, and the marks that a fight leaves on the floor and the walls. All of it stays until
## its place is needed, and nothing in it is solid. A few draws for everything.

## How fast a puff goes, in m/s, for each metre of its size.
const PUFF_SPEED: float = 2.2
const SPLINTERS: int = 1100
const BOLTS: int = 360
const DROPS: int = 700
const CABLES: int = 80
const PUFFS: int = 200
const MARKS: int = 260
## With the low quality, how many there are of each, and how many come out.
const LOW_PART: float = 0.25
const LOW_AMOUNT: float = 0.4
## Off the surface, in metres.
const MARK_HEIGHT: float = 0.025
const GRAVITY: float = 18.0
const FUMES: int = 24
const SECTORS: int = 8
## Nothing flies further than this.
const REACH: float = 7.0
## A floor lower than this below something is not the floor that it falls on.
const DEPTH: float = 12.0
const NO_FLOOR: float = -60.0
const SAME_FLOOR: float = 0.4
## What bursts this near, in the same tick, has the same walls around.
const SAME_PLACE: float = 1.6
const SQRT_TWO: float = 1.4143

## Set by the director.
static var is_low: bool = false


## Something that goes on smoking, still or on the move.
class Fume:
	var at: Vector3
	## What it goes with, if to anything.
	var node: Node3D
	## Asked apart: once freed, the node looks like none.
	var follows: bool = false
	var left: float = 0.0
	var gap: float = 0.4
	var wait: float = 0.0
	var size: float = 0.5
	var dark: float = 1.0


var splinters: Swarm
var bolts: Swarm
var drops: Swarm
var cables: Swarm
var smoke: Swarm
var marks: Swarm

var _swarms: Array[Swarm] = []
var _fumes: Array[Fume] = []
var _query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
## How far each way is free, around the last thing that burst, and its floor.
var _room: PackedFloat32Array = []
var _floor: float = 0.0
var _looked_from: Vector3 = Vector3.INF
var _looked_tick: int = -1
## From there to what bursts now: that much less is free.
var _aside: float = 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	splinters = _add(VfxKit.splinter(), VfxKit.material("scrap", "PLATE"), SPLINTERS)
	bolts = _add(VfxKit.screw(), VfxKit.material("scrap"), BOLTS)
	drops = _add(VfxKit.drop(), VfxKit.material("scrap", "DROP"), DROPS)
	cables = _add(VfxKit.cable(), VfxKit.material("scrap", "CABLE"), CABLES)
	smoke = _add(VfxKit.quad(), VfxKit.material("smoke"), PUFFS)
	marks = _add(VfxKit.plane(), VfxKit.material("mark"), MARKS)
	for i: int in FUMES:
		_fumes.append(Fume.new())
	_room.resize(SECTORS)
	_query.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER


func _process(delta: float) -> void:
	for swarm: Swarm in _swarms:
		swarm.tick(delta)
	for fume: Fume in _fumes:
		if fume.left > 0.0:
			_keep_smoking(fume, delta)


func apply_quality() -> void:
	for swarm: Swarm in _swarms:
		swarm.limit = roundi(swarm.multimesh.instance_count * (LOW_PART if is_low else 1.0))


func clear() -> void:
	for swarm: Swarm in _swarms:
		swarm.clear()
	for fume: Fume in _fumes:
		fume.left = 0.0
		fume.node = null
	# The next one may be in another place.
	_looked_tick = -1


## Bits of metal from a point, most of them that way. heat: how much they glow at first.
func throw_metal(at: Vector3, way: Vector3, speed: float, some_splinters: int, some_bolts: int, heat: float,
		size: float = 1.0) -> void:
	_look_around(at)
	for i: int in _amount(some_splinters):
		_throw(splinters, at, way, speed * randf_range(0.35, 1.0), size * randf_range(0.5, 1.7), heat)
	for i: int in _amount(some_bolts):
		_throw(bolts, at, way, speed * randf_range(0.5, 1.15), size * randf_range(0.8, 1.6), heat * 0.5)


## Drops of it, and the pools that they leave are theirs. See spill() for a large one.
func throw_oil(at: Vector3, way: Vector3, speed: float, some: int, size: float = 1.0) -> void:
	_look_around(at)
	for i: int in _amount(some):
		_throw(drops, at, way, speed * randf_range(0.2, 0.9), size * randf_range(0.5, 1.8), 0.0)


func throw_cables(at: Vector3, way: Vector3, speed: float, some: int, size: float = 1.0) -> void:
	_look_around(at)
	for i: int in _amount(some):
		_throw(cables, at, way, speed * randf_range(0.4, 0.8), size * randf_range(0.7, 1.4), 0.0)


## Several puffs at once.
func blow_smoke(at: Vector3, way: Vector3, some: int, size: float, seconds: float, dark: float = 1.0) -> void:
	for i: int in _amount(some):
		var aside: Vector3 = Vector3(randf_range(-1, 1), randf_range(-0.4, 1), randf_range(-1, 1))
		smoke.add((way + aside) * size * PUFF_SPEED, Vector3(size * randf_range(0.7, 1.2), dark, 0.65), at + aside * size * 0.4,
				seconds * randf_range(0.6, 1.1))


## It smokes for a while, wherever that node goes, or there if there is none.
func smolder(at: Vector3, seconds: float, size: float, gap: float, node: Node3D = null, dark: float = 1.0) -> void:
	var chosen: Fume = _fumes[0]
	for fume: Fume in _fumes:
		if node != null and fume.node == node and fume.left > 0.0:
			chosen = fume
			break
		if fume.left < chosen.left:
			chosen = fume
	chosen.at = at
	chosen.node = node
	chosen.follows = node != null
	chosen.left = seconds
	chosen.size = size
	chosen.gap = gap * (2.0 if is_low else 1.0)
	chosen.dark = dark
	chosen.wait = minf(chosen.wait, chosen.gap)


## A burn on any surface. danger: made by an enemy shot, which is the only red.
func burn(at: Vector3, normal: Vector3, radius: float, heat: float = 1.0, danger: bool = false) -> void:
	_mark(at, normal, radius, Color(0.0, heat, 1.0 if danger else 0.0, 0.0))


## Oil on the floor under there, if there is any.
func spill(at: Vector3, radius: float) -> void:
	var under: float = floor_under(at)
	if under > NO_FLOOR:
		_mark(Vector3(at.x, under, at.z), Vector3.UP, radius, Color(1.0, 0.0, 0.0, 0.0))


## Height of what is below, or NO_FLOOR.
func floor_under(at: Vector3) -> float:
	var hit: Dictionary = _ray(at, at + Vector3.DOWN * DEPTH)
	return (hit["position"] as Vector3).y if not hit.is_empty() else NO_FLOOR


func _add(mesh: Mesh, material: ShaderMaterial, count: int) -> Swarm:
	var swarm: Swarm = Swarm.new(mesh, material, count)
	add_child(swarm)
	_swarms.append(swarm)
	return swarm


func _amount(some: int) -> int:
	return ceili(some * LOW_AMOUNT) if is_low else some


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	_query.from = from
	_query.to = to
	return get_world_3d().direct_space_state.intersect_ray(_query)


## Once for everything that a death throws: it takes many rays.
func _look_around(at: Vector3) -> void:
	_aside = 0.0
	if _looked_tick == Engine.get_physics_frames() and _looked_from.distance_to(at) < SAME_PLACE:
		# More than it is: a wall may be across the way that was looked at.
		_aside = Vector2(at.x - _looked_from.x, at.z - _looked_from.z).length() * SQRT_TWO
		return
	_looked_tick = Engine.get_physics_frames()
	_looked_from = at
	_floor = floor_under(at)
	for i: int in SECTORS:
		var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / SECTORS)
		var hit: Dictionary = _ray(at, at + way * REACH)
		_room[i] = REACH if hit.is_empty() else maxf(at.distance_to(hit["position"] as Vector3) - 0.15, 0.0)
		# Nor over the edge of a pit, where they would lie on nothing.
		var near: Vector3 = at + way * minf(_room[i], 1.8)
		if absf(floor_under(near) - _floor) > SAME_FLOOR:
			_room[i] = minf(_room[i], 0.7)


## Where it will be once it has fallen has to be a place where it can lie.
func _throw(swarm: Swarm, at: Vector3, way: Vector3, speed: float, size: float, heat: float) -> void:
	var aside: Vector3 = Vector3(randfn(0.0, 0.6), randfn(0.35, 0.5), randfn(0.0, 0.6))
	var velocity: Vector3 = (way + aside) * speed
	var from: Vector3 = at + aside * 0.12
	var fall: float = (velocity.y + sqrt(velocity.y * velocity.y + 2.0 * GRAVITY * maxf(from.y - _floor, 0.0))) / GRAVITY
	var flat: Vector2 = Vector2(velocity.x, velocity.z)
	var sector: int = posmod(floori(atan2(-flat.y, flat.x) / TAU * SECTORS), SECTORS)
	var far: float = flat.length() * (fall + 0.17)
	var room: float = maxf(minf(_room[sector], _room[(sector + 1) % SECTORS]) - _aside, 0.0)
	if far > room:
		velocity *= Vector3(room / far, 1.0, room / far)
	swarm.add(velocity, Vector3(_floor, size, heat), from)


func _mark(at: Vector3, normal: Vector3, radius: float, about: Color) -> void:
	var side: Vector3 = Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.UP
	var along: Vector3 = side.cross(normal).normalized().rotated(normal, randf_range(-PI, PI))
	marks.add(normal.cross(along) * radius, along * radius, at + normal * MARK_HEIGHT * randf_range(0.7, 1.3),
			Swarm.NEVER, about)


func _keep_smoking(fume: Fume, delta: float) -> void:
	fume.left -= delta
	if fume.follows and not is_instance_valid(fume.node):
		fume.left = 0.0
	if fume.left <= 0.0:
		fume.node = null
		return
	fume.wait -= delta
	if fume.wait > 0.0:
		return
	fume.wait = fume.gap * randf_range(0.7, 1.3)
	var at: Vector3 = fume.node.to_global(fume.at) if fume.follows else fume.at
	smoke.add(Vector3(randf_range(-0.2, 0.2), 0.5, randf_range(-0.2, 0.2)),
			Vector3(fume.size * randf_range(0.7, 1.2), fume.dark, 0.75 * minf(fume.left, 1.0)), at, 2.2)
