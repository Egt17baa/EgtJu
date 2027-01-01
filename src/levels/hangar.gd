class_name Hangar
extends Level
## The hangar: the great hall where the ships came in, the largest place of the station. It goes from
## north to south; to the north it is open to space, with only a field that keeps the air.
## tools/assetlib/hangar.py places and lights what is seen; the measures here follow it.

const FIELD_SHADER: Shader = preload("res://src/levels/field.gdshader")

## How far one can walk, away from the walls.
const HALF_WIDTH: float = 24.8
const NORTH: float = -30.6
const SOUTH: float = 28.9
## Where the black hole is seen from here, the axis of its disc and how large it is.
const HOLE: Vector3 = Vector3(-0.03, 0.088, -0.995)
const HOLE_AXIS: Vector3 = Vector3(0.26, 0.96, 0.0)
const HOLE_SIZE: float = 0.04
## Its walls are the whitest ones: with the light of the other places they would dazzle.
const EXPOSURE: float = 0.73
## The ship that stands on its legs: one goes under it.
const HAULER: Vector2 = Vector2(14.0, -7.5)
## The inner edge of the frame of the opening, from the floor to the middle of the top.
const FRAME: Array[Vector2] = [Vector2(25.6, 0.0), Vector2(25.6, 10.56), Vector2(18.55, 17.5)]
## With the high quality its floor is waxed, and shows the hole: as a ball of this radius, this far away. See cargo_deck.gd.
const POLISH: float = 0.7
const HOLE_FAR: float = 90.0
const HOLE_RADIUS: float = 9.0
const HOLE_MIRRORED: Color = Color(1.0, 0.66, 0.34)
## The displays, on the walls of the sides, between the numbers of the gates.
const SCREENS: Array[Vector3] = [Vector3(-28.7, 9.22, -27.5), Vector3(-28.7, 9.22, 5.5), Vector3(28.7, 9.22, -16.5), Vector3(28.7, 9.22, 16.5)]
const SCREEN_SIZE: Vector2 = Vector2(6.4, 3.3)
## The lamps of the ceiling whose light is seen.
const LAMPS: Array[Vector2] = [Vector2(-9.0, -20.0), Vector2(9.0, -20.0), Vector2(-9.0, 0.0), Vector2(9.0, 0.0), Vector2(-9.0, 20.0), Vector2(9.0, 20.0)]
const LAMP_HEIGHT: float = 17.0
const LAMP_LIGHT: Color = Color(0.13, 0.19, 0.24)
const GRATINGS: PackedVector3Array = [Vector3(-26.0, 0.0, -28.0), Vector3(26.0, 0.0, -28.0), Vector3(-26.0, 0.0, -10.0), Vector3(26.0, 0.0, -10.0),
	Vector3(-26.0, 0.0, 14.0), Vector3(26.0, 0.0, 14.0)]
const FIELD_Z: float = -35.6
## How far into the opening the field can be seen.
const FIELD_WIDTH: float = 2.6
## The pane where the outside is painted: what is farther, like the gates, is over it.
const SKY_Z: float = -37.6

