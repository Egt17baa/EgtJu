class_name Outside
extends Level
## What the endings show out of the levels: a cabin with a window, which is the one of the
## capsule and the one of the ship, and the station seen from space, at STATION. Nobody
## plays here: there is nothing to lift nor place for enemies.
## tools/assetlib/outside.py places and lights what is seen; the measures here follow it.

const HALF: Vector3 = Vector3(4.0, 3.15, 2.0)
const STATION: Vector3 = Vector3(0.0, 0.0, 300.0)
## The station is a model at this scale, and what flies around it too.
const STATION_SCALE: float = 0.3
## Far from everything, for the ship alone.
const ROUTE: Vector3 = Vector3(0.0, 60.0, -200.0)
const STARLIGHT: Color = Color(0.75, 0.86, 1.0)
## The other seat, as in tools/assetlib/outside.py, and what goes in it, from there.
const SEAT: Vector3 = Vector3(0.95, 0.0, -0.90)
const SEAT_TURN: float = -112.0
const SPEAKER_AT: Vector3 = Vector3(0.0, 0.70, 0.10)
const DOME: float = 900.0
## Angle that the black hole takes from here, in radians, and in the shots that go near it.
const HOLE_SIZE: float = 0.036
const HOLE_SIZES: Dictionary[StringName, float] = {&"station_falls": 0.075, &"black_hole_close": 0.085}
## It fills the screen there.
const HOLE_CLOSE_BRIGHTNESS: float = 0.85

var _sky: ShaderMaterial = SpaceSky.create_material()
## Who goes in the other seat, if someone was given it.
var _speaker: MeshInstance3D = MeshInstance3D.new()
var _life: OutsideLife


func _ready() -> void:
	bounds = AABB(Vector3(-HALF.x + 0.5, -1.0, -HALF.z + 0.5), Vector3(HALF.x * 2.0 - 1.0, 4.0, HALF.z * 2.0 - 1.0))
	_add_model("outside", 6.0, Vector3(0.5, 1.6, 0.0), Vector2(3.6, HALF.y))
	look.key.look_at_from_position(Vector3(SpaceSky.HOLE.x, 0.7, SpaceSky.HOLE.z), Vector3.ZERO)
	look.key.light_color = Color(1.0, 0.9, 0.75)
	look.key.light_energy = 1.4
	look.add_lamp(Vector3(-1.0, 2.8, 0.0), Color(1.0, 0.95, 0.88), 1.6, 9.0)
	# There is no air out here.
	look.environment.fog_enabled = false
	look.environment.volumetric_fog_density = 0.0
	add_child(SpaceSky.create_dome(DOME, _sky))
	_speaker.name = "speaker_seat"
	_speaker.mesh = preload("res://assets/vortice/props/speaker.res")
	_speaker.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(SEAT_TURN)), SEAT) * Transform3D(Basis.IDENTITY, SPEAKER_AT)
	_speaker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_speaker)
	_speaker.hide()
	_life = OutsideLife.new(_model)
	add_child(_life)
	_add_floor_and_limits()
	start = _add_marker(Vector3(1.9, 0.0, 0.0), Vector3(4.0, 0.0, -1.5), "PlayerStart")
	_add_shots()
	apply_quality(SettingsData.Quality.MEDIUM)


func apply_quality(quality: SettingsData.Quality) -> void:
	super(quality)
	_life.set_quality(quality)


## There is no point for anything.
func random_point(_rng: RandomNumberGenerator, _margin: float, _clearance: float = OBSTACLE_CLEARANCE) -> Vector3:
	return Vector3.INF


func begin_shot(id: StringName, ending: StringName) -> void:
	super(id, ending)
	_sky.set_shader_parameter(&"hole_size", HOLE_SIZES.get(id, HOLE_SIZE))
	_sky.set_shader_parameter(&"brightness", HOLE_CLOSE_BRIGHTNESS if id == &"black_hole_close" else 1.0)


func restore_acts(ids: Array[StringName]) -> void:
	_speaker.visible = &"speaker_on_seat" in ids


