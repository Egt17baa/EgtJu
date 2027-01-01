extends Node
## The settings, for everyone (autoload "Settings"): loads them, saves them and
## applies what belongs to the engine. Whoever changes data calls apply(); the rest
## listen to changed.

signal changed
## A phone that was asked for 120 frames a second does not reach them: from now on, 60.
signal slowed_down

const PATH: String = "user://settings.cfg"
const SECTION: String = "settings"
## Dragging a slider changes them many times: they are saved once it settles.
const SAVE_SECONDS: float = 0.5
## By quality, from low to high. On the small screen of a phone, high looks the same without all of its pixels, and with
## a shadow map and a filter like those of medium: it only got hotter.
const RENDER_SCALES: Array[float] = [0.7, 0.85, 0.85]
## How near the wear of what moves is seen, in metres: see wear.gdshaderinc.
const WEAR_DEPTHS: Array[float] = [0.0, 7.0, 14.0]
const SHADOW_SIZES: Array[int] = [1024, 2048, 2048]
## Of what is seen edgeways, like the floor.
const ANISOTROPY: Viewport.AnisotropicFiltering = Viewport.ANISOTROPY_2X
## Not in medium, the one for phones: along with the effects that read the screen, it
## is the worst case for their GPUs. FXAA smooths the edges there.
const MULTISAMPLING: Array[Viewport.MSAA] = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X]
const SCREEN_SPACE_AA: Array[Viewport.ScreenSpaceAA] = [Viewport.SCREEN_SPACE_AA_DISABLED,
		Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_DISABLED]
## What follows is what a computer does in another way. Its renderer draws in more passes than the one of a phone, and
## many have no graphics of their own: medium and low leave out what is not seen while playing. High is as it always was.
const PC_RENDER_SCALES: Array[float] = [0.65, 0.72, 1.0]
const PC_SHADOW_SIZES: Array[int] = [1024, 2048, 4096]
## The edge of a shadow is read once, as on a phone, or four times. With SOFT_VERY_LOW it is all grain.
const PC_SHADOW_FILTERS: Array[RenderingServer.ShadowQuality] = [RenderingServer.SHADOW_QUALITY_HARD,
		RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW]
const PC_ANISOTROPY: Array[Viewport.AnisotropicFiltering] = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_2X,
		Viewport.ANISOTROPY_4X]
