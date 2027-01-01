class_name CargoDeck
extends Level
## The cargo deck: a long hall with its cargo to the west and, to the east, the windows
## with the black hole. The dock is at the south end and the reactor at the north one.
## tools/assetlib/cargo_deck.py places and lights what is seen; the measures here follow it.

## How far one can walk, away from the walls.
const WEST: float = -8.6
const EAST: float = 12.1
const HALF_LENGTH: float = 25.8
const GLASS: float = 13.9
## The windows go up to the bend of the ribs, and then lean in.
const SILL: float = 0.9
const BEND: float = 8.7
const TOP: Vector2 = Vector2(9.7, 12.9)

## The door to the reactor, in the middle of its lock, and what reads the tags beside it.
const DOOR: Vector3 = Vector3(0.0, 3.7, -29.9)
const READER: Vector3 = Vector3(6.75, 1.4, -27.6)
## The lines of light of the floor are gold up to the first of these distances from that door, and blue from the second.
const AZURE: Color = Color(0.10, 0.45, 1.0)
const WARM_REACH: Vector2 = Vector2(5.0, 24.0)
## The floor is waxed, and shows the black hole: as a ball of this radius, this far away.
const POLISH: float = 0.6
const HOLE_FAR: float = 60.0
const HOLE_RADIUS: float = 10.0
const HOLE_MIRRORED: Color = Color(1.0, 0.62, 0.26)

## The light of the black hole that comes in through each window: where in z, how high it comes in, and its color.
const WINDOWS: Array[float] = [-22.5, -13.5, -4.5, 4.5, 13.5, 22.5]
const WINDOW_LIGHT: Color = Color(0.66, 0.48, 0.28)
## Where warm air comes out, by the windows.
const GRATINGS: PackedVector3Array = [Vector3(12.9, 0.0, -20.0), Vector3(12.9, 0.0, -8.0), Vector3(12.9, 0.0, 3.0), Vector3(12.9, 0.0, 13.0)]

## Where the two sentinels of a scene lie.
const FALLEN: Array[Vector3] = [Vector3(5.2, 0.0, -21.2), Vector3(8.8, 0.0, -23.4)]

## The gravity of the endless mode: see Hangar.
const GRAVITY_ZONES: Array[Dictionary] = [
	{"kind": GravityField.Kind.LIFT, "at": Vector3(3.6, 0.0, 6.0), "radius": 2.2, "height": 6.0},
	{"kind": GravityField.Kind.LIFT, "at": Vector3(-1.0, 0.0, -14.4), "radius": 2.2, "height": 6.4, "on": 6.0, "off": 4.0},
	{"kind": GravityField.Kind.LIFT, "at": Vector3(8.6, 0.0, 18.0), "radius": 2.2, "height": 6.0, "on": 6.0, "off": 4.0, "from": 5.0},
	{"kind": GravityField.Kind.HEAVY, "at": Vector3(6.2, 0.0, -0.4), "radius": 2.6, "height": 7.0},
]

## The line of containers, the machine of the shelves, the belt and the straps.
var works: CargoWorks


func _ready() -> void:
	bounds = AABB(Vector3(WEST, -1.0, -HALF_LENGTH), Vector3(EAST - WEST, 15.0, HALF_LENGTH * 2.0))
	var hole: Vector3 = SpaceSky.HOLE.normalized() * HOLE_FAR
	_add_model("cargo_deck", 30.0, Vector3(3.0, 3.0, 0.0), Vector2(22.0, 14.0), {
		&"polish": POLISH,
		&"ball": Vector4(hole.x, hole.y, hole.z, HOLE_RADIUS),
		&"ball_light": HOLE_MIRRORED,
		&"source": Vector2(DOOR.x, DOOR.z),
		&"warm_reach": WARM_REACH,
		&"cold": AZURE,
		&"brightness": 1.6,
	})
	_add_lights()
	_add_outside()
	_add_life()
	works = CargoWorks.new(_model)
	add_child(works)
	_add_floor_and_limits()
	_add_solids_of_model()
	_add_markers()
	_add_shots()
	apply_quality(SettingsData.Quality.MEDIUM)


func apply_quality(quality: SettingsData.Quality) -> void:
	super(quality)
	works.apply_quality(quality)


func be_alarmed(is_on: bool) -> void:
	works.is_alarmed = is_on


func feel(what: Feeling, at: Vector3, strength: float) -> void:
	works.feel(what, at, strength)


func _add_lights() -> void:
	# From the disc of the black hole, a little higher.
	look.key.look_at_from_position(Vector3(SpaceSky.HOLE.x, 0.75, SpaceSky.HOLE.z), Vector3.ZERO)
	look.key.light_color = Color(1.0, 0.88, 0.7)
	look.key.light_energy = 1.5
	for z: float in [-18.0, 4.0, 22.0] as Array[float]:
		look.add_lamp(Vector3(-4.0, 10.0, z), Color(0.8, 0.92, 1.0), 4.0, 26.0)


