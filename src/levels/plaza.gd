class_name Plaza
extends Level
## The plaza: the garden of the station, with the houses of its people around it, under a vault of screens that makes a
## sky. It has two lights, a sunset and a morning, and set_daylight() goes from one to the other: nothing else touches them.
## tools/assetlib/plaza.py places and lights what is seen; the measures here follow it.

## One of the drops that somebody lets fall.
signal dripped(at: Vector3)

const SKY_SHADER: Shader = preload("res://src/levels/plaza_sky.gdshader")
const CLOUDS: Texture2D = preload("res://assets/vortice/textures/clouds.webp")
## How far one can walk, away from the houses.
const HALF_WIDTH: float = 24.5
const HALF_LENGTH: float = 29.4
## Nothing flies higher.
const TOP: float = 14.0
## Of each hour, times the one of all the levels.
const EXPOSURE: Vector2 = Vector2(0.50, 0.335)
## The screens: half of their width, how far they go to the north and to the south, their height, and where they start to bend.
const VAULT_WIDTH: float = 33.6
const VAULT_LENGTH: float = 40.0
const VAULT_HEIGHT: float = 16.6
const VAULT_BEND: float = 7.0
const VAULT_SIDES: int = 28

## Towards the sun of each hour.
const SUN_FIRST: Vector3 = Vector3(-0.80, 0.50, 0.30)
const SUN_SECOND: Vector3 = Vector3(0.60, 0.92, 0.38)
const KEY_FIRST: Color = Color(1.0, 0.76, 0.52)
const KEY_SECOND: Color = Color(1.0, 0.90, 0.70)
const KEY_ENERGY: Vector2 = Vector2(2.0, 2.7)
const FOG_FIRST: Color = Color(0.40, 0.27, 0.34)
const FOG_SECOND: Color = Color(0.36, 0.48, 0.62)
## Of the light everywhere: little, or the sun would leave no shadows.
const FILL_FIRST: Color = Color(0.095, 0.095, 0.155)
const FILL_SECOND: Color = Color(0.12, 0.13, 0.145)
const LAMP_FIRST: Color = Color(1.0, 0.80, 0.62)
const LAMP_SECOND: Color = Color(0.86, 0.94, 1.0)
const LAMP_ENERGY: Vector2 = Vector2(1.7, 1.9)
## The sun that gets through the leaves, at each hour: where its beams reach the ground, how long they are, and their color.
const BEAMS: Array[Vector2] = [Vector2(-13.0, -13.0), Vector2(-6.0, 12.0), Vector2(5.0, -7.0), Vector2(12.0, -18.0), Vector2(16.0, 5.0), Vector2(-2.0, -21.0)]
const BEAM_LENGTH: float = 24.0
const BEAM_FIRST: Color = Color(0.74, 0.46, 0.28)
const BEAM_SECOND: Color = Color(0.6, 0.54, 0.38)
const POLLEN: Color = Color(1.0, 0.84, 0.5)
## Seconds from one light to the other.
const DAWN_TIME: float = 20.0

## What the story needs to be there. In the endless game nothing tells of it.
const STORY_THINGS: Array[String] = ["blanket_0", "blanket_1", "blanket_2", "blanket_3", "number_41", "light_41", "plates", "scoreboard", "notes"]
const DOOR: String = "door_41"
## How far the door of house 41 slides, and in how long.
const DOOR_WAY: Vector3 = Vector3(1.62, 0.0, 0.0)
const DOOR_TIME: float = 1.4
const COVER: String = "blanket_0"
## The covered loudspeaker, and where its blanket ends.
const SPEAKER: Vector3 = Vector3(4.6, 1.55, 18.6)
const COVER_END: Vector3 = Vector3(5.7, 0.02, 19.2)
const COVER_TIME: float = 0.9
const GLOW_SHADER: Shader = preload("res://src/levels/glow.gdshader")