const FULL_MODES: Array[Window.Mode] = [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
## Loudest that everything together can be.
const CEILING_DB: float = -0.5

var data: SettingsData = SettingsData.new()
var path: String = PATH
## Of the size in which the game is drawn, before it is made as large as the screen: less where there is little to
## see but the picture stays there for long, as behind the menu.
var view_share: float = 1.0:
	set(value):
		view_share = value
		_scale_view()

## What follows is only for a computer, but for the limit of frames and the automatic resolution, also for a phone.
var is_pc: bool = not OS.has_feature("mobile")
## Someone is playing, and not a bot nor a tool, which must go as fast as they can. Main says it.
var is_paced: bool = false:
	set(value):
		if value != is_paced:
			is_paced = value
			_pace()
			_fill_screen()
## Almost nothing moves: a menu, or the pause.
var is_still: bool = false:
	set(value):
		if value != is_still:
			is_still = value
			_pace()

var _unsaved_time: float = -1.0
var _audio_guard: AudioGuard = AudioGuard.new()
var _in_background: bool = false
var _resolution: AutoResolution = AutoResolution.new()
## These three, only on a phone. The last one is what they asked it for: the quality and the frames.
var phone: PhoneScreen = PhoneScreen.new()
var _steady: SteadyRate = SteadyRate.new()
var _asked: Array = []
## When the last frame began, in microseconds. Negative if it does not count.
var _last_frame: int = -1
## The frames a second that the automatic resolution of a computer wants.
var _goal: float = FramePace.DEFAULT


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	load_file()
	# Many sounds at once add up to more than the output can take. One is enough, whoever put it there.
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
		limiter.ceiling_db = CEILING_DB
		AudioServer.add_bus_effect(0, limiter)
	get_tree().process_frame.connect(_guard_audio)
	RenderingServer.frame_post_draw.connect(_audio_guard.finish)
	if is_pc:
		# The engine has a shortcut of its own, which nobody would remember the next time: see _input().
		get_tree().root.fullscreen_shortcut_enabled = false
	_apply_engine()


func _process(delta: float) -> void:
	_unsaved_time -= RealTime.of(delta)
	if _unsaved_time <= 0.0:
		save_file()


func _follow_phone() -> void:
	if phone.add(RealTime.of(get_process_delta_time())):
		Engine.max_fps = phone.limit


## F11, or Alt and Enter.
func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if is_pc and is_paced and key != null and key.pressed and not key.echo \
			and (key.keycode == KEY_F11 or key.is_action(&"ui_toggle_fullscreen", true)):
		get_viewport().set_input_as_handled()
		data.full_screen = not data.full_screen
		apply()


func _notification(what: int) -> void:
	# Android may close the app without another word.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE] \
			and is_processing():
		save_file()
	if what == NOTIFICATION_EXIT_TREE:
		_audio_guard.stop()
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_in_background = true
		_apply_volume()
		_pace()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
		_in_background = false
		_apply_volume()
		if what == NOTIFICATION_APPLICATION_RESUMED:
			phone.wake()
		_pace()


## Makes the current values effective, and saves them soon.
func apply() -> void:
	_apply_engine()
	changed.emit()
	_unsaved_time = SAVE_SECONDS
	set_process(true)


## They want 120 frames a second, and it has gone down to 60 by itself.
func is_slowed_down() -> bool:
	return _steady.has_given_up


## The limit that there is while they play, as they chose it: 0 is none.
func wanted_frames() -> int:
	if is_pc:
		return data.frame_limit
	var wanted: int = data.frame_limit if data.frame_limit in FramePace.PHONE_LIMITS else FramePace.DEFAULT
	return mini(wanted, FramePace.DEFAULT) if _steady.has_given_up else wanted


## A missing or broken file counts as empty.
func load_file() -> void:
	var file: ConfigFile = SafeFile.read_config(path)
	var saved: Dictionary = {}
	if file.has_section(SECTION):
		for key: String in file.get_section_keys(SECTION):
			saved[key] = file.get_value(SECTION, key)
	data = SettingsData.from_dict(saved)


func save_file() -> void:
	set_process(false)
	var file: ConfigFile = ConfigFile.new()
	var values: Dictionary = data.to_dict()
	for key: String in values:
		file.set_value(SECTION, key, values[key])
	var error: Error = SafeFile.save(path, file.encode_to_text())
	if error != OK:
		push_warning("Could not save the settings: %s" % error_string(error))


func _guard_audio() -> void:
	_audio_guard.begin(DisplayServer.window_can_draw())


func _apply_engine() -> void:
	Texts.speak(data.language)
	var root: Window = get_tree().root
	var largest: float = (PC_RENDER_SCALES if is_pc else RENDER_SCALES)[data.quality]
	var is_other: bool = _asked != [data.quality, data.frame_limit]
	if _resolution.most != largest or not (data.auto_resolution if is_pc else data.phone_resolution) or is_other and not is_pc:
		_resolution.start(largest)
	_resolution.goes_to_the_end = not is_pc
	if is_other:
		_asked = [data.quality, data.frame_limit]
		_steady.start()
	_scale_view()
	_pace()
	_fill_screen()
	root.msaa_3d = MULTISAMPLING[data.quality]
	root.screen_space_aa = SCREEN_SPACE_AA[data.quality]
	_size_shadows((PC_SHADOW_SIZES if is_pc else SHADOW_SIZES)[data.quality])
	_show_wear(WEAR_DEPTHS[data.quality])
	root.anisotropic_filtering_level = PC_ANISOTROPY[data.quality] if is_pc else ANISOTROPY
	if is_pc:
		_smooth(PC_SHADOW_FILTERS[data.quality], data.quality == SettingsData.Quality.HIGH)
	_apply_volume()


func _scale_view() -> void:
	get_tree().root.scaling_3d_scale = _resolution.scale * view_share


## How many frames a second, and if somebody has to look at how long they take.
func _pace() -> void:
	if not is_inside_tree():
		return
	_last_frame = -1
	_resolution.forget()
	_steady.forget()
	if is_pc:
		_pace_computer()
	else:
		_pace_phone()
	var measures: bool = is_paced and (data.auto_resolution or not is_pc) and not _in_background and not is_still
	if measures != get_tree().process_frame.is_connected(_measure_frame):
		if measures:
			get_tree().process_frame.connect(_measure_frame)
		else:
			get_tree().process_frame.disconnect(_measure_frame)


func _pace_computer() -> void:
	if not is_paced:
		Engine.max_fps = 0
		return
	var refresh: float = DisplayServer.screen_get_refresh_rate(get_window().current_screen)
	var wanted: int = data.frame_limit
	if _in_background:
		wanted = FramePace.AWAY
	elif is_still:
		wanted = FramePace.STILL
	Engine.max_fps = FramePace.limit(wanted, refresh)
	_goal = FramePace.goal(data.frame_limit, refresh)


## No more than 60 where almost nothing moves, or if it does not reach more.
func _pace_phone() -> void:
	if is_paced != get_tree().process_frame.is_connected(_follow_phone):
		if is_paced:
			get_tree().process_frame.connect(_follow_phone)
		else:
			get_tree().process_frame.disconnect(_follow_phone)
	if not is_paced:
		Engine.max_fps = 0
		return
	phone.want(mini(wanted_frames(), FramePace.DEFAULT) if is_still else wanted_frames())
	Engine.max_fps = phone.limit


## Without borders, at the size of the screen. A window that the player made larger or smaller stays as it is.
func _fill_screen() -> void:
	if not is_pc or not is_paced or not is_inside_tree():
		return
	var mode: Window.Mode = _mode()
	if mode != Window.MODE_MINIMIZED and (mode in FULL_MODES) != data.full_screen:
		_set_mode(Window.MODE_FULLSCREEN if data.full_screen else Window.MODE_WINDOWED)


func _mode() -> Window.Mode:
	return get_window().mode


## Alone, as the one before, so that the tests can see it: without a screen there is no window.
func _set_mode(mode: Window.Mode) -> void:
	get_window().mode = mode


func _measure_frame() -> void:
	var now: int = Time.get_ticks_usec()
	var seconds: float = (now - _last_frame) / 1e6
	var is_first: bool = _last_frame < 0
	_last_frame = now
	var goal: float = _goal if is_pc else phone.goal()
	if is_first or goal <= 0.0:
		return
	if not is_pc and goal > FramePace.DEFAULT and _steady.add(seconds):
		_slow_down()
	elif (is_pc or data.phone_resolution) and _resolution.add(seconds, 1.0 / goal):
		_scale_view()


## With half of the frames, there is time for a whole picture again.
func _slow_down() -> void:
	_resolution.start(_resolution.most)
	_scale_view()
	_pace()
	slowed_down.emit()


## Alone, as the next two, so that the tests can see it: without a screen the engine keeps none of it.
func _smooth(shadows: RenderingServer.ShadowQuality, glow: bool) -> void:
	RenderingServer.directional_soft_shadow_filter_set_quality(shadows)
	RenderingServer.environment_glow_set_use_bicubic_upscale(glow)


func _size_shadows(pixels: int) -> void:
	RenderingServer.directional_shadow_atlas_set_size(pixels, true)


func _show_wear(depth: float) -> void:
	RenderingServer.global_shader_parameter_set(&"wear_near", depth)


## Silent in the background, even where the game does not pause.
func _apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(data.volume, 0.0001)))
	AudioServer.set_bus_mute(0, data.volume <= 0.0 or _in_background)