func _add_life() -> void:
	look.life.add_screens([
		Transform3D(Basis.IDENTITY, Vector3(9.6, 5.6, -27.7)),
		Transform3D(Basis(Vector3.UP, PI), Vector3(-7.4, 6.0, 27.6)),
		Transform3D(Basis(Vector3.UP, PI), Vector3(7.4, 6.0, 27.6)),
	], Vector2(3.6, 2.0))
	look.life.add_vapor(GRATINGS, 6.0, 2.6, Color(0.36, 0.31, 0.26), Color(0.3, 0.3, 0.3))
	look.life.add_dust(bounds, 130, Color(1.0, 0.86, 0.66))
	# As the key light comes in, down to the floor.
	var way: Vector3 = -look.key.global_basis.z
	var turned: Basis = Basis(Quaternion(Vector3.DOWN, way))
	var beams: Array[Transform3D] = []
	for z: float in WINDOWS:
		var from: Vector3 = Vector3(GLASS - 0.6, BEND, z)
		beams.append(Transform3D(turned.scaled_local(Vector3(1.0, from.y / -way.y, 1.0)), from))
	look.add_shafts(beams, Vector2(1.7, 2.6), WINDOW_LIGHT, true)


func _add_outside() -> void:
	add_child(create_glass(0.0, SpaceSky.create_material()))


## The glass of all the windows, this much closer than where the sky is painted.
static func create_glass(closer: float, material: ShaderMaterial) -> MeshInstance3D:
	var length: Vector3 = Vector3(0.0, 0.0, 58.0)
	var south: float = -29.0
	var x: float = GLASS - closer
	return SpaceSky.create_panes([
		PackedVector3Array([Vector3(x, SILL, south), length, Vector3(0.0, BEND - SILL, 0.0)]),
		PackedVector3Array([Vector3(x, BEND, south), length, Vector3(TOP.x - GLASS, TOP.y - BEND, 0.0)]),
	], material)


func _add_markers() -> void:
	start = _add_marker(Vector3(3.4, 0.0, 19.5), Vector3(3.4, 0.0, -24.0), "PlayerStart")
	_add_spawns([Vector2(2.4, -13), Vector2(9.6, -14), Vector2(-6.4, -6.5), Vector2(10, 2), Vector2(-6.4, 6),
			Vector2(1, -22), Vector2(1.8, 6.5)], [Vector2(0.4, 15), Vector2(8, 20), Vector2(9.6, 14.5), Vector2(1.5, 9),
			Vector2(-6, 13), Vector2(9.8, 7), Vector2(0.4, 4), Vector2(-6, -1), Vector2(6, -1), Vector2(0.6, -5),
			Vector2(9.6, -11), Vector2(-6, -16), Vector2(9, -23), Vector2(3.5, -23.5)])


func _add_shots() -> void:
	# At their window, where they always stopped.
	var window: Vector3 = Vector3(11.3, 0.0, 4.1)
	var out: Vector3 = Vector3(SpaceSky.HOLE.x, 0.0, SpaceSky.HOLE.z).normalized()
	var side: Vector3 = out.cross(Vector3.UP)
	_add_stand([&"deck_windows", &"deck_black_hole", &"deck_vega", &"vega_window", &"vega_waves", &"vega_back"],
			window, window + out)
	_add_shot(&"deck_windows", window - out * 6.4 + side * 0.6 + Vector3.UP * 1.7, window + out * 6.0 + Vector3.UP * 3.4)
	_add_shot(&"deck_black_hole", Vector3(12.4, 2.6, -1.0), Vector3(12.4, 2.6, -1.0) + SpaceSky.HOLE)
	_add_shot(&"deck_vega", window + out * 1.9 + side * 0.9 + Vector3.UP * 1.5, window + Vector3.UP * 1.3)
	_add_shot(&"vega_back", window - out * 2.6 - side * 0.9 + Vector3.UP * 1.9, window + out * 2.0 + Vector3.UP * 1.9)
	_add_shot(&"vega_window", window - out * 3.6 + side * 0.8 + Vector3.UP * 1.5, window + out * 3.0 + Vector3.UP * 2.3)
	_add_shot(&"vega_waves", window - out * 4.4 - side * 0.9 + Vector3.UP * 1.3, window + out * 4.0 + side * 1.0 + Vector3.UP * 2.6)
	_add_extra(Vessels.create_ship(Transform3D(Basis.looking_at(Vector3(-0.35, 0.05, 1.0)), Vector3(52.0, 9.0, -19.0)), 1.2),
			[&"vega_waves"])

	var door: Vector3 = Vector3(1.1, 0.0, -21.5)
	_add_stand([&"reactor_door", &"sentinels_down"], door, door + Vector3.FORWARD)
	_add_shot(&"reactor_door", Vector3(-0.2, 1.8, -16.4), Vector3(0.3, 3.0, -27.5))
	_add_shot(&"sentinels_down", Vector3(4.6, 2.4, -13.4), Vector3(3.2, 1.0, -21.5))
	var fallen: Node3D = Node3D.new()
	for i: int in FALLEN.size():
		_add_broken_sentinel(fallen, FALLEN[i], [0.7, -1.9][i])
	_add_extra(fallen, [&"sentinels_down"])


## What was left where the fallen ones lie goes somewhere else.
func begin_shot(id: StringName, ending: StringName) -> void:
	super(id, ending)
	if id == &"sentinels_down":
		for at: Vector3 in FALLEN:
			clear_floor(at, FALLEN_SIZE / 2.0)


func gravity(step: StringName) -> Array[Dictionary]:
	if step.is_empty():
		return GRAVITY_ZONES
	return []
