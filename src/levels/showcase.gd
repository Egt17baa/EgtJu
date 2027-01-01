extends Node3D
## Development aid: a level with the characters in it, seen from fixed cameras. It is how
## the look of the game is judged and measured. Arguments, after --:
## --level=reactor|cargo_deck|dock|outside|hangar|yard|plaza|beach --quality=low|medium|high --shot=FILE.png --shot-after=SECONDS
## --cast=no leaves the room alone, to measure it; --cast=all brings one enemy of each kind and the Demoledor, and
## --cast=guardian, only the Guardian,
## and what to look at: --view=NUMBER, --at=X,Y,Z --to=X,Y,Z, or --framing=ID --ending=close|release
## for a shot of the story. --acts=ID,ID (or only --acts=) shows the place as the story has it once those have happened;
## --act=ID begins one.

const PROPS: PackedScene = preload("res://assets/polyhaven/debris.glb")
## In the reactor room. In the other levels, the player is at the start.
const PLAYER_AT: Vector3 = Vector3(0.0, 0.0, 17.0)
## Where the enemy shot is, from the player.
const SHOT_OFFSET: Vector3 = Vector3(3.6, 1.6, -4.4)
const FOV: float = 72.0

## Name in debris.glb, place and turn in degrees.
const LOOSE: Array[Array] = [
	["switchgear", Vector3(-4.2, 0.0, 8.6), 25.0], ["cabinet", Vector3(3.6, 0.0, 10.4), -20.0],
	["drum_blue", Vector3(-2.6, 0.0, 8.2), 0.0], ["drum_white", Vector3(5.6, 0.0, 9.0), 60.0],
	["generator", Vector3(6.4, 0.0, 13.6), 40.0], ["gas_bottle", Vector3(-6.2, 0.0, 12.6), 0.0],
	["drum_steel", Vector3(-6.7, 0.0, 12.2), 0.0], ["tote", Vector3(2.2, 0.0, 13.4), 15.0],
	["switchgear", Vector3(-9.0, 0.0, 14.2), 80.0], ["drum_steel", Vector3(9.4, 0.0, 9.8), -50.0],
	["drum_blue", Vector3(-3.4, 0.0, 13.2), -30.0], ["instrument", Vector3(4.6, 0.0, 15.4), 70.0],
]
const ROBOTS: Array[Vector3] = [Vector3(-3.2, 0.0, 4.6), Vector3(5.4, 0.0, 2.6), Vector3(12.5, 0.0, 9.5)]
## One of each, from the player: ahead is to -Z.
const EACH: Dictionary[StringName, Vector3] = {
	&"walker": Vector3(-4.6, 0.0, -11.5), &"hunter": Vector3(-2.2, 0.0, -7.5), &"escort": Vector3(5.6, 0.0, -11.0),
	&"drone": Vector3(3.2, 2.6, -8.5), &"sniper": Vector3(-6.4, 4.4, -13.0), &"miniboss": Vector3(0.8, 0.0, -16.5),
}
const GUARDIAN_AT: Vector3 = Vector3(0.0, 0.0, -17.0)
## Where each camera is and what it looks at. The first one is what CameraRig does with
## the player at PLAYER_AT, looking to the core.
const VIEWS: Dictionary[StringName, Array] = {
	&"beach": [
		[Vector3(1.35, 4.02, 15.42), Vector3(1.35, 3.8, 9.0)],
		[Vector3(-18.0, 3.2, 14.0), Vector3(10.0, 3.0, -12.0)],
		[Vector3(18.0, 3.4, -6.0), Vector3(-60.0, 9.0, 4.0)],
		[Vector3(0.0, 3.0, -16.0), Vector3(6.0, 3.0, 20.0)],
		[Vector3(3.0, 3.2, -36.0), Vector3(-3.0, 3.6, -60.0)],
		[Vector3(-14.0, 7.0, 47.0), Vector3(-58.0, 2.0, 30.0)],
		[Vector3(0.0, 34.0, 44.0), Vector3(-14.0, 0.0, -10.0)],
	],
	&"cargo_deck": [
		[Vector3(4.75, 4.02, 25.92), Vector3(4.75, 3.0, 19.5)],
		[Vector3(4.75, 3.6, 14.0), Vector3(9.0, 3.6, 7.6)],
		[Vector3(-7.0, 3.0, -20.0), Vector3(4.0, 3.5, 0.0)],
		[Vector3(10.0, 3.6, 2.0), Vector3(-10.0, 3.0, -8.0)],
		[Vector3(-2.0, 2.2, 8.0), Vector3(12.0, 4.6, -3.0)],
		[Vector3(3.0, 9.0, 25.0), Vector3(2.0, 2.0, -5.0)],
	],
	&"dock": [
		[Vector3(0.0, 3.0, 6.0), Vector3(0.0, 2.0, 0.0)],
	],
	&"hangar": [
		[Vector3(1.35, 4.02, 28.92), Vector3(1.35, 3.6, 22.5)],
		[Vector3(-3.0, 3.6, -16.0), Vector3(0.6, 4.4, -40.0)],
		[Vector3(-3.0, 3.2, -28.0), Vector3(3.0, 4.0, 10.0)],
		[Vector3(-19.0, 3.4, -4.0), Vector3(8.0, 3.6, -8.0)],
		[Vector3(18.0, 3.2, 12.0), Vector3(-12.0, 3.0, 4.0)],
		[Vector3(9.0, 2.6, -1.0), Vector3(-6.0, 3.6, -30.0)],
		[Vector3(0.0, 13.0, 30.0), Vector3(0.0, 2.0, -8.0)],
	],
	&"outside": [
		[Vector3(0.0, 3.0, 6.0), Vector3(0.0, 2.0, 0.0)],
	],
	&"yard": [
		[Vector3(1.1, 3.1, 20.6), Vector3(1.1, 3.4, 14.0)],
		[Vector3(-16.8, 7.0, 6.0), Vector3(4.0, 6.0, -4.0)],
		[Vector3(9.4, 9.0, -13.0), Vector3(-4.0, 5.0, 8.0)],
		[Vector3(-4.0, 2.6, -10.0), Vector3(3.0, 5.0, 14.0)],
		[Vector3(-9.0, 2.4, 14.0), Vector3(6.0, 6.5, -4.0)],
		[Vector3(9.0, 2.2, -4.0), Vector3(14.6, 3.4, -14.6)],
		[Vector3(0.0, 12.5, 18.0), Vector3(0.0, 3.0, -4.0)],
	],
	&"plaza": [
		[Vector3(1.1, 3.1, 28.9), Vector3(1.1, 2.7, 23.0)],
		[Vector3(-20.0, 3.1, 24.0), Vector3(8.0, 2.6, -10.0)],
		[Vector3(20.0, 3.1, -24.0), Vector3(-10.0, 2.6, 8.0)],
		[Vector3(5.0, 3.0, -20.0), Vector3(0.0, 2.6, -32.0)],
		[Vector3(6.0, 3.0, 8.0), Vector3(16.0, 1.4, -3.0)],
		[Vector3(-7.0, 2.6, 19.0), Vector3(-14.0, 2.2, 13.0)],
		[Vector3(0.0, 13.0, 30.0), Vector3(0.0, 1.0, -8.0)],
	],
	&"reactor": [
		[Vector3(1.35, 4.02, 23.42), Vector3(1.35, 3.0, 17.0)],
		[Vector3(-13.0, 3.0, 13.0), Vector3(8.0, 4.0, -8.0)],
		[Vector3(-1.0, 3.0, 4.0), Vector3(-14.0, 4.0, 24.0)],
		[Vector3(4.0, 1.6, 9.0), Vector3(5.6, 1.4, 2.6)],
		[Vector3(1.6, 1.5, 14.4), Vector3(-0.2, 1.05, 17.2)],
		[Vector3(0.0, 9.0, 27.0), Vector3(0.0, 5.0, -10.0)],
		[Vector3(1.35, 3.0, 23.4), Vector3(1.35, 3.6, 0.0)],
		[Vector3(-1.9, 0.5, 17.9), Vector3(0.0, 0.5, 17.0)],
		[Vector3(1.4, 0.8, 5.6), Vector3(5.4, 0.8, 2.6)],
	],
}