## The bees: the ones of house 41, which come out of its door, and the ones of each bed of flowers.
const HOME_BEES: int = 14
const FLOWER_BEES: int = 34
const HOME_WAIT: Vector3 = Vector3(15.0, 1.3, -33.4)
const HOME_OUT: Vector3 = Vector3(15.0, 1.9, -29.0)
const FLOWER_BEDS: Array[Vector3] = [Vector3(17.4, 1.05, -20.0), Vector3(3.6, 1.05, -17.6), Vector3(-10.4, 1.05, -16.2), Vector3(-18.5, 1.05, -1.5),
		Vector3(1.0, 1.05, 5.0), Vector3(15.6, 1.05, 10.4)]
const FLOWER_LIGHT: Color = Color(1.0, 0.82, 0.32)
const FLOWER_GLOW: Vector2 = Vector2(6.4, 5.0)
## Where they go into the hive.
const HIVE_DOOR: Vector3 = Vector3(-18.34, 0.5, 17.02)
## Where its water is heard.
const FOUNTAIN: Vector3 = Vector3(0.0, 1.1, -1.0)
## The light over the door of house 41.
const HOME_LIGHT: Vector3 = Vector3(13.4, 2.25, -31.0)

## The rings that some water left long ago, from the lemon tree to house 41, a few steps from each other. The morning shows them.
const OLD_DROPS: Array[Vector2] = [Vector2(-7.6, 11.5), Vector2(-4.4, 10.1), Vector2(-1.3, 9.5), Vector2(0.9, 8.5), Vector2(4.9, 5.6), Vector2(5.1, 1.3),
		Vector2(5.2, -3.0), Vector2(6.3, -7.1), Vector2(7.2, -10.4), Vector2(9.0, -14.3), Vector2(11.3, -19.0), Vector2(13.0, -23.4), Vector2(14.6, -27.2)]
const OLD_STRENGTH: float = 0.62
## Radius of the smallest and of the largest one, and of the drops that somebody lets fall now.
const OLD_SIZE: Vector2 = Vector2(0.20, 0.34)
const DROP_SIZE: Vector2 = Vector2(0.07, 0.15)
const DROPS_SHADER: Shader = preload("res://src/levels/drops.gdshader")
## Of the ones that fall: how many are kept, and one for each so many metres.
const DROPS: int = 48
const DROP_WAY: float = 0.55

const POINTS: Dictionary[StringName, Vector3] = {
	&"plaza_start": Vector3(0.0, 0.0, 24.0),
	&"blanket": Vector3(4.0, 0.0, 20.2),
	&"odile_door": Vector3(23.2, 0.0, -1.2),
	&"lito_door": Vector3(-23.2, 0.0, -1.4),
	&"nela_door": Vector3(-23.2, 0.0, 12.5),
	&"door_41": Vector3(15.0, 0.0, -28.2),
	&"flowers_1": Vector3(17.4, 0.0, -18.4),
	&"flowers_2": Vector3(4.1, 0.0, -16.0),
	&"flowers_3": Vector3(-10.8, 0.0, -14.6),
	&"flowers_4": Vector3(-16.9, 0.0, -1.5),
	&"flowers_5": Vector3(0.3, 0.0, 6.6),
	&"flowers_6": Vector3(13.9, 0.0, 10.4),
	&"hive": Vector3(-17.3, 0.0, 16.3),
	&"lemon_tree": Vector3(-10.2, 0.0, 12.0),
	&"guard_a": Vector3(-13.0, 0.0, -9.5),
	&"guard_b": Vector3(-4.0, 0.0, 2.6),
	&"guard_c": Vector3(9.0, 0.0, 7.0),
	&"airlock": Vector3(0.0, 0.0, -28.4),
	&"airlock_guard": Vector3(0.0, 0.0, -26.4),
	&"airlock_aside": Vector3(4.6, 0.0, -26.0),
	# Pointed at in the shot of house 41.
	&"bed": Vector3(13.45, 0.7, -34.4),
	&"socket": Vector3(14.43, 0.98, -35.85),
	&"message": Vector3(16.35, 0.96, -35.03),
}