# What the story adds, moves and hides. tools/assetlib/hangar.py has the same measures.
## The nodes of the model that are only seen in the story, and those that are only seen out of it.
const OF_STORY: Array[StringName] = [&"board", &"line", &"lever", &"cockpit"]
const OF_ENDLESS: Array[StringName] = [&"ship_1"]
## The third ship, which is for the one who is missing, and the engine that it lacks: its middle, in the space of the ship.
const SHIP: Vector3 = Vector3(-14.8, 0.0, 12.5)
const SHIP_TURN: float = -36.0
const ENGINE_PLACE: Vector3 = Vector3(2.46, 2.02, 3.9)
const ENGINE_RADIUS: float = 0.8
## How high its axis is, on its stand.
const ENGINE_AXIS: float = 1.55
## What can be moved: see tools/blender/things/loads.py.
const LOAD_MODELS: Dictionary[StringName, Mesh] = {
	&"container": preload("res://assets/vortice/props/container.res"),
	&"engine": preload("res://assets/vortice/props/engine.res"),
}
const SPEAKER: Mesh = preload("res://assets/vortice/props/speaker.res")
## Where it hangs, and its place in the ship, in the space of the ship.
const SPEAKER_WALL: Vector3 = Vector3(-27.0, 2.75, 11.0)
const SPEAKER_WALL_TURN: float = -102.0
const SPEAKER_SEAT: Vector3 = Vector3(0.0, 1.87, -1.26)
const STAND: Mesh = preload("res://assets/vortice/props/stand.res")
## Of its middle, over its own floor.
const ENGINE_HEIGHT: float = 1.2
## Where its canopy turns, and how much.
const HINGE: Vector3 = Vector3(0.0, 2.62, 0.2)
const CANOPY_OPEN: float = 56.0
const CANOPY_SECONDS: float = 1.8
## What is towed: where it is and its turn in the endless mode, in the story, and after each act that leaves it somewhere.
const LOADS: Dictionary[StringName, Array] = {
	&"container": [Vector3(18.4, 0.0, 12.4), 90.0, Vector3(2.06, 2.05, 3.96)],
	&"engine": [Vector3(-22.8, 0.0, 9.6), 4.0, Vector3(2.2, 2.4, 5.8)],
}
const CONTAINER_START: Vector3 = Vector3(13.2, 0.0, 3.2)
const CONTAINER_TO: Vector3 = Vector3(13.2, 0.0, 9.8)
const ENGINE_START: Vector3 = Vector3(18.5, 0.0, 3.0)
const ENGINE_HALF: Vector3 = Vector3(1.0, 0.0, 3.4)
const ENGINE_HALF_TURN: float = 60.0
## There it hangs in a column, over the heads of the sentinels.
const ENGINE_HALF_HEIGHT: float = 3.3
const ENGINE_TO: Vector3 = Vector3(-9.4, 0.0, 11.6)
## How the engine leaves the ship: seconds until it is on the floor and until it stops, and where.
const TORN_FALL: float = 0.9
const TORN_SECONDS: float = 5.0
const TORN_DOWN: Vector3 = Vector3(-9.6, 0.8, 14.6)
const TORN_TO: Vector3 = Vector3(10.2, 0.8, 10.8)
const TORN_TURN: float = 8.0
## Solid only in the endless mode: the ship that left, in its own space, and its steps.
const FIRST_SHIP: Vector3 = Vector3(-14.6, 0.0, -13.0)
const FIRST_SHIP_TURN: float = 229.0
const STEPS: Vector3 = Vector3(-7.9, 0.0, -11.3)
const STEPS_TURN: float = 49.0
const COURIER_BOXES: Array[AABB] = [AABB(Vector3(-1.7, 0.0, -2.4), Vector3(3.4, 3.1, 8.3)), AABB(Vector3(-1.15, 0.0, -6.4), Vector3(2.3, 2.7, 4.0)),
	AABB(Vector3(-0.4, 0.0, -8.15), Vector3(0.8, 1.9, 1.75)), AABB(Vector3(1.7, 0.0, 0.0), Vector3(3.9, 2.85, 6.8)),
	AABB(Vector3(-5.6, 0.0, 0.0), Vector3(3.9, 2.85, 6.8))]
const STEPS_BOX: AABB = AABB(Vector3(-0.65, 0.0, -1.95), Vector3(1.3, 2.9, 3.75))
const LEVER: Vector3 = Vector3(0.0, 0.0, -29.8)
const LINE_Z: float = -14.0
## Among the stars of the opening, the one that does not move: its direction from the hall, and how far it is.
const STAR: Vector3 = Vector3(0.33, 0.21, -0.92)
const STAR_FAR: float = 460.0
const STAR_SIZE: float = 14.0
const STAR_COLOR: Color = Color(0.72, 0.95, 1.0)
## The way of the engine through the air, up to where it hangs, and from there to its ship.
const HOVER_WAY: Array[Vector3] = [Vector3(7.1, 0.0, 3.0), Vector3(3.0, 0.0, 14.0)]
const RIDE_WAY: Array[Vector3] = [Vector3(-4.0, 0.0, -1.0), Vector3(-17.0, 0.0, -4.0)]
## The cargo that hangs, by where it is on the floor, and how it is turned: x, z and degrees. It is where the enemies walk,
## in each mode, and not over the way of the engine.
const HANGING: Array[Vector3] = [Vector3(-6.0, -7.8, 4.0), Vector3(-3.5, 14.0, -14.0), Vector3(3.0, 20.6, 80.0)]
const HANGING_ENDLESS: Array[Vector3] = [Vector3(12.5, 8.5, -12.0), Vector3(5.0, 13.8, 70.0)]
## The columns of the story, in the steps of its chapter: always these, and more of them as it goes on.
const STORY_STEPS: Array[StringName] = [&"hangar_arrival", &"hangar_search", &"tow_container", &"tow_engine_1", &"hangar_1", &"tow_engine_2",
	&"hangar_2", &"upgrade_hangar", &"hangar_ready", &"seat", &"seat_after"]