## By name, without the dashes. The command line is read over them.
var options: Dictionary[String, String] = {"level": "reactor", "view": "0", "quality": "medium", "shot": "",
		"shot-after": "1.5", "ending": "", "cast": "yes"}

var _level: Level
var _player_at: Vector3
var _player: Player


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var pair: PackedStringArray = arg.trim_prefix("--").split("=")
		if pair.size() == 2:
			options[pair[0]] = pair[1]
	var title: StringName = Place.resolve(StringName(options["level"]))
	_level = Place.create(title) as Level
	add_child(_level)
	_level.apply_quality((SettingsData.Quality[options["quality"].to_upper()]) as SettingsData.Quality)
	if options.has("acts"):
		_level.set_story(true)
		var acts: Array[StringName] = []
		for act: String in options["acts"].split(",", false):
			acts.append(StringName(act))
		_level.restore_acts(acts)
	if options.has("act"):
		_level.begin_act(StringName(options["act"]))
	var is_reactor: bool = title == &"reactor"
	_player_at = PLAYER_AT if is_reactor else _level.player_start().origin
	if options.has("player"):
		_player_at = _point(options["player"])
	var camera: Camera3D = Camera3D.new()
	camera.fov = FOV
	add_child(camera)
	if options.has("framing"):
		var id: StringName = StringName(options["framing"])
		camera.fov = Cutscene.FOV
		_level.begin_shot(id, StringName(options["ending"]))
		camera.global_transform = _level.shot(id)
		var stand: Transform3D = _level.stand(id)
		_add_player(stand if stand != Transform3D.IDENTITY else _level.player_start())
	else:
		_level.end_shots()
		if options["cast"] != "no":
			_add_cast(is_reactor)
		var view: Array = VIEWS[title][clampi(options["view"].to_int(), 0, VIEWS[title].size() - 1)]
		if options.has("at"):
			view = [_point(options["at"]), _point(options["to"])]
		camera.look_at_from_position(view[0] as Vector3, view[1] as Vector3)
	camera.make_current()
	if not options["shot"].is_empty():
		_shoot(options["shot"], options["shot-after"].to_float())