## Where water runs, for AudioDirector.
var water: Vector3 = FOUNTAIN
## From 0, the sunset, to 1, the morning.
var daylight: float = 0.0
## Its groups: 0, the bees of house 41, and from 1 to 6 the ones of flowers_1 to flowers_6. What it does in a step of the
## story is up to the step: join(), target and enter().
var bees: BeeCloud = BeeCloud.new()
var creatures: PlazaLife = PlazaLife.new()

var _sky: ShaderMaterial
## Of all the levels, before this one changes it.
var _exposure: float = 1.0
var _lamps: Array[OmniLight3D] = []
## Of the beams of each sun.
var _beams: Array[ShaderMaterial] = []
## Going from one light to the other.
var _dawning: bool = false
var _things: Dictionary[String, Node3D] = {}
var _done: Array[StringName] = []
var _tween: Tween
var _marks: Array[MeshInstance3D] = []
var _home_light: Node3D
var _is_story: bool = false
var _old_drops: MultiMeshInstance3D
var _drops: MultiMeshInstance3D
## Who drips, where the last drop fell, how many have fallen, and the seconds since the place was made.
var _dripping: Node3D
var _last_drop: Vector3 = Vector3.INF
var _fallen: int = 0
var _clock: float = 0.0


func _ready() -> void:
	bounds = AABB(Vector3(-HALF_WIDTH, -1.0, -HALF_LENGTH), Vector3(HALF_WIDTH * 2.0, 15.0, HALF_LENGTH * 2.0))
	_add_model("plaza", 34.0, Vector3(0.0, 2.2, 0.0), Vector2(33.0, VAULT_HEIGHT))
	_exposure = look.environment.tonemap_exposure
	for at: Vector3 in [Vector3(-9.0, 10.5, -15.0), Vector3(9.0, 10.5, 0.0), Vector3(-9.0, 10.5, 15.0)] as Array[Vector3]:
		_lamps.append(look.add_lamp(at, LAMP_FIRST, LAMP_ENERGY.x, 34.0))
	add_child(_create_vault())
	_add_life()
	add_child(creatures)
	_add_floor_and_limits()
	_add_solids_of_model()
	_add_limit(Transform3D(Basis.IDENTITY, Vector3(0.0, TOP + 0.5, 0.0)), Vector3(bounds.size.x + 4.0, 1.0, bounds.size.z + 4.0))
	for title: String in STORY_THINGS + ([DOOR] as Array[String]):
		_things[title] = _model.find_child(title, true, false) as Node3D
	_add_bees()
	_add_home_light()
	_add_drops()
	_add_markers()
	_add_shots()
	set_daylight(0.0)
	set_story(false)
	apply_quality(SettingsData.Quality.MEDIUM)


func _process(delta: float) -> void:
	_clock += delta
	if _fallen > 0:
		(_drops.material_override as ShaderMaterial).set_shader_parameter(&"clock", _clock)
	if is_instance_valid(_dripping) and _flat(_dripping.global_position).distance_to(_flat(_last_drop)) > DROP_WAY:
		drip(_dripping.global_position)
	if _dawning:
		set_daylight(minf(daylight + delta / DAWN_TIME, 1.0))
		_dawning = daylight < 1.0


func apply_quality(quality: SettingsData.Quality) -> void:
	super(quality)
	creatures.visible = quality != SettingsData.Quality.LOW
	creatures.set_process(creatures.visible)


func be_alarmed(is_on: bool) -> void:
	creatures.is_alarmed = is_on


func feel(what: Feeling, at: Vector3, strength: float) -> void:
	creatures.feel(what, at, strength)


