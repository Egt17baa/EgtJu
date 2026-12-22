extends Node3D
## Development aid: the reactor room with the characters in it, seen from fixed cameras.
## It is how the look of the game is judged and measured. Arguments, after --:
## --shot=FILE.png --shot-after=SECONDS --view=0..8, or --framing=ID for a shot of the story --quality=low|medium|high

const PLAYER: PackedScene = preload("res://assets/godot_tps_demo/player.glb")
const ROBOT: PackedScene = preload("res://assets/godot_tps_demo/red_robot.glb")
const PROPS: PackedScene = preload("res://assets/godot_tps_demo/props.glb")
## The model of the player is bigger than a person.
const PLAYER_SCALE: float = 0.8
const PLAYER_AT: Vector3 = Vector3(0.0, 0.0, 17.0)
const SHOT_AT: Vector3 = Vector3(3.6, 1.6, 12.6)
const FOV: float = 72.0

## Name in props.glb, place and turn in degrees.
const LOOSE: Array[Array] = [
	["crate_dark", Vector3(-4.2, 0.0, 8.6), 25.0], ["crate_blue", Vector3(3.6, 0.0, 10.4), -20.0],
	["barrel_blue", Vector3(-2.6, 0.0, 8.2), 0.0], ["barrel_green", Vector3(5.6, 0.0, 9.0), 60.0],
	["crate_green", Vector3(6.4, 0.0, 13.6), 40.0], ["tank_orange", Vector3(-6.2, 0.0, 12.6), 0.0],
	["tank_gray", Vector3(-6.7, 0.0, 12.2), 0.0], ["case_yellow", Vector3(2.2, 0.0, 13.4), 15.0],
	["crate_dark", Vector3(-9.0, 0.0, 14.2), 80.0], ["tank_gray", Vector3(9.4, 0.0, 9.8), -50.0],
	["barrel_blue", Vector3(-3.4, 0.0, 13.2), -30.0], ["case_white", Vector3(4.6, 0.0, 15.4), 70.0],
]
const ROBOTS: Array[Vector3] = [Vector3(-3.2, 0.0, 4.6), Vector3(5.4, 0.0, 2.6), Vector3(12.5, 0.0, 9.5)]
## Where each camera is and what it looks at. The first one is what CameraRig does with
## the player at PLAYER_AT, looking to the core.
const VIEWS: Array[Array] = [
	[Vector3(1.35, 4.02, 23.42), Vector3(1.35, 3.0, 17.0)],
	[Vector3(-13.0, 3.0, 13.0), Vector3(8.0, 4.0, -8.0)],
	[Vector3(-1.0, 3.0, 4.0), Vector3(-14.0, 4.0, 24.0)],
	[Vector3(4.0, 1.6, 9.0), Vector3(5.6, 1.4, 2.6)],
	[Vector3(1.6, 1.5, 14.4), Vector3(-0.2, 1.05, 17.2)],
	[Vector3(0.0, 9.0, 27.0), Vector3(0.0, 5.0, -10.0)],
	[Vector3(1.35, 3.0, 23.4), Vector3(1.35, 3.6, 0.0)],
	[Vector3(-1.9, 0.5, 17.9), Vector3(0.0, 0.5, 17.0)],
	[Vector3(1.4, 0.8, 5.6), Vector3(5.4, 0.8, 2.6)],
]

var _level: Reactor = Reactor.new()


func _ready() -> void:
	add_child(_level)
	var options: Dictionary[String, String] = {"view": "0", "quality": "medium", "shot": "", "shot-after": "1.5"}
	for arg: String in OS.get_cmdline_user_args():
		var pair: PackedStringArray = arg.trim_prefix("--").split("=")
		if pair.size() == 2:
			options[pair[0]] = pair[1]
	_level.apply_quality(StringName(options["quality"]))
	_add_player()
	for at: Vector3 in ROBOTS:
		_add_robot(at)
	var library: Node = PROPS.instantiate()
	for entry: Array in LOOSE:
		var piece: MeshInstance3D = (library.get_node(entry[0] as String) as MeshInstance3D).duplicate()
		add_child(piece)
		piece.position = entry[1]
		piece.rotation.y = deg_to_rad(entry[2] as float)
		var size: Vector3 = piece.get_aabb().size
		piece.add_child(Look.contact_shadow(Vector2(size.x, size.z) * 1.5))
	library.free()
	_add_enemy_shot()
	var camera: Camera3D = Camera3D.new()
	camera.fov = FOV
	add_child(camera)
	var view: Array = VIEWS[clampi(options["view"].to_int(), 0, VIEWS.size() - 1)]
	camera.look_at_from_position(view[0] as Vector3, view[1] as Vector3)
	if options.has("framing"):
		camera.global_transform = _level.shot(StringName(options["framing"]))
	camera.make_current()
	if not options["shot"].is_empty():
		_shoot(options["shot"], options["shot-after"].to_float())


func _add_player() -> void:
	var player: Node3D = PLAYER.instantiate()
	add_child(player)
	player.position = PLAYER_AT
	player.scale = Vector3.ONE * PLAYER_SCALE
	# The model looks at +Z.
	player.rotation.y = PI
	player.add_child(Look.contact_shadow(Vector2.ONE * 1.5))
	_play(player, &"Idle-cycle")


func _add_robot(at: Vector3) -> void:
	var robot: Node3D = ROBOT.instantiate()
	add_child(robot)
	robot.look_at_from_position(at, PLAYER_AT, Vector3.UP, true)
	robot.add_child(Look.contact_shadow(Vector2(3.6, 3.0)))
	_play(robot, &"Idle-cycle")


## One in the air, stopped, to check that nothing hides it. It looks like Projectile.
func _add_enemy_shot() -> void:
	var projectile: Projectile = Projectile.create(SHOT_AT, PLAYER_AT - SHOT_AT, null)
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
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0])
	var error: Error = get_viewport().get_texture().get_image().save_png(path)
	if error != OK:
		push_error("Could not save the screenshot to %s: %s" % [path, error_string(error)])
	AppExit.quit(get_tree(), 0 if error == OK else 1)