## Everybody, as in a combat.
func _add_cast(is_reactor: bool) -> void:
	var stands: Basis = Basis.IDENTITY if is_reactor else _level.player_start().basis
	_add_player(Transform3D(stands, _player_at))
	match options["cast"]:
		"all":
			for kind: StringName in EACH:
				_add_enemy(kind, _player_at + stands * EACH[kind])
		"guardian":
			_add_enemy(&"guardian", _player_at + stands * GUARDIAN_AT)
		_:
			var robots: Array[Vector3] = ROBOTS
			if not is_reactor:
				robots = []
				for marker: Marker3D in _level.enemy_spawns.slice(0, 3):
					robots.append(marker.position)
			for at: Vector3 in robots:
				_add_enemy(&"walker", at)
	var library: Node = PROPS.instantiate()
	for i: int in LOOSE.size() if is_reactor else _level.debris_spawns.size():
		var entry: Array = LOOSE[i % LOOSE.size()]
		var piece: MeshInstance3D = (library.get_node(entry[0] as String) as MeshInstance3D).duplicate()
		add_child(piece)
		piece.position = entry[1] if is_reactor else _level.debris_spawns[i].position
		piece.rotation.y = deg_to_rad(entry[2] as float)
		var size: Vector3 = piece.get_aabb().size
		piece.add_child(Look.contact_shadow(Vector2(size.x, size.z) * 1.5))
	library.free()
	_add_enemy_shot()


func _add_player(at: Transform3D) -> void:
	_player = Player.new()
	add_child(_player)
	_player.look_yaw = at.basis.get_euler().y
	_player.teleport(at.origin)


func _point(text: String) -> Vector3:
	var numbers: PackedFloat64Array = text.split_floats(",")
	return Vector3(numbers[0], numbers[1], numbers[2])


## The ones that fight, but they only stand there. at: of what is under them.
func _add_enemy(kind: StringName, at: Vector3) -> void:
	var enemy: Enemy
	match kind:
		&"walker":
			enemy = Walker.new()
			at.y = Walker.CENTER
		&"escort":
			enemy = Escort.new()
			at.y = Walker.CENTER
		&"miniboss":
			enemy = Miniboss.new()
			at.y = Miniboss.CENTER * Miniboss.SIZE
		&"hunter":
			enemy = Hunter.new()
			at.y = Hunter.CENTER
		&"sniper":
			enemy = Sniper.new()
		&"guardian":
			enemy = Guardian.new()
			(enemy as Guardian).post = at
		_:
			enemy = Drone.new()
	enemy.player = _player
	enemy.position = at
	add_child(enemy)
	if enemy is Guardian:
		(enemy as Guardian).stage(&"standing")
	enemy.set_physics_process(false)
	enemy.set_process(false)
	if enemy is Walker:
		_play(enemy, &"Idle-cycle")


## One in the air, stopped, to check that nothing hides it. It looks like Projectile.
func _add_enemy_shot() -> void:
	var projectile: Projectile = Projectile.create(_player_at + SHOT_OFFSET, -SHOT_OFFSET, null)
	projectile.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(projectile)


func _play(model: Node3D, title: StringName) -> void:
	var animator: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	animator.get_animation(title).loop_mode = Animation.LOOP_LINEAR
	animator.play(title)
	animator.advance(_head_start(model))


## So that they do not all move at once.
func _head_start(model: Node3D) -> float:
	return fposmod(model.position.x * 1.7, 3.0)


func _shoot(path: String, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	print("draw calls %d, triangles %d, video memory %.0f MB (textures %.0f)" % [
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			TriangleCount.in_frame(self),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0])
	var error: Error = get_viewport().get_texture().get_image().save_png(path)
	if error != OK:
		push_error("Could not save the screenshot to %s: %s" % [path, error_string(error)])
	AppExit.quit(get_tree(), 0 if error == OK else 1)
