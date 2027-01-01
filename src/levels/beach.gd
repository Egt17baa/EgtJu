class_name Beach
extends Level
## The rock that the station is bolted to: a slab of the ground of a moon under the open sky, with little weight. The
## field is to the south; to the north, towards the black hole, there is a round clearing. To the west, over the void, is
## the airlock. Only the story goes there, from one loose slab to the next one: see set_story().
## tools/assetlib/beach.py places and lights what is seen, and brings the outlines of the ground; the measures follow it.

const DUST_SHADER: Shader = preload("res://src/levels/dust.gdshader")
## Over the dust one goes slowly, and what falls does it like on a small moon: part of the usual weight.
const WALK_SPEED: float = 8.0
const GRAVITY: float = 0.35

## Where the black hole is seen from here, the axis of its disc and how large it is: more than from any window.
const HOLE: Vector3 = Vector3(0.03, 0.25, -0.97)
const HOLE_AXIS: Vector3 = Vector3(0.3, 0.94, 0.12)
const HOLE_SIZE: float = 0.055
## From where its disc lights the ground.
const KEY: Vector3 = Vector3(0.36, 0.62, -0.7)
const KEY_COLOR: Color = Color(1.0, 0.86, 0.66)
## The sky is violet here.
const NIGHT: Vector3 = Vector3(0.013, 0.011, 0.043)
const CLOUD: Vector3 = Vector3(0.05, 0.04, 0.118)
const WISP: Vector3 = Vector3(0.095, 0.035, 0.07)
const DOME: float = 220.0
const EDGE_MARK: String = "edge_"
## The part that everybody walks. The rest is only for the story.
const ROCK: StringName = &"rock"
## The field ends there, on the way to the clearing.
const FIELD_NORTH: float = -20.5
## How deep the ground is, and how far under the walls it goes.
const GROUND: float = 2.0
const GROUND_MARGIN: float = 1.0
## How far each part of the ground goes into the next one.
const JOINT: float = 1.0
const DUST_COUNT: int = 150
const DUST_HEIGHT: float = 9.0
const DUST_COLOR: Color = Color(1.0, 0.8, 0.52)
## The antenna on the top of the drum: its foot, as beach.py has it, and where its bowl turns.
const ANTENNA: Vector3 = Vector3(-84.0, 119.2, 9.0)
const ANTENNA_AXIS: float = 8.4
const ANTENNA_SECONDS: float = 40.0
const ANTENNA_TURN: float = 1.1
const ANTENNA_UP: float = 0.35

## The ring of chairs, and the room that it takes: nothing loose is left in there.
const RING: Vector2 = Vector2(0.0, -48.5)
const RING_RADIUS: float = 7.4
const HEAP: Vector3 = Vector3(2.2, 1.6, 2.0)
## What only the story shows, as the nodes of the model are called.
const OF_STORY: Array[StringName] = [&"chairs", &"stones", &"plate", &"tag", &"recorder", &"rope", &"rope_falls", &"prints", &"prints_fall"]
## The piece of ground that falls, and what goes with it. How fast, in metres, and how much it turns.
const FALLS: StringName = &"out_3"
const FALLING: Array[StringName] = [&"falls", &"rope_falls", &"prints_fall"]
const FALL_SECONDS: float = 7.0
const FALL_PULL: float = 1.7
const FALL_TURN: Vector3 = Vector3(0.10, 0.02, -0.16)
const FALL_MIDDLE: Vector3 = Vector3(-40.3, 0.0, -42.2)
## The airlock: how far each of its leaves goes, and behind them.
const LEAVES: Dictionary[StringName, float] = {&"leaf_a": -3.3, &"leaf_b": 3.3}
const LEAF_SECONDS: float = 2.2
const CHAMBER: Vector3 = Vector3(-63.0, 0.0, -1.0)
## What is written on the plate, and how the plate is: see beach.py.
const PLATE_LINES: Array[String] = ["VEGA-7", "place.plate"]
const PLATE: Vector3 = Vector3(0.0, 0.62, -47.62)
const PLATE_LEAN: float = 24.0
## The longest that a line of it can be, whatever the language.
const PLATE_LINE: float = 1.2
const PLATE_FONT: int = 64
const INK: Color = Color(0.05, 0.07, 0.11)
## The sentinels that stand in a row between the ring and the field. The last one is there only if it was forgiven.
const GUARDS: Array[Vector3] = [Vector3(-6.0, 0.0, -17.8), Vector3(-2.0, 0.0, -17.8), Vector3(2.0, 0.0, -17.8), Vector3(6.0, 0.0, -17.8)]
const GUARD_SLEEP: float = 0.3
const GUARD_PITCH: float = 0.75
const SALUTE_SECONDS: float = 1.4

