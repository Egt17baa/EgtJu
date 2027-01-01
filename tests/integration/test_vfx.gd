extends TestCase

const RECORD_PATH: String = "user://test_vfx_record.cfg"
const SETTINGS_PATH: String = "user://test_vfx_settings.cfg"

var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _rig: CameraRig
var _vfx: VfxDirector
var _settings_path: String
var _settings_data: SettingsData


func test_a_pause_while_loading_does_not_leave_the_screen_black() -> void:
	await _setup(false)
	_session.set_paused(true)
	check(not _vfx.is_warm, "still loading")
	await _frames(40)
	check(_vfx.is_warm, "it goes on during the pause")
	for screen: Node in _vfx.find_children("*", "ColorRect", true, false):
		check(not (screen as ColorRect).is_visible_in_tree(), "nothing covers the menu")
	_teardown()


func test_everything_is_drawn_while_loading() -> void:
	await _setup(false)
	for frame: int in 3:
		check(not _vfx.is_warm, "still loading")
		for part: String in ["_core", "_threads", "_swirl", "_streams", "_light"] as Array[String]:
			check((_vfx.black_hole.get(part) as Node3D).is_visible_in_tree(), "frame %d: %s" % [frame, part])
		for pool: EffectPool in _vfx.call("_pools") as Array[EffectPool]:
			check(pool.playing() > 0, "frame %d: every kind of effect" % frame)
		var nexos: Array[Node] = _vfx.find_children("*", "NexoModel", true, false)
		check(nexos.size() == 1 and (nexos[0] as NexoModel).pointer.is_visible_in_tree(), "frame %d: Nexo, and what it points with" % frame)
		for pile: Wreckage.Pile in (_vfx.wreckage.get("_piles") as Dictionary).values():
			check(pile.node.is_visible_in_tree() and pile.used > 0, "frame %d: one of each thing that is left on the floor" % frame)
		await _frames(1)
	_teardown()


func test_the_game_waits_for_the_loading_screen() -> void:
	await _setup(false)
	var waves: Array[int] = []
	_session.wave_started.connect(func(n: int) -> void: waves.append(n))
	_session.set_physics_process(true)
	_main.set_physics_process(true)
	var cover: WarmUpCover = _vfx.find_children("*", "WarmUpCover", true, false)[0]
	check(tree.root.disable_3d, "only the text at first")
	check_eq(cover.find_children("*", "TitleLogo", true, false).size(), 1, "with the title of the menu")
	_action(&"move_forward", true)
	for i: int in 60:
		if not cover.visible:
			break
		check_eq(_session.enemies.size() + waves.size(), 0, "no enemies yet")
		check_eq(_player.velocity, Vector3.ZERO, "nor moves")
		await _frames(1)
	check(not cover.visible and not tree.root.disable_3d, "it ends")
	check((_main.get("menu") as MainMenu).visible, "on the main menu")
	check_eq(waves.size(), 0, "nothing starts by itself")
	_main.call("start_endless")
	check_eq(waves, [1] as Array[int])
	await _ticks(10)
	check_eq(_player.velocity, Vector3.ZERO, "what was held before does not count")
	_action(&"move_forward", false)
	await _until_drone()
	check_eq(_session.enemies.size(), 1, "and the game starts")
	_teardown()


func test_a_flash_does_not_stay_during_a_pause() -> void:
	await _setup()
	_vortex.overloaded.emit(_player.vortex_center())
	check((_vfx.get("_flash") as ColorRect).visible, "a flash")
	_session.set_paused(true)
	check(not (_vfx.get("_flash") as ColorRect).visible, "not over the menu")
	_teardown()


func test_the_sound_never_goes_over_the_top() -> void:
	var limiters: int = 0
	for i: int in AudioServer.get_bus_effect_count(0):
		var limiter: AudioEffectHardLimiter = AudioServer.get_bus_effect(0, i) as AudioEffectHardLimiter
		if limiter != null and AudioServer.is_bus_effect_enabled(0, i):
			limiters += 1
			check(limiter.ceiling_db < 0.0, "below full scale")
	check_eq(limiters, 1, "one, however many games have started")


## The engine can crash if the volume of what is playing changes on every frame.
func test_the_loops_leave_their_volume_alone_once_settled() -> void:
	await _setup()
	var audio: AudioDirector = _main.get_node("World/Audio")
	var ambient: AudioStreamPlayer = audio.get("_ambient")
	var hum: AudioStreamPlayer = audio.charge.get("_bed")
	await _frames(300)
	var wanted: float = (audio.get("_air") as Vector3).x
	check_near(ambient.volume_db, wanted, 0.21, "the fade gets to its end")
	check(not hum.playing, "nothing to hold")
	ambient.volume_db = wanted - 0.05
	hum.volume_db = AudioMix.SILENCE_DB + 0.05
	var before: Vector2 = Vector2(ambient.volume_db, hum.volume_db)
	await _frames(30)
	check_eq(Vector2(ambient.volume_db, hum.volume_db), before, "too little to write it")
	_player.intent.absorb = true
	await _frames(180)
	check(hum.playing and hum.volume_db > AudioMix.SILENCE_DB + 10.0, "and the hum rises")
	_teardown()


