class_name Dock
extends Level
## The maintenance dock: a small workshop. The bed of the robot is to the south, the door
## to the cargo deck to the north and the window, with the black hole, to the east.
## tools/assetlib/dock.py places and lights what is seen; the measures here follow it.

const HALF_X: float = 10.0
const HALF_Z: float = 7.5
const CEILING: float = 6.25
## Behind the frames of the windows.
const SKY_X: float = 10.6
## The lines of light of this room are of the green of the sea, and its floor is waxed. See neon.gdshader and
## room.gdshaderinc.
const MINT: Color = Color(0.10, 0.92, 0.78)
const POLISH: float = 0.75
## Its walls are very white: less light for all, and they do not burn.
const EXPOSURE: float = 0.81
## How far one can walk from the middle, away from the walls.
const REACH: Vector2 = Vector2(8.4, 6.0)
## Where the robot slept. The game starts further from the wall, so that the camera fits, but
## not in the middle: the enemies need room to arrive away from the player.
const BED: Vector3 = Vector3(0.0, 0.0, 4.85)
## Where somebody small is not seen from the room.
const BEHIND_BED: Vector3 = Vector3(-1.3, 0.75, 5.5)
## Lower than from the other places, so that it is seen through the window from all the room.
const HOLE: Vector3 = Vector3(0.78, 0.03, -0.58)

## The sentinel of the first fight, once it is beaten, and the last light that it has left.
const FALLEN: Vector3 = Vector3(-1.8, 0.0, -3.2)
const FALLEN_TURN: float = 0.75
## Between it and the camera, where nothing can be in the way.
const IN_SIGHT: Vector3 = Vector3(0.9, 0.0, -1.2)
const IN_SIGHT_RADIUS: float = 2.2
const FALLEN_LIGHT: Vector3 = Vector3(0.0, 1.35, 1.35)
const FALLEN_LIGHT_RADIUS: float = 0.12
## The light goes out: it stays until the first of these seconds. Then it is off, on, off, on
## and off for good.
const LIGHT_CHANGES: Array[float] = [2.6, 2.7, 2.78, 2.9, 3.0]

## The workshop, that wakes up with the robot: it still sleeps in these shots.
const ASLEEP: Array[StringName] = [&"dock_window", &"dock_alarm"]

## Its scene has not come yet, or its light is on, or it is not.
enum Fallen { ABSENT, LIT, DARK }

var _fallen_state: Fallen = Fallen.ABSENT
var _fallen: Node3D = Node3D.new()
var _fallen_light: CalmLight = CalmLight.new(FALLEN_LIGHT_RADIUS)
var works: DockWorks
## Since the light began to go out.
var _going_time: float = INF


func _ready() -> void:
	bounds = AABB(Vector3(-REACH.x, -1.0, -REACH.y), Vector3(REACH.x * 2.0, 12.0, REACH.y * 2.0))
	_add_model("dock", 12.0, Vector3(1.0, 2.2, 0.0), Vector2(9.0, CEILING), {&"polish": POLISH, &"cold": MINT, &"brightness": 1.25})
	look.environment.tonemap_exposure *= EXPOSURE
	works = DockWorks.new(_model)
	add_child(works)
	_add_lights()
	add_child(SpaceSky.create_panes([PackedVector3Array([Vector3(SKY_X, 0.2, -HALF_Z),
			Vector3(0.0, 0.0, HALF_Z * 2.0), Vector3(0.0, 5.0, 0.0)])], SpaceSky.create_material(HOLE)))
	_add_floor_and_limits()
	_add_solids_of_model()
	_add_markers()
	_add_shots()
	apply_quality(SettingsData.Quality.MEDIUM)


func _process(delta: float) -> void:
	if _going_time < LIGHT_CHANGES.back():
		_going_time += RealTime.of(delta)
		var changes: int = LIGHT_CHANGES.filter(func(at: float) -> bool: return at <= _going_time).size()
		_fallen_light.power = 1.0 if changes % 2 == 0 else 0.0


func apply_quality(quality: SettingsData.Quality) -> void:
	super(quality)
	works.apply_quality(quality)


func be_alarmed(is_on: bool) -> void:
	works.is_alarmed = is_on


func feel(what: Feeling, at: Vector3, strength: float) -> void:
	works.feel(what, at, strength)


