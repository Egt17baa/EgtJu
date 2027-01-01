class_name Yard
extends Level
## The gravity yard: a garden court under a dome of glass, only in the endless mode. One stands on its galleries and on its
## islands, that float, but nobody walks up to them: the columns take one there, and so does its tide. See Tide.
## tools/assetlib/yard.py places and lights what is seen; the measures here follow it.

const TITLE: String = "yard"
## From the middle to where one can walk, on each of its eight sides, and to its walls.
const REACH: float = 21.0
const WALL: float = 22.4
const HOLE: Vector3 = Vector3(0.0, 0.27, -0.96)
const HOLE_AXIS: Vector3 = Vector3(0.34, 0.93, 0.12)
const HOLE_SIZE: float = 0.05
const DOME: float = 160.0
const EXPOSURE: float = 0.45
## The galleries, at the east and at the west: x of their edge, half of their length and how high they are.
const EDGE: float = 15.6
const HALF: float = 8.2
const GALLERY: float = 4.2
## The slab that is stood on. What holds it stands further back than its edge.
const SLAB: float = 0.45
const PLANTER: float = 20.85
## The islands: the middle of their top, and half of their side.
const ISLANDS: Array[Vector3] = [Vector3(7.4, 5.2, 9.2), Vector3(-7.4, 5.2, 9.2), Vector3(8.8, 6.2, -11.6), Vector3(-8.8, 6.2, -11.6)]
const ISLAND_HALF: float = 2.8
const HEART: Vector3 = Vector3(0.0, 9.0, 0.0)
const RINGS: Array[StringName] = [&"ring_a", &"ring_b", &"ring_c"]
## Radians for each second, as always and while the tide comes.
const SPIN: Array[float] = [0.35, 0.55, 0.8]
const SPIN_FAST: float = 7.0
## The ceiling that nobody sees: where it starts, over the walls, and its flat part.
const ROOF_LOW: float = 9.8
const ROOF_TOP: float = 15.8
const ROOF_FLAT: float = 8.0
## So that nothing is over it.
const ROOF_THICK: float = 6.0

const GRAVITY_ZONES: Array[Dictionary] = [
	# In front of whoever arrives, between two islands.
	{"kind": GravityField.Kind.LIFT, "at": Vector3(0.0, 0.0, 10.8), "radius": 2.4, "height": 7.4},
	# By the galleries.
	{"kind": GravityField.Kind.LIFT, "at": Vector3(12.2, 0.0, 3.4), "radius": 2.4, "height": 6.6},
	{"kind": GravityField.Kind.LIFT, "at": Vector3(-12.2, 0.0, 3.4), "radius": 2.4, "height": 6.6},
	# Up to the high islands, by turns.
	{"kind": GravityField.Kind.LIFT, "at": Vector3(12.0, 0.0, -5.4), "radius": 2.4, "height": 8.9, "on": 8.0, "off": 4.0},
	{"kind": GravityField.Kind.LIFT, "at": Vector3(-12.0, 0.0, -5.4), "radius": 2.4, "height": 8.9, "on": 8.0, "off": 4.0, "from": 6.0},
	{"kind": GravityField.Kind.HEAVY, "at": Vector3.ZERO, "radius": 4.4, "height": 5.0},
	{"kind": GravityField.Kind.ZERO, "at": Vector3(0.0, 0.0, -14.4), "radius": 4.4, "height": 5.0},
]
const TIDE: Dictionary = {"at": Vector3.ZERO, "radius": 4.6, "height": 5.7}
const GENERATOR_SPOTS: Array[Vector3] = [Vector3(12.0, 0.0, 13.6), Vector3(-12.0, 0.0, 13.6)]

var life: YardLife = YardLife.new()
var _rings: Array[Node3D] = []
var _core: Node3D
var _turned: Array[float] = [0.4, 1.1, 2.0]
var _warning: float = 0.0
var _strength: float = 0.0
var _speed: float = 1.0