const STORY_LIFTS: Array[Dictionary] = [
	{"kind": GravityField.Kind.LIFT, "at": Vector3(7.1, 0.0, 3.0), "radius": 2.2, "height": 6.4},
	{"kind": GravityField.Kind.LIFT, "at": Vector3(3.0, 0.0, 14.0), "radius": 2.4, "height": 6.8},
	{"kind": GravityField.Kind.LIFT, "at": Vector3(1.0, 0.0, 3.4), "radius": 2.6, "height": 7.0},
]
const FIGHT_ZONES: Array[Dictionary] = [
	{"kind": GravityField.Kind.LIFT, "at": Vector3(-14.0, 0.0, -4.0), "radius": 3.0, "height": 7.0, "on": 6.0, "off": 4.0, "from": 7.0},
	{"kind": GravityField.Kind.HEAVY, "at": Vector3(3.0, 0.0, -7.0), "radius": 3.6, "height": 8.0},
]
## Loose things that wait on the way of the engine, for whoever tows it to sweep them.
const TOW_LITTER: Array[Vector3] = [Vector3(9.6, 0.0, 3.4), Vector3(7.4, 0.0, 1.8), Vector3(5.2, 0.0, 3.6), Vector3(-2.6, 0.0, 5.2),
	Vector3(-4.6, 0.0, 8.0), Vector3(-6.6, 0.0, 8.4)]

## The gravity of the endless mode. The first one is in front of whoever arrives; those that beat take turns.
const GRAVITY_ZONES: Array[Dictionary] = [
	{"kind": GravityField.Kind.LIFT, "at": Vector3(-1.5, 0.0, 9.0), "radius": 2.4, "height": 6.4},
	{"kind": GravityField.Kind.LIFT, "at": Vector3(-14.5, 0.0, 1.0), "radius": 2.6, "height": 7.0, "on": 6.0, "off": 4.0},
	{"kind": GravityField.Kind.LIFT, "at": Vector3(14.5, 0.0, 16.5), "radius": 2.4, "height": 6.4, "on": 6.0, "off": 4.0, "from": 5.0},
	{"kind": GravityField.Kind.LIFT, "at": Vector3(2.0, 0.0, 0.5), "radius": 2.4, "height": 6.4, "on": 7.0, "off": 3.0, "from": 2.0},
	{"kind": GravityField.Kind.HEAVY, "at": Vector3(2.0, 0.0, -9.0), "radius": 4.0, "height": 8.0},
	{"kind": GravityField.Kind.ZERO, "at": Vector3(1.0, 0.0, -21.0), "radius": 5.0, "height": 5.0},
]

var crew: HangarCrew = HangarCrew.new()
## Its crane, the arms that mend the ships, its door and who goes by.
var works: HangarWorks
var _is_story: bool = false
var _acts: PlaceActs = PlaceActs.new()
var _things: Dictionary[StringName, Node3D] = {}
## Of what comes and goes: solid only while it is there.
var _loads: Dictionary[StringName, Node3D] = {}
var _load_solids: Dictionary[StringName, StaticBody3D] = {}
var _first_ship_solid: StaticBody3D
var _steps_solid: StaticBody3D
var _lever_solid: StaticBody3D
var _torn_solid: StaticBody3D
## How many of the solid boxes are always there: they are the first ones.
var _fixed_boxes: int = 0
var _are_solids_new: bool = true


func _ready() -> void:
	bounds = AABB(Vector3(-HALF_WIDTH, -1.0, NORTH), Vector3(HALF_WIDTH * 2.0, 15.0, SOUTH - NORTH))
	var hole: Vector3 = HOLE.normalized() * HOLE_FAR
	_add_model("hangar", 36.0, Vector3(0.0, 3.0, 6.0), Vector2(32.0, 21.0), {
		&"ball": Vector4(hole.x, hole.y, hole.z, HOLE_RADIUS),
		&"ball_light": HOLE_MIRRORED,
	})
	look.environment.tonemap_exposure *= EXPOSURE
	# It is all dark metal: with any less, a median of 55 of 255.
	blackout_light = 0.75
	_add_lights()
	_add_outside()
	_add_life()
	add_child(crew)
	works = HangarWorks.new(_model)
	add_child(works)
	_add_floor_and_limits()
	_add_solids_of_model()
	# The one of the model is higher than the invisible walls: scrap would stay on them.
	_add_limit(Transform3D(Basis.IDENTITY, Vector3(0.0, LIMIT_HEIGHT + 0.5, bounds.get_center().z)),
			Vector3(bounds.size.x + 4.0, 1.0, bounds.size.z + 4.0))
	_add_markers()
	_add_story()
	_add_shots()
	set_story(false)
	apply_quality(SettingsData.Quality.MEDIUM)