func _shine() -> void:
	super()
	works.pulse.set_shader_parameter(&"lamps", _lamp_part())


func begin_shot(id: StringName, ending: StringName) -> void:
	super(id, ending)
	works.sleep(id in ASLEEP)
	if id == &"sentinel_down" and _fallen_state == Fallen.ABSENT:
		_fallen_state = Fallen.LIT
	_going_time = INF
	_fallen_light.power = 1.0 if _fallen_state == Fallen.LIT else 0.0
	# In a game that never got to know it, it is not there.
	_fallen.visible = _fallen.visible and _fallen_state != Fallen.ABSENT
	if _fallen.visible:
		clear_floor(FALLEN, FALLEN_SIZE / 2.0)
	if id == &"sentinel_down":
		clear_floor(IN_SIGHT, IN_SIGHT_RADIUS)
		# In case something has gone from one to the other.
		clear_floor(FALLEN, FALLEN_SIZE / 2.0)


func begin_act(act: StringName) -> void:
	if act == &"light_out":
		_fallen_state = Fallen.DARK
		_going_time = 0.0


func forget() -> void:
	_fallen_state = Fallen.ABSENT
	_fallen.hide()


func _add_lights() -> void:
	# Through the window, but higher, so that the shadows are short.
	look.key.look_at_from_position(Vector3(SpaceSky.HOLE.x, 1.1, SpaceSky.HOLE.z), Vector3.ZERO)
	look.key.light_color = Color(1.0, 0.94, 0.84)
	look.key.light_energy = 1.2
	for x: float in [-5.0, 5.0] as Array[float]:
		look.add_lamp(Vector3(x, 5.4, 2.0), Color(1.0, 0.95, 0.88), 2.2, 14.0)


func _add_markers() -> void:
	start = _add_marker(Vector3(0.0, 0.0, 2.5), Vector3(0.0, 0.0, -6.0), "PlayerStart")
	_add_spawns([Vector2(1.2, -3.8), Vector2(6, 0), Vector2(-1.8, -2.6)], [Vector2(2.6, 1.6), Vector2(-1.9, 1.2),
			Vector2(6.6, 3.2), Vector2(4.6, -1.6), Vector2(-3.6, 3.8), Vector2(1.4, -2.0)])


func _add_shots() -> void:
	var bed: Vector3 = BED
	_add_stand([&"dock_window", &"dock_alarm", &"vega_wakes", &"vega_glove"], bed, Vector3.ZERO)
	_add_shot(&"dock_window", Vector3(-0.6, 2.0, 5.8), Vector3(9.0, 2.5, -0.9))
	_add_shot(&"dock_alarm", Vector3(-3.6, 2.6, -2.8), Vector3(0.4, 1.3, 6.0))
	_add_shot(&"vega_wakes", bed + Vector3(0.75, 1.55, -2.2), bed + Vector3(0.0, 1.35, 0.0))
	_add_shot(&"vega_glove", bed + Vector3(1.5, 1.2, -1.5), bed + Vector3(0.2, 1.05, 0.0))
	var door: Vector3 = Vector3(0.2, 0.0, -3.6)
	_add_stand([&"dock_door", &"dock_exit"], door, Vector3(0.2, 0.0, -7.0))
	_add_shot(&"dock_door", Vector3(2.6, 1.9, 1.6), Vector3(-0.4, 1.7, -7.0))
	_add_shot(&"dock_exit", door + Vector3(-1.2, 1.35, -2.0), door + Vector3(0.1, 1.35, 0.0))
	_add_stand([&"dock_meet"], Vector3(-0.5, 0.0, 2.1), BEHIND_BED)
	_add_shot(&"dock_meet", Vector3(1.9, 1.5, 2.4), Vector3(-1.2, 1.15, 3.6))
	_add_stand([&"sentinel_down"], Vector3(0.5, 0.0, -2.4), FALLEN)
	_add_shot(&"sentinel_down", Vector3(2.0, 1.3, 0.6), Vector3(-0.9, 1.0, -3.2))
	var robot: Node3D = _add_broken_sentinel(_fallen, FALLEN, FALLEN_TURN)
	_fallen_light.position = FALLEN_LIGHT
	robot.add_child(_fallen_light)
	_points[&"last_light"] = (_fallen.transform * robot.transform * _fallen_light.transform).origin
	_add_extra(_fallen, [&"sentinel_down", &"dock_door"])