## The hour, from 0, the sunset, to 1, the morning: the screens, the light of everything and the lamps.
func set_daylight(value: float) -> void:
	daylight = value
	var day: float = smoothstep(0.0, 1.0, value)
	look.set_day(day)
	look.set_fill(FILL_FIRST.lerp(FILL_SECOND, day))
	_sky.set_shader_parameter(&"day", day)
	# One sun goes out before the other one comes: its shadows do not run over the floor.
	var is_morning: bool = day > 0.5
	look.key.look_at_from_position(SUN_SECOND if is_morning else SUN_FIRST, Vector3.ZERO)
	look.key.light_color = KEY_SECOND if is_morning else KEY_FIRST
	_key_energy = (KEY_ENERGY.y if is_morning else KEY_ENERGY.x) * smoothstep(0.0, 0.85, absf(day * 2.0 - 1.0))
	look.key.light_energy = _key_energy * _key_part()
	_beams[0].set_shader_parameter(&"color", BEAM_FIRST * smoothstep(0.5, 0.0, day))
	_beams[1].set_shader_parameter(&"color", BEAM_SECOND * smoothstep(0.5, 1.0, day))
	look.environment.tonemap_exposure = _exposure * lerpf(EXPOSURE.x, EXPOSURE.y, day)
	look.environment.fog_light_color = FOG_FIRST.lerp(FOG_SECOND, day)
	look.environment.background_color = look.environment.fog_light_color
	_show_old_drops()
	_light_lamps()


## What the sun and the flowers leave in the air.
func _add_life() -> void:
	for sun: Vector3 in [SUN_FIRST, SUN_SECOND] as Array[Vector3]:
		var out: Vector3 = sun.normalized()
		var turned: Basis = Basis(Quaternion(Vector3.UP, out)).scaled_local(Vector3(1.0, BEAM_LENGTH, 1.0))
		var beams: Array[Transform3D] = []
		for at: Vector2 in BEAMS:
			beams.append(Transform3D(turned, Vector3(at.x, 0.0, at.y) + out * BEAM_LENGTH))
		_beams.append(look.add_shafts(beams, Vector2(1.1, 1.8), BEAM_FIRST, true))
	look.life.add_dust(bounds, 120, POLLEN)


func _light_lamps() -> void:
	var day: float = smoothstep(0.0, 1.0, daylight)
	for lamp: OmniLight3D in _lamps:
		lamp.light_color = LAMP_FIRST.lerp(LAMP_SECOND, day)
		lamp.light_energy = lerpf(LAMP_ENERGY.x, LAMP_ENERGY.y, day) * _lamp_part()


func _shine() -> void:
	super()
	_light_lamps()


## At sunset or in the morning.
func vary(luck: float) -> void:
	set_daylight(roundf(luck))


func point(id: StringName) -> Vector3:
	return POINTS.get(id, Vector3.INF)


func set_story(is_on: bool) -> void:
	for title: String in STORY_THINGS:
		_things[title].visible = is_on
	_home_light.visible = is_on
	_is_story = is_on
	_show_old_drops()
	mark_flowers([])


## The beds of flowers that shine a little, because there is something to do there yet: from flowers_1 to flowers_6.
func mark_flowers(ids: Array[StringName]) -> void:
	for i: int in _marks.size():
		_marks[i].visible = StringName("flowers_%d" % (i + 1)) in ids


## Water falls from whoever it is while it walks, until it is called with null. Fresh drops are dark, and dry in some 20 s.
func set_dripping(who: Node3D) -> void:
	_dripping = who
	_last_drop = Vector3.INF if who == null else who.global_position


## A drop on the stones, now.
func drip(at: Vector3) -> void:
	_last_drop = at
	var own: float = fposmod(_fallen * 0.618, 1.0)
	var aside: Vector2 = Vector2.from_angle(own * TAU * 3.0) * 0.16
	_put_drop(_drops.multimesh, _fallen % DROPS, Vector2(at.x, at.z) + aside, lerpf(DROP_SIZE.x, DROP_SIZE.y, fposmod(own * 7.0, 1.0)), own)
	_fallen += 1
	_drops.visible = true
	dripped.emit(at)