func _ready() -> void:
	bounds = AABB(Vector3(-REACH, -1.0, -REACH), Vector3(REACH * 2.0, 15.0, REACH * 2.0))
	_add_model(TITLE, 25.0, Vector3(0.0, 3.0, 4.0), Vector2(23.0, 15.0))
	look.environment.tonemap_exposure *= EXPOSURE
	_add_lights()
	_add_outside()
	_add_life()
	_add_floor_and_limits()
	_add_walls(_limits, outline())
	_add_solids_of_model()
	_add_roof()
	for title: StringName in RINGS:
		_rings.append(_model.get_node(NodePath(title)) as Node3D)
	_core = _model.get_node(^"core") as Node3D
	_turn_the_heart(0.0)
	_add_markers()
	apply_quality(SettingsData.Quality.MEDIUM)


## Of where one can walk, in x and z.
static func outline() -> PackedVector2Array:
	var points: PackedVector2Array = []
	for i: int in 8:
		points.append(Vector2.from_angle(TAU * (i + 0.5) / 8.0) * REACH / cos(PI / 8.0))
	return points


func _add_lights() -> void:
	look.key.look_at_from_position(Vector3(0.38, 0.95, -0.55), Vector3.ZERO)
	look.key.light_color = Color(1.0, 0.95, 0.86)
	look.key.light_energy = 1.7
	for at: Vector3 in [Vector3(0.0, 13.0, -9.0), Vector3(0.0, 13.0, 9.0)] as Array[Vector3]:
		look.add_lamp(at, Color(0.86, 0.95, 1.0), 2.6, 34.0)


func _add_outside() -> void:
	var sky: ShaderMaterial = SpaceSky.create_material(HOLE)
	sky.set_shader_parameter(&"axis", HOLE_AXIS.normalized())
	sky.set_shader_parameter(&"hole_size", HOLE_SIZE)
	# From here the clouds of the nebula are near.
	sky.set_shader_parameter(&"night", Vector3(0.012, 0.05, 0.12))
	sky.set_shader_parameter(&"cloud", Vector3(0.05, 0.30, 0.42))
	sky.set_shader_parameter(&"wisp", Vector3(0.62, 0.16, 0.52))
	add_child(SpaceSky.create_dome(DOME, sky))


func _add_life() -> void:
	add_child(life)
	look.life.add_dust(bounds, 110, Color(0.85, 0.95, 0.9))


## The dome is glass: nothing goes through it.
func _add_roof() -> void:
	var slope: Vector2 = Vector2(ROOF_FLAT - WALL, ROOF_TOP - ROOF_LOW)
	for i: int in 8:
		var turned: Basis = Basis(Vector3.UP, TAU * i / 8.0)
		var tilted: Basis = turned * Basis(Vector3.RIGHT, atan2(slope.y, -slope.x))
		var middle: Vector3 = turned * Vector3(0.0, (ROOF_LOW + ROOF_TOP) / 2.0, (ROOF_FLAT + WALL) / 2.0)
		_add_limit(Transform3D(tilted, middle + tilted.y * ROOF_THICK / 2.0), Vector3(20.0, ROOF_THICK, slope.length() + 2.0))
	_add_limit(Transform3D(Basis.IDENTITY, Vector3(0.0, ROOF_TOP + ROOF_THICK / 2.0, 0.0)), Vector3(ROOF_FLAT * 2.4, ROOF_THICK, ROOF_FLAT * 2.4))


