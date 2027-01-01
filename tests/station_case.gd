@abstract
class_name StationCase
extends TestCase
## The whole game in the endless mode, in the first place or in the one that is asked for, with its generator: for the tests of the station.

const RECORD_PATH: String = "user://test_station_run_%d%s.cfg"
const SECRET: Array[StringName] = [&"plaza", &"beach"]

var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _endless: EndlessDirector
var _station: Station
var _hud: Hud
var _settings: SettingsData
var _heard: Array[String] = []
## The mass of each piece that the generator of the first place has taken.
var _fed: Array[float] = []


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _machine() -> Generator:
	return _station.generator


func _stand_there() -> void:
	var at: Vector3 = _machine().global_position
	var side: Vector3 = (Station.middle_of(_session.ground()) - at).normalized() * 1.9
	_player.teleport(at + Vector3(side.x, 0.1, side.z))


func _power() -> void:
	_station.grid.feed(_station.place, 1000.0)


## Somebody is there, and does nothing.
func _calm_enemy(_away: float = 0.0) -> Enemy:
	var enemy: Enemy = _session.spawn_enemy(&"drone", _session.ground().farthest(_player.global_position) + Vector3.UP * 3.0)
	enemy.set_physics_process(false)
	return enemy


func _load(kinds: Array[Debris.Kind]) -> void:
	var pieces: Array[Debris] = []
	for kind: Debris.Kind in kinds:
		var piece: Debris = Debris.create(kind)
		_session.spawner.add_child(piece)
		piece.global_position = _player.vortex_center()
		pieces.append(piece)
	_vortex.carry(pieces)


## Through the first door, or through another one.
func _cross(through: GoalMark = _endless.door) -> void:
	await _go_in(through)
	await _until(func() -> bool: return _endless.crossing == EndlessDirector.Crossing.NONE and _endless.door.visible, 900)
	await _ticks(2)


## From door to door, until it is that one.
func _cross_until(place: StringName) -> void:
	for i: int in EndlessDirector.PLACES.size():
		if _station.place != place:
			await _cross()


func _go_in(through: GoalMark) -> void:
	_session.is_harmless = true
	await _until(func() -> bool: return through.visible, 200)
	_player.teleport(through.position)
	await _until(func() -> bool:
		if _endless.crossing == EndlessDirector.Crossing.NONE:
			_player.teleport(through.position)
		return _endless.crossing != EndlessDirector.Crossing.NONE, 200)


## The game, still behind the loading screen.
func _open() -> void:
	_heard.clear()
	_fed.clear()
	_settings = Settings.data
	Settings.data = SettingsData.new()
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", RECORD_PATH % [OS.get_process_id(), "_story"])
	_main.set("station_path", RECORD_PATH % [OS.get_process_id(), "_memory"])
	_main.set("companion_path", RECORD_PATH % [OS.get_process_id(), "_companion"])
	_session = _main.get_node("World/GameSession")
	_session.record_path = RECORD_PATH % [OS.get_process_id(), ""]
	tree.root.add_child(_main)


func _setup(first: StringName = &"reactor") -> void:
	_open()
	while not _main.get("is_loaded"):
		await tree.process_frame
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_hud = _main.get_node("UI/Hud")
	_endless = _main.get("endless")
	_station = _endless.station
	for id: StringName in SECRET:
		(_main.get("campaign") as CampaignDirector).data.visit(id)
	_station.powered.connect(func(place: StringName) -> void: _heard.append("powered %s" % place))
	_station.unpowered.connect(func(place: StringName) -> void: _heard.append("unpowered %s" % place))
	_station.fed_piece.connect(func(_at: Vector3, charge: float) -> void:
		# With no other place that helps, it is of FULL.
		var before: float = _fed.reduce(func(sum: float, mass: float) -> float: return sum + mass, 0.0)
		_fed.append(roundf(charge * PowerGrid.FULL - before))
		_heard.append("fed %.2f" % charge))
	_station.arc_struck.connect(func(_from: Vector3, _to: Vector3) -> void: _heard.append("arc"))
	_station.pulsed.connect(func(_at: Vector3, _radius: float) -> void: _heard.append("pulse"))
	_station.delivered.connect(func(_at: Vector3) -> void: _heard.append("delivered"))
	if first != &"reactor":
		var its_own: Array[Dictionary] = _endless.places.filter(func(one: Dictionary) -> bool: return one["id"] == first)
		_endless.places = its_own + _endless.places.filter(func(one: Dictionary) -> bool: return one["id"] != first)
	_main.call("start_endless")
	_session.is_harmless = true
	await _until(func() -> bool: return not _station.place.is_empty(), 300)


func _teardown() -> void:
	tree.paused = false
	var paths: Array[String] = [_session.record_path, _main.get("campaign_path"), _main.get("station_path"),
			_main.get("companion_path")]
	_main.free()
	Engine.time_scale = 1.0
	Settings.data = _settings
	Settings.apply()
	Settings.set_process(false)
	for path: String in paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	await tree.process_frame


func _until(condition: Callable, most: int) -> void:
	for i: int in most:
		if condition.call():
			return
		await tree.physics_frame
	check(false, "it never happened")


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
