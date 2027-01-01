extends Node
## Development aid: pictures of the living station at work, in the whole game and from the camera of the player.
## godot --path . --rendering-method mobile --fixed-fps 60 --resolution 1280x720 res://tools/station_shots.tscn --
##   --out=DIR  --level=reactor|cargo_deck|hangar|plaza|beach  --only=empty,feed,start,work,stop,away (each one leaves the place as it is: away, alone)
##   --quality=low|medium|high  --reduced  with fewer flashes  --touch  as on a phone  --tag=NAME  goes in the names

## How far from the machine the player is, how far to one side, and how many degrees the view is turned from it.
const NEAR: Vector3 = Vector3(1.9, 0.0, 0.0)
const FIGHT: Vector3 = Vector3(8.5, 2.0, 7.0)
## Where the enemies are, seen from the player: ahead, to the right and up.
const ENEMIES: Dictionary[StringName, Vector3] = {
	&"drone": Vector3(11.0, -1.5, 2.6), &"walker": Vector3(12.0, 4.5, 0.0), &"escort": Vector3(15.0, -5.5, 0.0),
}
## In ticks from the moment in which it happens, the pictures of the work of each system.
const WORK: Dictionary[StringName, Array] = {
	&"defence": [3, 10], &"supply": [12, 45, 70], &"weight": [60, 85], &"tide": [150, 300], &"repair": [100, 130], &"pulse": [6, 14, 26],
}

var _args: Dictionary[String, String] = {}
var _main: Node
var _session: GameSession
var _player: Player
var _endless: EndlessDirector
var _station: Station


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	seed(11)
	Settings.path = "user://station_shots_%d.cfg" % OS.get_process_id()
	Settings.data = SettingsData.new()
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	Settings.data.reduce_flashes = _args.has("--reduced")
	Settings.data.quality = SettingsData.Quality[(_args.get("--quality", "high") as String).to_upper()]
	Settings.apply()
	EndlessDirector.starts_anywhere = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for path: String in ["campaign_path", "station_path", "companion_path"]:
		_main.set(path, "user://station_shots_%d_%s.cfg" % [OS.get_process_id(), path])
	_session = _main.get_node("World/GameSession")
	_session.record_path = "user://station_shots_%d_record.cfg" % OS.get_process_id()
	_player = _main.get_node("World/Player")
	add_child(_main)
	_endless = _main.get("endless")
	_station = _endless.station
	while not _main.get("is_loaded"):
		await get_tree().process_frame
	# Many times faster than turning off the loop of the RenderingServer, which goes on drawing.
	get_viewport().disable_3d = true
	await _take_all()
	AppExit.quit(get_tree(), 0)


func _take_all() -> void:
	var level: StringName = StringName(_args.get("--level", "reactor") as String)
	for id: StringName in [&"plaza", &"beach"] as Array[StringName]:
		(_main.get("campaign") as CampaignDirector).data.visit(id)
	var its_own: Array[Dictionary] = _endless.places.filter(func(one: Dictionary) -> bool: return one["id"] == level)
	_endless.places = its_own + _endless.places.filter(func(one: Dictionary) -> bool: return one["id"] != level)
	_main.call("start_endless")
	_session.is_harmless = true
	while _station.place.is_empty() or _endless.crossing != EndlessDirector.Crossing.NONE:
		await get_tree().physics_frame
	_session.director.set("_to_spawn", 0)
	_session.clear_enemies()
	# The advice of the beginning is not what is looked at.
	await _ticks(60)
	var only: PackedStringArray = (_args.get("--only", "empty,feed,start,work,stop") as String).split(",")
	for moment: String in only:
		(_endless.get("_waiting") as Array).clear()
		(_main.get_node("UI/Hud") as Hud).announce("")
		await call("_show_" + moment)


func _show_empty() -> void:
	_stand(FIGHT)
	await _ticks(40)
	await _save("empty")


func _show_feed() -> void:
	_stand(NEAR)
	_station.grid.feed(_station.place, 40.0)
	_bring_enemies()
	_load([Debris.Kind.CAR, Debris.Kind.CARGO, Debris.Kind.BARREL, Debris.Kind.CRATE, Debris.Kind.SCRAP, Debris.Kind.BARREL])
	await _ticks(28)
	await _save("feed")


