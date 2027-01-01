class_name CargoWorks
extends Node3D
## The cargo deck at work. The containers hang from a line that goes around the hall: they come in by the south and go to the north
## over the cargo, by the mouths of the walls; and what held them comes back empty over the lanes, where it hides no window. Along the shelves goes a machine that
## takes each box to its place, and on the floor a belt with the small cargo. Around the columns of no weight, the straps that
## nobody fastened stand up, and fall as they go off. In a fight the line stops and
## the machine waits, low; a blow makes swing what hangs. Nobody can reach any of it, so nothing of it has a body. In low all
## of it is still, and there are no straps.
## tools/assetlib/cargo_deck.py places the parts, that come with the model of the room; the measures here follow it.

## The nodes of the model that it takes. Each one is in the model with its own origin at MODEL.
const PARTS: Array[StringName] = [&"carrier", &"hung_teal", &"hung_honey", &"hung_white", &"mast", &"fork", &"parcel", &"belt_case"]
const MODEL: Dictionary[StringName, Vector3] = {
	&"carrier": Vector3(-8.4, 12.5, 1.0), &"hung_teal": Vector3(-8.4, 12.5, 1.0), &"hung_honey": Vector3(-8.4, 12.5, 6.0),
	&"hung_white": Vector3(-8.4, 12.5, -4.0), &"mast": Vector3(-11.05, 7.05, -2.0), &"fork": Vector3(-11.05, 7.5, -2.0),
	&"parcel": Vector3(-11.95, 7.5, -2.0), &"belt_case": Vector3(-11.5, 0.86, 10.2),
}
## The line: x of each side and how high it is, and how far in z it is seen.
const LINE: Vector3 = Vector3(-8.4, 12.5, 7.0)
const LINE_END: float = 31.6
const CARRIERS: int = 10
const GONE: Transform3D = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
## In m/s, and how long it takes to get to it or to stop, in seconds.
const LINE_PACE: float = 0.9
const LINE_EASE: float = 2.8
## How they swing: the most, in radians; what is left of it after a second; how fast, and how much later each metre away.
const SWING_MOST: float = 0.14
const SWING_LEFT: float = 0.66
const SWING_RATE: float = 1.9
const SWING_LATE: float = 0.06
## How soon a blow makes them swing more, in radians by second; and how little is as good as hanging still: until then, another
## blow does not change when nor from where they swing, so that none of them jumps.
const SWING_GROWTH: float = 0.3
const SWING_STILL: float = 0.002
## The machine: how low and how high its fork goes, and how far into the hatch the box goes.
const SHELVES: Vector2 = Vector2(7.5, 9.4)
const HATCH_DEEP: float = 4.45
## The hatches to where it takes the boxes, by turns: z and which floor; and those where it gets them.
const PLACES: Array[Vector2] = [Vector2(14.65, 1.0), Vector2(-4.35, 0.0), Vector2(6.8, 1.0), Vector2(-23.35, 0.0), Vector2(-12.2, 1.0), Vector2(20.9, 0.0)]
const PICK: Array[Vector2] = [Vector2(1.9, 0.0), Vector2(-17.1, 0.0)]
const HOME: float = 0.0
const MACHINE_PACE: Vector2 = Vector2(2.6, 0.9)
const REACH_SECONDS: float = 2.6
## It goes up only this near to the hatch: the ribs of the hall are in the way higher.
const RISE_NEAR: float = 0.7
## The belt: how many cases, from where to where in z, and how fast they go.
const CASES: int = 2
const BELT: Vector2 = Vector2(12.8, 7.6)
const BELT_PACE: float = 0.55
## The boxes of the line that the low quality does without.
const FEWER: Array[StringName] = [&"hung_teal", &"hung_white"]
const STRAP: Shader = preload("res://src/levels/strap.gdshader")
## The straps: how many around each column, and how many columns at most; how far from its edge, how long and how wide.
const EACH: int = 5
const COLUMNS: int = 3
const STRAPS: int = EACH * COLUMNS
const STRAP_APART: float = 0.25
const STRAP_LONG: Vector2 = Vector2(2.3, 3.7)
const STRAP_WIDE: float = 0.13
const STRAP_STEPS: int = 12
## How much of their way they go in a second.
const STRAP_EASE: float = 0.55
## How fast all of it goes in the comfort mode, in which a blow does not make it swing.
const CALM_PACE: float = 0.5

## There is a fight.
var is_alarmed: bool = false
## Where the fork of the machine is.
var machine: Vector3 = Vector3(-11.05, SHELVES.x, HOME)