func _add_lights() -> void:
	# From the opening, where the disc of the black hole is, but higher.
	look.key.look_at_from_position(Vector3(0.42, 0.95, -0.8), Vector3.ZERO)
	look.key.light_color = Color(1.0, 0.93, 0.82)
	look.key.light_energy = 1.5
	for z: float in [-19.0, 0.0, 19.0] as Array[float]:
		look.add_lamp(Vector3(0.0, 13.0, z), Color(0.82, 0.93, 1.0), 2.6, 34.0)


func apply_quality(quality: SettingsData.Quality) -> void:
	super(quality)
	look.set_value(&"polish", POLISH if quality == SettingsData.Quality.HIGH else 0.0)
	crew.visible = quality != SettingsData.Quality.LOW
	crew.set_process(crew.visible)
	works.apply_quality(quality)


func be_alarmed(is_on: bool) -> void:
	crew.is_alarmed = is_on
	works.is_alarmed = is_on


func feel(what: Feeling, at: Vector3, strength: float) -> void:
	works.feel(what, at, strength)


func _add_life() -> void:
	var screens: Array[Transform3D] = []
	for at: Vector3 in SCREENS:
		screens.append(Transform3D(Basis.looking_at(Vector3(at.x, 0.0, 0.0)), at))
	look.life.add_screens(screens, SCREEN_SIZE)
	look.life.add_vapor(GRATINGS, 7.0, 3.4, Color(0.3, 0.36, 0.42), Color(0.3, 0.36, 0.42))
	look.life.add_dust(bounds, 150, Color(0.8, 0.92, 1.0))
	var beams: Array[Transform3D] = []
	for at: Vector2 in LAMPS:
		beams.append(Transform3D(Basis.from_scale(Vector3(1.0, LAMP_HEIGHT, 1.0)), Vector3(at.x, LAMP_HEIGHT, at.y)))
	look.add_shafts(beams, Vector2(1.6, 5.0), LAMP_LIGHT, true)


func _add_outside() -> void:
	var sky: ShaderMaterial = SpaceSky.create_material(HOLE)
	sky.set_shader_parameter(&"axis", HOLE_AXIS.normalized())
	sky.set_shader_parameter(&"hole_size", HOLE_SIZE)
	add_child(SpaceSky.create_panes([PackedVector3Array([Vector3(-37.0, -14.0, SKY_Z), Vector3(74.0, 0.0, 0.0),
			Vector3(0.0, 40.0, 0.0)])], sky))
	add_child(_create_field())


## What keeps the air: it is only seen next to its frame. UV: how far from it, and along it.
func _create_field() -> MeshInstance3D:
	var corners: Array[Vector2] = FRAME.duplicate()
	for i: int in range(FRAME.size() - 1, -1, -1):
		corners.append(FRAME[i] * Vector2(-1.0, 1.0))
	var points: PackedVector3Array = []
	var places: PackedVector2Array = []
	var along: float = 0.0
	for i: int in corners.size():
		var next: Vector2 = corners[(i + 1) % corners.size()]
		var far: float = along + corners[i].distance_to(next)
		var a: Vector2 = corners[i]
		var inner_a: Vector2 = _inside(corners, i)
		var inner_b: Vector2 = _inside(corners, (i + 1) % corners.size())
		for entry: Array in [[a, 0.0, along], [next, 0.0, far], [inner_b, 1.0, far], [a, 0.0, along], [inner_b, 1.0, far], [inner_a, 1.0, along]]:
			var at: Vector2 = entry[0]
			points.append(Vector3(at.x, at.y, FIELD_Z))
			places.append(Vector2(entry[1] as float, entry[2] as float))
		along = far
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = places
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = FIELD_SHADER
	material.set_shader_parameter(&"gas", SpaceSky.GAS)
	mesh.surface_set_material(0, material)
	var field: MeshInstance3D = MeshInstance3D.new()
	field.name = "Field"
	field.mesh = mesh
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.layers = Look.LAYER_ROOM
	return field