func _add_markers() -> void:
	start = _add_marker(Vector3(0.0, 0.0, 16.6), Vector3(0.0, 0.0, -20.0), "PlayerStart")
	# The furthest ones are where the door is: away from its columns.
	_add_spawns([Vector2(-7, -17.6), Vector2(7, -17.6), Vector2(12.8, 8.8), Vector2(-12.8, 8.8), Vector2(13, -1), Vector2(-13, -1),
			Vector2(5.5, 17.5), Vector2(-5.5, 17.5)],
			[Vector2(-2.6, 13.8), Vector2(3.4, 14.2), Vector2(-5, 6), Vector2(5.2, 5.6), Vector2(-9.4, 12.6), Vector2(9.6, 12.8), Vector2(7.6, 1),
			Vector2(-7.4, 0.4), Vector2(3, -7), Vector2(-3.4, -7.4), Vector2(8, -8), Vector2(-8.4, -7.6), Vector2(4.8, -17.6), Vector2(-5, -18),
			Vector2(9.6, -15.6), Vector2(-9.8, -15.4), Vector2(0, 7), Vector2(12.6, 7.4), Vector2(-12.8, 7.2), Vector2(1.6, 18.6)])


# --- Its heights ---

func _wall_top(at: Transform3D, size: Vector3) -> float:
	var top: float = at.origin.y + size.y / 2.0
	return GALLERY if absf(top - (GALLERY - SLAB)) < 0.1 else super(at, size)


## Over a gallery, whatever its height.
static func is_over_gallery(at: Vector3) -> bool:
	return absf(at.x) > EDGE and absf(at.z) < HALF


func floor_height(at: Vector3) -> float:
	if is_over_gallery(at):
		return GALLERY
	for island: Vector3 in ISLANDS:
		if at.y > island.y - 0.5 and maxf(absf(at.x - island.x), absf(at.z - island.z)) < ISLAND_HALF:
			return island.y
	return 0.0


func high_places() -> Array[Vector3]:
	return [Vector3(17.6, GALLERY, 0.0), Vector3(-17.6, GALLERY, 0.0)]


func generator_spots() -> Array[Vector3]:
	return GENERATOR_SPOTS


## What stays on a gallery can be taken too.
func is_inside(spot: Vector3) -> bool:
	if is_over_gallery(spot):
		return spot.y > GALLERY - 0.1 and spot.y < HIGHEST_TAKEN and _limit_distance(Vector2(spot.x, spot.z)) > 0.0 \
				and (absf(spot.x) < PLANTER or spot.y > GALLERY + 0.6)
	return super(spot)


func _limit_distance(ground: Vector2) -> float:
	var least: float = INF
	for i: int in 8:
		least = minf(least, REACH - ground.dot(Vector2.from_angle(TAU * i / 8.0)))
	return least


# --- What moves ---

func gravity(step: StringName) -> Array[Dictionary]:
	if step.is_empty():
		return GRAVITY_ZONES
	return []


func tide() -> Dictionary:
	return TIDE


func swell(warning: float, strength: float) -> void:
	_warning = warning
	_strength = strength
	life.swell(warning, strength)


func be_alarmed(is_on: bool) -> void:
	life.is_alarmed = is_on


func apply_quality(quality: SettingsData.Quality) -> void:
	super(quality)
	life.set_quality(quality)


func _process(delta: float) -> void:
	_speed = move_toward(_speed, lerpf(1.0, SPIN_FAST, maxf(_warning, _strength)), delta * 3.0)
	_turn_the_heart(delta)


## Each ring turns on two points of the one around it.
func _turn_the_heart(delta: float) -> void:
	var held: Basis = Basis.IDENTITY
	for i: int in _rings.size():
		_turned[i] = fposmod(_turned[i] + SPIN[i] * _speed * delta, TAU)
		held = held * Basis(Vector3.RIGHT if i % 2 == 0 else Vector3.BACK, _turned[i]) * Basis(Vector3.UP, 0.0 if i % 2 == 0 else PI / 2.0)
		_put(_rings[i], held)
	_put(_core, Basis(Vector3.UP, _turned[2]).scaled(Vector3.ONE * (1.0 + 0.25 * _strength)))


## The model has them where they are, around the middle of the Heart.
func _put(what: Node3D, turned: Basis) -> void:
	what.transform = Transform3D(turned, HEART - turned * HEART)