var _parts: Dictionary[StringName, MeshInstance3D] = {}
var _carriers: MultiMesh
var _boxes: Array[MultiMesh] = []
var _belt: MultiMesh
var _belt_run: float = 0.0
var _straps: MultiMeshInstance3D = MultiMeshInstance3D.new()
var _strap_look: ShaderMaterial = ShaderMaterial.new()
var _is_moving: bool = true
var _time: float = 0.0
var _run: float = 3.0
var _pace: float = 1.0
var _swing: float = 0.0
## What it goes to.
var _swing_wanted: float = 0.0
var _swing_time: float = 0.0
var _blow: Vector3 = Vector3.ZERO
## Of the machine: what it does now, among PICK and PLACES, and how far its fork is in the shelf, from 0 to 1.
var _errand: int = 0
var _is_loaded: bool = false
var _reach: float = 0.0
var _is_back: bool = false
var _speed: float = 0.0
## By column: how much its straps are held, which goes little by little.
var _held: PackedFloat32Array = [0.0, 0.0, 0.0]


## model: that of the room.
func _init(model: Node3D) -> void:
	name = "Works"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for title: StringName in PARTS:
		_parts[title] = model.get_node(NodePath(title)) as MeshInstance3D
		_parts[title].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_carriers = _copies(&"carrier", CARRIERS, self)
	for title: StringName in [&"hung_teal", &"hung_honey", &"hung_white"] as Array[StringName]:
		@warning_ignore("integer_division")
		_boxes.append(_copies(title, (CARRIERS + 2 - _boxes.size()) / 3, self))
	_belt = _copies(&"belt_case", CASES, self)
	_add_straps()
	_process(0.0)


func apply_quality(quality: SettingsData.Quality) -> void:
	_is_moving = quality != SettingsData.Quality.LOW
	set_process(_is_moving)
	_straps.visible = _straps.visible and _is_moving
	for title: StringName in FEWER:
		(get_node(NodePath(String(title).to_pascal_case())) as Node3D).visible = _is_moving


func feel(what: Level.Feeling, at: Vector3, strength: float) -> void:
	if what == Level.Feeling.BLOW and not Settings.data.comfort:
		if maxf(_swing, _swing_wanted) < SWING_STILL:
			_swing = 0.0
			_swing_time = 0.0
			_blow = at
		_swing_wanted = minf(_swing_wanted + SWING_MOST * strength, SWING_MOST)


func has_box() -> bool:
	return _is_loaded


## Where the line holds one of them, and how it hangs.
func carrier(index: int) -> Transform3D:
	var whole: float = LINE_END * 4.0
	var along: float = fposmod(_run + index * whole / CARRIERS, whole)
	var is_west: bool = along < LINE_END * 2.0
	var at: Vector3 = Vector3(LINE.x if is_west else LINE.z, LINE.y, LINE_END - along if is_west else along - LINE_END * 3.0)
	# The farther from the blow, the later and the less.
	var far: float = Vector2(at.x - _blow.x, at.z - _blow.z).length()
	var late: float = _swing_time - far * SWING_LATE
	var turned: float = 0.0
	if late > 0.0:
		turned = _swing * clampf(1.15 - far / 60.0, 0.3, 1.0) * sin(late * SWING_RATE)
	return Transform3D(Basis(Vector3.BACK, turned), at)


func is_loaded(index: int) -> bool:
	return carrier(index).origin.x < 0.0


## How much the straps of a column are held, from 0 to 1.
func held(column: int) -> float:
	return _held[column]


func _process(delta: float) -> void:
	if Settings.data.comfort:
		delta *= CALM_PACE
	_time += delta
	_pace = move_toward(_pace, 0.0 if is_alarmed else 1.0, delta / LINE_EASE)
	_run = fposmod(_run + LINE_PACE * smoothstep(0.0, 1.0, _pace) * delta, LINE_END * 4.0)
	_swing_wanted *= pow(SWING_LEFT, delta)
	_swing = move_toward(_swing, _swing_wanted, SWING_GROWTH * delta)
	_swing_time += delta
	for i: int in CARRIERS:
		var at: Transform3D = carrier(i)
		_carriers.set_instance_transform(i, at.translated_local(-MODEL[&"carrier"]))
		@warning_ignore("integer_division")
		_boxes[i % 3].set_instance_transform(i / 3, at.translated_local(-MODEL[PARTS[1 + i % 3]]) if is_loaded(i) else GONE)
	_belt_run = fposmod(_belt_run + BELT_PACE * smoothstep(0.0, 1.0, _pace) * delta, BELT.x - BELT.y)
	for i: int in CASES:
		var z: float = BELT.x - fposmod(_belt_run + i * (BELT.x - BELT.y) / CASES, BELT.x - BELT.y)
		_belt.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z - MODEL[&"belt_case"].z)))
	_drive(delta)
	_hold(delta)