func begin_act(act: StringName) -> void:
	_do(act, true)


func restore_acts(ids: Array[StringName]) -> void:
	for id: StringName in ids:
		_do(id, false)


func forget() -> void:
	_done.clear()
	if _tween != null:
		_tween.kill()
		_tween = null
	_dawning = false
	set_daylight(0.0)
	set_dripping(null)
	_drops.visible = false
	bees.reset(_bee_places())
	mark_flowers([])
	_things[DOOR].position = Vector3.ZERO
	_things[COVER].transform = Transform3D.IDENTITY


## An act of the story, or how it leaves the place, at once.
func _do(act: StringName, is_seen: bool) -> void:
	if act in _done:
		return
	_done.append(act)
	match act:
		&"uncover":
			_animate(_uncover, COVER_TIME, is_seen)
		&"open_41":
			_animate(_open, DOOR_TIME, is_seen)
			bees.move_group(0, HOME_OUT, not is_seen)
		&"dawn":
			_dawning = is_seen
			if not is_seen:
				set_daylight(1.0)
		&"bees_home":
			for group: int in FLOWER_BEDS.size() + 1:
				bees.join(group, not is_seen)
			bees.enter(HIVE_DOOR, not is_seen)
			mark_flowers([])


## what: a function of how much of it is done, from 0 to 1.
func _animate(what: Callable, time: float, is_seen: bool) -> void:
	if not is_seen:
		what.call(1.0)
		return
	_tween = create_tween()
	_tween.tween_method(what, 0.0, 1.0, time)


func _open(part: float) -> void:
	_things[DOOR].position = DOOR_WAY * smoothstep(0.0, 1.0, part)


## The blanket slips to one side and ends on the floor, in a heap.
func _uncover(part: float) -> void:
	var fall: float = part * part
	var at: Vector3 = SPEAKER.lerp(COVER_END, fall) + Vector3.UP * 0.5 * sin(part * PI) * (1.0 - part)
	var heap: Basis = Basis(Vector3.UP, 1.2 * part) * Basis(Vector3(0.5, 0.0, -0.86).normalized(), 0.5 * sin(part * PI)) \
			* Basis.from_scale(Vector3(1.0 + 0.7 * fall, 1.0 - 0.86 * fall, 1.0 + 0.7 * fall))
	_things[COVER].transform = Transform3D(heap, at) * Transform3D(Basis.IDENTITY, -SPEAKER)


## The screens, around everything. UV: along the arch and along the plaza, in metres.
func _create_vault() -> MeshInstance3D:
	var arch: PackedVector2Array = [Vector2(VAULT_WIDTH, -1.0)]
	for i: int in VAULT_SIDES + 1:
		var angle: float = PI * i / VAULT_SIDES
		arch.append(Vector2(VAULT_WIDTH * signf(cos(angle)) * pow(absf(cos(angle)), 0.62),
				VAULT_BEND + (VAULT_HEIGHT - VAULT_BEND) * pow(maxf(sin(angle), 0.0), 0.8)))
	arch.append(Vector2(-VAULT_WIDTH, -1.0))
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along: float = 0.0
	for i: int in arch.size() - 1:
		var a: Vector2 = arch[i]
		var b: Vector2 = arch[i + 1]
		var far: float = along + a.distance_to(b)
		for corner: Array in [[a, along, -1.0], [a, along, 1.0], [b, far, 1.0], [a, along, -1.0], [b, far, 1.0], [b, far, -1.0]]:
			var at: Vector2 = corner[0]
			var z: float = (corner[2] as float) * VAULT_LENGTH
			tool.set_uv(Vector2(corner[1] as float, z + VAULT_LENGTH))
			tool.add_vertex(Vector3(at.x, at.y, z))
		# The two ends.
		for z: float in [-VAULT_LENGTH, VAULT_LENGTH] as Array[float]:
			var corners: Array[Vector2] = [Vector2(0.0, -1.0), a, b]
			for at: Vector2 in corners:
				tool.set_uv(Vector2(at.x + VAULT_WIDTH, at.y + 1.0))
				tool.add_vertex(Vector3(at.x, at.y, z))
		along = far
	_sky = ShaderMaterial.new()
	_sky.shader = SKY_SHADER
	_sky.set_shader_parameter(&"clouds", CLOUDS)
	_sky.set_shader_parameter(&"sun_first", SUN_FIRST.normalized())
	_sky.set_shader_parameter(&"sun_second", SUN_SECOND.normalized())
	var vault: MeshInstance3D = MeshInstance3D.new()
	vault.name = "Vault"
	vault.mesh = tool.commit()
	vault.mesh.surface_set_material(0, _sky)
	vault.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vault.layers = Look.LAYER_ROOM
	return vault