## A corner of the frame, as far into it as the field is seen.
static func _inside(corners: Array[Vector2], index: int) -> Vector2:
	var before: Vector2 = (corners[index] - corners[index - 1]).normalized().orthogonal()
	var after: Vector2 = (corners[(index + 1) % corners.size()] - corners[index]).normalized().orthogonal()
	var middle: Vector2 = before + after
	var side: float = signf(middle.dot(Vector2(0.0, 8.0) - corners[index]))
	return corners[index] + middle * (side * 2.0 * FIELD_WIDTH / middle.length_squared())


func _add_markers() -> void:
	start = _add_marker(Vector3(0.0, 0.0, 22.5), Vector3(0.0, 0.0, -30.0), "PlayerStart")
	_add_spawns([Vector2(0, -26), Vector2(-15, -26), Vector2(9.5, -27.5), Vector2(20.2, -27.6), HAULER, Vector2(-3, -15), Vector2(18.5, 3),
			Vector2(-14, 0.5), Vector2(2.5, -3), Vector2(-19.5, 22), Vector2(19.5, 18), Vector2(13, 20.5)],
			[Vector2(-2.5, 17), Vector2(3, 15), Vector2(-3, 9), Vector2(4, 10.5), Vector2(0.5, 5), Vector2(-3, -4),
			Vector2(3.5, -9), Vector2(0, -12), Vector2(3, -23), Vector2(-9, -25), Vector2(10, -20), Vector2(17, -19), Vector2(12, -7), Vector2(20.5, 4),
			Vector2(12, 7), Vector2(16, 16), Vector2(6, 26), Vector2(-6, 25), Vector2(-15, 24), Vector2(-19.5, 2.5), Vector2(-10, 2), Vector2(-19, -22)])


# --- The story ---

func set_story(is_on: bool) -> void:
	_is_story = is_on
	_light_floor("hangar", is_on)
	_place_loads()
	_show_acts()


func gravity(step: StringName) -> Array[Dictionary]:
	if step.is_empty():
		return GRAVITY_ZONES
	if step not in STORY_STEPS:
		return []
	var zones: Array[Dictionary] = STORY_LIFTS.duplicate()
	if STORY_STEPS.find(step) >= STORY_STEPS.find(&"hangar_2"):
		zones.append_array(FIGHT_ZONES)
	return zones


func hanging(step: StringName) -> Array[Transform3D]:
	var places: Array[Transform3D] = []
	var all: Array[Vector3] = HANGING_ENDLESS if step.is_empty() else HANGING
	if step.is_empty() or step in STORY_STEPS:
		for one: Vector3 in all:
			places.append(_upright(Vector3(one.x, 0.0, one.y), one.z))
	return places


## As the container that is towed.
func hanging_view() -> Node3D:
	var whole: Node3D = Node3D.new()
	var seen: MeshInstance3D = MeshInstance3D.new()
	seen.mesh = LOAD_MODELS[&"container"]
	# The ring of its beam says where it would fall.
	seen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	whole.add_child(seen)
	return whole


## Hanging in its column, and in its ship, where the act shows it.
func load_rest(what: StringName, to: StringName) -> Transform3D:
	match [what, to]:
		[&"engine", &"engine_half"]:
			return _upright(ENGINE_HALF + Vector3.UP * ENGINE_HALF_HEIGHT, ENGINE_HALF_TURN)
		[&"engine", &"engine_to"]:
			return _upright(_ship() * (ENGINE_PLACE - Vector3.UP * ENGINE_HEIGHT), SHIP_TURN)
	return Transform3D.IDENTITY


func begin_act(act: StringName) -> void:
	if not _acts.begin(act):
		return
	_place_loads()
	_show_acts()


func restore_acts(ids: Array[StringName]) -> void:
	_acts.restore(ids)
	_place_loads()
	_show_acts()


func forget() -> void:
	restore_acts([])


func tow_load(id: StringName) -> Node3D:
	return _loads.get(id)


func tow_turn(what: StringName, to: StringName) -> float:
	match [what, to]:
		[&"container", &"container_to"]:
			return 0.0
		[&"engine", &"engine_half"]:
			return deg_to_rad(ENGINE_HALF_TURN)
		[&"engine", &"engine_to"]:
			return deg_to_rad(SHIP_TURN)
	return NAN