func begin_act(act: StringName) -> void:
	if act == &"speaker_on_seat":
		_speaker.show()


func forget() -> void:
	restore_acts([])


func _add_shots() -> void:
	_add_cabin_shots()
	_add_space_shots()


func _add_cabin_shots() -> void:
	var feet: Vector3 = start.position
	var out: Vector3 = -start.basis.z
	var side: Vector3 = out.cross(Vector3.UP)
	_add_stand([&"glove_glow", &"capsule_vega", &"capsule_waves", &"vega_back", &"ship_vega"], feet, feet + out)
	_add_shot(&"glove_glow", feet + out * 1.3 + side * 0.9 + Vector3.UP * 1.15, feet + side * 0.2 + Vector3.UP * 1.05)
	_add_shot(&"capsule_vega", feet + out * 1.5 + side * 0.3 + Vector3.UP * 1.5, feet + Vector3.UP * 1.35)
	_add_shot(&"capsule_waves", feet - out * 2.5 + side * 0.9 + Vector3.UP * 1.5, feet + out * 2.0 + Vector3.UP * 1.7)
	_add_shot(&"vega_back", feet - out * 2.2 - side * 0.7 + Vector3.UP * 1.8, feet + out * 2.0 + Vector3.UP * 1.6)
	_add_shot(&"ship_vega", Vector3(-2.6, 1.7, 1.2), Vector3(3.6, 1.5, -0.8))
	_add_extra(Vessels.create_ship(Transform3D(Basis.looking_at(Vector3(-0.5, 0.0, 1.0)), Vector3(40.0, 3.0, -12.0)), 1.0),
			[&"capsule_waves"])
	look.add_lamp(Vector3(26.0, 6.0, -8.0), STARLIGHT, 5.0, 40.0)


func _add_space_shots() -> void:
	var out: Vector3 = SpaceSky.HOLE.normalized()
	var side: Vector3 = out.cross(Vector3.UP).normalized()
	var up: Vector3 = side.cross(out)
	_add_shot(&"station_lights", STATION - out * 62.0 + side * 26.0 + up * 16.0, STATION + side * 4.0)
	_add_shot(&"ship_approaches", STATION - out * 86.0 - side * 12.0 + up * 6.0, STATION - side * 2.0 + up * 3.0)
	_add_shot(&"capsule_leaves", STATION - out * 66.0 + side * 8.0 - up * 9.0, STATION - side * 6.0 - up * 2.0)
	_add_shot(&"station_falls", STATION - out * 150.0 + side * 10.0 + up * 24.0, STATION + up * 6.0)
	_add_shot(&"black_hole_close", ROUTE, ROUTE + out * 10.0)
	_add_shot(&"rescue_ship", ROUTE - out * 24.0 - side * 9.0 + up * 3.0, ROUTE - side * 1.0 + up * 1.0)

	var to_station: Vector3 = STATION - out * 66.0 - side * 17.0 + up * 5.0
	var arriving: Vessels = Vessels.create_ship(Transform3D(Basis.looking_at(STATION - to_station), to_station), 1.4)
	arriving.scale = Vector3.ONE * STATION_SCALE
	_add_extra(arriving, [&"ship_approaches"])
	var away: Vector3 = STATION - out * 50.0 - side * 2.0 - up * 7.0
	var leaving: Vessels = Vessels.create_capsule(
			Transform3D(Basis.looking_at(-out * 1.0 - side * 0.9 + up * 0.1), away), 3.5)
	leaving.scale = Vector3.ONE * STATION_SCALE
	_add_extra(leaving, [&"capsule_leaves"])
	# What faces us is in the shadow: this is the light of the stars and of the station.
	for at: Vector3 in [ROUTE - out * 16.0 + up * 8.0, STATION - out * 84.0 + up * 6.0, away - out * 12.0 + up * 4.0] as Array[Vector3]:
		look.add_lamp(at, STARLIGHT, 5.0, 60.0)
	_add_extra(Vessels.create_ship(Transform3D(Basis.looking_at(-side * 1.0 - out * 0.75), ROUTE), 0.8), [&"rescue_ship"])