var creatures: BeachLife

## The outlines of the ground that is there now.
var _grounds: Dictionary[StringName, Curve2D] = {}
var _is_story: bool = false
var _acts: PlaceActs = PlaceActs.new()
var _things: Dictionary[StringName, Node3D] = {}
## Only what is solid in the story: the chairs and the stones.
var _story_solids: StaticBody3D
var _guards: Array[Node3D] = []
## The large one on the top of the station: what turns, and what goes up and down with it.
var _antenna: Array[Node3D] = []
var _antenna_time: float = 0.0
var _aims: Array[TurretAim] = []
var _guard_lights: Array[CalmLight] = []
var _guard_bodies: Array[MeshInstance3D] = []


func _ready() -> void:
	_add_model("beach", 64.0, Vector3(0.0, 3.0, 0.0), Vector2(150.0, 90.0))
	_read_outlines()
	_add_lights()
	_add_outside()
	_add_dust()
	creatures = BeachLife.new(_areas[ROCK], FIELD_NORTH)
	add_child(creatures)
	_antenna = [_model.get_node(^"fork_drum") as Node3D, _model.get_node(^"dish_drum") as Node3D]
	for id: StringName in _areas:
		_add_ground(id)
	_areas[&"field"] = Geometry2D.intersect_polygons(_areas[ROCK], PackedVector2Array([Vector2(-60, FIELD_NORTH), Vector2(60, FIELD_NORTH),
			Vector2(60, 60), Vector2(-60, 60)]))[0]
	_add_solids_of_model()
	_add_markers()
	_add_story()
	_add_shots()
	set_story(false)
	apply_quality(SettingsData.Quality.MEDIUM)


## The model brings the corners of each piece of ground, as points: "edge_rock_004".
func _read_outlines() -> void:
	for node: Node in _model.find_children("%s*" % EDGE_MARK, "Node3D", true, false):
		var at: Vector3 = (node as Node3D).position
		var id: StringName = StringName(String(node.name).trim_prefix(EDGE_MARK).rsplit("_", true, 1)[0])
		var outline: PackedVector2Array = _areas.get(id, PackedVector2Array())
		outline.append(Vector2(at.x, at.z))
		_areas[id] = outline
		node.free()


## What holds everybody on a piece of ground, and its invisible walls.
func _add_ground(id: StringName) -> void:
	var outline: PackedVector2Array = _areas[id]
	for wide: PackedVector2Array in Geometry2D.offset_polygon(outline, GROUND_MARGIN, Geometry2D.JOIN_MITER):
		for part: PackedVector2Array in Geometry2D.decompose_polygon_in_convex(wide):
			var points: PackedVector3Array = []
			# Each one goes on under the next: between two that only touch, what lies there is pushed aside by both, and sinks.
			for corner: Vector2 in Geometry2D.offset_polygon(part, JOINT, Geometry2D.JOIN_MITER)[0]:
				points.append(Vector3(corner.x, 0.0, corner.y))
				points.append(Vector3(corner.x, -GROUND, corner.y))
			var shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
			shape.points = points
			var collider: CollisionShape3D = CollisionShape3D.new()
			collider.shape = shape
			_solids.add_child(collider)
	_add_walls(_limits, outline)
	# There is no roof, but what is thrown up has to come back. Between one piece of ground and another there is nothing.
	var box: Rect2 = _box_of(outline).grow(2.0)
	_add_limit(Transform3D(Basis.IDENTITY, Vector3(box.get_center().x, LIMIT_HEIGHT + 0.5, box.get_center().y)), Vector3(box.size.x, 1.0, box.size.y))


func set_story(is_on: bool) -> void:
	_is_story = is_on
	_story_solids.collision_layer = LAYER_WORLD if is_on else 0
	if is_on and _guards.is_empty():
		_add_guards()
	_light_floor("beach", is_on)
	_open_grounds()
	_show_acts()