static func _bee_places() -> PackedVector3Array:
	var places: PackedVector3Array = [HOME_WAIT]
	for bed: Vector3 in FLOWER_BEDS:
		places.append(bed)
	return places


func _add_bees() -> void:
	add_child(bees)
	for at: Vector3 in _bee_places():
		bees.add_group(HOME_BEES if at == HOME_WAIT else FLOWER_BEES, at)
	for bed: Vector3 in FLOWER_BEDS:
		var mark: MeshInstance3D = _create_glow(FLOWER_GLOW, FLOWER_LIGHT, 0.34)
		mark.position = Vector3(bed.x, 0.05, bed.z)
		mark.rotation.x = -PI / 2.0
		_marks.append(mark)


## The number of house 41 has its own light, and so has who goes there.
func _add_home_light() -> void:
	_home_light = _create_glow(Vector2(2.6, 2.6), Color(1.0, 0.74, 0.40), 0.5)
	_home_light.position = HOME_LIGHT
	# It is seen from the other end of the plaza: around its windows, and on the stones before it.
	var halo: MeshInstance3D = _create_glow(Vector2(14.0, 8.0), Color(1.0, 0.66, 0.30), 0.42)
	halo.reparent(_home_light, false)
	halo.position = Vector3(15.0, 1.9, -30.6) - HOME_LIGHT
	var pool: MeshInstance3D = _create_glow(Vector2(13.0, 10.0), Color(1.0, 0.62, 0.26), 0.52)
	pool.reparent(_home_light, false)
	pool.position = Vector3(15.0, 0.04, -28.4) - HOME_LIGHT
	pool.rotation.x = -PI / 2.0
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.74, 0.42)
	lamp.light_energy = 1.6
	lamp.omni_range = 7.0
	lamp.light_cull_mask = Look.LAYER_MOVING
	_home_light.add_child(lamp)


func _add_drops() -> void:
	_old_drops = _create_drops(OLD_DROPS.size(), Color(0.86, 0.87, 0.84), false)
	for i: int in OLD_DROPS.size():
		var own: float = fposmod(i * 0.618, 1.0)
		_put_drop(_old_drops.multimesh, i, OLD_DROPS[i], lerpf(OLD_SIZE.x, OLD_SIZE.y, own), own)
	_drops = _create_drops(DROPS, Color(0.05, 0.06, 0.08), true)
	_drops.visible = false


func _create_drops(amount: int, color: Color, is_fresh: bool) -> MultiMeshInstance3D:
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = DROPS_SHADER
	material.set_shader_parameter(&"color", color)
	material.set_shader_parameter(&"is_fresh", is_fresh)
	var items: MultiMesh = MultiMesh.new()
	items.transform_format = MultiMesh.TRANSFORM_3D
	items.use_custom_data = true
	items.mesh = quad
	items.instance_count = amount
	for i: int in amount:
		# None is seen until it falls.
		items.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.DOWN))
	items.custom_aabb = AABB(Vector3(-HALF_WIDTH, -0.1, -HALF_LENGTH), Vector3(HALF_WIDTH * 2.0, 0.2, HALF_LENGTH * 2.0))
	var drops: MultiMeshInstance3D = MultiMeshInstance3D.new()
	drops.multimesh = items
	drops.material_override = material
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.layers = Look.LAYER_ROOM
	add_child(drops)
	return drops


