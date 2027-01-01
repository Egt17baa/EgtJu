extends "res://tools/gravity_shots.gd"
## Development aid: a place from the camera of the player, seen from several spots in a single run, and what each view costs.
## As gravity_shots.gd, res://tools/room_shots.tscn -- --out=DIR --level=ID|--step=ID --quality=... --tag=NAME and
##   --spots=x,z,yaw,pitch;...  where they are and look, in degrees  --wait=N  ticks at each one, 30 by default
##   --film=N  that many pictures from each spot, one each --every=TICKS  --enemies  three of them ahead, that do nothing
##   --event=wave|calm|blow|hurt  happens as the film begins  --bare  without the texts  --alone  nobody comes
##   --hour=0..1  of the plaza, from the sunset to the morning  --at-event=N  pictures of the film before it happens
##   --then=EVENT --at-then=N  the same, for what happens after it
##   --shots=ID,ID...  these framings of the story instead of the spots, as the cinema has them, without who is in them

const AHEAD: Dictionary[StringName, Vector2] = {&"walker": Vector2(-3.5, 11.0), &"drone": Vector2(1.5, 9.0), &"escort": Vector2(5.0, 13.0)}


## The secret places are open too.
func _enter_endless() -> void:
	for id: StringName in [&"plaza", &"beach"] as Array[StringName]:
		(_main.get("campaign") as CampaignDirector).data.visit(id)
	await super()


func _take_all() -> void:
	if _args.has("--bare"):
		(_main.get_node("UI") as CanvasLayer).hide()
	_session.is_harmless = true
	_session.director.set("_to_spawn", 0)
	_session.clear_enemies()
	if _args.has("--hour"):
		_session.arena.vary((_args["--hour"] as String).to_float())
	if _args.has("--alone"):
		_session.director = Nobody.new()
		(_main.get("campaign") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	if _args.has("--shots"):
		await _take_story((_args["--shots"] as String).split(","))
		return
	var spots: PackedStringArray = _args["--spots"].split(";")
	var films: int = (_args.get("--film", "1") as String).to_int()
	for i: int in spots.size():
		var spot: PackedFloat64Array = spots[i].split_floats(",")
		_player.teleport(Vector3(spot[0], 0.0, spot[1]))
		_player.look_yaw = deg_to_rad(spot[2])
		_player.look_pitch = deg_to_rad(spot[3])
		if _args.has("--enemies"):
			_bring()
		await _ticks((_args.get("--wait", "30") as String).to_int())
		for shot: int in films:
			for what: String in ["event", "then"] as Array[String]:
				if _args.has("--" + what) and shot == (_args.get("--at-" + what, "0") as String).to_int():
					_happen(_args["--" + what])
			await _save("%s_%d%s" % [_args.get("--tag", "room"), i, "_%03d" % shot if films > 1 else ""])
			print("    %d triangles" % RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			if films > 1:
				await _ticks((_args.get("--every", "30") as String).to_int())


func _take_story(ids: PackedStringArray) -> void:
	var level: Level = _session.arena as Level
	var eye: Camera3D = Camera3D.new()
	_session.add_child(eye)
	for id: StringName in ids:
		level.begin_shot(id, &"")
		eye.global_transform = level.shot(id)
		eye.make_current()
		await _ticks((_args.get("--wait", "30") as String).to_int())
		await _save("%s_%s" % [_args.get("--tag", "room"), id])
	level.end_shots()


func _bring() -> void:
	_session.clear_enemies()
	var ahead: Basis = Basis(Vector3.UP, _player.look_yaw)
	for kind: StringName in AHEAD:
		var at: Vector3 = _session.ground().nearest(_player.global_position + ahead * Vector3(AHEAD[kind].x, 0.0, -AHEAD[kind].y))
		var enemy: Enemy = _session.spawn_enemy(kind, Vector3(at.x, 2.6 if kind == &"drone" else 0.2, at.z))
		enemy.can_fire = false


## The place is told, and nobody else.
func _happen(what: String) -> void:
	var level: Level = _session.arena as Level
	var ahead: Vector3 = _player.global_position + Basis(Vector3.UP, _player.look_yaw) * Vector3(2.0, 0.0, -8.0)
	match what:
		"wave":
			(_main.get("gravity") as Node).process_mode = Node.PROCESS_MODE_DISABLED
			level.be_alarmed(true)
			level.feel(Level.Feeling.WAVE, ahead, 1.0)
		"calm":
			level.be_alarmed(false)
			level.feel(Level.Feeling.CALM, ahead, 1.0)
		"blow":
			level.feel(Level.Feeling.BLOW, ahead, 1.0)
		"hurt":
			level.feel(Level.Feeling.HURT, _player.global_position, 0.85)


## Who sends nobody, however long the film is.
class Nobody extends WaveDirector:
	func tick(_delta: float, _alive: int, _walkers: int = 0, _specials: Dictionary = {}) -> int:
		return 0