## It takes a box from where they come in, goes with it to its place, leaves it there and comes back for another one.
func _drive(delta: float) -> void:
	var place: Vector2 = PLACES[_errand % PLACES.size()] if _is_loaded else PICK[_errand % PICK.size()]
	if is_alarmed and _reach <= 0.0:
		place = Vector2(HOME, 0.0)
	var way: float = place.x - machine.z
	# Low again before it leaves.
	if absf(way) > RISE_NEAR and machine.y > SHELVES.x + 0.01:
		way = 0.0
	var is_there: bool = absf(way) < 0.02
	var wanted: float = signf(way) * minf(MACHINE_PACE.x, absf(way) * 1.6 + 0.04)
	if _reach > 0.0:
		wanted = 0.0
	_speed = move_toward(_speed, wanted if not is_there else 0.0, delta * 2.4)
	var high: float = SHELVES.y if place.y > 0.5 and absf(way) < RISE_NEAR else SHELVES.x
	if _reach <= 0.0:
		machine.z = place.x if is_there else machine.z + _speed * delta
		machine.y = move_toward(machine.y, high, MACHINE_PACE.y * delta)
	var is_ready: bool = is_there and not is_alarmed and is_equal_approx(machine.y, high)
	if _is_back:
		_reach = maxf(_reach - delta / REACH_SECONDS, 0.0)
		if _reach <= 0.0:
			_is_back = false
	elif _reach > 0.0 or is_ready:
		_reach = minf(_reach + delta / REACH_SECONDS, 1.0)
		if _reach >= 1.0:
			_is_back = true
			_is_loaded = not _is_loaded
			if not _is_loaded:
				_errand += 1
	_parts[&"mast"].position = Vector3(0.0, 0.0, machine.z - MODEL[&"mast"].z)
	_parts[&"fork"].position = machine - MODEL[&"fork"]
	var parcel: MeshInstance3D = _parts[&"parcel"]
	parcel.visible = _is_loaded
	parcel.position = Vector3(-HATCH_DEEP * smoothstep(0.0, 1.0, _reach), machine.y - MODEL[&"parcel"].y, machine.z - MODEL[&"parcel"].z)


func _hold(delta: float) -> void:
	var count: int = 0
	for zone: GravityZone in GravityZone.active:
		if zone.kind != GravityField.Kind.LIFT or count >= COLUMNS:
			continue
		_held[count] = move_toward(_held[count], zone.strength, delta * STRAP_EASE)
		for k: int in EACH:
			var turn: float = (k + 0.3 * sin(k * 2.4 + count)) * TAU / EACH
			var index: int = count * EACH + k
			var out: Vector3 = Vector3(sin(turn), 0.0, cos(turn))
			var at: Vector3 = Vector3(zone.position.x, 0.0, zone.position.z) + out * (zone.radius + STRAP_APART)
			var luck: float = fposmod(index * 0.618, 1.0)
			_straps.multimesh.set_instance_transform(index, Transform3D(Basis(Vector3.UP, turn), at))
			_straps.multimesh.set_instance_custom_data(index, Color(smoothstep(0.0, 1.0, _held[count]), luck, lerpf(STRAP_LONG.x, STRAP_LONG.y, luck), 0.0))
		count += 1
	_straps.multimesh.visible_instance_count = count * EACH
	_straps.visible = count > 0 and _is_moving
	_strap_look.set_shader_parameter(&"clock", _time)


func _add_straps() -> void:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in STRAP_STEPS + 1:
		for side: int in 2:
			tool.set_normal(Vector3.BACK)
			tool.set_uv(Vector2(side, float(i) / STRAP_STEPS))
			tool.add_vertex(Vector3((side - 0.5) * STRAP_WIDE, 0.0, 0.0))
	for i: int in STRAP_STEPS:
		for corner: int in [0, 1, 2, 1, 3, 2] as Array[int]:
			tool.add_index(i * 2 + corner)
	_strap_look.shader = STRAP
	tool.set_material(_strap_look)
	var items: MultiMesh = MultiMesh.new()
	items.transform_format = MultiMesh.TRANSFORM_3D
	items.use_custom_data = true
	items.mesh = tool.commit()
	items.instance_count = STRAPS
	_straps.name = "Straps"
	_straps.multimesh = items
	_straps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_straps.custom_aabb = AABB(Vector3(-12.0, 0.0, -28.0), Vector3(25.0, 4.0, 56.0))
	add_child(_straps)


## The same piece of the model in several places.
func _copies(title: StringName, count: int, parent: Node3D) -> MultiMesh:
	var items: MultiMesh = MultiMesh.new()
	items.transform_format = MultiMesh.TRANSFORM_3D
	items.mesh = _parts[title].mesh
	items.instance_count = count
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = String(title).to_pascal_case()
	node.multimesh = items
	node.layers = Look.LAYER_ROOM
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-12.0, 5.0, -30.0), Vector3(25.0, 9.0, 60.0))
	parent.add_child(node)
	_parts[title].visible = false
	return items