## The pieces of ground that count now.
func _open_grounds() -> void:
	_grounds.clear()
	var box: Rect2 = _box_of(_areas[ROCK])
	for id: StringName in _areas:
		if id == &"field" or not _is_story and id != ROCK or id == FALLS and _acts.has(&"out_falls"):
			continue
		_grounds[id] = _closed(_areas[id])
		box = box.merge(_box_of(_areas[id]))
	bounds = AABB(Vector3(box.position.x, -1.0, box.position.y), Vector3(box.size.x, 15.0, box.size.y))
	_reached.clear()


## On the piece of ground where it is, or the nearest one.
func _limit_distance(ground: Vector2) -> float:
	var best: float = -INF
	for id: StringName in _grounds:
		best = maxf(best, _distance_in(_grounds[id], ground))
		if best > 0.0:
			break
	return best


func obstacle_distance(ground: Vector2) -> float:
	var free: float = super(ground)
	return minf(free, maxf(ground.distance_to(RING) - RING_RADIUS, 0.0)) if _is_story else free


## The pieces of ground are apart: each one is reached from itself.
func can_reach(ground: Vector2) -> bool:
	if _reached.is_empty() and _gathered == null:
		for id: StringName in _grounds:
			_reach_from(_middle_of(_areas[id]) if id != ROCK else Vector2(start.position.x, start.position.z))
	return super(ground)


func _add_lights() -> void:
	# There is no air out here.
	look.environment.fog_enabled = false
	look.environment.volumetric_fog_density = 0.0
	look.key.look_at_from_position(KEY, Vector3.ZERO)
	look.key.light_color = KEY_COLOR
	look.key.light_energy = 1.05


func _add_outside() -> void:
	var sky: ShaderMaterial = SpaceSky.create_material(HOLE)
	sky.set_shader_parameter(&"axis", HOLE_AXIS.normalized())
	sky.set_shader_parameter(&"hole_size", HOLE_SIZE)
	sky.set_shader_parameter(&"night", NIGHT)
	sky.set_shader_parameter(&"cloud", CLOUD)
	sky.set_shader_parameter(&"wisp", WISP)
	add_child(SpaceSky.create_dome(DOME, sky))


## Golden dust that hangs over the ground. The graphics card moves it.
func _add_dust() -> void:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = DUST_SHADER
	material.set_shader_parameter(&"color", DUST_COLOR)
	material.set_shader_parameter(&"height", DUST_HEIGHT)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 0.05
	quad.material = material
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 5
	var specks: MultiMesh = MultiMesh.new()
	specks.transform_format = MultiMesh.TRANSFORM_3D
	specks.mesh = quad
	specks.instance_count = DUST_COUNT
	for i: int in DUST_COUNT:
		specks.set_instance_transform(i, Transform3D(Basis.IDENTITY,
				Vector3(random.randf_range(-28.0, 28.0), random.randf() * DUST_HEIGHT, random.randf_range(-60.0, 26.0))))
	var dust: MultiMeshInstance3D = MultiMeshInstance3D.new()
	dust.name = "Dust"
	dust.multimesh = specks
	dust.custom_aabb = AABB(Vector3(-30.0, 0.0, -62.0), Vector3(60.0, DUST_HEIGHT, 90.0))
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)


func _add_markers() -> void:
	start = _add_marker(Vector3(0.0, 0.0, 9.0), Vector3(0.0, 0.0, -40.0), "PlayerStart")
	_add_spawns([Vector2(-5, -14), Vector2(6, -14), Vector2(-16.5, -15.5), Vector2(16, -12), Vector2(-19, 5.5), Vector2(20, 10.5), Vector2(-14, 16.5),
			Vector2(8, 17), Vector2(0, -28), Vector2(2, 17), Vector2(-9, -45), Vector2(6, -47)],
			[Vector2(-3, 4), Vector2(4, 3), Vector2(-7, 0), Vector2(8, -2), Vector2(-2, -6), Vector2(3, -10), Vector2(-12, -4), Vector2(13, 4), Vector2(-14, 10),
			Vector2(9, 11), Vector2(-5, 13), Vector2(17, 10), Vector2(15, -7), Vector2(-9, -15), Vector2(10, -16), Vector2(-15, -5), Vector2(-3, -24), Vector2(4, -34),
			Vector2(-5, -40), Vector2(5, -44), Vector2(-14, -46), Vector2(-19, 4)])


# --- The story ---

func begin_act(act: StringName) -> void:
	if not _acts.begin(act):
		return
	if act == &"out_falls":
		_open_grounds()
	_show_acts()


func restore_acts(ids: Array[StringName]) -> void:
	_acts.restore(ids)
	_open_grounds()
	_show_acts()