func _put_drop(items: MultiMesh, index: int, at: Vector2, radius: float, own: float) -> void:
	items.set_instance_transform(index, Transform3D(Basis(Vector3.UP, own * TAU).scaled(Vector3(radius, 1.0, radius)), Vector3(at.x, 0.012, at.y)))
	items.set_instance_custom_data(index, Color(_clock, own, 0.0))


## They come with the light, and only for whom the story is told.
func _show_old_drops() -> void:
	if _old_drops == null:
		return
	var part: float = smoothstep(0.55, 1.0, daylight)
	_old_drops.visible = _is_story and part > 0.0
	(_old_drops.material_override as ShaderMaterial).set_shader_parameter(&"strength", OLD_STRENGTH * part)


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _create_glow(size: Vector2, color: Color, strength: float) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = GLOW_SHADER
	material.set_shader_parameter(&"color", color)
	material.set_shader_parameter(&"strength", strength)
	quad.material = material
	var glow: MeshInstance3D = MeshInstance3D.new()
	glow.mesh = quad
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.layers = Look.LAYER_ROOM
	add_child(glow)
	return glow


func _add_markers() -> void:
	start = _add_marker(POINTS[&"plaza_start"], Vector3(0.0, 0.0, -30.0), "PlayerStart")
	# The enemies come out of the houses: at their doors, and at the ones of the station.
	_add_spawns([Vector2(0, -25), Vector2(-15, -25.5), Vector2(15, -25.5), Vector2(20.8, -10.9), Vector2(-20.8, 3.6), Vector2(-20.8, 26), Vector2(20.8, 25),
			Vector2(-20.8, 9.5), Vector2(20.8, 1.6), Vector2(-20.8, -25), Vector2(16, 25.5), Vector2(-16, 25.5), Vector2(-4.5, 4.5)],
			[Vector2(-1.2, 20.5), Vector2(2.5, 13), Vector2(-5, 11), Vector2(4, 9.5), Vector2(-7, 4), Vector2(6, 3), Vector2(-2, -5),
			Vector2(3, -10), Vector2(-6, -13), Vector2(0, -19), Vector2(11.5, -13.4), Vector2(20.5, -24), Vector2(-17, -13), Vector2(-20, -20), Vector2(18, -9),
			Vector2(18, 1), Vector2(19, 15), Vector2(21, 12), Vector2(13, 24), Vector2(-7, 25), Vector2(-14, 21), Vector2(-20, 9)])


func _add_shots() -> void:
	_add_shot(&"plaza_street_view", Vector3(-3.0, 3.6, 28.8), Vector3(2.0, 3.4, 0.0))
	_add_shot(&"plaza_speaker", Vector3(2.3, 1.9, 20.9), Vector3(4.6, 2.0, 18.6))
	_add_shot(&"plaza_light", Vector3(8.2, 2.3, -15.0), Vector3(14.6, 2.3, -31.0))
	_add_shot(&"house_41", Vector3(16.9, 1.75, -32.0), Vector3(14.73, 0.95, -35.4))
	_add_stand([&"plaza_street_view"] as Array[StringName], POINTS[&"plaza_start"], Vector3(0.0, 0.0, -30.0))
	_add_stand([&"plaza_speaker"] as Array[StringName], POINTS[&"blanket"], SPEAKER)
	_add_stand([&"house_41", &"plaza_light"] as Array[StringName], POINTS[&"door_41"], Vector3(15.0, 0.0, -35.0))