func _show_start() -> void:
	_stand(FIGHT)
	_bring_enemies()
	await _ticks(30)
	_station.grid.feed(_station.place, 1000.0)
	_station.set("_beat", 9.0)
	await _ticks(9)
	await _save("start_a")
	await _ticks(20)
	await _save("start_b")


func _show_work() -> void:
	_stand(FIGHT)
	_bring_enemies()
	_station.grid.feed(_station.place, 1000.0)
	_station.set("_beat", 9.0)
	await _ticks(130)
	_session.health.current = 55.0
	_station.set("_beat", 0.0)
	var before: int = 0
	for at: int in WORK[_station.system()] as Array[int]:
		await _ticks(at - before)
		before = at
		await _save("work_%d" % at)


func _show_stop() -> void:
	_stand(FIGHT)
	_bring_enemies()
	_station.grid.feed(_station.place, 1000.0)
	await _ticks(100)
	_station.grid.advance(_station.place, 44.0)
	await _ticks(10)
	await _save("ending")
	_station.grid.advance(_station.place, 9.0)
	await _ticks(22)
	await _save("stop")


## With a lot to give and the machine behind.
func _show_away() -> void:
	_stand(Vector3(11.0, 0.0, 150.0))
	_bring_enemies()
	_load([Debris.Kind.CAR, Debris.Kind.CARGO, Debris.Kind.BARREL, Debris.Kind.CARGO])
	await _ticks(30)
	await _save("away")


## how: see NEAR and FIGHT.
func _stand(how: Vector3) -> void:
	var machine: Vector3 = _station.generator.global_position
	var out: Vector3 = Station.middle_of(_session.ground()) - machine
	out = Vector3(out.x, 0.0, out.z).normalized()
	var at: Vector3 = machine + out * how.x + out.cross(Vector3.UP) * how.y
	if how.x > 3.0:
		at = _session.ground().nearest(at)
	_player.teleport(Vector3(at.x, _session.arena.floor_height(at) + 0.05, at.z))
	_player.look_yaw = Assist.angles_to(at, machine).x + deg_to_rad(how.z)
	_player.look_pitch = Player.START_PITCH


func _bring_enemies() -> void:
	_session.clear_enemies()
	var ahead: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, _player.look_yaw)
	for kind: StringName in ENEMIES:
		var where: Vector3 = ENEMIES[kind]
		var at: Vector3 = _player.global_position + ahead * where.x + ahead.cross(Vector3.UP) * where.y
		at = _session.ground().nearest(at)
		var enemy: Enemy = _session.spawn_enemy(kind, Vector3(at.x, where.z if where.z > 0.0 else _session.arena.floor_height(at) + 1.0, at.z))
		enemy.health = 100000.0
		enemy.max_health = 100000.0
		enemy.can_fire = false


func _load(kinds: Array[Debris.Kind]) -> void:
	var vortex: Vortex = _session.vortex
	vortex.release_all()
	var pieces: Array[Debris] = []
	for kind: Debris.Kind in kinds:
		var piece: Debris = Debris.create(kind)
		_session.spawner.add_child(piece)
		piece.global_position = _player.vortex_center()
		pieces.append(piece)
	vortex.carry(pieces)


func _save(title: String) -> void:
	get_tree().paused = false
	# Nothing moves while it is drawn.
	var world: Node = _main.get_node("World")
	world.process_mode = Node.PROCESS_MODE_DISABLED
	get_viewport().disable_3d = false
	for i: int in 2:
		await RenderingServer.frame_post_draw
	var path: String = "%s/%s%s_%s.png" % [_args["--out"], _station.place, _args.get("--tag", ""), title]
	DirAccess.make_dir_recursive_absolute(_args["--out"])
	get_viewport().get_texture().get_image().save_png(path)
	print("%s: %d draws, at %d s" % [path.get_file(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), Time.get_ticks_msec() / 1000.0])
	get_viewport().disable_3d = true
	world.process_mode = Node.PROCESS_MODE_INHERIT


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
	await get_tree().process_frame