func test_a_free_voice_comes_before_the_oldest() -> void:
	await _setup()
	var audio: AudioDirector = _main.get_node("World/Audio")
	var start: int = Time.get_ticks_msec()
	while not SoundBank.is_complete() and Time.get_ticks_msec() - start < 20000:
		await _frames(1)
	check(SoundBank.is_complete(), "every sound is ready")
	audio.stop_all()
	var voices: Array[AudioStreamPlayer3D] = []
	voices.assign(audio.get("_voices") as Array)
	for i: int in AudioDirector.VOICES:
		_play(audio, &"burst")
	for i: int in range(1, AudioDirector.VOICES):
		voices[i].stop()
	_play(audio, &"absorb")
	check_eq(voices[0].stream, SoundBank.sound(&"burst"), "the long one goes on")
	for i: int in AudioDirector.VOICES - 2:
		_play(audio, &"burst")
	_play(audio, &"hurt")
	check_eq(voices[0].stream, SoundBank.sound(&"hurt"), "then, the oldest one")
	_teardown()


func test_restarting_in_slow_motion() -> void:
	await _setup()
	_kill_last()
	check_eq(Engine.time_scale, 0.25)
	_session.restart()
	check_eq(Engine.time_scale, 1.0)
	await _ticks(5)
	check_eq(Engine.time_scale, 1.0, "and it stays there")
	_kill_last()
	_session.set_paused(true)
	_session.restart()
	check_eq(Engine.time_scale, 1.0, "also from the pause")
	_teardown()


func test_slow_motion_lasts_real_time_and_survives_a_pause() -> void:
	await _setup()
	_kill_last()
	await _frames(20)
	check_eq(Engine.time_scale, 0.25)
	_session.set_paused(true)
	check_eq(Engine.time_scale, 1.0, "the menu is not slow")
	await _frames(60)
	_session.set_paused(false)
	check_eq(Engine.time_scale, 0.25, "goes on where it was")
	await _frames(14)
	check_eq(Engine.time_scale, 0.25)
	await _frames(14)
	check_eq(Engine.time_scale, 1.0)
	_teardown()