func forget() -> void:
	restore_acts([])


func _process(delta: float) -> void:
	if _acts.advance(delta):
		_show_acts()
	# Low goes without what lives here, and so it stands still.
	if creatures.visible:
		_antenna_time += delta * (HangarCrew.CALM_PACE if Settings.data.comfort else 1.0)
		_turn_antenna()


func _turn_antenna() -> void:
	var turned: Basis = Basis(Vector3.UP, sin(_antenna_time / ANTENNA_SECONDS * TAU) * ANTENNA_TURN)
	var tipped: Basis = Basis(turned.x, -ANTENNA_UP)
	var axis: Vector3 = ANTENNA + Vector3.UP * ANTENNA_AXIS
	_antenna[0].transform = Transform3D(turned, ANTENNA - turned * ANTENNA)
	_antenna[1].transform = Transform3D(tipped * turned, axis - tipped * turned * axis)


func apply_quality(quality: SettingsData.Quality) -> void:
	super(quality)
	creatures.visible = quality != SettingsData.Quality.LOW
	creatures.set_process(creatures.visible)


func be_alarmed(is_on: bool) -> void:
	creatures.is_alarmed = is_on


func feel(what: Feeling, at: Vector3, strength: float) -> void:
	creatures.feel(what, at, strength)


## Everything as the acts have left it so far.
func _show_acts() -> void:
	for id: StringName in OF_STORY:
		_things[id].visible = _is_story
	var is_plate_there: bool = not _acts.has(&"take_plate")
	_things[&"plate"].visible = _is_story and is_plate_there
	_things[&"tag"].visible = _is_story and is_plate_there and not _acts.has(&"take_tag")
	# It is closed again with the air, even if it was not seen open.
	var open: float = _acts.eased(&"lock_opens", LEAF_SECONDS) * (1.0 - _acts.eased(&"lock_air", LEAF_SECONDS))
	for id: StringName in LEAVES:
		_things[id].position = Vector3(0.0, 0.0, LEAVES[id] * open)
	var fallen: float = _acts.part(&"out_falls", FALL_SECONDS) * FALL_SECONDS
	for id: StringName in FALLING:
		var turned: Basis = Basis.from_euler(FALL_TURN * fallen * fallen / FALL_SECONDS)
		_things[id].transform = Transform3D(turned, FALL_MIDDLE - turned * FALL_MIDDLE + Vector3.DOWN * FALL_PULL * fallen * fallen / 2.0)
		_things[id].visible = fallen < FALL_SECONDS and (_is_story or id not in OF_STORY)
	var salute: float = _acts.eased(&"salute", SALUTE_SECONDS)
	for i: int in _guards.size():
		_guards[i].visible = _is_story and not _acts.has(&"guards_fight") and (i < GUARDS.size() - 1 or _acts.has(&"guard_4_stays"))
		_aims[i].pitch = lerpf(Walker.CALM_PITCH, GUARD_PITCH, salute)
		_guard_bodies[i].set_instance_shader_parameter(&"power", lerpf(GUARD_SLEEP, 1.0, salute))
		_guard_lights[i].power = lerpf(GUARD_SLEEP, 1.0, salute)