func _process(delta: float) -> void:
	if _acts.advance(delta):
		_show_acts()
	for id: StringName in _loads:
		(_loads[id].get_node(^"ContactShadow") as Node3D).visible = _loads[id].position.y < 0.3
		# While it is towed, nobody bumps into it: it goes where it is taken.
		var body: StaticBody3D = _load_solids[id]
		if body.collision_layer != 0 and not body.transform.is_equal_approx(_loads[id].transform):
			_make_solid(body, false)
			_count_solids()


## The solid things that come and go, as those that are always there: what is free depends on them.
func _count_solids() -> void:
	_boxes.resize(_fixed_boxes)
	_box_sizes.resize(_fixed_boxes)
	var bodies: Array[StaticBody3D] = [_first_ship_solid, _steps_solid, _lever_solid, _torn_solid]
	bodies.append_array(_load_solids.values())
	for body: StaticBody3D in bodies:
		if body.collision_layer == 0:
			continue
		for node: Node in body.get_children():
			var collider: CollisionShape3D = node as CollisionShape3D
			if collider != null:
				_boxes.append(body.transform * collider.transform)
				_box_sizes.append((collider.shape as BoxShape3D).size)
	_reached.clear()
	_are_solids_new = false


## A solid thing that comes and goes. As over the others, there is an invisible wall over it, so that nothing stays on top.
func _add_loose(title: String, boxes: Array[AABB]) -> StaticBody3D:
	var body: StaticBody3D = _add_body(0, title)
	var over: StaticBody3D = StaticBody3D.new()
	over.name = "Over"
	over.collision_layer = 0
	over.collision_mask = 0
	body.add_child(over)
	for box: AABB in boxes:
		var at: Transform3D = Transform3D(Basis.IDENTITY, box.get_center())
		_add_box(body, at, box.size)
		if _is_tall(at, box.size):
			_add_box(over, Transform3D(Basis.IDENTITY, Vector3(at.origin.x, (box.position.y + LIMIT_HEIGHT) / 2.0, at.origin.z)),
					Vector3(box.size.x + SHOULDER_ROOM * 2.0, LIMIT_HEIGHT - box.position.y, box.size.z + SHOULDER_ROOM * 2.0))
	return body


func _make_solid(body: StaticBody3D, is_solid: bool) -> void:
	if (body.collision_layer != 0) == is_solid:
		return
	_are_solids_new = true
	body.collision_layer = LAYER_WORLD if is_solid else 0
	(body.get_node(^"Over") as StaticBody3D).collision_layer = LAYER_BARRIER if is_solid else 0


## What is towed, where the acts have left it.
func _place_loads() -> void:
	var container: Transform3D = _resting(&"container")
	var engine: Transform3D = _resting(&"engine")
	if _is_story:
		container = _upright(CONTAINER_TO if _acts.has(&"container_placed") else CONTAINER_START, 0.0)
		engine = load_rest(&"engine", &"engine_half") if _acts.has(&"engine_half") else _upright(ENGINE_START, 0.0)
	_leave(&"container", container, true)
	_leave(&"engine", engine, not (_acts.has(&"engine_on") or _acts.has(&"engine_torn")))


func _leave(id: StringName, at: Transform3D, is_there: bool) -> void:
	# While it happens, the act leaves it where it was taken.
	_loads[id].transform = at
	_loads[id].visible = is_there
	_are_solids_new = _are_solids_new or _load_solids[id].transform != at
	_load_solids[id].transform = at
	_make_solid(_load_solids[id], is_there)
	# In the story one goes up to it.
	(_load_solids[id].get_node(^"Over") as StaticBody3D).collision_layer = LAYER_BARRIER if is_there and not _is_story else 0


static func _resting(id: StringName) -> Transform3D:
	return _upright(LOADS[id][0], LOADS[id][1])


static func _upright(at: Vector3, degrees: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), at)