func test_dying_and_leaving_in_slow_motion() -> void:
	await _setup()
	_kill_last()
	_session.call("_hurt", 200.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
	await _frames(70)
	check_eq(Engine.time_scale, 1.0)
	check(not _body().visible, "the hole took the player")
	_session.restart()
	check(_body().visible, "back again")
	check_near(_body().scale.y, 1.0)
	_kill_last()
	_teardown()
	check_eq(Engine.time_scale, 1.0, "the scene was freed")


## Its dark edge is outside: what burns still ends where the red does.
func test_a_red_circle_is_as_large_as_what_it_burns() -> void:
	var mesh: PlaneMesh = StrikeZone.circle() as PlaneMesh
	var grown: float = (mesh.material as ShaderMaterial).get_shader_parameter(&"grown")
	check(grown > 1.05, "there is an edge")
	check_near(mesh.size.x / 2.0 / grown, 1.0, 0.001, "around a circle of radius 1")


func test_reduced_flashes() -> void:
	await _setup()
	_vfx.shake.set("_trauma", 1.0)
	_vfx.shake.set("_time", 3.3)
	var full: float = _vfx.shake.offset().length()
	Settings.data.reduce_flashes = true
	Settings.apply()
	check(full > 0.0, "it shakes")
	check(Shockwave.soft and _vfx.black_hole.is_soft, "dimmer waves and swirl")
	check_eq(_vfx.shake.offset(), Vector3.ZERO, "it does not shake")
	_kill_last()
	_vortex.overloaded.emit(_player.vortex_center())
	for i: int in 3:
		check_eq(_vfx.bolts.playing(), 0, "no lightning")
		check(not (_vfx.get("_flash") as ColorRect).visible, "no flash")
		await _frames(1)
	Settings.data.reduce_flashes = false
	Settings.apply()
	check(not Shockwave.soft and not _vfx.black_hole.is_soft, "as bright as before")
	_vfx.set("_burst_rest", 0.0)
	_vortex.overloaded.emit(_player.vortex_center())
	check(_vfx.bolts.playing() > 0, "with lightning")
	check((_vfx.get("_flash") as ColorRect).visible, "with a flash")
	check((_vfx.get("_flash") as ColorRect).color.a < VfxDirector.FLASH_SMALL + 0.001, "a small one: its wave already takes much of the screen")
	_teardown()


func test_a_blow_turns_the_edges_of_the_screen_red() -> void:
	await _setup()
	var edge: ColorRect = _vfx.get("_hurt_edge")
	var reduced: bool = Settings.data.reduce_flashes
	var peaks: Array[float] = []
	for soft: bool in [false, true] as Array[bool]:
		Settings.data.reduce_flashes = soft
		_vfx.call("_on_player_hurt", 20.0)
		var peak: float = 0.0
		for i: int in 40:
			await _frames(1)
			if edge.visible:
				peak = maxf(peak, (edge.material as ShaderMaterial).get_shader_parameter(&"strength") as float)
		peaks.append(peak)
		check(not edge.visible, "it goes")
	check(peaks[0] > 0.3 and peaks[0] < 0.55, "it is seen, got %.2f" % peaks[0])
	check(peaks[1] > 0.03 and peaks[1] < peaks[0] * 0.3, "softer with reduced flashes, got %.2f" % peaks[1])
	Settings.data.reduce_flashes = reduced
	_teardown()


## However many blows, and without staying over the pause menu.
func test_the_red_edges_neither_flicker_nor_stay() -> void:
	await _setup()
	var edge: ColorRect = _vfx.get("_hurt_edge")
	var material: ShaderMaterial = edge.material
	var rises: int = 0
	var last: float = 0.0
	# The one that does not slow time down.
	_session.hurt_cause = GameSession.HurtCause.OVERLOAD
	for frame: int in 120:
		_vfx.call("_on_player_hurt", 5.0)
		await _frames(1)
		var now: float = material.get_shader_parameter(&"strength") if edge.visible else 0.0
		rises += int(now > last + 0.05)
		last = now
	check(rises >= 3 and rises <= 5, "two a second at most, got %d in 2 s" % rises)
	await _frames(40)
	_vfx.call("_on_player_hurt", 5.0)
	await _frames(2)
	check(edge.visible, "it is there")
	_vfx.notification(Node.NOTIFICATION_PAUSED)
	check(not edge.visible, "not over the pause menu")
	await _frames(1)
	check(not edge.visible, "nor after it")
	_teardown()


## Not even over a white view it covers more of the screen than a flash may.
func test_the_red_edges_are_a_small_part_of_the_screen() -> void:
	await _setup()
	var material: ShaderMaterial = (_vfx.get("_hurt_edge") as ColorRect).material
	var reduced: bool = Settings.data.reduce_flashes
	for soft: bool in [false, true] as Array[bool]:
		Settings.data.reduce_flashes = soft
		_vfx.call("_on_player_hurt", 5.0)
		await _frames(2)
		var reach: float = material.get_shader_parameter(&"reach")
		var most: float = VfxDirector.HURT_EDGE_REDUCED if soft else VfxDirector.HURT_EDGE
		var changed: int = 0
		for x: int in 200:
			for y: int in 100:
				# In heights, on a phone of 20:9, over white.
				var to_edge: Vector2 = Vector2((0.5 - absf((x + 0.5) / 200.0 - 0.5)) * 20.0 / 9.0,
						0.5 - absf((y + 0.5) / 100.0 - 0.5))
				var near: float = minf((Vector2.ONE * reach - to_edge).max(Vector2.ZERO).length() / reach, 1.0)
				var seen: Color = Color.WHITE.lerp(Color(1.0, 0.07, 0.05), near ** 3 * most)
				changed += int(seen.srgb_to_linear().get_luminance() < 0.9)
		var part: float = changed / 20000.0
		check(part < (0.1 if soft else 0.2), "%.3f of the screen, soft %s" % [part, soft])
		await _frames(40)
	Settings.data.reduce_flashes = reduced
	_teardown()


## Two great bursts in the same second: only the first one lights the room and whitens it.
func test_one_great_burst_a_second() -> void:
	await _setup()
	var veil: ColorRect = _vfx.get("_flash")
	var powers: Array[float] = []
	for pause: int in [0, 20, 60] as Array[int]:
		await _frames(pause)
		_light_power()
		veil.hide()
		_vortex.overloaded.emit(_player.vortex_center())
		powers.append(_light_power())
		check_eq(veil.visible, powers.size() != 2, "veil %d" % powers.size())
	check(powers[1] < powers[0] * 0.2, "dimmer, got %s" % [powers])
	check_near(powers[2], powers[0], 0.01, "a second later, whole again")
	_teardown()


## The rest is of real seconds, whatever the slow motion, and is for all of them.
func test_the_rest_between_great_bursts() -> void:
	await _setup()
	var guardian: Guardian = _session.spawn_enemy(&"guardian")
	_light_power()
	_kill_last()
	await _until_the_light()
	var full: float = _light_power()
	check(Engine.time_scale < 1.0, "in slow motion")
	await _frames(20)
	guardian.phase_changed.emit(1)
	await _until_the_light()
	check(_light_power() < full * 0.2, "a new phase too soon")
	await _frames(45)
	_kill_last()
	await _until_the_light()
	check_near(_light_power(), full, 0.01, "a real second later")
	await _frames(65)
	guardian.phase_changed.emit(2)
	await _until_the_light()
	check_near(_light_power(), full, 0.01, "a phase on its own")
	_session.enemy_killed.emit(Vector3(0, 3, -8), 100, false)
	await _until_the_light()
	var plain: float = _light_power()
	check(plain > 0.0 and plain < full * 0.5, "a plain kill, got %.1f" % plain)
	_session.restart()
	_kill_last()
	await _until_the_light()
	check_near(_light_power(), full, 0.01, "a new game does not wait")
	_teardown()


func test_turning_reduced_flashes_on_puts_out_what_shines() -> void:
	await _setup()
	_kill_last()
	var full: float = _light_power()
	_vfx.set("_burst_rest", 0.0)
	_kill_last()
	Settings.data.reduce_flashes = true
	Settings.apply()
	for pool: EffectPool in [_vfx.lights, _vfx.shockwaves, _vfx.bolts] as Array[EffectPool]:
		check_eq(pool.playing(), 0, "out at once")
	_vfx.set("_burst_rest", 0.0)
	_kill_last()
	check(Explosion.soft_flash, "its flare")
	check_near(_light_power(), full * BlastLight.SOFT_POWER, 0.01, "and the light of the next one")
	Settings.data.reduce_flashes = false
	Settings.apply()
	check(not Explosion.soft_flash, "as before")
	_teardown()


func test_what_hurts_is_red_with_a_dark_rim() -> void:
	var shot: Mesh = Projectile._build_mesh()
	var has_rim: bool = false
	for i: int in shot.get_surface_count():
		var material: StandardMaterial3D = shot.surface_get_material(i)
		if material.cull_mode == BaseMaterial3D.CULL_FRONT:
			has_rim = material.emission.get_luminance() < 0.1 and material.albedo_color.a > 0.7
	check(has_rim, "dark around the shot")
	# Its dark is a part of the same color.
	var line: RegEx = RegEx.create_from_string("uniform vec3 color = .*")
	var number: RegEx = RegEx.create_from_string("vec3\\(([\\d.]+), ([\\d.]+), ([\\d.]+)\\)")
	var colors: Array[RegExMatch] = number.search_all(line.search(StrikeZone.SHADER.code).get_string())
	check_eq(colors.size(), 1, "the color of the circle, unless someone asks for another one")
	for color: RegExMatch in colors:
		check(color.get_string(1).to_float() > 0.25, "red: %s" % color.get_string())
		check(color.get_string(2).to_float() + color.get_string(3).to_float() < 0.05, "and only red: %s" % color.get_string())


func test_the_hole_about_to_burst_beats_slowly() -> void:
	await _setup()
	var hole: BlackHole = _vfx.black_hole
	_vortex.model.set("_overload_time", VortexModel.OVERLOAD_SECONDS / 2.0)
	check(_vortex.model.overload_progress() > 0.0, "overloaded")
	hole.set("_presence", 1.0)
	var beats: int = 0
	var sizes: Array[float] = []
	for i: int in 241:
		hole.set("_time", i / 120.0)
		sizes.append(hole.call("_radius") as float)
		if i > 1 and sizes[i - 1] > sizes[i - 2] and sizes[i - 1] >= sizes[i]:
			beats += 1
	check_eq(beats, 5, "in two seconds")
	_teardown()


## What the limits for those who need fewer flashes rest on. The film that measured them
## is in the report of task 7.
func test_reduced_flashes_hardly_light_the_room() -> void:
	check(BlastLight.SOFT_POWER <= 0.06, "the light of a blast")
	check(Shockwave.SOFT_POWER <= 0.25, "its wave")
	check(VfxDirector.HURT_EDGE_REDUCED <= 0.1, "the red of a blow")


## Three flashes a second are the most that anyone should see, and never all white.
func test_flashes_are_slow_and_thin() -> void:
	check(BlackHole.HEARTBEAT <= 3.0, "the hole about to burst")
	await _setup()
	var veil: ColorRect = _vfx.get("_flash")
	for amount: float in [VfxDirector.FLASH_LARGE, VfxDirector.FLASH_SMALL] as Array[float]:
		_vfx.call("_flash_screen", amount)
		check(veil.visible and veil.color.a <= 0.25, "a veil, got %.2f" % veil.color.a)
	_teardown()


## One after another in the same place, as many as somebody very good could: the films of tools/comfort_report.py
## say what that comes to.
func test_what_comes_soon_after_a_light_is_dim() -> void:
	await _setup()
	_vfx.lights.stop()
	var bright: int = 0
	var seen: int = 0
	var last: float = 0.0
	for i: int in 60:
		if i % 6 == 0:
			_vfx.call("_light", Vector3(0, 1, -8), Color.WHITE, 10.0, 8.0, 0.05)
			_vfx.call("_sparks", Vector3(0, 1, -8), Vector3.UP, 1.0, Color.WHITE)
			seen += 1
		var now: float = 0.0
		for light: Node in _vfx.find_children("*", "BlastLight", true, false):
			if (light as Effect).visible:
				now = maxf(now, light.get("_energy"))
		if now > 5.0 and last <= 5.0:
			bright += 1
		last = now
		await tree.physics_frame
	check_eq(seen, 10, "ten in a second")
	check(bright >= 1 and bright <= 3, "but no more than three flashes, got %d" % bright)
	_teardown()


## Nor with the great ones, which do not wait for the last light: they make room, or they are dim too.
func test_a_great_burst_is_one_of_the_three() -> void:
	await _setup()
	for plan: Array in [[0, 22, 44, -51], [0, -5, 26, 47], [0, 21, 42, 62, -70], [0, 21, -40, 61]] as Array[Array]:
		_vfx.lights.stop()
		await _frames(70)
		var whole: Array[int] = []
		for frame: int in 80:
			for at: int in plan:
				if absi(at) != frame:
					continue
				_light_power()
				(_vfx.get("_flash") as ColorRect).hide()
				if at < 0:
					_vfx._burst(Vector3(0, 1, -8), 1.0, 9.0, Color.WHITE, Color.WHITE, VfxDirector.FLASH_SMALL)
				else:
					_vfx._light(Vector3(0, 1, -8), Color.WHITE, 9.0, 8.0, 0.5)
				if _light_power() > 5.0 or (_vfx.get("_flash") as ColorRect).visible:
					whole.append(frame)
			await _frames(1)
		for i: int in whole.size():
			check(whole.filter(func(at: int) -> bool: return at >= whole[i] and at < whole[i] + 60).size() <= 3, "%s: whole at %s" % [plan, whole])
		check(whole.size() >= 3, "%s: and no fewer than that: %s" % [plan, whole])
	_teardown()


## Each swing makes the edges of all that is seen flicker.
func test_the_shake_is_slow() -> void:
	await _setup()
	_vfx.shake.stop()
	var swings: int = 0
	var last: float = 0.0
	var way: float = 0.0
	for i: int in 600:
		_vfx.shake.set("_trauma", 1.0)
		_vfx.shake.call("_process", 1.0 / 60.0)
		var now: float = _vfx.shake.offset().y
		if absf(now - last) > 0.00001 and signf(now - last) != way:
			way = signf(now - last)
			swings += 1
		last = now
	check(swings / 20.0 <= 3.1, "there and back, %.1f times a second" % (swings / 20.0))
	_teardown()


func test_what_shines_at_once_shines_together() -> void:
	await _setup()
	_vfx.set("_shine_rest", 0.0)
	check(_vfx.call("_may_shine") as bool, "the first one")
	check(_vfx.call("_may_shine") as bool, "and all of that instant")
	_vfx.set("_shine_rest", VfxDirector.SHINE_REST - VfxDirector.SHINE_SPAN - 0.01)
	check(not _vfx.call("_may_shine") as bool, "the next one, not")
	_teardown()


## Light that is only added cannot be seen over a white wall.
func test_the_effects_cover_what_is_behind() -> void:
	for path: String in DirAccess.get_files_at("res://src/vfx"):
		if path.get_extension() == "gdshader":
			var code: String = (load("res://src/vfx".path_join(path)) as Shader).code
			check(not code.contains("blend_add"), path)


func test_the_hole_is_smaller_with_the_camera_against_a_wall() -> void:
	await _setup()
	var hole: BlackHole = _vfx.black_hole
	# It has no place until it is seen.
	hole.set("_presence", 1.0)
	hole.call("_update")
	var ratios: Array[float] = []
	for distance: float in [6.0, 1.0] as Array[float]:
		var camera: Camera3D = Camera3D.new()
		tree.root.add_child(camera)
		camera.global_position = hole.center() + Vector3.BACK * distance
		camera.make_current()
		hole.call("_update")
		ratios.append(hole.get("_distance_ratio") as float)
		camera.free()
	check(ratios[0] == 1.0 and ratios[1] < 0.5 and ratios[1] > 0.1, "got %s" % [ratios])
	_teardown()


func test_effects_are_recycled() -> void:
	await _setup()
	for i: int in 5:
		_session.enemy_killed.emit(Vector3(i, 3, -8), 100, false)
	await _frames(2)
	var nodes: int = tree.get_node_count()
	for i: int in 30:
		_session.enemy_killed.emit(Vector3(i % 7, 3, -8), 100, false)
		await _frames(1)
	check_eq(tree.get_node_count(), nodes)
	await _frames(120)
	for pool: EffectPool in _vfx.call("_pools") as Array[EffectPool]:
		check_eq(pool.playing(), 0, "all of them end")
	check_eq(tree.get_node_count(), nodes)
	_teardown()


func test_the_hole_grows_with_the_load_and_clears_the_crosshair() -> void:
	await _setup()
	check_eq(_vfx.black_hole.shadow_radius(), 0.0, "nothing at rest")
	_player.intent.absorb = true
	await _ticks(40)
	var empty: float = _vfx.black_hole.shadow_radius()
	check(empty > 0.15, "it can be seen while absorbing")
	for i: int in 5:
		_give(Debris.Kind.CAR)
	await _ticks(90)
	var full: float = _vfx.black_hole.shadow_radius()
	check(full > empty * 1.6, "from %.2f to %.2f" % [empty, full])
	for pitch: float in [Player.MIN_PITCH, deg_to_rad(-25.0), Player.START_PITCH, Player.MAX_PITCH] as Array[float]:
		_player.look_pitch = pitch
		await _ticks(3)
		var camera: Camera3D = _rig.camera
		var at: Vector3 = _vfx.black_hole.center()
		var center: Vector2 = camera.get_viewport().get_visible_rect().size / 2.0
		var seen: float = camera.unproject_position(at).distance_to(center)
		var size: float = camera.unproject_position(at).distance_to(
				camera.unproject_position(at + camera.global_basis.x * full))
		check(seen - size > Hud.LOAD_RADIUS, "at %.1f: %.0f px away, %.0f px large" % [pitch, seen, size])
	_teardown()


## Quiet with little in it, and a pleasure to fill.
func test_the_hole_shows_its_load() -> void:
	await _setup()
	_player.intent.absorb = true
	await _ticks(40)
	var core: ShaderMaterial = _vfx.black_hole.get("_core_material")
	var disc: float = core.get_shader_parameter(&"disk_outer")
	var light: float = (_vfx.black_hole.get("_light") as OmniLight3D).light_energy
	check((core.get_shader_parameter(&"charge") as float) < 0.1, "empty")
	for i: int in 5:
		_give(Debris.Kind.CAR)
	await _ticks(90)
	check((core.get_shader_parameter(&"charge") as float) > 0.9, "full")
	check((core.get_shader_parameter(&"disk_outer") as float) > disc * 1.6, "a wider disc")
	check((_vfx.black_hole.get("_light") as OmniLight3D).light_energy > light * 1.6, "and more light")
	_teardown()


func test_threads_of_light_reach_what_the_hole_holds() -> void:
	await _setup()
	var streams: Streams = _vfx.black_hole.get("_streams")
	check(not streams.visible, "nothing at rest")
	var pieces: Array[Debris] = []
	for i: int in 3:
		pieces.append(_give(Debris.Kind.SCRAP))
	await _ticks(30)
	check(streams.visible, "they are seen")
	check_eq(streams.count(), 3, "one for each piece")
	for i: int in 3:
		var thread: Vector4 = streams.thread(i)
		var at: Vector3 = Vector3(thread.x, thread.y, thread.z)
		check(pieces.any(func(piece: Debris) -> bool: return piece.global_position.distance_to(at) < 0.5), "from the piece itself")
	pieces[0].free()
	await _ticks(30)
	check_eq(streams.count(), 2, "a piece that is gone has none")
	# As the menu does with its own when a game begins, all in the same frame.
	pieces[1].get_parent().remove_child(pieces[1])
	_vfx.black_hole.call("_update")
	check_eq(streams.count(), 1, "nor one that is not in the place any more")
	pieces[1].free()
	for i: int in Streams.MAX:
		_give(Debris.Kind.SCRAP)
	await _ticks(30)
	check_eq(streams.count(), Streams.MAX, "there is a limit")
	_vfx.black_hole.reset()
	check(not streams.visible, "and they all go")
	_teardown()


func test_reduced_flashes_dim_the_threads() -> void:
	await _setup()
	_give(Debris.Kind.SCRAP)
	var streams: Streams = _vfx.black_hole.get("_streams")
	var powers: Array[float] = []
	for soft: bool in [false, true] as Array[bool]:
		_vfx.black_hole.is_soft = soft
		await _ticks(40)
		powers.append(streams.thread(0).w)
	check(powers[1] < powers[0] * 0.6, "got %s" % [powers])
	_teardown()


## Matter first: a hit throws hot metal and lights the room, and its ring has the color of the vortex.
func test_a_hit_throws_metal_and_light() -> void:
	await _setup()
	var piece: Debris = _give(Debris.Kind.CAR)
	_vfx.lights.stop()
	var splinters: int = _vfx.remains.splinters.count()
	_vfx.call("_on_impacted", piece, null, Vector3(0, 1, -6))
	check(_vfx.remains.splinters.count() > splinters, "metal")
	check(_light_power() > 5.0, "light")
	_teardown()


func test_red_orange_is_only_for_the_shots() -> void:
	var colors: Array[Color] = [VfxDirector.CYAN, VfxDirector.VIOLET, VfxDirector.ORCHID, VfxDirector.PALE]
	for color: Color in colors:
		check(color.h > 0.4 and color.h < 0.9, "%s is not red" % color)
	check(Projectile.COLOR.h < 0.1, "but shots are")


func test_low_quality_is_lighter() -> void:
	await _setup()
	var root: Window = tree.root
	Settings.data.quality = SettingsData.Quality.LOW
	Settings.apply()
	check_near(root.scaling_3d_scale, Settings.PC_RENDER_SCALES[SettingsData.Quality.LOW])
	check(not Shockwave.distorts, "no distortion")
	_player.intent.absorb = true
	_vortex.overloaded.emit(_player.vortex_center())
	await _frames(3)
	check(_materials(_vfx).size() > 3, "there is something to see")
	for material: Material in _materials(_vfx):
		check(not (material as ShaderMaterial).shader.code.contains("#define DISTORTION"), "nothing reads the screen")
	var explosion: Explosion = _vfx.explosions.next() as Explosion
	explosion.play_blast(Vector3.UP, 1.0, Color.WHITE, Color.WHITE)
	check_eq((explosion.get("_sparks") as MeshInstance3D).mesh, VfxKit.sparks(roundi(Explosion.SPARKS * 0.4)))
	var spawner: DebrisSpawner = _main.get_node("World/DebrisSpawner")
	# The setup leaves none.
	spawner.max_count = DebrisSpawner.MAX_COUNT
	Settings.apply()
	check_eq(spawner.max_count, 40, "as many to launch as with any other quality")
	# A piece without luck waits for the next time, as in the game.
	for i: int in 5:
		spawner.call("_refill", 0.0)
	check_eq(spawner.get_child_count(), 40)
	spawner.max_count = 10
	spawner.set_physics_process(true)
	await _ticks(roundi(DebrisSpawner.REFILL_SECONDS * 60.0) + 3)
	check_eq(spawner.get_child_count(), 10, "the extra pieces go away")
	spawner.max_count = DebrisSpawner.MAX_COUNT
	Settings.data.quality = SettingsData.Quality.HIGH
	Settings.apply()
	check_eq(spawner.max_count, 40, "nor more with the high one")
	check_near(root.scaling_3d_scale, 1.0)
	check(Shockwave.distorts, "and back")
	_teardown()


func test_medium_quality_does_not_mix_distortion_and_multisampling() -> void:
	await _setup()
	Settings.data.quality = SettingsData.Quality.MEDIUM
	Settings.apply()
	check(Shockwave.distorts, "the air bends")
	check_eq(tree.root.msaa_3d, Viewport.MSAA_DISABLED)
	check_eq(tree.root.screen_space_aa, Viewport.SCREEN_SPACE_AA_FXAA)
	_teardown()


func test_the_stick_turns_the_same_in_slow_motion() -> void:
	await _setup()
	var input: InputSource = _main.get("_input_source")
	var turned: Array[float] = []
	for time_scale: float in [1.0, 0.25] as Array[float]:
		Engine.time_scale = time_scale
		_action(&"look_right", true)
		await _frames(2)
		# Main does not poll here, so the turn adds up.
		input.reset()
		_action(&"look_right", true)
		await _frames(20)
		turned.append(input.get("_last_intent").pending_look.x)
		_action(&"look_right", false)
		await _frames(2)
	Engine.time_scale = 1.0
	check(turned[0] > 0.3, "it turns")
	check_near(turned[1], turned[0], 0.06)
	Settings.data.sensitivity = 2.0
	Settings.apply()
	check_eq(input.sensitivity, 2.0)
	_teardown()


func test_a_piece_in_the_air_does_not_score_in_the_new_game() -> void:
	await _setup()
	var piece: Debris = _give(Debris.Kind.CAR)
	_vortex.call("_launch")
	check_eq(piece.state, Debris.State.LAUNCHED)
	_session.restart()
	check_eq(piece.state, Debris.State.LOOSE)
	check_eq(piece.damage, 0.0)
	_session.spawn_drone(Vector3(0, 3, -10))
	await _ticks(60)
	check_eq(_session.score.score, 0)
	_teardown()


func test_settings_from_the_pause_menu() -> void:
	await _setup()
	var pause: PauseMenu = _main.get_node("UI/PauseMenu")
	var menu: SettingsMenu = pause.settings_menu
	_session.set_paused(true)
	pause.call("_open_settings")
	check(menu.visible and not pause.panel.visible, "in place of the pause")
	await _frames(30)
	check(menu.quality_button.has_focus(), "ready for a gamepad")
	_press_action(&"ui_accept")
	await _frames(2)
	check_eq(Settings.data.quality, 0, "from high to low")
	# Down to the controls, and to the only slider there.
	for way: StringName in [&"ui_down", &"ui_right"] as Array[StringName]:
		_press_action(way)
		await _frames(2)
	check(menu.controls_button.has_focus(), "the keyboard gets there")
	_press_action(&"ui_accept")
	await _frames(30)
	check(menu.controls_menu.visible and not menu.panel.visible, "in place of the settings")
	for i: int in 2:
		_press_action(&"ui_down")
		await _frames(2)
	check(menu.controls_menu.sensitivity_slider.has_focus(), "and there too")
	_press_action(&"ui_right")
	await _frames(2)
	check_near(Settings.data.sensitivity, 1.1)
	_main.call("_go_back")
	check(not menu.controls_menu.visible and menu.panel.visible, "back to the settings")
	await _frames(30)
	check(menu.controls_button.has_focus(), "where it was")
	# The second finger, on the far left of the volume.
	var rect: Rect2 = menu.volume_slider.get_global_rect()
	_finger(1, Vector2(rect.position.x + 5.0, rect.get_center().y), true)
	await _frames(1)
	_finger(1, Vector2(rect.position.x + 5.0, rect.get_center().y), false)
	await _frames(1)
	check_eq(Settings.data.volume, 0.0)
	check((menu.get("_sample") as AudioStreamPlayer).playing, "it can be heard while paused")
	check(AudioServer.is_bus_mute(0), "silence")
	await _frames(40)
	var file: ConfigFile = ConfigFile.new()
	check_eq(file.load(SETTINGS_PATH), OK, "saved")
	check_eq(file.get_value("settings", "volume"), 0.0)
	_main.call("_go_back")
	check(not menu.visible and pause.panel.visible and tree.paused, "back to the pause")
	check_eq(tree.root.gui_get_focus_owner().get("text"), "common.settings", "where it was")
	_main.call("_go_back")
	check(not tree.paused, "and to the game")
	pause.call("_open_settings")
	_session.set_paused(true)
	pause.call("_open_settings")
	_session.set_paused(false)
	check(not menu.visible, "never left open")
	_teardown()


func test_settings_from_the_final_screen() -> void:
	await _setup()
	var end: GameOver = _main.get_node("UI/GameOver")
	_session.call("_hurt", 200.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
	await _frames(30)
	_press_action(&"ui_down")
	await _frames(2)
	_press_action(&"ui_accept")
	await _frames(2)
	check(end.settings_menu.visible and not end.panel.visible, "in place of the score")
	await _frames(30)
	_main.call("_go_back")
	check(end.visible and end.panel.visible and not end.settings_menu.visible, "back to the score")
	check_eq(tree.root.gui_get_focus_owner().get("text"), "common.settings", "where it was")
	_main.call("_go_back")
	check(end.visible and not tree.paused, "which stays")
	end.call("_open_settings")
	_session.restart()
	check(not end.visible and not end.settings_menu.visible, "never left open")
	_session.call("_hurt", 200.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
	check(end.panel.visible, "the score again")
	_teardown()


func test_the_background_is_silent() -> void:
	await _setup()
	Settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(AudioServer.is_bus_mute(0), "in the background")
	Settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(not AudioServer.is_bus_mute(0), "in front")
	_teardown()


## By default, until everything has been drawn once.
func _setup(until_warm: bool = true) -> void:
	_settings_path = Settings.path
	_settings_data = Settings.data
	Settings.path = SETTINGS_PATH
	Settings.data = SettingsData.new()
	Settings.data.quality = SettingsData.Quality.HIGH
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_rig = _main.get_node("World/CameraRig")
	_session.record_path = RECORD_PATH
	var spawner: DebrisSpawner = _main.get_node("World/DebrisSpawner")
	spawner.max_count = 0
	tree.root.add_child(_main)
	spawner.set_physics_process(false)
	_session.set_physics_process(false)
	_main.set_physics_process(false)
	_vfx = _main.get_node("World/Vfx")
	Settings.apply()
	if not until_warm:
		return
	for i: int in 60:
		if _main.get("is_loaded"):
			break
		await tree.process_frame
	_main.call("start_endless")
	check(_vfx.is_warm, "the warm-up ends")


func _teardown() -> void:
	tree.paused = false
	_main.free()
	Settings.data = _settings_data
	Settings.apply()
	Settings.set_process(false)
	Settings.path = _settings_path
	DirAccess.remove_absolute(RECORD_PATH)
	DirAccess.remove_absolute(SETTINGS_PATH)


## Of the strongest light that a blast throws now. Then they all go out.
func _light_power() -> float:
	var power: float = 0.0
	for item: Effect in _vfx.lights.items:
		power = maxf(power, item.get("_energy") as float if item.is_playing() else 0.0)
		item.stop()
	return power


## The matter of a machine comes first.
func _until_the_light() -> void:
	check_eq(_light_power(), 0.0, "not yet")
	var most: int = 90
	while not (_vfx.get("_late") as Array).is_empty() and most > 0:
		await _frames(1)
		most -= 1
	check(most > 0, "it comes")


func _kill_last() -> void:
	_session.enemy_killed.emit(Vector3(0, 3, -8), 100, true)


## However soon after the last one.
func _play(audio: AudioDirector, kind: StringName) -> void:
	(audio.get("_last_played") as Dictionary).clear()
	audio.play(kind, Vector3.ZERO)


func _until_drone() -> void:
	for i: int in 300:
		if not _session.enemies.is_empty():
			return
		await tree.physics_frame


func _body() -> Node3D:
	return _player.get("_body")


func _give(kind: Debris.Kind) -> Debris:
	var piece: Debris = Debris.create(kind)
	piece.position = _player.vortex_center() + Vector3(0, 0, -2)
	_main.get_node("World/DebrisSpawner").add_child(piece)
	_vortex.call("_capture", piece)
	return piece


func _materials(node: Node) -> Array[Material]:
	var found: Array[Material] = []
	for part: Node in node.find_children("*", "MeshInstance3D", true, false):
		if (part as MeshInstance3D).is_visible_in_tree():
			found.append((part as MeshInstance3D).material_override)
	return found


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
	await tree.process_frame


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame


func _action(action: StringName, pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _press_action(action: StringName) -> void:
	_action(action, true)
	_action(action, false)


func _finger(index: int, at: Vector2, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = tree.root.get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