func _add_story() -> void:
	for id: StringName in OF_STORY + FALLING + LEAVES.keys() as Array[StringName]:
		_things[id] = _model.get_node(NodePath(id)) as Node3D
	_story_solids = _add_body(0, "StorySolids")
	_add_box(_story_solids, Transform3D(Basis.IDENTITY, Vector3(RING.x, HEAP.y / 2.0, RING.y)), HEAP)
	_add_box(_solids, Transform3D(Basis.IDENTITY, CHAMBER + Vector3.DOWN * GROUND / 2.0), Vector3(7.0, GROUND, 7.0))
	for id: StringName in [&"chairs", &"stones", &"recorder"] as Array[StringName]:
		(_things[id] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for i: int in PLATE_LINES.size():
		_things[&"plate"].add_child(_create_line(PLATE_LINES[i], i))
	_fit_plate()
	var number: Label3D = _create_line("41", 0)
	number.font_size = 40
	number.pixel_size = 0.0019
	number.transform = _on_plate(Vector3(0.575, -0.230, 0.03))
	_things[&"tag"].add_child(number)
	_add_points()


## Only for the story: they move a little, even if they are not seen.
func _add_guards() -> void:
	for at: Vector3 in GUARDS:
		var guard: Node3D = Node3D.new()
		guard.name = "Guard"
		add_child(guard, true)
		_guards.append(guard)
		_add_calm_sentinel(guard, at, PI)
		_aims.append(guard.find_children("*", "TurretAim", true, false)[0] as TurretAim)
		_guard_lights.append(guard.find_children("*", "CalmLight", true, false)[0] as CalmLight)
		_guard_bodies.append(guard.find_children("*", "Skeleton3D", true, false)[0].get_children().filter(
				func(part: Node) -> bool: return part is MeshInstance3D)[0] as MeshInstance3D)


func _create_line(text: String, index: int) -> Label3D:
	var line: Label3D = Label3D.new()
	line.text = text
	line.font = preload("res://assets/chakra_petch/ChakraPetch-Bold.ttf")
	line.font_size = PLATE_FONT * (2 if index == 0 else 1)
	line.pixel_size = 0.00158
	line.outline_size = 0
	line.modulate = INK
	line.shaded = false
	line.double_sided = false
	line.transform = _on_plate(Vector3(-0.055, 0.11 if index == 0 else -0.085, 0.004))
	return line


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_fit_plate()


func _fit_plate() -> void:
	var line: Label3D = _things[&"plate"].get_child(1) as Label3D
	var width: float = line.font.get_string_size(Texts.of(line.text), HORIZONTAL_ALIGNMENT_LEFT, -1, PLATE_FONT).x * line.pixel_size
	line.font_size = mini(PLATE_FONT, floori(PLATE_FONT * PLATE_LINE / width))


static func _on_plate(at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-PLATE_LEAN)), PLATE) * Transform3D(Basis.IDENTITY, at)


func _add_points() -> void:
	_points = {
		&"lock_out": Vector3(-56.3, 0.0, -1.0),
		&"out_1": Vector3(-54.8, 0.0, -9.0), &"in_1": Vector3(-54.4, 0.0, -24.5),
		&"out_2": Vector3(-51.0, 0.0, -28.0), &"in_2": Vector3(-41.6, 0.0, -40.7),
		&"out_3": Vector3(-37.2, 0.0, -41.6), &"in_3": Vector3(-23.6, 0.0, -43.4),
		&"recorder": Vector3(-3.9, 0.0, -50.4), &"chairs_side": Vector3(4.0, 0.0, -46.4), &"stones": Vector3(0.0, 0.0, -46.2),
		&"field_start": Vector3(0.0, 0.0, -7.0),
		&"guard_1": GUARDS[0], &"guard_2": GUARDS[1], &"guard_3": GUARDS[2], &"guard_4": GUARDS[3],
		&"back_1": Vector3(-17.0, 0.0, 19.6), &"land_1": Vector3(-16.6, 0.0, 36.8),
		&"back_2": Vector3(-22.6, 0.0, 44.0), &"land_2": Vector3(-35.1, 0.0, 50.5),
		&"back_3": Vector3(-46.2, 0.0, 49.6), &"land_3": Vector3(-56.3, 0.0, 41.5),
		&"back_4": Vector3(-57.2, 0.0, 37.0), &"land_4": Vector3(-55.3, 0.0, 5.0),
		&"chairs": Vector3(RING.x, 0.8, RING.y), &"hole": HOLE.normalized() * DOME,
	}


func _add_shots() -> void:
	_add_shot(&"beach_airlock", Vector3(-64.0, 2.1, 1.9), Vector3(-60.0, 1.55, -1.5))
	_add_stand([&"beach_airlock"], Vector3(-61.8, 0.0, -1.3), Vector3(-50.0, 0.0, -1.3))
	_add_shot(&"beach_wide", Vector3(-56.2, 3.0, 4.6), Vector3(-37.0, 5.2, -45.0))
	_add_stand([&"beach_wide"], _points[&"lock_out"], _points[&"out_1"])
	_add_shot(&"beach_plate", Vector3(0.1, 1.05, -45.75), Vector3(0.0, 0.66, -47.62))
	_add_stand([&"beach_plate"], Vector3(1.75, 0.0, -46.3), PLATE)
	_add_shot(&"beach_salute", Vector3(2.4, 2.1, -3.2), Vector3(0.0, 1.9, -17.8))
	_add_stand([&"beach_salute"], _points[&"field_start"], Vector3(0.0, 0.0, -17.8))
	_add_shot(&"beach_chairs_view", Vector3(5.2, 2.6, -36.5), Vector3(-0.8, 1.6, -52.0))