## Everything else as the acts have left it so far.
func _show_acts() -> void:
	for id: StringName in OF_STORY:
		_things[id].visible = _is_story
	for id: StringName in OF_ENDLESS:
		_things[id].visible = not _is_story
	_make_solid(_first_ship_solid, not _is_story)
	_make_solid(_steps_solid, not _is_story)
	_make_solid(_lever_solid, _is_story)
	for id: StringName in _loads:
		for part: Node in _loads[id].get_children():
			if part.name == &"ContactShadow":
				(part as MeshInstance3D).visible = _loads[id].position.y < 0.5
	var is_torn: bool = _acts.has(&"engine_torn")
	_things[&"engine_on"].visible = _acts.has(&"engine_on") or is_torn
	_things[&"engine_fire"].visible = _acts.has(&"engine_on") and not is_torn
	_things[&"engine_on"].transform = _torn(_acts.part(&"engine_torn", TORN_SECONDS) * TORN_SECONDS) if is_torn \
			else _ship() * Transform3D(Basis.IDENTITY, ENGINE_PLACE)
	_make_solid(_torn_solid, _acts.part(&"engine_torn", TORN_SECONDS) >= 1.0)
	if _are_solids_new:
		_count_solids()
	_things[&"speaker"].visible = not _acts.has(&"speaker_on_seat")
	_things[&"speaker_seat"].visible = _acts.has(&"speaker_on_seat")
	var open: float = 1.0 - _acts.eased(&"ship_ready", CANOPY_SECONDS) if _is_story else 0.0
	var hinge: Transform3D = _ship() * Transform3D(Basis.IDENTITY, HINGE)
	_things[&"canopy"].transform = hinge * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(CANOPY_OPEN * open)), Vector3.ZERO) * hinge.affine_inverse()


## Where the engine is some seconds after it was torn off: it falls to the floor and rolls across the street.
func _torn(seconds: float) -> Transform3D:
	var first: Transform3D = _ship() * Transform3D(Basis.IDENTITY, ENGINE_PLACE)
	var fall: float = minf(seconds / TORN_FALL, 1.0)
	var at: Vector3 = first.origin.lerp(TORN_DOWN, fall)
	at.y = lerpf(first.origin.y, TORN_DOWN.y, fall * fall) + sin(fall * PI) * 0.35
	var gone: float = clampf((seconds - TORN_FALL) / (TORN_SECONDS - TORN_FALL), 0.0, 1.0)
	# Fast at first, and it stops little by little.
	var rolled: float = 1.0 - (1.0 - gone) * (1.0 - gone)
	at = at.lerp(TORN_TO, rolled)
	at.y += absf(sin(gone * TAU * 1.5)) * 0.22 * (1.0 - gone)
	var turn: float = lerp_angle(deg_to_rad(SHIP_TURN), deg_to_rad(TORN_TURN), smoothstep(0.0, 1.0, fall * 0.3 + rolled * 0.7))
	var roll: float = -(fall * 1.5 + rolled * TORN_DOWN.distance_to(TORN_TO) / ENGINE_RADIUS)
	return Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, roll), at)


static func _ship() -> Transform3D:
	return _upright(SHIP, SHIP_TURN)


func _add_story() -> void:
	_fixed_boxes = _boxes.size()
	for id: StringName in OF_STORY + OF_ENDLESS + [&"engine_fire", &"canopy"] as Array[StringName]:
		_things[id] = _model.get_node(NodePath(id)) as Node3D
	var engine: MeshInstance3D = _create_part("engine_on", LOAD_MODELS[&"engine"])
	add_child(engine)
	_things[&"engine_on"] = engine
	for id: StringName in [&"speaker", &"speaker_seat"] as Array[StringName]:
		_things[id] = _create_part(id, SPEAKER)
		add_child(_things[id])
	_things[&"speaker"].transform = _upright(SPEAKER_WALL, SPEAKER_WALL_TURN)
	_things[&"speaker_seat"].transform = _ship() * Transform3D(Basis.IDENTITY, SPEAKER_SEAT)
	for id: StringName in LOADS:
		_add_load(id, LOADS[id][2])
	_first_ship_solid = _add_loose("FirstShip", COURIER_BOXES)
	_first_ship_solid.transform = _upright(FIRST_SHIP, FIRST_SHIP_TURN)
	_steps_solid = _add_loose("Steps", [STEPS_BOX])
	_steps_solid.transform = _upright(STEPS, STEPS_TURN)
	_lever_solid = _add_loose("Lever", [AABB(LEVER - Vector3(0.55, 0.0, 0.4), Vector3(1.1, 1.6, 0.8))])
	_torn_solid = _add_loose("TornEngine", [AABB(Vector3(-0.85, 0.0, -2.8), Vector3(1.7, 1.6, 5.6))])
	_torn_solid.transform = _upright(Vector3(TORN_TO.x, 0.0, TORN_TO.z), TORN_TURN)
	add_child(_create_star())
	_add_points()


func _create_part(title: String, mesh: Mesh) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = title
	part.mesh = mesh
	return part


## Something that can be taken: its origin is on the floor, under its middle.
func _add_load(id: StringName, size: Vector3) -> void:
	var whole: Node3D = Node3D.new()
	whole.name = String(id).capitalize()
	add_child(whole)
	var seen: MeshInstance3D = _create_part(id, LOAD_MODELS[id])
	whole.add_child(seen)
	if id == &"engine":
		seen.position.y = ENGINE_AXIS
		whole.add_child(_create_part("engine_stand", STAND))
	whole.add_child(Look.contact_shadow(Vector2(size.x + 0.7, size.z + 0.7)))
	_loads[id] = whole
	_load_solids[id] = _add_loose("Solid" + whole.name, [AABB(Vector3(-size.x / 2.0, 0.0, -size.z / 2.0), size)])


## The only one that does not go round: someone is out there, waiting.
func _create_star() -> MeshInstance3D:
	var glow: Gradient = Gradient.new()
	glow.offsets = [0.0, 0.10, 0.22, 0.5, 1.0]
	glow.colors = [Color.WHITE, Color.WHITE, Color(STAR_COLOR, 0.42), Color(STAR_COLOR, 0.10), Color(STAR_COLOR, 0.0)]
	var spot: GradientTexture2D = GradientTexture2D.new()
	spot.gradient = glow
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.disable_fog = true
	material.albedo_texture = spot
	material.albedo_color = Color(2.2, 2.6, 2.8)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * STAR_SIZE
	quad.material = material
	var star: MeshInstance3D = MeshInstance3D.new()
	star.name = "StillStar"
	star.mesh = quad
	star.position = STAR.normalized() * STAR_FAR
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return star


func _add_points() -> void:
	_points = {
		&"hangar_start": start.position, &"empty_pad": Vector3(-12.6, 0.0, -9.6), &"board": Vector3(23.6, 0.0, 16.5),
		&"gate_02": Vector3(-21.2, 0.0, 19.0), &"container_to": CONTAINER_TO, &"engine_half": ENGINE_HALF, &"engine_to": ENGINE_TO,
		&"hover_1": HOVER_WAY[0], &"hover_2": HOVER_WAY[1], &"ride_1": RIDE_WAY[0], &"ride_2": RIDE_WAY[1],
		&"line": Vector3(0.0, 0.0, LINE_Z), &"lane": Vector3(0.0, 0.0, -11.4), &"lever": Vector3(0.0, 0.0, -28.6), &"limit": Vector3(0.0, 0.0, -24.6),
		&"line_home": Vector3(0.0, 0.0, LINE_Z + 8.0), &"gate_00": Vector3(0.0, 0.0, 27.2), &"still_star": STAR.normalized() * STAR_FAR,
		&"ship": _ship() * Vector3(3.6, 0.0, -3.0), &"speaker": Vector3(-24.0, 0.0, 10.4),
	}
	_areas[&"hangar_south"] = PackedVector2Array([Vector2(-HALF_WIDTH, LINE_Z + 0.4), Vector2(HALF_WIDTH, LINE_Z + 0.4), Vector2(HALF_WIDTH, SOUTH), Vector2(-HALF_WIDTH, SOUTH)])


func _add_shots() -> void:
	var ship: Transform3D = _ship()
	_add_shot(&"hangar_vega", Vector3(2.0, 1.7, 18.6), Vector3(-0.35, 1.35, 22.5))
	_add_shot(&"hangar_ships", Vector3(3.6, 2.6, 25.6), Vector3(-6.6, 2.2, 6.0))
	_add_stand([&"hangar_vega", &"hangar_ships"], start.position, Vector3(0.0, 0.0, -30.0))
	_add_shot(&"hangar_mouth", Vector3(-3.4, 2.3, -4.8), Vector3(1.6, 4.6, -36.0))
	_add_shot(&"hangar_board", Vector3(23.15, 2.05, 16.5), Vector3(26.2, 2.0, 16.5))
	_add_shot(&"ship_seats", ship * Vector3(1.75, 3.9, -4.3), ship * Vector3(-0.05, 2.0, -1.9))
	_add_stand([&"ship_seats"], _points[&"ship"], ship * Vector3(0.0, 0.0, -2.0))
